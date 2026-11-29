-- Pets following their owners (docs/GAME_DESIGN.md, "Pets" and "How buildings, upgrades and pets look"): every
-- client draws every player's equipped pets from their EquippedPets attribute (PetService), built at their rarity's
-- size (PetLooks; Golden ones in gold, the same size). Display only: nothing collides, so a pet never pushes or traps
-- anyone.
--  - Where: an arc behind the owner, bigger pets further back and spaced by size so none overlap; never on or in an
--    ice block (a pet whose spot falls near a block is moved out past the block's ring); the flying and floating
--    ones (the Frost Wyrm, Blizzard Phoenix and Aurora Kitsune) hover above the snow.
--  - Moving: part-built pets play Idle standing and Hop moving (their clips); the big pets move by PetMotion (flap,
--    drift, the Glacier Titan's stomps with a small snow puff on each step, effects on only). Your own pets also hop
--    when you tap and cheer when you free a creature.
--  - Seeing past them: a pet between your camera and your ice block, round the camera, or behind an open window,
--    fades to mostly see-through (LocalTransparencyModifier).
--  - Rarity: Legendary pets glow a soft amber with drifting embers; Mythic pets have a slowly shifting rainbow aura
--    and leave sparkles behind them. Reduced effects drops the particles (and the glow light).
--  - Phones: pets further than ANIMATE_DISTANCE from the camera follow but don't animate; other players' big pets
--    beyond FAR_DETAIL switch to their far version (much bigger bricks, a quarter of the triangles or less) and drop
--    their effects, their animation and all glow but the eyes; with reduced effects, other
--    players' pets show only while their owner is within REDUCED_NEAR studs of you (your own always show).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local PetLooks = require(ReplicatedStorage.Pets.PetLooks)
local UIKit = require(ReplicatedStorage.UIKit)
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local Effects = require(script.Parent:WaitForChild("Effects"))

local localPlayer = Players.LocalPlayer
local owners = {} -- [player] = { pets = { [uid] = pet }, key = json, order = { uid }, layout = { [uid] = offset } }
local ANIMATE_DISTANCE = 100 -- pets further than this from the camera aren't animated
local FAR_DETAIL = 80 -- other players' big pets further than this: no effects, no animation, only the eyes glow
local REDUCED_NEAR = 60 -- reduced effects: other players' pets show only within this many studs of you
local FADED = 0.75 -- how see-through a pet in the way gets
local BLOCK_CLEARANCE = 1.5 -- studs between a pet and an ice block's ring
local TEX = EffectsConfig.Textures

-- ---------------------------------------------------------------- the rarity effects (Legendary, Mythic)

local function addEffects(pet, rarity: string)
	local anchor = pet.model:FindFirstChild("B_body") or pet.model.PrimaryPart
	if not anchor then
		return
	end
	local size = pet.size
	local at = Instance.new("Attachment")
	at.Name = "RarityFX"
	at.Position = if anchor.Name == "B_body" then Vector3.zero else Vector3.new(0, size * 0.45, 0)
	at.Parent = anchor
	local fx = { at }
	if rarity == "Legendary" then
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 190, 90)
		light.Brightness = 0.9
		light.Range = size * 1.3
		light.Shadows = false
		light.Parent = at
		local embers = Instance.new("ParticleEmitter")
		embers.Name = "Embers"
		embers.Texture = TEX.Ember or ""
		embers.Color = ColorSequence.new(Color3.fromRGB(255, 214, 120), Color3.fromRGB(255, 140, 50))
		embers.LightEmission = 1
		embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.05), NumberSequenceKeypoint.new(1, 0) })
		embers.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		embers.Lifetime = NumberRange.new(1.4, 2.4)
		embers.Rate = 7
		embers.Speed = NumberRange.new(size * 0.15, size * 0.3)
		embers.SpreadAngle = Vector2.new(180, 180)
		embers.Acceleration = Vector3.new(0, size * 0.25, 0)
		embers.Parent = at
		pet.light, pet.emitters = light, { embers }
	elseif rarity == "Mythic" then
		local aura = Instance.new("ParticleEmitter")
		aura.Name = "Aura"
		aura.Texture = TEX.SoftGlow or ""
		aura.LightEmission = 0.8
		aura.LockedToPart = true
		aura.Size = NumberSequence.new(size * 0.75)
		aura.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(0.7, 0.72), NumberSequenceKeypoint.new(1, 1) })
		aura.Lifetime = NumberRange.new(2.5)
		aura.Rate = 1.2
		aura.Speed = NumberRange.new(0)
		aura.Rotation = NumberRange.new(0, 360)
		aura.RotSpeed = NumberRange.new(-20, 20)
		aura.Parent = at
		local trail = Instance.new("ParticleEmitter")
		trail.Name = "Sparkles"
		trail.Texture = TEX.Sparkle or ""
		trail.LightEmission = 1
		trail.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.06), NumberSequenceKeypoint.new(1, 0) })
		trail.Lifetime = NumberRange.new(0.8, 1.4)
		trail.Rate = 6
		trail.Speed = NumberRange.new(0, size * 0.05)
		trail.SpreadAngle = Vector2.new(180, 180)
		trail.Parent = at
		pet.emitters = { aura, trail }
		pet.rainbow = true
	end
	pet.fx = fx
