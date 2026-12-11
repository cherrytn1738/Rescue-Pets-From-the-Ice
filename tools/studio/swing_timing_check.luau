--[[
swing_timing_check.luau - when each tool's contact really lands, in a solo Play's CLIENT (through MCP execute_luau,
one tier a call: tools/swing_numbers.py runs it). No video: the game's own clock and its Studio-only events.

For TIER (1-18; 19 and 20 the exclusive tools, held through the Swing Lab's debug action): holds the tool, sends you
home (PlotService sets you down at the tool's strike distance, facing the ice), then taps through TapInput's
Studio-only VideoTap (the real tap path) and listens to its SwingContact (counted, reached, distance off the face):
 * Single: SINGLES taps 1.5 s apart (each a single swing; the variants take turns): the time from the click to the
   contact, the variant playing at the contact (the swing track with the most weight), whether it counted and
   reached, and the Tip's distance to the ice's surface at that moment (negative: inside);
 * Rate: RATE taps a second for RATE_SECONDS: clicks, contacts, the contacts' spacing (average, longest) and how far
   each contact trails its click;
 * the frame time over the run (Studio in the background runs Play at 15 fps: its contacts land on a frame, so a
   delay is the designed one rounded up to the next frame).
Returns JSON. Expected: SwingRules.Timing(family, tier).Contact (the swing's contact time at the tier's playback).
]]
local TIER = TIER or 1
local SINGLES = SINGLES or 6
local RATE = RATE or 10
local RATE_SECONDS = RATE_SECONDS or 3

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SwingConfig = require(RS.SwingConfig)
local SwingRules = require(RS.SwingRules)
local UpgradeConfig = require(RS.UpgradeConfig)
local me = Players.LocalPlayer

local function dbg(action, args)
	return RS.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
end
local function r1(x: number): number
	return math.floor(x * 10 + 0.5) / 10
end
local function r3(x: number): number
	return math.floor(x * 1000 + 0.5) / 1000
end

local function myBlock()
	for _, plot in workspace.Plots:GetChildren() do
		if plot:GetAttribute("Owner") == me.UserId then
			local view = workspace:FindFirstChild("ClientIce") and workspace.ClientIce:FindFirstChild("IceView" .. tostring(plot:GetAttribute("Index")))
			return view and view:FindFirstChild("IceBlock")
		end
	end
	return nil
end
local function boxDistance(cf: CFrame, size: Vector3, p: Vector3): number
	local l = cf:PointToObjectSpace(p)
	local h = size / 2
	local q = Vector3.new(math.abs(l.X) - h.X, math.abs(l.Y) - h.Y, math.abs(l.Z) - h.Z)
	local outside = Vector3.new(math.max(q.X, 0), math.max(q.Y, 0), math.max(q.Z, 0)).Magnitude
	return outside + math.min(math.max(q.X, q.Y, q.Z), 0)
end

dbg(if TIER <= #UpgradeConfig.Tools then "SetToolTier" else "SwingLabTool", { Tier = TIER })
task.wait(1.4)
RS.GoHome:FireServer()
task.wait(2.5)
local character = me.Character
local tool = character and character:FindFirstChild("IceTool")
local block = myBlock()
if not tool or not block then
	return game:GetService("HttpService"):JSONEncode({ Tier = TIER, Error = "no tool or block" })
end
local familyName = tool:GetAttribute("Family")
local family = SwingConfig.Family(familyName)
local variants = {}
for _, name in family.Variants do
	variants[name] = true
end
local animator = character.Humanoid:FindFirstChildOfClass("Animator")
local tap = me.PlayerScripts.TapInput.VideoTap
local contactEvent = me.PlayerScripts.TapInput.SwingContact

local function variantPlaying(): string
	local best, weight = "", 0
	for _, track in animator:GetPlayingAnimationTracks() do
		local name = track.Animation and track.Animation.Name
		if name and variants[name] and track.WeightCurrent > weight then
			best, weight = name, track.WeightCurrent
		end
	end
	return best
end

local frames, started = 0, os.clock()
local frameConn = RunService.RenderStepped:Connect(function()
	frames += 1
end)

-- single taps
local contacts = {}
local conn = contactEvent.Event:Connect(function(counted, reached, distance)
	local tip = tool:FindFirstChild("Tip", true)
	table.insert(contacts, {
		at = os.clock(), counted = counted, reached = reached, off = if type(distance) == "number" then r3(distance) else nil,
		tip = if tip then r3(boxDistance(block.CFrame, block.Size, tip.WorldPosition)) else nil, variant = variantPlaying(),
	})
end)
local singles = {}
for i = 1, SINGLES do
	table.clear(contacts)
	local clickAt = os.clock()
	tap:Fire()
	task.wait(1.5)
	local c = contacts[1]
	table.insert(singles, if c then { Ms = r1((c.at - clickAt) * 1000), Variant = c.variant, Counted = c.counted, Reached = c.reached,
		Tip = c.tip, Off = c.off } else { Ms = -1 })
end

-- a fast rate
table.clear(contacts)
local clicks = {}
local stopAt = os.clock() + RATE_SECONDS
while os.clock() < stopAt do
	table.insert(clicks, os.clock())
	tap:Fire()
	task.wait(1 / RATE)
end
task.wait(1)
conn:Disconnect()
frameConn:Disconnect()
local gaps, trail = {}, {}
for i, c in contacts do
	if i > 1 then
		table.insert(gaps, c.at - contacts[i - 1].at)
	end
	if clicks[i] then
		table.insert(trail, c.at - clicks[i])
	end
end
local function stats(list)
	if #list == 0 then
		return { Avg = 0, Max = 0 }
	end
	local total, most = 0, 0
	for _, v in list do
		total += v
		most = math.max(most, v)
	end
	return { Avg = r1(total / #list * 1000), Max = r1(most * 1000) }
end
local counted = 0
for _, c in contacts do
	counted += if c.counted then 1 else 0
end
local timing = SwingRules.Timing(familyName, TIER)
return game:GetService("HttpService"):JSONEncode({
	Tier = TIER, Family = familyName, ExpectedMs = r1(timing.Contact * 1000), HitStopMs = r1(timing.HitStop * 1000),
	FrameMs = r1((os.clock() - started) / math.max(frames, 1) * 1000),
	Singles = singles,
	Rate = { PerSecond = RATE, Clicks = #clicks, Contacts = #contacts, Counted = counted, SpacingMs = stats(gaps), TrailMs = stats(trail) },
})
