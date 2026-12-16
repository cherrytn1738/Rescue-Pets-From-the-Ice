--[[
BuildingAttacks (client): every building physically attacks its plot's ice block (docs/GAME_DESIGN.md, "Buildings in
detail": "How each building attacks"; AttackConfig, AttackRules). Visuals only: they follow the server's building damage
(the plot's Block attribute BuildingsOn, IceBlockService) and change nothing the server decides.

 - An attack starts at its station and reaches the block on the building's own rhythm (AttackRules.Interval: faster
   with more copies, a little early or late each time), its animation faster too (AttackRules.Speed). Every building
   follows the same rules: rigid parts only turn about a real pivot and never stretch or slide (AttackConfig Rig, Aim,
   Fly: the station's own parts, copies with the originals hidden meanwhile); what can't reach the block from its pad
   sends something that travels; every hit has a wind-up, a fast strike, a hit-stop at contact, a jolt and chips on the
   block (not the turret's fire), then a recoil and a settle. A dark tower (tier 5) and a greybox stand-in build their
   own pieces at tower scale in the attack's colour. The crane and the turret are here; the other six are
   AttackMachines (the pick's scissor arm, the lamp's heat pulse, the mill's flying chisels, the drill under the snow,
   the pump's lava blob, the mirror's sunbeam), every number in AttackConfig.Timings.
 - The weighty pilot (the Wrecking Crane and the Flamethrower Turret; AttackConfig.Timings.Swing and .Stream, AttackMotion):
   rigid parts only turn about a real pivot and keep their size. The crane's long boom reaches over the block: it turns
   to face the strike while its ball swings back on its rigid cable, the ball drops into the face as a pendulum, holds
   there squashed (the hit-stop), bounces back on its cable, overshoots and settles, and the boom turns back; its chain
   (tiers 2-5) swings link by link. On your own plot the boom fades while it would hide the block from your camera. The
   turret turns and lifts its gun about its pivot, the muzzle dips (the charge), kicks up as it fires, and a stream of
   cartoon fire (AttackConfig.Fire: a red-orange rim, an orange body and a glowing white-yellow core, flame tongues,
   embers) travels to the block, splashes, licks up the face, pulses and is cut, leaving steam, a small wisp and a scorch
   that glows before it cools; the building's one light (the station's, borrowed) flashes at the nozzle and on the
   block. The gun settles and turns back. Each: the whoosh as the strike starts, the impact at contact, a white glint.
   Studio: FireNow(id), SetTimeScale(scale) (the Swing Lab).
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
StudioAttacksParts, JSON: its ms a frame by part: each attack kind's poses, Launch, Flashes, Marks, Move; and Moved,
the parts moved a frame, and Skipped, the moves skipped because the part was already there),
StudioAttackHold (a building id or "All", set on the client: its attacks freeze at their first strike, for still pictures).
StudioAttackAt (seconds, set on the client: every attack that has started is pinned at that second of its timeline).
StudioAttackOnly (a building id, "Fence" or "None", set on the client: only its attacks start, for still pictures).
StudioAttackReduced (true, set on the client: the attacks as with reduced effects, nothing else: their particles' cost).
In Studio it also publishes StudioAttackStrikes (JSON: strikes shown per building) each second, and StudioAttackSounds
(JSON: per "<cue>" its sounds Played, and those stopped by the cap at once (Gate) or too far to hear (Far)).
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
local AttackMachines = require(script.Parent.AttackMachines)
local IceBlocks = require(script.Parent.IceBlocks)
local SwingSounds = require(script.Parent.SwingSounds)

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
local craneRecords = {} -- [record] = true: every crane's (your own fades its boom out of your camera's way)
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

-- (Studio: StudioAttackReduced runs the attacks as with reduced effects, the rest of the game untouched: the particles'
-- share of the cost, tools/studio/attacks_perf.luau with SWITCH_OVERRIDE)
local function reduced(): boolean
	return player:GetAttribute("ReducedEffects") == true or (IS_STUDIO and Workspace:GetAttribute("StudioAttackReduced") == true)
end

local function smooth(s: number): number
	s = math.clamp(s, 0, 1)
	return s * s * (3 - 2 * s)
end

local function easeOut(s: number): number
	s = math.clamp(s, 0, 1)
	return 1 - (1 - s) * (1 - s)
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

local linePool = {} -- (a crack mark's lines)
local function dropMark(mark)
	mark.part.Transparency = 1
	mark.part.CFrame = CFrame.new(0, -500, 0)
	table.insert(markPool, mark.part)
	for _, line in mark.lines or {} do
		line.part.Transparency = 1
		line.part.CFrame = CFrame.new(0, -500, 0)
		table.insert(linePool, line.part)
	end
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

-- A small mark where an attack landed, on the block (it moves with the block), fading over its Life. hot: a colour it
-- glows in first (Neon) for hotShare of its life, cooling to its own (the turret's scorch, the lamp's melt). A mark with
-- Lines (the pick's and the mill's Crack) has that many thin crack lines running out from it across the face.
local function addMark(view, kind: string, point: Vector3, normal: Vector3, scale: number, cap: number, hot: Color3?, hotShare: number?)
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
	local glowing = hot ~= nil and (hotShare or 0) > 0
	part.Material = if glowing then Enum.Material.Neon else spec.Material
	part.Color = if glowing then hot :: Color3 else spec.Colour
	part.Transparency = spec.Transparency
	local across = if math.abs(normal.Y) > 0.9 then Vector3.xAxis else UP
	local world = CFrame.fromMatrix(point + normal * 0.08, normal, across) * CFrame.Angles(math.random() * math.pi * 2, 0, 0)
	local blockCF = view.block.CFrame
	local mark = { part = part, spec = spec, born = os.clock(), relative = blockCF:ToObjectSpace(world),
		hot = if glowing then hot else nil, hotShare = hotShare }
	if (spec.Lines or 0) > 0 then
		mark.lines = {}
		local u = (across - normal * across:Dot(normal)).Unit
		local v = normal:Cross(u)
		local turn = math.random() * math.pi * 2
		for index = 1, spec.Lines do
			local line = table.remove(linePool) or newPart("AttackMarkLine")
			line.Material = spec.Material
			line.Color = spec.LineColour
			line.Transparency = spec.Transparency
			local angle = turn + (index - 1) * (2 * math.pi / spec.Lines) + (math.random() - 0.5) * 0.9
			local dir = u * math.cos(angle) + v * math.sin(angle)
			local length = spec.LineLength * scale * (0.7 + math.random() * 0.6)
			line.Size = Vector3.new(spec.LineWidth * scale, 0.05, length)
			local centre = point + normal * 0.1 + dir * (length / 2 + size * 0.2)
			table.insert(mark.lines, { part = line, relative = blockCF:ToObjectSpace(CFrame.lookAt(centre, centre + dir, normal)) })
		end
	end
	table.insert(list, mark)
end

local moveParts, moveFrames = {}, {}
-- [part] = the frame it was last moved to through place(): a part asked to stay where it is isn't moved again (a still
-- boom, a pin at rest, a hit-stop's held pose), which BulkMoveTo would charge for all the same
local placedFrames = setmetatable({}, { __mode = "k" })
local placeSkips = 0 -- (Studio: the moves skipped this frame, for StudioAttacksParts)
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
					for _, line in mark.lines or {} do
						line.part.Transparency = transparency
					end
					if spec.To then
						mark.part.Color = spec.Colour:Lerp(spec.To, math.min(1, t * 1.6))
					end
				end
				if mark.hot then
					-- (glowing, cooling from its hot colour; then the dark mark)
					local cool = t / math.max(mark.hotShare, 1e-3)
					if cool >= 1 then
						mark.part.Material = spec.Material
						mark.part.Color = spec.Colour
						mark.hot = nil
					elseif math.abs(cool - (mark.cooled or -1)) >= 0.08 then
						mark.cooled = cool
						mark.part.Color = mark.hot:Lerp(spec.Colour, cool ^ 1.5)
					end
				end
				if moved or not mark.placed then
					mark.placed = true
					table.insert(moveParts, mark.part)
					table.insert(moveFrames, blockCF * mark.relative)
					for _, line in mark.lines or {} do
						table.insert(moveParts, line.part)
						table.insert(moveFrames, blockCF * line.relative)
					end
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

-- A burst whose colour is the same for every building (AttackConfig.Colours: the ice chips, snow, steam, water) shares
-- one emitter per particle and size with every station, on its own Terrain attachment, moved to each burst before it
-- emits: the particles stay where they were emitted, so it looks the same, but a busy plot draws one emitter of each
-- instead of one per building (each emitter that has particles out is a draw call).
local sharedBursts = {} -- ["<particle>@<size>"] = { att, emitter }
local function sharedBurst(name: string, spec, scale: number)
	local size = math.floor(scale * 20 + 0.5) / 20 -- (sizes 5% apart share one)
	local key = name .. "@" .. size
	local shared = sharedBursts[key]
	if shared == nil then
		local att = terrainAttachment("AttackBurst" .. name)
		local emitter = makeEmitter(spec, {}, att)
		if spec.Direction == "Down" then
			emitter.EmissionDirection = Enum.NormalId.Bottom
		end
		sized(emitter, spec, size)
		shared = { att = att, emitter = emitter }
		sharedBursts[key] = shared
	end
	return shared
end

-- The record's emitters for its impact bursts, made the first time it bursts: its own (in its look's colours) on three
-- Terrain attachments (out of the face, up the world, and out to one side); the shared ones are only named.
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
		if COLOURS[spec.Colour] then
			table.insert(impact.emitters, { shared = name, spec = spec })
			continue
		end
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
		local emitter = item.emitter
		if item.shared then
			local shared = sharedBurst(item.shared, item.spec, scale)
			local direction = item.spec.Direction
			shared.att.CFrame = if direction == "Side" then impact.side.CFrame
				elseif direction == "Up" or direction == "Down" then impact.up.CFrame
				else impact.out.CFrame
			emitter = shared.emitter
		else
			sized(emitter, item.spec, scale)
		end
		emitter:Emit(math.max(1, math.floor(item.spec.Count * math.min(scale, RULES.BurstGrowth) * share + 0.5)))
	end
end

-- Sounds ----------------------------------------------------------------------------------------------------------------

local soundCounts = {} -- (Studio: per cue, Played / Gate / Far: StudioAttackSounds)
local function countSound(cue: string, outcome: string)
	if IS_STUDIO then
		local counts = soundCounts[cue]
		if not counts then
			counts = { Played = 0, Gate = 0, Far = 0 }
			soundCounts[cue] = counts
		end
		counts[outcome] += 1
	end
end

-- The duck options at this moment: just after your own tap, or under a chord (a Crescendo's, a final blow's).
local function duckOptions(options, now: number)
	options.Ducked = now - IceBlocks.LastOwnTap() < RULES.Sound.QuietAfterTap
	options.Crescendo = now - SwingSounds.LastChordAt() < RULES.Sound.CrescendoDuck.Seconds
	return options
end

-- A building sound in 3D at `point`: your impacts on the block (full level anywhere on your plot), your whooshes at
-- the building, other plots' impacts fading out by 60 studs (AttackRules.RollOff).
local function play3D(cue: string, db: number?, speed: number, point: Vector3, isOwnPlot: boolean, whoosh: boolean?)
	local roll = AttackRules.RollOff(isOwnPlot, whoosh)
	Audio.PlayAt(cue, point, { Volume = AttackRules.Level(db), Speed = speed, RollOffMin = roll.Min, RollOffMax = roll.Max,
		RollOffMode = roll.Mode })
end

local function strikeSound(actor, strikeIndex: number, point: Vector3)
	local rec = actor.rec
	local spec = rec.spec
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local distance = if camera then (camera.CFrame.Position - point).Magnitude else 0
	local options = duckOptions({
		Repeat = strikeIndex > 1, Faded = actor.faded, Soft = actor.soft, Other = not rec.mine, Fence = rec.fence,
	}, now)
	local db = AttackRules.Db(spec, rec.tier, options)
	if db == nil then
		return
	end
	if not AttackRules.Audible(rec.mine, false, distance) then
		countSound(spec.Sound, "Far")
		return
	end
	if not gate:Take(now, rec.key, rec.mine) then
		countSound(spec.Sound, "Gate")
		return
	end
	countSound(spec.Sound, "Played")
	play3D(spec.Sound, db, AttackRules.SoundSpeed(spec, rec.tier), point, rec.mine)
	if spec.Phone then -- a heavy hit's crisp top for phone speakers, with the impact (speed 1: the mirror's stays on C)
		play3D(spec.Phone, db + spec.PhoneDb, 1, point, rec.mine)
	end
	if spec.Thump and strikeIndex == 1 and rec.mine and not actor.soft and not actor.faded then
		local thump = RULES.Sound.ThumpDb + RULES.Sound.TierDb * (rec.tier - 1) + (if options.Ducked then RULES.Sound.DuckDb else 0)
			+ (if options.Crescendo then RULES.Sound.CrescendoDuck.Db else 0)
		play3D(RULES.Sound.Thump, thump, AttackRules.SoundSpeed({}, rec.tier), point, true)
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
	return pieces, Vector3.zero, k -- (the crane swings its own ball: craneRig)
end

-- The record ---------------------------------------------------------------------------------------------------------

local function workPoint(station, name: string): Attachment?
	local point = station.point and station.point(name)
	return if point and point:IsA("Attachment") then point else nil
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

-- Actors: one attack in flight --------------------------------------------------------------------------------------------

local craneShow -- (the crane's originals or copies shown: The crane, below)
local fireStrike -- (the turret's fire on the block: The turret's fire, below)

local function strike(actor, index: number)
	local rec = actor.rec
	local now = os.clock()
	local point, normal = actor.points[index], actor.normal
	local fire = rec.spec.Kind == "Stream"
	rec.station.hitAt = now -- (the aura flares: BuildingEffects)
	if not actor.soft and actor.mode ~= nil then
		local colour = if fire then AttackConfig.FirePalette(rec.look.Palette).Core else rec.look.Light or rec.look.Colour
		flash(point + normal * 0.15, colour, RULES.Flash.Size * actor.scale)
		if actor.weighty then
			-- (a white glint on the ice at the contact)
			flash(point + normal * 0.3, Color3.new(1, 1, 1), RULES.Flash.Glint * actor.scale, RULES.Flash.GlintSeconds)
		end
	end
	if actor.mode == "Full" and takeImpact(now) then
		if fire then
			fireStrike(actor, index)
		else
			burst(rec, point, normal, actor.across, actor.scale, index)
		end
	end
	if (actor.mode == "Full" or actor.mode == "Reduced") and (index == 1 or rec.spec.Kind == "Chisel" or rec.spec.Kind == "Beam") then
		local hot = if fire then AttackConfig.FirePalette(rec.look.Palette).Body else actor.markHot
		addMark(actor.view, rec.spec.Mark, point, normal, actor.scale * (if actor.soft then RULES.Soft.Scale else 1), AttackRules.MarkCap(actor.mode),
			hot, if fire then AttackConfig.Fire.ScorchHot else actor.markHotShare)
	end
	if rec.spec.Jolt > 0 and index == 1 and not rec.fence
		and AttackRules.JoltAllowed(actor.mode, actor.soft, actor.faded, now - IceBlocks.LastOwnTap()) then
		IceBlocks.Jolt(actor.view.index, actor.joltDir or -normal, rec.spec.Jolt * (1 + 0.15 * (rec.tier - 1)), RULES.Jolt.Seconds)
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

local fireOff -- (the turret's fire out, its light given back: The turret's fire, below)
local paintFire, borrowLight, returnLight -- (the turret's fire: below)
local function streamOff(rec)
	if rec.charge and rec.charge.Transparency < 1 then
		rec.charge.Transparency = 1
	end
	fireOff(rec)
end

local function finish(actor)
	local rec = actor.rec
	if actor.crane then
		unsquash({ pieces = actor.crane.rig.swing })
		craneShow(rec, actor.crane.rig, false)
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
	if actor.machine then
		AttackMachines.Finish(actor)
	end
	rec.actor = nil
end

-- The record's two Terrain attachments for its beams (the turret's fire), made once.
local function beamsFor(rec)
	if not rec.beams then
		rec.beams = { a0 = terrainAttachment("AttackFrom"), a1 = terrainAttachment("AttackTo") }
	end
	return rec.beams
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
-- a real pivot and keep their size (but the ball's squash at contact, at most 10%). The crane's long boom brings its
-- ball to the face on its cable; the turret, which can't reach, fires a stream.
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
	if placedFrames[part] == frame then
		placeSkips += 1
		return
	end
	placedFrames[part] = frame
	table.insert(moveParts, part)
	table.insert(moveFrames, frame)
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
	local level = AttackRules.Db({ Db = db }, rec.tier, duckOptions({ Faded = actor.faded, Soft = actor.soft }, now))
	if not AttackRules.Audible(true, true, distance) then
		countSound(cue, "Far")
		return
	end
	if not gate:Take(now, rec.key .. ":Whoosh", true, true) then
		countSound(cue, "Gate")
		return
	end
	countSound(cue, "Played")
	play3D(cue, level, speed, point, true, true)
end

-- The crane ---------------------------------------------------------------------------------------------------------------
-- (AttackConfig Rig.) Its long boom reaches out over the block, so the ball hits the face still on its cable. The boom
-- and its superstructure (Slew) turn about the vertical through the SlewAxis attachment to face the strike; the ball, its
-- upgrades' balls and a rope (Swing) swing rigidly on the cable about the Pivot attachment (the boom's tip), a pendulum
-- (AttackMotion.PendulumAngle); the chain (tiers 2-5) swings link by link (copies of its first link along the cable,
-- AttackMotion.ChainSway), its meshes hidden meanwhile. The originals show at rest, the copies while it attacks. On your
-- own plot the boom, rope and chain fade while they would hide the block from your camera.

-- The station's rig: the copies, the chain's meshes and the attachments; nil for a stand-in (no rig, no attack).
local function craneRig(rec)
	if rec.crane ~= nil then
		return rec.crane or nil
	end
	local station, spec = rec.station, rec.spec.Rig and rec.spec.Rig[rec.tier]
	local rig = false
	local pivot, ball, axis = workPoint(station, "Pivot"), workPoint(station, "Ball"), workPoint(station, "SlewAxis")
	if spec and station.real and pivot and ball and axis then
		local swing = findParts(station, spec.Swing)
		if #swing > 0 then
			rig = { spec = spec, slew = copyPieces(findParts(station, spec.Slew)), swing = copyPieces(swing), links = {}, chain = {},
				pivot = pivot, ball = ball, axis = axis, chainEnd = workPoint(station, "ChainEnd"), heel = workPoint(station, "BoomHeel") }
			for _, piece in rig.swing do
				piece.rope = string.match(piece.orig.Name, "Cable$") ~= nil -- (a rope: never squashed; fades with the boom)
			end
			if spec.Links and rig.chainEnd then
				for _, item in findParts(station, spec.Chain or {}) do
					if not item.upgrade then
						table.insert(rig.chain, item.orig)
					end
				end
				for _, item in findParts(station, spec.Link or {}) do
					if not item.upgrade then
						for index = 0, spec.Links - 1 do
							local piece = copyPieces({ item })[1]
							piece.orig, piece.index, piece.rot0 = nil, index, item.orig.CFrame.Rotation
							table.insert(rig.links, piece)
						end
					end
				end
			end
		end
	end
	rec.crane = rig
	return rig or nil
end

local function setLtm(part: BasePart, value: number)
	if part.LocalTransparencyModifier ~= value then
		part.LocalTransparencyModifier = value
	end
end

-- Which shows, the originals (at rest) or the copies (attacking), each faded by the record's occlusion where it fades.
function craneShow(rec, rig, attacking: boolean)
	local station = rec.station
	local fade = rec.occlusion or 0
	local function show(piece, faded: number)
		local hidden = station.hidden or (piece.upgrade and station.upgradesHidden)
		setLtm(piece.orig, if hidden or attacking then 1 else faded)
		setLtm(piece.copy, if attacking and not hidden then faded else 1)
	end
	for _, piece in rig.slew do
		show(piece, fade)
	end
	for _, piece in rig.swing do
		show(piece, if piece.rope then fade else 0)
	end
	for _, part in rig.chain do
		setLtm(part, if station.hidden or attacking then 1 else fade)
	end
	for _, piece in rig.links do
		setLtm(piece.copy, if attacking and not station.hidden then fade else 1)
	end
end

-- The rig's frame at boom turn phi and cable angle theta: turned about the slew axis, swung about the pivot.
local function craneFrame(c, phi: number, theta: number): CFrame
	local swung = CFrame.new(c.pivot0) * CFrame.fromAxisAngle(c.swingAxis0, theta) * CFrame.new(-c.pivot0)
	return aboutVertical(c.axisPoint, phi) * swung
end

-- The cable angle at which the ball (its reach towards the face, c.reach) meets the face ContactDepth in, the boom turned
-- phi: v_n cos(theta) + v_up sin(theta) = what's left (the swing axis is up x the face's normal at the strike); nil if it
-- can't reach. The root nearest hanging straight.
local function contactAngle(c, phi: number): number?
	local turn = CFrame.Angles(0, phi, 0)
	local pivot = c.axisPoint + turn:VectorToWorldSpace(c.pivot0 - c.axisPoint)
	local v = turn:VectorToWorldSpace(c.ball0 - c.pivot0)
	local n = c.normal
	local a, b = v:Dot(n), v:Dot(UP)
	local rhs = c.reach * (1 - c.m.ContactDepth) - n:Dot(pivot - c.facePoint)
	local radius = math.sqrt(a * a + b * b)
	if radius < 1e-4 or math.abs(rhs) > radius then
		return nil
	end
	local base, spread = math.atan2(b, a), math.acos(rhs / radius)
	local best = nil
	for _, root in { base + spread, base - spread } do
		root = (root + math.pi) % (2 * math.pi) - math.pi
		if not best or math.abs(root) < math.abs(best) then
			best = root
		end
	end
	return best
end

-- The boom's turn that brings the ball, hanging straight, to `distance` from the face: the distance of the turned ball
-- is c + a cos(phi) + b sin(phi) (a turn about the vertical); the root nearest rest, at most SlewMax.
local function slewToFace(c, distance: number): number
	local n, v = c.normal, c.ball0 - c.axisPoint
	local a = n.X * v.X + n.Z * v.Z
	local b = n.X * v.Z - n.Z * v.X
	local rest = n:Dot(c.axisPoint - c.facePoint) + n.Y * v.Y
	local radius = math.sqrt(a * a + b * b)
	local limit = math.rad(c.m.SlewMax)
	if radius < 1e-4 then
		return 0
	end
	local base = math.atan2(b, a)
	local phi
	if math.abs(distance - rest) > radius then
		phi = base + math.pi -- (it can't get that close: as close as it can)
	else
		local spread = math.acos((distance - rest) / radius)
		for _, root in { base + spread, base - spread } do
			root = (root + math.pi) % (2 * math.pi) - math.pi
			if not phi or math.abs(root) < math.abs(phi) then
				phi = root
			end
		end
	end
	phi = (phi + math.pi) % (2 * math.pi) - math.pi
	return math.clamp(phi, -limit, limit)
end

-- How far the ball's shown parts reach from its centre along `dir` (their boxes).
local function reachAlong(pieces, centre: Vector3, dir: Vector3): number
	local reach = 0
	for _, piece in pieces do
		if not piece.rope then
			local cf, half = piece.orig.CFrame, piece.orig.Size / 2
			local extent = math.abs(dir:Dot(cf.RightVector)) * half.X + math.abs(dir:Dot(cf.UpVector)) * half.Y + math.abs(dir:Dot(cf.LookVector)) * half.Z
			reach = math.max(reach, dir:Dot(cf.Position - centre) + extent)
		end
	end
	return reach
end

local function launchCrane(rec, view, actor): boolean
	local rig = craneRig(rec)
	if not rig then
		return false
	end
	local m = table.clone(TIMINGS.Swing)
	local axisPoint, pivot0, ball0 = rig.axis.WorldPosition, rig.pivot.WorldPosition, rig.ball.WorldPosition
	-- the face: the side whose outward normal best faces the hanging ball
	local blockCF, size = view.block.CFrame, view.block.Size
	local fromBlock = ball0 - blockCF.Position
	local normal, half, best
	for _, side in { { blockCF.RightVector, size.X / 2 }, { -blockCF.RightVector, size.X / 2 }, { blockCF.LookVector, size.Z / 2 },
		{ -blockCF.LookVector, size.Z / 2 } } do
		local along = side[1]:Dot(fromBlock)
		if not best or along > best then
			best, normal, half = along, side[1], side[2]
		end
	end
	for _, piece in rig.slew do
		piece.rest = piece.orig.CFrame
	end
	for _, piece in rig.swing do
		piece.rest = piece.orig.CFrame
		piece.offset = piece.rest
	end
	local c = {
		m = m, T = AttackMotion.CraneTimes(m), rig = rig, axisPoint = axisPoint, pivot0 = pivot0, ball0 = ball0, normal = normal,
		facePoint = blockCF.Position + normal * half, reach = reachAlong(rig.swing, ball0, -normal), trail = {}, chainState = {},
	}
	c.radius = c.reach
	-- the boom turns until the ball, hanging straight, is Gap from the face; it swings in the face's normal
	c.slewTo = slewToFace(c, c.reach + m.Gap)
	c.swingAxis0 = CFrame.Angles(0, -c.slewTo, 0):VectorToWorldSpace(UP:Cross(normal).Unit)
	local back = math.rad((rig.spec.Back or 30) * m.WindRoom) * (if actor.soft then RULES.Soft.Scale else 1)
	c.back = back
	c.contact = contactAngle(c, c.slewTo) or math.min(back, math.rad(20))
	-- where it meets the face (kept inside the face)
	local ballAt = craneFrame(c, c.slewTo, c.contact) * ball0
	local onFace = blockCF:PointToObjectSpace(ballAt - normal * normal:Dot(ballAt - c.facePoint))
	local margin = 0.6
	onFace = Vector3.new(math.clamp(onFace.X, -size.X / 2 + margin, size.X / 2 - margin), math.clamp(onFace.Y, -size.Y / 2 + margin, size.Y / 2 - margin),
		math.clamp(onFace.Z, -size.Z / 2 + margin, size.Z / 2 - margin))
	local point = blockCF:PointToWorldSpace(onFace)
	point += normal * normal:Dot(c.facePoint - point)
	actor.normal, actor.across, actor.point, actor.from = normal, UP:Cross(normal).Unit, point, ball0
	actor.points = { point }
	-- the chain: from the pivot down to its end on the ball
	if #rig.links > 0 then
		c.end0 = rig.chainEnd.WorldPosition
		c.chainDir0 = (c.end0 - pivot0).Unit
	end
	actor.crane = c
	actor.holds = { { c.T.Contact, c.T.Free } }
	craneShow(rec, rig, true)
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

-- The boom's turn and the cable's angle at t (hurrying home from where they were once aborting). After the hit the
-- ball never swings deeper into the face than it did at contact (a soft limit as the boom turns away).
local function craneAngles(actor, t: number): (number, number)
	local c = actor.crane
	local from = actor.abortFrom
	if from and t >= from.t then
		local s = smooth((t - from.t) / 0.25)
		return from.phi * (1 - s), from.theta * (1 - s)
	end
	local phi = AttackMotion.SlewAngle(c.m, t, c.slewTo)
	local theta = AttackMotion.PendulumAngle(c.m, t, c.back, c.contact)
	if t > c.T.Free and theta > 0 then
		local limit = (contactAngle(c, phi) or math.huge) * 0.9
		local knee = limit * 0.6
		if theta > knee and limit > knee then
			theta = knee + (limit - knee) * math.tanh((theta - knee) / (limit - knee))
		end
	end
	return phi, theta
end

local function poseCrane(actor, t: number)
	local rec, c = actor.rec, actor.crane
	local m, times, rig = c.m, c.T, c.rig
	if actor.aborting and not actor.abortFrom then
		local phi, theta = craneAngles(actor, t)
		actor.abortFrom = { t = t, phi = phi, theta = theta }
	end
	if actor.abortFrom then
		if t - actor.abortFrom.t >= 0.25 then
			return false
		end
	elseif t >= times.End then
		return false
	end
	local phi, theta = craneAngles(actor, t)
	c.phiNow, c.thetaNow = phi, theta
	local frame = craneFrame(c, phi, theta)
	local turn = aboutVertical(c.axisPoint, phi)
	-- the boom and its superstructure
	for _, piece in rig.slew do
		place(piece.copy, turn * piece.rest)
	end
	-- the ball (squashed against the face through the hit-stop, back to round as it leaves) and its rope
	local squash = 0
	if not actor.abortFrom and t >= times.Contact then
		squash = if t < times.Free then m.Squash else m.Squash * (1 - AttackMotion.Out((t - times.Free) / 0.06, 2))
	end
	local ball, rope = {}, {}
	for _, piece in rig.swing do
		table.insert(if piece.rope then rope else ball, piece)
	end
	placeSquashed({ pieces = ball }, frame, actor.point, actor.normal, squash)
	for _, piece in rope do
		place(piece.copy, frame * piece.rest)
	end
	local ballAt = frame * c.ball0
	c.ballNow = ballAt
	-- the chain, link by link: from the pivot (turned with the boom) to its end on the swung ball, bent by its sway
	if #rig.links > 0 then
		local top = turn * c.pivot0
		local bottom = frame * c.end0
		local d = bottom - top
		local length = d.Magnitude
		local bend1, bend2 = 0, 0
		if not actor.abortFrom then
			bend1, bend2 = AttackMotion.ChainSway(m, c.chainState, t, function(at)
				local _, angle = craneAngles(actor, at)
				return angle
			end)
		end
		local swingAxis = turn:VectorToWorldSpace(c.swingAxis0)
		local side = swingAxis:Cross(d.Unit) -- (the way the ball moves as the angle grows)
		local count = rig.spec.Links
		for _, piece in rig.links do
			local s = (piece.index + 0.5) / count
			local offset = length * (bend1 * math.sin(math.pi * s) + bend2 * math.sin(2 * math.pi * s))
			local slope = length * (bend1 * math.pi * math.cos(math.pi * s) + bend2 * 2 * math.pi * math.cos(2 * math.pi * s))
			local position = top + d * s + side * offset
			local tangent = (d + side * slope).Unit
			local rotation = rotationBetween(c.chainDir0, tangent) * CFrame.fromAxisAngle(c.chainDir0, piece.index * math.pi / 2) * piece.rot0
			place(piece.copy, CFrame.new(position) * rotation)
		end
	end
	if not actor.abortFrom then
		-- the whoosh as the drop starts; the smear behind the ball through the drop
		if not c.whooshed and t >= times.Drop then
			c.whooshed = true
			playCue(actor, rec.spec.Whoosh, rec.spec.WhooshDb, m.WhooshSpeed, ballAt)
		end
		smearStep(actor, c, t, if t >= times.Drop and t < times.Contact then ballAt else nil)
	else
		smearStep(actor, c, t, nil)
	end
	craneShow(rec, rig, true)
	return true
end

-- The closest the two segments p1-q1 and p2-q2 come to each other (Ericson, "Real-Time Collision Detection", 5.1.9).
local function segmentGap(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3): number
	local d1, d2, r = q1 - p1, q2 - p2, p1 - p2
	local a, e, f = d1:Dot(d1), d2:Dot(d2), d2:Dot(r)
	local s, t = 0, 0
	if a <= 1e-6 and e <= 1e-6 then
		return r.Magnitude
	elseif a <= 1e-6 then
		t = math.clamp(f / e, 0, 1)
	else
		local c = d1:Dot(r)
		if e <= 1e-6 then
			s = math.clamp(-c / a, 0, 1)
		else
			local b = d1:Dot(d2)
			local denom = a * e - b * b
			s = if denom > 1e-6 then math.clamp((b * f - c * e) / denom, 0, 1) else 0
			t = (b * s + f) / e
			if t < 0 then
				t, s = 0, math.clamp(-c / a, 0, 1)
			elseif t > 1 then
				t, s = 1, math.clamp((b - c) / a, 0, 1)
			end
		end
	end
	return ((p1 + d1 * s) - (p2 + d2 * t)).Magnitude
end

-- Your own crane: does its boom, rope or chain stand between your camera and the block, the TAP! prompt over it or a
-- reveal's creature rising from it? Then they fade (Timings.Swing OcclusionFade, eased over FadeTime).
local function craneOcclusion(rec, rig, view, cameraPos: Vector3, dt: number)
	local m = TIMINGS.Swing
	local target = 0
	if view and view.block.Parent then
		local c = rec.actor and rec.actor.crane
		local turn = if c then aboutVertical(c.axisPoint, c.phiNow or 0) else CFrame.identity
		local pivot = turn * rig.pivot.WorldPosition
		local heel = turn * (if rig.heel then rig.heel.WorldPosition else rig.axis.WorldPosition)
		local ball = if c and c.ballNow then c.ballNow else rig.ball.WorldPosition
		local boomRadius = (rig.spec.BoomRadius or 1) + 0.3
		local blockCF, size = view.block.CFrame, view.block.Size * 0.45
		local top = blockCF.Position + UP * (view.block.Size.Y / 2)
		local samples = { blockCF.Position, top + UP * 2.5, top + UP * 6 }
		for _, x in { -1, 1 } do
			for _, y in { -1, 1 } do
				for _, z in { -1, 1 } do
					table.insert(samples, blockCF:PointToWorldSpace(Vector3.new(x * size.X, y * size.Y, z * size.Z)))
				end
			end
		end
		for _, sample in samples do
			if segmentGap(cameraPos, sample, heel, pivot) < boomRadius or segmentGap(cameraPos, sample, pivot, ball) < 0.8 then
				target = m.OcclusionFade
				break
			end
		end
	end
	local now = rec.occlusion or 0
	local step = dt / math.max(m.FadeTime, 1e-3)
	rec.occlusion = if target > now then math.min(target, now + step) else math.max(target, now - step)
end

-- The turret's fire ------------------------------------------------------------------------------------------------------
-- (AttackConfig.Fire.) Cartoon fire that reads on white snow by day and glows at dusk and night. The stream: three beams
-- of one flame-licked band (FlameBand) nested in one another, a red-orange rim (the outline: its own colour, solid), an
-- orange body and a white-yellow core that glows, in a soft additive halo; flame tongues (the palette's flipbook, its
-- colours baked in: each grows, flickers and shrinks in 0.2-0.4 s) run along it and its travelling front, embers fly off
-- it. At the block, each strike: a bright flash, the fire splashing across the face and licking up it, embers bouncing
-- back off it, steam hissing off; a small grey wisp after the cut (never smoke in the stream); the scorch glows in the
-- body's colour before it cools to dark (addMark's hot). The building's one light, the station's own (BuildingEffects),
-- is borrowed while the fire burns (station.lightBorrowed) and given back after: it warms in the nozzle, flashes there
-- as the fire leaves and on the block at each strike, flickers through the blast.

local FIRE = AttackConfig.Fire
local WHITE = ColorSequence.new(Color3.new(1, 1, 1))
-- (a flame tongue stays solid, then fades out over the last fifth of its life: its flipbook shrinks it meanwhile)
local TONGUE_FADE = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1) })

