--[[
DarkTowers (client): what moves on a dark-energy Legendary tower (BuildingConfig.DarkTowers; docs/GAME_DESIGN.md,
"Effects and auras"), on top of the particles and light BuildingEffects puts on its attachments
(EffectsConfig.DarkTower):
  - crackling purple lightning round its top: a few Beams between attachments on its Root, re-placed in a jagged
    line from the storm down the tower at each strike and shown for a flash (Lightning);
  - the rock shards orbiting it: its ...Shards meshes turn round the tower's axis (Spin);
  - its glowing cracks pulse: its ...Crack...Glow meshes' Transparency swings slowly (Pulse; they glow through an
    emissive SurfaceAppearance, build_templates' styleDarkTower);
  - the Eclipse Tower's corona: a camera-facing glow behind its black sphere (EffectsConfig.DarkTower.Coronas), so it
    is a black disc rimmed with fire from every side.
Display only, your copy of the station. BuildingEffects calls Step only for a tower in full detail (not far), and
with reduced effects there is no lightning (the glow, the turning shards and the pulse stay).

  DarkTowers.Attach(station, storm: Attachment?, k, masterwork) -> state   (station: BuildingEffects' record)
  DarkTowers.Step(state, dt, now, reduced)
  DarkTowers.Rest(state)      (the storm off while the tower is drawn as its far version)
  DarkTowers.Detach(state)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local IceLooks = require(ReplicatedStorage.IceLooks)

local DarkTowers = {}
local DARK = EffectsConfig.DarkTower

function DarkTowers.Attach(station, storm: Attachment?, k: number, masterwork: boolean)
	local inst, root = station.inst :: Model, station.part :: BasePart
	local state = { inst = inst, root = root, k = k, masterwork = masterwork, spin = {}, pulse = {}, points = {}, bolts = {}, angle = 0 }
	local pivot = inst:GetPivot() -- (the shards' places are kept relative to it)
	for _, part in inst:GetDescendants() do
		if part:IsA("BasePart") and part ~= root then
			if string.find(part.Name, DARK.Spin.Match, 1, true) then
				table.insert(state.spin, { part = part, rel = pivot:ToObjectSpace(part.CFrame) })
			elseif string.sub(part.Name, -4) == "Glow" and part:FindFirstChildOfClass("SurfaceAppearance")
				and string.find(part.Name, DARK.Pulse.Match, 1, true) then -- (a glowing crack: not on a faded tower)
				table.insert(state.pulse, { part = part, base = part.Transparency, phase = math.random() * math.pi * 2 })
			end
		end
	end
	-- the lightning: Segments + 1 points on the Root, a Beam between each pair (hidden between strikes)
	local spec = DARK.Lightning
	if storm then
		state.storm = storm
		for index = 1, spec.Segments + 1 do
			local att = Instance.new("Attachment")
			att.Name = "Bolt" .. index
			att.Parent = root
			state.points[index] = att
		end
		for index = 1, spec.Segments do
			local beam = Instance.new("Beam")
			beam.Name = "Lightning"
			beam.Attachment0, beam.Attachment1 = state.points[index], state.points[index + 1]
			beam.Color = ColorSequence.new(spec.Color)
			beam.LightEmission = 1
			beam.FaceCamera = true
			beam.Width0, beam.Width1 = spec.Width * k, spec.Width * k * 0.7
			beam.Segments = 1
			beam.Enabled = false
			beam.Parent = root
			state.bolts[index] = beam
		end
	end
	-- the corona: square glows facing the camera, through the black sphere's centre (the sphere hides their middle);
	-- a faded tower has none
	local corona = DARK.Coronas[station.id]
	local crown = corona and root:FindFirstChild(corona.Attachment)
	if crown and not inst:GetAttribute("Faded") then
		state.corona = {}
		for index, layer in corona.Layers do
			local half = Vector3.new(0, layer.Size * k / 2, 0)
			local low, high = Instance.new("Attachment"), Instance.new("Attachment")
			low.Name, high.Name = "CoronaLow" .. index, "CoronaHigh" .. index
			low.Position, high.Position = crown.Position - half, crown.Position + half
			low.Parent, high.Parent = root, root
			local beam = Instance.new("Beam")
			beam.Name = "Corona" .. index
			beam.Attachment0, beam.Attachment1 = low, high
			beam.Texture = if layer.From == "IceLooks" then IceLooks.Textures[layer.Texture] else EffectsConfig.Texture(layer.Texture)
			beam.TextureMode = Enum.TextureMode.Stretch
			beam.TextureLength = 1
			beam.Color = ColorSequence.new(layer.Color)
			beam.Width0, beam.Width1 = layer.Size * k, layer.Size * k
			beam.Brightness = layer.Brightness
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.Transparency = NumberSequence.new(layer.Transparency)
			beam.FaceCamera = true
			beam.Segments = 1
			beam.Parent = root
			table.insert(state.corona, low)
			table.insert(state.corona, high)
			table.insert(state.corona, beam)
		end
	end
	state.nextStrike = os.clock() + math.random() * 2
	return state
end

-- A new jagged bolt: from a point in the storm round the top, down and in toward the tower.
local function placeBolt(state)
	local spec = DARK.Lightning
	local centre = state.root.CFrame:PointToObjectSpace(state.storm.WorldPosition)
	local a = math.random() * math.pi * 2
	local r = spec.Radius * state.k
	local start = centre + Vector3.new(math.cos(a) * r, (math.random() - 0.3) * 2 * state.k, math.sin(a) * r)
	local finish = centre + Vector3.new(math.cos(a + 0.6) * r * 0.25, -spec.Drop * state.k * (0.6 + math.random() * 0.6), math.sin(a + 0.6) * r * 0.25)
	local count = #state.points
	for index, att in state.points do
		local t = (index - 1) / (count - 1)
		local p = start:Lerp(finish, t)
		if index > 1 and index < count then
			p += Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.6 * state.k
		end
		att.Position = p
	end
end

function DarkTowers.Step(state, dt: number, now: number, reduced: boolean)
	-- the shards turn round the tower (round where it stands now: the tier-5 moment raises it out of the ground)
	if #state.spin > 0 then
		state.angle = (state.angle + dt * DARK.Spin.Speed) % (math.pi * 2)
		local turn = state.inst:GetPivot() * CFrame.Angles(0, state.angle, 0)
		for _, item in state.spin do
			if item.part.Parent then
				item.part.CFrame = turn * item.rel
			end
		end
	end
	-- the cracks pulse
	local pulse = DARK.Pulse
	for _, item in state.pulse do
		local wave = 0.5 + 0.5 * math.sin(now * math.pi * 2 / pulse.Seconds + item.phase)
		item.part.Transparency = item.base + pulse.Dim * wave
	end
	-- the lightning
	local spec = DARK.Lightning
	if #state.bolts == 0 then
		return
	end
	if reduced then
		if state.flashing then
			for _, beam in state.bolts do
				beam.Enabled = false
			end
			state.flashing = false
		end
		return
	end
	-- a strike: the bolt flashes; half the time it flickers once more after a short gap
	local function show(on: boolean)
		for _, beam in state.bolts do
			beam.Enabled = on
		end
		state.flashing = on
	end
	if state.flashing and now >= state.flashEnds then
		show(false)
		if state.flicker then
			state.flicker = false
			state.nextStrike = now + 0.06
			state.reuse = true
		else
			local every = if state.masterwork then spec.MasterworkEvery else spec.Every
			state.nextStrike = now + every[1] + math.random() * (every[2] - every[1])
		end
	elseif not state.flashing and now >= state.nextStrike then
		if not state.reuse then
			placeBolt(state)
			state.flicker = math.random() < 0.5
		end
		state.reuse = false
		show(true)
		state.flashEnds = now + spec.Flash
	end
end

-- Hides the storm (a far or reduced tower) and puts the shards and cracks back.
function DarkTowers.Rest(state)
	for _, beam in state.bolts do
		beam.Enabled = false
	end
	state.flashing = false
end

function DarkTowers.Detach(state)
	for _, beam in state.bolts do
		beam:Destroy()
	end
	for _, item in state.corona or {} do
		item:Destroy()
	end
	for _, att in state.points do
		att:Destroy()
	end
	local pivot = state.inst:GetPivot()
	for _, item in state.spin do
		if item.part.Parent then
			item.part.CFrame = pivot * item.rel
		end
	end
	for _, item in state.pulse do
		if item.part.Parent then
			item.part.Transparency = item.base
		end
	end
end

return DarkTowers
