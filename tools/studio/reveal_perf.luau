--[[
reveal_perf.luau (a solo Play's CLIENT, from MCP): what the roulette reveal's ladder climb costs a frame
(RouletteConfig.Climb, RouletteView:Climb). It plays the climb over a silhouette (debug LadderClimb, no block breaks)
up to ABSOLUTE ZERO! (rung 7: the whole ladder, every word slammed and knocked, the top rungs' flash, burst and confetti)
and up to "Lucky!" (rung 1: the ladder with one jump), and measures each from the first jump to the reveal against
idle, in ABBA order (Idle, Climb7, Climb1, Climb1, Climb7, Idle), averaged: the average frame time (vsync caps Studio
at 60 fps: 16.7 ms), the slowest frame, and the render times under the cap (Stats.RenderCPUFrameTime and
RenderGPUFrameTime, in seconds: the median frame's).
Studio in front (a background Studio runs Play at 15 fps); every window closed (a window ends the reveal).
Returns JSON: { Phases = { { Name, FrameMs, MaxFrameMs, RenderCpuMs, RenderGpuMs } } }.
  python tools/run_studio_script.py --client tools/studio/reveal_perf.luau --timeout 240
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")

local me = Players.LocalPlayer
local SECONDS = 3.6 -- (rung 7's climb: from its first jump, 0.65 s in, to the reveal at 4.5 s)

local function median(values: { number }): number
	if #values == 0 then
		return 0
	end
	table.sort(values)
	local middle = (#values + 1) / 2
	return (values[math.floor(middle)] + values[math.ceil(middle)]) / 2
end

local function measure(name: string, rung: number?)
	if rung then
		ReplicatedStorage.DebugRequest:InvokeServer("Run", { Action = "LadderClimb", Target = me.UserId,
			Args = { Rung = tostring(rung), Sounds = "Chosen", Reduced = "Off" }, Confirmed = true })
		task.wait(0.65) -- (the first jump)
	end
	local frames, total, worst = 0, 0, 0
	local cpu, gpu = {}, {}
	local connection = RunService.RenderStepped:Connect(function(dt)
		frames += 1
		total += dt
		worst = math.max(worst, dt)
		table.insert(cpu, Stats.RenderCPUFrameTime * 1000)
		table.insert(gpu, Stats.RenderGPUFrameTime * 1000)
	end)
	task.wait(SECONDS)
	connection:Disconnect()
	task.wait(if rung then 3.5 else 0.3) -- (the reveal plays out)
	return { Name = name, FrameMs = total / math.max(frames, 1) * 1000, MaxFrameMs = worst * 1000,
		RenderCpuMs = median(cpu), RenderGpuMs = median(gpu) }
end

local order = { { "Idle" }, { "Climb7", 7 }, { "Climb1", 1 }, { "Climb1", 1 }, { "Climb7", 7 }, { "Idle" } }
local sums, counts = {}, {}
for _, item in order do
	local result = measure(item[1], item[2])
	local sum = sums[item[1]] or { FrameMs = 0, MaxFrameMs = 0, RenderCpuMs = 0, RenderGpuMs = 0 }
	for key in sum do
		sum[key] += result[key]
	end
	sums[item[1]] = sum
	counts[item[1]] = (counts[item[1]] or 0) + 1
end
local phases = {}
for _, name in { "Idle", "Climb1", "Climb7" } do
	local phase = { Name = name }
	for key, value in sums[name] do
		phase[key] = math.floor(value / counts[name] * 100 + 0.5) / 100
	end
	table.insert(phases, phase)
end
return HttpService:JSONEncode({ Phases = phases })
