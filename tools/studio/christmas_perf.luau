--[[
christmas_perf.luau (a solo Play's CLIENT, from MCP or the command bar): the cost of the Christmas decorations. From a
few fixed views (the plaza from its rim, the tree up close, a plot's gate, a plot from inside) it measures the triangles
and draw calls drawn (SceneAnalysisService, shadows left out: the engine's own), the average frame time over SECONDS
(capped by vsync at 60 fps in Studio) and the average render times behind it (Stats.RenderCPUFrameTime and
RenderGPUFrameTime: the cost, under the cap). Run it with the event on, then off (debug "Christmas event: on, off or back to the calendar"), and compare.
Returns JSON: { Event = on?, Instances, Views = { { Name, Triangles, Drawcalls, FrameMs, Fps, RenderCpuMs, RenderGpuMs } } }. Puts the camera back after.
]]
local SECONDS = 3
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SceneAnalysisService = game:GetService("SceneAnalysisService")
local Stats = game:GetService("Stats")
local MapConfig = require(game:GetService("ReplicatedStorage").MapConfig)

local me = Players.LocalPlayer
local index = me:GetAttribute("PlotIndex") or 1
local VIEWS = {
	{ "plaza_from_rim", Vector3.new(-56, 22, 74), Vector3.new(0, 19, 0) },
	{ "tree_close", Vector3.new(-14, 8, 30), Vector3.new(0, 16, 0) },
	{ "plot_gate", MapConfig.PlotPoint(index, -34, 84, 22), MapConfig.PlotPoint(index, 4, 20, 9) },
	{ "plot_inside", MapConfig.PlotPoint(index, 0, 40, 14), MapConfig.PlotPoint(index, 0, 0, 10) },
}

local camera = workspace.CurrentCamera
local oldType = camera.CameraType
local results = {}
for _, view in VIEWS do
	-- (the character stands near the view so streaming loads what the camera sees)
	local character = me.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		root.CFrame = CFrame.new(view[2] + Vector3.new(0, 2, 0))
		root.Anchored = true
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(view[2], view[3])
	task.wait(2.5)
	local frames, total, cpu, gpu = 0, 0, 0, 0
	local connection = RunService.RenderStepped:Connect(function(dt)
		frames += 1
		total += dt
		cpu += Stats.RenderCPUFrameTime
		gpu += Stats.RenderGPUFrameTime
		camera.CFrame = CFrame.lookAt(view[2], view[3])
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
		FrameMs = math.floor(total / math.max(frames, 1) * 100000 + 0.5) / 100,
		Fps = math.floor(frames / math.max(total, 1e-3) + 0.5),
		RenderCpuMs = math.floor(cpu / math.max(frames, 1) * 100000 + 0.5) / 100,
		RenderGpuMs = math.floor(gpu / math.max(frames, 1) * 100000 + 0.5) / 100,
	})
end
local character = me.Character
local root = character and character:FindFirstChild("HumanoidRootPart")
if root then
	root.Anchored = false
end
task.delay(0, function()
	camera.CameraType = oldType
end)
return game:GetService("HttpService"):JSONEncode({ Event = workspace:GetAttribute("ChristmasOn") == true, Instances = Stats.InstanceCount, Views = results })
