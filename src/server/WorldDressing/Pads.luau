--[[
Pads (server, WorldDressingService): the build pads' ghosts need each building's first look on the clients. Copies
ServerStorage.BuildingTemplates.<Id>.T1 (tools/studio/build_templates.luau) to ReplicatedStorage.PadGhosts.<Id>,
without its upgrade sets, scripts or lights. PadDressing.client does the rest (outlines, ghosts, drifts and lanterns).
A missing template: no ghost for that building (a warning once).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local BuildingConfig = require(ReplicatedStorage.BuildingConfig)

local Pads = {}

local DROP = { Script = true, LocalScript = true, PointLight = true, SpotLight = true, SurfaceLight = true, Sound = true,
	ParticleEmitter = true, Beam = true, Trail = true, BillboardGui = true, SurfaceGui = true }

function Pads.Start()
	if ReplicatedStorage:FindFirstChild("PadGhosts") then
		return
	end
	local templates = ServerStorage:FindFirstChild("BuildingTemplates")
	local ghosts = Instance.new("Folder")
	ghosts.Name = "PadGhosts"
	for _, building in BuildingConfig.Buildings do
		local source = templates and templates:FindFirstChild(building.Id)
		source = source and source:FindFirstChild("T1")
		if not (source and source:IsA("Model")) then
			warn(`[World] no BuildingTemplates.{building.Id}.T1: its empty pads show no ghost`)
			continue
		end
		local copy = source:Clone()
		copy.Name = building.Id
		local upgrades = copy:FindFirstChild("Upgrades")
		if upgrades then
			upgrades:Destroy()
		end
		for _, d in copy:GetDescendants() do
			if DROP[d.ClassName] then
				d:Destroy()
			end
		end
		copy.Parent = ghosts
	end
	ghosts.Parent = ReplicatedStorage
end

return Pads
