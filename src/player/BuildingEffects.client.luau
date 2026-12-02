-- BuildingEffects: every building's particles, beams and lights (docs/GAME_DESIGN.md, "Effects and auras"),
-- client only, from EffectsConfig on the stations' named attachment points (BuildingModels).
--
-- A station is PlotService's clone of the real model (a Model named by building id, with Owned, Detail and
-- Faded attributes, its named attachment points on its PrimaryPart "Root"), or, while a template is
-- missing, a greybox stand-in Part: then the attachment points are mapped from the model's size onto the
-- stand-in's box. A faded station (a higher building is owned) loses its ambient effects and lights.
--
-- Performance rules (EffectsRules): your own plot shows everything; another plot shows ambient effects at
-- half rate within 60 studs and none beyond (lights stay); at most 2 lights per building; hit bursts are
-- capped per second across all buildings; the reduced-effects setting turns hit effects off and halves
-- the ambient particles. "Orbit" emitters ride a slowly turning ring of attachments.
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
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local BuildingModels = require(ReplicatedStorage.BuildingModels)
local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local EffectsRules = require(ReplicatedStorage.EffectsRules)
local DarkTowers = require(script.Parent:WaitForChild("DarkTowers"))

local player = Players.LocalPlayer
local RULES = EffectsConfig.Rules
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
	station.emitters, station.hits, station.lights, station.beams, station.orbits, station.ring = {}, {}, {}, {}, {}, {}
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
	local set = EffectsConfig.For(id, tier, detail >= 10)
	-- the real stations grew to their tier heights (BuildingModels' Grow); their effects grow with them
	local k = if station.real then (model.Grow or 1) * inst:GetScale() else 1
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
			local radius = (if spec.Radii then spec.Radii[index] else spec.R or 2) * scale
			local lift = (if spec.Lifts then spec.Lifts[index] else 0) * scale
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
	-- a Legendary's ground ring: Neon segments on a circle round the Aura point, on the pad
	local ringSet = set.Ring
	local centre = ringSet and point(ringSet.Spec.Attachment)
	if ringSet and centre then
		local spec = ringSet.Spec
		local building = BuildingConfig.Get(id)
		local scale = if station.real then inst:GetScale() else 1
		local radius = building.Pad.Size * spec.PadShare * scale
		-- on the plinth, at the Aura point (the stand-in: on its base)
		local ground = if station.real
			then CFrame.new(centre.Position + Vector3.new(0, spec.Lift * scale, 0))
			else CFrame.new(0, -part.Size.Y / 2 + spec.Lift, 0)
		local length = 2 * radius * math.sin(math.pi / spec.Segments) + 0.05
		for k = 1, spec.Segments do
			local a = (k - 0.5) / spec.Segments * math.pi * 2
			local at = Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
			local segment = Instance.new("Part")
			segment.Name = "LegendRing"
			segment.Anchored = true
			segment.CanCollide, segment.CanQuery, segment.CanTouch = false, false, false
			segment.CastShadow = false
			segment.Material = Enum.Material.Neon
			segment.Color = ringSet.Color
			segment.Size = Vector3.new(spec.Width * scale, spec.Height * scale, length)
			segment.CFrame = part.CFrame * ground * CFrame.lookAt(at, at + Vector3.new(-math.sin(a), 0, math.cos(a)))
			segment.Parent = folder
			table.insert(station.ring, segment)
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
		if item:IsA("BasePart") then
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
	local height = (model and model.Height or 10) * (if slot.faded then BuildingConfig.FadedScale else 1)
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
			copy:ScaleTo(BuildingConfig.FadedScale)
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

-- The rules: every CheckSeconds, each station's ambient rate from where it is and whose plot it's on, and each
-- tower slot's far version.
local checkAt = 0
RunService.Heartbeat:Connect(function(dt)
	local now = os.clock()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local here = if root then root.Position else Workspace.CurrentCamera.CFrame.Position
	local recheck = now >= checkAt
	if recheck then
		checkAt = now + RULES.CheckSeconds
		for _, list in slots do
			for _, slot in list do
				updateSlot(slot)
			end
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
			-- (a dark tower with reduced effects: no particles at all; its glow, ring, light and sky beam stay)
			local scale = if faded or (station.dark and reduced()) then 0 else EffectsRules.AmbientScale(mine, distance, reduced())
			station.scale = scale
			for _, light in station.lights do
				light.Enabled = not faded
			end
			for _, segment in station.ring do
				segment.Transparency = if faded then 1 else 0 -- (at any distance, like the lights)
			end
			station.hitsOn = EffectsRules.HitsAllowed(mine, distance, reduced())
			for _, emitter in station.emitters do
				emitter.Rate = (emitter:GetAttribute("BaseRate") or 0) * scale
				emitter.Enabled = scale > 0
			end
			for _, beam in station.beams do
				beam.Enabled = scale > 0
			end
			station.folder:SetAttribute("Scale", scale)
			station.storm = station.dark ~= nil and stormHere(station.plot, station.id) -- (lightning: the plot's tallest tower)
		end
		-- orbiting emitters turn slowly round their centre
		for _, orbit in station.orbits do
			orbit.angle += dt * 0.6
			orbit.att.CFrame = orbit.base.CFrame * CFrame.new(math.cos(orbit.angle) * orbit.radius, orbit.lift, math.sin(orbit.angle) * orbit.radius)
		end
		-- pulsing lights
		for _, light in station.lights do
			local pulse = light:GetAttribute("Pulse")
			if pulse and pulse > 0 then
				light.Brightness = light:GetAttribute("BaseBrightness") * (0.6 + 0.4 * math.sin(now * 2 * math.pi / pulse))
			end
		end
		-- a dark tower's lightning (the plot's tallest only: DarkTower.TallestOnly), shards and cracks, while it shows in
		-- full (not far, not faded)
		if station.dark and not station.hidden and not station.faded then
			DarkTowers.Step(station.dark, dt, now, reduced() or not station.storm)
		end
		-- hit bursts, at the building's pace, within the global cap
		if station.hitsOn and #station.hits > 0 and now >= station.nextHit then
			station.nextHit = now + EffectsRules.HitInterval(station.owned)
			if hitBucket:Take(now) then
				for _, emitter in station.hits do
					emitter:Emit(math.max(1, math.floor((emitter:GetAttribute("Burst") or 1) * (if mine then 1 else RULES.OtherPlotRate))))
				end
				station.inst:SetAttribute("HitsShown", (station.inst:GetAttribute("HitsShown") or 0) + 1)
			end
		end
	end
end)
