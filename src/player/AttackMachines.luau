--[[
AttackMachines (client): how six of the eight buildings attack, the same rules as the weighty pilot (the crane and the
turret, in BuildingAttacks): rigid parts only turn about a real pivot and never stretch or slide; what can't reach the
block from its pad sends something that travels; every hit a wind-up, a fast strike, a hit-stop at contact (its length
kept in real time: actor.holds), a jolt and chips on the block (BuildingAttacks' strike), a recoil that overshoots and
settles. Every time, size and colour is in AttackConfig (Timings.Peck, .Glow, .Chisel, .Drill, .Arc, .Beam; the looks),
each a Swing Lab slider; the timelines are AttackMotion's.

 - Ice Pick Post (Peck): the pick swings back about its pivot, then its spring arm, a lazy-tongs of rigid bars turning on
   pins, shoots out to the block as the pick swings into line and bites; the arm springs back, the pick kicks and settles.
   The fence's posts (faded Ice Pick Posts round the ice) peck the same way with short arms.
 - Heat Lamp (Glow): the head turns (yaw, pitch) about its pivot and glows hotter, a pulse of heat travels along a
   shimmering cone to the block, a glowing melt spot that drips and steams; the head kicks back and turns home.
 - Chisel Mill (Chisel): the wheel spins up and launches a chisel per strike; each flies end over end, stabs in blade
   first, quivers, pops out and falls.
 - Ice Drill (Drill): the bit spins up and feeds down into the ground along its own axis (a drill's feed: the one move
   along an axis), a crack races over the snow to the block, the bit erupts up under it at an angle (the block jolts up),
   grinds, sinks, and rises back out of the ground at the station.
 - Lava Pump (Arc): the pump heaves back and strokes (a lever or walking beam rocking on its pivot, a flywheel, a nozzle
   aiming and kicking), a glowing blob of lava arcs to the block dripping embers, splats; glowing drips run down and cool.
 - Sun Mirror Tower (Beam): the mirror tilts to the sun and charges (a sunbeam from the sky into it), snaps to the block,
   the beam snaps on, burns in pulses, is cut; the mirror turns home.
Tiers 1-4 move the station's own parts (copies, the originals hidden meanwhile); a dark tower (tier 5) and a stand-in
build their own pieces at tower scale or send their attack from their Work point. The building's one light (the
station's, borrowed, as the turret does) glows with the attack on your own plot with full effects.

BuildingAttacks calls Init(helpers) once, then Handles(kind), Launch(rec, view, actor) (false: no attack; it sets the
actor's points, normal, holds, and a hot mark's colour (markHot, markHotShare) or the jolt's direction (joltDir)),
Pose(actor, t) (false: over), Finish(actor) and Destroy(rec). Its strikes (the flash, chips, mark, jolt and sound) are
BuildingAttacks' strike.
]]
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AttackConfig = require(ReplicatedStorage.AttackConfig)
local AttackMotion = require(ReplicatedStorage.AttackMotion)
local AttackRules = require(ReplicatedStorage.AttackRules)

local AttackMachines = {}

local TIMINGS = AttackConfig.Timings
local PARTICLES = AttackConfig.Particles
local UP = Vector3.yAxis
local H -- (BuildingAttacks' helpers: Init)

local KINDS = { Peck = true, Glow = true, Chisel = true, Drill = true, Arc = true, Beam = true }

function AttackMachines.Init(helpers)
	H = helpers
end

function AttackMachines.Handles(kind: string): boolean
	return KINDS[kind] == true
end

-- Small helpers ---------------------------------------------------------------------------------------------------------

local Out, In, InOut, Settle, Wobble = AttackMotion.Out, AttackMotion.In, AttackMotion.InOut, AttackMotion.Settle, AttackMotion.Wobble

local function machineOf(rec)
	rec.machine = rec.machine or {}
	return rec.machine
end

local function within(t: number, from: number, length: number): number
	return math.clamp((t - from) / math.max(length, 1e-3), 0, 1)
end

-- The rotation `from` turned towards `to` by s (s may pass 1: an overshoot), both rotations.
local function turnBy(from: CFrame, to: CFrame, s: number): CFrame
	local axis, angle = (from:Inverse() * to):ToAxisAngle()
	if angle ~= angle or math.abs(angle) < 1e-5 or axis.Magnitude < 0.5 then
		return from
	end
	return from * CFrame.fromAxisAngle(axis, angle * s)
end

local function about(point: Vector3, axis: Vector3, angle: number): CFrame
	return CFrame.new(point) * CFrame.fromAxisAngle(axis, angle) * CFrame.new(-point)
end

local function setLtm(part: BasePart, value: number)
	if part.LocalTransparencyModifier ~= value then
		part.LocalTransparencyModifier = value
	end
end

local function hideParts(list)
	for _, item in list do
		local part = if typeof(item) == "Instance" then item else item.copy
		setLtm(part, 1)
	end
end

-- The station's own part (not an upgrade's) with that name.
local function mainPart(station, name: string): BasePart?
	if not station.real then
		return nil
	end
	for _, item in H.findParts(station, { name }) do
		if not item.upgrade then
			return item.orig
		end
	end
	return nil
end

local AXES = { X = "RightVector", Y = "UpVector", Z = "LookVector" }
local function axisOf(part: BasePart, letter: string?): Vector3
	return (part.CFrame :: any)[AXES[letter or "X"] or "RightVector"]
end

-- A rig's pivot (AttackConfig Rig Pivot): { Centre = part } its middle, { Top = part } the top of its box (where it
-- hangs), { End = part, Toward = other } the end of its longest axis nearest the other part, { Attachment = name }.
local function pivotOf(station, spec): (Vector3?, BasePart?)
	if not spec then
		return nil, nil
	end
	if spec.Attachment then
		local att = H.workPoint(station, spec.Attachment)
		return if att then att.WorldPosition else nil, nil
	end
	local name = spec.Centre or spec.Top or spec.End
	local part = name and mainPart(station, name)
	if not part then
		return nil, nil
	end
	local cf, half = part.CFrame, part.Size / 2
	if spec.Top then
		local up = math.abs(cf.RightVector.Y) * half.X + math.abs(cf.UpVector.Y) * half.Y + math.abs(cf.LookVector.Y) * half.Z
		return part.Position + UP * up, part
	elseif spec.End then
		local axis, length = cf.RightVector, half.X
		if half.Y > half.X and half.Y >= half.Z then
			axis, length = cf.UpVector, half.Y
		elseif half.Z > half.X and half.Z > half.Y then
			axis, length = cf.LookVector, half.Z
		end
		local toward = spec.Toward and mainPart(station, spec.Toward)
		local sign = if toward and (toward.Position - part.Position):Dot(axis) < 0 then -1 else 1
		return part.Position + axis * length * sign, part
	end
	return part.Position, part
end

-- The turn (yaw about the vertical, pitch about the horizontal across `dir`) that points `dir` from `pivot` at `target`,
-- each at most `limit` degrees; and the pitch's axis (+ raises).
local function aimAngles(pivot: Vector3, dir: Vector3, target: Vector3, limit: number): (number, number, Vector3)
	local to = target - pivot
	local flatDir, flatTo = H.flat(dir), H.flat(to)
	local max = math.rad(limit)
	local yaw = if flatDir and flatTo then math.clamp(H.signedYaw(flatDir, flatTo), -max, max) else 0
	local pitch = 0
	if to.Magnitude > 1e-3 then
		pitch = math.clamp(math.asin(math.clamp(to.Unit.Y, -1, 1)) - math.asin(math.clamp(dir.Y, -1, 1)), -max, max)
	end
	local axis = (flatDir or Vector3.zAxis):Cross(UP)
	return yaw, pitch, if axis.Magnitude > 1e-3 then axis.Unit else Vector3.xAxis
end

-- The aim's transform: pitched about its axis through the pivot, then turned about the vertical there.
local function aimFrame(pivot: Vector3, yaw: number, pitch: number, axis: Vector3): CFrame
	return CFrame.new(pivot) * CFrame.Angles(0, yaw, 0) * CFrame.fromAxisAngle(axis, pitch) * CFrame.new(-pivot)
end

local function newBall(name: string, colour: Color3, material: Enum.Material): Part
	local part = H.newPart(name)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	part.Color = colour
	part.Material = material
	part.LocalTransparencyModifier = 1
	return part
end

-- A glowing beam set (a soft halo, a coloured body, a hot core) between two Terrain attachments, made once per key.
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)),
	ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 190, 70)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 250, 120)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(110, 240, 140)),
	ColorSequenceKeypoint.new(0.8, Color3.fromRGB(110, 180, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 120, 255)),
})
local function beamSet(rec, key: string)
	local M = machineOf(rec)
	M.beams = M.beams or {}
	if M.beams[key] then
		return M.beams[key]
	end
	local a0, a1 = H.terrainAttachment("AttackBeamFrom"), H.terrainAttachment("AttackBeamTo")
	local set = { a0 = a0, a1 = a1 }
	for _, name in { "halo", "body", "core" } do
		local beam = Instance.new("Beam")
		beam.Name = "Attack" .. name
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Texture = H.texture("BeamGlow", "SoftGlow")
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.FaceCamera = true
		beam.Segments = 1
		beam.LightInfluence = 0
		beam.Enabled = false
		beam.Parent = a0
		set[name] = beam
	end
	set.halo.ZOffset, set.body.ZOffset, set.core.ZOffset = 0, 0.05, 0.1
	M.beams[key] = set
	return set
