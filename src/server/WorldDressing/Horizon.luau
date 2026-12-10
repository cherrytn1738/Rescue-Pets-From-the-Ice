--[[
Horizon (server, WorldDressingService): the teaser on the horizon (WorldDressingConfig.Horizon). A glacier cliff beyond
the hills, facing the plaza, with a creature nobody has met yet frozen inside it: a great horned serpent coiled behind
the cliff's face of clear ice slabs (dark shapes seen through the ice), one eye glowing faintly; a thin mist along its
foot hides the lower loops. Workspace.WorldDressing.Horizon, a Persistent model (seen from anywhere) of about sixty
plain parts and one mist emitter.
Nothing to touch: it is far beyond where anyone walks.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local WorldDressingRules = require(ReplicatedStorage.WorldDressingRules)
local WorldShapes = require(ReplicatedStorage.WorldShapes)

local Horizon = {}

local SETTINGS = WorldDressingConfig.Horizon

-- The serpent's body: points along its coil in the cliff's frame (x across, y up), and each segment's thickness.
local COIL = {
	{ -105, 22, 20 }, { -88, 40, 24 }, { -66, 52, 27 }, { -42, 56, 29 }, { -18, 50, 30 }, { 4, 40, 30 },
	{ 26, 36, 29 }, { 46, 44, 28 }, { 60, 62, 26 }, { 66, 84, 24 }, { 60, 104, 22 }, { 46, 118, 20 },
}

local function creature(cliff: Model, frame: CFrame)
	local shadow = SETTINGS.Shadow
	local depth = 14 -- behind the face
	for i = 1, #COIL - 1 do
		local a, b = COIL[i], COIL[i + 1]
		local from = Vector3.new(a[1], a[2], depth)
		local to = Vector3.new(b[1], b[2], depth)
		local middle = (from + to) / 2
		local length = (to - from).Magnitude
		local thick = (a[3] + b[3]) / 2 * 1.25
		-- a long squashed ball along each piece, well into the next: one smooth body, not beads
		local p = WorldShapes.Ellipsoid(cliff, "Body", Vector3.new(thick, thick * 0.9, length * 1.9 + thick * 0.3),
			frame * CFrame.lookAt(middle, to), shadow, Enum.Material.SmoothPlastic)
		p.CastShadow = false
		-- a fin on its back every other piece
		if i % 2 == 0 then
			local up = Vector3.new(-(to - from).Unit.Y, (to - from).Unit.X, 0)
			local fin = WorldShapes.Wedge(cliff, "Fin", Vector3.new(2, thick * 0.75, thick * 0.9),
				frame * CFrame.lookAt(middle + up * thick * 0.55, middle + up * thick * 2) * CFrame.Angles(math.rad(-90), 0, 0), shadow, Enum.Material.SmoothPlastic)
			fin.CastShadow = false
		end
	end
	-- the head, at the coil's top end, looking out over the plaza (toward the viewer, a little down)
	local last = COIL[#COIL]
	local headAt = Vector3.new(last[1] - 10, last[2] + 12, depth - 2)
	local head = frame * CFrame.new(headAt) * CFrame.Angles(math.rad(-12), math.rad(-25), 0)
	WorldShapes.Ellipsoid(cliff, "Head", Vector3.new(26, 20, 34), head, shadow, Enum.Material.SmoothPlastic).CastShadow = false
	WorldShapes.Ellipsoid(cliff, "Jaw", Vector3.new(20, 9, 26), head * CFrame.new(0, -8, -6), shadow, Enum.Material.SmoothPlastic).CastShadow = false
	for _, side in { -1, 1 } do
		-- swept-back horns
		local horn = WorldShapes.Wedge(cliff, "Horn", Vector3.new(4, 7, 34), head * CFrame.new(side * 9, 9, 12) * CFrame.Angles(math.rad(-28), math.rad(side * 14), 0), shadow, Enum.Material.SmoothPlastic)
		horn.CastShadow = false
		-- a front claw reaching down the ice
		local arm = WorldShapes.Part(cliff, "Claw", Vector3.new(7, 30, 7), frame * CFrame.new(side * 16 - 20, 30, depth) * CFrame.Angles(0, 0, math.rad(side * 18)), shadow, Enum.Material.SmoothPlastic)
		arm.CastShadow = false
	end
	-- one eye, glowing faintly through the ice (the near one)
	local eye = WorldShapes.Ball(cliff, "Eye", 3.2, head * CFrame.new(-8, 3, -13), SETTINGS.Eye, Enum.Material.Neon)
	eye.CastShadow = false
end

local function mist(cliff: Model, frame: CFrame)
	-- a thin, low mist along the foot: it hides the coil's lower loops, never the head (soft puffs only: a solid part's
	-- hard edges read as discs from far away)
	local settings = SETTINGS.Mist
	local holder = WorldShapes.Part(cliff, "Mist", Vector3.new(SETTINGS.Width * 1.15, 1, 36), frame * CFrame.new(0, 2, -22), settings.Color, Enum.Material.SmoothPlastic)
	holder.Transparency = 1
	holder.CastShadow = false
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Mist"
	emitter.Texture = EffectsConfig.Textures.SmokePuff or EffectsConfig.Placeholder
	emitter.Color = ColorSequence.new(settings.Color)
	emitter.Rate = settings.Rate
	emitter.Lifetime = NumberRange.new(settings.Life * 0.7, settings.Life)
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, settings.Size[1]), NumberSequenceKeypoint.new(1, settings.Size[2]) })
	local thin = settings.Transparency
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, thin), NumberSequenceKeypoint.new(0.7, thin + 0.06), NumberSequenceKeypoint.new(1, 1) })
	emitter.Speed = NumberRange.new(0.5, 1.5)
	emitter.SpreadAngle = Vector2.new(70, 8)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-3, 3)
	emitter.LightInfluence = 0.6
	emitter.Parent = holder
