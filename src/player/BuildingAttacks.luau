--[[
BuildingAttacks (client): every building physically attacks its plot's ice block (docs/GAME_DESIGN.md, "Buildings in
detail": "How each building attacks"; AttackConfig, AttackRules). Visuals only: they follow the server's building damage
(the plot's Block attribute BuildingsOn, IceBlockService) and change nothing the server decides.

 - An attack starts at its station and travels to the block on the building's own rhythm (AttackRules.Interval: faster
   with more copies, a little early or late each time), its animation faster too (AttackRules.Speed). Tiers 1-4 fly
   the station's own working parts (AttackConfig Fly: the pick, the chisels, the bit, the wrecking ball; copies, the
   originals hidden meanwhile) or turn them towards the block (Aim: the lamp, the gun, the mirror); a dark tower (tier
   5) and a greybox stand-in build their own pieces at tower scale in the attack's colour (a spiked iron ball, a dark
   spike, a dark drill). Glow, Stream, Arc and Beam send light, fire, lava or sunlight.
 - Where it lands (AttackRules.PickFace: a face it can reach that the camera sees, never the face you tap from): a hit
   flash, a burst of particles (your own plot with full effects), a small mark that fades (capped per block), the jolt
   of a heavy hit (IceBlocks.Jolt), its sound (AttackRules.Db/Volume, the sound gate's caps), the station's hit
   sparks as it launches and the aura's flare as it lands (station.hitAt: BuildingEffects).
 - Faded stations attack smaller, quieter and slower; the fence of old Ice Pick Posts pecks now and then.
 - While the block waits for your final blow (AwaitTap): soft attacks, low on the block, no flash or jolt.
 - Paused (in-flight attacks hurry home, no impacts) while the block is away, held by a reveal, hidden for a grand
   reveal or fading back in, or while the buildings deal nothing.
 - Other players' plots within AttackConfig.Rules.OtherDistance: the motion and a flash, quieter sounds; none beyond.
   Reduced effects: the motion, the flash and a few marks, no particles.
BuildingEffects calls Attach(station) after it builds a station's effects, Detach(station) when it clears them, and
Step(dt) every frame. Studio switches (Workspace attributes): StudioNoBuildingAttacks (off: the old station-only hit
bursts, as before), StudioAttacksCost (publishes StudioAttacksMs, this script's time a frame averaged each second, and
StudioAttacksParts, JSON: its ms a frame by part: each attack kind's poses, Launch, Flashes, Marks, Move),
StudioAttackHold (a building id or "All", set on the client: its attacks freeze at their first strike, for still pictures).
In Studio it also publishes StudioAttackStrikes (JSON: strikes shown per building) each second.
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AttackConfig = require(ReplicatedStorage.AttackConfig)
local AttackRules = require(ReplicatedStorage.AttackRules)
local Audio = require(ReplicatedStorage.Audio)
local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local IceBlocks = require(script.Parent.IceBlocks)

local BuildingAttacks = {}

local player = Players.LocalPlayer
local RULES = AttackConfig.Rules
local TIMINGS = AttackConfig.Timings
local COLOURS = AttackConfig.Colours
local IS_STUDIO = RunService:IsStudio()
local UP = Vector3.yAxis

local records = {} -- [station] = record
local plotRecords = {} -- [plot Model] = { [record] = true }: each plot's records, so a quiet plot costs nothing a frame
local launchListeners = {}
local gate = AttackRules.NewSoundGate()
local impactTimes = {} -- your own plot's particle bursts in the last second
local flashes = {} -- live hit flashes { part, born, seconds, size }
local flashPool = {}
local markLists = {} -- [view] = { mark }
local markPool = {}
local strikeCounts = {} -- (Studio: strikes shown per building, StudioAttackStrikes)

local folder = Instance.new("Folder")
folder.Name = "BuildingAttacks"
folder.Parent = Workspace

function BuildingAttacks.Enabled(): boolean
	return not (IS_STUDIO and Workspace:GetAttribute("StudioNoBuildingAttacks") == true)
end

-- callback(station, isMine) as an attack leaves its station (BuildingEffects: the station's hit sparks).
function BuildingAttacks.OnLaunch(callback)
	table.insert(launchListeners, callback)
end

-- Small helpers ---------------------------------------------------------------------------------------------------

local function reduced(): boolean
	return player:GetAttribute("ReducedEffects") == true
end

local function smooth(s: number): number
	s = math.clamp(s, 0, 1)
	return s * s * (3 - 2 * s)
end

local function easeOut(s: number): number
	s = math.clamp(s, 0, 1)
	return 1 - (1 - s) * (1 - s)
end

local function easeIn(s: number): number
	s = math.clamp(s, 0, 1)
	return s * s
end

local function bezier(a: Vector3, control: Vector3, b: Vector3, s: number): Vector3
	local u = 1 - s
	return a * (u * u) + control * (2 * u * s) + b * (s * s)
end

-- The rotation that turns direction a onto direction b (both unit vectors), at most maxAngle radians of it.
local function rotationBetween(a: Vector3, b: Vector3, maxAngle: number?): CFrame
	local dot = math.clamp(a:Dot(b), -1, 1)
	local axis = a:Cross(b)
	local angle = math.acos(dot)
	if maxAngle then
		angle = math.min(angle, maxAngle)
	end
	if axis.Magnitude < 1e-5 then
		if dot > 0 then
			return CFrame.identity
		end
		axis = a:Cross(Vector3.xAxis)
		if axis.Magnitude < 1e-3 then
			axis = a:Cross(Vector3.zAxis)
		end
	end
	return CFrame.fromAxisAngle(axis.Unit, angle)
end

-- A frame at `position` whose up (+Y) is `up`.
local function upFrame(position: Vector3, up: Vector3): CFrame
	local right = up:Cross(Vector3.zAxis)
	if right.Magnitude < 1e-3 then
		right = up:Cross(Vector3.xAxis)
	end
	return CFrame.fromMatrix(position, right.Unit, up)
end

-- A texture's id, or its fallback while it has none in EffectsConfig (not uploaded yet). (A fallback chosen by
-- ContentProvider:PreloadAsync's answer was tried and dropped: in Studio it answered Failure for these new pictures
-- long after they drew fine.)
local function texture(key: string, fallback: string?): string
	return EffectsConfig.Textures[key] or (fallback and EffectsConfig.Textures[fallback]) or EffectsConfig.Placeholder
end

local function newPart(name: string, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then
		part.Shape = shape
	end
	part.Parent = folder
	return part
end

local function terrainAttachment(name: string): Attachment
	local att = Instance.new("Attachment")
	att.Name = name
	att.Parent = Workspace.Terrain
	return att
end

local function colourOf(key: string, look): Color3
	if key == "Colour" or key == "Flame" then
		return look.Colour
	elseif key == "Light" then
		return look.Light or look.Colour
	end
	return COLOURS[key] or look.Colour
end

-- A plain line (a Beam, no texture) between two attachments: the spring, rope or chain to a flying part.
local function lineBeam(a0: Attachment, a1: Attachment, line, scale: number): Beam
	local beam = Instance.new("Beam")
	beam.Name = "AttackLine"
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Texture = ""
	beam.Color = ColorSequence.new(line.Colour)
	beam.Width0, beam.Width1 = line.Width * scale, line.Width * scale
	beam.LightEmission = line.Glow or 0
	beam.LightInfluence = if (line.Glow or 0) > 0 then 0.3 else 1
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Transparency = NumberSequence.new(0)
	beam.Enabled = false
	beam.Parent = a0
	return beam
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)),
	ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 190, 70)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 250, 120)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(110, 240, 140)),
	ColorSequenceKeypoint.new(0.8, Color3.fromRGB(110, 180, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 120, 255)),
})

local function glowBeam(a0: Attachment, a1: Attachment, look, key: string, textureKey: string?): Beam
	local beam = Instance.new("Beam")
	beam.Name = "Attack" .. key
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Texture = if textureKey then texture(textureKey, "SoftGlow") else ""
	beam.TextureMode = Enum.TextureMode.Stretch
	if look.Rainbow then
		beam.Color = RAINBOW
	elseif key == "Core" then
		beam.Color = ColorSequence.new(look.Light or look.Colour, look.Colour)
	elseif key == "Rim" and look.Rim then
		beam.Color = ColorSequence.new(look.Rim)
	else
		beam.Color = ColorSequence.new(look.Colour)
	end
	-- (only partly additive: fully additive light vanishes against snow and sky by day; the core glows the most)
	beam.LightEmission = if key == "Core" then 0.8 else 0.45
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Enabled = false
	beam.Parent = a0
	return beam