local function fireBeam(a0: Attachment, a1: Attachment, name: string, textureKey: string, z: number): Beam
	local beam = Instance.new("Beam")
	beam.Name = "AttackFire" .. name
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Texture = texture(textureKey, "BeamGlow")
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Segments = 10 -- (it bends from the barrel: Timings.Stream.Bend)
	beam.ZOffset = z -- (nested: the core over the body over the rim)
	beam.Enabled = false
	beam.Parent = a0
	return beam
end

local function fireEmitter(parent: Attachment, name: string, textureKey: string, orientation: Enum.ParticleOrientation?): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "AttackFire" .. name
	emitter.Texture = texture(textureKey, "SoftGlow")
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Orientation = orientation or Enum.ParticleOrientation.FacingCamera
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Rotation = NumberRange.new(0, 0)
	emitter.Parent = parent
	return emitter
end

-- Flame tongues: the palette's 4 x 4 flipbook (its tip up), played once over each one's life. Flying ones
-- (VelocityParallel) are turned 90 degrees: a fireball, its round head leading and its tip trailing, seen from either
-- side (measured in Studio: -90 led with the tip from one side).
local function tongueEmitter(parent: Attachment, name: string, palette, orientation: Enum.ParticleOrientation): ParticleEmitter
	local emitter = fireEmitter(parent, name, palette.Tongues, orientation)
	emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	emitter.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	emitter.Color = WHITE
	emitter.Transparency = TONGUE_FADE
	if orientation == Enum.ParticleOrientation.VelocityParallel then
		emitter.Rotation = NumberRange.new(90, 90)
	end
	return emitter