end

-- Effects on or off (reduced effects, far away), and the Mythic aura's colour sliding round the rainbow.
local function updateEffects(pet, on: boolean, moving: boolean, now: number)
	if pet.fxOn ~= on then
		pet.fxOn = on
		for _, e in pet.emitters or {} do
			e.Enabled = on
		end
		if pet.light then
			pet.light.Enabled = on
		end
	end
	if on and pet.rainbow and pet.emitters then
		if now - (pet.hueAt or 0) > 0.15 then
			pet.hueAt = now
			local h = (now * 0.05) % 1
			local a = Color3.fromHSV(h, 0.55, 1)
			local b = Color3.fromHSV((h + 0.33) % 1, 0.55, 1)
			pet.emitters[1].Color = ColorSequence.new(a, b)
			pet.emitters[2].Color = ColorSequence.new(b, Color3.new(1, 1, 1))
			pet.emitters[2].Rate = if moving then 14 else 4
		end
	end
end

-- ---------------------------------------------------------------- the Titan's steps

local function stepPuff(position: Vector3, size: number)
	for i = 1, 4 do
		local a = i * math.pi / 2 + math.random()
		Effects.Debris({
			Size = Vector3.one * (0.25 + math.random() * 0.25) * size / 6,
			CFrame = CFrame.new(position + Vector3.new(math.cos(a), 0.2, math.sin(a)) * size * 0.06),
			Color = Color3.fromRGB(240, 250, 255),
			Material = Enum.Material.Snow,
			Velocity = Vector3.new(math.cos(a) * 5, 3 + math.random() * 3, math.sin(a) * 5),
			Life = 0.6,
		})
	end
end

-- ---------------------------------------------------------------- building pets

local function clear(state)
	for _, pet in state.pets do
		pet.model:Destroy() -- (also a model hidden out of the world: reduced effects)
	end
	table.clear(state.pets)
end