end

-- Flashes and marks -------------------------------------------------------------------------------------------------

local function flash(position: Vector3, colour: Color3, size: number, seconds: number?)
	local part = table.remove(flashPool) or newPart("AttackFlash", Enum.PartType.Ball)
	part.Material = Enum.Material.Neon
	part.Color = colour
	part.Size = Vector3.one * size * 0.6
	part.CFrame = CFrame.new(position)
	part.Transparency = 0.15
	table.insert(flashes, { part = part, born = os.clock(), seconds = seconds or RULES.Flash.Seconds, size = size })
end

local function stepFlashes(now: number)
	for index = #flashes, 1, -1 do
		local item = flashes[index]
		local t = (now - item.born) / item.seconds
		if t >= 1 then
			item.part.Transparency = 1
			table.insert(flashPool, item.part)
			table.remove(flashes, index)
		else
			item.part.Size = Vector3.one * item.size * (0.6 + 0.6 * easeOut(t))
			item.part.Transparency = 0.15 + 0.85 * t
		end
	end
end

local function dropMark(mark)
	mark.part.Transparency = 1
	mark.part.CFrame = CFrame.new(0, -500, 0)
	table.insert(markPool, mark.part)
end

local function clearMarks(view)
	local list = markLists[view]
	if list then
		for _, mark in list do
			dropMark(mark)
		end
		markLists[view] = nil
	end
end

-- A small mark where an attack landed, on the block (it moves with the block), fading over its Life.
local function addMark(view, kind: string, point: Vector3, normal: Vector3, scale: number, cap: number)
	local spec = AttackConfig.Marks[kind]
	if not spec or cap <= 0 then
		return
	end
	local list = markLists[view]
	if not list then
		list = {}
		markLists[view] = list
	end
	while #list >= cap do
		dropMark(table.remove(list, 1))
	end
	local part = table.remove(markPool) or newPart("AttackMark", Enum.PartType.Cylinder)
	local size = spec.Size * scale * (0.85 + math.random() * 0.3)
	part.Size = Vector3.new(0.06, size, size)
	part.Material = spec.Material
	part.Color = spec.Colour
	part.Transparency = spec.Transparency
	local across = if math.abs(normal.Y) > 0.9 then Vector3.xAxis else UP
	local world = CFrame.fromMatrix(point + normal * 0.08, normal, across) * CFrame.Angles(math.random() * math.pi * 2, 0, 0)
	table.insert(list, { part = part, spec = spec, born = os.clock(), relative = view.block.CFrame:ToObjectSpace(world) })
end

