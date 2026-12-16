-- BuildingEffects: every building's particles, beams and lights (docs/GAME_DESIGN.md, "Effects and auras"),
-- client only, from EffectsConfig on the stations' named attachment points (BuildingModels).
--
-- A station is PlotService's clone of the real model (a Model named by building id, with Owned, Detail and
-- Faded attributes, its named attachment points on its PrimaryPart "Root"), or, while a template is
-- missing, a greybox stand-in Part: then the attachment points are mapped from the model's size onto the
-- stand-in's box. A faded station (a higher building is owned) loses its ambient effects and lights.
--
-- The aura (EffectsConfig.Aura, in the building's accent): glowing parts that grow with the tier: a ring on the plinth
-- (tier 1), seams on the plinth (2), glow lines up the station (3), a ForceField shell round it (4); a step stronger per
-- upgrade, and a last step for a Masterwork; from tier 3 it breathes, and it flares on every hit. They show at any
-- distance and with reduced effects (no particles, no physics); a faded station keeps them at half strength.
--
-- Performance rules (EffectsRules): your own plot shows everything; another plot shows ambient particles at
-- half rate within 70 studs and none beyond (its aura's glow and light stay); at most 1 light per building; hit
-- bursts are capped per second across all buildings; each plot's particles alive at once stay within
-- Rules.PlotParticleBudget (all its rates turned down together); the reduced-effects setting turns hit effects and
-- ambient particles off (the glow stays). "Orbit" emitters ride a slowly turning ring of attachments.
--
-- Far versions: another plot's station beyond EffectsRules.ShowFar's distance from the camera, or not streamed in at
-- all, is drawn as its far version (ReplicatedStorage.FarStations.<Id>_T<tier>: two meshes and a few thousand
-- triangles, PlotService copies them from BuildingTemplates) instead: a client-only copy in Workspace.FarStations at
-- the station's pivot and scale, the station's own parts hidden (LocalTransparencyModifier). A busy server of maxed
-- plots draws far fewer triangles and draw calls from the plaza, and a Legendary tower is seen from anywhere. A tier
-- without a far version always shows the station (when it is streamed in). See "Tower slots" below.
--
-- Dark towers (BuildingConfig.DarkTowers, tier 5): EffectsConfig.DarkTower's set, DarkTowers' lightning, orbiting
-- shards and pulsing cracks while the station shows in full, and the faint sky beam from its top.
--
-- Attacks (BuildingAttacks): every station attacks its plot's ice block; its hit bursts fire as an attack leaves and
-- its aura flares as it lands. With them off (the Studio switch StudioNoBuildingAttacks) the hit bursts keep their old
-- timer at the station (EffectsRules.HitInterval).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local BuildingModels = require(ReplicatedStorage.BuildingModels)
local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local EffectsRules = require(ReplicatedStorage.EffectsRules)
local DarkTowers = require(script.Parent:WaitForChild("DarkTowers"))
local BuildingAttacks = require(script.Parent:WaitForChild("BuildingAttacks"))

local player = Players.LocalPlayer
local RULES = EffectsConfig.Rules
-- (Studio only: the Workspace attribute StudioAuraFlare holds every aura at its hit flare, for still pictures)
local FLARE_SWITCH = RunService:IsStudio()
local ORBIT_POINTS = 6
local stations = {} -- [station Model or stand-in Part] = station
local hitBucket = EffectsRules.NewHitBucket()

local function numberRange(pair)
	return NumberRange.new(pair[1], pair[2] or pair[1])
end

-- A model's attachment as a CFrame inside the stand-in box (or the real model, once it exists).
local function attachmentCFrame(part: BasePart, modelSize: Vector3, a)
	local size = part.Size
	local p = a.Position
	local scaled = Vector3.new(p.X * size.X / math.max(modelSize.X, 0.1), p.Y * size.Y / math.max(modelSize.Y, 0.1) - size.Y / 2, p.Z * size.Z / math.max(modelSize.Z, 0.1))
	local up = a.Out.Magnitude > 0 and a.Out.Unit or Vector3.yAxis
	local look = a.Up.Magnitude > 0 and a.Up.Unit or Vector3.zAxis
	local right = look:Cross(up)
	if right.Magnitude < 1e-3 then
		return CFrame.new(scaled)
	end
	return CFrame.fromMatrix(scaled, right.Unit, up) -- the attachment's +Y (an emitter's Top) points out
end

-- k: how much bigger this station is than its effects were made for (its tier's growth, and the faded shrink).
local function makeEmitter(spec, parent: Instance, k: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = spec.Name
	emitter.Texture = EffectsConfig.Texture(spec.Texture)
	emitter.Color = ColorSequence.new(spec.Color[1], spec.Color[2] or spec.Color[1])
	emitter.Size = NumberSequence.new(spec.Size[1] * k, (spec.Size[2] or spec.Size[1]) * k)
	emitter.Lifetime = numberRange(spec.Lifetime)
	local speed = spec.Speed or { 1, 2 }
	emitter.Speed = NumberRange.new(speed[1] * k, (speed[2] or speed[1]) * k)
	emitter.SpreadAngle = Vector2.new(spec.Spread or 0, spec.Spread or 0)
	emitter.LightEmission = spec.LightEmission or 0
	local transparency = spec.Transparency or { 0, 1 }
	emitter.Transparency = NumberSequence.new(transparency[1], transparency[2])
	emitter.Acceleration = (spec.Acceleration or Vector3.zero) * k
	emitter.RotSpeed = NumberRange.new(-(spec.Spin or 0), spec.Spin or 0)
	emitter.Drag = spec.Drag or 0
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Rate = 0
	emitter:SetAttribute("BaseRate", spec.Rate or 0)
	emitter:SetAttribute("Burst", spec.Burst or 0)
	emitter.Parent = parent
	return emitter
end

local function clear(station)
	BuildingAttacks.Detach(station)
	if station.dark then
		DarkTowers.Detach(station.dark)
		station.dark = nil
	end
	if station.folder then
		station.folder:Destroy()
	end
	for _, att in station.attachments or {} do
		att:Destroy() -- (attachments must sit on the part itself, so they're tracked, not foldered)
	end
	station.folder, station.attachments = nil, {}
	station.emitters, station.hits, station.lights, station.beams, station.orbits, station.glow = {}, {}, {}, {}, {}, {}
	station.pulses, station.lightsStill, station.emitting = {}, false, true -- (until the next check decides)
	station.live, station.aura = 0, nil
end

-- (Re)builds a station's effects for its current tier and Masterwork state.
local function build(station)
	clear(station)
	local part, id, inst = station.part, station.id, station.inst
	local owned = inst:GetAttribute("Owned") or 0
	local detail = inst:GetAttribute("Detail") or 0
	local tier = EffectsRules.TierFor(owned)
	local model = BuildingModels.Buildings[id] and BuildingModels.Buildings[id][tier]
	station.tier, station.owned = tier, owned
	if tier == 0 or not model or inst:GetAttribute("Fence") then -- (the fence ring of old Ice Pick Posts has no effects)
		return
	end
	-- (Detail: a point per milestone reached and per upgrade bought, so the upgrades are what's above the tier)
	local set = EffectsConfig.For(id, tier, detail >= 10, math.max(0, detail - tier))
	station.live, station.aura = EffectsConfig.LiveParticles(set), set.Aura
	-- the real stations grew to their tier heights (BuildingModels' Grow); their effects grow with them
	local k = if station.real then (model.Grow or 1) * inst:GetScale() else 1
	local building = BuildingConfig.Get(id)
	local instScale = if station.real then inst:GetScale() else 1
	local height = if station.real then model.Height * instScale else part.Size.Y
	if set.Dark then
		k *= set.Dark.Scales[id] or 1 -- (a dark set is made for an 80-stud tower)
	end
	local folder = Instance.new("Folder")
	folder.Name = "Effects"
	folder.Parent = part
	station.folder = folder
	local points = {}
	local function point(name)
		if points[name] == nil and station.real then
			points[name] = part:FindFirstChild(name) or false -- the real station's own attachment
			if not points[name] then
				warn(`[Effects] {id} tier {tier} has no attachment {name}`)
			end
		elseif points[name] == nil then
			local a = model.Attachments[name]
			if a then
				local att = Instance.new("Attachment")
				att.Name = name
				att.CFrame = attachmentCFrame(part, model.Size, a)
				att.Parent = part
				att:SetAttribute("Effects", true)
				table.insert(station.attachments, att)
				points[name] = att
			else
				warn(`[Effects] {id} tier {tier} has no attachment {name}`)
				points[name] = false
			end
		end
		return points[name] or nil
	end
	station.point = point -- (BuildingAttacks: where its attacks start)
	local function attachFor(spec)
		local base = point(spec.Attachment)
		if not base then
			return {}
		end
		if not spec.Orbit then
			return { base }
		end
		local ring = {}
		local scale = if station.real then k else math.min(part.Size.X, part.Size.Z) / math.max(model.Size.X, model.Size.Z, 0.1)
		for index = 1, ORBIT_POINTS do
			local att = Instance.new("Attachment")
			att.Name = spec.Name .. "Orbit" .. index
			att.Parent = part
			table.insert(station.attachments, att)
			table.insert(ring, att)
			-- (each point its own radius and height when given: a helix of points reads as a swirl, a flat ring as a disc)
			local radius = if spec.RPad then building.Pad.Size * spec.RPad * instScale
				else (if spec.Radii then spec.Radii[index] else spec.R or 2) * scale
			local lift = if spec.LiftShares then spec.LiftShares[index] * height
				else (if spec.Lifts then spec.Lifts[index] else 0) * scale
			table.insert(station.orbits, { att = att, base = base, radius = radius, lift = lift, angle = (index - 1) / ORBIT_POINTS * math.pi * 2 })
		end
		return ring
	end
	for _, spec in set.Ambient do
		for _, att in attachFor(spec) do
			local emitter = makeEmitter(spec, att, k)
			emitter:SetAttribute("BaseRate", (spec.Rate or 0) / (if spec.Orbit then ORBIT_POINTS else 1))
			table.insert(station.emitters, emitter)
		end
	end
	for _, spec in set.Hit do
		local att = point(spec.Attachment)
		if att then
			table.insert(station.hits, makeEmitter(spec, att, k))
		end
	end
	for index, spec in set.Lights do
		local att = point(spec.Attachment)
		if att and index <= RULES.MaxLightsPerBuilding then
			local light = Instance.new("PointLight")
			light.Name = spec.Name
			light.Color, light.Brightness, light.Range, light.Shadows = spec.Color, spec.Brightness, math.min(spec.Range * k, 60), false
			light:SetAttribute("BaseBrightness", spec.Brightness)
			light:SetAttribute("Pulse", spec.Pulse or 0)
			light.Parent = att
			table.insert(station.lights, light)
			if (spec.Pulse or 0) > 0 then
				table.insert(station.pulses, { light = light, base = spec.Brightness, seconds = spec.Pulse })
			end
		end
	end
	for _, spec in set.Beams do
		local a0, a1 = point(spec.From), point(spec.To)
		if a0 and a1 then
			local beam = Instance.new("Beam")
			beam.Name = spec.Name
			beam.Attachment0, beam.Attachment1 = a0, a1
			beam.Texture = EffectsConfig.Texture(spec.Texture)
			beam.Color = ColorSequence.new(spec.Color)
			beam.Width0, beam.Width1 = spec.Width * k, spec.Width * 0.4 * k
			beam.LightEmission = 1
			beam.TextureSpeed = spec.Speed or 0
			beam.FaceCamera = true
			beam.Transparency = NumberSequence.new(0.4, 0.9)
			beam.Parent = folder
			table.insert(station.beams, beam)
		end
	end
	-- the aura's glowing parts (EffectsConfig.Aura): a ring, seams, lines and a shell round the Aura point, on the plinth
	local aura = set.Aura
	local spec = aura.Spec
	local centre = point(spec.Attachment)
	if centre then
		local radius = building.Pad.Size * spec.PadShare * instScale
		-- on the plinth, at the Aura point (the stand-in: on its base)
		local ground = if station.real
			then CFrame.new(centre.Position + Vector3.new(0, spec.Lift * instScale, 0))
			else CFrame.new(0, -part.Size.Y / 2 + spec.Lift, 0)
		local function glowPart(name: string, size: Vector3, cframe: CFrame, transparency: number, material: Enum.Material?, color: Color3?): BasePart
			local piece = Instance.new("Part")
			piece.Name = name
			piece.Anchored = true
			piece.CanCollide, piece.CanQuery, piece.CanTouch = false, false, false
			piece.CastShadow = false
			piece.Material = material or Enum.Material.Neon
			piece.Color = color or aura.Color
			piece.Size = size
			piece.CFrame = cframe
			piece.Transparency = transparency
			piece.Parent = folder
			table.insert(station.glow, { inst = piece, base = transparency })
			return piece
		end
		if aura.Ring then
			local length = 2 * radius * math.sin(math.pi / spec.Segments) + 0.05
			for index = 1, spec.Segments do
				local a = (index - 0.5) / spec.Segments * math.pi * 2
				local at = Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
				local along = part.CFrame * ground * CFrame.lookAt(at, at + Vector3.new(-math.sin(a), 0, math.cos(a)))
				glowPart("AuraRing", Vector3.new(aura.Ring.Width * instScale, spec.Height * instScale, length), along, aura.Ring.Transparency)
				local edge = aura.Ring.Edge
				if edge then -- (a dark band under the ring, so a pale ring reads on snow by day)
					glowPart("AuraRingEdge", Vector3.new(edge.Width * instScale, spec.Height * 0.6 * instScale, length), along * CFrame.new(0, -spec.Height * 0.25 * instScale, 0),
						edge.Transparency, Enum.Material.SmoothPlastic, edge.Color)
				end
			end
		end
		if aura.Seams then -- glowing seams on the plinth, from near the station out to the ring
			local seams = aura.Seams
			for index = 1, seams.Count do
				local a = (index - 0.5) / seams.Count * math.pi * 2 + math.pi / seams.Count
				local dir = Vector3.new(math.cos(a), 0, math.sin(a))
				local inner, outer = radius * seams.From, radius - aura.Ring.Width * instScale * 0.5
				local mid = dir * (inner + outer) / 2
				glowPart("AuraSeam", Vector3.new(seams.Width * instScale, spec.Height * 0.8 * instScale, outer - inner),
					part.CFrame * ground * CFrame.lookAt(mid, mid + dir), seams.Transparency)
			end
		end
		if aura.Lines then -- soft glowing lines from the ring up the station
			local lines = aura.Lines
			for index = 1, lines.Count do
				local a = (index - 0.5) / lines.Count * math.pi * 2
				local at = Vector3.new(math.cos(a) * radius * 0.92, 0, math.sin(a) * radius * 0.92)
				local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
				a0.Name, a1.Name = "AuraLineFrom", "AuraLineTo"
				a0.CFrame = ground * CFrame.new(at)
				a1.CFrame = ground * CFrame.new(at + Vector3.new(0, lines.Height * height, 0))
				a0.Parent, a1.Parent = part, part
				table.insert(station.attachments, a0)
				table.insert(station.attachments, a1)
				local beam = Instance.new("Beam")
				beam.Name = "AuraLine"
				beam.Attachment0, beam.Attachment1 = a0, a1
				beam.Texture = "" -- (a solid line: a soft additive glow vanished against the snow by day)
				beam.Color = ColorSequence.new(aura.Color, aura.Light)
				beam.Width0, beam.Width1 = lines.Width * instScale, lines.Width * 0.5 * instScale
				beam.LightEmission, beam.LightInfluence = 0.35, 0
				beam.FaceCamera = true
				beam.Segments = 1
				beam.Transparency = NumberSequence.new(lines.Transparency, 1)
				beam.Parent = folder
				table.insert(station.glow, { inst = beam, base = lines.Transparency, beam = true })
			end
		end
		if aura.Shell then -- the aura's shell: a ForceField dome round the station (an ellipsoid, its lower half in the ground)
			local shellHeight = aura.Shell.Height * height
			local shell = glowPart("AuraShell", Vector3.new(radius * 2, shellHeight * 2, radius * 2), part.CFrame * ground, aura.Shell.Transparency,
				Enum.Material.ForceField)
			station.glow[#station.glow].shell = true
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = shell
		end
	end
	-- a dark tower: its lightning, orbiting shards and pulsing cracks (the real model only)
	if set.Dark and station.real then
		station.dark = DarkTowers.Attach(station, point(set.Dark.Lightning.Attachment), k, detail >= 10)
	end
	folder:SetAttribute("Tier", tier)
	folder:SetAttribute("Masterwork", detail >= 10)
	folder:SetAttribute("Dark", station.dark ~= nil)
end

-- Tower slots: far versions and sky beams ---------------------------------------------------------------------------
--
-- Every station is published on its plot (PlotService: the plot attributes Look_<Id> and Pivot_<Id>; the plot Model
-- always replicates, a station streams in and out). Each one is a slot here:
--  - another plot's station with a far version (FarStations.<Id>_T<tier>) shows it, a client-only copy in
--    Workspace.FarStations, while the station isn't streamed in, or beyond EffectsRules.ShowFar's distance from the
--    camera (then the station's own parts are hidden): a Legendary tower is seen from the plaza at any distance;
--  - a dark tower that isn't faded has its faint sky beam (EffectsConfig.DarkTower.SkyBeam), between two attachments
--    on the Terrain at its top, whatever streams in.

local farFolder = Instance.new("Folder")
farFolder.Name = "FarStations"
farFolder.Parent = Workspace

local slots = {} -- [plot] = { [building id] = slot }
local ORDER = {} -- [building id] = its place in BuildingConfig.Buildings
for order, building in BuildingConfig.Buildings do
	ORDER[building.Id] = order
end

-- The plot's tallest dark tower that isn't faded (the highest building among the tallest): with
-- EffectsConfig.DarkTower.TallestOnly, the only one with lightning and a sky beam. nil: none on that plot.
local function tallestOf(plot: Model): string?
	local best, bestKey = nil, -1
	for id, slot in slots[plot] or {} do
		if slot.dark and not slot.faded then
			local model = BuildingModels.Buildings[id] and BuildingModels.Buildings[id][slot.tier]
			local key = math.floor((model and model.Height or 0) + 0.5) * 100 + (ORDER[id] or 0)
			if key > bestKey then
				best, bestKey = id, key
			end
		end
	end
	return best
end

local function stormHere(plot: Model, id: string): boolean
	return not EffectsConfig.DarkTower.TallestOnly or tallestOf(plot) == id
end

-- (PlotService's look: "tier:upgrades:faded:template:fenced")
local function parseLook(look: string): (number, boolean, boolean)
	local fields = string.split(look, ":")
	return tonumber(fields[1]) or 0, fields[3] == "true", fields[5] == "true"
end

local function farTemplateFor(id: string, tier: number, fenced: boolean): Model?
	local folder = ReplicatedStorage:FindFirstChild("FarStations")
	local template = not fenced and folder and folder:FindFirstChild(id .. "_T" .. tier)
	return if template and template:IsA("Model") then template else nil
end

-- Hides the station's own parts (its far version shows instead), or shows them again; the upgrade sets keep their
-- own rule (EffectsRules.ShowUpgrades) while it shows.
local function hideStation(station, hidden: boolean)
	if station.hidden == hidden then
		return
	end
	station.hidden = hidden
	local inst = station.inst
	local sets = inst:FindFirstChild("Upgrades")
	for _, item in inst:GetDescendants() do
		if item:IsA("BasePart") and not (station.folder and item:IsDescendantOf(station.folder)) then -- (the aura's glow stays)
			local upgrade = sets ~= nil and item:IsDescendantOf(sets)
			item.LocalTransparencyModifier = if hidden or (upgrade and station.upgradesHidden) then 1 else 0
		end
	end
	if hidden and station.dark then
		DarkTowers.Rest(station.dark)
	end
end

local function slotTop(slot): Vector3
	local model = BuildingModels.Buildings[slot.id] and BuildingModels.Buildings[slot.id][slot.tier]
	local height = (model and model.Height or 10) * (if slot.faded then BuildingConfig.FadedScaleOf(slot.id) else 1)
	return slot.pivot.Position + Vector3.new(0, height, 0)
end

local function setSkyBeam(slot, on: boolean)
	if on and not slot.beam then
		local spec = EffectsConfig.DarkTower.SkyBeam
		local top = slotTop(slot)
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Name, a1.Name = "SkyBeamFrom", "SkyBeamTo"
		a0.WorldPosition, a1.WorldPosition = top, top + Vector3.new(0, spec.Height, 0)
		a0.Parent, a1.Parent = Workspace.Terrain, Workspace.Terrain
		local beam = Instance.new("Beam")
		beam.Name = "SkyBeam"
		beam.Attachment0, beam.Attachment1 = a0, a1
		beam.Texture = EffectsConfig.Texture("SoftGlow")
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.Color = ColorSequence.new(EffectsConfig.DarkAccent(slot.id).Main) -- (in the tower's accent)
		beam.Width0, beam.Width1 = spec.Width[1], spec.Width[2]
		beam.Transparency = NumberSequence.new(spec.Transparency[1], spec.Transparency[2])
		beam.LightEmission = spec.LightEmission
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Parent = a0
		slot.beam = { a0, a1 }
	elseif not on and slot.beam then
		for _, att in slot.beam do
			att:Destroy()
		end
		slot.beam = nil
	end
end

local function stationFor(slot)
	local buildings = slot.plot:FindFirstChild("Buildings")
	local inst = buildings and buildings:FindFirstChild(slot.id)
	local station = inst and stations[inst]
	return if station and station.real and inst:GetAttribute("Look") == slot.look then station else nil
end

local function reduced(): boolean
	return player:GetAttribute("ReducedEffects") == true
end

local function updateSlot(slot)
	local mine = slot.plot:GetAttribute("Owner") == player.UserId
	local station = stationFor(slot)
	local far = false
	if slot.template and not mine then
		local distance = (slot.pivot.Position - Workspace.CurrentCamera.CFrame.Position).Magnitude
		far = station == nil or EffectsRules.ShowFar(mine, distance, slot.farModel ~= nil, reduced())
	end
	if far and not slot.farModel then
		local copy = slot.template:Clone()
		copy:PivotTo(slot.pivot) -- (the template's pivot is the pad centre, like the station's)
		if slot.faded then -- (shrunk, its glow plain, like PlotService's faded station)
			if BuildingConfig.FadedScaleOf(slot.id) ~= 1 then
				copy:ScaleTo(BuildingConfig.FadedScaleOf(slot.id))
			end
			for _, part in copy:GetDescendants() do
				if part:IsA("BasePart") and part.Material == Enum.Material.Neon then
					part.Material = Enum.Material.SmoothPlastic
				elseif part:IsA("SurfaceAppearance") then
					part:Destroy() -- (a dark tower's glow)
				end
			end
		end
		copy.Name = slot.id .. "_" .. slot.plot.Name
		copy.Parent = farFolder
		slot.farModel = copy
	elseif not far and slot.farModel then
		slot.farModel:Destroy()
		slot.farModel = nil
	end
	if station then
		hideStation(station, far)
	end
	setSkyBeam(slot, slot.dark and not slot.faded and stormHere(slot.plot, slot.id))
end

local function dropSlot(slot)
	if slot.farModel then
		slot.farModel:Destroy()
		slot.farModel = nil
	end
	setSkyBeam(slot, false)
end

local function refreshSlot(plot: Model, id: string)
	local look, pivot = plot:GetAttribute("Look_" .. id), plot:GetAttribute("Pivot_" .. id)
	local list = slots[plot]
	if not list then
		list = {}
		slots[plot] = list
	end
	local slot = list[id]
	if typeof(look) ~= "string" or typeof(pivot) ~= "CFrame" then
		if slot then
			dropSlot(slot)
			list[id] = nil
		end
		return
	end
	if slot and slot.look == look and slot.pivot == pivot then
		return
	end
	if slot then
		dropSlot(slot)
	end
	local tier, faded, fenced = parseLook(look)
	slot = {
		plot = plot, id = id, look = look, pivot = pivot, tier = tier, faded = faded,
		template = farTemplateFor(id, tier, fenced), dark = tier >= 5 and BuildingConfig.DarkTowers[id] == true and not fenced,
	}
	list[id] = slot
	updateSlot(slot)
end

local function watchPlotSlots(plot: Model)
	plot.AttributeChanged:Connect(function(name)
		local id = string.match(name, "^Look_(.+)$") or string.match(name, "^Pivot_(.+)$")
		if id then
			refreshSlot(plot, id)
		elseif name == "Owner" then
			for _, slot in slots[plot] or {} do
				updateSlot(slot)
			end
		end
	end)
	for name in plot:GetAttributes() do
		local id = string.match(name, "^Look_(.+)$")
		if id then
			refreshSlot(plot, id)
		end
	end
end

local function slotOf(station)
	local list = slots[station.plot]
	return list and list[station.id]
end

local function watchStation(inst: Instance, plot: Model)
	if stations[inst] then
		return
	end
	local real = inst:IsA("Model")
	local part = if real then (inst :: Model).PrimaryPart or inst:WaitForChild("Root", 5) else inst
	if not part then
		return
	end
	local station = { inst = inst, part = part, real = real, id = inst.Name, plot = plot, nextHit = os.clock() + math.random() }
	stations[inst] = station
	clear(station)
	local function rebuild()
		if inst.Parent then
			build(station)
			BuildingAttacks.Attach(station)
		end
	end
	inst:GetAttributeChangedSignal("Owned"):Connect(function()
		if EffectsRules.TierFor(inst:GetAttribute("Owned") or 0) ~= station.tier then
			rebuild()
		end
	end)
	inst:GetAttributeChangedSignal("Detail"):Connect(rebuild)
	inst.AncestryChanged:Connect(function()
		if not inst.Parent then
			stations[inst] = nil
			clear(station)
			local slot = slotOf(station)
			if slot then
				updateSlot(slot) -- (streamed out: its far version, if it has one)
			end
		end
	end)
	rebuild()
	local slot = slotOf(station)
	if slot then
		updateSlot(slot) -- (streamed in: the station, or its far version while far)
	end
end

local function watchPlot(plot: Model)
	watchPlotSlots(plot)
	local buildings = plot:WaitForChild("Buildings", 10)
	if not buildings then
		return
	end
	buildings.ChildAdded:Connect(function(child)
		if child:IsA("BasePart") or child:IsA("Model") then
			task.spawn(watchStation, child, plot)
		end
	end)
	for _, child in buildings:GetChildren() do
		if child:IsA("BasePart") or child:IsA("Model") then
			task.spawn(watchStation, child, plot)
		end
	end
end

local plots = Workspace:WaitForChild("Plots")
plots.ChildAdded:Connect(watchPlot)
for _, plot in plots:GetChildren() do
	task.spawn(watchPlot, plot)
end
-- the plaza's showcase dark tower (PlazaService, MapConfig.Showcase): published like a plot's station, owned by nobody
local function watchShowcase(child: Instance)
	if child.Name == "Showcase" and child:IsA("Model") then
		task.spawn(watchPlot, child)
	end
end
Workspace.ChildAdded:Connect(watchShowcase)
for _, child in Workspace:GetChildren() do
	watchShowcase(child)
end

-- The rules: every CheckSeconds, each station's ambient rate from where it is and whose plot it's on, and each
-- tower slot's far version.
-- a station's hit bursts as its attack leaves it (within the global cap); the aura flares as it lands (station.hitAt)
local function hitBurst(station, mine: boolean)
	local now = os.clock()
	if station.hitsOn and #station.hits > 0 and hitBucket:Take(now) then
		for _, emitter in station.hits do
			emitter:Emit(math.max(1, math.floor((emitter:GetAttribute("Burst") or 1) * (if mine then 1 else RULES.OtherPlotRate))))
		end
		station.inst:SetAttribute("HitsShown", (station.inst:GetAttribute("HitsShown") or 0) + 1)
	end
end
BuildingAttacks.OnLaunch(hitBurst)

local checkAt = 0
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local here = if root then root.Position else Workspace.CurrentCamera.CFrame.Position
	local recheck = now >= checkAt
	local attacksOn = BuildingAttacks.Enabled()
	if recheck then
		checkAt = now + RULES.CheckSeconds
		for _, list in slots do
			for _, slot in list do
				updateSlot(slot)
			end
		end
	end
	-- each plot's particles alive at once within the budget: its rates turned down together (EffectsRules.BudgetScale)
	local budget = {}
	if recheck then
		local totals = {}
		for _, station in stations do
			if station.folder then
				local mine = station.plot:GetAttribute("Owner") == player.UserId
				local faded = station.inst:GetAttribute("Faded") == true
				local distance = (station.part.Position - here).Magnitude
				local scale = if faded then 0 else EffectsRules.BuildingScale(mine, distance, reduced())
				station.scale = scale
				totals[station.plot] = (totals[station.plot] or 0) + station.live * scale
			end
		end
		for plot, total in totals do
			budget[plot] = EffectsRules.BudgetScale(total)
		end
	end
	for _, station in stations do
		local part = station.part
		if not station.folder then
			continue
		end
		local mine = station.plot:GetAttribute("Owner") == player.UserId
		if recheck and station.real then
			-- other plots' stations far away (or with reduced effects) without their upgrade parts (EffectsRules)
			local hide = not EffectsRules.ShowUpgrades(mine, (part.Position - here).Magnitude, reduced())
			if station.upgradesHidden ~= hide then
				station.upgradesHidden = hide
				local sets = station.inst:FindFirstChild("Upgrades")
				if sets then
					for _, item in sets:GetDescendants() do
						if item:IsA("BasePart") then
							item.LocalTransparencyModifier = if hide or station.hidden then 1 else 0
						end
					end
				end
			end
		end
		if recheck then
			local distance = (part.Position - here).Magnitude
			local faded = station.inst:GetAttribute("Faded") == true
			station.faded = faded
			-- (scale: from the budget pass above; a dark tower with reduced effects: no particles at all; its glow, ring,
			-- light and sky beam stay)
			local scale = station.scale or 0
			if not station.lightBorrowed then -- (the turret's fire has it for now: BuildingAttacks gives it back)
				for _, light in station.lights do
					light.Enabled = not faded
				end
			end
			-- the aura's glow: at any distance and with reduced effects; a faded station keeps it at Aura.Faded's strength,
			-- still and without its shell. It breathes and flares only where you'd see it move (your own plot, or another
			-- within OtherPlotDistance), and never faded.
			station.animate = not faded and (mine or distance <= RULES.OtherPlotDistance)
			if faded ~= station.glowFaded then
				station.glowFaded = faded
				station.glowShift = nil
				for _, piece in station.glow do
					local t = if not faded then piece.base
						elseif piece.shell and not EffectsConfig.Aura.Faded.Shell then 1
						else EffectsRules.FadedTransparency(piece.base)
					if piece.beam then
						piece.inst.Transparency = NumberSequence.new(t, 1)
					else
						piece.inst.Transparency = t
					end
				end
			end
			station.hitsOn = EffectsRules.HitsAllowed(mine, distance, reduced())
			local rate = scale * (budget[station.plot] or 1)
			for _, emitter in station.emitters do
				emitter.Rate = (emitter:GetAttribute("BaseRate") or 0) * rate
				emitter.Enabled = rate > 0
			end
			station.emitting = rate > 0
			for _, beam in station.beams do
				beam.Enabled = scale > 0
			end
			station.folder:SetAttribute("Scale", scale)
			station.storm = station.dark ~= nil and stormHere(station.plot, station.id) -- (lightning: the plot's tallest tower)
		end
		-- orbiting emitters turn slowly round their centre, only while they emit: an orbit point carries nothing else, and
		-- moving the 1,000+ of a busy server's far plots every frame cost about 2.5 ms (2026-12-11, MicroProfiler)
		if station.emitting then
			for _, orbit in station.orbits do
				orbit.angle += dt * 0.6
				orbit.att.CFrame = orbit.base.CFrame * CFrame.new(math.cos(orbit.angle) * orbit.radius, orbit.lift, math.sin(orbit.angle) * orbit.radius)
			end
		end
		-- the aura's glow breathes (from Aura.Pulse.From) and flares on each hit (Aura.HitPulse)
		local aura = station.aura
		if aura and station.animate and #station.glow > 0 then
			local spec = aura.Spec
			local breathe = if aura.Tier >= spec.Pulse.From then spec.Pulse.Depth * (0.5 + 0.5 * math.sin(now * 2 * math.pi / spec.Pulse.Seconds)) else 0
			local since = if FLARE_SWITCH and Workspace:GetAttribute("StudioAuraFlare") == true then 0 else now - (station.hitAt or -100)
			local flare = if since < spec.HitPulse.Seconds then spec.HitPulse.Depth * (1 - since / spec.HitPulse.Seconds) ^ 2 else 0
			local shift = breathe - flare
			if shift ~= station.glowShift then
				station.glowShift = shift
				for _, piece in station.glow do
					local t = math.clamp(piece.base + shift, 0, 0.97)
					if piece.beam then
						piece.inst.Transparency = NumberSequence.new(t, 1)
					else
						piece.inst.Transparency = t
					end
				end
			end
		end
		-- pulsing lights (and a flash on each hit), where you'd see them move, like the glow (station.animate); elsewhere
		-- held at the pulse's middle. (A light the turret's fire has borrowed, the building's one light, is its own until
		-- it gives it back: BuildingAttacks.)
		if station.lightBorrowed then
			station.lightsStill = false
		elseif station.animate then
			station.lightsStill = false
			local flash = if now - (station.hitAt or -100) < 0.3 then 1.6 else 1
			for _, item in station.pulses do
				item.light.Brightness = item.base * (0.6 + 0.4 * math.sin(now * 2 * math.pi / item.seconds)) * flash
			end
		elseif not station.lightsStill then
			station.lightsStill = true
			for _, item in station.pulses do
				item.light.Brightness = item.base * 0.6
			end
		end
		-- a dark tower's lightning (the plot's tallest only: DarkTower.TallestOnly), shards and cracks, while it shows in
		-- full (not far, not faded)
		if station.dark and not station.hidden and not station.faded then
			DarkTowers.Step(station.dark, dt, now, reduced() or not station.storm)
		end
		-- without the attacks (StudioNoBuildingAttacks): hit bursts at the building's pace, within the global cap
		if not attacksOn and station.hitsOn and #station.hits > 0 and now >= station.nextHit then
			station.nextHit = now + EffectsRules.HitInterval(station.owned)
			if hitBucket:Take(now) then
				for _, emitter in station.hits do
					emitter:Emit(math.max(1, math.floor((emitter:GetAttribute("Burst") or 1) * (if mine then 1 else RULES.OtherPlotRate))))
				end
				station.inst:SetAttribute("HitsShown", (station.inst:GetAttribute("HitsShown") or 0) + 1)
				station.hitAt = now -- (the aura flares)
			end
		end
	end
	-- the attacks: each station's on its own rhythm, flying to the block
	local ok, err = pcall(BuildingAttacks.Step, dt)
	if not ok then
		warn("[Attacks] " .. tostring(err))
	end
end)
