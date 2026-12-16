--[[
attack_sound_probe.luau (solo Play, run on the CLIENT through MCP's execute_luau or tools/run_studio_script.py --client)

Measures what the building attacks' sounds really do, against the player's own tap: for SECONDS it watches every pooled
Sound under SoundService (Audio's 2D voices: SFX_Attack*, the tap's SFX_Impact*, SFX_Note*, SFX_Whoosh*) and logs each
play: its SoundId, IsLoaded, TimeLength, Volume, PlaybackSpeed, SoundGroup and the group's Volume, and its peak
PlaybackLoudness while it plays; and the 3D ones (Audio.PlayAt's, under a part or an attachment: their RollOff and the
distance from the camera). Next to that, the strikes each building showed (the Studio attribute StudioAttackStrikes),
so strikes without a sound show up. Optionally taps 10 a second (TapInput's Studio VideoTap) for the second half.

Set before running (or prepend with --prepend):
  TIER_OVERRIDE      1-5: "Building attacks: show all" at that tier first (nil: leave the plot as it is)
  UPGRADES_OVERRIDE  0-5 (default: 5 at tier 5, else 0)
  LEVEL_OVERRIDE     the block level (default 400, so the block lasts)
  SECONDS_OVERRIDE   how long to listen (default 16)
  TAP_OVERRIDE       "Half" (tap 10 a second in the second half, the default), "All" or "None"
  EVENTS_OVERRIDE    true: also every play with its time, volume, speed, distance and roll-off (for an offline render),
                     and every SFX_ sound is watched, not only the attacks' and the tap's (the Crescendo's chord and bloom)
Returns a JSON summary (per sound name: plays, volume, loudness, loaded, length; per building: strikes).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local TIER = TIER_OVERRIDE
local UPGRADES = UPGRADES_OVERRIDE or (if TIER == 5 then 5 else 0)
local LEVEL = LEVEL_OVERRIDE or 400
local SECONDS = SECONDS_OVERRIDE or 16
local TAP = TAP_OVERRIDE or "Half"

local function run(action, args)
	local last
	for _ = 1, 12 do
		local reply = ReplicatedStorage.DebugRequest:InvokeServer("Run", { Action = action, Target = player.UserId, Args = args or {}, Confirmed = true })
		last = if type(reply) == "table" then tostring(reply.message) else tostring(reply)
		if not string.find(last, "fast") then
			break
		end
		task.wait(0.6)
	end
	return last
end

local setup = {}
if TIER then
	table.insert(setup, run("AttacksShowAll", { Tier = TIER, Upgrades = UPGRADES, Level = LEVEL, Unfaded = "On" }))
	task.wait(0.5)
	table.insert(setup, run("SendHome", {}))
	task.wait(5)
end

local function watched(sound: Instance): boolean
	if not sound:IsA("Sound") then
		return false
	end
	local name = sound.Name
	return string.match(name, "^SFX_Attack") ~= nil or string.match(name, "^SFX_Impact") ~= nil
		or string.match(name, "^SFX_Note") ~= nil or string.match(name, "^SFX_Whoosh") ~= nil
		or string.match(name, "^SFX_Finisher") ~= nil
		or (EVENTS_OVERRIDE and string.match(name, "^SFX_") ~= nil) -- the render wants every sound (the Crescendo's too)
end

local camera = workspace.CurrentCamera
local state = {}
local plays = {}
local function scan(list)
	for _, sound in list do
		if watched(sound) then
			local st = state[sound] or {}
			local playing = sound.IsPlaying
			if playing and (not st.playing or sound.TimePosition < (st.pos or 0) - 0.02) then
				local group = sound.SoundGroup
				local holder = sound.Parent
				local pos = if holder and holder:IsA("BasePart") then holder.Position
					elseif holder and holder:IsA("Attachment") then holder.WorldPosition else nil
				st.event = {
					Name = string.gsub(sound.Name, "_%d+$", ""), Id = sound.SoundId, Loaded = sound.IsLoaded,
					Length = math.floor(sound.TimeLength * 1000 + 0.5) / 1000, Volume = sound.Volume,
					Speed = sound.PlaybackSpeed, Group = if group then group.Name else "none",
					GroupVolume = if group then group.Volume else 1, Peak = 0, At = os.clock(),
					ThreeD = pos ~= nil,
					Distance = if pos then (camera.CFrame.Position - pos).Magnitude else nil,
					RollOff = if pos then { tostring(sound.RollOffMode), sound.RollOffMinDistance, sound.RollOffMaxDistance } else nil,
				}
				table.insert(plays, st.event)
			end
			if playing and st.event then
				st.event.Peak = math.max(st.event.Peak, sound.PlaybackLoudness)
			end
			st.playing = playing
			st.pos = sound.TimePosition
			state[sound] = st
		end
	end
end

local function strikes()
	local text = workspace:GetAttribute("StudioAttackStrikes")
	return if type(text) == "string" then HttpService:JSONDecode(text) else {}
end

-- the block and the stations' distances from the camera (the attacks' own distance fade uses these)
local plot
for _, model in workspace:GetDescendants() do
	if model:IsA("Model") and model:GetAttribute("Owner") == player.UserId and model:FindFirstChild("Buildings") then
		plot = model
		break
	end
end
local distances = {}
if plot then
	for name, value in plot:GetAttributes() do
		local id = string.match(name, "^Pivot_(.+)$")
		if id and typeof(value) == "CFrame" then
			distances[id] = math.floor((camera.CFrame.Position - value.Position).Magnitude + 0.5)
		end
	end
end
local blockPart = plot and plot:FindFirstChild("Block", true)
if blockPart and blockPart:IsA("BasePart") then
	distances.Block = math.floor((camera.CFrame.Position - blockPart.Position).Magnitude + 0.5)
end

local function soundCounts()
	local text = workspace:GetAttribute("StudioAttackSounds")
	return if type(text) == "string" then HttpService:JSONDecode(text) else {}
end
task.wait(1.1) -- (StudioAttackStrikes is published each second: start from a fresh count)
local before = strikes()
local soundsBefore = soundCounts()
local started = os.clock()
local tapEvent = player.PlayerScripts:FindFirstChild("VideoTap", true)
local tapping = 0
local connection = RunService.Heartbeat:Connect(function()
	scan(SoundService:GetChildren())
	for _, spot in workspace.Terrain:GetChildren() do
		if spot:IsA("Attachment") and spot.Name == "SoundSpot" then
			scan(spot:GetChildren())
		end
	end
	if plot then
		for _, d in plot:GetDescendants() do
			if d:IsA("Sound") then
				scan({ d })
			end
		end
	end
end)
local half = SECONDS / 2
while os.clock() - started < SECONDS do
	local t = os.clock() - started
	if tapEvent and (TAP == "All" or (TAP == "Half" and t >= half)) then
		tapEvent:Fire()
		tapping += 1
		task.wait(0.1)
	else
		task.wait(0.05)
	end
end
connection:Disconnect()
task.wait(1.2)
local after = strikes()
local soundsAfter = soundCounts()
local gateCounts = {}
for cue, counts in soundsAfter do
	local was = soundsBefore[cue] or {}
	gateCounts[cue] = { Played = counts.Played - (was.Played or 0), Gate = counts.Gate - (was.Gate or 0), Far = counts.Far - (was.Far or 0) }
end
local events = {}
for _, event in plays do
	table.insert(events, { T = math.floor((event.At - started) * 1000 + 0.5) / 1000, Name = string.gsub(event.Name, "^SFX_", ""),
		Id = event.Id, Volume = event.Volume, GroupVolume = event.GroupVolume, Speed = event.Speed, Distance = event.Distance,
		RollOff = event.RollOff })
end

-- per sound name, per half (quiet, tapping)
local summary = {}
for _, event in plays do
	local phase = if TAP == "All" then "Tap" elseif TAP == "Half" and event.At - started >= half then "Tap" else "Quiet"
	local key = event.Name .. "|" .. phase
	local s = summary[key]
	if not s then
		s = { Name = event.Name, Phase = phase, Plays = 0, Volumes = {}, Peaks = {}, Loaded = event.Loaded, Length = event.Length,
			Id = event.Id, Group = event.Group, GroupVolume = event.GroupVolume, ThreeD = event.ThreeD, RollOff = event.RollOff,
			Distance = event.Distance, Speeds = {} }
		summary[key] = s
	end
	s.Plays += 1
	s.Loaded = s.Loaded and event.Loaded
	table.insert(s.Volumes, math.floor(event.Volume * 10000 + 0.5) / 10000)
	table.insert(s.Peaks, math.floor(event.Peak * 10 + 0.5) / 10)
	table.insert(s.Speeds, math.floor(event.Speed * 1000 + 0.5) / 1000)
end
local list = {}
for _, s in summary do
	if EVENTS_OVERRIDE then -- (the events carry every play: keep the answer under MCP's 100,000 characters)
		s.Volumes, s.Peaks, s.Speeds = { s.Volumes[1] }, { math.max(table.unpack(s.Peaks)) }, { s.Speeds[1] }
	end
	table.insert(list, s)
end
table.sort(list, function(a, b)
	return a.Name .. a.Phase < b.Name .. b.Phase
end)
local strikeCounts = {}
for key, count in after do
	strikeCounts[key] = count - (before[key] or 0)
end

return HttpService:JSONEncode({
	Setup = setup, Tier = TIER, Seconds = SECONDS, Taps = tapping,
	ReducedEffects = player:GetAttribute("ReducedEffects"), SfxVolumeSetting = player:GetAttribute("SfxVolume"),
	AwaitTap = plot and plot:GetAttribute("AwaitTap"), Distances = distances, Strikes = strikeCounts, Sounds = list,
	SoundCounts = gateCounts, Events = if EVENTS_OVERRIDE then events else nil,
})
