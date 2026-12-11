--[[
Horizon (server, WorldDressingService): the teaser on the horizon (WorldDressingConfig.Horizon). A smooth, rounded
glacier wall beyond the hills, facing the plaza, with a creature nobody has met yet frozen inside it: a giant horned
serpent coiled behind the glacier's clear ice, its head and glowing eyes turned toward the plaza (the GlacierTeaser
mesh: WorldDressing/MeshModels, tools/blender/horizon_ice.py); a thin mist along its foot. Workspace.WorldDressing.
Horizon, a Persistent model (seen from anywhere) of four meshes and one mist emitter. It loads in its own thread (the
asset's first load yields). Nothing to touch: it is far beyond where anyone walks.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local WorldDressingRules = require(ReplicatedStorage.WorldDressingRules)
local WorldShapes = require(ReplicatedStorage.WorldShapes)
local MeshModels = require(script.Parent.MeshModels)

local Horizon = {}

local SETTINGS = WorldDressingConfig.Horizon

local function mist(cliff: Model, frame: CFrame)
	-- a thin, low mist along the foot: it softens where the glacier meets the hill, never the creature's head (soft
	-- puffs only: a solid part's hard edges read as discs from far away)
	local settings = SETTINGS.Mist
	local holder = WorldShapes.Part(cliff, "Mist", Vector3.new(SETTINGS.Width * 1.15, 1, 36), frame * CFrame.new(0, 2, -40), settings.Color, Enum.Material.SmoothPlastic)
	holder.Transparency = 1
	holder.CastShadow = false
	holder.CanCollide, holder.CanQuery, holder.CanTouch = false, false, false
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

-- Where it stands: its plaza point on the hill, sunk a little, its front toward the plaza's centre.
function Horizon.FrameOf(): CFrame
	local x, z = WorldDressingRules.PlazaPoint(SETTINGS.Degrees, SETTINGS.Radius)
	local ground = WorldShapes.GroundAt(x, z) - SETTINGS.Sink
	return CFrame.lookAt(Vector3.new(x, ground, z), Vector3.new(0, ground, 0))
end

function Horizon.Build(root: Instance): Model?
	local glacier = MeshModels.Load("GlacierTeaser")
	if not glacier then
		return nil
	end
	local frame = Horizon.FrameOf()
	glacier.Name = "Horizon"
	glacier.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	glacier:PivotTo(frame)
	mist(glacier, frame)
	glacier.Parent = root
	return glacier
end

function Horizon.Start(root: Folder)
	task.spawn(Horizon.Build, root)
end

return Horizon
