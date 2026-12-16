--[[
attacks_perf.luau (a solo Play's CLIENT, from MCP): what the building attacks (BuildingAttacks; AttackConfig) cost a
frame, on top of today's juice. At your plot (the block at level 400 so it never breaks), it measures four phases of
SECONDS each, twice in ABBA order (averaged), one session: the attacks off (StudioNoBuildingAttacks = true: the old
station-only hit bursts, as on main) and on, each idle and tapping 10 a second at the block (TapInput's VideoTap: the
juice and the Rhythm Streak as in play). For each: the average frame time (vsync caps Studio at 60 fps: 16.7 ms), the
render times under the cap (Stats.RenderCPUFrameTime and RenderGPUFrameTime, in seconds: the median frame's, so a stall
from anything else on the PC doesn't swing them), the slowest frame, and with the attacks on their own script time
(StudioAttacksMs: BuildingAttacks.Step, every frame's moves, launches, strikes and pools).
The busy scene first (debug): AttacksShowAll Tier 5 (all eight dark towers), FillDummyPlots, SetDayLook Night; Studio
in front (a background Studio runs Play at 15 fps); every window closed (an open window blurs the world).
  python tools/run_studio_script.py --client tools/studio/attacks_perf.luau --timeout 300
  (--prepend 'VIEW_OVERRIDE = "Behind"': the camera held at busy_server_perf.luau's plot_tapping view instead;
  'SWITCH_OVERRIDE = "StudioAttackReduced"': the "off" phases are the attacks without their particles, so the
  difference is the particles' share; 'ROUNDS_OVERRIDE = 3': the ABBA that many times, --timeout 300 a round)
Returns JSON: { Phases = { { Name, FrameMs, MaxFrameMs, RenderCpuMs, RenderGpuMs, AttacksMs, Drawcalls, Triangles, Parts } },
Deltas = { idle/tapping = { FrameMs, RenderCpuMs, AttacksMs, Drawcalls } } } (Deltas: on minus off, the median of the
rounds' differences: a CPU-bound scene's frame and render times swing by a few tenths of a ms between runs)
(draw calls and triangles: SceneAnalysisService, shadows and UI left out, sampled each second and averaged). Removes its
Workspace attributes after.
]]
local VIEW = VIEW_OVERRIDE or "Play"
local SWITCH = SWITCH_OVERRIDE or "StudioNoBuildingAttacks" -- (the switch that turns the "off" phases off)
local SECONDS = 6
local ROUNDS = ROUNDS_OVERRIDE or 1
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")
local SceneAnalysisService = game:GetService("SceneAnalysisService")
local MapConfig = require(game:GetService("ReplicatedStorage").MapConfig)

local me = Players.LocalPlayer
local tapEvent = me.PlayerScripts:WaitForChild("TapInput"):WaitForChild("VideoTap")
local view = workspace:WaitForChild("ClientIce"):WaitForChild("IceView" .. me:GetAttribute("PlotIndex"))
local block = view:WaitForChild("IceBlock")
local camera = workspace.CurrentCamera

local function median(values: { number }): number
	if #values == 0 then
		return 0
	end
	table.sort(values)
	local middle = (#values + 1) / 2
	return (values[math.floor(middle)] + values[math.ceil(middle)]) / 2
end

local function measure(name: string, tapping: boolean)
	local frames, total, worst, cost, costSamples = 0, 0, 0, 0, 0
	local cpu, gpu = {}, {}
	local stop = false
	if tapping then
		task.spawn(function()
			local i = 0
			while not stop do
				i += 1
				local point = camera:WorldToScreenPoint(block.Position)
				tapEvent:Fire(Vector2.new(point.X + math.sin(i * 0.7) * 50, point.Y + math.cos(i * 0.9) * 35))
				task.wait(0.1)
			end
		end)
	end
	task.wait(1.5) -- (settle: the attacks' pools fill, the streak builds)
	local connection = RunService.RenderStepped:Connect(function(dt)
		frames += 1
		total += dt
		worst = math.max(worst, dt)
		table.insert(cpu, Stats.RenderCPUFrameTime)
		table.insert(gpu, Stats.RenderGPUFrameTime)
	end)
	local started = os.clock()
	local drawcalls, triangles, scenes = 0, 0, 0
	local parts, partSamples = {}, 0
	while os.clock() - started < SECONDS do
		task.wait(1)
		local ms = workspace:GetAttribute("StudioAttacksMs")
		if type(ms) == "number" then
			cost += ms
			costSamples += 1
		end
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, workspace:GetAttribute("StudioAttacksParts") or "")
		if ok and type(decoded) == "table" then
			partSamples += 1
			for part, partMs in decoded do
				parts[part] = (parts[part] or 0) + partMs
			end
		end
		-- (the scene drawn, sampled each second: attacks come and go, so one snapshot says little)
		local ok, composition = pcall(function()
			return SceneAnalysisService:GetTriangleCompositionAsync()
		end)
		if ok and composition then
			scenes += 1
			for _, pass in composition.Children or {} do
				if pass.Name ~= "Shadows" and pass.Name ~= "UI" then
					triangles += pass.Sizes.Triangles
					drawcalls += pass.Sizes.Drawcalls
				end
			end
		end
	end
	connection:Disconnect()
	stop = true
	task.wait(1)
	for part, partMs in parts do
		parts[part] = math.floor(partMs / math.max(1, partSamples) * 1000 + 0.5) / 1000
	end
	return {
		Parts = if partSamples > 0 then parts else nil,
		Name = name,
		FrameMs = total / frames * 1000,
		MaxFrameMs = worst * 1000,
		RenderCpuMs = math.floor(median(cpu) * 10000 + 0.5) / 10,
		RenderGpuMs = math.floor(median(gpu) * 10000 + 0.5) / 10,
		AttacksMs = if costSamples > 0 then cost / costSamples else nil,
		Drawcalls = if scenes > 0 then drawcalls / scenes else nil,
		Triangles = if scenes > 0 then triangles / scenes else nil,
	}
end

-- "Behind": the camera held where busy_server_perf.luau's plot_tapping view puts it (14 studs behind the tapping spot,
-- 7 up, looking at the plot's middle: every station in sight); "Play": the camera PlotCamera gives you at the block.
local heldCamera = nil
if VIEW == "Behind" then
	local index = me:GetAttribute("PlotIndex") or 1
	local tap = MapConfig.PlotPoint(index, MapConfig.TapSpot.X, MapConfig.TapSpot.Z, 4)
	local eye = tap + (tap - MapConfig.PlotPoint(index, 0, 0, 4)).Unit * 14 + Vector3.new(0, 7, 0)
	local frame = CFrame.lookAt(eye, MapConfig.PlotPoint(index, 0, 0, 6))
	heldCamera = RunService.RenderStepped:Connect(function()
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = frame
	end)
	task.wait(1)
end

local ORDER = { false, true, true, false } -- (the attacks on?)
local sums, counts = {}, {}
local roundSums = {} -- [round][name] = { key = sum } (each round's own ABBA, for the deltas)
workspace:SetAttribute("StudioAttacksCost", true)
for round = 1, ROUNDS do
	roundSums[round] = {}
	for _, on in ORDER do
		workspace:SetAttribute(SWITCH, if on then nil else true)
		for _, tapping in { false, true } do
			workspace:SetAttribute("StudioAttacksMs", nil)
			local name = (if on then "on_" else "off_") .. (if tapping then "tapping" else "idle")
			local result = measure(name, tapping)
			local own = roundSums[round][name] or {}
			for _, key in { "FrameMs", "RenderCpuMs", "AttacksMs", "Drawcalls" } do
				if type(result[key]) == "number" then
					own[key] = (own[key] or 0) + result[key] / 2
				end
			end
			roundSums[round][name] = own
			local sum = sums[name] or {}
			for key, value in result do
				if type(value) == "number" then
					sum[key] = (sum[key] or 0) + value
				end
			end
			if on and result.Parts then
				local partSums = sum.Parts or {}
				for part, partMs in result.Parts do
					partSums[part] = (partSums[part] or 0) + partMs
				end
				sum.Parts = partSums
			end
			sums[name] = sum
			counts[name] = (counts[name] or 0) + 1
		end
	end
end
workspace:SetAttribute(SWITCH, nil)
workspace:SetAttribute("StudioAttacksCost", nil)
workspace:SetAttribute("StudioAttacksMs", nil)
workspace:SetAttribute("StudioAttacksParts", nil)
if heldCamera then
	heldCamera:Disconnect()
	task.delay(0.3, function()
		camera.CameraType = Enum.CameraType.Custom
	end)
end

local phases = {}
for _, name in { "off_idle", "off_tapping", "on_idle", "on_tapping" } do
	local phase = { Name = name }
	for key, value in sums[name] do
		if key == "Parts" then
			local parts = {}
			for part, partMs in value do
				parts[part] = math.floor(partMs / counts[name] * 1000 + 0.5) / 1000
			end
			phase.Parts = parts
		else
			phase[key] = math.floor(value / counts[name] * 100 + 0.5) / 100
		end
	end
	table.insert(phases, phase)
end
local deltas = {}
for _, mode in { "idle", "tapping" } do
	local delta = {}
	for _, key in { "FrameMs", "RenderCpuMs", "AttacksMs", "Drawcalls" } do
		local list = {}
		for round = 1, ROUNDS do
			local on, off = roundSums[round]["on_" .. mode], roundSums[round]["off_" .. mode]
			if on and off and on[key] and off[key] then
				table.insert(list, on[key] - off[key])
			end
		end
		delta[key] = math.floor(median(list) * 100 + 0.5) / 100
	end
	deltas[mode] = delta
end
return HttpService:JSONEncode({ View = VIEW, Switch = SWITCH, Rounds = ROUNDS, Phases = phases, Deltas = deltas })