end

-- The set's look, the turret's fire's way (a coloured rim, a glowing core, a soft glow round them): the body a solid
-- saturated Rim (it reads against snow by day; the look's Colour if it has none), the core the hot Light glowing, the
-- halo the Colour, additive (it shows at dusk and at night).
local function paintBeams(set, look, coreGlow: number)
	set.body.Color = if look.Rainbow then RAINBOW else ColorSequence.new(look.Rim or look.Colour)
	set.core.Color = ColorSequence.new(look.Light or look.Colour)
	set.halo.Color = if look.Rainbow then RAINBOW else ColorSequence.new(look.Colour)
	set.body.LightEmission, set.body.Brightness = 0, 1
	set.core.LightEmission, set.core.Brightness = coreGlow, 2.5
	set.halo.LightEmission, set.halo.Brightness = 1, 1.4
end

-- The beams from a to b: widths at each end (studs), see-through (0..1); off when see >= 1.
local function showBeams(set, a: Vector3, b: Vector3, width0: number, width1: number, coreShare: number, haloShare: number, see: number)
	local on = see < 0.99 and (b - a).Magnitude > 0.05
	for _, name in { "halo", "body", "core" } do
		if set[name].Enabled ~= on then
			set[name].Enabled = on
		end
	end
	if not on then
		return
	end
	set.a0.WorldPosition, set.a1.WorldPosition = a, b
	set.body.Width0, set.body.Width1 = width0, width1
	set.core.Width0, set.core.Width1 = width0 * coreShare, width1 * coreShare
	set.halo.Width0, set.halo.Width1 = width0 * haloShare, width1 * haloShare
	local body = NumberSequence.new(see)
	set.body.Transparency, set.core.Transparency = body, body
	set.halo.Transparency = NumberSequence.new(0.6 + 0.4 * see)
end

local function beamsOff(set)
	if set then
		for _, name in { "halo", "body", "core" } do
			set[name].Enabled = false
		end
	end
end

-- An emitter on its own Terrain attachment, made once per key (your own plot with full effects).
local function emitterFor(rec, key: string, spec, look)
	local M = machineOf(rec)
	M.emitters = M.emitters or {}
	local item = M.emitters[key]
	if not item then
		local att = H.terrainAttachment("Attack" .. key)
		item = { att = att, emitter = H.makeEmitter(spec, look, att), spec = spec }
		if spec.Direction == "Down" then
			item.emitter.EmissionDirection = Enum.NormalId.Bottom
		end
		M.emitters[key] = item
	end
	return item
end

local function emittersOff(rec)
	for _, item in (rec.machine and rec.machine.emitters) or {} do
		item.emitter.Rate = 0
	end
end

-- The building's one light (the station's own, borrowed: BuildingEffects leaves it alone meanwhile; one of the
-- record's own if the station has none), on a Terrain attachment the attack moves.
local function borrowLight(rec): PointLight
	local M = machineOf(rec)
	if M.lightOn then
		return M.lightOn
	end
	M.lightAt = M.lightAt or H.terrainAttachment("AttackLight")
	local station = rec.station
	local light = station.lights and station.lights[1]
	if light and light.Parent and not station.lightBorrowed then
		M.lightHome = { light = light, parent = light.Parent, colour = light.Color, range = light.Range, brightness = light.Brightness,
			enabled = light.Enabled }
		station.lightBorrowed = true
	else
		if not M.ownLight then
			M.ownLight = Instance.new("PointLight")
			M.ownLight.Name = "AttackLight"
			M.ownLight.Shadows = false
		end
		light = M.ownLight
	end
	light.Parent = M.lightAt
	light.Enabled = true
	M.lightOn = light
	return light
end

local function returnLight(rec)
	local M = rec.machine
	local light = M and M.lightOn
	if not light then
		return
	end
	M.lightOn = nil
	local home = M.lightHome
	M.lightHome = nil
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

-- The light at `position`, `brightness` (your own plot, full effects; off otherwise).
local function lightAt(actor, position: Vector3?, brightness: number, colour: Color3, range: number)
	local rec = actor.rec
	if actor.mode ~= "Full" or not position or brightness <= 0.01 then
		local M = rec.machine
		if M and M.lightOn and M.lightOn.Brightness ~= 0 then
			M.lightOn.Brightness = 0
		end
		return
	end
	local light = borrowLight(rec)
	rec.machine.lightAt.WorldPosition = position
	light.Brightness, light.Color, light.Range = brightness, colour, range * actor.scale
end

-- A glow ball (the charge in a lamp or on a mirror), made once.
local function glowBall(rec, colour: Color3): Part
	local M = machineOf(rec)
	if not M.glow then
		M.glow = H.newPart("AttackGlow", Enum.PartType.Ball)
		M.glow.Material = Enum.Material.Neon
		M.glow.Transparency = 1
	end
	M.glow.Color = colour
	return M.glow
end

local function glowOff(rec)
	local M = rec.machine
	if M and M.glow and M.glow.Transparency < 1 then
		M.glow.Transparency = 1
	end
end

local function showGlow(rec, position: Vector3, size: number, see: number, colour: Color3)
	local ball = glowBall(rec, colour)
	if size < 0.05 or see >= 0.99 then
		if ball.Transparency < 1 then
			ball.Transparency = 1
		end
		return
	end
	ball.Size = Vector3.one * size
	ball.Transparency = see
	H.place(ball, CFrame.new(position))
end

-- The ground's height under a point (Terrain only), or `fallback`.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { Workspace.Terrain }
local function groundAt(point: Vector3, fallback: number): number
	local hit = Workspace:Raycast(point + UP * 30, -UP * 80, groundParams)
	return if hit then hit.Position.Y else fallback
end

local function whoosh(actor, point: Vector3)
	local spec = actor.rec.spec
	if spec.Whoosh then
		H.playCue(actor, spec.Whoosh, spec.WhooshDb, spec.WhooshSpeed or AttackRules.SoundSpeed(spec, actor.rec.tier), point)
	end
end

-- The rig: the station's own parts that turn (copies; tiers 1-4) -------------------------------------------------------

local GROUPS = { "Aim", "Yaw", "Turn", "Spin" }

local function rigFor(rec)
	local M = machineOf(rec)
	if M.rig ~= nil then
		return M.rig or nil
	end
	local spec = rec.spec.Rig and rec.spec.Rig[rec.tier]
	local rig = false
	if spec and rec.station.real and not rec.fence and rec.tier <= 4 then
		rig = { spec = spec }
		for _, key in GROUPS do
			rig[key] = if spec[key] then H.copyPieces(H.findParts(rec.station, spec[key])) else {}
		end
		if #rig.Aim + #rig.Turn + #rig.Spin == 0 then
			rig = false
		end
	end
	M.rig = rig
	return rig or nil
end

-- The rig's rest, pivots and axes now (at a launch); false if its pivot can't be found.
local function rigReady(rec, rig): boolean
	for _, key in GROUPS do
		for _, piece in rig[key] do
			piece.rest = piece.orig.CFrame
		end
	end
	local spec = rig.spec
	if #rig.Aim > 0 or #rig.Turn > 0 then
		local pivot, part = pivotOf(rec.station, spec.Pivot)
		if not pivot then
			return false
		end
		rig.pivot = pivot
		rig.turnAxis = if part then axisOf(part, spec.Axis) else nil
	end
	if #rig.Spin > 0 then
		local main = mainPart(rec.station, spec.Spin[1])
		if not main then
			return false
		end
		rig.spinCentre, rig.spinAxis = main.Position, axisOf(main, spec.SpinAxis)
	end
	return true
end

local function rigShow(rec, rig, originals: boolean)
	for _, key in GROUPS do
		H.showOriginals(rec, rig[key], originals)
	end
end

-- The rig posed: Aim parts by `aim`, Yaw parts by `yaw`, Turn parts by `turn`, Spin parts by `spin` (transforms; nil:
-- at rest).
local function poseRig(rig, aim: CFrame?, yaw: CFrame?, turn: CFrame?, spin: CFrame?)
	for _, item in { { rig.Aim, aim }, { rig.Yaw, yaw }, { rig.Turn, turn }, { rig.Spin, spin } } do
		local frame = item[2] or CFrame.identity
		for _, piece in item[1] do
			H.place(piece.copy, frame * piece.rest)
		end
	end
end

-- Pieces that travel: the station's own (copies) or built ones -----------------------------------------------------------

-- The pick or bit set A or B (AttackConfig Fly; tiers 3-4 take turns), copies of the station's own with their work
-- point; or built pieces (a dark tower, a stand-in, a station without them) at Work.
local function flyingSet(rec, setName: string)
	local M = machineOf(rec)
	M.sets = M.sets or {}
	if M.sets[setName] ~= nil then
		return M.sets[setName] or nil
	end
	local station, spec = rec.station, rec.spec
	local names = spec.Fly and spec.Fly[rec.tier] and spec.Fly[rec.tier][setName]
	local set = false
	if names and station.real and rec.tier <= 4 then
		local found = H.findParts(station, names)
		if #found > 0 then
			set = { pieces = H.copyPieces(found), copies = true,
				work = (if setName == "B" then H.workPoint(station, "Work2") else nil) or H.workPoint(station, "Work") }
		end
	end
	if not set and setName == "A" then
		local k = AttackConfig.TierScale[rec.tier] * (if rec.faded then AttackConfig.Rules.Faded.Scale else 1)
		local pieces, tip = H.buildPieces(spec.Kind, rec.look, k)
		set = { pieces = pieces, copies = false, tip = tip, work = H.workPoint(station, "Work") }
	end
	if set and not set.work then
		set = false
	end
	M.sets[setName] = set
	return set or nil
end

local function nextSet(rec)
	local M = machineOf(rec)
	M.flip = not M.flip
	return (if M.flip then flyingSet(rec, "B") else nil) or flyingSet(rec, "A")
end

-- A fence post's pick (copies), its hinge (the post's Pivot) and its rest frame (pointing at the block).
local function fenceSet(rec, view)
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
	local M = machineOf(rec)
	M.fenceSets = M.fenceSets or {}
	local set = M.fenceSets[post]
	if set == nil then
		local found, hinge = {}, nil
		for _, item in post:GetChildren() do
			if item:IsA("BasePart") then
				if string.match(item.Name, "Pick$") then
					table.insert(found, { orig = item, upgrade = false })
				elseif string.match(item.Name, "Pivot$") then
					hinge = item
				end
			end
		end
		set = if #found > 0 then { pieces = H.copyPieces(found), copies = true, hinge = hinge or found[1].orig } else false
		M.fenceSets[post] = set
	end
	if not set then
		return nil
	end
	local at = set.hinge.Position
	local toBlock = H.flat(view.block.Position - at) or Vector3.zAxis
	set.restCF = H.upFrame(at, (toBlock - UP * 0.2).Unit)
	return set