local function newPet(owner: Player, entry)
	local root = owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
	local start = if root then root.CFrame * CFrame.new(0, -2.8, 6) else CFrame.new(0, -500, 0)
	local model = PetLooks.Build(entry.CreatureId, start, if entry.Golden then "Golden" else "Normal", { Strip = true })
	if not model then
		return nil
	end
	model.Name = "Pet_" .. owner.Name .. "_" .. entry.CreatureId
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		end
	end
	model.Parent = Effects.Folder()
	local extents = model:GetExtentsSize()
	local pet = {
		model = model,
		creatureId = entry.CreatureId,
		size = CreatureConfig.PetSize(entry.CreatureId),
		radius = math.max(extents.X, extents.Z) * 0.42, -- (its footprint: wide wings count a little less)
		flying = model:GetAttribute("Flying") == true,
		big = model:GetAttribute("MeshPet") == true,
		animator = PetLooks.Animator(model, entry.CreatureId),
		clip = "Idle",
		oneShotUntil = 0,
		at = start,
		fade = 0,
		parts = {},
		glowParts = {},
		nearParts = {},
		farParts = {},
	}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and (part.Transparency < 1 or part:GetAttribute("Set") == "Far") then
			table.insert(pet.parts, part)
			local set = part:GetAttribute("Set")
			if set == "Glow" and part:GetAttribute("GlowKey") ~= "Eye" then
				table.insert(pet.glowParts, part)
			elseif set == "Far" then
				table.insert(pet.farParts, part)
			elseif set == "Normal" then
				table.insert(pet.nearParts, part)
			end
		end
	end
	if pet.animator then
		pet.animator:Play("Idle", true, 0)
		pet.animator.Time = math.random() * 2
		if pet.animator.Profile == "Titan" then
			pet.animator.OnStep = function(side)
				local foot = model:FindFirstChild("B_leg" .. side)
				if foot and pet.near and not Effects.Reduced() then
					stepPuff(Vector3.new(foot.Position.X, pet.at.Position.Y, foot.Position.Z), pet.size)
				end
			end
		end
	end
	local creature = CreatureConfig.Get(entry.CreatureId)
	if creature and (creature.Rarity == "Legendary" or creature.Rarity == "Mythic") then
		addEffects(pet, creature.Rarity)
	end
	return pet
end

