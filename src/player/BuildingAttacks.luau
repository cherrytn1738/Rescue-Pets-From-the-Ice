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
 - The weighty pilot (the Wrecking Crane and the Flamethrower Turret; AttackConfig.Timings.Swing and .Stream, AttackMotion):
   rigid parts only turn about a real pivot and keep their size. The crane's boom turns to face the strike, its ball is
   pulled back on its rigid cable, drops through the bottom of its swing and lets go, flies to the face, holds there
   squashed (the hit-stop), bounces off into the snow and sinks; a new ball fades in on the hook and swings to rest. The
   turret turns and lifts its gun about its pivot, the muzzle dips (the charge), kicks up as it fires, and a stream of
   fire travels to the block, splashes, pulses and is cut; the gun settles and turns back. Each: the whoosh as the strike
   starts, the impact at contact, a white glint. Studio: FireNow(id), SetTimeScale(scale) (the Swing Lab).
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
StudioAttackAt (seconds, set on the client: every attack that has started is pinned at that second of its timeline).
In Studio it also publishes StudioAttackStrikes (JSON: strikes shown per building) each second.
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AttackConfig = require(ReplicatedStorage.AttackConfig)
local AttackMotion = require(ReplicatedStorage.AttackMotion)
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
local timeScale = 1 -- (Studio: the Swing Lab's slow motion for the attacks, SetTimeScale)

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
		if actor.weighty then
			-- (a white glint on the ice at the contact)
			flash(point + normal * 0.3, Color3.new(1, 1, 1), RULES.Flash.Glint * actor.scale, RULES.Flash.GlintSeconds)
		end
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

-- (the pilot's: the ball's sizes back after a squash; the turret's charge glow, fire front and flow off)
local function unsquash(set)
	for _, piece in set and set.pieces or {} do
		if piece.squashed then
			piece.squashed = false
			piece.copy.Size = piece.size0
		end
	end
end

local function streamOff(rec)
	if rec.charge and rec.charge.Transparency < 1 then
		rec.charge.Transparency = 1
	end
	if rec.fireHead then
		rec.fireHead.emitter.Rate = 0
	end
	if rec.flow then
		rec.flow.emitter.Rate = 0
	end
end

local function finish(actor)
	local rec = actor.rec
	if actor.set then
		unsquash(actor.set)
		showOriginals(rec, actor.set.pieces, true)
	end
	if actor.crane and actor.crane.rig then
		showOriginals(rec, actor.crane.rig.pieces, true)
	end
	if actor.turret and actor.turret.rig then
		showOriginals(rec, actor.turret.rig.pieces, true)
		showOriginals(rec, actor.turret.rig.yawPieces, true)
	end
	if rec.smear then
		rec.smear.beam.Enabled = false
	end
	if actor.turret then
		streamOff(rec)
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
		beams.wide.Segments, beams.core.Segments = 10, 10 -- (it bends from the barrel: AttackConfig Timings.Stream.Bend)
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

-- The weighty pilot: the Wrecking Crane and the Flamethrower Turret ------------------------------------------------------
-- (AttackConfig.Timings.Swing and .Stream, AttackMotion; BUILDING_ATTACKS_REPORT.md, "Redo".) Rigid parts only turn about
-- a real pivot and keep their size (but the ball's squash at contact, at most 10%). What can't reach the block from its
-- pad sends something that travels: the crane lets its ball go at the bottom of its swing, the turret fires a stream.
-- Anticipation, a fast strike, a hit-stop at contact (its length kept in real time), a recoil that overshoots and
-- settles; the whoosh as the strike starts, the impact at contact (strike).

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-4 then f.Unit else nil
end

-- The turn about the vertical that takes direction `from` onto `to` (both flat), radians.
local function signedYaw(from: Vector3, to: Vector3): number
	return math.atan2(from:Cross(to).Y, from:Dot(to))
end

local function aboutVertical(point: Vector3, angle: number): CFrame
	return CFrame.new(point) * CFrame.Angles(0, angle, 0) * CFrame.new(-point)
end

local function place(part: BasePart, frame: CFrame)
	table.insert(moveParts, part)
	table.insert(moveFrames, frame)
end

local function setFade(pieces, value: number)
	for _, piece in pieces do
		if piece.copy.LocalTransparencyModifier ~= value then
			piece.copy.LocalTransparencyModifier = value
		end
	end
end

-- The pieces at `frame`, squashed by q (0..0.1) against the face at `point`: q shorter along the face's normal, half that
-- wider across it (each piece's size along its own axes, so a squash of the ball's own mesh); q = 0 puts sizes back.
local function placeSquashed(set, frame: CFrame, point: Vector3, normal: Vector3, q: number)
	for _, piece in set.pieces do
		local copy = piece.copy
		piece.size0 = piece.size0 or copy.Size
		local cf = frame * piece.offset
		if q > 1e-3 then
			local rel = cf.Position - point
			local along = normal * rel:Dot(normal)
			local function grow(axis: Vector3): number
				local d = axis:Dot(normal)
				return math.sqrt(((1 - q) * d) ^ 2 + (1 + q / 2) ^ 2 * (1 - d * d))
			end
			local size0 = piece.size0
			copy.Size = Vector3.new(size0.X * grow(cf.RightVector), size0.Y * grow(cf.UpVector), size0.Z * grow(cf.LookVector))
			piece.squashed = true
			cf = CFrame.new(point + along * (1 - q) + (rel - along) * (1 + q / 2)) * cf.Rotation
		elseif piece.squashed then
			piece.squashed = false
			copy.Size = piece.size0
		end
		place(copy, cf)
	end
end

-- A building's whoosh as its strike starts (your own plot only: another plot's one sound is its impact).
local function playCue(actor, cue: string?, db: number?, speed: number, point: Vector3)
	local rec = actor.rec
	if not cue or not db or not rec.mine or not actor.mode then
		return
	end
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - point).Magnitude else 0
	local options = { Faded = actor.faded, Soft = actor.soft, Ducked = now - IceBlocks.LastOwnTap() < RULES.Sound.QuietAfterTap }
	local volume = AttackRules.Volume(AttackRules.Db({ Db = db }, rec.tier, options), distance, true)
	if volume < 0.002 or not gate:Take(now, rec.key .. ":Whoosh", true) then
		return
	end
	Audio.Play(cue, { Volume = volume, Speed = speed })
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true

-- The ground's height under a point (the snow, the mound), or fallback.
local function groundBelow(at: Vector3, fallback: number): number
	local skip = { folder }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(skip, other.Character)
		end
	end
	groundParams.FilterDescendantsInstances = skip
	local hit = Workspace:Raycast(at + UP * 12, -UP * 60, groundParams)
	return if hit then hit.Position.Y else fallback
end

-- The crane ---------------------------------------------------------------------------------------------------------------

-- The parts that turn with the boom (copies), tiers 1-4.
local function slewSet(rec)
	if rec.rig ~= nil then
		return rec.rig or nil
	end
	local rig = rec.spec.Rig and rec.spec.Rig[rec.tier]
	local set = false
	if rig and rec.station.real then
		local found = findParts(rec.station, rig.Slew)
		if #found > 0 then
			set = { pieces = copyPieces(found), spec = rig }
		end
	end
	rec.rig = set
	return set or nil
end

-- A point on the vertical the boom turns about.
local function slewAxis(rec, rig): Vector3?
	local axis = rig.spec.Axis or {}
	local station = rec.station
	if axis.Local then
		local scale = if station.inst:IsA("Model") then (station.inst :: Model):GetScale() else 1
		return station.part.CFrame:PointToWorldSpace(axis.Local * scale)
	end
	for _, item in (axis.Part and findParts(station, { axis.Part })) or {} do
		if not item.upgrade then
			return item.orig.Position
		end
	end
	return nil
end

-- The boom's turn at t (radians): to face the strike (InOut), held through the hit, back past rest and settling.
local function slewAt(c, t: number): number
	if c.slewTo == 0 then
		return 0
	end
	local m, times = c.m, c.T
	if t < times.Free then
		return c.slewTo * AttackMotion.InOut(t / math.max(m.Slew, 1e-3), m.SlewPower)
	elseif t < times.Free + m.SlewBack then
		return c.slewTo * (1 - AttackMotion.Settle((t - times.Free) / m.SlewBack, m.SlewBounces, m.SlewDecay))
	end
	return 0
end

-- The ball's frame hanging on its rigid cable, swung theta (radians, + towards the strike) in the strike's plane, the boom
-- turned phi.
local function craneHung(c, phi: number, theta: number): CFrame
	local hung = CFrame.new(c.hang) * CFrame.fromAxisAngle(c.axisRest, theta) * CFrame.new(c.centre - c.hang) * c.rot
	return if phi ~= 0 then aboutVertical(c.axisPoint, phi) * hung else hung
end

local function launchCrane(rec, view, actor): boolean
	local station, spec = rec.station, rec.spec
	local m = table.clone(TIMINGS.Swing)
	local set = flyingSet(rec, "A")
	if not set then
		return false
	end
	local rot = station.part.CFrame.Rotation
	local hang, centre, back
	if set.copies then
		-- the station's own ball, hanging from its Pivot (the boom's tip) with its centre at Work
		local pivot = workPoint(station, "Pivot")
		if not pivot then
			return false
		end
		hang, centre = pivot.WorldPosition, set.work.WorldPosition
		local rig = spec.Rig and spec.Rig[rec.tier]
		back = if rig and rig.Back then rig.Back else m.PhantomBack
	else
		-- a dark tower's (a stand-in's) spiked ball on a glowing chain under its Work point
		hang = set.work.WorldPosition
		centre = hang - UP * m.PhantomChain * actor.scale
		back = m.PhantomBack
	end
	local length = (hang - centre).Magnitude
	if length < 0.3 then
		return false
	end
	local radius
	if set.copies then
		local low, high = restLayout(set, CFrame.new(centre) * rot)
		radius = math.max(high.X - low.X, high.Z - low.Z) / 2
	else
		radius = set.radius
	end
	local point, normal, across = aimAt(rec, view, centre, actor.soft)
	actor.normal, actor.across, actor.point, actor.from = normal, across, point, centre
	actor.points = { point }
	local contact = point + normal * radius * (1 - m.ContactDepth)
	-- the boom turns about its own vertical to face the strike (at most SlewMax)
	local rig = slewSet(rec)
	local axisPoint = rig and slewAxis(rec, rig)
	local slewTo = 0
	if rig and axisPoint then
		local from, to = flat(hang - axisPoint), flat(contact - axisPoint)
		if from and to then
			local limit = math.rad(m.SlewMax)
			slewTo = math.clamp(signedYaw(from, to), -limit, limit)
		end
		for _, piece in rig.pieces do
			piece.rest = piece.orig.CFrame
		end
		showOriginals(rec, rig.pieces, false)
	else
		rig, axisPoint = nil, hang
	end
	-- the pendulum swings in the plane towards the strike, as seen from the boom once turned
	local dir = flat(contact - aboutVertical(axisPoint, slewTo) * hang) or flat(contact - hang) or flat(-rot.LookVector) or Vector3.zAxis
	local dirRest = CFrame.Angles(0, -slewTo, 0):VectorToWorldSpace(dir)
	local times = AttackMotion.SwingTimes(m)
	local c = {
		m = m, T = times, set = set, rig = rig, axisPoint = axisPoint, slewTo = slewTo, hang = hang, centre = centre, rot = rot,
		radius = radius, length = length, back = back, axisRest = dirRest:Cross(UP).Unit, contact = contact, trail = {},
		rope = rot:VectorToObjectSpace(UP), -- (from the ball up its cable, in the ball's own frame)
	}
	-- the release: where the cable lets go, and the flight from there to the face
	local phi = slewAt(c, times.Release)
	local releaseCF = craneHung(c, phi, AttackMotion.SwingAngle(m, times.Release, back))
	local velocity = AttackMotion.Ballistic(releaseCF.Position, contact, m.Fly, m.FlyGravity)
	local ropeDir = (aboutVertical(axisPoint, phi) * hang - releaseCF.Position).Unit
	c.releaseCF, c.velocity = releaseCF, velocity
	c.trailTurn = rotationBetween(ropeDir, -velocity.Unit) -- (its rope swings round to trail behind it)
	c.contactCF = CFrame.new(contact) * c.trailTurn * releaseCF.Rotation
	-- the bounce off the face, landing in the snow exactly Recoil seconds later, tumbling
	local k = math.sqrt(math.max(actor.scale, 0.3))
	c.bounce = AttackMotion.Bounce(normal, m.BounceOut * k, m.BounceUp * k)
	local landAt = contact + Vector3.new(c.bounce.X, 0, c.bounce.Z) * m.Recoil
	c.landY = groundBelow(landAt, station.part.Position.Y) + radius * 0.55
	c.bounceGravity = AttackMotion.BounceGravity(contact.Y, c.bounce.Y, c.landY, m.Recoil)
	local spin = normal:Cross(UP)
	c.spinAxis = if spin.Magnitude > 1e-3 then spin.Unit else Vector3.xAxis
	c.landCF = CFrame.new(AttackMotion.At(contact, c.bounce, c.bounceGravity, m.Recoil)) * CFrame.fromAxisAngle(c.spinAxis, m.BounceSpin * m.Recoil)
		* c.contactCF.Rotation
	actor.set = set
	actor.crane = c
	actor.holds = { { times.Contact, times.Free } }
	showOriginals(rec, set.pieces, false)
	if not set.copies then
		setFade(set.pieces, 1) -- (the phantom fades in)
	end
	local beams = beamsFor(rec)
	actor.beams = if set.copies or not beams.line then {} else { beams.line }
	return true
end

local function smearFor(rec)
	if rec.smear then
		return rec.smear
	end
	local a0, a1 = terrainAttachment("AttackSmearFrom"), terrainAttachment("AttackSmearTo")
	local beam = Instance.new("Beam")
	beam.Name = "AttackSmear"
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Texture = texture("BeamGlow", "SoftGlow")
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.Color = ColorSequence.new(rec.look.Light or rec.look.Colour)
	beam.LightEmission = 0.25
	beam.LightInfluence = 0.4
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Transparency = NumberSequence.new(1, 0.35)
	beam.Enabled = false
	beam.Parent = a0
	rec.smear = { a0 = a0, a1 = a1, beam = beam }
	return rec.smear
end

-- The smear behind the ball: from where it was Smear seconds ago (the timeline's) to where it is.
local function smearStep(actor, c, t: number, position: Vector3?)
	local smear = (position or actor.rec.smear) and smearFor(actor.rec)
	if not smear then
		return
	end
	if not position or c.m.Smear <= 0 then
		smear.beam.Enabled = false
		return
	end
	local trail = c.trail
	table.insert(trail, { t = t, p = position })
	while #trail > 2 and trail[2].t <= t - c.m.Smear do
		table.remove(trail, 1)
	end
	local from = trail[1].p
	if #trail >= 2 and trail[1].t < t - c.m.Smear then
		local a, b = trail[1], trail[2]
		from = a.p:Lerp(b.p, math.clamp((t - c.m.Smear - a.t) / math.max(b.t - a.t, 1e-4), 0, 1))
	end
	local show = (position - from).Magnitude > c.radius * 0.6
	smear.beam.Enabled = show
	if show then
		smear.a0.WorldPosition = from
		smear.a1.WorldPosition = position
		smear.beam.Width0, smear.beam.Width1 = c.radius * 0.4, c.radius * 1.8
	end
end

-- A puff of snow where the ball lands (your own plot, full effects).
local function landPuff(actor, position: Vector3)
	if actor.mode ~= "Full" then
		return
	end
	local impact = impactEmitters(actor.rec)
	for _, item in impact.emitters do
		if item.spec == AttackConfig.Particles.Puff then
			(item.emitter.Parent :: Attachment).CFrame = upFrame(position, UP)
			sized(item.emitter, item.spec, actor.scale)
			item.emitter:Emit(2)
		end
	end
end

local function poseCrane(actor, t: number)
	local rec, c = actor.rec, actor.crane
	local m, times, set = c.m, c.T, c.set
	if actor.aborting and not actor.abortFrom then
		actor.abortFrom = { t = t, phi = slewAt(c, t), theta = c.theta or 0 }
	end
	local phi
	local ballCF, fade, squash = nil, 0, 0
	local smearAt = nil
	if actor.abortFrom then
		-- hurrying home: the boom and a hanging ball back to rest, a flying one fading where it is
		local s = smooth((t - actor.abortFrom.t) / 0.25)
		if s >= 1 then
			return false
		end
		phi = actor.abortFrom.phi * (1 - s)
		if c.released then
			ballCF, fade = c.lastCF, s
		else
			ballCF = craneHung(c, phi, actor.abortFrom.theta * (1 - s))
			fade = if set.copies then 0 else s
		end
	else
		if t >= times.End or (not set.copies and t >= math.max(times.Gone, times.SlewHome)) then
			return false
		end
		phi = slewAt(c, t)
		if t < times.Release then
			-- the wind-up (pulled back on its rigid cable), the breath at the top, the drop through the bottom
			c.theta = AttackMotion.SwingAngle(m, t, c.back)
			ballCF = craneHung(c, phi, c.theta)
			if not set.copies then
				fade = 1 - AttackMotion.Out(t / math.max(m.ReloadFade, 1e-3), 2)
			end
			if t >= times.Drop then
				smearAt = ballCF.Position
			end
		elseif t < times.Contact then
			-- let go: it flies to the face, its rope swinging round to trail behind it
			c.released = true
			local u = t - times.Release
			local turn = CFrame.identity:Lerp(c.trailTurn, AttackMotion.InOut(u / math.max(m.Fly * m.TrailShare, 1e-3), 2))
			ballCF = CFrame.new(AttackMotion.At(c.releaseCF.Position, c.velocity, m.FlyGravity, u)) * turn * c.releaseCF.Rotation
			smearAt = ballCF.Position
		elseif t < times.Free then
			-- contact: frozen, squashed against the face
			c.released = true
			ballCF, squash = c.contactCF, m.Squash
		elseif t < times.Landed then
			-- the bounce off the face, tumbling into the snow
			local u = t - times.Free
			ballCF = CFrame.new(AttackMotion.At(c.contact, c.bounce, c.bounceGravity, u)) * CFrame.fromAxisAngle(c.spinAxis, m.BounceSpin * u)
				* c.contactCF.Rotation
			squash = m.Squash * (1 - AttackMotion.Out(u / 0.06, 2))
		elseif t < times.Gone then
			-- landed: it sinks out of sight
			if not c.puffed then
				c.puffed = true
				landPuff(actor, c.landCF.Position - UP * c.radius * 0.4)
			end
			local u = (t - times.Landed) / math.max(m.Sink, 1e-3)
			ballCF = CFrame.new(-UP * c.radius * 2.2 * AttackMotion.In(u, 2)) * c.landCF
			fade = AttackMotion.In(u, 3)
		else
			-- a new ball fades in on the hook, swinging, and settles to rest
			local u = t - times.Gone
			ballCF = craneHung(c, phi, math.rad(m.ReloadAngle) * AttackMotion.Wobble(u / math.max(m.Reload, 1e-3), m.ReloadBounces, m.ReloadDecay))
			fade = 1 - AttackMotion.Out(u / math.max(m.ReloadFade, 1e-3), 2)
		end
		-- the whoosh as the drop starts
		if not c.whooshed and t >= times.Drop then
			c.whooshed = true
			playCue(actor, rec.spec.Whoosh, rec.spec.WhooshDb, m.WhooshSpeed, ballCF.Position)
		end
	end
	c.lastCF = ballCF
	-- the boom (its copies turned about its axis)
	if c.rig then
		local turn = aboutVertical(c.axisPoint, phi)
		for _, piece in c.rig.pieces do
			place(piece.copy, turn * piece.rest)
		end
	end
	placeSquashed(set, ballCF, actor.point, actor.normal, squash)
	setFade(set.pieces, fade)
	smearStep(actor, c, t, smearAt)
	-- a phantom's glowing chain: up to the hook while it hangs, trailing behind it once let go
	local beams = rec.beams
	if beams and beams.line and not set.copies then
		local show = fade < 0.6 and (t < times.Landed or actor.abortFrom ~= nil)
		beams.line.Enabled = show
		if show then
			local up = ballCF:VectorToWorldSpace(c.rope)
			beams.a0.WorldPosition = ballCF.Position + up * c.radius * 0.8
			beams.a1.WorldPosition = if c.released then ballCF.Position + up * c.length else aboutVertical(c.axisPoint, phi) * c.hang
		end
	end
	return true
end

-- The turret --------------------------------------------------------------------------------------------------------------

-- The parts that aim (copies): the gun, which turns and pitches about the pivot, and its mount, which only turns.
local function turretRig(rec)
	if rec.turret ~= nil then
		return rec.turret or nil
	end
	local aim = rec.spec.Aim and rec.spec.Aim[rec.tier]
	local rig = false
	if aim and rec.station.real then
		local found = findParts(rec.station, aim.A)
		if #found > 0 then
			local yaw = if aim.Yaw and #aim.Yaw > 0 then findParts(rec.station, aim.Yaw) else {}
			rig = { pieces = copyPieces(found), yawPieces = copyPieces(yaw), aim = aim }
		end
	end
	rec.turret = rig
	return rig or nil
end

-- The point the gun turns and pitches about (AttackConfig Aim Axis).
local function turretPivot(rec, rig, work: Attachment): Vector3?
	local axis = rig.aim.Axis or {}
	if axis.Attachment then
		local att = workPoint(rec.station, axis.Attachment)
		return att and att.WorldPosition
	end
	local name = axis.Centre or axis.Part
	local part = nil
	for _, item in (name and findParts(rec.station, { name })) or {} do
		if not item.upgrade then
			part = item.orig
			break
		end
	end
	if not part then
		return nil
	elseif axis.Centre then
		return part.Position
	end
	-- the vertical through the part: the pivot is where the barrel's line back from the nozzle meets it
	local nozzle, barrel = work.WorldPosition, work.WorldCFrame.UpVector
	local flatBarrel = Vector3.new(barrel.X, 0, barrel.Z)
	if flatBarrel.Magnitude < 1e-3 then
		return Vector3.new(part.Position.X, nozzle.Y, part.Position.Z)
	end
	local rel = Vector3.new(nozzle.X - part.Position.X, 0, nozzle.Z - part.Position.Z)
	return nozzle - barrel * (rel:Dot(flatBarrel) / flatBarrel:Dot(flatBarrel))
end

local function launchTurret(rec, view, actor): boolean
	local station, spec = rec.station, rec.spec
	local m = table.clone(TIMINGS.Stream)
	local work = workPoint(station, "Work")
	if not work then
		return false
	end
	local nozzle, barrel = work.WorldPosition, work.WorldCFrame.UpVector
	local point, normal, across = aimAt(rec, view, nozzle, actor.soft)
	actor.normal, actor.across, actor.point, actor.from, actor.work = normal, across, point, nozzle, work
	actor.points = { point }
	for index = 2, spec.Strikes do
		actor.points[index] = point + across * ((math.random() - 0.5) * 0.8 * actor.scale)
	end
	local tu = { m = m, T = AttackMotion.StreamTimes(m, spec.Strikes), nozzle = nozzle, barrel = barrel, yaw = 0, pitch = 0 }
	local rig = turretRig(rec)
	local pivot = rig and turretPivot(rec, rig, work)
	if rig and pivot then
		tu.rig, tu.pivot = rig, pivot
		for _, piece in rig.pieces do
			piece.rest = piece.orig.CFrame
		end
		for _, piece in rig.yawPieces do
			piece.rest = piece.orig.CFrame
		end
		local to = point - pivot
		local from, toFlat = flat(barrel), flat(to)
		if from and toFlat then
			local limit = math.rad(rig.aim.YawMax or m.YawMax)
			tu.yaw = math.clamp(signedYaw(from, toFlat), -limit, limit)
		end
		local limit = math.rad(m.PitchMax)
		tu.pitch = math.clamp(math.asin(math.clamp(to.Unit.Y, -1, 1)) - math.asin(math.clamp(barrel.Y, -1, 1)), -limit, limit)
		tu.pitchAxis = (from or Vector3.zAxis):Cross(UP).Unit -- (+ raises the muzzle)
		showOriginals(rec, rig.pieces, false)
		showOriginals(rec, rig.yawPieces, false)
	end
	local beams = beamsFor(rec)
	-- (mostly its own colour, so it reads on snow by day: AttackConfig Timings.Stream CoreGlow, WideGlow, CoreSee, WideSee)
	beams.core.LightEmission, beams.wide.LightEmission = m.CoreGlow, m.WideGlow
	beams.core.Transparency = NumberSequence.new(m.CoreSee, math.min(m.CoreSee + 0.25, 1))
	beams.wide.Transparency = NumberSequence.new(m.WideSee, math.min(m.WideSee + 0.15, 1))
	actor.beams = { beams.wide, beams.core }
	actor.turret = tu
	actor.holds = { { tu.T.Contact, tu.T.Contact + m.HitStop } }
	return true
end

-- The gun turned yaw about the vertical through its pivot and pitched about its own horizontal there.
local function gunAt(tu, yaw: number, pitch: number): CFrame
	return CFrame.new(tu.pivot) * CFrame.Angles(0, yaw, 0) * CFrame.fromAxisAngle(tu.pitchAxis, pitch) * CFrame.new(-tu.pivot)
end

-- A recoil kick's share at tau seconds after its shot: up fast (Out), then past rest and back, settling (Wobble).
local function kickCurve(m, tau: number): number
	if tau <= 0 then
		return 0
	elseif tau < m.Kick then
		return AttackMotion.Out(tau / m.Kick, 2)
	end
	tau -= m.Kick
	return if tau < m.Settle then AttackMotion.Wobble(tau / m.Settle, m.SettleBounces, m.SettleDecay) else 0
end

local function chargePart(rec): Part
	if not rec.charge then
		rec.charge = newPart("AttackCharge", Enum.PartType.Ball)
		rec.charge.Material = Enum.Material.Neon
		rec.charge.Transparency = 1
	end
	rec.charge.Color = rec.look.Light or rec.look.Colour
	return rec.charge
end

local function fireHeadFor(rec)
	if not rec.fireHead then
		local att = terrainAttachment("AttackFireHead")
		rec.fireHead = { att = att, emitter = makeEmitter(AttackConfig.Particles.FireHead, rec.look, att) }
	end
	return rec.fireHead
end

local function poseTurret(actor, t: number)
	local rec, tu = actor.rec, actor.turret
	local m, times = tu.m, tu.T
	local k = actor.scale
	local beams = rec.beams
	if actor.aborting and not actor.abortFrom then
		actor.abortFrom = { t = t, yaw = tu.yawNow or 0, pitch = tu.pitchNow or 0 }
	end
	-- (the hit-stop: the first kick and the stream's flicker hold still)
	local held = if t < times.Contact then t elseif t < times.Contact + m.HitStop then times.Contact else t - m.HitStop
	local yaw, pitch
	if actor.abortFrom then
		local s = smooth((t - actor.abortFrom.t) / 0.25)
		if s >= 1 then
			return false
		end
		yaw, pitch = actor.abortFrom.yaw * (1 - s), actor.abortFrom.pitch * (1 - s)
	else
		if t >= times.End then
			return false
		end
		-- the aim: turned and lifted to the strike, past it and back; held through the blast; back to rest after
		local aim
		if t < m.Aim then
			aim = AttackMotion.Settle(t / m.Aim, m.AimBounces, m.AimDecay)
		elseif t < times.Cut then
			aim = 1
		else
			aim = 1 - AttackMotion.Settle((t - times.Cut) / math.max(m.Return, 1e-3), m.ReturnBounces, m.ReturnDecay)
		end
		-- the charge: the muzzle dips, then the recoil kicks it up; each later pulse a smaller kick
		local charge = 0
		if t >= m.Aim and t < times.Fire then
			charge = -m.ChargeDegrees * AttackMotion.In((t - m.Aim) / math.max(m.Charge, 1e-3), m.ChargePower)
		elseif t >= times.Fire and t < times.Fire + m.Kick then
			charge = -m.ChargeDegrees * (1 - AttackMotion.Out((t - times.Fire) / m.Kick, 2))
		end
		local kick = m.KickDegrees * kickCurve(m, held - times.Fire)
		for index = 2, #times.Launches do
			kick += m.PulseDegrees * kickCurve(m, t - times.Launches[index])
		end
		yaw, pitch = tu.yaw * aim, tu.pitch * aim + math.rad(charge + kick)
	end
	tu.yawNow, tu.pitchNow = yaw, pitch
	local nozzle, barrel = tu.nozzle, tu.barrel
	if tu.rig then
		local gun = gunAt(tu, yaw, pitch)
		local turn = aboutVertical(tu.pivot, yaw)
		for _, piece in tu.rig.pieces do
			place(piece.copy, gun * piece.rest)
		end
		for _, piece in tu.rig.yawPieces do
			place(piece.copy, turn * piece.rest)
		end
		nozzle, barrel = gun * tu.nozzle, gun:VectorToWorldSpace(tu.barrel)
	end
	if actor.abortFrom then
		for _, beam in actor.beams do
			beam.Enabled = false
		end
		streamOff(rec)
		return true
	end
	-- the charge glowing in the nozzle
	if t >= m.Aim and t < times.Fire then
		local glow = chargePart(rec)
		local s = math.clamp((t - m.Aim) / math.max(m.Charge, 1e-3), 0, 1)
		glow.Size = Vector3.one * (0.3 + 0.6 * AttackMotion.In(s, 2)) * k
		glow.Transparency = 0.55 - 0.45 * s
		place(glow, CFrame.new(nozzle))
	elseif rec.charge and rec.charge.Transparency < 1 then
		rec.charge.Transparency = 1
	end
	-- the shot: a muzzle flash and the whoosh
	if not tu.fired and t >= times.Fire then
		tu.fired = true
		tu.fireFrom = nozzle
		flash(nozzle + barrel * 0.3 * k, rec.look.Light or rec.look.Colour, 1.3 * k, 0.12)
		playCue(actor, rec.spec.Whoosh, rec.spec.WhooshDb, AttackRules.SoundSpeed(rec.spec, rec.tier), nozzle)
	end
	local live = t >= times.Fire and t < times.Cut + m.Cut
	for _, beam in actor.beams do
		beam.Enabled = live
	end
	local head = rec.fireHead
	local headOn, flowOn = false, false
	if live then
		local index = math.clamp(actor.struck, 1, rec.spec.Strikes)
		local from, to, bend, grow = nozzle, actor.points[index], m.Bend, 1
		if t < times.Contact then
			-- the fire's front travelling to the block, flames left hanging along its path
			grow = AttackMotion.Out((t - times.Fire) / math.max(m.Travel, 1e-3), m.TravelPower)
			to = tu.fireFrom:Lerp(actor.points[1], grow)
			headOn = actor.mode == "Full"
			if headOn then
				head = fireHeadFor(rec)
				head.att.CFrame = upFrame(to, UP)
				sized(head.emitter, AttackConfig.Particles.FireHead, k)
			end
		elseif t >= times.Cut then
			-- cut: its tail runs out to the block
			tu.cutFrom = tu.cutFrom or nozzle
			from = tu.cutFrom:Lerp(to, AttackMotion.Out((t - times.Cut) / math.max(m.Cut, 1e-3), 2))
			bend = 0
		else
			flowOn = actor.mode == "Full"
		end
		-- (it leaves the nozzle along the barrel and bends to the block: a kick whips it)
		local curve = if tu.rig then bend * (to - from).Magnitude else 0
		beams.a0.CFrame = CFrame.lookAt(from, from + barrel) * CFrame.Angles(0, math.pi / 2, 0)
		beams.a1.CFrame = CFrame.new(to)
		local flicker = 1 + 0.15 * math.sin(held * 47) + 0.1 * math.sin(held * 29)
		local nearWidth, farWidth = m.WidthNozzle * k * flicker, (m.WidthNozzle + (m.WidthBlock - m.WidthNozzle) * grow) * k * flicker
		for _, beam in actor.beams do
			beam.CurveSize0, beam.CurveSize1 = curve, 0
			local wide = if beam == beams.wide then 2 else 1
			beam.Width0, beam.Width1 = nearWidth * wide, farWidth * wide
		end
		if flowOn then
			local spec = AttackConfig.Particles.Flow
			local flow = rec.flow
			if not flow then
				local att = terrainAttachment("AttackFlow")
				flow = { att = att, emitter = makeEmitter(spec, rec.look, att) }
				rec.flow = flow
			end
			flow.att.CFrame = upFrame(from, (to - from).Unit)
			flow.emitter.Size = NumberSequence.new(spec.Size[1] * k, spec.Size[2] * k)
			flow.emitter.Speed = NumberRange.new((to - from).Magnitude / spec.Lifetime[2])
			flow.emitter.Rate = spec.Rate * math.min(k, 1.5)
		end
	end
	if head then
		head.emitter.Rate = if headOn then AttackConfig.Particles.FireHead.Rate * math.min(k, 1.5) else 0
	end
	if rec.flow and not flowOn then
		rec.flow.emitter.Rate = 0
	end
	return true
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
	-- the weighty pilot: the crane and the turret
	if kind == "Swing" or kind == "Stream" then
		actor.weighty = true
		local ok = if kind == "Swing" then launchCrane(rec, view, actor) else launchTurret(rec, view, actor)
		if not ok then
			if actor.set or actor.crane or actor.turret then
				finish(actor)
			end
			return
		end
		rec.actor = actor
		for _, callback in launchListeners do
			task.spawn(callback, station, rec.mine)
		end
		return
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
		if kind == "Peck" or kind == "Chisel" or kind == "Drill" then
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
		elseif kind == "Beam" then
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
		actor.restPose = if set.copies then restCF else CFrame.new(restCF.Position) * restRot
		actor.tip = tip
		actor.reach = tip.Y
		local rotation = rotationBetween(actor.restPose.UpVector, dir) * actor.restPose.Rotation
		actor.hitPose = CFrame.new(point - rotation:VectorToWorldSpace(tip)) * rotation
		showOriginals(rec, set.pieces, false)
		if kind == "Drill" then
			for _, piece in set.pieces do
				piece.copy.LocalTransparencyModifier = 1 -- (it burrows first: shown as it rises)
			end
		end
	end
	-- the lamp or mirror turning towards the block
	if kind == "Glow" or kind == "Beam" then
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
	end
	if frame then
		placePieces(set, frame)
	end
	-- the line: from the station's work point to the flying part
	local beams = rec.beams
	if beams and beams.line then
		local from = actor.from
		local away = lineTo and (lineTo - from).Magnitude > 0.6
		beams.line.Enabled = away == true
		if away then
			beams.a0.WorldPosition = from
			beams.a1.WorldPosition = lineTo
		end
	end
	return true
end

-- The lamp or mirror: turned towards the block by `s` (0..1); returns the work point's position now.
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
	if actor.holds and not actor.aborting then
		for _, hold in actor.holds do
			if actor.t >= hold[1] and actor.t < hold[2] then
				speed = 1 -- (a hit-stop keeps its length in real time, however fast the building attacks)
				break
			end
		end
	end
	if IS_STUDIO and actor.struck >= 1 and not actor.aborting then
		-- (Studio, StudioAttackHold: a building id, or "All": its attack held at its first strike, for still pictures)
		local hold = Workspace:GetAttribute("StudioAttackHold")
		if hold == "All" or hold == rec.station.id then
			speed = 0
		end
	end
	-- (Studio, StudioAttackAt: every started attack's clock pinned at that second, for frame-by-frame pictures)
	local pinned = if IS_STUDIO and not actor.aborting then Workspace:GetAttribute("StudioAttackAt") else nil
	if type(pinned) == "number" then
		actor.t = math.max(pinned, 0)
	else
		actor.t += dt * speed * timeScale
	end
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
	if kind == "Swing" then
		return poseCrane(actor, t)
	elseif kind == "Stream" then
		return poseTurret(actor, t)
	elseif kind == "Peck" or kind == "Chisel" or kind == "Drill" then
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
	if rec.rig then
		drop(rec.rig)
	end
	if rec.turret then
		drop(rec.turret)
		drop({ pieces = rec.turret.yawPieces })
	end
	for _, item in { rec.smear and rec.smear.a0, rec.smear and rec.smear.a1, rec.charge, rec.fireHead and rec.fireHead.att } do
		item:Destroy()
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

-- Studio (the Swing Lab): your own plot's building attacks now (its next attack starts at once if the block is there and
-- the buildings are dealing damage); false if you have no such station.
function BuildingAttacks.FireNow(id: string): boolean
	if not IS_STUDIO then
		return false
	end
	local found = false
	for _, rec in records do
		if rec.station.id == id and not rec.fence and rec.station.plot:GetAttribute("Owner") == player.UserId then
			found = true
			if not rec.actor then
				rec.nextAt = 0
			end
		end
	end
	return found
end

-- Studio (the Swing Lab's slow motion): every attack's clock times this (1: normal).
function BuildingAttacks.SetTimeScale(scale: number)
	if IS_STUDIO then
		timeScale = math.clamp(scale, 0.05, 1)
	end
end

return BuildingAttacks
