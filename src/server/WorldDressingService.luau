--[[
WorldDressingService: the world's dressing (WorldDressingConfig; docs/GAME_DESIGN.md, "World dressing"). Server only.
 - Start() builds Workspace.WorldDressing (a Folder) with each builder in WorldDressing/ (each its own model: they
   stream by distance, the far ones are Persistent) and starts the ones that keep working (the wandering pets'
   publishing, the Hall of Fame): in a thread of its own, after publishing the small stand-in shapes
   (MeshModels.PublishShapes: WorldShapes' cheap mounds and discs).
 - The seasonal set (WorldDressingConfig.Seasonal): its props show while the set is On and its event is on
   (EventService). SeasonalShown() says whether they do now; OnSeasonalChanged(callback) calls callback(shown) when that
   changes (DecorService builds or takes down the Christmas props with it). The result is published as the Workspace
   attribute SeasonalSet for the clients. SetSeasonal(on | nil) overrides the config for this server only (the debug
   menu, Studio); nil follows the config again.
 - Built() lists what each builder made (the debug menu's "World: print what the dressing built"); Builder(name) is
   a builder's module.
]]
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local EventService = require(script.Parent.EventService)

local WorldDressingService = {}

local SEASONAL = WorldDressingConfig.Seasonal
local override: boolean? = nil
local shownNow: boolean? = nil
local listeners = {}
local root: Folder? = nil
local builders = {} -- { { Name, Module } }, in order

function WorldDressingService.SeasonalShown(): boolean
	local on = if override ~= nil then override else SEASONAL.On
	return on == true and EventService.IsOn(SEASONAL.Event)
end

function WorldDressingService.OnSeasonalChanged(callback)
	table.insert(listeners, callback)
end

local function publishSeasonal()
	local shown = WorldDressingService.SeasonalShown()
	Workspace:SetAttribute("SeasonalSet", shown)
	if shown ~= shownNow then
		shownNow = shown
		for _, callback in listeners do
			task.spawn(callback, shown)
		end
	end
end

function WorldDressingService.SetSeasonal(on: boolean?)
	override = on
	publishSeasonal()
end

function WorldDressingService.Seasonal(): (boolean, boolean?)
	return WorldDressingService.SeasonalShown(), override
end

-- Each builder: Start(root) once (and Stop? if it can be taken down). Added in the order they were made.
local function register(name: string)
	local folder = script.Parent:FindFirstChild("WorldDressing")
	local module = folder and folder:FindFirstChild(name)
	if module then
		table.insert(builders, { Name = name, Module = require(module) })
	end
end

function WorldDressingService.Built(): { string }
	local lines = {}
	if root then
		for _, child in root:GetChildren() do
			local parts = 0
			for _, d in child:GetDescendants() do
				if d:IsA("BasePart") then
					parts += 1
				end
			end
			table.insert(lines, `{child.Name}: {parts} parts`)
		end
	end
	table.sort(lines)
	return lines
end

function WorldDressingService.Root(): Folder?
	return root
end

-- A builder's module by name (the debug menu: PlotPets.ListFor, HallOfFame.Shown), once started.
function WorldDressingService.Builder(name: string)
	for _, builder in builders do
		if builder.Name == name then
			return builder.Module
		end
	end
	return nil
end

function WorldDressingService.Start()
	local folder = Instance.new("Folder")
	folder.Name = "WorldDressing"
	folder.Parent = Workspace
	root = folder
	for _, name in { "PlotPets", "HallOfFame", "Horizon", "Pads", "Ground", "Scenes", "Pond", "Skyline" } do
		register(name)
	end
	-- (in a thread of its own: the small stand-in shapes load first, WorldDressing/MeshModels, and the services
	-- started after this one needn't wait for them)
	task.spawn(function()
		local meshes = script.Parent:FindFirstChild("WorldDressing")
		meshes = meshes and meshes:FindFirstChild("MeshModels")
		if meshes then
			local ok, err = pcall(function()
				return require(meshes).PublishShapes()
			end)
			if not ok or not err then
				warn(`[World] the stand-in shapes didn't load (Roblox's ball and cylinder instead): {err}`)
			end
		end
		for _, builder in builders do
			local ok, err = pcall(builder.Module.Start, folder)
			if not ok then
				warn(`[World] {builder.Name} failed to build: {err}`)
			end
		end
	end)
	EventService.OnChanged(function(eventId)
		if eventId == SEASONAL.Event then
			publishSeasonal()
		end
	end)
	publishSeasonal()
end

return WorldDressingService
