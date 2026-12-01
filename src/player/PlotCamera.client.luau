-- Puts the camera behind the character whenever the server moves it to its plot (on spawn, and with
-- the Home button), so the player looks at their ice, not back at the plaza.
--
-- The gamepad's camera matches the mouse's: the same default distance (Roblox's 12.5 studs) and the same zoom limits
-- (the Player's CameraMin/MaxZoomDistance, untouched). One change: Roblox's camera cycles 20 -> 10 -> first person on a
-- right-stick click (R3), easy to press by accident while turning the camera, which suddenly looks zoomed right in. Here
-- R3 steps between ZOOM_STEPS instead (the default first), never into first person.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MapConfig = require(ReplicatedStorage:WaitForChild("MapConfig"))
local UIKit = require(ReplicatedStorage:WaitForChild("UIKit"))
local IceBlocks = require(script.Parent:WaitForChild("IceBlocks"))

local player = Players.LocalPlayer
local ZOOM_STEPS = { 12.5, 20, 30 } -- studs from the character, R3 steps through them in turn

-- Moves Roblox's camera to `distance` by holding its zoom limits there for a frame (its camera clamps to them), then
-- gives the player's own limits back.
local zooming = false
local function zoomTo(distance: number)
	if zooming then
		return
	end
	zooming = true
	local low, high = player.CameraMinZoomDistance, player.CameraMaxZoomDistance
	distance = math.clamp(distance, low, high)
	player.CameraMaxZoomDistance = math.max(distance, low)
	player.CameraMinZoomDistance = distance
	player.CameraMaxZoomDistance = distance
	task.wait(0.05)
	player.CameraMaxZoomDistance = high
	player.CameraMinZoomDistance = low
	zooming = false
end

ContextActionService:BindActionAtPriority("IceGamepadZoom", function(_, state)
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Sink
	end
	local camera = Workspace.CurrentCamera
	local now = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	local nextStep = ZOOM_STEPS[1]
	for _, step in ZOOM_STEPS do
		if step > now + 1 then
			nextStep = step
			break
		end
	end
	task.spawn(zoomTo, nextStep)
	return Enum.ContextActionResult.Sink
end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonR3)

local function behind(root: BasePart)
	local camera = Workspace.CurrentCamera
	local look = root.CFrame.LookVector
	camera.CFrame = CFrame.lookAt(root.Position - look * 16 + Vector3.new(0, 7, 0), root.Position + look * 6)
end

-- Touch screens (phones): the HUD's block bar sits at the top and PLOT at the bottom, with little screen between, so the
-- view from behind() put the bar over the top of the ice block and hid the creature in it. After arriving home, the
-- camera turns and zooms (the closest zoom that works, so the block is as big as it can be) so the whole block, the
-- creature in it, sits between the bar's bottom and PLOT's top, with the avatar's head below the creature. Roblox's
-- camera always keeps the avatar's head at the screen's centre, which is above that free band's middle, so the camera
-- may also look a little above the head (Humanoid.CameraOffset, up to MaxLift) to let the avatar sit lower on screen;
-- that lift eases back to nothing once the player walks away from where they arrived. Roblox's own camera keeps the
-- pitch and zoom until the player moves it. PC (no touch layout) is unchanged.
local FRAME = {
	Margin = 6, -- pixels kept clear under the bar and above PLOT
	RoomAbovePlot = 0.06, -- and this share of the band between them, kept free above PLOT
	MinZoom = 12.5, -- studs from the character (Roblox's default), up to MaxZoom (just past the plot's gate, which the
	MaxZoom = 40, -- camera looks through)
	ZoomStep = 1,
	MinPitch = -35, -- degrees (looking down is negative)
	MaxPitch = 22,
	PitchStep = 1,
	MaxLift = 12, -- studs the camera may look above the head (CameraOffset), in LiftStep steps (further back, the
	-- avatar moves down the screen by about lift / zoom, so a far camera needs more)
	LiftStep = 1,
	LiftCost = 1.5, -- a stud of lift costs as much as this many studs of zoom (lift turns the camera round a point
	-- above the avatar, odd if the player turns it; zoom makes the block smaller)
	HeadOffset = 1.5, -- Roblox's camera looks at the root part plus this (its subject's head offset) plus CameraOffset
	AvatarTop = 2.4, -- the top of the avatar's head (and Santa hat) above that point
	AvatarChin = -0.4, -- the bottom of its head (kept above PLOT)
	CreatureShown = 0.75, -- ...which must show below this share of the frozen creature's height on screen (from its top)
	HeadBelow = 0.62, -- (no creature built yet: below this share of the block's height)
	WaitForBlock = 3, -- seconds to wait for the block to show (streaming)
	LeaveDistance = 20, -- studs from the arrival spot: the lift eases back to nothing over LeaveSeconds
	LeaveSeconds = 0.6,
}

-- The free band between the HUD's block bar (and the chips under it) and PLOT, in viewport pixels.
local function freeBand(): (number?, number?)
	local hud = player.PlayerGui:FindFirstChild("HUD")
	local root = hud and hud:FindFirstChild("Root")
	local bar = root and root:FindFirstChild("BlockBar")
	local plot = root and root:FindFirstChild("PlotHolder")
	if not (bar and plot and bar:IsA("GuiObject") and plot:IsA("GuiObject")) then
		return nil, nil
	end
	local inset = if (hud :: ScreenGui).IgnoreGuiInset then 0 else GuiService:GetGuiInset().Y
	-- (the bar's round end badges may hang below its frame, and the chips row sits under it)
	local top = bar.AbsolutePosition.Y + bar.AbsoluteSize.Y
	local chips = root:FindFirstChild("Chips")
	for _, holder in { bar, chips } do
		for _, item in if holder then holder:GetChildren() else {} do
			if item:IsA("GuiObject") and item.Visible then
				top = math.max(top, item.AbsolutePosition.Y + item.AbsoluteSize.Y)
			end
		end
	end
	top += inset + FRAME.Margin
	local bottom = plot.AbsolutePosition.Y + inset - FRAME.Margin
	-- (room left above PLOT for the avatar's body and the tutorial's hint under the block)
	return top, bottom - (bottom - top) * FRAME.RoomAbovePlot
end

-- The block's box where it comes to rest: its hitbox's footprint (IceBlocks keeps the hitbox at the block's base), as
-- tall as the highest part of the carved look on it (the snow cap, a Mythic Block's corner crystals, a Present Block's
-- bow), measured from the look's pivot (the look slides in on its sled). (Only the top: the look's mesh boxes are much
-- wider than what shows, the snow drifts round the foot.)
local function blockCorners(view): { Vector3 }
	local size = view.block.Size
	local rest = view.base * CFrame.new(0, size.Y / 2 - 0.5, 0)
	local top = size.Y / 2
	local look = view.look
	if look and look.lastPivot then
		local fromLook = rest * CFrame.new(0, -size.Y / 2, 0) * look.lastPivot:Inverse()
		for _, part in look.parts do
			if part:IsA("BasePart") and part.Transparency < 1 then
				local frame = rest:ToObjectSpace(fromLook * part.CFrame)
				local half = part.Size / 2
				for _, sx in { -1, 1 } do
					for _, sy in { -1, 1 } do
						for _, sz in { -1, 1 } do
							top = math.max(top, frame:PointToWorldSpace(half * Vector3.new(sx, sy, sz)).Y)
						end
					end
				end
			end
		end
	end
	local corners = {}
	for _, x in { -size.X / 2, size.X / 2 } do
		for _, y in { -size.Y / 2, top } do
			for _, z in { -size.Z / 2, size.Z / 2 } do
				table.insert(corners, rest:PointToWorldSpace(Vector3.new(x, y, z)))
			end
		end
	end
	return corners
end

-- The frozen creature's box where the block comes to rest (it stands on the block's floor, so a small one sits low in
-- the block), or nil.
local function creatureCorners(view): { Vector3 }?
	local silhouette = view.silhouette
	local model = silhouette and silhouette.model
	if not (model and model.Parent) then
		return nil
	end
	local rest = view.base * CFrame.new(0, view.block.Size.Y / 2 - 0.5, 0)
	local toRest = rest * view.block.CFrame:Inverse()
	local frame, size = model:GetBoundingBox()
	local corners = {}
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(corners, toRest * frame:PointToWorldSpace(size / 2 * Vector3.new(sx, sy, sz)))
			end
		end
	end
	return corners
end

-- Can a camera at `position` see every target point? (Nothing visible in the way, a wall or a tree; an invisible
-- collision part doesn't count. The plot's own arch can't be raycast, CanQuery off: it fades instead, see below.)
local function seesAll(position: Vector3, targets: { Vector3 }, ignore: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	for _, target in targets do
		local from = position
		for _ = 1, 6 do
			local result = Workspace:Raycast(from, target - from, params)
			if not result then
				break
			end
			local part = result.Instance
			if part:IsA("BasePart") and part.Transparency < 0.9 then
				return false
			end
			from = result.Position + (target - from).Unit * 0.05 -- (see-through: go on past it)
		end
	end
	return true
end

-- The closest camera (zoom, pitch, lift) that frames the block in the free band; nil if none does.
local function bestFraming(root: BasePart, view, bandTop: number, bandBottom: number)
	-- the camera's real projection, read from the camera itself (on a phone the picture can be taller than the viewport,
	-- part of it under the status bar, so its centre isn't the viewport's): screen y = centre - (y / depth) / perPixel
	local camera = Workspace.CurrentCamera
	local viewport = camera.ViewportSize
	local function slope(y: number): number
		local direction = camera.CFrame:VectorToObjectSpace(camera:ViewportPointToRay(viewport.X / 2, y).Direction)
		return direction.Y / -direction.Z
	end
	local topSlope = slope(0)
	local perPixel = (topSlope - slope(viewport.Y)) / viewport.Y
	if perPixel <= 0 then
		return nil
	end
	local centre = topSlope / perPixel
	local corners = blockCorners(view)
	local creature = creatureCorners(view)
	local base = root.Position + Vector3.new(0, FRAME.HeadOffset, 0)
	local headTop = base + Vector3.new(0, FRAME.AvatarTop, 0)
	local headChin = base + Vector3.new(0, FRAME.AvatarChin, 0)
	-- what the camera must see past the gate and walls: the creature's middle and the block's top
	local sightTargets = {}
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, corner in creature or corners do
		low, high = low:Min(corner), high:Max(corner)
	end
	table.insert(sightTargets, (low + high) / 2)
	local blockLow, blockHigh = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, corner in corners do
		blockLow, blockHigh = blockLow:Min(corner), blockHigh:Max(corner)
	end
	-- (and the block's top: its middle and its corners, so no beam crosses it)
	table.insert(sightTargets, Vector3.new((blockLow.X + blockHigh.X) / 2, blockHigh.Y, (blockLow.Z + blockHigh.Z) / 2))
	for _, corner in corners do
		if corner.Y > blockHigh.Y - 0.01 then
			table.insert(sightTargets, corner)
		end
	end
	-- (not the avatar, the ice and its ring, nor the pets and effects round it: ClientEffects, Effects.Folder)
	local ignore = { root.Parent :: Instance, view.folder.Parent :: Instance }
	local effects = Workspace:FindFirstChild("ClientEffects")
	if effects then
		table.insert(ignore, effects)
	end
	local toBlock = (view.block.Position - base) * Vector3.new(1, 0, 1)
	if toBlock.Magnitude < 1 then
		return nil
	end
	local yaw = toBlock.Unit
	local middle = (bandTop + bandBottom) / 2
	local closest, closestMiss = nil, math.huge
	local best, bestScore = nil, math.huge
	local zoom = FRAME.MinZoom
	while zoom <= FRAME.MaxZoom do
		for lift = 0, FRAME.MaxLift, FRAME.LiftStep do
			local focus = base + Vector3.new(0, lift, 0)
			for pitch = FRAME.MinPitch, FRAME.MaxPitch, FRAME.PitchStep do
				local look = yaw * math.cos(math.rad(pitch)) + Vector3.yAxis * math.sin(math.rad(pitch))
				local position = focus - look * zoom
				local frame = CFrame.lookAt(position, position + look)
				local function screenY(point: Vector3): number?
					local p = frame:PointToObjectSpace(point)
					if p.Z > -0.5 then
						return nil
					end
					return centre - (p.Y / -p.Z) / perPixel
				end
				local behindCamera = false
				local function span(points: { Vector3 }): (number, number)
					local low, high = math.huge, -math.huge
					for _, point in points do
						local y = screenY(point)
						if not y then
							behindCamera = true
							return 0, 0
						end
						low, high = math.min(low, y), math.max(high, y)
					end
					return low, high
				end
				local top, bottom = span(corners)
				local creatureTop, creatureBottom = span(creature or corners)
				local shown = if creature then FRAME.CreatureShown else FRAME.HeadBelow
				local head = screenY(headTop)
				local chin = screenY(headChin)
				if not behindCamera and head and chin then
					-- the whole block in the band, the avatar's head (between the camera and the block) below the creature,
					-- and above PLOT (the avatar stays in view, not behind the button). (A near miss gives up a little of
					-- the creature before it lets the block under the bar or onto PLOT.)
					local miss = (math.max(0, bandTop - top) + math.max(0, bottom - bandBottom)) * 4
						+ math.max(0, creatureTop + (creatureBottom - creatureTop) * shown - head)
						+ math.max(0, chin - bandBottom)
					if miss == 0 then
						-- (among the fits: the closest camera (the biggest block) with the least lift, then the block
						-- nearest the band's middle)
						local score = zoom + lift * FRAME.LiftCost + math.abs((top + bottom) / 2 - middle) * 0.01
						if score < bestScore and seesAll(position, sightTargets, ignore) then
							best, bestScore = { frame = frame, zoom = zoom, lift = lift }, score
						end
					elseif miss < closestMiss and seesAll(position, sightTargets, ignore) then
						closest, closestMiss = { frame = frame, zoom = zoom, lift = lift }, miss
					end
				end
			end
		end
		zoom += FRAME.ZoomStep
		if math.floor(zoom) % 6 == 0 then
			task.wait() -- (a few thousand cameras a frame at most: no hitch)
		end
	end
	return best or closest -- (nothing fits exactly: the nearest miss)
end

local framing = 0
local function frameBlock(character: Model, root: BasePart)
	if not UIKit.TouchLayout() then
		return
	end
	framing += 1
	local mine = framing
	local current = character:FindFirstChildOfClass("Humanoid")
	if current then
		current.CameraOffset = Vector3.zero -- (a lift from an earlier arrival)
	end
	local view
	local waited = 0
	repeat
		view = IceBlocks.View(player:GetAttribute("PlotIndex") or 0)
		if view and view.present and view.block then
			break
		end
		waited += task.wait(0.1)
	until waited > FRAME.WaitForBlock or mine ~= framing
	-- (the server puts the character down a little above the ground: frame once it stands, as the camera follows it)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local fell = 0
	while humanoid and humanoid.FloorMaterial == Enum.Material.Air and fell < 2 and mine == framing do
		fell += task.wait()
	end
	task.wait(0.1)
	if not (view and view.present and view.block and humanoid) or mine ~= framing or not root.Parent then
		return
	end
	local bandTop, bandBottom = freeBand()
	if not (bandTop and bandBottom) or bandBottom - bandTop < 40 then
		return
	end
	local best = bestFraming(root, view, bandTop, bandBottom)
	if not best then
		return
	end
	humanoid.CameraOffset = Vector3.new(0, best.lift, 0)
	Workspace.CurrentCamera.CFrame = best.frame
	zoomTo(best.zoom)
	-- the lift goes once the player walks away (or the next arrival frames again)
	local arrival = root.Position
	while mine == framing and root.Parent and (root.Position - arrival).Magnitude < FRAME.LeaveDistance do
		task.wait(0.2)
	end
	if mine ~= framing or not humanoid.Parent then
		return
	end
	local from, start = humanoid.CameraOffset, os.clock()
	while mine == framing and humanoid.Parent do
		local t = math.min(1, (os.clock() - start) / FRAME.LeaveSeconds)
		humanoid.CameraOffset = from:Lerp(Vector3.zero, t * t * (3 - 2 * t))
		if t >= 1 then
			break
		end
		task.wait()
	end
end

-- Touch screens: your own plot's entrance arch (and its Christmas lights) fades while the camera is at or past it and
-- you're in your plot, so its beam and the long icicles in its middle never hang across your ice (the framing above
-- often puts the camera just outside the arch). The arch's meshes can't be raycast (CanQuery off), so it goes by the
-- camera's place: plot space +Z is the open front, the arch stands on its edge (MapConfig.PlotSize / 2).
local ARCH_FADE = {
	From = 6, -- studs inside the arch's line where the fade starts...
	To = 1, -- ...and is full
	Transparency = 0.85, -- (LocalTransparencyModifier: a ghost of it stays)
	Speed = 6, -- per second, easing to its target
}
local archFade = 0
local function archParts(index: number): { BasePart }
	local parts = {}
	local plot = Workspace:FindFirstChild("Plots") and Workspace.Plots:FindFirstChild("Plot" .. index)
	local christmas = Workspace:FindFirstChild("Christmas") and Workspace.Christmas:FindFirstChild("Plot" .. index)
	for _, holder in { plot and plot:FindFirstChild("ArchLook", true), christmas and christmas:FindFirstChild("GateDecor") } do
		for _, part in if holder then holder:GetDescendants() else {} do
			if part:IsA("BasePart") then
				table.insert(parts, part)
			end
		end
	end
	return parts
end
RunService.RenderStepped:Connect(function(dt)
	local index = player:GetAttribute("PlotIndex")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local want = 0
	if typeof(index) == "number" and root and UIKit.TouchLayout() then
		local plotFrame = MapConfig.PlotCFrame(index)
		local edge = MapConfig.PlotSize / 2
		local camera = plotFrame:PointToObjectSpace(Workspace.CurrentCamera.CFrame.Position)
		local me = plotFrame:PointToObjectSpace(root.Position)
		if me.Z < edge and math.abs(me.X) < edge and math.abs(camera.X) < edge then
			want = math.clamp((camera.Z - (edge - ARCH_FADE.From)) / (ARCH_FADE.From - ARCH_FADE.To), 0, 1)
		end
	end
	if want == 0 and archFade == 0 then
		return
	end
	archFade = if want > archFade then math.min(want, archFade + dt * ARCH_FADE.Speed) else math.max(want, archFade - dt * ARCH_FADE.Speed)
	for _, part in archParts(index) do
		part.LocalTransparencyModifier = archFade * ARCH_FADE.Transparency
	end
end)

local function watch(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not root then
		return
	end
	-- a jump of more than 30 studs in one step is the server moving us (spawn, Home)
	local last = root.Position
	task.spawn(function()
		while character.Parent do
			local now = root.Position
			if (now - last).Magnitude > 30 then
				behind(root)
				task.spawn(frameBlock, character, root)
			end
			last = now
			task.wait()
		end
	end)
end

player.CharacterAdded:Connect(watch)
if player.Character then
	task.spawn(watch, player.Character)
end
