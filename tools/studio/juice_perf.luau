--[[
juice_perf.luau (a solo Play's CLIENT, from MCP): what the effects while you tap (Juice; SwingConfig.Juice) cost a
frame. At your plot (the server's GoHome, the block at level 400 so it never breaks), it measures four phases of
SECONDS each, twice in ABBA order (averaged), one session: the juice off (StudioNoJuice = true: main's behaviour) and on, each idle and tapping 10 a
second at the block (TapInput's VideoTap, the streak climbing to its Crescendo every 3.2 s). For each: the average frame
time (vsync caps Studio at 60 fps: 16.7 ms), the render times under the cap (Stats.RenderCPUFrameTime and
RenderGPUFrameTime: the median frame's, so a stall from anything else on the PC doesn't swing them), the slowest frame, and with the juice on its own script time (StudioJuiceMs: Juice.luau's frame
update and every juice spawn, TapFeedback's shards included).
The busy scene first (debug, as for busy_server_perf.luau): FillDummyPlots, SetDayLook Night; Studio in front (a
background Studio runs Play at 15 fps); every window closed (an open window blurs the world and turns the juice off).
Returns JSON: { Phases = { { Name, FrameMs, MaxFrameMs, RenderCpuMs, RenderGpuMs, JuiceMs } } }. Removes its
Workspace attributes after.
]]
local SECONDS = 6
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")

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
	local frames, total, worst, juice, juiceSamples = 0, 0, 0, 0, 0
	local cpu, gpu = {}, {}
	local stop = false
	if tapping then
		task.spawn(function()
			local i = 0
			while not stop do
				-- (the tap point wanders a little, as a finger or cursor does: the trail follows it)
				i += 1
				local point = camera:WorldToScreenPoint(block.Position)
				tapEvent:Fire(Vector2.new(point.X + math.sin(i * 0.7) * 50, point.Y + math.cos(i * 0.9) * 35))
				task.wait(0.1)
			end
		end)
	end
	task.wait(1) -- (settle: the streak builds, the pools fill)
	local connection = RunService.RenderStepped:Connect(function(dt)
		frames += 1
		total += dt
		worst = math.max(worst, dt)
		table.insert(cpu, Stats.RenderCPUFrameTime)
		table.insert(gpu, Stats.RenderGPUFrameTime)
	end)
	local started = os.clock()
	while os.clock() - started < SECONDS do
		task.wait(1)
		local ms = workspace:GetAttribute("StudioJuiceMs")
		if type(ms) == "number" then
			juice += ms
			juiceSamples += 1
		end
	end
	connection:Disconnect()
	stop = true
	task.wait(1) -- (the streak breaks before the next phase)
	return {
		Name = name,
		FrameMs = total / frames * 1000,
		MaxFrameMs = worst * 1000,
		-- Stats gives the render times in seconds.
		RenderCpuMs = math.floor(median(cpu) * 10000 + 0.5) / 10,
		RenderGpuMs = math.floor(median(gpu) * 10000 + 0.5) / 10,
		JuiceMs = if juiceSamples > 0 then juice / juiceSamples else nil,
	}
end

-- ABBA order (off, on, on, off), each idle then tapping, and the two runs of a phase averaged: anything that drifts
-- over the session (streaming, a pool filling up) falls on both sides alike.
local ORDER = { false, true, true, false } -- (the juice on?)
local sums, counts = {}, {}
workspace:SetAttribute("StudioJuiceCost", true)
for _, on in ORDER do
	workspace:SetAttribute("StudioNoJuice", if on then nil else true)
	for _, tapping in { false, true } do
		workspace:SetAttribute("StudioJuiceMs", nil)
		local name = (if on then "on_" else "off_") .. (if tapping then "tapping" else "idle")
		local result = measure(name, tapping)
		local sum = sums[name] or {}
		for key, value in result do
			if type(value) == "number" then
				sum[key] = (sum[key] or 0) + value
			end
		end
		sums[name] = sum
		counts[name] = (counts[name] or 0) + 1
	end
end
workspace:SetAttribute("StudioNoJuice", nil)
workspace:SetAttribute("StudioJuiceCost", nil)
workspace:SetAttribute("StudioJuiceMs", nil)

local phases = {}
for _, name in { "off_idle", "off_tapping", "on_idle", "on_tapping" } do
	local phase = { Name = name }
	for key, value in sums[name] do
		phase[key] = math.floor(value / counts[name] * 100 + 0.5) / 100
	end
	table.insert(phases, phase)
end
return HttpService:JSONEncode({ Phases = phases })
