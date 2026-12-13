--[[
busy_server_perf.luau (a solo Play's CLIENT, from MCP or the command bar): how heavy a busy server is to draw. Set the
scene first (see below), then run it with VIEWS set to "Plaza" or "Plots". From fixed views it measures the triangles and
draw calls drawn (SceneAnalysisService, shadows and UI left out), the average frame time over SECONDS (vsync caps
Studio at 60 fps) and the render times behind it (Stats.RenderCPUFrameTime, RenderGPUFrameTime, read in seconds and reported in ms: the cost under the cap),
the client's memory by tag (graphics, meshes, textures, instances) and the instance count. Other plots' Legendary stations
beyond EffectsConfig.Rules.FarDistance draw as their far versions (BuildingEffects), as in play.

The scene for a busy server, phone-sized (Part 6 of the 2026-11-30 overnight run):
  - Studio's Device Simulator on a phone (e.g. a custom "Phone 844x390", landscape), Fit to Window, before Play;
  - debug: SetRebirths 10, give and equip the four giants and three smaller pets, the Christmas event on, SetDayLook
    Night, ChristmasPresentBlock on yourself, SpawnComet, FillDummyPlots;
  - the client's Workspace attribute StudioCrowd = 7 (seven stand-in players with your pets: PetFollow) and
    StudioCrowdAt = "Plaza" for the plaza views, "Plots" for the plot views;
  - Settings' reduced effects on or off.
Returns JSON: { Reduced, Crowd, Pets, Views = { { Name, Triangles, Drawcalls, FrameMs, RenderCpuMs, RenderGpuMs,
MemoryMb, GraphicsMb, Instances } } }. Puts the camera back after.
]]
local VIEWS_WANTED = "%VIEWS%" -- "Plaza" or "Plots"
local SECONDS = 3
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SceneAnalysisService = game:GetService("SceneAnalysisService")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")
local MapConfig = require(game:GetService("ReplicatedStorage").MapConfig)

local me = Players.LocalPlayer
local index = me:GetAttribute("PlotIndex") or 1
local tap = MapConfig.PlotPoint(index, MapConfig.TapSpot.X, MapConfig.TapSpot.Z, 4)
local VIEWS = {
	Plaza = {
		-- (standing among the crowd by the spawn, looking at the tree; then the whole plaza from its rim)
		{ "plaza_crowd", Vector3.new(0, 4, 40), Vector3.new(-8, 12, 46), Vector3.new(0, 6, 0) },
		{ "plaza_from_rim", Vector3.new(-30, 4, 52), Vector3.new(-56, 22, 74), Vector3.new(0, 10, 0) },
	},
	Plots = {
		-- (playing at your plot: behind you at the tapping spot; then across the neighbouring plots from your gate)
		{ "plot_tapping", tap, tap + (tap - MapConfig.PlotPoint(index, 0, 0, 4)).Unit * 14 + Vector3.new(0, 7, 0), MapConfig.PlotPoint(index, 0, 0, 6) },
		{ "plots_across", tap, MapConfig.PlotPoint(index, -30, 80, 40), MapConfig.PlotPoint(index, 60, -40, 0) },
	},
}

local function graphicsMb(): number
	local total = 0
	for _, tag in { "GraphicsMeshParts", "GraphicsParts", "GraphicsTexture", "GraphicsTextureCharacter", "GraphicsSolidModels",
		"GraphicsParticles", "GraphicsSpatialHash", "GraphicsTerrain" } do
		local ok, value = pcall(function()
			return Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag[tag])
		end)
		if ok and type(value) == "number" then
			total += value
		end
	end
	return total
end

local camera = workspace.CurrentCamera
local results = {}
local holdNumber = (workspace:GetAttribute("BusyPerfHold") or 0) + 1
workspace:SetAttribute("BusyPerfHold", holdNumber)
for _, view in VIEWS[VIEWS_WANTED] or VIEWS.Plaza do
	-- (the character stands where a player would, so streaming loads what the camera sees and the pets gather round it)
	local character = me.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = false
		root.CFrame = CFrame.lookAt(view[2], Vector3.new(view[4].X, view[2].Y, view[4].Z))
		task.wait(0.2)
		root.Anchored = true
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(view[3], view[4])
	task.wait(3)
	local frames, total, cpu, gpu = 0, 0, 0, 0
	local connection = RunService.RenderStepped:Connect(function(dt)
		frames += 1
		total += dt
		cpu += Stats.RenderCPUFrameTime
		gpu += Stats.RenderGPUFrameTime
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(view[3], view[4])
	end)
	task.wait(SECONDS)
	connection:Disconnect()
	local ok, composition = pcall(function()
		return SceneAnalysisService:GetTriangleCompositionAsync()
	end)
	local triangles, drawcalls = 0, 0
	if ok and composition then
		for _, pass in composition.Children or {} do
			if pass.Name ~= "Shadows" and pass.Name ~= "UI" then
				triangles += pass.Sizes.Triangles
				drawcalls += pass.Sizes.Drawcalls
			end
		end
	end
	table.insert(results, {
		Name = view[1],
		Triangles = triangles,
		Drawcalls = drawcalls,
		FrameMs = math.floor(total / math.max(frames, 1) * 1000 * 10 + 0.5) / 10,
		RenderCpuMs = math.floor(cpu / math.max(frames, 1) * 1000 * 10 + 0.5) / 10, -- (Stats gives seconds)
		RenderGpuMs = math.floor(gpu / math.max(frames, 1) * 1000 * 10 + 0.5) / 10,
		MemoryMb = math.floor(Stats:GetTotalMemoryUsageMb()),
		GraphicsMb = math.floor(graphicsMb()),
		Instances = #workspace:GetDescendants(),
	})
end
local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
if root then
	root.Anchored = false
end
camera.CameraType = Enum.CameraType.Custom
task.delay(0.3, function()
	camera.CameraType = Enum.CameraType.Custom
end)
local pets = 0
for _, model in workspace:GetDescendants() do
	if model:IsA("Model") and string.sub(model.Name, 1, 4) == "Pet_" then
		pets += 1
	end
end
return HttpService:JSONEncode({
	Reduced = me:GetAttribute("ReducedEffects") == true,
	Crowd = workspace:GetAttribute("StudioCrowd"),
	Pets = pets,
	Views = results,
})