end

-- The set's rest frame, each piece's offset in it, and its tip (the striking end: the furthest along its up).
local function setRest(set)
	local restCF = set.restCF or set.work.WorldCFrame
	set.restCF = restCF
	local low, high = H.restLayout(set, restCF)
	if set.copies then
		set.tip = Vector3.new((low.X + high.X) / 2, high.Y, (low.Z + high.Z) / 2)
	end
	set.low, set.high = low, high
	return restCF
end

local function placeSet(set, frame: CFrame)
	for _, piece in set.pieces do
		H.place(piece.copy, frame * piece.offset)
	end
end

local function showSet(rec, set, shown: boolean)
	if set.copies then
		H.showOriginals(rec, set.pieces, not shown)
	else
		for _, piece in set.pieces do
			setLtm(piece.copy, if shown then 0 else 1)
		end
	end
end

-- Where an attack lands, and its strikes' points spread `spread` studs across the face.
local function target(rec, view, actor, from: Vector3, spread: number)
	local point, normal, across = H.aimAt(rec, view, from, actor.soft)
	actor.normal, actor.across, actor.point, actor.from = normal, across, point, from
	actor.points = {}
	local strikes = rec.spec.Strikes
	for index = 1, strikes do
		local lateral = if strikes > 1 then (index - (strikes + 1) / 2) * spread * actor.scale else 0
		actor.points[index] = point + across * lateral
	end
	return point, normal, across
end

local function holdsAt(times)
	local holds = {}
	for _, at in times.Strikes do
		table.insert(holds, { at, at + times.HitStop })
	end
	return holds
end

-- Ice Pick Post: the spring arm ----------------------------------------------------------------------------------------

local MAX_CELLS = 12

-- The arm's parts (bars and pins), made once per record, styled by its look at each launch.
local function armFor(rec)
	local M = machineOf(rec)
	if not M.arm then
		M.arm = { bars = {}, pins = {} }
		for index = 1, 2 * MAX_CELLS + 4 do
			M.arm.bars[index] = H.newPart("AttackArmBar")
			M.arm.bars[index].LocalTransparencyModifier = 1
		end
		for index = 1, MAX_CELLS + 2 do
			M.arm.pins[index] = H.newPart("AttackArmPin", Enum.PartType.Cylinder)
			M.arm.pins[index].Material = Enum.Material.Neon
			M.arm.pins[index].LocalTransparencyModifier = 1
		end
	end
	return M.arm
end