end

-- The record's fire, made once (its beams on the record's two Terrain attachments; its emitters on its own).
local function fireFor(rec)
	if rec.fire then
		return rec.fire
	end
	local palette = AttackConfig.FirePalette(rec.look.Palette)
	local beams = beamsFor(rec)
	local a0, a1 = beams.a0, beams.a1
	local fx = { palette = palette, a0 = a0, a1 = a1, shares = {} }
	fx.halo = fireBeam(a0, a1, "Halo", "BeamGlow", 0)
	fx.rim = fireBeam(a0, a1, "Rim", "FlameBand", 0.04)
	fx.body = fireBeam(a0, a1, "Body", "FlameBand", 0.08)
	fx.core = fireBeam(a0, a1, "Core", "FlameBand", 0.12)
	-- along the stream: flames and glows from the nozzle, embers off its middle, flames at its travelling front
	fx.nozzle = terrainAttachment("AttackFireNozzle")
	fx.tongues = tongueEmitter(fx.nozzle, "Tongues", palette, Enum.ParticleOrientation.VelocityParallel)
	fx.glows = fireEmitter(fx.nozzle, "Glows", "SoftGlow")
	fx.middle = terrainAttachment("AttackFireMiddle")
	fx.embers = fireEmitter(fx.middle, "Embers", "Ember", Enum.ParticleOrientation.VelocityParallel)
	fx.front = terrainAttachment("AttackFireFront")
	fx.frontTongues = tongueEmitter(fx.front, "Front", palette, Enum.ParticleOrientation.FacingCameraWorldUp)
	fx.nozzleFlash = terrainAttachment("AttackFireMuzzle")
	fx.muzzle = fireEmitter(fx.nozzleFlash, "Muzzle", "SoftGlow")
	-- at the block: out of the face, and up it
	fx.out = terrainAttachment("AttackFireOut")
	fx.flash = fireEmitter(fx.out, "Flash", "SoftGlow")
	fx.splash = tongueEmitter(fx.out, "Splash", palette, Enum.ParticleOrientation.VelocityParallel)
	fx.bounce = fireEmitter(fx.out, "Bounce", "Ember", Enum.ParticleOrientation.VelocityParallel)
	fx.up = terrainAttachment("AttackFireUp")
	fx.licks = tongueEmitter(fx.up, "Licks", palette, Enum.ParticleOrientation.FacingCameraWorldUp)
	fx.steam = fireEmitter(fx.up, "Steam", "SmokePuff")
	fx.wisp = fireEmitter(fx.up, "Wisp", "SmokePuff")
	-- where the light is (the station's own, borrowed)
	fx.light = terrainAttachment("AttackFireLight")
	rec.fire = fx
	return fx
end

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new(math.max(a, 0), math.max(b, 0))
end

local function range(a: number, b: number): NumberRange
	return NumberRange.new(math.min(a, b), math.max(a, b))
end

-- This attack's fire, from AttackConfig.Fire as it is now (the Lab's sliders apply to the next attack): its colours,
-- sizes and glow, by the tier's heat and size.
function paintFire(rec, actor)
	local fx = fireFor(rec)
	local palette = AttackConfig.FirePalette(rec.look.Palette)
	fx.palette = palette
	local tier = math.clamp(rec.tier, 1, 5)
	local heat = math.clamp(FIRE.Heat[tier] or 0.5, 0, 1)
	local k = actor.scale * (FIRE.Size[tier] or 1)
	actor.fireScale, actor.heat = k, heat
	local root = math.sqrt(k)
	-- the stream's beams: widths (shares of the stream's), colours, glow, flicker
	fx.shares[fx.halo] = FIRE.HaloShare
	fx.shares[fx.rim] = 1
	fx.shares[fx.body] = FIRE.BodyShare
	fx.shares[fx.core] = FIRE.CoreCool + (FIRE.CoreHot - FIRE.CoreCool) * heat
	fx.halo.Color = ColorSequence.new(palette.Glow)
	fx.halo.LightEmission, fx.halo.Brightness = FIRE.HaloGlow, FIRE.HaloBright * (1 + 0.5 * heat)
	fx.halo.Transparency = seq(FIRE.HaloSee, math.min(1, FIRE.HaloSee + FIRE.EndSee))
	fx.halo.TextureMode = Enum.TextureMode.Stretch
	for _, item in { { fx.rim, palette.Rim, 0, 1, 0.8 }, { fx.body, palette.Body, FIRE.BodyGlow, FIRE.BodyBright, 1 },
		{ fx.core, palette.Core, FIRE.CoreGlow, FIRE.CoreBright * (1 + 0.5 * heat), 1.3 } } do
		local beam = item[1]
		beam.Color = ColorSequence.new(item[2])
		beam.LightEmission, beam.Brightness = item[3], item[4]
		beam.Transparency = seq(0, FIRE.EndSee)
		beam.TextureSpeed = FIRE.Scroll * item[5] / math.max(FIRE.Length * k, 0.1) -- (TextureSpeed: texture lengths a second)
		beam.TextureLength = FIRE.Length * k
	end
	-- the flames: brighter with the heat
	local bright = FIRE.TongueBright * (1 + FIRE.HeatBright * heat)
	local life = range(FIRE.LifeMin, FIRE.LifeMax)
	for _, emitter in { fx.tongues, fx.frontTongues, fx.splash, fx.licks } do
		emitter.LightEmission, emitter.Brightness = FIRE.TongueGlow, bright
		emitter.ZOffset = 0.3
	end
	fx.tongues.Lifetime = life
	fx.tongues.Size = seq(FIRE.TongueSize * k, FIRE.TongueSize * k * FIRE.TongueShrink)
	fx.tongues.SpreadAngle = Vector2.new(FIRE.TongueSpread, FIRE.TongueSpread)
	fx.frontTongues.Lifetime = range(FIRE.LifeMin * 0.7, FIRE.LifeMax * 0.7)
	fx.frontTongues.Size = seq(FIRE.TongueSize * k * 1.15, FIRE.TongueSize * k * FIRE.TongueShrink)
	fx.frontTongues.Speed = range(0.5 * root, 2 * root)
	fx.frontTongues.SpreadAngle = Vector2.new(30, 30)
	fx.frontTongues.Acceleration = Vector3.new(0, 4, 0)
	fx.splash.Lifetime = range(FIRE.SplashLife * 0.7, FIRE.SplashLife)
	fx.splash.Size = seq(FIRE.SplashSize * k, FIRE.SplashSize * k * FIRE.TongueShrink)
	fx.splash.Speed = range(FIRE.SplashSpeed * 0.6 * root, FIRE.SplashSpeed * root)
	fx.splash.SpreadAngle = Vector2.new(FIRE.SplashSpread, FIRE.SplashSpread)
	fx.splash.Drag = 5
	fx.splash.Acceleration = Vector3.new(0, 4, 0)
	fx.licks.Lifetime = range(FIRE.LickLife * 0.7, FIRE.LickLife)
	fx.licks.Size = seq(FIRE.LickSize * k, FIRE.LickSize * k * FIRE.TongueShrink)
	fx.licks.Speed = range(FIRE.LickRise * 0.6 * root, FIRE.LickRise * root)
	fx.licks.SpreadAngle = Vector2.new(FIRE.LickSpread, FIRE.LickSpread)
	fx.licks.Acceleration = Vector3.new(0, FIRE.LickLift, 0)
	-- the glows round the stream, the muzzle's and the block's flash: light
	for _, emitter in { fx.glows, fx.muzzle, fx.flash } do
		emitter.LightEmission = 1
		emitter.ZOffset = -0.2
	end
	fx.glows.Color = ColorSequence.new(palette.Glow)
	fx.glows.Brightness = FIRE.GlowBright * (1 + 0.5 * heat)
	fx.glows.Lifetime = life
	fx.glows.Size = seq(FIRE.GlowSize * k, FIRE.GlowSize * k * 1.3)
	fx.glows.Transparency = seq(FIRE.GlowSee, 1)
	fx.glows.SpreadAngle = Vector2.new(FIRE.TongueSpread, FIRE.TongueSpread)
	for _, emitter in { fx.muzzle, fx.flash } do
		emitter.Color = ColorSequence.new(palette.Core, palette.Glow)
		emitter.Brightness = FIRE.FlashBright * (1 + 0.5 * heat)
		emitter.Lifetime = range(FIRE.FlashLife, FIRE.FlashLife)
		emitter.Transparency = seq(0.05, 1)
		emitter.Speed = range(0, 0)
	end
	fx.flash.Size = seq(FIRE.FlashSize * k * 0.6, FIRE.FlashSize * k)
	fx.muzzle.Size = seq(FIRE.FlashSize * k * 0.3, FIRE.FlashSize * k * 0.55)
	fx.flash.ZOffset = 0.6
	-- the embers: bright sparks off the stream, and bouncing back off the block
	for _, emitter in { fx.embers, fx.bounce } do
		emitter.Color = ColorSequence.new(palette.Ember)
		emitter.LightEmission, emitter.Brightness = 1, FIRE.EmberBright
		emitter.Size = seq(FIRE.EmberSize * k, 0)
		emitter.Lifetime = range(FIRE.EmberLife * 0.6, FIRE.EmberLife)
		emitter.Acceleration = Vector3.new(0, -FIRE.EmberGravity, 0)
		emitter.ZOffset = 0.5
	end
	fx.embers.Speed = range(FIRE.EmberSpeed * 0.6 * root, FIRE.EmberSpeed * root)
	fx.embers.SpreadAngle = Vector2.new(FIRE.EmberSpread, FIRE.EmberSpread)
	fx.bounce.Speed = range(FIRE.BounceSpeed * 0.6 * root, FIRE.BounceSpeed * root)
	fx.bounce.SpreadAngle = Vector2.new(70, 70)
	-- steam hissing off the block, and the wisp: their own colours (white steam, grey smoke), no light
	for _, item in { { fx.steam, COLOURS.Steam, FIRE.SteamSize, FIRE.SteamLife, FIRE.SteamSee, 3 }, { fx.wisp, FIRE.Wisp, FIRE.WispSize, FIRE.WispLife, FIRE.WispSee, 1.5 } } do
		local emitter = item[1]
		emitter.Color = ColorSequence.new(item[2])
		emitter.LightEmission, emitter.Brightness = 0, 1
		emitter.Size = seq(item[3] * k * 0.35, item[3] * k)
		emitter.Lifetime = range(item[4] * 0.7, item[4])
		emitter.Transparency = seq(item[5], 1)
		emitter.Speed = range(item[6] * 0.6 * root, item[6] * root)
		emitter.SpreadAngle = Vector2.new(25, 25)
		emitter.Acceleration = Vector3.new(0, 2.5, 0)
		emitter.Drag = 1.5
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-40, 40)
	end
	return fx
