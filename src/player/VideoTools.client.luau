--[[
VideoTools (client, Studio only): the debug menu's Video section on your screen (the server's VideoService sends
GameEvent "VideoHud", "VideoCamera" and "VideoShot").
  - The HUD: "Hide" hides every screen of the game and Roblox's own (chat, player list, the top bar...), and keeps them
    hidden as new ones appear (banners, toasts), until "Show". The debug menu itself stays: F2 still opens it (its DEBUG
    button is hidden too). The storyboard shots also use "Game" (the game's own HUD, without the DEBUG and ADMIN buttons
    or Roblox's bars), "Moments" (only the banners), "Reveal" (only the roulette reveal's overlay) and "Window" (only
    the shot's Window, e.g. the Luck window: OpenLuck opens it on that tab).
  - Camera moves (VideoPaths): the camera follows the move smoothly and holds its last frame, so a recording never
    snaps back mid-shot; "Stop" gives the camera back (or another move takes over).
  - The store video's storyboard shots (VideoShots): the character placed, your name hidden (your rank tag, your plot's
    name boards and Masterwork plates), the HUD mode, the scripted camera, the taps
    (through TapInput's VideoTap, exactly as clicks), the quick reveal forced for shot 3, a white sync flash at
    VideoShots.FlashAt, the mouse pointer hidden, and every game sound logged (Audio.StartLog) with the music's volume
    each frame. The take's log stays in the BindableFunction VideoTakeLog (under this script) for the recorder
    (tools/record_video_shots.py): { Shot, Zero = os.clock() at t = 0, Events, Music = { { At, Name, Volume } },
    Groups = { Music, SFX } }. Every text the reveal's overlay shows is logged too (a Mark "Text": { Name, Text }), so
    an edit can quote the "1 in X" the game really showed. A ShowPet shot builds that pet in the world with the game's
    own pet looks (PetLooks, PetVariants: what an owned one looks like), standing still for the camera to turn round.
  - The frame code (the recorder's privacy guard, tools/record_video_shots.py): VideoFrameCode, 13 small squares in the
    viewport's bottom-left corner (the first white, the last black, the 11 between the rendered frame's number), drawn
    on every frame while the recorder has it on; every recorded frame must carry it, or the take is deleted unviewed.
    The editors cover it (ffmpeg's delogo).
  - A shot's Attacks: at each time, that building's next attack on your plot starts (BuildingAttacks.FireNow, as the
    Swing Lab's "now" buttons): the attack itself is the game's own.
Nothing here is saved: leaving Play resets it all.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

if not RunService:IsStudio() then
	return
end

local Audio = require(ReplicatedStorage.Audio)
local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local PetLooks = require(ReplicatedStorage.Pets.PetLooks)
local MapConfig = require(ReplicatedStorage.MapConfig)
local VideoPaths = require(ReplicatedStorage.VideoPaths)
local VideoShots = require(ReplicatedStorage.VideoShots)
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local RescueReveal = require(script.Parent:WaitForChild("RescueReveal"))
local SwingRules = require(ReplicatedStorage.SwingRules)
local Effects = require(script.Parent:WaitForChild("Effects"))
local BuildingAttacks = require(script.Parent:WaitForChild("BuildingAttacks"))
local LightingConfig = require(ReplicatedStorage.LightingConfig)
local PetVariants = require(script.Parent:WaitForChild("PetVariants"))

local player = Players.LocalPlayer
local KEEP_SHOWN = { DebugMenu = true, VideoSync = true, VideoFrameCode = true } -- (the menu's window: F2 still opens it; the sync flash; the frame code)
local EDGE_BUTTONS = { { "DebugMenu", "DebugButton" }, { "AdminWindow", "AdminButton" } }

-- ---------------------------------------------------------------- the HUD

local mode = "Show" -- "Show", "Hide", "Game", "Moments", "Reveal" or "Window"
local keepWindow = nil -- ("Window": the one screen kept)
local was = {} -- [ScreenGui] = Enabled before hiding

-- (never in a store video: a Robux price or a paid boost's timer; Roblox's rules allow in-game UI but no prices or
-- promotions)
local NOT_IN_VIDEO_SCREENS = { ShatterOffer = true }
local NOT_IN_VIDEO_PARTS = { "LuckPotionChip", "ServerLuckChip" }

local function hides(gui: Instance): boolean
	if not gui:IsA("ScreenGui") or KEEP_SHOWN[gui.Name] then
		return false
	end
	return mode == "Hide" or (mode == "Moments" and gui.Name ~= "Banners") or (mode == "Game" and NOT_IN_VIDEO_SCREENS[gui.Name] == true)
		or (mode == "Reveal" and gui.Name ~= "RouletteReveal") or (mode == "Window" and gui.Name ~= keepWindow)
end

local function hideOne(gui)
	if hides(gui) and was[gui] == nil then
		was[gui] = gui.Enabled
		gui.Enabled = false
	end
end

local function edgeButtons(): { GuiObject }
	local list = {}
	for _, pair in EDGE_BUTTONS do
		local gui = player.PlayerGui:FindFirstChild(pair[1])
		local button = gui and gui:FindFirstChild(pair[2], true)
		if button and button:IsA("GuiObject") then
			table.insert(list, button)
		end
	end
	return list
end

local function setHud(newMode: string)
	if newMode == mode then
		return
	end
	-- (everything back as it was, then the new mode's hiding)
	for gui, enabled in was do
		if gui.Parent then
			gui.Enabled = enabled
		end
	end
	table.clear(was)
	mode = newMode
	local show = mode == "Show"
	for _, gui in player.PlayerGui:GetChildren() do
		hideOne(gui)
	end
	for _, button in edgeButtons() do
		button.Visible = show
	end
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, show)
	pcall(StarterGui.SetCore, StarterGui, "TopbarEnabled", show)
end

player.PlayerGui.ChildAdded:Connect(function(gui)
	hideOne(gui)
end)
-- (a window or banner script may switch its screen back on, ActionMenu shows its edge button again: keep them off)
RunService.Heartbeat:Connect(function()
	if mode == "Show" then
		return
	end
	for gui in was do
		if gui.Parent and gui.Enabled then
			gui.Enabled = false
		end
	end
	for _, button in edgeButtons() do
		button.Visible = false
	end
	local hud = player.PlayerGui:FindFirstChild("HUD")
	for _, name in NOT_IN_VIDEO_PARTS do
		local part = hud and hud:FindFirstChild(name, true)
		if part and part:IsA("GuiObject") and part.Visible then
			part.Visible = false
		end
	end
end)
task.spawn(function()
	while true do
		task.wait(0.25)
		if mode ~= "Show" then
			for _, gui in player.PlayerGui:GetChildren() do
				hideOne(gui)
			end
		end
	end
end)

ClientState.Event("VideoHud", function(payload)
	setHud(if type(payload) == "table" and payload.Show == true then "Show" else "Hide")
end)

-- ---------------------------------------------------------------- camera moves

local playing = nil -- the move being played: { stop = function }

local function places()
	local plotIndex = player:GetAttribute("PlotIndex") or 1
	local folder = Workspace:FindFirstChild("ClientIce")
	local view = folder and folder:FindFirstChild("IceView" .. tostring(plotIndex))
	local block = view and view:FindFirstChild("IceBlock")
	local base = MapConfig.BlockBase(plotIndex)
	local centre = if block then block.Position else base.Position + Vector3.new(0, 7, 0)
	-- the plot's open front faces the plaza (the middle of the map)
	local front = Vector3.new(-centre.X, 0, -centre.Z)
	local look = Workspace.CurrentCamera.CFrame.Position - centre
	return {
		Block = centre,
		Front = if front.Magnitude > 1 then front.Unit else Vector3.zAxis,
		Plaza = Vector3.new(0, MapConfig.Ground, 0),
		Ground = MapConfig.Ground,
		StartYaw = math.atan2(look.X, look.Z),
	}
end

local function play(move: string, seconds: number?)
	if playing then
		playing.stop()
	end
	if move == "Stop" then
		return
	end
	local spec = VideoPaths.Get(move)
	if not spec then
		return
	end
	local camera = Workspace.CurrentCamera
	local at = places()
	local length = seconds or spec.Seconds
	local started = os.clock()
	local name = "VideoCamera" .. tostring(math.random(1, 1e6))
	local me = {}
	function me.stop()
		RunService:UnbindFromRenderStep(name)
		camera.CameraType = Enum.CameraType.Custom
		if playing == me then
			playing = nil
		end
	end
	playing = me
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, function()
		local t = (os.clock() - started) / length
		local position, lookAt = VideoPaths.At(move, math.min(t, 1), at)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(position, lookAt) -- (at the end it holds the last frame, until Stop)
	end)
end

ClientState.Event("VideoCamera", function(payload)
	if type(payload) == "table" and type(payload.Move) == "string" then
		play(payload.Move, if type(payload.Seconds) == "number" then payload.Seconds else nil)
	end
end)

-- ---------------------------------------------------------------- the storyboard shots (VideoShots)

local takeLog = Instance.new("BindableFunction")
takeLog.Name = "VideoTakeLog"
local lastTake = nil
takeLog.OnInvoke = function()
	return lastTake
end
takeLog.Parent = script

local syncGui = Instance.new("ScreenGui")
syncGui.Name = "VideoSync"
syncGui.DisplayOrder = 100000
syncGui.IgnoreGuiInset = true
syncGui.ScreenInsets = Enum.ScreenInsets.None
syncGui.ResetOnSpawn = false
syncGui.Enabled = false
local white = Instance.new("Frame")
white.Size = UDim2.fromScale(1, 1)
white.BackgroundColor3 = Color3.new(1, 1, 1)
white.BorderSizePixel = 0
white.Parent = syncGui
syncGui.Parent = player.PlayerGui

-- the frame code (tools/record_video_shots.py's CODE: keep the two in step)
local CODE_BITS, CODE_SQ, CODE_PITCH, CODE_MARGIN, CODE_X, CODE_BOTTOM = 13, 6, 8, 3, 2, 2
local codeGui = Instance.new("ScreenGui")
codeGui.Name = "VideoFrameCode"
codeGui.DisplayOrder = 200000 -- (over the sync flash too)
codeGui.IgnoreGuiInset = true
codeGui.ScreenInsets = Enum.ScreenInsets.None
codeGui.ResetOnSpawn = false
codeGui.Enabled = false
local codeStrip = Instance.new("Frame")
codeStrip.Name = "Strip"
codeStrip.BorderSizePixel = 0
codeStrip.BackgroundColor3 = Color3.new(0, 0, 0)
codeStrip.AnchorPoint = Vector2.new(0, 1)
codeStrip.Position = UDim2.new(0, CODE_X, 1, -CODE_BOTTOM)
codeStrip.Size = UDim2.fromOffset(2 * CODE_MARGIN + (CODE_BITS - 1) * CODE_PITCH + CODE_SQ, 2 * CODE_MARGIN + CODE_SQ)
codeStrip.Parent = codeGui
local codeSquares = {}
for i = 0, CODE_BITS - 1 do
	local square = Instance.new("Frame")
	square.BorderSizePixel = 0
	square.Size = UDim2.fromOffset(CODE_SQ, CODE_SQ)
	square.Position = UDim2.fromOffset(CODE_MARGIN + i * CODE_PITCH, CODE_MARGIN)
	square.BackgroundColor3 = if i == 0 then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
	square.Parent = codeStrip
	codeSquares[i] = square
end
codeGui.Parent = player.PlayerGui
local codeFrame = 0
RunService:BindToRenderStep("VideoFrameCode", Enum.RenderPriority.Last.Value, function()
	if not codeGui.Enabled then
		return
	end
	codeFrame = (codeFrame + 1) % 2048
	for bit = 1, 11 do
		local on = bit32.extract(codeFrame, bit - 1) == 1
		codeSquares[bit].BackgroundColor3 = if on then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
	end
end)

-- The sun's direction for a look (its preset's ClockTime and latitude, read without waiting for the look to arrive: set
-- and put back inside one frame, so nothing is drawn with it)
local function sunFor(look: string?): Vector3?
	local preset = look and LightingConfig.Presets and LightingConfig.Presets[look]
	local values = preset and (preset.Lighting or preset)
	if not values or type(values.ClockTime) ~= "number" then
		return nil
	end
	local clock, latitude = Lighting.ClockTime, Lighting.GeographicLatitude
	Lighting.ClockTime = values.ClockTime
	Lighting.GeographicLatitude = values.GeographicLatitude or latitude
	local sun = Lighting:GetSunDirection()
	Lighting.ClockTime, Lighting.GeographicLatitude = clock, latitude
	return sun
end

local running = nil -- the shot being played: { stop = function }

local function blockView()
	local plotIndex = player:GetAttribute("PlotIndex") or 1
	local folder = Workspace:FindFirstChild("ClientIce")
	local view = folder and folder:FindFirstChild("IceView" .. tostring(plotIndex))
	return view and view:FindFirstChild("IceBlock")
end

-- the ground under a point (the plot's own floors and the terrain; nothing of the character's or the ice's)
local function groundAt(position: Vector3): number
	local params = RaycastParams.new()
	local ignore = { player.Character }
	for _, name in { "ClientIce", "ClientEffects", "PetFollow", "Pets" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	local hit = Workspace:Raycast(position + Vector3.new(0, 40, 0), Vector3.new(0, -120, 0), params)
	return if hit then hit.Position.Y else MapConfig.Ground
end

local function standAt(position: Vector3, facing: Vector3)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		return
	end
	local y = groundAt(position) + humanoid.HipHeight + root.Size.Y / 2
	local spot = Vector3.new(position.X, y, position.Z)
	local ahead = Vector3.new(facing.X, 0, facing.Z)
	character:PivotTo(CFrame.lookAt(spot, spot + (if ahead.Magnitude > 1e-3 then ahead.Unit else -Vector3.zAxis)))
	root.AssemblyLinearVelocity = Vector3.zero
end

local function runShot(n: number, startsAt: number)
	local shot = VideoShots.Get(n)
	if not shot then
		return
	end
	if running then
		running.stop()
	end
	if playing then
		playing.stop()
	end
	local camera = Workspace.CurrentCamera
	local zero = os.clock() + (startsAt - Workspace:GetServerTimeNow()) -- (os.clock() at t = 0)
	local me = { alive = true }
	running = me
	local musicSamples = {}
	local bindName = "VideoShot" .. tostring(math.random(1, 1e6))
	local connections = {}
	local function clockT(): number
		return os.clock() - zero
	end
	local function at(t: number, callback)
		task.delay(math.max(0, zero + t - os.clock()), function()
			if me.alive then
				callback()
			end
		end)
	end

	-- your own name stays out of the video: your rank tag and your plot's name boards (put back after)
	local namesOff = {}
	local plotModel = Workspace:FindFirstChild("Plots") and Workspace.Plots:FindFirstChild("Plot" .. tostring(player:GetAttribute("PlotIndex") or 0))
	local function namesMe(gui: Instance): boolean
		for _, label in gui:GetDescendants() do
			if label:IsA("TextLabel") and (string.find(label.Text, player.Name, 1, true) or string.find(label.Text, player.DisplayName, 1, true)) then
				return true
			end
		end
		return false
	end
	-- ...and anywhere else in the world (the plaza's leaderboards, the Hall of Fame's plates), and the debug dummy plots'
	-- "Dummy N" signs (no real server has them): only that line goes. Again once the dummy plots have arrived.
	local labelsOff = {}
	local function hideLabels()
		for _, label in Workspace:GetDescendants() do
			if label:IsA("TextLabel") and label.Visible and (string.find(label.Text, player.Name, 1, true)
				or string.find(label.Text, player.DisplayName, 1, true) or string.match(label.Text, "^Dummy %d")) then
				label.Visible = false
				table.insert(labelsOff, label)
			end
		end
	end
	hideLabels()
	at(-VideoShots.Handle + 0.3, hideLabels)
	for _, holder in { player.Character, plotModel } do
		for _, gui in if holder then holder:GetDescendants() else {} do
			local onBoard = gui:IsA("SurfaceGui") and gui.Parent and string.find(gui.Parent.Name, "NameBoard") ~= nil
			local tag = gui:IsA("BillboardGui") and (holder == player.Character or namesMe(gui)) -- (your rank tag, "<you>'s Masterwork")
			if (tag or onBoard) and gui.Enabled then
				gui.Enabled = false
				table.insert(namesOff, gui)
			end
		end
	end

	Audio.StartLog()
	keepWindow = shot.Window
	setHud(shot.Hud)
	UserInputService.MouseIconEnabled = false
	camera.FieldOfView = shot.Fov or 70
	if shot.Reveal then
		RescueReveal.ForceNext = shot.Reveal
	end

	-- where things are: the plot's frame, the block (plot space), the pads (plot space)
	local plotIndex = player:GetAttribute("PlotIndex") or 1
	local plotFrame = MapConfig.PlotCFrame(plotIndex)
	local block = blockView()
	local waited = 0
	while not block and waited < 3 do
		waited += task.wait(0.1)
		block = blockView()
	end
	local blockLocal = if block then plotFrame:PointToObjectSpace(block.Position) else Vector3.new(0, 8, 0)
	local blockSize = if block then block.Size else Vector3.new(12, 12, 12)
	local pads = {}
	for _, building in BuildingConfig.Buildings do
		pads[building.Id] = Vector3.new(building.Pad.X, 0, building.Pad.Z)
	end
	local blockWorld = plotFrame:PointToWorldSpace(blockLocal)
	local sunWorld = sunFor(shot.Look)
	local sunLocal = if sunWorld then plotFrame:VectorToObjectSpace(sunWorld) else nil

	-- the held tool's strike distance (the server may still be swapping the tool for the shot's: wait for its tier)
	local function heldTool(): Instance?
		return player.Character and player.Character:FindFirstChild("IceTool")
	end
	local toolWait = 0
	while shot.Tool and toolWait < 2 and not (heldTool() and heldTool():GetAttribute("Tier") == shot.Tool) do
		toolWait += task.wait(0.1)
	end
	local tool = heldTool()
	local family, tier = tool and tool:GetAttribute("Family"), tool and tool:GetAttribute("Tier")
	local strike = SwingRules.StrikeDistance(if type(family) == "string" then family else nil, if type(tier) == "number" then tier else nil)

	-- the character
	if shot.Character == "Ring" then
		local spot = plotFrame:PointToWorldSpace(VideoShots.RingSpot(blockSize, strike))
		standAt(spot, blockWorld - spot)
	elseif shot.Character == "Away" then
		local spot = plotFrame:PointToWorldSpace(VideoShots.Away(n))
		standAt(spot, blockWorld - spot)
	elseif shot.Character == "Showcase" then
		standAt(shot.StandAt, shot.FaceTo - shot.StandAt)
	elseif shot.Character == "Walk" then
		standAt(shot.WalkFrom, shot.WalkTo - shot.WalkFrom)
		at(shot.WalkAt, function()
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid:MoveTo(Vector3.new(shot.WalkTo.X, groundAt(shot.WalkTo), shot.WalkTo.Z))
			end
		end)
	end

	-- a pet to show (ShowPet): built where it stands, still, with its variant's look and its idle animation
	local showcase = nil
	if shot.ShowPet then
		local creatureId, variantId = shot.ShowPet.Creature, shot.ShowPet.Variant
		local spot = shot.PetAt or shot.StandAt
		local ground = Vector3.new(spot.X, groundAt(spot), spot.Z)
		local facing = Vector3.new(shot.FaceTo.X - spot.X, 0, shot.FaceTo.Z - spot.Z).Unit
		local model = PetLooks.Build(creatureId, CFrame.lookAt(ground, ground + facing), PetVariants.BuildLook(variantId, false),
			{ Strip = true, KeepTwin = PetVariants.KeepsTwin(variantId) })
		if model then
			local variant = PetVariants.Apply(model, creatureId, variantId, CreatureConfig.PetSize(creatureId))
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
				end
			end
			model.Name = "VideoShowcase"
			model.Parent = Effects.Folder()
			for _, emitter in if variant then variant.emitters else {} do
				emitter.Enabled = true
			end
			local animator = PetLooks.Animator(model, creatureId)
			if animator then
				animator:Play("Idle", true, 0)
			end
			local box, boxSize = model:GetBoundingBox()
			showcase = { model = model, variant = variant, animator = animator, centre = box.Position, size = boxSize, look = facing }
		end
	end

	-- the camera: scripted, or the game's own (shot 6: just set behind you to start)
	local heading = if shot.WalkTo then Vector3.new(shot.WalkTo.X - shot.WalkFrom.X, 0, shot.WalkTo.Z - shot.WalkFrom.Z).Unit else nil
	local function scripted(t: number): CFrame?
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local position, lookAt = VideoShots.Camera(n, t, {
			Block = blockLocal, BlockSize = blockSize, Pads = pads, Strike = strike, Sun = sunLocal,
			Walker = if root then root.Position else Vector3.zero, Heading = heading,
			Pet = showcase and showcase.centre, PetSize = showcase and showcase.size, PetLook = showcase and showcase.look,
		})
		if not position then
			return nil
		end
		if VideoShots.Space(n) == "Plot" then
			position, lookAt = plotFrame:PointToWorldSpace(position), plotFrame:PointToWorldSpace(lookAt)
		end
		return CFrame.lookAt(position, lookAt)
	end
	if scripted(-VideoShots.Handle) then
		RunService:BindToRenderStep(bindName, Enum.RenderPriority.Camera.Value + 1, function()
			local frame = scripted(clockT())
			if frame then
				camera.CameraType = Enum.CameraType.Scriptable
				camera.CFrame = frame
			end
		end)
	else
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		camera.CameraType = Enum.CameraType.Custom
		if root then
			local flat = Vector3.new(blockWorld.X - root.Position.X, 0, blockWorld.Z - root.Position.Z).Unit
			local side = flat:Cross(Vector3.yAxis)
			camera.CFrame = CFrame.lookAt(root.Position - flat * 13 + side * 2.5 + Vector3.new(0, 5.5, 0), blockWorld + Vector3.new(0, 1, 0))
		end
	end

	-- the taps, the sync flash, the music's volume each frame
	for _, t in shot.Taps or {} do
		at(t, function()
			local tapper = player.PlayerScripts:FindFirstChild("TapInput")
			local event = tapper and tapper:FindFirstChild("VideoTap")
			local target = blockView()
			if event and target then
				local point = camera:WorldToScreenPoint(target.Position)
				Audio.Mark("Tap", { T = clockT() })
				event:Fire(Vector2.new(point.X, point.Y))
			end
		end)
	end
	for _, cue in shot.Attacks or {} do
		at(cue[1], function()
			Audio.Mark("Attack", { Building = cue[2], T = clockT(), Started = BuildingAttacks.FireNow(cue[2]) })
		end)
	end
	at(VideoShots.FlashAt, function()
		syncGui.Enabled = true
		Audio.Mark("Flash", { T = clockT() })
		task.delay(VideoShots.FlashSeconds, function()
			syncGui.Enabled = false
		end)
	end)
	if showcase then
		local lastVariant = 0
		table.insert(connections, RunService.RenderStepped:Connect(function(dt)
			if showcase.animator then
				pcall(showcase.animator.Step, showcase.animator, dt)
			end
			local now = os.clock()
			if showcase.variant and now - lastVariant > 0.05 then
				lastVariant = now
				showcase.variant.Step(now)
			end
		end))
	end
	if shot.OpenLuck then
		at(0.1, function()
			local window = player.PlayerScripts:FindFirstChild("LuckWindow")
			local open = window and window:FindFirstChild("LuckPreview")
			if open then
				open:Fire(nil, shot.OpenLuck)
			end
		end)
	end
	-- every text the reveal's overlay shows, logged as it changes ("1 in X", the title, the ladder's words, the name)
	local function watchTexts(gui: Instance)
		local function watch(label: Instance)
			if label:IsA("TextLabel") then
				local function logText()
					if label.Text ~= "" then
						Audio.Mark("Text", { Name = label.Name, Text = label.Text, T = clockT() })
					end
				end
				logText()
				table.insert(connections, label:GetPropertyChangedSignal("Text"):Connect(logText))
			end
		end
		for _, label in gui:GetDescendants() do
			watch(label)
		end
		table.insert(connections, gui.DescendantAdded:Connect(watch))
	end
	table.insert(connections, player.PlayerGui.ChildAdded:Connect(function(gui)
		if gui.Name == "RouletteReveal" then
			watchTexts(gui)
		end
	end))
	table.insert(connections, RunService.Heartbeat:Connect(function()
		local loudest, volume = nil, 0
		for _, sound in SoundService:GetChildren() do
			if sound:IsA("Sound") and string.sub(sound.Name, 1, 6) == "Music_" and sound.IsPlaying and sound.Volume > volume then
				loudest, volume = sound.Name, sound.Volume
			end
		end
		table.insert(musicSamples, { At = os.clock(), Name = loudest or "", Volume = volume })
	end))

	function me.stop()
		if not me.alive then
			return
		end
		me.alive = false
		RunService:UnbindFromRenderStep(bindName)
		for _, connection in connections do
			connection:Disconnect()
		end
		syncGui.Enabled = false
		if showcase then
			showcase.model:Destroy()
		end
		for _, gui in namesOff do
			gui.Enabled = true
		end
		for _, label in labelsOff do
			label.Visible = true
		end
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = 70
		UserInputService.MouseIconEnabled = true
		lastTake = {
			Shot = n, Zero = zero, Events = Audio.TakeLog(), Music = musicSamples,
			Groups = { Music = Audio.Group("Music").Volume, SFX = Audio.Group("SFX").Volume },
		}
		if running == me then
			running = nil
		end
	end
	at(shot.Seconds + VideoShots.Tail + 0.3, me.stop)
end

ClientState.Event("VideoShot", function(payload)
	if type(payload) == "table" and type(payload.Shot) == "number" and type(payload.StartsAt) == "number" then
		task.spawn(runShot, payload.Shot, payload.StartsAt)
	end
end)