local function launchPeck(rec, view, actor): boolean
	local m = table.clone(TIMINGS.Peck)
	local set = if rec.fence then fenceSet(rec, view) else nextSet(rec)
	if not set then
		return false
	end
	if not rec.fence then
		set.restCF = nil -- (the station's pick rests at its Work point now)
	end
	local restCF = setRest(set)
	local pivot = restCF.Position
	local point = target(rec, view, actor, pivot, 0)
	local k = actor.scale
	-- the arm's line: from the pick's pivot to the strike; the pick's tip swung onto it at contact
	local toPoint = point - pivot
	if toPoint.Magnitude < 0.5 then
		return false
	end
	local e = toPoint.Unit
	local tipLength = set.tip.Magnitude
	local tipDir = restCF:VectorToWorldSpace(set.tip.Unit)
	local strikeRot = H.rotationBetween(tipDir, e) * restCF.Rotation
	local reach = math.max(toPoint.Magnitude + m.ContactDepth - tipLength, 0)
	local cells = math.clamp(math.floor(reach / math.max(m.CellLength, 0.5) + 0.5), 2, MAX_CELLS)
	local bar = AttackMotion.TongsBar(reach, cells, 30, m.FoldDegrees)
	local folded = (cells + 1) * bar * math.cos(math.rad(m.FoldDegrees))
	local p = UP - e * UP:Dot(e)
	p = if p.Magnitude > 1e-3 then p.Unit else Vector3.xAxis
	local wind = e:Cross(UP)
	wind = if wind.Magnitude > 1e-3 then wind.Unit else p:Cross(e).Unit
	local pk = {
		m = m, T = AttackMotion.Timeline("Peck", m, 1), set = set, pivot = pivot, e = e, p = p, q = e:Cross(p).Unit, cells = cells, bar = bar,
		folded = folded, reach = reach, base = pivot - e * folded, restRot = restCF.Rotation, strikeRot = strikeRot,
		windRot = CFrame.fromAxisAngle(wind, math.rad(m.WindDegrees) * (if actor.soft then 0.6 else 1)) * restCF.Rotation,
		kickAxis = wind, k = k,
	}
	-- the arm's look: its bars (and pins) sized for this attack
	local arm = armFor(rec)
	local look = if rec.fence then AttackConfig.Look("IcePickPost", 1) else rec.look
	local piece = look.Piece or { Colour = Color3.fromRGB(150, 110, 70), Material = Enum.Material.Wood }
	local width, depth = m.BarWidth * k, m.BarDepth * k
	for index, part in arm.bars do
		local used = index <= 2 * cells + 4
		part.Color, part.Material = piece.Colour, piece.Material
		if used then
			local half = index <= 2 or index > 2 * cells + 2
			part.Size = Vector3.new(depth, bar * (if half then 0.5 else 1), width)
		end
	end
	for index, part in arm.pins do
		if piece.Glow and index <= cells then
			part.Color = piece.Glow
			part.Size = Vector3.new(depth * 2.6, m.PinSize * k, m.PinSize * k)
		end
	end
	pk.arm, pk.pins = arm, piece.Glow ~= nil
	actor.peck = pk
	actor.holds = holdsAt({ Strikes = pk.T.Strikes, HitStop = m.HitStop })
	showSet(rec, set, true)
	return true
end

-- The arm at length L (base pin to tip pin) and its parts' frames; `see`: the arm's LocalTransparencyModifier.
local function poseArm(pk, length: number, see: number)
	local arm, cells, bar = pk.arm, pk.cells, pk.bar
	local cell, h = AttackMotion.Tongs(length, cells, bar)
	local base, e, p, q = pk.base, pk.e, pk.p, pk.q
	local d = pk.m.BarDepth * pk.k * 0.65
	local function at(s: number, y: number, depth: number): Vector3
		return base + e * s + p * y + q * depth
	end
	local index = 0
	local function barFrom(s1, y1, s2, y2, depth)
		index += 1
		local part = arm.bars[index]
		local a, b = at(s1, y1, depth), at(s2, y2, depth)
		local v = b - a
		v = if v.Magnitude > 1e-4 then v.Unit else e
		H.place(part, CFrame.fromMatrix((a + b) / 2, q, v))
		setLtm(part, see)
	end
	barFrom(0, 0, 0.5 * cell, h, -d)
	barFrom(0, 0, 0.5 * cell, -h, d)
	for k = 0, cells - 1 do
		barFrom((k + 0.5) * cell, h, (k + 1.5) * cell, -h, d)
		barFrom((k + 0.5) * cell, -h, (k + 1.5) * cell, h, -d)
	end
	barFrom((cells + 0.5) * cell, h, (cells + 1) * cell, 0, d)
	barFrom((cells + 0.5) * cell, -h, (cells + 1) * cell, 0, -d)
	for extra = index + 1, #arm.bars do
		setLtm(arm.bars[extra], 1)
	end
	for k, pin in arm.pins do
		if pk.pins and k <= cells then
			H.place(pin, CFrame.fromMatrix(at((k) * cell, 0, 0), q, p))
			setLtm(pin, see)
		else
			setLtm(pin, 1)
		end
	end
	return base + e * length
end

local function posePeck(actor, t: number)
	local rec, pk = actor.rec, actor.peck
	local m, T = pk.m, pk.T
	local length, rot
	if actor.aborting and not pk.abortFrom then
		pk.abortFrom = { t = t, length = pk.length or pk.folded, rot = pk.rot or pk.restRot }
	end
	if pk.abortFrom then
		local s = within(t, pk.abortFrom.t, 0.25)
		if s >= 1 then
			return false
		end
		length = pk.abortFrom.length + (pk.folded - pk.abortFrom.length) * InOut(s, 2)
		rot = turnBy(pk.abortFrom.rot, pk.restRot, InOut(s, 2))
	elseif t >= T.End then
		return false
	elseif t < T.Top then
		length, rot = pk.folded, turnBy(pk.restRot, pk.windRot, InOut(t / math.max(m.WindUp, 1e-3), m.WindPower))
	elseif t < T.Snap then
		length, rot = pk.folded, pk.windRot
	elseif t < T.Contact then
		local u = within(t, T.Snap, m.Snap)
		if not pk.whooshed then
			pk.whooshed = true
			whoosh(actor, pk.pivot)
		end
		length = pk.folded + pk.reach * Out(u, m.SnapPower)
		rot = turnBy(pk.windRot, pk.strikeRot, Out(u, 2))
	elseif t < T.Free then
		length, rot = pk.folded + pk.reach, pk.strikeRot
	elseif t < T.Home then
		local u = within(t, T.Free, m.Recoil)
		length = pk.folded + pk.reach * (1 - Out(u, m.RecoilPower))
		rot = CFrame.fromAxisAngle(pk.kickAxis, math.rad(m.KickDegrees) * AttackMotion.Rebound(u, 1, 1.5)) * pk.strikeRot
	else
		length = pk.folded
		rot = turnBy(pk.strikeRot, pk.restRot, Settle(within(t, T.Home, m.Settle), m.SettleBounces, m.SettleDecay))
	end
	pk.length, pk.rot = length, rot
	-- the arm fades in as it unfolds out of the post and away once folded again
	local fade = m.ArmFade
	local see = 0
	if fade > 0 then
		local into = if pk.abortFrom then 0.25 - (t - pk.abortFrom.t) else T.End - t
		see = 1 - math.min(t / fade, into / fade, 1)
	end
	local tip = poseArm(pk, length, math.clamp(see, 0, 1))
	placeSet(pk.set, CFrame.new(tip) * rot)
	return true
end

-- Heat Lamp: the heat pulse ----------------------------------------------------------------------------------------------

local function launchAimed(rec, view, actor, m, aimMax: number)
	local work = H.workPoint(rec.station, "Work")
	if not work then
		return nil
	end
	local workCF = work.WorldCFrame
	local rig = rigFor(rec)
	if rig and not rigReady(rec, rig) then
		rig = nil
	end
	local from = workCF.Position
	local point = target(rec, view, actor, from, 0.8)
	local ai = { work = work, workCF = workCF, rig = rig, yaw = 0, pitch = 0, axis = Vector3.xAxis }
	if rig and rig.pivot and #rig.Aim > 0 then
		ai.yaw, ai.pitch, ai.axis = aimAngles(rig.pivot, workCF.UpVector, point, aimMax)
		rigShow(rec, rig, false)
	elseif rig then
		rigShow(rec, rig, false)
	end
	return ai, point
end

-- The aim's transform for a share of its yaw and pitch (plus extra pitch, degrees), and the work point then.
local function aimed(ai, yawShare: number, pitchShare: number, extraPitch: number?): (CFrame, CFrame, Vector3)
	local rig = ai.rig
	if not (rig and rig.pivot and #rig.Aim > 0) then
		return CFrame.identity, CFrame.identity, ai.workCF.Position
	end
	local yaw = ai.yaw * yawShare
	local frame = aimFrame(rig.pivot, yaw, ai.pitch * pitchShare + math.rad(extraPitch or 0), ai.axis)
	return frame, H.aboutVertical(rig.pivot, yaw), frame * ai.workCF.Position
end

local function launchGlow(rec, view, actor): boolean
	local m = table.clone(TIMINGS.Glow)
	local ai = launchAimed(rec, view, actor, m, m.AimMax)
	if not ai then
		return false
	end
	actor.glow = { m = m, T = AttackMotion.Timeline("Glow", m, 1), ai = ai, beams = beamSet(rec, "Cone") }
	paintBeams(actor.glow.beams, rec.look, 0.7)
	actor.holds = holdsAt({ Strikes = actor.glow.T.Strikes, HitStop = m.HitStop })
	actor.markHot, actor.markHotShare = rec.look.Light or rec.look.Colour, m.MeltHot
	return true
end

local function poseGlow(actor, t: number)
	local rec, g = actor.rec, actor.glow
	local m, T, ai = g.m, g.T, g.ai
	local k = actor.scale
	local look = rec.look
	if actor.aborting and not g.abortFrom then
		g.abortFrom = { t = t, share = g.share or 0 }
	end
	local share, extra = 0, 0
	if g.abortFrom then
		local s = within(t, g.abortFrom.t, 0.25)
		if s >= 1 then
			return false
		end
		share = g.abortFrom.share * (1 - InOut(s, 2))
	elseif t >= T.End then
		return false
	elseif t < T.Aimed then
		share = Settle(t / math.max(m.Aim, 1e-3), m.AimBounces, m.AimDecay)
	elseif t < T.Fade then
		share = 1
		if t < T.Pulse then
			extra = m.Tremble * math.sin(t * 70) * within(t, T.Aimed, m.Heat)
		elseif t >= T.Contact then
			extra = m.KickDegrees * AttackMotion.Rebound(within(t, T.Contact, 0.3), 1, 1.5)
		end
	else
		share = 1 - Settle(within(t, T.Fade, m.Return), m.ReturnBounces, m.ReturnDecay)
	end
	g.share = share
	local aim, yaw, from = aimed(ai, share, share, extra)
	if ai.rig then
		poseRig(ai.rig, aim, yaw)
	end
	-- the glow in the head as it heats, gone as the pulse leaves
	local heat = if g.abortFrom then 0 elseif t < T.Aimed then 0 elseif t < T.Pulse then In(within(t, T.Aimed, m.Heat), 2)
		else 1 - within(t, T.Pulse, m.Travel)
	showGlow(rec, from, m.ChargeSize * k * (0.4 + 0.6 * heat) * (1 + 0.08 * math.sin(t * 40)), 1 - 0.85 * heat, look.Light or look.Colour)
	-- the cone: a pulse of heat travels to the block, holds, fades
	local point = actor.points[1]
	local cone = 0
	local front = from
	if not g.abortFrom and t >= T.Pulse then
		local u = within(t, T.Pulse, m.Travel)
		front = from:Lerp(point, Out(u, m.TravelPower))
		cone = if t < T.Fade then 1 else 1 - within(t, T.Fade, m.Fade)
	end
	if not g.abortFrom and not g.whooshed and t >= T.Whoosh then -- (the hum of the heat rising, into the pulse)
		g.whooshed = true
		whoosh(actor, from)
	end
	local reach = (front - from).Magnitude / math.max((point - from).Magnitude, 1e-3)
	local flare = if t >= T.Contact and t < T.Free + 0.06 then 1.15 else 1
	local shimmer = 1 + 0.06 * math.sin(t * m.Shimmer * 6)
	local w0 = m.WidthLamp * k * shimmer
	local w1 = (m.WidthLamp + (m.WidthBlock - m.WidthLamp) * reach) * k * flare * shimmer
	showBeams(g.beams, from, front, w0, w1, m.CoreShare, m.HaloShare, 1 - (1 - m.ConeSee) * cone)
	-- the light: warms in the head, flashes on the block, fades with the cone
	local colour = look.Light or look.Colour
	if t < T.Contact then
		lightAt(actor, from, m.HeatLight * heat, colour, m.LightRange)
	else
		lightAt(actor, point + actor.normal * 1.5, m.HitLight * cone, colour, m.LightRange)
	end
	-- the melt spot drips while the heat holds (your own plot, full effects)
	if actor.mode == "Full" then
		local drip = emitterFor(rec, "MeltDrip", PARTICLES.Drips, look)
		local on = not g.abortFrom and t >= T.Contact and t < T.Contact + m.DripTime
		drip.emitter.Rate = if on then m.DripRate else 0
		if on then
			drip.att.WorldPosition = point + actor.normal * 0.15 - UP * 0.3 * k
			H.sized(drip.emitter, PARTICLES.Drips, k)
		end
	end
	return true
end

-- Chisel Mill: the flying chisels ----------------------------------------------------------------------------------------

-- A chisel's built parts in a frame whose +Y is its blade (its tip at +Length/2): the handle, the ferrule, the blade.
local function chiselFor(rec, index: number, look, k: number)
	local M = machineOf(rec)
	M.chisels = M.chisels or {}
	local chisel = M.chisels[index]
	if not chisel then
		chisel = {
			handle = H.newPart("AttackChiselHandle", Enum.PartType.Cylinder), ferrule = H.newPart("AttackChiselFerrule", Enum.PartType.Cylinder),
			blade = H.newPart("AttackChiselBlade"),
		}
		for _, part in { chisel.handle, chisel.ferrule, chisel.blade } do
			part.LocalTransparencyModifier = 1
		end
		M.chisels[index] = chisel
	end
	local m = TIMINGS.Chisel
	local length, width = m.Length * k, m.Width * k
	local piece = look.Piece or { Colour = Color3.fromRGB(150, 110, 70), Material = Enum.Material.Wood }
	chisel.handle.Size = Vector3.new(length * 0.56, width * 0.62, width * 0.62)
	chisel.handle.Color, chisel.handle.Material = piece.Colour, piece.Material
	chisel.ferrule.Size = Vector3.new(length * 0.1, width * 0.78, width * 0.78)
	chisel.ferrule.Color, chisel.ferrule.Material = Color3.fromRGB(205, 160, 70), Enum.Material.Metal
	chisel.blade.Size = Vector3.new(width, length * 0.4, width * 0.28)
	chisel.blade.Color = piece.Glow or Color3.fromRGB(160, 166, 178)
	chisel.blade.Material = if piece.Glow then Enum.Material.Neon else Enum.Material.Metal
	local turn = CFrame.Angles(0, 0, math.rad(90))
	chisel.offsets = {
		{ chisel.handle, CFrame.new(0, -length * 0.22, 0) * turn },
		{ chisel.ferrule, CFrame.new(0, length * 0.08, 0) * turn },
		{ chisel.blade, CFrame.new(0, length * 0.3, 0) },
	}
	chisel.half = length / 2
	return chisel
end

local function placeChisel(chisel, frame: CFrame, see: number)
	for _, item in chisel.offsets do
		H.place(item[1], frame * item[2])
		setLtm(item[1], see)
	end
end

local function hideChisels(rec)
	for _, chisel in (rec.machine and rec.machine.chisels) or {} do
		for _, part in { chisel.handle, chisel.ferrule, chisel.blade } do
			setLtm(part, 1)
		end
	end
end

-- A frame at `position` whose +Y is `dir`.
local function along(position: Vector3, dir: Vector3): CFrame
	return H.upFrame(position, dir)
end

local function launchChisel(rec, view, actor): boolean
	local m = table.clone(TIMINGS.Chisel)
	local work = H.workPoint(rec.station, "Work")
	if not work then
		return false
	end
	local from = work.WorldPosition
	target(rec, view, actor, from, m.Spread)
	local rig = rigFor(rec)
	if rig and not rigReady(rec, rig) then
		rig = nil
	end
	if rig then
		rigShow(rec, rig, false)
	end
	local k = actor.scale
	local ch = { m = m, T = AttackMotion.Timeline("Chisel", m, rec.spec.Strikes), rig = rig, from = from, flights = {} }
	for index, point in actor.points do
		local chisel = chiselFor(rec, index, rec.look, k)
		-- where it arrives: its tip StickDepth into the face along its flight
		local distance = (point - from).Magnitude
		local apex = m.Apex * distance
		local tip = point - actor.normal * m.StickDepth * k
		local centre = tip + actor.normal * chisel.half
		local dir = AttackMotion.LobVelocity(from, centre, apex, 1).Unit
		centre = tip - dir * chisel.half
		dir = AttackMotion.LobVelocity(from, centre, apex, 1).Unit
		ch.flights[index] = { chisel = chisel, centre = centre, tip = tip, dir = dir, apex = apex,
			side = (dir:Cross(UP).Magnitude > 1e-3 and dir:Cross(UP).Unit) or actor.across }
	end
	actor.chisel = ch
	actor.holds = holdsAt({ Strikes = ch.T.Strikes, HitStop = m.HitStop })
	return true
end

local function poseChisel(actor, t: number)
	local rec, ch = actor.rec, actor.chisel
	local m, T = ch.m, ch.T
	if actor.aborting and not ch.abortFrom then
		ch.abortFrom = { t = t, phi = ch.phi or 0 }
	end
	if (ch.abortFrom and t - ch.abortFrom.t >= 0.25) or (not ch.abortFrom and t >= T.End) then
		return false
	end
	-- the wheel: a whole number of turns over the attack, fastest as the chisels leave
	if ch.rig and #ch.rig.Spin > 0 then
		local phi
		if ch.abortFrom then
			local whole = 2 * math.pi
			local target = math.ceil(ch.abortFrom.phi / whole) * whole
			phi = ch.abortFrom.phi + (target - ch.abortFrom.phi) * InOut(within(t, ch.abortFrom.t, 0.25), 2)
		else
			phi = m.Turns * 2 * math.pi * InOut(within(t, 0, T.SpinEnd), 2)
		end
		ch.phi = phi
		poseRig(ch.rig, nil, nil, nil, about(ch.rig.spinCentre, ch.rig.spinAxis, phi))
	end
	-- each chisel: flies end over end, stabs, quivers, pops out and falls
	for index, flight in ch.flights do
		local chisel = flight.chisel
		local launchAt, strikeAt, popAt = T.Launches[index], T.Strikes[index], T.Pops[index]
		if ch.abortFrom or t < launchAt or t >= popAt + m.Fall then
			for _, item in chisel.offsets do
				setLtm(item[1], 1)
			end
			continue
		end
		if t < strikeAt then
			local s = within(t, launchAt, m.Flight)
			if not flight.whooshed then
				flight.whooshed = true
				if index == 1 then
					whoosh(actor, ch.from)
				end
			end
			local position = AttackMotion.Lob(ch.from, flight.centre, flight.apex, s)
			local velocity = AttackMotion.LobVelocity(ch.from, flight.centre, flight.apex, s)
			local dir = if velocity.Magnitude > 1e-3 then velocity.Unit else flight.dir
			local side = dir:Cross(UP)
			side = if side.Magnitude > 1e-3 then side.Unit else flight.side
			local spin = -m.Flips * 2 * math.pi * (1 - s)
			placeChisel(chisel, CFrame.new(position) * CFrame.fromAxisAngle(side, spin) * along(Vector3.zero, dir), 0)
		elseif t < popAt then
			local frame = along(flight.centre, flight.dir)
			local quiver = within(t, strikeAt + m.HitStop, m.Stick)
			if t >= strikeAt + m.HitStop then
				frame = about(flight.tip, flight.side, math.rad(m.QuiverDegrees) * Wobble(quiver, m.QuiverBounces, m.QuiverDecay)) * frame
			end
			placeChisel(chisel, frame, 0)
		else
			local tau = t - popAt
			local start = flight.centre
			local velocity = actor.normal * m.PopOut * math.sqrt(actor.scale) + UP * m.PopUp * math.sqrt(actor.scale)
			local position = start + velocity * tau - UP * (0.5 * m.PopGravity * tau * tau)
			local floor = actor.view.block.Position.Y - actor.view.block.Size.Y / 2 + 0.3
			position = Vector3.new(position.X, math.max(position.Y, floor), position.Z)
			local frame = CFrame.new(position) * CFrame.fromAxisAngle(flight.side, math.rad(m.PopSpin) * tau) * along(Vector3.zero, flight.dir)
			placeChisel(chisel, frame, math.clamp((tau / math.max(m.Fall, 1e-3) - 0.5) * 2, 0, 1))
		end
	end
	return true
end

-- Ice Drill: under the snow ------------------------------------------------------------------------------------------------

local function crackFor(rec, count: number)
	local M = machineOf(rec)
	M.crack = M.crack or {}
	for index = #M.crack + 1, count do
		local part = H.newPart("AttackCrack")
		part.Transparency = 1
		M.crack[index] = part
	end
	return M.crack
end

local function crackOff(rec)
	for _, part in (rec.machine and rec.machine.crack) or {} do
		if part.Transparency < 1 then
			part.Transparency = 1
		end
	end
end

local function launchDrill(rec, view, actor): boolean
	local m = table.clone(TIMINGS.Drill)
	local set = nextSet(rec)
	if not set then
		return false
	end
	set.restCF = nil
	local restCF = setRest(set)
	local work = restCF.Position
	local axis = restCF.UpVector
	if axis.Y > -0.3 then
		axis = -UP
	end
	local k = actor.scale
	local point, normal = target(rec, view, actor, work, 0.35)
	local stationGround = groundAt(work, rec.station.part.Position.Y - 0.5)
	-- the plunge: the bit feeds along its axis until it is Bury under the snow
	local toGround = math.max((work.Y - stationGround) / math.max(-axis.Y, 0.3), 0)
	local plunge = toGround + m.Bury * k - set.low.Y
	local enter = work + axis * toGround
	-- the eruption: up into the face at EruptAngle from upright, its tip EruptDepth in
	local angle = math.rad(m.EruptAngle)
	local up = (UP * math.cos(angle) - normal * math.sin(angle)).Unit
	local tipAt = point + up * m.EruptDepth * k
	local blockGround = groundAt(point + normal * 2, view.block.Position.Y - view.block.Size.Y / 2)
	local rise = math.max((tipAt.Y - blockGround) / math.max(up.Y, 0.3), 0)
	local emerge = tipAt - up * rise
	local length = set.high.Y - set.low.Y
	local tipRest = work + axis * set.high.Y
	local dr = {
		m = m, T = AttackMotion.Timeline("Drill", m, rec.spec.Strikes), set = set, restCF = restCF, work = work, axis = axis, plunge = plunge,
		up = up, tipAt = tipAt, tipRest = tipRest, under = rise + length + m.Bury * k, enter = enter, emerge = emerge,
		turn = H.rotationBetween(axis, up), groundA = stationGround, groundB = blockGround,
	}
	-- the crack's path over the snow: a zigzag from where the bit went in to where it comes up
	local count = math.max(2, math.floor(m.CrackSegments + 0.5))
	local flatDir = H.flat(emerge - enter) or Vector3.zAxis
	local side = flatDir:Cross(UP).Unit
	local points = {}
	for index = 0, count do
		local s = index / count
		local at = enter:Lerp(emerge, s)
		if index > 0 and index < count then
			at += side * (m.CrackJag * k * (if index % 2 == 0 then 1 else -1) * (0.6 + 0.4 * math.random()))
		end
		at = Vector3.new(at.X, groundAt(at, at.Y) + 0.05, at.Z)
		points[index + 1] = at
	end
	local total = 0
	for index = 1, count do
		total += (points[index + 1] - points[index]).Magnitude
	end
	dr.crackPoints, dr.crackLength = points, total
	local parts = crackFor(rec, count)
	local colour = rec.look.Crack or rec.look.Colour
	local glowing = rec.look.Crack == nil or rec.tier >= 3
	for _, part in parts do
		part.Color = colour
		part.Material = if glowing then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Transparency = 1
	end
	actor.drill = dr
	actor.joltDir = UP
	actor.holds = holdsAt({ Strikes = { dr.T.Contact }, HitStop = m.HitStop })
	showSet(rec, set, true)
	return true
end

-- The bit's frame: at the station fed x along its axis and spun phi, or at the block risen x (0: at contact) and spun.
local function drillAtStation(dr, x: number, phi: number): CFrame
	return CFrame.new(dr.axis * x) * about(dr.work, dr.axis, phi) * dr.restCF
end

local function drillAtBlock(dr, x: number, phi: number): CFrame
	-- (the rest's tip carried to the contact's tip, turned from its axis onto the eruption's)
	local spun = about(dr.work, dr.axis, phi) * dr.restCF
	local move = CFrame.new(dr.tipAt + dr.up * x) * dr.turn * CFrame.new(-dr.tipRest)
	return move * spun
end

local function poseDrill(actor, t: number)
	local rec, dr = actor.rec, actor.drill
	local m, T = dr.m, dr.T
	local k = actor.scale
	if actor.aborting and not dr.abortFrom then
		dr.abortFrom = { t = t }
		crackOff(rec)
		local burrow = rec.machine.emitters and rec.machine.emitters.Burrow
		if burrow then
			burrow.emitter.Rate = 0
		end
	end
	if dr.abortFrom then
		-- (hurrying home: the bit back at the station, out of the ground)
		local s = within(t, dr.abortFrom.t, 0.25)
		if s >= 1 then
			return false
		end
		placeSet(dr.set, drillAtStation(dr, dr.plunge * (1 - InOut(s, 2)), 0))
		return true
	end
	if t >= T.End then
		return false
	end
	-- the spin: up to Spin turns a second, slowing as it rises home
	local speed = m.Spin * 2 * math.pi
	local phi = speed * (if t < m.SpinUp then t * t / (2 * math.max(m.SpinUp, 1e-3)) else t - m.SpinUp / 2)
	local frame
	if t < T.Plunge then
		frame = drillAtStation(dr, 0, phi)
	elseif t < T.Race then
		if not dr.whooshed then -- (the plunge's thump and the rumble racing under the snow, into the eruption)
			dr.whooshed = true
			whoosh(actor, dr.enter)
		end
		frame = drillAtStation(dr, dr.plunge * In(within(t, T.Plunge, m.Plunge), 1.6), phi)
	elseif t < T.Erupt then
		frame = drillAtStation(dr, dr.plunge, phi) -- (underground)
	elseif t < T.Contact then
		frame = drillAtBlock(dr, -dr.under * (1 - Out(within(t, T.Erupt, m.Erupt), 2)), phi)
	elseif t < T.Free then
		frame = drillAtBlock(dr, 0, phi)
	elseif t < T.Sink then
		frame = drillAtBlock(dr, -m.GrindJitter * k * math.abs(math.sin(t * 70)), phi)
	elseif t < T.Hidden then
		frame = drillAtBlock(dr, -dr.under * InOut(within(t, T.Sink, m.Sink), 2), phi)
	else
		frame = drillAtStation(dr, dr.plunge * (1 - Settle(within(t, T.Hidden, m.Rise), m.RiseBounces, m.RiseDecay)), phi)
	end
	placeSet(dr.set, frame)
	-- the crack races over the snow to the block, then fades
	local parts = rec.machine.crack
	local points = dr.crackPoints
	local front = if t < T.Race then 0 else dr.crackLength * Out(within(t, T.Race, m.Race), 1.3)
	local fadeFrom = math.max(T.End - m.CrackLife, T.Erupt)
	local see = if t < fadeFrom then 0 else within(t, fadeFrom, T.End - fadeFrom)
	see = math.floor(see * 20 + 0.5) / 20 -- (the fade written in visible steps)
	local walked = 0
	local width = m.CrackWidth * k
	local frontAt = nil
	for index, part in parts do
		local a, b = points[index], points[index + 1]
		if not a or not b then
			if part.Transparency < 1 then
				part.Transparency = 1
			end
			continue
		end
		local length = (b - a).Magnitude
		local shown = math.clamp(front - walked, 0, length)
		walked += length
		if shown <= 0.02 or see >= 1 then
			if part.Transparency < 1 then
				part.Transparency = 1
			end
		else
			local tip = a:Lerp(b, shown / math.max(length, 1e-3))
			if shown < length then
				frontAt = tip
			end
			part.Size = Vector3.new(width, 0.08, shown)
			if part.Transparency ~= see then
				part.Transparency = see
			end
			H.place(part, CFrame.lookAt((a + tip) / 2, tip))
		end
	end
	-- snow puffs at the crack's front (your own plot, full effects)
	if actor.mode == "Full" then
		local burrow = emitterFor(rec, "Burrow", PARTICLES.Burrow, rec.look)
		H.sized(burrow.emitter, PARTICLES.Burrow, k)
		burrow.emitter.Rate = if frontAt then PARTICLES.Burrow.Rate else 0
		if frontAt then
			burrow.att.WorldPosition = frontAt
		end
		if not dr.sprayed and t >= T.Contact then
			-- (a spray of ice and a puff of snow where it bursts out of the ground)
			dr.sprayed = true
			burrow.att.WorldPosition = dr.emerge
			burrow.emitter:Emit(8)
			local erupt = emitterFor(rec, "Erupt", PARTICLES.Erupt, rec.look)
			H.sized(erupt.emitter, PARTICLES.Erupt, k)
			erupt.att.WorldCFrame = H.upFrame(dr.emerge, dr.up)
			erupt.emitter:Emit(math.max(1, math.floor(PARTICLES.Erupt.Count * math.min(k, AttackConfig.Rules.BurstGrowth) + 0.5)))
		end
	end
	return true
end

-- Lava Pump: the lava blob -----------------------------------------------------------------------------------------------

local function blobFor(rec)
	local M = machineOf(rec)
	if not M.blob then
		M.blob = { core = newBall("AttackLavaCore", Color3.new(1, 1, 1), Enum.Material.Neon), rim = newBall("AttackLavaRim", Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic) }
	end
	return M.blob
end

local function blobOff(rec)
	local blob = rec.machine and rec.machine.blob
	if blob then
		setLtm(blob.core, 1)
		setLtm(blob.rim, 1)
	end
end

local function launchArc(rec, view, actor): boolean
	local m = table.clone(TIMINGS.Arc)
	local ai = launchAimed(rec, view, actor, m, m.AimMax)
	if not ai then
		return false
	end
	local rig = ai.rig
	local turnSign = 1
	if rig and #rig.Turn > 0 and rig.turnAxis then
		-- (heaving back lifts the lever's free end, or the walking beam's end nearest the nozzle)
		local part = rig.Turn[1].orig
		local cf, half = part.CFrame, part.Size / 2
		local axis, length = cf.RightVector, half.X
		if half.Y > half.X and half.Y >= half.Z then
			axis, length = cf.UpVector, half.Y
		elseif half.Z > half.X and half.Z > half.Y then
			axis, length = cf.LookVector, half.Z
		end
		local endA, endB = part.Position + axis * length, part.Position - axis * length
		local nearA, nearB = (endA - rig.pivot).Magnitude, (endB - rig.pivot).Magnitude
		local lifted
		if math.abs(nearA - nearB) > length * 0.6 then
			lifted = if nearA > nearB then endA else endB
		else
			local work = ai.workCF.Position
			lifted = if (endA - work).Magnitude < (endB - work).Magnitude then endA else endB
		end
		if rig.turnAxis:Cross(lifted - rig.pivot).Y < 0 then
			turnSign = -1
		end
	end
	local blob = blobFor(rec)
	local look = rec.look
	blob.core.Color = look.Light or look.Colour
	blob.rim.Color = look.Colour
	blob.rim.Transparency = m.RimSee
	local ar = { m = m, T = AttackMotion.Timeline("Arc", m, 1), ai = ai, blob = blob, turnSign = turnSign }
	actor.arc = ar
	actor.holds = holdsAt({ Strikes = ar.T.Strikes, HitStop = m.HitStop })
	return true
end

-- The rig's pose at t: the lever or beam's angle (degrees), the flywheel's turn, the nozzle's aim share and kick.
local function arcRig(ar, t: number): (number, number, number, number)
	local m, T = ar.m, ar.T
	local angle, aimShare, kick = 0, 0, 0
	if t < T.Top then
		angle = m.HeaveDegrees * InOut(t / math.max(m.WindUp, 1e-3), m.WindPower)
		aimShare = Settle(t / math.max(m.WindUp, 1e-3), 1.2, 2.6)
	elseif t < T.Stroke then
		angle, aimShare = m.HeaveDegrees, 1
	elseif t < T.Launch then
		angle = m.HeaveDegrees - (m.HeaveDegrees + m.StrokeDegrees) * In(within(t, T.Stroke, m.Stroke), 2)
		aimShare = 1
	else
		local u = within(t, T.Launch, m.Settle)
		angle = -m.StrokeDegrees * Wobble(u, m.SettleBounces, m.SettleDecay)
		aimShare = 1 - Settle(u, 1.2, 2.6)
		kick = m.KickDegrees * AttackMotion.Rebound(within(t, T.Launch, 0.3), 1, 1.5)
	end
	local fly = m.FlyTurns * 2 * math.pi * InOut(within(t, 0, T.Rest), 2)
	return angle, fly, aimShare, kick
end

local function poseArc(actor, t: number)
	local rec, ar = actor.rec, actor.arc
	local m, T, ai = ar.m, ar.T, ar.ai
	local k = actor.scale
	local look = rec.look
	if actor.aborting and not ar.abortFrom then
		ar.abortFrom = { t = t, at = math.min(t, T.Rest) }
		blobOff(rec)
		emittersOff(rec)
	end
	local rigT = t
	if ar.abortFrom then
		local s = within(t, ar.abortFrom.t, 0.25)
		if s >= 1 then
			return false
		end
		rigT = ar.abortFrom.at + (T.Rest - ar.abortFrom.at) * s
	elseif t >= T.End then
		return false
	end
	local angle, fly, aimShare, kick = arcRig(ar, rigT)
	local rig = ai.rig
	local aim, yaw, from = aimed(ai, aimShare, aimShare, kick)
	if rig then
		local turn = if #rig.Turn > 0 and rig.turnAxis then about(rig.pivot, rig.turnAxis * ar.turnSign, math.rad(angle)) else nil
		local spin = if #rig.Spin > 0 then about(rig.spinCentre, rig.spinAxis, fly) else nil
		poseRig(rig, aim, yaw, turn, spin)
	end
	if ar.abortFrom then
		return true
	end
	-- the blob: launched from the nozzle at the stroke's end, on its arc, splatting on the face
	local point, normal = actor.points[1], actor.normal
	local blob = ar.blob
	local size = m.BlobSize * k
	local trail = if actor.mode == "Full" then emitterFor(rec, "LavaTrail", PARTICLES.LavaTrail, look) else nil
	if t < T.Launch then
		setLtm(blob.core, 1)
		setLtm(blob.rim, 1)
		ar.from = from
	elseif t < T.Contact then
		local s = within(t, T.Launch, m.Flight)
		local start = ar.from or from
		local apex = m.Apex * (point - start).Magnitude + m.ApexLift
		local position = AttackMotion.Lob(start, point, apex, s)
		local velocity = AttackMotion.LobVelocity(start, point, apex, s)
		if not ar.whooshed then
			ar.whooshed = true
			whoosh(actor, start)
		end
		local stretch = 1 + m.Stretch * math.min(velocity.Magnitude / math.max(m.Flight, 0.05) / 120, 1)
		local frame = CFrame.lookAt(position, position + velocity)
		blob.core.Size = Vector3.new(size, size, size * stretch)
		blob.rim.Size = blob.core.Size * m.RimShare
		H.place(blob.core, frame)
		H.place(blob.rim, frame)
		setLtm(blob.core, 0)
		setLtm(blob.rim, 0)
		if trail then
			trail.att.WorldPosition = position
			trail.emitter.Rate = m.TrailRate
			H.sized(trail.emitter, PARTICLES.LavaTrail, k)
		end
		lightAt(actor, position, m.LaunchLight, look.Light or look.Colour, m.LightRange)
	else
		if trail then
			trail.emitter.Rate = 0
		end
		local splat = Out(within(t, T.Contact, m.Splat), 2)
		local fade = within(t, T.Free, m.Splash)
		local frame = CFrame.lookAt(point + normal * size * 0.2, point + normal * 2)
		blob.core.Size = Vector3.new(size * (1 + 0.7 * splat), size * (1 + 0.7 * splat), size * (1 - 0.65 * splat))
		blob.rim.Size = blob.core.Size * m.RimShare
		H.place(blob.core, frame)
		H.place(blob.rim, frame)
		local see = math.floor(fade * 10 + 0.5) / 10
		setLtm(blob.core, see)
		setLtm(blob.rim, see)
		lightAt(actor, point + normal * 1.5, m.HitLight * (1 - fade), look.Light or look.Colour, m.LightRange)
		if actor.mode == "Full" then
			local drip = emitterFor(rec, "LavaDrip", PARTICLES.LavaDrip, look)
			local on = t < T.Contact + m.DripTime
			drip.emitter.Rate = if on then m.DripRate else 0
			if on then
				drip.att.WorldPosition = point + normal * 0.2 - UP * 0.4 * k
				H.sized(drip.emitter, PARTICLES.LavaDrip, k)
			end
		end
	end
	return true
end

-- Sun Mirror Tower: the sunbeam ----------------------------------------------------------------------------------------

local function launchBeam(rec, view, actor): boolean
	local m = table.clone(TIMINGS.Beam)
	local ai = launchAimed(rec, view, actor, m, m.AimMax)
	if not ai then
		return false
	end
	-- the sun's direction (kept above the horizon); the mirror tilts towards it, at most TiltMax
	local sun = Lighting:GetSunDirection()
	if sun.Y < 0.2 then
		sun = (Vector3.new(sun.X, 0, sun.Z) + UP * 0.6)
		sun = if sun.Magnitude > 1e-3 then sun.Unit else UP
	end
	local be = { m = m, T = AttackMotion.Timeline("Beam", m, rec.spec.Strikes), ai = ai, sun = sun, beams = beamSet(rec, "Beam"),
		sky = beamSet(rec, "Sky") }
	if ai.rig and ai.rig.pivot and #ai.rig.Aim > 0 then
		be.sunYaw, be.sunPitch = aimAngles(ai.rig.pivot, ai.workCF.UpVector, ai.rig.pivot + sun * 50, m.TiltMax)
	else
		be.sunYaw, be.sunPitch = 0, 0
	end
	paintBeams(be.beams, rec.look, 0.8)
	paintBeams(be.sky, { Colour = Color3.fromRGB(255, 244, 210), Light = Color3.fromRGB(255, 252, 240) }, 0.6)
	actor.beam = be
	actor.holds = holdsAt({ Strikes = { be.T.Contact }, HitStop = m.HitStop })
	return true
end

local function poseBeam(actor, t: number)
	local rec, be = actor.rec, actor.beam
	local m, T, ai = be.m, be.T, be.ai
	local k = actor.scale
	local look = rec.look
	if actor.aborting and not be.abortFrom then
		be.abortFrom = { t = t, yaw = be.yawNow or 0, pitch = be.pitchNow or 0 }
		beamsOff(be.beams)
		beamsOff(be.sky)
		glowOff(rec)
	end
	-- the mirror's yaw and pitch now (radians)
	local yaw, pitch
	local blockYaw, blockPitch = ai.yaw, ai.pitch
	if be.abortFrom then
		local s = within(t, be.abortFrom.t, 0.25)
		if s >= 1 then
			return false
		end
		yaw, pitch = be.abortFrom.yaw * (1 - InOut(s, 2)), be.abortFrom.pitch * (1 - InOut(s, 2))
	elseif t >= T.End then
		return false
	elseif t < T.Tilted then
		local s = InOut(t / math.max(m.Tilt, 1e-3), 2)
		yaw, pitch = be.sunYaw * s, be.sunPitch * s
	elseif t < T.Snap then
		if not be.whooshed then -- (the charge rising into the beam's snap)
			be.whooshed = true
			whoosh(actor, ai.workCF.Position)
		end
		yaw, pitch = be.sunYaw, be.sunPitch
	elseif t < T.Cut then
		local s = Out(within(t, T.Snap, m.Snap), m.SnapPower)
		yaw, pitch = be.sunYaw + (blockYaw - be.sunYaw) * s, be.sunPitch + (blockPitch - be.sunPitch) * s
	else
		local s = Settle(within(t, T.Cut, m.Return), m.ReturnBounces, m.ReturnDecay)
		yaw, pitch = blockYaw * (1 - s), blockPitch * (1 - s)
	end
	be.yawNow, be.pitchNow = yaw, pitch
	local from = ai.workCF.Position
	local rig = ai.rig
	if rig and rig.pivot and #rig.Aim > 0 then
		local frame = aimFrame(rig.pivot, yaw, pitch, ai.axis)
		poseRig(rig, frame, H.aboutVertical(rig.pivot, yaw))
		from = frame * from
	elseif rig then
		poseRig(rig)
	end
	if be.abortFrom then
		return true
	end
	-- the charge: a sunbeam from the sky into the mirror, a glow growing on it, the light warming
	local charge = if t < T.Tilted then 0 elseif t < T.Snap then In(within(t, T.Tilted, m.Charge), 1.6) elseif t < T.Cut then 1
		else 1 - within(t, T.Cut, m.Cut)
	local skyWidth = m.SkyWidth * k
	showBeams(be.sky, from + be.sun * m.SkyLength, from, skyWidth, skyWidth * 0.7, 0.45, 1.6, 1 - (1 - m.SkySee) * charge)
	local glow = if t < T.Contact then charge else 1 - within(t, T.Contact, 0.2) * 0.5
	showGlow(rec, from, m.ChargeSize * k * (0.3 + 0.7 * glow) * (1 + 0.1 * math.sin(t * 45)), 1 - 0.85 * glow, look.Light or look.Colour)
	-- the beam: on at contact, pulsing at each strike, cut
	local beam = 0
	if t >= T.Contact then
		beam = if t < T.Cut then 1 else 1 - within(t, T.Cut, m.Cut)
	end
	local pulse = 0
	for index = 2, #T.Strikes do
		pulse = math.max(pulse, AttackMotion.Rebound(within(t, T.Strikes[index], 0.2), 0.5, 1))
	end
	local width = m.Width * k * (1 + m.PulseWidth * pulse) * (0.4 + 0.6 * beam) * (if t >= T.Contact and t < T.Free + 0.05 then 1.25 else 1)
	local index = math.clamp(actor.struck, 1, #actor.points)
	showBeams(be.beams, from, actor.points[index], width * 0.8, width, m.CoreShare, m.RimShare, if beam > 0 then 1 - beam else 1)
	local colour = look.Light or look.Colour
	if t < T.Contact then
		lightAt(actor, from, m.ChargeLight * charge, colour, m.LightRange)
	else
		lightAt(actor, actor.points[index] + actor.normal * 1.5, m.HitLight * beam * (0.8 + 0.2 * pulse), colour, m.LightRange)
	end
	return true
end

-- The machines ------------------------------------------------------------------------------------------------------------

local LAUNCH = { Peck = launchPeck, Glow = launchGlow, Chisel = launchChisel, Drill = launchDrill, Arc = launchArc, Beam = launchBeam }
local POSE = { Peck = posePeck, Glow = poseGlow, Chisel = poseChisel, Drill = poseDrill, Arc = poseArc, Beam = poseBeam }

function AttackMachines.Launch(rec, view, actor): boolean
	local kind = rec.spec.Kind
	actor.machine = kind
	local ok = LAUNCH[kind](rec, view, actor)
	if not ok then
		actor.machine = nil
	end
	return ok
end

function AttackMachines.Pose(actor, t: number): boolean
	return POSE[actor.machine](actor, t)
end

-- The attack over: the station's own parts shown again, everything it sent hidden, its light given back.
function AttackMachines.Finish(actor)
	local rec = actor.rec
	local M = rec.machine
	if not M then
		return
	end
	for _, set in { actor.peck and actor.peck.set, actor.drill and actor.drill.set } do
		if set then
			showSet(rec, set, false)
		end
	end
	if M.arm then
		hideParts(M.arm.bars)
		hideParts(M.arm.pins)
	end
	if M.rig then
		rigShow(rec, M.rig, true)
	end
	for _, set in M.beams or {} do
		beamsOff(set)
	end
	hideChisels(rec)
	crackOff(rec)
	blobOff(rec)
	glowOff(rec)
	emittersOff(rec)
	returnLight(rec)
end

function AttackMachines.Destroy(rec)
	local M = rec.machine
	if not M then
		return
	end
	returnLight(rec)
	local function drop(pieces)
		for _, piece in pieces or {} do
			if piece.orig then
				H.showOriginals(rec, { piece }, true)
			end
			piece.copy:Destroy()
		end
	end
	for _, set in M.sets or {} do
		if set then
			drop(set.pieces)
		end
	end
	for _, set in M.fenceSets or {} do
		if set then
			drop(set.pieces)
		end
	end
	if M.rig then
		for _, key in GROUPS do
			drop(M.rig[key])
		end
	end
	for _, part in M.arm and M.arm.bars or {} do
		part:Destroy()
	end
	for _, part in M.arm and M.arm.pins or {} do
		part:Destroy()
	end
	for _, chisel in M.chisels or {} do
		for _, part in { chisel.handle, chisel.ferrule, chisel.blade } do
			part:Destroy()
		end
	end
	for _, part in M.crack or {} do
		part:Destroy()
	end
	if M.blob then
		M.blob.core:Destroy()
		M.blob.rim:Destroy()
	end
	for _, set in M.beams or {} do
		set.a0:Destroy()
		set.a1:Destroy()
	end
	for _, item in M.emitters or {} do
		item.att:Destroy()
	end
	for _, item in { M.glow or false, M.lightAt or false, M.ownLight or false } do
		if item then
			item:Destroy()
		end
	end
	rec.machine = nil
end

return AttackMachines