end

function Horizon.Build(root: Instance): Model
	local x, z = WorldDressingRules.PlazaPoint(SETTINGS.Degrees, SETTINGS.Radius)
	local ground = WorldShapes.GroundAt(x, z) - 8 -- (sunk a little into the hill)
	local position = Vector3.new(x, ground, z)
	-- the cliff's frame: its face toward the plaza's centre (LookVector, -Z), +Z behind the face
	local frame = CFrame.lookAt(position, Vector3.new(0, ground, 0))
	local cliff = Instance.new("Model")
	cliff.Name = "Horizon"
	cliff.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local w, h, d = SETTINGS.Width, SETTINGS.Height, SETTINGS.Depth
	local random = Random.new(11) -- (the same cliff every server)
	-- the glacier behind: a pale mass the creature shows dark against, its top broken into tilted blocks
	WorldShapes.Part(cliff, "Glacier", Vector3.new(w * 0.92, h * 0.86, d), frame * CFrame.new(0, h * 0.43, d / 2 + 24), SETTINGS.Rock, Enum.Material.Glacier)
	for i, block in { { -118, 0.62, 70 }, { -60, 0.95, 64 }, { 0, 1.04, 70 }, { 62, 0.9, 66 }, { 120, 0.58, 64 } } do
		local bh = h * block[2]
		WorldShapes.Part(cliff, "Mass" .. i, Vector3.new(block[3], bh, d * 0.9),
			frame * CFrame.new(block[1], bh / 2, d / 2 + 30) * CFrame.Angles(math.rad(random:NextNumber(-4, 4)), 0, math.rad(random:NextNumber(-5, 5))), SETTINGS.Rock, Enum.Material.Glacier)
		WorldShapes.Wedge(cliff, "MassSnow" .. i, Vector3.new(block[3] * 0.85, 8, d * 0.7),
			frame * CFrame.new(block[1], bh + 2, d / 2 + 30), WorldShapes.Snow, Enum.Material.Snow)
	end
	-- its ends step down into the hills: lower blocks, each tilted
	for i, step in { { -1, 170, 0.4, 48 }, { -1, 212, 0.2, 44 }, { 1, 168, 0.34, 46 }, { 1, 206, 0.18, 40 } } do
		local bh = h * step[3]
		local at = frame * CFrame.new(step[1] * step[2], bh / 2 - 2, d / 2 + 14) * CFrame.Angles(math.rad(random:NextNumber(-5, 5)), math.rad(random:NextNumber(-12, 12)), math.rad(step[1] * random:NextNumber(3, 9)))
		WorldShapes.Part(cliff, "Step" .. i, Vector3.new(step[4], bh, d * 0.8), at, SETTINGS.Rock, Enum.Material.Glacier)
		WorldShapes.Part(cliff, "StepSnow" .. i, Vector3.new(step[4] + 1, 3, d * 0.8 + 1), at * CFrame.new(0, bh / 2 + 1, 0), WorldShapes.Snow, Enum.Material.Snow)
	end
	creature(cliff, frame)
	-- the frosted face in front of it: tall slabs of clear ice of different heights, each leaning a little, so the
	-- cliff's edge is ragged and the creature shows through as a dark shape
	local slabs = SETTINGS.Slabs
	local across = w / slabs
	for i = 1, slabs do
		local sx = (i - (slabs + 1) / 2) * across
		local edge = math.abs(sx) / (w / 2) -- (lower towards the ends)
		local sh = h * (0.98 - edge * 0.3 + random:NextNumber(-0.07, 0.07))
		local slab = frame * CFrame.new(sx, sh / 2, random:NextNumber(-3, 3)) * CFrame.Angles(math.rad(random:NextNumber(-7, -3)), math.rad(random:NextNumber(-5, 5)), math.rad(random:NextNumber(-2.5, 2.5)))
		local panel = WorldShapes.Part(cliff, "Face", Vector3.new(across + 4, sh, 3), slab, SETTINGS.Face, Enum.Material.Ice)
		panel.Transparency = SETTINGS.FaceTransparency
		panel.CastShadow = false
		-- a slanted, shard-like top (a wedge turned to slope across the slab), every other one the other way
		local capH = 10 + (i * 7) % 12
		local cap = WorldShapes.Wedge(cliff, "FaceTop", Vector3.new(3, capH, across + 4),
			slab * CFrame.new(0, sh / 2 + capH / 2, 0) * CFrame.Angles(0, if i % 2 == 0 then math.pi / 2 else -math.pi / 2, 0), SETTINGS.Face, Enum.Material.Ice)
		cap.Transparency = SETTINGS.FaceTransparency
		cap.CastShadow = false
		-- an icicle or two hanging from its top
		for k = 1, 1 + i % 2 do
			WorldShapes.Wedge(cliff, "Icicle", Vector3.new(3.5, 10 + ((i + k) % 3) * 6, 3.5),
				slab * CFrame.new((k - 1.5) * across * 0.5, sh / 2 - 7 - ((i + k) % 3) * 3, -2) * CFrame.Angles(math.rad(180), 0, 0), SETTINGS.Face, Enum.Material.Ice)
		end
	end
	mist(cliff, frame)
	cliff.Parent = root
	return cliff
end

function Horizon.Start(root: Folder)
	Horizon.Build(root)
end

return Horizon