-- Where each pet goes behind its owner (in the owner's space: +z is behind), worked out when the pets change:
-- smallest first, each at the first free spot of an arc that widens and steps back.
local function layout(state)
	local list = {}
	for _, uid in state.order do
		if state.pets[uid] then
			table.insert(list, state.pets[uid])
		end
	end
	table.sort(list, function(a, b)
		return a.radius < b.radius
	end)
	local placed = {}
	for _, pet in list do
		local r = pet.radius
		local spot
		for ring = 0, 8 do
			local distance = 3 + r + ring * 2.5
			for k = 0, 14 do
				local angle = math.rad(math.ceil(k / 2) * 11 * (if k % 2 == 0 then 1 else -1))
				local p = Vector3.new(math.sin(angle) * distance, 0, math.cos(angle) * distance)
				local free = true
				for _, other in placed do
					if (p - other.p).Magnitude < r + other.r + 0.6 then
						free = false
						break
					end
				end
				if free then
					spot = p
					break
				end
			end
			if spot then
				break
			end
		end
		spot = spot or Vector3.new(0, 0, 3 + r + 20)
		table.insert(placed, { p = spot, r = r })
		pet.offset = spot
	end
end

local function refresh(owner: Player)
	local state = owners[owner]
	if not state then
		state = { pets = {}, key = nil, order = {} }
		owners[owner] = state
	end
	local text = owner:GetAttribute("EquippedPets") or "[]"
	if text == state.key then
		return
	end
	state.key = text
	local ok, list = pcall(HttpService.JSONDecode, HttpService, text)
	if not ok or type(list) ~= "table" then
		list = {}
	end
	local keep = {}
	state.order = {}
	for _, entry in list do
		if type(entry) == "table" and type(entry.Uid) == "string" and type(entry.CreatureId) == "string" then
			keep[entry.Uid] = true
			table.insert(state.order, entry.Uid)
			if not state.pets[entry.Uid] then
				state.pets[entry.Uid] = newPet(owner, entry)
			end
		end
	end
	for uid, pet in state.pets do
		if not keep[uid] then
			pet.model:Destroy()
			state.pets[uid] = nil
		end
	end
	layout(state)
end

local function watch(owner: Player)
	owner:GetAttributeChangedSignal("EquippedPets"):Connect(function()
		refresh(owner)
	end)
	refresh(owner)
end

-- A one-shot clip on your own pets (Hop on a tap, Cheer on a rescue), then back to walking/idling.
local function oneShot(clip: string, seconds: number)
	local state = owners[localPlayer]
	if not state then
		return
	end
	for _, pet in state.pets do
		if pet.animator and os.clock() >= pet.oneShotUntil then
			pet.animator:Play(clip, false, 0.08)
			pet.clip = clip
			pet.oneShotUntil = os.clock() + seconds
		end
	end
end

Players.PlayerAdded:Connect(watch)
for _, owner in Players:GetPlayers() do
	watch(owner)
end
Players.PlayerRemoving:Connect(function(owner)
	local state = owners[owner]
	if state then
		clear(state)
		owners[owner] = nil
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		if math.random() < 0.5 then
			oneShot("Hop", 0.8)
		end
	end
end)
ClientState.Event("Rescue", function()
	oneShot("Cheer", 1.4)
end)

-- ---------------------------------------------------------------- what pets must keep clear of

-- The ice blocks (each client draws them: ClientIce.IceView<plot>.IceBlock), refreshed now and then.
local blocks, blocksAt, myBlock = {}, -10, nil
local function refreshBlocks(now: number)
	if now - blocksAt < 2 then
		return
	end
	blocksAt = now
	table.clear(blocks)
	myBlock = nil
	local folder = Workspace:FindFirstChild("ClientIce")
	local mine = localPlayer:GetAttribute("PlotIndex")
	for _, view in (if folder then folder:GetChildren() else {}) do
		local block = view:FindFirstChild("IceBlock")
		if block and block:IsA("BasePart") then
			-- (the ring round the ice stands 4 studs out from each face: MapConfig.BlockRing)
			table.insert(blocks, { centre = block.Position, reach = math.max(block.Size.X, block.Size.Z) * 0.72 + 4 })
			if view.Name == "IceView" .. tostring(mine) then
				myBlock = block
			end
		end
	end
end

-- A target spot moved out of any ice block's reach (a big pet never stands on or in the ice).
local function clearOfBlocks(target: Vector3, radius: number): Vector3
	for _, b in blocks do
		local flat = Vector3.new(target.X - b.centre.X, 0, target.Z - b.centre.Z)
		local need = b.reach + radius + BLOCK_CLEARANCE
		if flat.Magnitude < need then
			local dir = if flat.Magnitude > 0.01 then flat.Unit else Vector3.zAxis
			local out = b.centre + dir * need
			target = Vector3.new(out.X, target.Y, out.Z)
		end
	end
	return target
end

-- The open windows' rectangles on screen (a pet behind one fades).
local windowRects, windowsAt = {}, -10
local function refreshWindows(now: number)
	if now - windowsAt < 0.25 then
		return
	end
	windowsAt = now
	table.clear(windowRects)
	if not UIKit.AnyWindowOpen() then
		return
	end
	for _, gui in localPlayer.PlayerGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui.Enabled and string.sub(gui.Name, -6) == "Window" then
			local root = gui:FindFirstChild("Root")
			local panel = root and root:FindFirstChild("Panel")
			if panel and panel:IsA("GuiObject") and panel.Visible then
				table.insert(windowRects, { panel.AbsolutePosition, panel.AbsolutePosition + panel.AbsoluteSize })
			end
		end
	end
end

-- Should this pet fade: between the camera and your ice block, or behind an open window?
local function inTheWay(camera: Camera, centre: Vector3, radius: number): boolean
	local eye = camera.CFrame.Position
	if (centre - eye).Magnitude < radius * 1.15 then
		return true -- (the camera is inside it)
	end
	if myBlock then
		local to = myBlock.Position - eye
		local t = math.clamp((centre - eye):Dot(to) / math.max(to:Dot(to), 1e-6), 0, 1)
		if t > 0.05 and t < 0.95 and (eye + to * t - centre).Magnitude < radius * 0.85 then
			return true
		end
	end
	if #windowRects > 0 then
		local point, onScreen = camera:WorldToViewportPoint(centre)
		if onScreen then
			local inset = game:GetService("GuiService"):GetGuiInset()
			local screen = Vector2.new(point.X, point.Y) - inset
			local reach = radius / math.max(point.Z, 0.1) * camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
			for _, rect in windowRects do
				if screen.X + reach > rect[1].X and screen.X - reach < rect[2].X and screen.Y + reach > rect[1].Y and screen.Y - reach < rect[2].Y then
					return true
				end
			end
		end
	end
	return false
end

local function setFade(pet, fade: number)
	if math.abs((pet.shownFade or 0) - fade) < 0.02 then
		return
	end
	pet.shownFade = fade
	for _, part in pet.parts do
		part.LocalTransparencyModifier = fade
	end
end

-- ---------------------------------------------------------------- every frame

RunService.RenderStepped:Connect(function(dt)
	local camera = Workspace.CurrentCamera
	local now = os.clock()
	local reduced = Effects.Reduced()
	local myCharacter = localPlayer.Character
	local myRoot = myCharacter and myCharacter:FindFirstChild("HumanoidRootPart")
	refreshBlocks(now)
	refreshWindows(now)
	for owner, state in owners do
		local character = owner.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid then
			continue
		end
		-- reduced effects: someone else's pets only while they're near you
		local hidden = reduced and owner ~= localPlayer
			and (not myRoot or (root.Position - (myRoot :: BasePart).Position).Magnitude > REDUCED_NEAR)
		for _, pet in state.pets do
			local parent = if hidden then nil else Effects.Folder()
			if pet.model.Parent ~= parent then
				pet.model.Parent = parent
			end
		end
		if hidden then
			continue
		end
		local ownerDistance = (root.Position - camera.CFrame.Position).Magnitude
		local moving = root.AssemblyLinearVelocity.Magnitude > 2
		local ground = root.Position.Y - humanoid.HipHeight - root.Size.Y / 2
		local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if flatLook.Magnitude < 1e-3 then
			flatLook = Vector3.zAxis
		end
		local facing = CFrame.lookAt(root.Position, root.Position + flatLook)
		for _, uid in state.order do
			local pet = state.pets[uid]
			if not pet then
				continue
			end
			-- its spot behind the owner, kept clear of the ice; flyers hover
			local target = (facing * CFrame.new(pet.offset or Vector3.new(0, 0, 6))).Position
			target = clearOfBlocks(target, pet.radius)
			local hover = if pet.flying then pet.size * 0.22 + 1 else 0
			target = Vector3.new(target.X, ground + hover, target.Z)
			local here = pet.at.Position
			local nextPos = here:Lerp(target, math.min(1, dt * (if pet.big then 5 else 8)))
			if (target - here).Magnitude > 60 then
				nextPos = target -- teleported owner: catch up at once
			end
			local lookAt = if moving then target + flatLook * 4 else root.Position
			lookAt = Vector3.new(lookAt.X, nextPos.Y, lookAt.Z)
			pet.at = if (lookAt - nextPos).Magnitude > 0.1 then CFrame.lookAt(nextPos, lookAt) else CFrame.new(nextPos) * pet.at.Rotation
			pet.model:PivotTo(pet.at)
			-- detail by distance (other players' big pets drop theirs far away)
			local distance = (nextPos - camera.CFrame.Position).Magnitude
			local farDetail = pet.big and owner ~= localPlayer and distance > FAR_DETAIL
			pet.near = not farDetail and distance < FAR_DETAIL
			if pet.farDetail ~= farDetail then
				pet.farDetail = farDetail
				for _, part in pet.glowParts do
					part.Transparency = if farDetail then 1 else 0
				end
				if #pet.farParts > 0 then -- (the far version: a fraction of the triangles)
					for _, part in pet.nearParts do
						part.Transparency = if farDetail then 1 else 0
					end
					for _, part in pet.farParts do
						part.Transparency = if farDetail then 0 else 1
					end
				end
			end
			updateEffects(pet, not reduced and not farDetail, moving, now)
			-- in the way: fade
			local centre = nextPos + Vector3.new(0, pet.size * 0.45, 0)
			local want = if inTheWay(camera, centre, math.max(pet.radius, pet.size * 0.5)) then FADED else 0
			pet.fade += (want - pet.fade) * math.min(1, dt * 8)
			setFade(pet, pet.fade)
			-- animation
			if pet.animator and not farDetail and ownerDistance < ANIMATE_DISTANCE then
				if os.clock() >= pet.oneShotUntil then
					local want = if moving then "Hop" else "Idle"
					if pet.clip ~= want then
						pet.animator:Play(want, true, 0.2)
						pet.clip = want
					end
				end
				pcall(pet.animator.Step, pet.animator, dt)
			end
		end
	end
end)