end

-- Each strike on the block (your own plot, full effects, within the impact cap): the flash, the splash, the licks, the
-- embers bouncing back, the steam; the later strikes a little less (Later).
function fireStrike(actor, index: number)
	local fx = actor.rec.fire
	if not fx then
		return
	end
	local point, normal = actor.points[index], actor.normal
	local k = actor.fireScale or actor.scale
	fx.out.CFrame = upFrame(point + normal * (0.25 * k), normal)
	fx.up.CFrame = upFrame(point + normal * (0.35 * k), UP)
	local share = (if index > 1 then FIRE.Later else 1) * math.min(k, RULES.BurstGrowth)
	local function emit(emitter: ParticleEmitter, count: number)
		local n = math.floor(count * share + 0.5)
		if n > 0 then
			emitter:Emit(n)
		end
	end
	fx.flash:Emit(if index > 1 then 1 else 2)
	emit(fx.splash, FIRE.SplashCount)
	emit(fx.licks, FIRE.LickCount)
	emit(fx.bounce, FIRE.BounceCount)
	emit(fx.steam, FIRE.SteamCount)
end

-- The building's one light for the fire: the station's own (BuildingEffects leaves it alone while it's borrowed), or one
-- of its own if the station has none.
function borrowLight(rec): PointLight
	local fx = rec.fire
	if fx.lightOn then
		return fx.lightOn
	end
	local station = rec.station
	local light = station.lights and station.lights[1]
	if light and light.Parent then
		fx.home = { light = light, parent = light.Parent, colour = light.Color, range = light.Range, brightness = light.Brightness,
			enabled = light.Enabled }
		station.lightBorrowed = true
	else
		if not fx.ownLight then
			fx.ownLight = Instance.new("PointLight")
			fx.ownLight.Name = "AttackFireLight"
			fx.ownLight.Shadows = false
		end
		light = fx.ownLight
	end
	light.Parent = fx.light
	light.Enabled = true
	fx.lightOn = light
	return light
end

function returnLight(rec)
	local fx = rec.fire
	local light = fx and fx.lightOn
	if not light then
		return
	end
	fx.lightOn = nil
	local home = fx.home
	fx.home = nil
	if home and home.light == light then
		rec.station.lightBorrowed = nil
		if home.parent.Parent then
			light.Parent = home.parent
			light.Color, light.Range, light.Brightness, light.Enabled = home.colour, home.range, home.brightness, home.enabled
		else
			light:Destroy()
		end
	else
		light.Enabled = false
	end
end

function fireOff(rec)
	local fx = rec.fire
	if not fx then
		return
	end
	for _, emitter in { fx.tongues, fx.glows, fx.embers, fx.frontTongues, fx.licks } do
		emitter.Rate = 0
	end
	returnLight(rec)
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
	local fx = paintFire(rec, actor)
	actor.beams = { fx.halo, fx.rim, fx.body, fx.core }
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
	rec.charge.Color = AttackConfig.FirePalette(rec.look.Palette).Core
	return rec.charge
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
	local fx = rec.fire
	local full = actor.mode == "Full"
	-- the shot: a muzzle flash and the whoosh
	if not tu.fired and t >= times.Fire then
		tu.fired = true
		tu.fireFrom = nozzle
		flash(nozzle + barrel * 0.3 * k, fx.palette.Core, 1.3 * k, 0.12)
		if full then
			fx.nozzleFlash.CFrame = upFrame(nozzle + barrel * 0.4 * k, barrel)
			fx.muzzle:Emit(1)
		end
		playCue(actor, rec.spec.Whoosh, rec.spec.WhooshDb, AttackRules.SoundSpeed(rec.spec, rec.tier), nozzle)
	end
	local live = t >= times.Fire and t < times.Cut + m.Cut
	for _, beam in actor.beams do
		beam.Enabled = live
	end
	local frontOn, flowOn = false, false
	local kf = actor.fireScale -- (the fire's own size: the attack's scale x the tier's Fire.Size)
	local lightAt, lightPower = nil, 0
	if t >= m.Aim and t < times.Fire then
		lightAt, lightPower = nozzle, FIRE.ChargeLight * AttackMotion.In((t - m.Aim) / math.max(m.Charge, 1e-3), 2)
	end
	if live then
		local index = math.clamp(actor.struck, 1, rec.spec.Strikes)
		local from, to, bend, grow = nozzle, actor.points[index], m.Bend, 1
		if t < times.Contact then
			-- the fire's front travelling to the block, flames left hanging along its path
			grow = AttackMotion.Out((t - times.Fire) / math.max(m.Travel, 1e-3), m.TravelPower)
			to = tu.fireFrom:Lerp(actor.points[1], grow)
			frontOn = full
			fx.front.CFrame = upFrame(to, UP)
			lightAt, lightPower = to, FIRE.NozzleLight * (1 - 0.4 * grow)
		elseif t >= times.Cut then
			-- cut: its tail runs out to the block
			tu.cutFrom = tu.cutFrom or nozzle
			from = tu.cutFrom:Lerp(to, AttackMotion.Out((t - times.Cut) / math.max(m.Cut, 1e-3), 2))
			bend = 0
		else
			flowOn = full
		end
		-- (it leaves the nozzle along the barrel and bends to the block: a kick whips it)
		local curve = if tu.rig then bend * (to - from).Magnitude else 0
		fx.a0.CFrame = CFrame.lookAt(from, from + barrel) * CFrame.Angles(0, math.pi / 2, 0)
		fx.a1.CFrame = CFrame.new(to)
		local flicker = 1 + 0.12 * math.sin(held * 47) + 0.08 * math.sin(held * 29)
		local nearWidth, farWidth = m.WidthNozzle * kf * flicker, (m.WidthNozzle + (m.WidthBlock - m.WidthNozzle) * grow) * kf * flicker
		for _, beam in actor.beams do
			local share = fx.shares[beam]
			beam.CurveSize0, beam.CurveSize1 = curve, 0
			beam.Width0, beam.Width1 = nearWidth * share, farWidth * share
		end
		local chord = to - from
		if chord.Magnitude > 1e-3 then
			-- the flames follow the beam's curve: a parabola leaving along the barrel and reaching the block in the
			-- longest life (the beam is a cubic from `from` with its first handle barrel x curve; the parabola is the
			-- quadratic with the same start, tangent and end), so each dies at or before the block
			local life = math.max(FIRE.LifeMax, 0.05)
			local start, accel = chord / life, Vector3.zero
			if curve > 1e-3 then
				start = barrel * (3 * curve / life)
				accel = (chord - start * life) * (2 / (life * life))
			end
			local speed = start.Magnitude
			fx.nozzle.CFrame = upFrame(from, start / speed)
			fx.tongues.Speed = NumberRange.new(speed * 0.85, speed)
			fx.glows.Speed = NumberRange.new(speed * 0.8, speed)
			fx.tongues.Acceleration, fx.glows.Acceleration = accel, accel
			-- the embers off the beam's middle (the cubic at one half), along its chord
			fx.middle.CFrame = upFrame(from + chord * 0.5 + barrel * (0.375 * curve), chord.Unit)
		end
	end
	-- the blast at the block: flames licking up the face, the light flickering on it, the strikes' flashes
	local struck = actor.struck >= 1
	if struck and t < times.Cut + m.Cut then
		local point = actor.points[math.clamp(actor.struck, 1, rec.spec.Strikes)]
		fx.up.CFrame = upFrame(point + actor.normal * (0.35 * kf), UP)
		local flicker = 1 + FIRE.LightFlicker * (0.6 * math.sin(held * 41) + 0.4 * math.sin(held * 23))
		lightAt, lightPower = point + actor.normal * (2 * kf), FIRE.BlastLight * flicker
	elseif struck and t < times.Cut + m.Cut + FIRE.LightFade then
		local point = actor.points[math.clamp(actor.struck, 1, rec.spec.Strikes)]
		lightAt, lightPower = point + actor.normal * (2 * kf), FIRE.BlastLight * (1 - (t - times.Cut - m.Cut) / FIRE.LightFade)
	end
	if struck then
		for index = 1, actor.struck do
			local since = t - (actor.strikes[index] or t)
			if since >= 0 and since < FIRE.LightFade then
				lightPower = math.max(lightPower, FIRE.SplashLight * (if index > 1 then FIRE.Later else 1) * (1 - since / FIRE.LightFade))
			end
		end
	end
	-- the wisp: a small grey smoke after the splash, once
	if full and struck and not tu.wisped and t >= times.Cut + m.Cut then
		tu.wisped = true
		local n = math.floor(FIRE.WispCount + 0.5)
		if n > 0 then
			fx.wisp:Emit(n)
		end
	end
	local rateScale = math.min(kf, 1.5)
	fx.tongues.Rate = if flowOn then FIRE.TongueRate * rateScale else 0
	fx.glows.Rate = if flowOn then FIRE.GlowRate * rateScale else 0
	fx.embers.Rate = if flowOn then FIRE.EmberRate * rateScale else 0
	fx.licks.Rate = if flowOn then FIRE.LickRate * rateScale else 0
	fx.frontTongues.Rate = if frontOn then FIRE.FrontRate * rateScale else 0
	-- the building's one light (your own plot, full effects)
	if full and rec.mine and lightAt and lightPower > 0.01 then
		local light = borrowLight(rec)
		fx.light.CFrame = CFrame.new(lightAt)
		light.Color = fx.palette.Glow
		light.Range = math.min(FIRE.LightRange * kf, 60)
		light.Brightness = lightPower * (1 + 0.4 * actor.heat)
	elseif fx.lightOn then
		returnLight(rec)
	end
	return true
end

AttackMachines.Init({
	newPart = newPart, place = place, findParts = findParts, copyPieces = copyPieces, showOriginals = showOriginals,
	workPoint = workPoint, aimAt = aimAt, buildPieces = buildPieces, restLayout = restLayout, flat = flat, signedYaw = signedYaw,
	upFrame = upFrame, rotationBetween = rotationBetween, aboutVertical = aboutVertical, playCue = playCue,
	makeEmitter = makeEmitter, sized = sized, texture = texture, terrainAttachment = terrainAttachment,
})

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
			if actor.crane or actor.turret then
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
	-- the other six (AttackMachines), the fence's pecks too
	if not AttackMachines.Handles(kind) then
		return
	end
	if not AttackMachines.Launch(rec, view, actor) then
		AttackMachines.Finish(actor)
		return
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
	if kind == "Swing" then
		return poseCrane(actor, t)
	elseif kind == "Stream" then
		return poseTurret(actor, t)
	end
	return AttackMachines.Pose(actor, t)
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
	AttackMachines.Destroy(rec)
	if rec.crane then
		local rig = rec.crane
		rec.occlusion = 0
		craneShow(rec, rig, false)
		for _, list in { rig.slew, rig.swing, rig.links } do
			for _, piece in list do
				piece.copy:Destroy()
			end
		end
	end
	if rec.turret then
		drop(rec.turret)
		drop({ pieces = rec.turret.yawPieces })
	end
	for _, item in { rec.smear and rec.smear.a0, rec.smear and rec.smear.a1, rec.charge } do
		item:Destroy()
	end
	if rec.fire then
		local fx = rec.fire
		returnLight(rec)
		for _, item in { fx.nozzle, fx.middle, fx.front, fx.nozzleFlash, fx.out, fx.up, fx.light, fx.ownLight } do
			item:Destroy()
		end
	end
	for _, item in { rec.beams and rec.beams.a0, rec.beams and rec.beams.a1, rec.impact and rec.impact.out, rec.impact and rec.impact.up,
		rec.impact and rec.impact.side } do
		if item then
			item:Destroy()
		end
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
	if spec.Kind == "Swing" and not fence then
		craneRecords[rec] = true
	end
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
		craneRecords[rec] = nil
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
	local only = if IS_STUDIO then Workspace:GetAttribute("StudioAttackOnly") else nil -- (Studio: one building's attacks only)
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
			elseif not rec.actor and now >= rec.nextAt and only ~= nil and only ~= (if rec.fence then "Fence" else station.id) then
				rec.nextAt = now + 0.1 + math.random() * 0.2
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
	-- your own crane: its boom, rope and chain fade while they would hide the block from your camera (attacking or not)
	for rec in craneRecords do
		local plot = rec.station.plot
		if plot:GetAttribute("Owner") == player.UserId and rec.station.inst.Parent then
			local rig = craneRig(rec)
			if rig then
				local index = plot:GetAttribute("Index")
				local view = index and IceBlocks.View(index) or nil
				craneOcclusion(rec, rig, if view and view.present then view else nil, cameraPos, dt)
				craneShow(rec, rig, rec.actor ~= nil)
			end
		elseif (rec.occlusion or 0) > 0 and rec.crane then
			rec.occlusion = 0
			craneShow(rec, rec.crane, rec.actor ~= nil)
		end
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
	if measuring then
		-- (not times: the parts moved this frame and the moves skipped, published as their averages a frame)
		costParts.Moved = (costParts.Moved or 0) + #moveParts * 1e-3
		costParts.Skipped = (costParts.Skipped or 0) + placeSkips * 1e-3
	end
	placeSkips = 0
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
			Workspace:SetAttribute("StudioAttackSounds", HttpService:JSONEncode(soundCounts))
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
