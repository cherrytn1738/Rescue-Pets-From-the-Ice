--[[
music_take.luau - plays one music track on a Play CLIENT for tools/record_loopback.py to record (the store video's
music candidates: tools/make_store_video.py --music). Set ID, FROM (s), SECONDS and TAKES before running.

The game's own sounds are held silent meanwhile (the "Music" and "SFX" SoundGroups at 0, every frame), so only this
track plays: 3 s of silence, the track from FROM for SECONDS, 2 s of silence, the same again (TAKES times). Two
takes of the same audio must match sample for sample once aligned: if anything else on the PC played, they won't, and
the recording is thrown away. Studio plays no sound while it isn't the front window: record_loopback.py keeps it in
front, so run this only while nobody is using the PC.

    python tools/record_loopback.py raw/music/NAME.wav --seconds 70 --takes 2 --take-seconds 29   (start it first)
    then this script through MCP's execute_luau on the Client, with `local ID, FROM, SECONDS, TAKES = ...` put first.
]]
local ID = ID or 91954529561480
local FROM = FROM or 0
local SECONDS = SECONDS or 10
local TAKES = TAKES or 2

local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")

local group = Instance.new("SoundGroup")
group.Name = "MusicTakeGroup"
group.Volume = 1
group.Parent = SoundService
local sound = Instance.new("Sound")
sound.Name = "MusicTake"
sound.SoundId = "rbxassetid://" .. ID
sound.SoundGroup = group
sound.Volume = 0.5
sound.Parent = SoundService

local muted = {}
local hold = RunService.Heartbeat:Connect(function()
	for _, child in SoundService:GetChildren() do
		if child:IsA("SoundGroup") and child ~= group then
			if muted[child] == nil then
				muted[child] = child.Volume
			end
			child.Volume = 0
		end
	end
end)

local t0 = os.clock()
while not sound.IsLoaded and os.clock() - t0 < 15 do
	task.wait(0.05)
end
local report = {}
if sound.IsLoaded then
	task.wait(3) -- (time for the recorder to start)
	for take = 1, TAKES do
		sound.TimePosition = FROM
		sound:Play()
		task.wait(SECONDS)
		table.insert(report, string.format("take %d: at %.2f", take, sound.TimePosition))
		sound:Stop()
		task.wait(2)
	end
else
	table.insert(report, "not loaded")
end
hold:Disconnect()
for child, volume in muted do
	child.Volume = volume
end
sound:Destroy()
group:Destroy()
return string.format("%d (%.1f s long): ", ID, sound.TimeLength) .. table.concat(report, ", ")