local moveParts, moveFrames = {}, {}
local markBlockCFs = setmetatable({}, { __mode = "k" }) -- [view] = its block's CFrame when its marks were last placed
local MARK_STEP = 0.025 -- (a mark's fade is written each time it has moved this much)
local function stepMarks(now: number)
	for view, list in markLists do
		if not view.present or view.reveal or not view.block.Parent then
			clearMarks(view)
			continue
		end
		local blockCF = view.block.CFrame
		-- (a mark is moved only when it's new or the block has moved: the block mostly stands still)
		local moved = markBlockCFs[view] ~= blockCF
		markBlockCFs[view] = blockCF
		for index = #list, 1, -1 do
			local mark = list[index]
			local t = (now - mark.born) / mark.spec.Life
			if t >= 1 then
				dropMark(mark)
				table.remove(list, index)
			else
				-- (the fade written in visible steps only: a part's look changed every frame costs the renderer)
				local spec = mark.spec
				local transparency = spec.Transparency + (1 - spec.Transparency) * t ^ 1.5
				if math.abs(transparency - (mark.shown or -1)) >= MARK_STEP then
					mark.shown = transparency
					mark.part.Transparency = transparency
					if spec.To then
						mark.part.Color = spec.Colour:Lerp(spec.To, math.min(1, t * 1.6))
					end
				end
				if moved or not mark.placed then
					mark.placed = true
					table.insert(moveParts, mark.part)
					table.insert(moveFrames, blockCF * mark.relative)
				end
			end
		end
	end
end

-- Particles -------------------------------------------------------------------------------------------------------------

local function makeEmitter(spec, look, parent: Attachment): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Attack"
	emitter.Texture = texture(spec.Texture, spec.Fallback)
	if spec.Colour == "Flame" then
		emitter.Color = ColorSequence.new(look.Light or look.Colour, look.Deep or look.Colour)
	else
		emitter.Color = ColorSequence.new(colourOf(spec.Colour, look))
	end
	emitter.Lifetime = NumberRange.new(spec.Lifetime[1], spec.Lifetime[2])
	emitter.SpreadAngle = Vector2.new(spec.Spread or 0, spec.Spread or 0)
	emitter.LightEmission = spec.LightEmission or 0
	local transparency = spec.Transparency or { 0, 1 }
	emitter.Transparency = NumberSequence.new(transparency[1], transparency[2])
	emitter.Acceleration = Vector3.new(0, -(spec.Gravity or 0), 0)
	emitter.Drag = spec.Drag or 0
	emitter.RotSpeed = NumberRange.new(-(spec.Spin or 0), spec.Spin or 0)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Rate = 0
	emitter.Parent = parent
	return emitter
end

local function sized(emitter: ParticleEmitter, spec, scale: number)
	emitter.Size = NumberSequence.new(spec.Size[1] * scale, spec.Size[2] * scale)
	local speed = spec.Speed or { 0, 0 }
	emitter.Speed = NumberRange.new(speed[1] * math.sqrt(scale), speed[2] * math.sqrt(scale))
end

-- The record's emitters for its impact bursts, made the first time it bursts: on three Terrain attachments (out of the
-- face, up the world, and out to one side).
local function impactEmitters(rec)
	if rec.impact then
		return rec.impact
	end
	local impact = { out = terrainAttachment("AttackImpact"), up = terrainAttachment("AttackImpactUp"), side = terrainAttachment("AttackImpactSide"),
		emitters = {} }
	local names = table.clone(AttackConfig.Impacts[rec.spec.Kind])
	if AttackConfig.Impacts.Mechanical[rec.spec.Kind] and rec.tier >= AttackConfig.Impacts.SparksFrom then
		table.insert(names, "Sparks")
	end
	for _, name in names do
		local spec = AttackConfig.Particles[name]
		local direction = spec.Direction
		local parent = if direction == "Side" then impact.side elseif direction == "Up" or direction == "Down" then impact.up else impact.out
		local emitter = makeEmitter(spec, rec.look, parent)
		if direction == "Down" then
			emitter.EmissionDirection = Enum.NormalId.Bottom
		end
		table.insert(impact.emitters, { emitter = emitter, spec = spec })
	end
	rec.impact = impact
	return impact
end

local function takeImpact(now: number): boolean
	for index = #impactTimes, 1, -1 do
		if now - impactTimes[index] > 1 then
			table.remove(impactTimes, index)
		end
	end
	if #impactTimes >= RULES.ImpactsPerSecond then
		return false
	end
	table.insert(impactTimes, now)
	return true
end

local function burst(rec, point: Vector3, normal: Vector3, across: Vector3, scale: number, strikeIndex: number)
	local impact = impactEmitters(rec)
	local at = point + normal * 0.2
	impact.out.CFrame = upFrame(at, normal)
	impact.up.CFrame = upFrame(at, UP)
	impact.side.CFrame = upFrame(at, (across * (if math.random() < 0.5 then 1 else -1) + normal * 0.5 + UP * 0.35).Unit)
	local share = if strikeIndex > 1 then 0.6 else 1 -- (an attack's later strikes burst a little less)
	for _, item in impact.emitters do
		sized(item.emitter, item.spec, scale)
		item.emitter:Emit(math.max(1, math.floor(item.spec.Count * math.min(scale, 1.6) * share + 0.5)))
	end
end

-- Sounds ----------------------------------------------------------------------------------------------------------------

local function strikeSound(actor, strikeIndex: number, point: Vector3)
	local rec = actor.rec
	local spec = rec.spec
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - point).Magnitude else 0
	local options = {
		Repeat = strikeIndex > 1, Faded = actor.faded, Soft = actor.soft, Other = not rec.mine, Fence = rec.fence,
		Ducked = now - IceBlocks.LastOwnTap() < RULES.Sound.QuietAfterTap,
	}
	local volume = AttackRules.Volume(AttackRules.Db(spec, rec.tier, options), distance, rec.mine)
	if volume < 0.002 or not gate:Take(now, rec.key, rec.mine) then
		return
	end
	local speed = AttackRules.SoundSpeed(spec, rec.tier)
	Audio.Play(spec.Sound, { Volume = volume, Speed = speed })
	if spec.Thump and strikeIndex == 1 and rec.mine and not actor.soft and not actor.faded then
		local thump = AttackRules.Volume(RULES.Sound.ThumpDb + 0.5 * (rec.tier - 1) + (if options.Ducked then RULES.Sound.DuckDb else 0), distance, true)
		if thump > 0.002 then
			Audio.Play(RULES.Sound.Thump, { Volume = thump, Speed = AttackRules.SoundSpeed({}, rec.tier) })
		end
	end
end

-- Pieces: the station's own parts (copies) or built ones -----------------------------------------------------------------

-- The station's parts with these names (without "<Id>T<tier>" and "U<n>"), its own and its upgrade sets'.
local function findParts(station, names): { any }
	local wanted = {}
	for _, name in names do
		wanted[name] = true
	end
	local prefix = station.id .. "T" .. station.tier
	local found = {}
	for _, item in station.inst:GetDescendants() do
		if item:IsA("BasePart") and item ~= station.part and string.sub(item.Name, 1, #prefix) == prefix
			and not (station.folder and item:IsDescendantOf(station.folder)) then
			local rest = string.sub(item.Name, #prefix + 1)
			local upgradeName = string.match(rest, "^U%d(.+)$")
			if wanted[upgradeName or rest] then
				table.insert(found, { orig = item, upgrade = upgradeName ~= nil })
			end
		end
	end
	return found
end

local KEEP = { SurfaceAppearance = true, SpecialMesh = true, Decal = true, Texture = true }
local function copyPieces(found): { any }
	local pieces = {}
	for _, item in found do
		local copy = item.orig:Clone()
		for _, child in copy:GetDescendants() do
			if not KEEP[child.ClassName] then
				child:Destroy()
			end
		end
		copy.Name = "Attack" .. item.orig.Name
		copy.Anchored = true
		copy.CanCollide, copy.CanQuery, copy.CanTouch = false, false, false
		copy.LocalTransparencyModifier = 1
		copy.Parent = folder
		table.insert(pieces, { orig = item.orig, upgrade = item.upgrade, copy = copy })
	end
	return pieces
end

local function showOriginals(rec, pieces, shown: boolean)
	local station = rec.station
	for _, piece in pieces do
		if piece.orig then
			if shown then
				piece.orig.LocalTransparencyModifier = if station.hidden or (piece.upgrade and station.upgradesHidden) then 1 else 0
			else
				piece.orig.LocalTransparencyModifier = 1
			end
		end
		piece.copy.LocalTransparencyModifier = if shown then 1 else 0
	end
end

-- Built pieces (a dark tower's, a stand-in's), in a frame whose +Y points where they strike. Each { copy, offset }.
local function builtPiece(pieces, name: string, shape: Enum.PartType?, size: Vector3, offset: CFrame, colour: Color3, material: Enum.Material)
	local part = newPart(name, shape)
	part.Size = size
	part.Color = colour
	part.Material = material
	part.LocalTransparencyModifier = 1
	table.insert(pieces, { copy = part, offset = offset })
end

local function buildPieces(kind: string, look, k: number): ({ any }, Vector3, number)
	local pieces = {}
	local iron, accent = COLOURS.Iron, look.Colour
	local metal, neon = Enum.Material.Metal, Enum.Material.Neon
	if kind == "Peck" or kind == "Chisel" then
		local xs = if kind == "Chisel" then { -0.9, 0, 0.9 } else { 0 }
		for _, x in xs do
			builtPiece(pieces, "Shaft", nil, Vector3.new(0.45, 2.4, 0.45) * k, CFrame.new(x * k, 1.2 * k, 0), iron, metal)
			builtPiece(pieces, "Collar", nil, Vector3.new(0.7, 0.3, 0.7) * k, CFrame.new(x * k, 2.3 * k, 0), accent, neon)
			builtPiece(pieces, "Spike", nil, Vector3.new(0.55, 0.9, 0.55) * k, CFrame.new(x * k, 2.85 * k, 0) * CFrame.Angles(0, math.rad(45), 0), COLOURS.Stone, metal)
		end
		return pieces, Vector3.new(0, 3.3 * k, 0), 1.6 * k
	elseif kind == "Drill" then
		builtPiece(pieces, "Shaft", Enum.PartType.Cylinder, Vector3.new(2.4, 0.8, 0.8) * k, CFrame.new(0, 1.2 * k, 0) * CFrame.Angles(0, 0, math.rad(90)), iron, metal)
		builtPiece(pieces, "Ring", Enum.PartType.Cylinder, Vector3.new(0.25, 1.2, 1.2) * k, CFrame.new(0, 1.7 * k, 0) * CFrame.Angles(0, 0, math.rad(90)), accent, neon)
		builtPiece(pieces, "Tip", nil, Vector3.new(0.75, 0.75, 0.75) * k, CFrame.new(0, 2.65 * k, 0) * CFrame.Angles(math.rad(45), 0, math.rad(45)), COLOURS.Stone, metal)
		return pieces, Vector3.new(0, 3.15 * k, 0), 1.2 * k
	end
	-- Swing: a spiked iron ball, a glowing band round it
	builtPiece(pieces, "Ball", Enum.PartType.Ball, Vector3.one * 2.6 * k, CFrame.identity, iron, metal)
	builtPiece(pieces, "Band", Enum.PartType.Cylinder, Vector3.new(0.35, 2.75, 2.75) * k, CFrame.Angles(0, 0, math.rad(90)), accent, neon)
	for _, axis in { CFrame.identity, CFrame.Angles(math.pi, 0, 0), CFrame.Angles(0, 0, math.rad(90)), CFrame.Angles(0, 0, math.rad(-90)),
		CFrame.Angles(math.rad(90), 0, 0), CFrame.Angles(math.rad(-90), 0, 0) } do
		builtPiece(pieces, "BallSpike", nil, Vector3.new(0.45, 1.1, 0.45) * k, axis * CFrame.new(0, 1.55 * k, 0) * CFrame.Angles(0, math.rad(45), 0), COLOURS.Stone, metal)
	end
	return pieces, Vector3.new(0, 1.3 * k, 0), 1.3 * k
end

-- The record ---------------------------------------------------------------------------------------------------------

local function workPoint(station, name: string): Attachment?
	local point = station.point and station.point(name)
	return if point and point:IsA("Attachment") then point else nil
end

-- A set of flying pieces: the station's copies (tiers 1-4) or built ones, and where they rest.
local function flyingSet(rec, setName: string)
	rec.sets = rec.sets or {}
	if rec.sets[setName] ~= nil then
		return rec.sets[setName] or nil
	end
	local station, spec = rec.station, rec.spec
	local names = spec.Fly and spec.Fly[rec.tier] and spec.Fly[rec.tier][setName]
	local set = false
	if names and station.real then
		local found = findParts(station, names)
		if #found > 0 then
			set = { pieces = copyPieces(found), copies = true, work = (if setName == "B" then workPoint(station, "Work2") else nil) or workPoint(station, "Work") }
		end
	end
	-- a dark tower, a stand-in, or a station whose working part isn't there: built pieces
	if not set and setName == "A" then
		local k = AttackConfig.TierScale[rec.tier] * (if rec.faded then RULES.Faded.Scale else 1)
		local pieces, tip, radius = buildPieces(spec.Kind, rec.look, k)
		set = { pieces = pieces, copies = false, tip = tip, radius = radius, work = workPoint(station, "Work") }
	end
	if set and not set.work then
		set = false
	end
	rec.sets[setName] = set
	return set or nil
end

local function fencePost(rec)
	local posts = {}
	for _, child in rec.station.inst:GetChildren() do
		if child:IsA("Model") and string.match(child.Name, "^FencePost") then
			table.insert(posts, child)
		end
	end
	if #posts == 0 then
		return nil
	end
	local post = posts[math.random(1, #posts)]
	rec.fenceSets = rec.fenceSets or {}
	local set = rec.fenceSets[post]
	if set == nil then
		local found = {}
		for _, item in post:GetChildren() do
			if item:IsA("BasePart") and string.match(item.Name, "Pick$") then
				table.insert(found, { orig = item, upgrade = false })
			end
		end
		set = if #found > 0 then { pieces = copyPieces(found), copies = true, fence = true } else false
		rec.fenceSets[post] = set
	end
	return set or nil
end

local function aimSet(rec)
	if rec.aim ~= nil then
		return rec.aim or nil
	end
	local station, spec = rec.station, rec.spec
	local names = spec.Aim and spec.Aim[rec.tier] and spec.Aim[rec.tier].A
	local set = false
	if names and station.real then
		local found = findParts(station, names)
		if #found > 0 then
			set = { pieces = copyPieces(found), copies = true }
		end
	end
	rec.aim = set
	return set or nil
end

-- Where the pieces rest, in the frame of the work point (its +Y the way it works): the frame, each piece's offset, the
-- box round them in that frame (min, max).
local function restLayout(set, restCF: CFrame)
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, piece in set.pieces do
		if piece.orig then
			piece.offset = restCF:ToObjectSpace(piece.orig.CFrame)
		end
		local cf, size = piece.offset, piece.copy.Size / 2
		local extent = Vector3.new(
			math.abs(cf.RightVector.X) * size.X + math.abs(cf.UpVector.X) * size.Y + math.abs(cf.LookVector.X) * size.Z,
			math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z,
			math.abs(cf.RightVector.Z) * size.X + math.abs(cf.UpVector.Z) * size.Y + math.abs(cf.LookVector.Z) * size.Z)
		low = low:Min(cf.Position - extent)
		high = high:Max(cf.Position + extent)
	end
	return low, high
end

local function placePieces(set, frame: CFrame)
	for _, piece in set.pieces do
		table.insert(moveParts, piece.copy)
		table.insert(moveFrames, frame * piece.offset)
	end
end

-- Actors: one attack in flight --------------------------------------------------------------------------------------------

local function strike(actor, index: number)
	local rec = actor.rec
	local now = os.clock()
	local point, normal = actor.points[index], actor.normal
	rec.station.hitAt = now -- (the aura flares: BuildingEffects)
	if not actor.soft and actor.mode ~= nil then
		flash(point + normal * 0.15, rec.look.Light or rec.look.Colour, RULES.Flash.Size * actor.scale)
	end
	if actor.mode == "Full" and takeImpact(now) then
		burst(rec, point, normal, actor.across, actor.scale, index)
	end
	if (actor.mode == "Full" or actor.mode == "Reduced") and (index == 1 or rec.spec.Kind == "Chisel" or rec.spec.Kind == "Beam") then
		addMark(actor.view, rec.spec.Mark, point, normal, actor.scale * (if actor.soft then RULES.Soft.Scale else 1), AttackRules.MarkCap(actor.mode))
	end
	if rec.spec.Jolt > 0 and index == 1 and AttackRules.JoltAllowed(actor.mode, actor.soft, actor.faded, now - IceBlocks.LastOwnTap()) then
		IceBlocks.Jolt(actor.view.index, -normal, rec.spec.Jolt * (1 + 0.15 * (rec.tier - 1)), RULES.Jolt.Seconds)
	end
	strikeSound(actor, index, point)
	if IS_STUDIO then
		strikeCounts[rec.spec.Kind .. ":" .. rec.station.id] = (strikeCounts[rec.spec.Kind .. ":" .. rec.station.id] or 0) + 1
	end
end

local function finish(actor)
	local rec = actor.rec
	if actor.set then
		showOriginals(rec, actor.set.pieces, true)
	end
	if actor.aimSet then
		showOriginals(rec, actor.aimSet.pieces, true)
	end
	for _, beam in actor.beams or {} do
		beam.Enabled = false
	end
	if actor.mound then
		actor.mound.Transparency = 1
	end
	if rec.flow then
		rec.flow.emitter.Rate = 0
	end
	if rec.burrow then
		rec.burrow.emitter.Rate = 0
	end
	for _, blob in actor.blobs or {} do
		blob.Transparency = 1
	end
	if rec.jet then
		rec.jet.beam.Enabled = false
	end
	if actor.spot then
		actor.spot.Transparency = 1
	end
	rec.actor = nil
end

-- The record's beams and their two Terrain attachments, made once.
local function beamsFor(rec)
	if rec.beams then
		return rec.beams
	end
	local a0, a1 = terrainAttachment("AttackFrom"), terrainAttachment("AttackTo")
	local beams = { a0 = a0, a1 = a1 }
	local kind, look = rec.spec.Kind, rec.look
	if kind == "Peck" or kind == "Chisel" or kind == "Swing" then
		local line = look.Line or { Colour = COLOURS.Iron, Width = 0.25, Glow = 0 }
		beams.line = lineBeam(a0, a1, line, if rec.fence then AttackConfig.Rules.Fence.Scale else 1)
	elseif kind == "Glow" then
		beams.wide = glowBeam(a0, a1, look, "Wide", "BeamGlow")
	elseif kind == "Stream" then
		beams.wide = glowBeam(a0, a1, look, "Wide", "BeamGlow")
		beams.core = glowBeam(a0, a1, look, "Core", "Flame")
		beams.core.TextureSpeed = 2.5
		beams.core.TextureLength = 3
		beams.core.TextureMode = Enum.TextureMode.Wrap
	elseif kind == "Beam" then
		beams.wide = glowBeam(a0, a1, look, if look.Rim then "Rim" else "Wide", "BeamGlow")
		beams.core = glowBeam(a0, a1, look, "Core", "BeamGlow")
	end
	rec.beams = beams
	return beams
end

local function spotPart(rec)
	if not rec.spot then
		rec.spot = newPart("AttackSpot", Enum.PartType.Cylinder)
		rec.spot.Material = Enum.Material.Neon
		rec.spot.Transparency = 1
	end
	return rec.spot
end

-- Where on the block an attack from `from` lands, and the strikes' points.
local function aimAt(rec, view, from: Vector3, soft: boolean)
	local spec = rec.spec
	local camera = Workspace.CurrentCamera
	local blockCF, size = view.block.CFrame, view.block.Size
	local owner = Players:GetPlayerByUserId(rec.station.plot:GetAttribute("Owner") or 0)
	local root = owner and owner.Character and owner.Character:FindFirstChild("HumanoidRootPart")
	local avoid = if root and (root.Position - blockCF.Position).Magnitude < 40 then root.Position - blockCF.Position else nil
	local faces = if soft then "Sides" else spec.Faces
	local height = if soft then math.min(spec.Height, RULES.Soft.MaxHeight) else spec.Height
	height *= 0.9 + math.random() * 0.2
	local point, normal, top = AttackRules.PickFace(blockCF, size, from, camera and camera.CFrame.Position or from, faces, height,
		math.random() * 2 - 1, avoid)
	local across = if top then (from - blockCF.Position):Cross(UP) else UP:Cross(normal)
	across = if across.Magnitude > 1e-3 then across.Unit else Vector3.xAxis
	return point, normal, across, top
end

local function launch(rec, view, mode: string, now: number)
	local station, spec = rec.station, rec.spec
	local kind = spec.Kind
	local faded = rec.faded
	local soft = view.attrs:GetAttribute("AwaitTap") == true
	local actor = {
		rec = rec, view = view, mode = mode, t = 0, struck = 0, soft = soft, faded = faded,
		speed = AttackRules.Speed(spec, station.owned or 1), scale = AttackRules.Scale(rec.tier, faded, soft),
		strikes = AttackRules.StrikeTimes(kind, spec.Strikes), duration = AttackRules.Duration(kind, spec.Strikes),
	}
	if rec.fence then
		actor.scale *= RULES.Fence.Scale
	end
	-- where from: the working part (its set: the A and B picks or bits take turns), the vent, the lamp, the gun, the mirror
	local set
	if rec.fence then
		set = fencePost(rec)
		if not set then
			return
		end
		local pick = set.pieces[1].orig
		local toBlock = view.block.Position - pick.Position
		local out = (Vector3.new(toBlock.X, 0, toBlock.Z).Unit - UP * 0.3).Unit
		set.work = nil
		set.restCF = upFrame(pick.Position, out)
	elseif spec.Fly or not station.real or rec.tier >= 5 then
		if kind == "Peck" or kind == "Chisel" or kind == "Drill" or kind == "Swing" then
			rec.flip = not rec.flip
			set = (if rec.flip then flyingSet(rec, "B") else nil) or flyingSet(rec, "A")
			if not set then
				return
			end
		end
	end
	local from
	if set then
		set.restCF = if set.work then set.work.WorldCFrame else set.restCF
		from = set.restCF.Position
	else
		local work = (if kind == "Arc" then workPoint(station, "Hit") else nil) or workPoint(station, "Work")
		if not work then
			return
		end
		from = work.WorldPosition
		actor.work = work
	end
	local point, normal, across = aimAt(rec, view, from, soft)
	actor.normal, actor.across = normal, across
	actor.points = {}
	for index = 1, spec.Strikes do
		local lateral = 0
		if kind == "Chisel" then
			lateral = (index - 2) * 0.9 * actor.scale
		elseif kind == "Drill" then
			lateral = (index - 2) * 0.35 * actor.scale
		elseif kind == "Stream" or kind == "Beam" then
			lateral = (math.random() - 0.5) * 0.8 * actor.scale
		end
		actor.points[index] = point + across * lateral
	end
	actor.point = point
	actor.from = from
	actor.set = set
	-- the pieces' rest layout and their pose at the strike
	if set then
		local restCF = set.restCF
		local low, high = restLayout(set, restCF)
		local tip
		if set.copies then
			tip = Vector3.new((low.X + high.X) / 2, high.Y, (low.Z + high.Z) / 2)
		else
			tip = set.tip
		end
		local restRot = restCF.Rotation
		local dir
		if kind == "Drill" then
			dir = (UP * 0.8 - normal * 0.6).Unit
		else
			dir = -normal
		end
		actor.dir = dir
		if kind == "Swing" then
			-- the ball: its middle swings, its rest pose turned only by its roll
			local centre = if set.copies then (low + high) / 2 else Vector3.zero
			local radius = if set.copies then math.max(high.X - low.X, high.Y - low.Y, high.Z - low.Z) / 2 else set.radius
			-- (the pieces' offsets re-taken from the ball's middle)
			local centreCF = restCF * CFrame.new(centre)
			if set.copies then
				for _, piece in set.pieces do
					piece.offset = centreCF:ToObjectSpace(piece.orig.CFrame)
				end
			end
			actor.restPose = if set.copies then centreCF else CFrame.new(restCF.Position) * restRot
			actor.radius = radius
			actor.hook = actor.restPose.Position + UP * radius
		else
			actor.restPose = if set.copies then restCF else CFrame.new(restCF.Position) * restRot
			actor.tip = tip
			actor.reach = tip.Y
		end
		if kind ~= "Swing" then
			local rotation = rotationBetween(actor.restPose.UpVector, dir) * actor.restPose.Rotation
			actor.hitPose = CFrame.new(point - rotation:VectorToWorldSpace(tip)) * rotation
		else
			actor.hitPose = CFrame.new(point + normal * actor.radius * 0.85) * actor.restPose.Rotation
		end
		showOriginals(rec, set.pieces, false)
		if kind == "Drill" then
			for _, piece in set.pieces do
				piece.copy.LocalTransparencyModifier = 1 -- (it burrows first: shown as it rises)
			end
		end
	end
	-- the lamp, gun or mirror turning towards the block
	if kind == "Glow" or kind == "Stream" or kind == "Beam" then
		local aim = aimSet(rec)
		local work = actor.work
		if aim and work then
			local restCF = work.WorldCFrame
			local low, high = restLayout(aim, restCF)
			local pivot = restCF * CFrame.new((low + high) / 2)
			for _, piece in aim.pieces do
				piece.offset = pivot:ToObjectSpace(piece.orig.CFrame)
			end
			actor.aimSet = aim
			actor.aimRest = pivot
			actor.aimTurn = rotationBetween(restCF.UpVector, (point - work.WorldPosition).Unit, math.rad(RULES.AimDegrees))
			actor.workLocal = pivot:PointToObjectSpace(work.WorldPosition)
			showOriginals(rec, aim.pieces, false)
		end
	end
	if kind ~= "Drill" and kind ~= "Arc" then
		local beams = beamsFor(rec)
		actor.beams = {}
		for _, key in { "line", "wide", "core" } do
			if beams[key] then
				table.insert(actor.beams, beams[key])
			end
		end
	end
	rec.actor = actor
	for _, callback in launchListeners do
		task.spawn(callback, station, rec.mine)
	end
end

-- Hurrying home: no more strikes, the rest of the attack played Abort times faster from where it is.
local function abort(actor)
	if actor.aborting then
		return
	end
	actor.aborting = true
	actor.struck = math.huge
end

-- Each kind's pose at time t (seconds of its timeline); returns false once it's over.
local function poseMovable(actor, t: number)
	local rec, kind = actor.rec, actor.rec.spec.Kind
	local set = actor.set
	local timing = TIMINGS[kind]
	local frame
	local lineTo = nil
	if kind == "Peck" or kind == "Chisel" then
		local strikes = rec.spec.Strikes
		local back = (0.25 * actor.reach + 0.4) * (if actor.soft then 0.6 else 1)
		local pre = CFrame.new(-actor.dir * back) * actor.hitPose
		local strikeEnd = timing.Out + timing.Strike * strikes
		if actor.aborting and not actor.abortFrom then
			actor.abortFrom = { pose = actor.lastPose or actor.restPose, t = t }
		end
		if actor.abortFrom then
			local s = smooth((t - actor.abortFrom.t) / timing.Back)
			if s >= 1 then
				return false
			end
			frame = actor.abortFrom.pose:Lerp(actor.restPose, s)
		elseif t < timing.Out then
			local s = smooth(t / timing.Out)
			local a, b = actor.restPose.Position, pre.Position
			local control = (a + b) / 2 + UP * ((b - a).Magnitude * 0.3)
			frame = CFrame.new(bezier(a, control, b, s)) * actor.restPose.Rotation:Lerp(pre.Rotation, s)
		elseif t < strikeEnd then
			local u = (t - timing.Out) / timing.Strike
			local index = math.min(strikes, math.floor(u) + 1)
			local within = u - (index - 1)
			local pull = back * (1 + math.cos(2 * math.pi * within)) / 2
			local shift = actor.points[index] - actor.point
			frame = CFrame.new(shift - actor.dir * pull) * actor.hitPose
		elseif t < strikeEnd + timing.Back then
			local s = smooth((t - strikeEnd) / timing.Back)
			local shift = actor.points[strikes] - actor.point
			local from = CFrame.new(shift) * pre
			local a, b = from.Position, actor.restPose.Position
			local control = (a + b) / 2 + UP * ((b - a).Magnitude * 0.3)
			frame = CFrame.new(bezier(a, control, b, s)) * from.Rotation:Lerp(actor.restPose.Rotation, s)
		else
			return false
		end
		actor.lastPose = frame
		lineTo = frame.Position
	elseif kind == "Drill" then
		local tipAxis = actor.tip
		local below = CFrame.new(-actor.dir * (actor.reach + 1.5)) * actor.hitPose
		local riseAt, grindAt = timing.Burrow, timing.Burrow + timing.Rise
		local sinkAt, endAt = grindAt + timing.Grind, grindAt + timing.Grind + timing.Sink
		if actor.aborting and not actor.abortFrom then
			actor.abortFrom = { t = t }
		end
		-- the mound burrowing from the station to the block
		local mound = actor.mound
		if t < riseAt and not actor.abortFrom then
			if not mound then
				mound = rec.mound or newPart("AttackMound", Enum.PartType.Ball)
				rec.mound = mound
				mound.Material = Enum.Material.Snow
				mound.Color = COLOURS.Snow
				mound.Size = Vector3.one * 2.4 * math.max(actor.scale, 0.7)
				actor.mound = mound
				-- (from the station's foot along the ground to just outside the face's foot)
				local ground = rec.station.part.Position.Y - (if rec.station.real then 0 else rec.station.part.Size.Y / 2)
				local foot = actor.view.block.Position.Y - actor.view.block.Size.Y / 2
				actor.burrowFrom = Vector3.new(actor.from.X, ground, actor.from.Z)
				actor.burrowTo = Vector3.new(actor.point.X, foot, actor.point.Z) + actor.normal * 1.2
			end
			mound.Transparency = 0
			local s = smooth(t / riseAt)
			local at = actor.burrowFrom:Lerp(actor.burrowTo, s)
			table.insert(moveParts, mound)
			table.insert(moveFrames, CFrame.new(at - UP * mound.Size.Y * 0.32))
			if rec.burrow then
				rec.burrow.att.WorldPosition = at
			end
		elseif mound then
			mound.Transparency = 1
		end
		if actor.abortFrom then
			if t - actor.abortFrom.t > timing.Sink then
				return false
			end
			for _, piece in set.pieces do
				piece.copy.LocalTransparencyModifier = 1
			end
			return true
		end
		if t < riseAt then
			frame = below
		elseif t < grindAt then
			if not actor.risen then
				actor.risen = true
				for _, piece in set.pieces do
					piece.copy.LocalTransparencyModifier = 0
				end
			end
			frame = below:Lerp(actor.hitPose, easeOut((t - riseAt) / timing.Rise))
		elseif t < sinkAt then
			local u = (t - grindAt) / timing.Grind
			local strikes = rec.spec.Strikes
			local index = math.min(strikes, math.floor(u * strikes) + 1)
			local shift = actor.points[index] - actor.point
			local jitter = 0.12 * math.sin(t * 70) * actor.scale
			local spin = CFrame.new(tipAxis.X, 0, tipAxis.Z) * CFrame.Angles(0, t * 16, 0) * CFrame.new(-tipAxis.X, 0, -tipAxis.Z)
			frame = CFrame.new(shift - actor.dir * jitter) * actor.hitPose * spin
		elseif t < endAt then
			frame = actor.hitPose:Lerp(below, smooth((t - sinkAt) / timing.Sink))
		else
			return false
		end
	elseif kind == "Swing" then
		local windAt, hitAt = timing.WindUp, timing.WindUp + timing.Swing
		local holdEnd, endAt = hitAt + timing.Hold, hitAt + timing.Hold + timing.Back
		local rest = actor.restPose
		local towards = actor.point - rest.Position
		local flat = Vector3.new(towards.X, 0, towards.Z)
		flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
		local wind = rest.Position - flat * 2.5 * actor.scale + UP * 1.4 * actor.scale
		local rollAxis = flat:Cross(UP)
		if actor.aborting and not actor.abortFrom then
			actor.abortFrom = { pose = actor.lastPose or rest, t = t }
		end
		local position, roll
		if actor.abortFrom then
			local s = smooth((t - actor.abortFrom.t) / timing.Back)
			if s >= 1 then
				return false
			end
			frame = actor.abortFrom.pose:Lerp(rest, s)
		else
			if t < windAt then
				local s = easeOut(t / windAt)
				position, roll = rest.Position:Lerp(wind, s), -0.6 * s
			elseif t < hitAt then
				local s = easeIn((t - windAt) / timing.Swing)
				local target = actor.hitPose.Position
				local control = (wind + target) / 2 - UP * ((target - wind).Magnitude * 0.18)
				position, roll = bezier(wind, control, target, s), -0.6 + 5 * s
			elseif t < holdEnd then
				local s = (t - hitAt) / timing.Hold
				position, roll = actor.hitPose.Position + actor.normal * 0.4 * actor.scale * math.sin(s * math.pi), 4.4
			elseif t < endAt then
				local s = smooth((t - holdEnd) / timing.Back)
				local from = actor.hitPose.Position
				local control = (from + rest.Position) / 2 - UP * ((rest.Position - from).Magnitude * 0.12)
				position, roll = bezier(from, control, rest.Position, s), 4.4 * (1 - s)
			else
				return false
			end
			frame = CFrame.new(position) * CFrame.fromAxisAngle(rollAxis, roll) * rest.Rotation
		end
		actor.lastPose = frame
		lineTo = frame.Position + UP * actor.radius * 0.9
	end
	if frame then
		placePieces(set, frame)
	end
	-- the line: from the station's work point (the crane: the ball's hook) to the flying part
	local beams = rec.beams
	if beams and beams.line then
		local from = if kind == "Swing" then actor.hook else actor.from
		local away = lineTo and (lineTo - from).Magnitude > 0.6
		beams.line.Enabled = away == true
		if away then
			beams.a0.WorldPosition = from
			beams.a1.WorldPosition = lineTo
		end
	end
	return true
end

-- The lamp, gun or mirror: turned towards the block by `s` (0..1); returns the work point's position now.
local function poseAim(actor, s: number): Vector3?
	if not actor.aimSet then
		return if actor.work then actor.work.WorldPosition else actor.from
	end
	local rest = actor.aimRest
	local frame = CFrame.new(rest.Position) * (CFrame.identity:Lerp(actor.aimTurn, smooth(s))) * rest.Rotation
	placePieces(actor.aimSet, frame)
	return frame:PointToWorldSpace(actor.workLocal)
end

local function poseRay(actor, t: number)
	local rec, kind = actor.rec, actor.rec.spec.Kind
	local timing = TIMINGS[kind]
	local beams = rec.beams
	local k = actor.scale
	local endAt = actor.duration
	if actor.aborting and not actor.abortFrom then
		actor.abortFrom = { t = t }
	end
	if actor.abortFrom and actor.abortFrom.t < timing.Aim then
		return false -- (stopped before it shone: nothing to fade)
	end
	local fadeStart = endAt - timing.Fade
	if actor.abortFrom then
		-- (straight to the fade)
		t = math.max(t, fadeStart + (t - actor.abortFrom.t))
	end
	if t >= endAt then
		return false
	end
	local aimS = if t < timing.Aim then t / timing.Aim elseif t > fadeStart then 1 - (t - fadeStart) / timing.Fade else 1
	local from = poseAim(actor, aimS)
	local fade = if t > fadeStart then (t - fadeStart) / timing.Fade else 0
	local index = math.clamp(actor.struck, 1, rec.spec.Strikes)
	local target = actor.points[index]
	local live = t >= timing.Aim
	for _, beam in actor.beams do
		beam.Enabled = live
	end
	if not live then
		return true
	end
	local u = t - timing.Aim
	beams.a0.WorldPosition = from
	if kind == "Glow" then
		local grow = math.clamp(u / timing.Rise, 0, 1)
		beams.a1.WorldPosition = target
		-- a soft cone of warmth: narrow and faint at the lamp, wide and warm on the ice
		local pulse = 1 + 0.12 * math.sin(t * 18)
		beams.wide.Width0, beams.wide.Width1 = 0.6 * k, (1.2 + 2.6 * grow) * k * pulse
		beams.wide.Transparency = NumberSequence.new(0.88 + 0.12 * fade, 0.5 - 0.1 * grow + 0.5 * fade)
		local spot = spotPart(rec)
		actor.spot = spot
		spot.Color = rec.look.Light or rec.look.Colour
		local size = (0.4 + 1.4 * grow) * k * (1 - 0.6 * fade)
		spot.Size = Vector3.new(0.08, size, size)
		spot.Transparency = 0.25 + 0.75 * fade
		table.insert(moveParts, spot)
		table.insert(moveFrames, CFrame.fromMatrix(target + actor.normal * 0.1, actor.normal, if math.abs(actor.normal.Y) > 0.9 then Vector3.xAxis else UP))
	elseif kind == "Stream" then
		local grow = math.clamp(u / timing.Grow, 0, 1)
		local tail = if t > fadeStart then fade else 0
		beams.a0.WorldPosition = from:Lerp(target, tail)
		beams.a1.WorldPosition = from:Lerp(target, grow)
		local flicker = 1 + 0.15 * math.sin(t * 47) + 0.1 * math.sin(t * 29)
		beams.core.Width0, beams.core.Width1 = 0.7 * k * flicker, 1.6 * k * flicker
		beams.wide.Width0, beams.wide.Width1 = 1.3 * k, 3 * k * flicker
		beams.core.Transparency = NumberSequence.new(0.1, 0.35)
		beams.wide.Transparency = NumberSequence.new(0.65, 0.8)
		-- the fire flowing along the jet (your own plot, full effects)
		if actor.mode == "Full" then
			local flow = rec.flow
			if not flow then
				local att = terrainAttachment("AttackFlow")
				flow = { att = att, emitter = makeEmitter(AttackConfig.Particles.Flow, rec.look, att) }
				rec.flow = flow
			end
			local spec = AttackConfig.Particles.Flow
			local distance = (target - from).Magnitude
			flow.att.CFrame = upFrame(from, (target - from).Unit)
			flow.emitter.Size = NumberSequence.new(spec.Size[1] * k, spec.Size[2] * k)
			flow.emitter.Speed = NumberRange.new(distance / spec.Lifetime[2])
			flow.emitter.Rate = if grow >= 1 and t < fadeStart then spec.Rate * math.min(k, 1.5) else 0
		end
	else -- Beam: a wide glow focusing to a burning point, a bright core
		local focus = math.clamp(u / timing.Focus, 0, 1)
		beams.a1.WorldPosition = target
		beams.wide.Width0, beams.wide.Width1 = 3.6 * k, (3.6 - 2.6 * focus) * k
		beams.wide.Transparency = NumberSequence.new(0.7 + 0.3 * fade, (0.65 - 0.25 * focus) + 0.35 * fade)
		local shimmer = 1 + 0.08 * math.sin(t * 37)
		beams.core.Width0, beams.core.Width1 = 1.1 * k * focus * shimmer, 0.8 * k * focus * shimmer
		beams.core.Transparency = NumberSequence.new(0.05 + 0.95 * fade)
		if focus >= 1 then
			local spot = spotPart(rec)
			actor.spot = spot
			spot.Color = rec.look.Light or rec.look.Colour
			local size = (0.9 + 0.25 * math.sin(t * 31)) * k * (1 - fade)
			spot.Size = Vector3.new(0.08, size, size)
			spot.Transparency = 0.1 + 0.9 * fade
			table.insert(moveParts, spot)
			table.insert(moveFrames, CFrame.fromMatrix(target + actor.normal * 0.1, actor.normal, if math.abs(actor.normal.Y) > 0.9 then Vector3.xAxis else UP))
		end
	end
	return true
end

local function poseArc(actor, t: number)
	local rec = actor.rec
	local timing = TIMINGS.Arc
	if actor.aborting and not actor.abortFrom then
		actor.abortFrom = { t = t }
	end
	if t >= actor.duration or (actor.abortFrom and t - actor.abortFrom.t > 0.1) then
		return false
	end
	if not actor.blobs then
		rec.blobs = rec.blobs or {}
		actor.blobs = rec.blobs
		for index = #actor.blobs + 1, timing.Blobs do
			local blob = newPart("AttackLava", Enum.PartType.Ball)
			blob.Material = Enum.Material.Neon
			blob.Transparency = 1
			actor.blobs[index] = blob
		end
		local distance = (actor.point - actor.from).Magnitude
		actor.apex = math.max(5, distance * 0.35) * (if actor.soft then 0.6 else 1)
	end
	-- the jet: one curved Beam along the parabola between its tail and its head (the blobs are droplets on it). The
	-- arc A + s(B - A) + 4h s(1 - s) up is the quadratic Bezier with control C = mid + 2h up; the piece from s0 to s1 is a
	-- quadratic too, drawn by the Beam's cubic curve (control points 2/3 of the way to its control).
	local jet = rec.jet
	if not jet then
		local a0, a1 = terrainAttachment("AttackJetFrom"), terrainAttachment("AttackJetTo")
		local beam = glowBeam(a0, a1, rec.look, "Jet", "BeamGlow")
		beam.Color = ColorSequence.new(rec.look.Light or rec.look.Colour, rec.look.Colour)
		beam.LightEmission = 0.2 -- (molten: its colour, not light, so it reads on snow)
		beam.Segments = 12
		jet = { a0 = a0, a1 = a1, beam = beam }
		rec.jet = jet
	end
	local head = math.clamp(t / timing.Fly, 0, 1)
	local tail = math.clamp((t - timing.Spacing * (timing.Blobs - 1)) / timing.Fly, 0, 1)
	if actor.abortFrom or tail >= head - 0.01 then
		jet.beam.Enabled = false
	else
		local a, b = actor.from, actor.point
		local c = (a + b) / 2 + UP * 2 * actor.apex
		local function at(s)
			return a * ((1 - s) * (1 - s)) + c * (2 * s * (1 - s)) + b * (s * s)
		end
		local q0, q1 = at(tail), at(head)
		local control = q0 + ((c - a) * (1 - tail) + (b - c) * tail) * (head - tail)
		local p1, p2 = q0 + (control - q0) * (2 / 3), q1 + (control - q1) * (2 / 3)
		local function frame(position, axis)
			if axis.Magnitude < 1e-4 then
				return CFrame.new(position), 0
			end
			local x = axis.Unit
			local y = x:Cross(UP):Cross(x)
			y = if y.Magnitude > 1e-3 then y.Unit else x:Cross(Vector3.xAxis).Unit
			return CFrame.fromMatrix(position, x, y), axis.Magnitude
		end
		local cf0, size0 = frame(q0, p1 - q0)
		local cf1, size1 = frame(q1, q1 - p2)
		jet.a0.CFrame, jet.a1.CFrame = cf0, cf1
		jet.beam.CurveSize0, jet.beam.CurveSize1 = size0, size1
		local k = actor.scale
		jet.beam.Width0, jet.beam.Width1 = 0.75 * k, 1.05 * k
		jet.beam.Transparency = NumberSequence.new(0.35, 0.05)
		jet.beam.Enabled = true
	end
	for index, blob in actor.blobs do
		local launchAt = (index - 1) * timing.Spacing
		local s = (t - launchAt) / timing.Fly
		if s < 0 or s >= 1 or actor.abortFrom then
			if s >= 1 and not actor.splashed then
				actor.splashed = {}
			end
			if s >= 1 and actor.splashed and not actor.splashed[index] and index > 1 and actor.mode then
				actor.splashed[index] = true
				if not actor.soft then
					flash(actor.point + actor.normal * 0.2 + (Vector3.new(math.random(), math.random(), math.random()) - Vector3.one * 0.5) * actor.scale,
						rec.look.Colour, 0.8 * actor.scale, 0.1)
				end
			end
			blob.Transparency = 1
		else
			local position = actor.from:Lerp(actor.point, s) + UP * actor.apex * 4 * s * (1 - s)
			local size = (1.2 - 0.07 * (index - 1)) * actor.scale
			blob.Size = Vector3.one * size
			blob.Color = (rec.look.Light or rec.look.Colour):Lerp(rec.look.Colour, s)
			blob.Transparency = 0
			table.insert(moveParts, blob)
			table.insert(moveFrames, CFrame.new(position))
		end
	end
	return true
end

local function stepActor(actor, dt: number): boolean
	local rec = actor.rec
	local speed = actor.speed * (if actor.aborting then RULES.Abort else 1)
	if IS_STUDIO and actor.struck >= 1 and not actor.aborting then
		-- (Studio, StudioAttackHold: a building id, or "All": its attack held at its first strike, for still pictures)
		local hold = Workspace:GetAttribute("StudioAttackHold")
		if hold == "All" or hold == rec.station.id then
			speed = 0
		end
	end
	actor.t += dt * speed
	local t = actor.t
	-- strikes due
	while not actor.aborting and actor.struck < #actor.strikes and t >= actor.strikes[actor.struck + 1] do
		actor.struck += 1
		strike(actor, actor.struck)
	end
	local kind = rec.spec.Kind
	-- the drill's snow puffs as it burrows (your own plot, full effects)
	if kind == "Drill" and actor.mode == "Full" then
		if not rec.burrow then
			local att = terrainAttachment("AttackBurrow")
			rec.burrow = { att = att, emitter = makeEmitter(AttackConfig.Particles.Burrow, rec.look, att) }
			sized(rec.burrow.emitter, AttackConfig.Particles.Burrow, actor.scale)
		end
		rec.burrow.emitter.Rate = if t < TIMINGS.Drill.Burrow and not actor.aborting then AttackConfig.Particles.Burrow.Rate else 0
	end
	if kind == "Peck" or kind == "Chisel" or kind == "Drill" or kind == "Swing" then
		return poseMovable(actor, t)
	elseif kind == "Arc" then
		return poseArc(actor, t)
	end
	return poseRay(actor, t)
end

-- Attach and detach ----------------------------------------------------------------------------------------------------

local function destroyRecord(rec)
	if rec.actor then
		finish(rec.actor)
	end
	local function drop(set)
		for _, piece in set and set.pieces or {} do
			if piece.orig then
				showOriginals(rec, { piece }, true)
			end
			piece.copy:Destroy()
		end
	end
	for _, set in rec.sets or {} do
		if set then
			drop(set)
		end
	end
	for _, set in rec.fenceSets or {} do
		if set then
			drop(set)
		end
	end
	if rec.aim then
		drop(rec.aim)
	end
	for _, item in { rec.beams and rec.beams.a0, rec.beams and rec.beams.a1, rec.impact and rec.impact.out, rec.impact and rec.impact.up,
		rec.impact and rec.impact.side, rec.flow and rec.flow.att, rec.burrow and rec.burrow.att, rec.mound, rec.spot, rec.jet and rec.jet.a0, rec.jet and rec.jet.a1 } do
		if item then
			item:Destroy()
		end
	end
	for _, blob in rec.blobs or {} do
		blob:Destroy()
	end
end

-- After BuildingEffects builds a station's effects (its tier, its look, the fence).
function BuildingAttacks.Attach(station)
	BuildingAttacks.Detach(station)
	local fence = station.inst:GetAttribute("Fence") == true
	local id = if fence then "IcePickPost" else station.id
	local spec = AttackConfig.Get(id)
	local tier = station.tier or 0
	if not spec or (tier < 1 and not fence) then
		return
	end
	if fence then
		tier = 1
	end
	local detail = station.inst:GetAttribute("Detail") or 0
	local rec = {
		station = station, spec = spec, tier = tier, fence = fence, key = station.plot.Name .. ":" .. id .. (if fence then ":Fence" else ""),
		look = AttackConfig.Look(id, tier, math.max(0, detail - tier)), faded = station.inst:GetAttribute("Faded") == true,
		nextAt = os.clock() + 0.5 + math.random() * 1.5, flip = math.random() < 0.5,
	}
	records[station] = rec
	local list = plotRecords[station.plot]
	if not list then
		list = {}
		plotRecords[station.plot] = list
	end
	list[rec] = true
end

-- Before BuildingEffects clears a station's effects: its attack stops at once, the station's own parts shown again.
function BuildingAttacks.Detach(station)
	local rec = records[station]
	if rec then
		records[station] = nil
		local list = plotRecords[station.plot]
		if list then
			list[rec] = nil
			if next(list) == nil then
				plotRecords[station.plot] = nil
			end
		end
		destroyRecord(rec)
	end
end

-- The frame ------------------------------------------------------------------------------------------------------------

-- Each plot's state, worked out once a frame for all its stations (a busy server has 64 of them: reading every station's
-- plot attributes each frame cost 0.17 ms with nothing attacking), and another player's quiet plot only every
-- OTHER_CHECK seconds (whether it has come within reach).
local plotStates = setmetatable({}, { __mode = "k" }) -- [plot Model] = { view, mine, mode, active, wasActive, draining, checkedAt }
local OTHER_CHECK = 0.2
local costTotal, costFrames, costAt = 0, 0, os.clock()
local costParts = {} -- [part] = seconds since costAt (Studio, StudioAttacksCost: StudioAttacksParts)
local countsAt = 0

local function addCost(part: string, since: number)
	costParts[part] = (costParts[part] or 0) + os.clock() - since
end

local function plotState(plot: Instance, enabled: boolean, cameraPos: Vector3, reducedOn: boolean, now: number)
	local state = plotStates[plot]
	if state == nil then
		state = {}
		plotStates[plot] = state
	end
	if state.mine == false and not state.active and not state.draining and state.checkedAt and now - state.checkedAt < OTHER_CHECK then
		return state
	end
	state.checkedAt = now
	local index = plot:GetAttribute("Index")
	local view = index and IceBlocks.View(index) or nil
	state.view = view
	state.mine = plot:GetAttribute("Owner") == player.UserId
	state.mode = nil
	state.active = false
	if view and enabled then
		state.mode = AttackRules.Mode(state.mine, (view.block.Position - cameraPos).Magnitude, reducedOn)
		state.active = state.mode ~= nil and view.present == true and not view.reveal and not view.hideNext
			and (view.fadeHidden or 0) <= 0.3 and not view.burstUntil and view.attrs:GetAttribute("BuildingsOn") == true
	end
	return state
end

function BuildingAttacks.Step(dt: number)
	local started = os.clock()
	local enabled = BuildingAttacks.Enabled()
	IceBlocks.SetAttacksShown(enabled)
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local cameraPos = if camera then camera.CFrame.Position else Vector3.zero
	local reducedOn = reduced()
	local measuring = IS_STUDIO and Workspace:GetAttribute("StudioAttacksCost") == true
	for plot, list in plotRecords do
		local state = plotState(plot, enabled, cameraPos, reducedOn, now)
		if state.active and not state.wasActive then
			-- (the attacks pick up again staggered, each a moment after)
			for rec in list do
				rec.nextAt = math.max(rec.nextAt, now + 0.4 + math.random() * 0.6)
			end
		end
		state.wasActive = state.active
		if not state.active and not state.draining then
			continue
		end
		local anyActor = false
		for rec in list do
			local station = rec.station
			local actor = rec.actor
			local active = state.active and not station.hidden
			if not active and not actor then
				if rec.nextAt < now + 0.4 then
					rec.nextAt = now + 0.4 + math.random() * 0.6
				end
				continue
			end
			if not station.inst.Parent then
				continue
			end
			local view, mode = state.view, state.mode
			rec.mine = state.mine
			rec.faded = station.inst:GetAttribute("Faded") == true
			if actor then
				if not active then
					abort(actor)
				end
				local poseAt = os.clock()
				local ok, alive = pcall(stepActor, actor, dt)
				if measuring then
					addCost(rec.spec.Kind, poseAt)
				end
				if not ok then
					warn("[Attacks] " .. tostring(alive))
					alive = false
				end
				if not alive then
					finish(actor)
				end
			end
			if not active then
				if rec.nextAt < now + 0.4 then
					rec.nextAt = now + 0.4 + math.random() * 0.6
				end
			elseif not rec.actor and now >= rec.nextAt then
				local soft = view.attrs:GetAttribute("AwaitTap") == true
				local interval = if rec.fence
					then RULES.Fence.Interval[1] + (RULES.Fence.Interval[2] - RULES.Fence.Interval[1]) * math.random()
					else AttackRules.Interval(rec.spec, station.owned or 1)
				interval *= (if rec.faded then RULES.Faded.Interval else 1) * (if soft then RULES.Soft.Interval else 1)
				rec.nextAt = now + interval * (1 + (math.random() * 2 - 1) * RULES.Jitter)
				local launchAt = os.clock()
				local ok, err = pcall(launch, rec, view, mode, now)
				if measuring then
					addCost("Launch", launchAt)
				end
				if not ok then
					warn("[Attacks] " .. tostring(err))
					if rec.actor then
						finish(rec.actor)
					end
				end
			end
			if rec.actor then
				anyActor = true
			end
		end
		-- (a plot that has gone quiet keeps stepping until its attacks have finished their way back)
		state.draining = anyActor
	end
	local stepAt = os.clock()
	stepFlashes(now)
	if measuring then
		addCost("Flashes", stepAt)
		stepAt = os.clock()
	end
	stepMarks(now)
	if measuring then
		addCost("Marks", stepAt)
		stepAt = os.clock()
	end
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moveParts)
		table.clear(moveFrames)
	end
	if IS_STUDIO then
		if measuring then
			addCost("Move", stepAt)
			costTotal += os.clock() - started
			costFrames += 1
			if now - costAt >= 1 then
				local frames = math.max(1, costFrames)
				local parts = {}
				for part, seconds in costParts do
					parts[part] = math.floor(seconds / frames * 1e6 + 0.5) / 1000
				end
				Workspace:SetAttribute("StudioAttacksMs", costTotal / frames * 1000)
				Workspace:SetAttribute("StudioAttacksParts", HttpService:JSONEncode(parts))
				costTotal, costFrames, costAt = 0, 0, now
				table.clear(costParts)
			end
		end
		if now - countsAt >= 1 then
			countsAt = now
			Workspace:SetAttribute("StudioAttackStrikes", HttpService:JSONEncode(strikeCounts))
		end
	end
end

return BuildingAttacks
