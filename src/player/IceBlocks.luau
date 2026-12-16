--[[
IceBlocks (client): draws every plot's ice block from the attributes the server puts on
Workspace.Plots.PlotN.Block (IceBlockService): Present, Level, Layer, CreatureId, Rarity, Hp, HpMax,
Stage (crack stage 0-4), ArriveAt, Rescued and RescueCount. Display only (docs/GAME_DESIGN.md, "The ice
block"; the look is in IceLooks):

 - the ice in its layer's look (colour, material, frost), sized by level (BlockRules.Height);
 - the creature inside: its own voxel model in the Silhouette look at 60% of the block's height;
 - its rarity glow from the moment the block arrives (a light and a soft aura; Legendary pulses,
   Mythic cycles through the rainbow);
 - the crack stages: 20% hairline cracks, 40% chunks fall off (the shape is clear), 60% the eyes show and
   blink, 80% it wiggles, the glow brightens and a heartbeat plays;
 - (the HP bar, the crack %, the level and layer and the rarity are on your HUD while you're in your plot:
   HUD.client; nothing floats above the block, where it covered the ice);
 - the next block sliding in on its sled; the shatter (shards and a crystal fountain) for everyone, and
   for the owner the rescue moment (RescueMoment);
 - the sounds (AudioConfig, SoundRules): your own block's crack stages, shatter and rescue jingle; from other plots
   only Legendary and Mythic rescue jingles, quieter, within AudioConfig.Rules.OtherPlots.MaxDistance studs. The
   buildings' hits are BuildingAttacks' (each building's own strike, mark, sound and, for the heavy ones, a jolt:
   IceBlocks.Jolt); while they're off (StudioNoBuildingAttacks) the block shudders and now and then chips instead.
IceBlocks.Hit(plotIndex, strength) makes a block shudder (your taps: TapFeedback).
IceBlocks.FinalBurst(plotIndex): your predicted final blow's contact (TapFeedback; SWING_SPEC section 10) splits your
block (IceBlockLook.CrackBurst) and shows 0 HP; the server's rescue (RescueCount) flings the pieces or the reveal holds
them; none within SwingConfig.Finisher.ConfirmSeconds plus your ping: they close back (IceBlockLook.CloseBurst; in
Studio a "[Swing] final blow not confirmed" line).
Each block also gets an invisible ring of walls (MapConfig.BlockRing) that keeps characters out of the block.
The look itself is IceBlockLook (the carved block, per layer and rarity, with the auras, chunks and shatter pieces);
the classic look below (a plain Part with Extras) only shows while the kit template is missing.
]]
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Audio = require(ReplicatedStorage.Audio)
local AudioConfig = require(ReplicatedStorage.AudioConfig)
local BlockRules = require(ReplicatedStorage.BlockRules)
local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local IceLooks = require(ReplicatedStorage.IceLooks)
local JuiceRules = require(ReplicatedStorage.JuiceRules)
local LayerConfig = require(ReplicatedStorage.LayerConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local EventRules = require(ReplicatedStorage.EventRules)
local HttpService = game:GetService("HttpService")
local PetLooks = require(ReplicatedStorage.Pets.PetLooks)
local SoundRules = require(ReplicatedStorage.SoundRules)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)
local Effects = require(script.Parent.Effects)
local IceBlockLook = require(script.Parent.IceBlockLook)
local PetFade = require(script.Parent.PetFade)

local IceBlocks = {}

local player = Players.LocalPlayer
local views = {} -- [plot] = view
local rescueListeners = {}
local container
local chipGate = SoundRules.ChipGate(AudioConfig.Rules.BuildingChip, math.random)
local lastOwnTapAt = -math.huge -- (IceBlocks.Hit on your own plot: a tap)
-- The building attacks (BuildingAttacks) show the buildings' hits; while they're off (StudioNoBuildingAttacks) a building
-- hit makes the block shudder and now and then chip, as before them.
local attacksShown = false

-- The crystal colour of a plot's owner (their ice upgrades, from their published Progress copy).
local function crystalColourOf(plot): Color3
	local owner = Players:GetPlayerByUserId(plot:GetAttribute("Owner") or 0)
	local text = owner and owner:GetAttribute("Progress")
	if type(text) == "string" then
		local ok, progress = pcall(HttpService.JSONDecode, HttpService, text)
		if ok and type(progress) == "table" and type(progress.Upgrades) == "table" then
			return IceLooks.CrystalColour(EconomyRules.IceTiersTotal(progress))
		end
	end
	return IceLooks.CrystalColour(0)
end

-- How far the camera's subject (your character, or the camera) is from a point, in studs.
local function listenerDistance(point: Vector3): number
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local from = if root then root.Position else Workspace.CurrentCamera.CFrame.Position
	return (from - point).Magnitude
end

local function containerFolder()
	if not container or not container.Parent then
		container = Instance.new("Folder")
		container.Name = "ClientIce"
		container.Parent = Workspace
	end
	return container
end

-- The invisible ring round each block (MapConfig.BlockRing): one folder for every plot's ring, so raycasts can skip it.
local ringFolder
function IceBlocks.Rings(): Folder
	if not ringFolder or not ringFolder.Parent then
		ringFolder = Instance.new("Folder")
		ringFolder.Name = "IceRings"
		ringFolder.Parent = containerFolder()
	end
	return ringFolder
end

-- A part's collision group, once the server has registered it (it replicates a moment after joining).
function IceBlocks.UseGroup(part: BasePart, group: string)
	if PhysicsService:IsCollisionGroupRegistered(group) then
		part.CollisionGroup = group
		return
	end
	task.spawn(function()
		for _ = 1, 40 do
			task.wait(0.25)
			if not part.Parent then
				return
			end
			if PhysicsService:IsCollisionGroupRegistered(group) then
				part.CollisionGroup = group
				return
			end
		end
	end)
end

local RING = MapConfig.BlockRing
local function makeRing(index: number)
	local model = Instance.new("Model")
	model.Name = "IceRing" .. index
	for _, name in { "Front", "Back", "Left", "Right" } do
		local wall = Instance.new("Part")
		wall.Name = name
		wall.Anchored = true
		wall.CanCollide, wall.CanTouch = true, false
		wall.Transparency = 1
		wall.CastShadow = false
		wall.Size = Vector3.one
		IceBlocks.UseGroup(wall, RING.Group)
		wall.Parent = model
	end
	model.Parent = IceBlocks.Rings()
	return model
end

-- The ring's walls Gap studs out from the faces of a block this size, from the ground up.
local function placeRing(view, size: Vector3)
	local ring = view.ring
	local halfX, halfZ = size.X / 2 + RING.Gap, size.Z / 2 + RING.Gap
	local t = RING.Thickness
	local y = RING.Height / 2 - (MapConfig.Mound.Height + 1) -- (view.base is the mound's top + 1)
	ring.Front.Size = Vector3.new(halfX * 2 + t * 2, RING.Height, t)
	ring.Back.Size = ring.Front.Size
	ring.Left.Size = Vector3.new(t, RING.Height, halfZ * 2)
	ring.Right.Size = ring.Left.Size
	ring.Front.CFrame = view.base * CFrame.new(0, y, -(halfZ + t / 2))
	ring.Back.CFrame = view.base * CFrame.new(0, y, halfZ + t / 2)
	ring.Left.CFrame = view.base * CFrame.new(-(halfX + t / 2), y, 0)
	ring.Right.CFrame = view.base * CFrame.new(halfX + t / 2, y, 0)
end

-- callback(plotIndex, creatureId, view) when a block shatters (RescueMoment listens for the owner's).
function IceBlocks.OnShatter(callback)
	table.insert(rescueListeners, callback)
end

-- Pieces welded to the block move with it (the shudder, the sled).
local function weldTo(block: BasePart, part: BasePart)
	part.Anchored = false
	part.Massless = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = block, part
	weld.Parent = part
	part.Parent = block
end

-- Cracks: thin white lines on the block's sides, in four groups (one per crack stage), placed by a
-- seed so a block always cracks the same way.
local CRACKS_PER_STAGE = { 6, 9, 10, 12 }
local function makeCracks(view, size: Vector3, seed: number)
	if view.cracks then
		for _, group in view.cracks do
			for _, part in group do
				part:Destroy()
			end
		end
	end
	view.cracks = {}
	local rng = Random.new(seed)
	local block = view.block
	local faces = {
		{ normal = Vector3.zAxis, right = Vector3.xAxis, half = size.Z / 2, w = size.X },
		{ normal = -Vector3.zAxis, right = -Vector3.xAxis, half = size.Z / 2, w = size.X },
		{ normal = Vector3.xAxis, right = -Vector3.zAxis, half = size.X / 2, w = size.Z },
		{ normal = -Vector3.xAxis, right = Vector3.zAxis, half = size.X / 2, w = size.Z },
		{ normal = Vector3.yAxis, right = Vector3.xAxis, half = size.Y / 2, w = size.X, top = true },
	}
	for stage, count in CRACKS_PER_STAGE do
		local group = {}
		for _ = 1, count do
			local face = faces[rng:NextInteger(1, #faces)]
			local length = size.Y * (0.12 + 0.05 * stage) * (0.6 + rng:NextNumber() * 0.8)
			local thick = 0.1 + 0.05 * stage
			local up = if face.top then Vector3.zAxis else Vector3.yAxis
			local across = rng:NextNumber(-0.42, 0.42) * face.w
			local height = if face.top then rng:NextNumber(-0.4, 0.4) * size.Z else rng:NextNumber(-0.42, 0.42) * size.Y
			local centre = face.normal * (face.half + 0.03) + face.right * across + up * height
			local angle = rng:NextNumber(-1.2, 1.2)
			local part = Instance.new("Part")
			part.Name = "Crack"
			part.Size = Vector3.new(thick, length, 0.06)
			part.Color = Color3.fromRGB(240, 252, 255)
			part.Material = Enum.Material.SmoothPlastic
			part.Transparency = 1
			local frame = CFrame.fromMatrix(centre, face.right, up)
			part.CFrame = block.CFrame * frame * CFrame.Angles(0, 0, angle)
			weldTo(block, part)
			table.insert(group, part)
		end
		view.cracks[stage] = group
	end
end

local function makeExtras(view, size: Vector3, layer: number, seed: number)
	if view.extras then
		view.extras:Destroy()
	end
	local look = IceLooks.Layers[layer] or IceLooks.Layers[1]
	local extras = Instance.new("Folder")
	extras.Name = "Extras"
	extras.Parent = view.block
	view.extras = extras
	local rng = Random.new(seed + 7)
	if look.Extra == "Bubbles" then
		for _ = 1, Effects.Count(14) do
			local bubble = Instance.new("Part")
			bubble.Shape = Enum.PartType.Ball
			bubble.Size = Vector3.one * rng:NextNumber(0.4, 1.1)
			bubble.Color = Color3.fromRGB(230, 245, 255)
			bubble.Material = Enum.Material.Glass
			bubble.Transparency = 0.45
			bubble.CFrame = view.block.CFrame * CFrame.new(rng:NextNumber(-0.42, 0.42) * size.X, rng:NextNumber(-0.45, 0.45) * size.Y, rng:NextNumber(-0.42, 0.42) * size.Z)
			weldTo(view.block, bubble)
			bubble.Parent = extras
		end
	elseif look.Extra == "Veins" or look.Extra == "InnerLight" then
		for _ = 1, 8 do
			local vein = Instance.new("Part")
			vein.Size = Vector3.new(0.18, size.Y * rng:NextNumber(0.25, 0.55), 0.18)
			vein.Color = look.VeinColor
			vein.Material = Enum.Material.Neon
			vein.Transparency = 0.2
			vein.CFrame = view.block.CFrame * CFrame.new(rng:NextNumber(-0.4, 0.4) * size.X, rng:NextNumber(-0.3, 0.3) * size.Y, rng:NextNumber(-0.4, 0.4) * size.Z)
				* CFrame.Angles(rng:NextNumber(-1, 1), rng:NextNumber(0, 6), rng:NextNumber(-1, 1))
			weldTo(view.block, vein)
			vein.Parent = extras
		end
		if look.Extra == "InnerLight" then
			local light = Instance.new("PointLight")
			light.Color = look.VeinColor
			light.Brightness = 2
			light.Range = 16
			light.Parent = view.core
			light.Name = "InnerLight"
			light:SetAttribute("Extra", true)
		end
	elseif look.Extra == "Sparkles" then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "Sparkles"
		sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkles.Rate = if Effects.Reduced() then 3 else 7
		sparkles.Lifetime = NumberRange.new(0.6, 1.2)
		sparkles.Speed = NumberRange.new(0)
		sparkles.Size = NumberSequence.new(0.6, 0)
		sparkles.LightEmission = 1
		sparkles.Color = ColorSequence.new(Color3.fromRGB(220, 250, 255))
		local attachment = Instance.new("Attachment")
		attachment.Parent = view.core
		sparkles.Parent = view.block
	end
	-- an inner light left over from the last layer goes
	if look.Extra ~= "InnerLight" then
		local old = view.core:FindFirstChild("InnerLight")
		if old then
			old:Destroy()
		end
	end
end

-- The classic look's cracks and extras go when the redesigned look takes over.
local function clearClassic(view)
	for _, group in view.cracks or {} do
		for _, part in group do
			part:Destroy()
		end
	end
	view.cracks = nil
	if view.extras then
		view.extras:Destroy()
		view.extras = nil
	end
	local inner = view.core:FindFirstChild("InnerLight")
	if inner then
		inner:Destroy()
	end
end

-- Juice (SwingConfig.Juice.Creature): off only for Studio's cost measure (StudioNoJuice).
local function juiceOn(): boolean
	return not (RunService:IsStudio() and Workspace:GetAttribute("StudioNoJuice") == true)
end

-- The frozen creature's struggle this frame (amount 0..1, JuiceRules.Struggle): it turns to glance about (a new glance
-- every LookEvery seconds, quicker as it struggles), wiggles, shakes near the end, and flinches back at your hits
-- (view.flinchAt, IceBlocks.Hit). Returns the offset to its resting pose.
local function struggle(view, amount: number, now: number, dt: number): CFrame
	local C = SwingConfig.Juice.Creature
	local flinch = 0
	if view.flinchAt then
		local age = now - view.flinchAt
		flinch = if age < C.FlinchSeconds then math.sin(age / C.FlinchSeconds * math.pi) * C.Flinch else 0
	end
	if amount <= 0 and flinch == 0 then
		view.lookYaw = 0
		return CFrame.identity
	end
	-- looking around: a new glance now and then, eased towards
	if not view.lookNext or now >= view.lookNext then
		view.lookNext = now + C.LookEvery * (1 - 0.5 * amount) * (0.7 + math.random() * 0.6)
		view.lookTarget = (math.random() * 2 - 1) * C.Look * math.min(1, 0.35 + amount)
	end
	view.lookYaw = (view.lookYaw or 0) + ((view.lookTarget or 0) * math.min(1, amount * 3) - (view.lookYaw or 0)) * math.min(1, dt * 6)
	local reduced = Effects.Reduced()
	local wiggle = C.Wiggle * amount * (if reduced then 0.5 else 1)
	local speed = C.Speed * math.pi * 2 * (0.6 + 0.4 * amount)
	local seed = view.index * 1.7
	local jitter = if reduced then 0 else C.Jitter * amount * amount
	return CFrame.new((math.random() - 0.5) * 2 * jitter, 0, (math.random() - 0.5) * 2 * jitter)
		* CFrame.Angles(math.rad(math.sin(now * speed * 1.3 + seed) * wiggle * 0.5 - flinch), math.rad(view.lookYaw + math.sin(now * speed + seed) * wiggle * 0.6),
			math.rad(math.sin(now * speed * 0.8 + seed * 2) * wiggle))
end

local function buildSilhouette(view, creatureId: string, height: number)
	if view.silhouette then
		view.silhouette.model:Destroy()
		view.silhouette = nil
	end
	local data = PetLooks.Data(creatureId)
	if not data then
		return
	end
	local model = PetLooks.Build(creatureId, view.base, "Silhouette")
	if not model then
		return
	end
	local petHeight = model:GetExtentsSize().Y
	local scale = (height * IceLooks.SilhouetteShare) / math.max(petHeight, 0.5)
	model:ScaleTo(model:GetScale() * scale) -- (ScaleTo is absolute: a big pet is built already scaled)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.CastShadow = false
		end
	end
	model.Parent = view.folder
	view.silhouette = { model = model, data = data, creatureId = creatureId, eyes = false, parts = PetFade.Parts(model), shown = nil }
end

local function makeView(plot: Model)
	local index = plot:GetAttribute("Index")
	local base = MapConfig.BlockBase(index)
	local folder = Instance.new("Folder")
	folder.Name = "IceView" .. index
	folder.Parent = containerFolder()
	local block = Instance.new("Part")
	block.Name = "IceBlock"
	block.Anchored = true
	block.Size = Vector3.new(10, 14, 10)
	block.CFrame = base
	block.CastShadow = true
	block.Parent = folder
	local core = Instance.new("Part")
	core.Name = "Core"
	core.Transparency = 1
	core.Size = Vector3.one
	core.CFrame = base
	weldTo(block, core)
	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Enabled = false
	glow.Shadows = false
	glow.Parent = core
	local aura = Instance.new("Part")
	aura.Name = "Aura"
	aura.Shape = Enum.PartType.Ball
	aura.Material = Enum.Material.Neon
	aura.Transparency = 1
	aura.Size = Vector3.one * 6
	aura.CFrame = base
	weldTo(block, aura)
	-- the sled the next block rides in on: a wooden deck on two runners, seen only while it slides
	local sled = Instance.new("Model")
	sled.Name = "Sled"
	for _, spec in {
		{ "Deck", Vector3.new(1, 0.5, 1), Vector3.new(0, 0.35, 0), Color3.fromRGB(150, 100, 60), Enum.Material.WoodPlanks },
		{ "RunnerLeft", Vector3.new(0.08, 0.3, 1.15), Vector3.new(-0.42, 0, 0.05), Color3.fromRGB(205, 215, 230), Enum.Material.Metal },
		{ "RunnerRight", Vector3.new(0.08, 0.3, 1.15), Vector3.new(0.42, 0, 0.05), Color3.fromRGB(205, 215, 230), Enum.Material.Metal },
	} do
		local piece = Instance.new("Part")
		piece.Name = spec[1]
		piece.Anchored, piece.CanCollide, piece.CanQuery, piece.CanTouch = true, false, false, false
		piece.CastShadow = false
		piece.Size = spec[2] -- (a share of the block's footprint; scaled each frame)
		piece:SetAttribute("Share", spec[2])
		piece:SetAttribute("Offset", spec[3])
		piece.Color, piece.Material = spec[4], spec[5]
		piece.Transparency = 1
		piece.Parent = sled
	end
	sled.Parent = folder
	local view = {
		plot = plot,
		index = index,
		folder = folder,
		attrs = plot:WaitForChild("Block"),
		base = base * CFrame.Angles(0, math.pi, 0), -- the creature faces the plot's open front (+Z)
		block = block,
		core = core,
		glow = glow,
		aura = aura,
		sled = sled,
		shake = 0,
		key = nil, -- level..creature: rebuild cracks and silhouette when it changes
		stage = 0,
		present = false,
		slideStart = -math.huge,
		rescueCount = plot.Block:GetAttribute("RescueCount") or 0,
		lastHp = nil,
		heartbeatAt = 0,
		ring = makeRing(index),
	}
	local height = BlockRules.Height(view.attrs:GetAttribute("Level") or 1)
	placeRing(view, Vector3.new(height * IceLooks.BlockWidthShare, height, height * IceLooks.BlockWidthShare))
	views[plot] = view
	return view
end

-- The rescue reveal (RescueReveal): revealer(view, creatureId) starts your own rescue's reveal and returns a state to
-- hold the broken block for its short build-up, or nil (the plain shatter now; the reveal plays over the screen). While
-- view.reveal is set the broken block holds on the mound at its last look (trembling: reveal.shake); IceBlocks.Break
-- ends the hold with the shatter and the next block comes straight in: it never waits for the reveal. A rescue that
-- comes while a block is still held goes to the revealer too (it breaks the held block first: nothing is lost).
local revealer = nil
function IceBlocks.SetRevealer(callback)
	revealer = callback
end

-- Predicted HP (TapFeedback): predictor(view) -> the damage of your contacts the server hasn't counted yet. Your own
-- block shows the server's HP minus it (view.shownHp), and its crack stage from that (view.shownStage): a stage
-- reached by prediction plays at the contact, and the server's matching stage doesn't play it again.
local predictor = nil
function IceBlocks.SetPredictor(callback)
	predictor = callback
end

local function shatter(view, creatureId: string, slow: number?)
	local block = view.block
	local size = block.Size
	local look = IceLooks.Layers[view.layer or 1] or IceLooks.Layers[1]
	local origin = block.Position
	IceBlockLook.Shatter(view, slow) -- (its own pre-cut pieces; the classic look's shards below only without it)
	for _ = 1, if view.look then 0 else Effects.Count(IceLooks.Particles.Shards) do
		local offset = Vector3.new((math.random() - 0.5) * size.X, (math.random() - 0.5) * size.Y, (math.random() - 0.5) * size.Z)
		local out = Vector3.new(offset.X, 0, offset.Z).Unit
		if out ~= out then
			out = Vector3.xAxis
		end
		Effects.Debris({
			Size = Vector3.new(math.random() * 1.6 + 0.6, math.random() * 1.6 + 0.6, math.random() * 0.6 + 0.3),
			CFrame = CFrame.new(origin + offset) * CFrame.Angles(math.random() * 6, math.random() * 6, 0),
			Color = look.Color,
			Material = look.Material,
			Transparency = 0.25,
			Velocity = out * (18 + math.random() * 18) + Vector3.new(0, 14 + math.random() * 16, 0),
			CanCollide = true,
			Life = 1.8,
		})
	end
	-- the crystal fountain, in the owner's crystal colour (ice upgrades: white, blue, gold)
	local crystal = crystalColourOf(view.plot)
	for i = 1, Effects.Count(IceLooks.Particles.Fountain) do
		task.delay(i * 0.02, function()
			Effects.Debris({
				Size = Vector3.one * (0.5 + math.random() * 0.4),
				CFrame = CFrame.new(origin + Vector3.new(0, size.Y * 0.3, 0)) * CFrame.Angles(0, math.random() * 6, math.rad(45)),
				Color = crystal,
				Material = Enum.Material.Neon,
				Velocity = Vector3.new((math.random() - 0.5) * 22, 34 + math.random() * 20, (math.random() - 0.5) * 22),
				CanCollide = true,
				Life = 2.2,
			})
		end)
	end
	-- the sound: your own block's shatter and jingle; another plot's jingle only for the rarest, nearby. Your own jingle
	-- and its sleigh bells wait for the reveal's fill when a reveal plays (view.revealSounds: RescueReveal plays them)
	local isMine = view.plot:GetAttribute("Owner") == player.UserId
	if isMine then
		Effects.Sound("Shatter")
	end
	local revealPlays = isMine and view.revealSounds == true
	view.revealSounds = nil
	local creature = creatureId and CreatureConfig.Get(creatureId)
	local jingle, volume = SoundRules.RescueCue(isMine, creature and creature.Rarity, listenerDistance(origin), AudioConfig.Rules.OtherPlots)
	if jingle and not revealPlays then
		task.delay(AudioConfig.Rules.JingleDelay, Audio.Play, jingle, { Volume = volume })
		-- (the Christmas event: sleigh bells with every jingle)
		if EventRules.Live("Christmas") then
			task.delay(AudioConfig.Rules.JingleDelay, Audio.Play, "SleighBells", { Volume = volume })
		end
	end
	-- a Present Block: the unwrapping pop (and its bells, even when the jingle stays quiet)
	if isMine and view.attrs:GetAttribute("RescuedPresent") == true then
		Audio.Play("PresentOpen")
		if not jingle and not revealPlays then
			Audio.Play("SleighBells")
		end
	end
	for _, callback in rescueListeners do
		task.spawn(callback, view.index, creatureId, view)
	end
end

local function update(view, dt: number)
	local attrs = view.attrs
	local isMine = view.plot:GetAttribute("Owner") == player.UserId
	-- a rescue: shatter (your own block: the reveal's cutscene first, if it plays)
	local rescues = attrs:GetAttribute("RescueCount") or 0
	if rescues ~= view.rescueCount then
		local first = view.rescueCount == nil
		view.rescueCount = rescues
		view.burstUntil = nil -- (a crack burst's pieces fly with this shatter, or hold for the reveal)
		if not first then
			local rescued = attrs:GetAttribute("Rescued")
			view.revealSounds = nil -- (a reveal that starts sets it again: the jingle is then its)
			if isMine and revealer and rescued then
				local ok, state = pcall(revealer, view, rescued)
				view.reveal = if ok then state else nil
				if not ok then
					warn("[Reveal] " .. tostring(state))
				end
			end
			if not view.reveal then
				shatter(view, rescued)
			end
		end
	end
	local reveal = view.reveal
	local present = attrs:GetAttribute("Present") == true
	-- a grand reveal keeps the next block off your screen until it ends (HideNext), then it fades in (ShowNext)
	if view.hideNext and not reveal then
		present = false
	end
	view.fadeHidden = if view.fadeInAt then math.clamp(1 - (os.clock() - view.fadeInAt) / IceLooks.NextBlockFade, 0, 1) else 0
	local level = attrs:GetAttribute("Level") or 1
	local layer = attrs:GetAttribute("Layer") or 1
	local hp = attrs:GetAttribute("Hp") or 0
	local creatureId = attrs:GetAttribute("CreatureId")
	local rarity = attrs:GetAttribute("Rarity") or "Common"
	local stage = attrs:GetAttribute("Stage") or 0
	if reveal then
		-- (the broken block, as it was: the server's attributes already describe the next one)
		present, level, layer, hp = true, view.built.level, view.built.layer, 0
		creatureId, rarity, stage = view.built.creatureId, view.built.rarity, 4
	end
	-- your own block: the predicted HP and its crack stage (SwingRules.ShownHp; the server's HP for everything else here)
	local shownHp = hp
	if isMine and present and not reveal and predictor then
		local ok, outstanding = pcall(predictor, view)
		local hpMax = attrs:GetAttribute("HpMax")
		if ok and type(outstanding) == "number" and outstanding > 0 and type(hpMax) == "number" and hpMax > 0 then
			shownHp = SwingRules.ShownHp(hp, outstanding, LayerConfig.Block.HeldHp)
			stage = math.max(stage, BlockRules.CrackStage(shownHp, hpMax))
		end
	end
	if view.burstUntil then
		if os.clock() > view.burstUntil then
			view.burstUntil = nil
			IceBlockLook.CloseBurst(view)
			if RunService:IsStudio() then
				print("[Swing] final blow not confirmed")
			end
		elseif isMine and present and not reveal then
			shownHp = 0 -- (the predicted final blow: the bar empties at the contact)
		end
	end
	-- the final blow: the block waits on its sliver for its owner's own hit (it glows and pulses: IceLooks.Ready)
	local awaiting = present and not reveal and attrs:GetAttribute("AwaitTap") == true
	view.awaitTap = awaiting
	local look = IceLooks.Layers[layer] or IceLooks.Layers[1]
	local height = BlockRules.Height(level)
	local size = Vector3.new(height * IceLooks.BlockWidthShare, height, height * IceLooks.BlockWidthShare)

	-- a new block: its look, cracks, silhouette (the redesigned look when the Studio switch picks one)
	local kitLook = IceBlockLook.Available()
	local mythic = attrs:GetAttribute("MythicBlock") == true
	local wrapped = attrs:GetAttribute("PresentBlock") == true -- (a Present Block: the Christmas event)
	local key = `{level}:{creatureId}:{layer}:{mythic}:{kitLook}:{wrapped}`
	if present and creatureId and key ~= view.key and not reveal then
		view.key = key
		view.burstUntil = nil
		view.built = { level = level, layer = layer, creatureId = creatureId, rarity = rarity }
		view.layer = layer
		view.block.Size = size
		view.block.CFrame = view.base * CFrame.new(0, height / 2 - 0.5, 0)
		placeRing(view, size)
		buildSilhouette(view, creatureId, height)
		if kitLook then
			clearClassic(view)
			-- the shape variant: random per block, the same on every client
			local variant = (level * 7 + view.index * 3 + #creatureId) % IceLooks.Variants + 1
			IceBlockLook.Build(view, height, layer, rarity, variant, mythic, wrapped)
		else
			IceBlockLook.Clear(view)
			view.glow.Parent = view.core
			makeCracks(view, size, level * 131 + #creatureId)
			makeExtras(view, size, layer, level)
		end
		view.stage = 0
	end
	if present and not view.present then
		view.slideStart = os.clock() -- the sled brings it in
	end
	view.present = present

	-- building hits: the attacks show them (BuildingAttacks: each building's own strike, sound and jolt). Without them,
	-- the block shudders a little (taps shake it harder: Hit) and on your own block, now and then a quiet chip (none just
	-- after your own tap: its sound covers it)
	if view.lastHp and hp < view.lastHp - 1e-9 and present and not reveal then
		if not attacksShown then
			view.shake = math.max(view.shake, 0.08)
			if chipGate:Allow(os.clock(), isMine, lastOwnTapAt) then
				Audio.Play("BuildingChip")
			end
		end
		-- and pops a few crystals (your own block; at most every HitCrystalSeconds)
		if isMine and os.clock() - (view.crystalPopAt or 0) >= IceLooks.HitCrystalSeconds then
			view.crystalPopAt = os.clock()
			local colour = crystalColourOf(view.plot)
			for _ = 1, Effects.Count(2) do
				Effects.Debris({
					Size = Vector3.one * 0.4,
					CFrame = view.block.CFrame * CFrame.new((math.random() - 0.5) * size.X * 0.6, size.Y * 0.35, (math.random() - 0.5) * size.Z * 0.6) * CFrame.Angles(0, 0, math.rad(45)),
					Color = colour,
					Material = Enum.Material.Neon,
					Velocity = Vector3.new((math.random() - 0.5) * 10, 14 + math.random() * 8, (math.random() - 0.5) * 10),
					Life = 0.9,
				})
			end
		end
	end
	view.lastHp = hp

	-- the crack stage moment (owner: a louder crack and a camera nudge; chunks fall at 40%). A stage never goes back on
	-- the same block (a predicted one waits for the server's)
	if present and not reveal and stage < view.stage then
		stage = view.stage
	end
	view.shownHp, view.shownStage = shownHp, stage
	if stage ~= view.stage then
		if stage > view.stage and present and not reveal then
			if isMine then
				Effects.Sound("Crack" .. math.clamp(stage, 1, 4))
				Effects.Shake(0.35, 0.25)
			end
			if view.look then
				IceBlockLook.BreakChunks(view, stage)
			elseif stage >= 2 and view.stage < 2 then
				for _ = 1, Effects.Count(5) do
					local top = view.block.CFrame * CFrame.new((math.random() - 0.5) * size.X, size.Y / 2, (math.random() - 0.5) * size.Z)
					Effects.Debris({ Size = Vector3.one * (1 + math.random() * 1.4), CFrame = top, Color = look.Color, Material = look.Material,
						Transparency = 0.2, Velocity = Vector3.new((math.random() - 0.5) * 10, 6, (math.random() - 0.5) * 10), CanCollide = true, Life = 2.5 })
				end
			end
		end
		view.stage = stage
	end

	-- where it is: on the mound, sliding in from behind, or out of sight
	view.shake = if reveal then reveal.shake or 0 else math.max(0, view.shake - dt * 5)
	local now = os.clock()
	local wobble = if view.shake > 0 then CFrame.Angles(math.rad(math.sin(now * 61) * view.shake * 2.5), 0, math.rad(math.cos(now * 53) * view.shake * 2.5)) else CFrame.identity
	local slide = math.clamp((now - view.slideStart) / IceLooks.SledSeconds, 0, 1)
	local eased = 1 - (1 - slide) ^ 3
	local sledOffset = CFrame.new(0, 0, (1 - eased) * IceLooks.SledDistance) -- (view.base is turned to face the front: +Z here is the back)
	-- a heavy building hit's jolt (IceBlocks.Jolt): pushed along the hit and back
	local jolt = CFrame.identity
	if view.jolt then
		local t = (now - view.jolt.at) / view.jolt.seconds
		if t >= 1 or reveal or not present then
			view.jolt = nil
		else
			jolt = CFrame.new(view.jolt.offset * math.sin(3 * math.pi * t) * (1 - t) ^ 2) -- (a damped spring: out, back, a small overshoot)
		end
	end
	local blockCF = jolt * view.base * sledOffset * CFrame.new(0, height / 2 - 0.5, 0) * wobble
	view.block.CFrame = blockCF
	-- the sled under it, while it slides in
	local sliding = present and slide < 1
	local footprint = Vector3.new(size.X, 1, size.Z)
	for _, piece in view.sled:GetChildren() do
		piece.Transparency = if sliding then 0 else 1
		if sliding then
			local share, offset = piece:GetAttribute("Share"), piece:GetAttribute("Offset")
			piece.Size = Vector3.new(share.X * footprint.X, share.Y, share.Z * footprint.Z)
			piece.CFrame = view.base * sledOffset * CFrame.new(offset.X * footprint.X, offset.Y - 0.6, offset.Z * footprint.Z)
		end
	end
	view.block.CanCollide = present
	view.block.Color = look.Color
	view.block.Material = look.Material
	local frost = look.Transparency + (look.Clear - look.Transparency) * (stage / 4)
	view.block.Transparency = if present and not view.look then frost else 1
	IceBlockLook.Update(view, present, stage, os.clock(), dt)

	-- cracks by stage
	for index, group in view.cracks or {} do
		local visible = present and stage >= index
		for _, part in group do
			part.Transparency = if visible then 0.15 else 1
		end
	end
	if view.extras then
		local reduced = Effects.Reduced()
		for _, part in view.extras:GetChildren() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = if present then 0 else 1
			end
		end
		-- Crystal Ice's sparkles follow the reduced-effects setting as soon as it changes
		for _, emitter in view.extras:GetDescendants() do
			if emitter:IsA("ParticleEmitter") and emitter.Name == "Sparkles" then
				emitter.Rate = if reduced then 3 else 7
			end
		end
	end

	-- the creature inside: struggles more as the HP goes (Juice: it looks around, wiggles, shakes and flinches at your
	-- hits; SwingConfig.Juice.Creature), eyes from 60% (blinking). Without the juice (StudioNoJuice): the old wiggle at 80%.
	local sil = view.silhouette
	if sil then
		local wiggle
		if juiceOn() then
			local hpMax = attrs:GetAttribute("HpMax")
			local gone = if present and type(hpMax) == "number" and hpMax > 0 then 1 - math.clamp(shownHp / hpMax, 0, 1) else 0
			wiggle = struggle(view, JuiceRules.Struggle(gone, SwingConfig.Juice.Creature), now, dt)
		else
			wiggle = if stage >= 4 then CFrame.Angles(0, math.rad(math.sin(now * 9) * 8), math.rad(math.sin(now * 13) * 5)) else CFrame.identity
		end
		local lift = if view.look then height * IceLooks.New.CreatureLift else 0.2
		sil.model:PivotTo(jolt * view.base * sledOffset * CFrame.new(0, lift, 0) * wiggle * (if present then CFrame.identity else CFrame.new(0, -500, 0)))
		-- a camera pushed into the ice never sits inside the creature: it disappears near the camera; and it turns
		-- see-through while a window is open (PetFade "Frozen")
		local centre, radius = PetFade.Sphere(sil.model)
		sil.shown = PetFade.Set(sil.parts, math.max(PetFade.Want(sil.parts, centre, radius, "Frozen"), view.fadeHidden or 0), sil.shown)
		local eyesOn = present and stage >= 3 and (now % 3.2) > 0.18
		if eyesOn ~= sil.eyes and not view.look then -- (the look's eyes glow and blink from the start)
			sil.eyes = eyesOn
			PetLooks.ShowEyes(sil.model, sil.data, eyesOn)
		end
	end

	-- the rarity glow (from the start); brighter at 80%
	local glow = IceLooks.Glow[rarity] or (if awaiting then IceLooks.Ready.Glow else nil)
	if glow and present then
		local boost = if stage >= 4 then IceLooks.GlowBoostAtStage4 else 1
		if awaiting then
			boost *= IceLooks.Ready.Boost * (0.7 + 0.3 * math.sin(now * IceLooks.Ready.PulseSpeed))
		end
		local color = glow.Color
		local brightness = glow.Brightness * boost
		if glow.Mode == "Pulse" then
			brightness *= 0.65 + 0.35 * math.sin(now * 3)
		elseif glow.Mode == "Rainbow" then
			color = Color3.fromHSV((now * 0.15) % 1, 0.75, 1)
		end
		view.glow.Enabled = true
		local scale = if view.look then IceLooks.New.LightScale else 1 -- (the look's glow does the work; the light only tints)
		view.glow.Color, view.glow.Brightness, view.glow.Range = color, brightness * scale, glow.Range * (if view.look then 0.7 else 1)
		view.aura.Color = color
		view.aura.Size = Vector3.one * height * 0.55
		view.aura.Transparency = if view.look then 1 else math.clamp(0.88 - 0.05 * brightness / glow.Brightness, 0.7, 0.92)
	else
		view.glow.Enabled = false
		view.aura.Transparency = 1
	end

	-- the heartbeat at 80% (your own block; not while it waits for your hit: its ready cue played once, HUD.client)
	if isMine and present and stage >= 4 and now >= view.heartbeatAt and not reveal and not awaiting then
		view.heartbeatAt = now + 1.1
		Effects.Sound("Heartbeat")
	end
end

-- The reveal's break: the held block shatters (slow: the pieces in slow motion) and the next block comes straight in.
function IceBlocks.Break(view, slow: number?)
	local reveal = view.reveal
	if not reveal then
		return
	end
	view.reveal = nil
	view.present = false -- (the next block slides in on its sled when it shows)
	shatter(view, reveal.creatureId, slow)
end

-- Your own rescue's jingle by the creature's rarity, with the Christmas sleigh bells (RescueReveal plays it at the
-- reveal's fill: a reveal that starts sets view.revealSounds, so the shatter leaves it out).
function IceBlocks.Jingle(creatureId: string)
	local creature = CreatureConfig.Get(creatureId)
	local jingle, volume = SoundRules.RescueCue(true, creature and creature.Rarity, 0, AudioConfig.Rules.OtherPlots)
	if jingle then
		Audio.Play(jingle, { Volume = volume })
	end
	if EventRules.Live("Christmas") then
		Audio.Play("SleighBells", { Volume = volume })
	end
end

-- The grand reveal: the next block stays invisible on your screen (the server's block is untouched: it arrives on time and
-- buildings and Auto Pick keep hitting it) until ShowNext, then fades in over IceLooks.NextBlockFade seconds (without
-- its sled ride again).
function IceBlocks.HideNext(view)
	view.hideNext = true
	view.fadeInAt = nil
end

function IceBlocks.ShowNext(view)
	if not view.hideNext then
		return
	end
	view.hideNext = nil
	if view.attrs:GetAttribute("Present") == true then
		view.present = true -- (it's already on the mound: no sled ride)
		view.fadeInAt = os.clock()
	end
end

function IceBlocks.Hidden(view): boolean
	return view ~= nil and view.hideNext == true
end

-- The block's look is built again on the next frame (a debug replay shattered a block that wasn't really broken).
function IceBlocks.Rebuild(view)
	view.key = nil
	view.present = false
end

-- Your predicted final blow's contact (TapFeedback): the crack burst, waiting for the server's rescue. False: no burst
-- (no kit look, the block not on the mound, a reveal holding it, or one already waiting).
function IceBlocks.FinalBurst(plotIndex: number): boolean
	local view = IceBlocks.View(plotIndex)
	if not view or not view.present or view.reveal or view.burstUntil then
		return false
	end
	if not IceBlockLook.CrackBurst(view) then
		return false
	end
	view.burstUntil = os.clock() + SwingConfig.Finisher.ConfirmSeconds + player:GetNetworkPing()
	return true
end

-- Whether your block's crack burst waits for the server (no finisher is predicted meanwhile).
function IceBlocks.Bursting(view): boolean
	return view ~= nil and view.burstUntil ~= nil
end

-- A tap or a building hit: the block shudders.
function IceBlocks.Hit(plotIndex: number, strength: number?, hold: number?)
	local view = IceBlocks.View(plotIndex)
	if view then
		view.shake = math.min(1, view.shake + (strength or 0.35))
		if view.plot:GetAttribute("Owner") == player.UserId then
			lastOwnTapAt = os.clock()
			view.flinchAt = lastOwnTapAt -- (the creature inside flinches: struggle)
			IceBlockLook.Hit(view, hold) -- (a tap: squash, held through the swing's hit-stop, and recover)
		end
	end
end

-- A heavy building hit (BuildingAttacks: the crane, the lava, the beam): the block is pushed `studs` along `direction`
-- (world) and springs back over `seconds`. A bigger jolt replaces a smaller one in progress; never on a held reveal.
function IceBlocks.Jolt(plotIndex: number, direction: Vector3, studs: number, seconds: number)
	local view = IceBlocks.View(plotIndex)
	if not view or not view.present or view.reveal or direction.Magnitude < 1e-3 then
		return
	end
	local now = os.clock()
	if view.jolt and now - view.jolt.at < view.jolt.seconds and view.jolt.offset.Magnitude > studs then
		return
	end
	view.jolt = { offset = direction.Unit * studs, at = now, seconds = seconds }
end

-- When your own last tap landed on your block (os.clock()): the building attacks keep quiet just after it.
function IceBlocks.LastOwnTap(): number
	return lastOwnTapAt
end

-- The building attacks show the buildings' hits (BuildingAttacks); false: the old shudder and chip instead.
function IceBlocks.SetAttacksShown(on: boolean)
	attacksShown = on
end

function IceBlocks.View(plotIndex: number)
	for plot, view in views do
		if view.index == plotIndex then
			return view
		end
	end
	return nil
end

function IceBlocks.Start()
	task.spawn(IceBlockLook.Preload)
	local plots = Workspace:WaitForChild("Plots")
	local function add(plot)
		if plot:IsA("Model") and not views[plot] then
			task.spawn(makeView, plot)
		end
	end
	plots.ChildAdded:Connect(add)
	for _, plot in plots:GetChildren() do
		add(plot)
	end
	RunService.RenderStepped:Connect(function(dt)
		PetFade.Frame(Workspace.CurrentCamera)
		for _, view in views do
			local ok, err = pcall(update, view, dt)
			if not ok then
				warn("[IceBlocks] " .. tostring(err))
			end
		end
	end)
end

return IceBlocks
