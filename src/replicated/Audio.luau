--[[
Audio: plays the game's sounds on a client, through two SoundGroups: "Music" and "SFX" (everything
else). Client only (UIKit and the client scripts use it); every id and volume is in AudioConfig. A
name AudioConfig doesn't list, or an entry without an id, plays nothing.

 * Audio.Play(name, options?)  a sound effect or UI sound, heard everywhere (2D). options: Volume (a
                               share of the entry's volume) and Speed (times the entry's speed). Returns
                               whether it played (false in its Cooldown), and the Sound (not for Layers).
 * Audio.Fade(sound, seconds)  fades a Sound Audio.Play returned out and stops it (left alone if it has
                               been played again meanwhile: the swing's voice cap and fast-rate cut-off).
 * Audio.Preload()             loads every sound up front (done when a client starts). A file that fails to load (still
                               in moderation, or refused) is never picked again: a cue plays its other files.
 * Audio.Loaded(name) -> boolean   at least one of the cue's files has loaded (false until the preload has heard back):
                               the swing's sounds check it, and play today's Tap in place of a cue that can't sound.
 * Audio.Stop(name, seconds?)  stops a playing 2D cue (fading over seconds).
 * Audio.Hush(seconds)         no sound effect starts for that long (the grand reveal's silence).
 * Audio.PlayAt(name, where, options?)   a sound effect at a point or part in the world (3D; louder near). options:
                               Volume and Speed as for Play, RollOffMin / RollOffMax (studs) in place of the entry's.
 * Audio.Group(kind)           the "Music" or "SFX" SoundGroup.
 * Audio.Preview(setting, v)   a volume while its slider is dragged, before the server has it.
 * Audio.DuckMusic(db?)        turns the music down by db (the roulette reveal: -8), nil = back up;
   Audio.MusicDuck() -> number  the music's gain now wanted (MusicPlayer eases towards it).
 * Audio.StartLog() / Audio.TakeLog() -> events   Studio only (the store video, VideoTools.client): every sound that
                               starts, with its time (os.clock()), cue, id, volume, speed and, for a 3D sound, its
                               distance from the camera; and the Hush, Stop and Mark events. Off unless a take records.
   Audio.Mark(name, data?)     a marker in that log (RescueReveal: the reveal's timeline).

Volumes come from the player's MusicVolume / SfxVolume attributes when the server sets them (a
saved volume setting), and AudioConfig.DefaultVolumes otherwise. Any other Sound that appears in the
Workspace (footsteps, sounds the server plays) is put in the SFX group, so the volume covers it too.
]]
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local AudioConfig = require(ReplicatedStorage.AudioConfig)
local SoundRules = require(ReplicatedStorage.SoundRules)

local Audio = {}

local GROUP_FOR_SETTING = { MusicVolume = "Music", SfxVolume = "SFX" }
local preview = {} -- [setting] = a volume shown while its slider is dragged

function Audio.Group(kind: string): SoundGroup
	local group = SoundService:FindFirstChild(kind)
	if not group then
		group = Instance.new("SoundGroup")
		group.Name = kind
		group.Volume = 1
		group.Parent = SoundService
	end
	return group :: SoundGroup
end

-- The player's volume for "MusicVolume" or "SfxVolume" (0..1).
function Audio.Volume(setting: string): number
	if preview[setting] then
		return preview[setting]
	end
	local player = Players.LocalPlayer
	local value = player and player:GetAttribute(setting)
	return if type(value) == "number" then math.clamp(value, 0, 1) else AudioConfig.DefaultVolumes[setting]
end

local function applyVolumes()
	for setting, kind in GROUP_FOR_SETTING do
		-- At the default slider position each sound plays at its AudioConfig volume; the slider
		-- scales that (0 = silent, all the way up = 1 / the default as loud).
		Audio.Group(kind).Volume = Audio.Volume(setting) / AudioConfig.DefaultVolumes[setting]
	end
end

-- value = nil ends the preview (the saved value, once the server has it, takes over).
function Audio.Preview(setting: string, value: number?)
	preview[setting] = if value then math.clamp(value, 0, 1) else nil
	applyVolumes()
end

local function cue(name: string)
	return AudioConfig.Sfx[name] or AudioConfig.Ui[name]
end

local lastPlayed = {} -- [name] = os.clock()
local function allowed(name: string, entry): boolean
	local now = os.clock()
	if lastPlayed[name] and now - lastPlayed[name] < (entry.Cooldown or 0.05) then
		return false
	end
	lastPlayed[name] = now
	return true
end

-- The entry's variants: Ids, or its one Id ("" or nil = none).
local function idsOf(entry): { string }
	if entry.Ids then
		return entry.Ids
	end
	return if type(entry.Id) == "string" and entry.Id ~= "" then { entry.Id } else {}
end

-- What the preload heard back for each file: [asset number] = Enum.AssetFetchStatus (Audio.Preload).
local fetched = {}
local function assetNumber(soundId: string): string
	return string.match(soundId, "%d+") or soundId
end
local function failed(soundId: string): boolean
	local status = fetched[assetNumber(soundId)]
	return status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut
end
-- The variants that may play: every one but those that failed to load.
local function playableIds(entry): { string }
	local ids = idsOf(entry)
	for _, soundId in ids do
		if failed(soundId) then
			local kept = {}
			for _, other in ids do
				if not failed(other) then
					table.insert(kept, other)
				end
			end
			return kept
		end
	end
	return ids
end

local lastVariant = {} -- [name] = the variant played last (the next one differs)
local shuffleBags = {} -- [cue name] = a SoundRules.ShuffleNext bag
local function pickId(name: string, entry): string?
	local ids = playableIds(entry)
	if #ids == 0 then
		return nil
	end
	if entry.Bag then
		-- (never among the last ones played: SoundRules.BagNext)
		shuffleBags[name] = shuffleBags[name] or {}
		return ids[SoundRules.BagNext(shuffleBags[name], #ids, math.random)]
	end
	if entry.Shuffle then
		-- (a shuffled order: SoundRules.ShuffleNext)
		shuffleBags[name] = shuffleBags[name] or {}
		return ids[SoundRules.ShuffleNext(shuffleBags[name], #ids, math.random)]
	end
	local index = SoundRules.PickVariant(#ids, lastVariant[name], math.random)
	lastVariant[name] = index
	return ids[index]
end

local function speedOf(entry, options): number
	local jitter = entry.PitchJitter or 0
	local speed = (entry.Speed or 1) * (options and options.Speed or 1)
	return speed * (1 + (math.random() * 2 - 1) * jitter)
end

local function newSound(entry, name: string, soundId: string): Sound
	local sound = Instance.new("Sound")
	sound.Name = "SFX_" .. name
	sound.SoundId = soundId
	sound.Volume = entry.Volume or 0.5
	sound.PlaybackSpeed = entry.Speed or 1
	sound.SoundGroup = Audio.Group("SFX")
	return sound
end

-- The 2D Sounds, reused: [key|soundId] = the entry's Voices copies, played round-robin (a new play takes
-- the oldest copy, so at most Voices of one sound ever overlap).
local pooled = {}
local nextVoice = {}
local function voiceFor(key: string, entry, soundId: string): Sound
	local poolKey = key .. "|" .. soundId
	local voices = pooled[poolKey]
	if not voices then
		voices = {}
		for index = 1, math.max(1, entry.Voices or 1) do
			local sound = newSound(entry, key, soundId)
			sound.Name = `SFX_{key}_{index}`
			sound.Parent = SoundService
			voices[index] = sound
		end
		pooled[poolKey] = voices
		nextVoice[poolKey] = 1
	end
	local index = nextVoice[poolKey]
	nextVoice[poolKey] = index % #voices + 1
	return voices[index]
end

-- Studio only: the store video's sound log (VideoTools.client starts it for a take and takes it back after).
local IS_STUDIO = RunService:IsStudio()
local soundLog = nil -- { events } while a take records
function Audio.StartLog()
	soundLog = if IS_STUDIO then {} else nil
end
function Audio.TakeLog()
	local events = soundLog or {}
	soundLog = nil
	return events
end
local function logEvent(event)
	if soundLog then
		event.At = os.clock()
		table.insert(soundLog, event)
	end
end
function Audio.Mark(name: string, data)
	logEvent({ Kind = "Mark", Name = name, Data = data })
end

local plays = setmetatable({}, { __mode = "k" }) -- [Sound] = how many times it has been played (Audio.Fade's guard)
local fades = setmetatable({}, { __mode = "k" }) -- [Sound] = its fade-out tween in progress
local function playPooled(key: string, entry, options): Sound?
	local soundId = pickId(key, entry)
	if not soundId then
		return nil
	end
	local sound = voiceFor(key, entry, soundId)
	if fades[sound] then
		fades[sound]:Cancel()
		fades[sound] = nil
	end
	plays[sound] = (plays[sound] or 0) + 1
	sound.Volume = (entry.Volume or 0.5) * (options and options.Volume or 1)
	sound.PlaybackSpeed = speedOf(entry, options)
	sound.TimePosition = entry.StartAt or 0
	sound:Play()
	logEvent({ Kind = "Play", Name = key, Id = soundId, Volume = sound.Volume, Speed = sound.PlaybackSpeed, StartAt = entry.StartAt })
	return sound
end

function Audio.Fade(sound: Sound, seconds: number)
	local played = plays[sound]
	if not sound.IsPlaying then
		return
	end
	if fades[sound] then
		fades[sound]:Cancel()
	end
	local tween = game:GetService("TweenService"):Create(sound, TweenInfo.new(math.max(seconds, 0.001)), { Volume = 0 })
	fades[sound] = tween
	tween.Completed:Connect(function(state)
		if state == Enum.PlaybackState.Completed and plays[sound] == played then
			sound:Stop()
		end
		if fades[sound] == tween then
			fades[sound] = nil
		end
	end)
	tween:Play()
end

-- A cue with Layers plays each layer together (a layer may start Delay seconds later), as one sound
-- with one Cooldown.
local musicDuck = 1
function Audio.DuckMusic(db: number?)
	musicDuck = if type(db) == "number" then 10 ^ (db / 20) else 1
end

function Audio.MusicDuck(): number
	return musicDuck
end

-- No sound effect starts for `seconds` (the grand reveal's real silence before its landing): Play and PlayAt refuse.
local hushUntil = 0
function Audio.Hush(seconds: number)
	hushUntil = os.clock() + seconds
	logEvent({ Kind = "Hush", Seconds = seconds })
end

-- Stops a 2D cue that is playing (every copy of it), fading over `seconds` (0: at once). (The grand reveal's riser when a
-- tap skips its build-up.)
function Audio.Stop(name: string, seconds: number?)
	logEvent({ Kind = "Stop", Name = name, Seconds = seconds or 0 })
	for poolKey, voices in pooled do
		if string.sub(poolKey, 1, #name + 1) == name .. "|" then
			for _, sound in voices do
				if sound.IsPlaying then
					if (seconds or 0) > 0 then
						local tween = game:GetService("TweenService"):Create(sound, TweenInfo.new(seconds), { Volume = 0 })
						tween.Completed:Connect(function()
							sound:Stop()
						end)
						tween:Play()
					else
						sound:Stop()
					end
				end
			end
		end
	end
end

function Audio.Play(name: string, options: { Volume: number?, Speed: number? }?): (boolean, Sound?)
	if os.clock() < hushUntil then
		return false, nil
	end
	local entry = cue(name)
	if not entry or not allowed(name, entry) then
		return false, nil
	end
	if entry.Layers then
		for index, layer in entry.Layers do
			if (layer.Delay or 0) > 0 then
				task.delay(layer.Delay, playPooled, name .. index, layer, options)
			else
				playPooled(name .. index, layer, options)
			end
		end
	else
		return true, playPooled(name, entry, options)
	end
	return true, nil
end

-- Loads every sound effect and UI sound up front, so the first tap or click isn't silent while it loads.
function Audio.Preload()
	local sounds = {}
	for _, list in { AudioConfig.Sfx, AudioConfig.Ui } do
		for name, entry in list do
			for index, part in entry.Layers or { entry } do
				local key = if entry.Layers then name .. index else name
				for _, soundId in idsOf(part) do
					local voices = pooled[key .. "|" .. soundId]
					if not voices then
						voiceFor(key, part, soundId)
						voices = pooled[key .. "|" .. soundId]
					end
					table.insert(sounds, voices[1])
				end
			end
		end
	end
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, sounds, function(contentId: string, status: Enum.AssetFetchStatus)
			fetched[assetNumber(contentId)] = status
		end)
		-- (and a file fetched but that can't play as a sound counts as failed too)
		for _, sound in sounds do
			if not sound.IsLoaded and fetched[assetNumber(sound.SoundId)] == Enum.AssetFetchStatus.Success then
				fetched[assetNumber(sound.SoundId)] = Enum.AssetFetchStatus.Failure
			end
		end
	end)
end

function Audio.Loaded(name: string): boolean
	local entry = cue(name)
	if not entry then
		return false
	end
	for _, soundId in idsOf(entry) do
		if fetched[assetNumber(soundId)] == Enum.AssetFetchStatus.Success then
			return true
		end
	end
	return false
end

-- where: a BasePart (the sound follows it) or a Vector3.
function Audio.PlayAt(name: string, where: BasePart | Vector3, options: { Volume: number?, Speed: number?, RollOffMin: number?, RollOffMax: number?, RollOffMode: Enum.RollOffMode? }?)
	if os.clock() < hushUntil then
		return
	end
	local entry = cue(name)
	if not entry or not allowed(name .. tostring(where), entry) then
		return
	end
	local soundId = pickId(name, entry)
	if not soundId then
		return
	end
	local holder
	if typeof(where) == "Vector3" then
		holder = Instance.new("Attachment")
		holder.Name = "SoundSpot"
		holder.WorldPosition = where
		holder.Parent = Workspace.Terrain
	end
	local sound = newSound(entry, name, soundId)
	sound.Volume = (entry.Volume or 0.5) * (options and options.Volume or 1)
	sound.PlaybackSpeed = speedOf(entry, options)
	sound.RollOffMinDistance = options and options.RollOffMin or entry.RollOffMin or 12
	sound.RollOffMaxDistance = options and options.RollOffMax or entry.RollOffMax or 160
	if options and options.RollOffMode then
		sound.RollOffMode = options.RollOffMode
	end
	sound.Parent = holder or where
	sound.TimePosition = entry.StartAt or 0
	sound:Play()
	if soundLog then
		local at = if typeof(where) == "Vector3" then where else (where :: BasePart).Position
		local camera = Workspace.CurrentCamera
		logEvent({ Kind = "Play", Name = name, Id = soundId, Volume = sound.Volume, Speed = sound.PlaybackSpeed, StartAt = entry.StartAt,
			Distance = if camera then (camera.CFrame.Position - at).Magnitude else 0, RollOffMin = sound.RollOffMinDistance, RollOffMax = sound.RollOffMaxDistance })
	end
	task.delay(entry.Lifetime or 4, function()
		sound:Destroy()
		if holder then
			holder:Destroy()
		end
	end)
end

if RunService:IsClient() then
	applyVolumes()
	Audio.Preload()
	local player = Players.LocalPlayer
	for setting in GROUP_FOR_SETTING do
		player:GetAttributeChangedSignal(setting):Connect(applyVolumes)
	end
	-- Sounds the game didn't make through here (footsteps, the server's hit sounds) follow the
	-- SFX slider too.
	local sfx = Audio.Group("SFX")
	local function adopt(sound: Instance)
		if sound:IsA("Sound") and sound.SoundGroup == nil then
			sound.SoundGroup = sfx
		end
	end
	for _, descendant in Workspace:GetDescendants() do
		adopt(descendant)
	end
	Workspace.DescendantAdded:Connect(adopt)
end

return Audio
