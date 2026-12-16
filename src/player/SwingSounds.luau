--[[
SwingSounds (client): your swing's sounds (store-assets/visual-review/swings/SWING_SPEC.md, sections 13 and 14), through
Audio so the Sound effects volume applies. Style A (AudioConfig.Swing): an unpitched impact (the family's thock and
crunch), the family's marimba note (the only layer the Rhythm Streak's scale pitches), a low-mid thump on heavier
tiers, a quiet tiny-bell sparkle. Levels, pitches and the fast-rate rules: AudioConfig.Swing and SoundRules' swing
rules; the tier's pitch and body level: SwingRules.Curve. Each cue plays only once one of its files has loaded
(AudioConfig.SwingFiles, Audio.Loaded: not before the preload has heard back, never one still in moderation or
refused); until the family's impact can, Contact answers false and TapFeedback plays today's Tap, so a swing is
never silent.
 * SwingSounds.Whoosh(familyName, tier, chop?, rate?)   at the strike's start (PickSwing): the family's whoosh, lower
                                          and longer by the tier's weight; from the fast rate only every other swing,
                                          quieter (SoundRules.WhooshGate); a fast chop's a little higher and quieter
 * SwingSounds.Contact(hit) -> boolean    at contact: the impact (the family's, from its bag; the tier's pitch), the
                                          body thump (heavier tools), the note (the streak's, do on a lone tap) or, on a
                                          Crescendo or a final blow that resolves a streak, the chord in its place; the
                                          sparkle a moment later. hit: { Family, Tier, Rate?, Accent?, Note? (semitones),
                                          Crescendo? (which in a row), Big?, Chord? (a final blow's: { semitones }),
                                          Finisher?, Db? }. At most Impact.Voices impacts and Note.Voices notes at once
                                          (the oldest fades out); from the fast rate the impacts are cut short.
 * SwingSounds.FinisherWhoosh(tier)       the finisher's strike start (section 10): its longer, deeper whoosh
 * SwingSounds.Tick() -> boolean          Auto Pick's tap riding on your contact: a brighter sparkle
 * SwingSounds.Fizzle(familyName, note)   the Rhythm Streak broke: the family's note falling from the one it had
 * SwingSounds.Chord(familyName, notes, big?)   the chord: the family's note at each of `notes` (semitones), strummed,
                                          with the bloom (and the big one's shimmer)
 * SwingSounds.Other(familyName, tier, at)   another player's contact (section 11): their family's impact only,
                                          AudioConfig.Swing.Others.Db quieter, 3D at the contact (gone by its RollOffMax);
                                          the old Tap until it can play
 * SwingSounds.Ready(familyName) -> boolean   the family's impact can play (uploaded and loaded)
 * SwingSounds.LastChordAt() -> number   os.clock() of the last chord (a Crescendo's or a final blow's): the building
                                          attacks duck under it (AttackConfig.Rules.Sound.CrescendoDuck)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require(ReplicatedStorage.Audio)
local AudioConfig = require(ReplicatedStorage.AudioConfig)
local SoundRules = require(ReplicatedStorage.SoundRules)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)

local SwingSounds = {}

local MIX = AudioConfig.Swing
local whooshGate = SoundRules.WhooshGate(MIX)
local impactVoices = SoundRules.Voices(MIX.Impact.Voices)
local noteVoices = SoundRules.Voices(MIX.Note.Voices)

local function ready(cueName: string): boolean
	local entry = AudioConfig.Sfx[cueName]
	return entry ~= nil and entry.Ids ~= nil and #entry.Ids > 0 and Audio.Loaded(cueName)
end

function SwingSounds.Ready(familyName: string?): boolean
	return ready("Impact" .. (familyName or "Pick"))
end

-- Plays a cue at a level (dB from the reference, jittered) and a playback speed; returns the Sound.
local function play(cueName: string, db: number, speed: number): Sound?
	if not ready(cueName) then
		return nil
	end
	local _, sound = Audio.Play(cueName, { Volume = SoundRules.Level(db, MIX, math.random), Speed = speed })
	return sound
end

-- A sound kept to its voice cap: the oldest fades out when one too many plays; cut short after `cutAfter` seconds.
local function voiced(voices, sound: Sound?, fade: number, cutAfter: number?)
	if not sound then
		return
	end
	local length = cutAfter or (if sound.TimeLength > 0 then sound.TimeLength / sound.PlaybackSpeed else 0.5)
	local steal = voices:Start(os.clock(), length, sound)
	if steal and steal ~= sound then
		Audio.Fade(steal, fade)
	end
	if cutAfter then
		task.delay(cutAfter, Audio.Fade, sound, 0.015)
	end
end

function SwingSounds.Whoosh(familyName: string?, tier: number?, chop: boolean?, rate: number?)
	local name = "Whoosh" .. (familyName or "Pick")
	if not ready(name) then
		return
	end
	local plays, db = whooshGate:Allow(os.clock(), rate)
	if not plays then
		return
	end
	local curve = SwingRules.Curve(tier)
	-- (one file: its length grows as its pitch drops; the curve's WhooshLength is met by the slowing)
	local speed = SoundRules.Pitch(curve.WhooshPitch * (if chop then 1.15 else 1), MIX.Whoosh.Jitter, math.random)
	play(name, MIX.Whoosh.Db + db + (if chop then -4 else 0), speed)
end

-- The chord: the family's note at each of `notes` (semitones from its do), strummed from the lowest, over the bloom.
local lastChordAt = -math.huge
function SwingSounds.LastChordAt(): number
	return lastChordAt
end

function SwingSounds.Chord(familyName: string?, notes: { number }, big: boolean?)
	lastChordAt = os.clock()
	local streak = SwingConfig.Streak
	local cue = "Note" .. (familyName or "Pick")
	local db = MIX.Chord.Db + streak.Volume
	local sorted = table.clone(notes)
	table.sort(sorted)
	for i, semitones in sorted do
		local at = (i - 1) * (streak.Strum or 0)
		-- (each note a little quieter as the chord widens, so a six-note chord isn't louder than a four-note one)
		local level = db - 10 * math.log10(math.max(#sorted, 1) / 4)
		if at > 0 then
			task.delay(at, play, cue, level, SoundRules.Semitones(semitones))
		else
			play(cue, level, SoundRules.Semitones(semitones))
		end
	end
	play("CrescendoBloom", MIX.Chord.BloomDb + streak.Volume, SoundRules.Semitones(streak.BaseNote))
	if big then
		play("CrescendoShimmer", MIX.Chord.ShimmerDb + streak.Volume, SoundRules.Semitones(streak.BaseNote))
	end
end

function SwingSounds.Contact(hit): boolean
	local familyName = hit.Family or "Pick"
	if not SwingSounds.Ready(familyName) then
		return false
	end
	local curve = SwingRules.Curve(hit.Tier)
	local mix = SoundRules.SwingMix(hit.Rate, MIX)
	local accent = if hit.Accent then SwingConfig.Rhythm.Fast.AccentDb else 0
	local quieter = if type(hit.Db) == "number" then hit.Db else 0 -- (Auto Pick's swing: SwingConfig.AutoPick.Db)

	-- the impact (never pitched by the streak): at most Voices at once, cut short at a fast rate
	local impact = play("Impact" .. familyName, MIX.Impact.Db + accent + quieter, SoundRules.Pitch(curve.ImpactPitch, MIX.Impact.Jitter, math.random))
	voiced(impactVoices, impact, MIX.Impact.VoiceFade, mix.ImpactLength)
	-- the body thump (from the tier's weight Body.From)
	if curve.BodyDb then
		play("SwingBody", curve.BodyDb + quieter, SoundRules.Pitch(1, MIX.Body.Jitter, math.random))
	end
	-- the finisher: its own impact over the family's
	if hit.Finisher then
		play("FinisherImpact", MIX.Finisher.Db, SoundRules.Pitch(curve.ImpactPitch, MIX.Finisher.Jitter, math.random))
	end
	-- the note, or the chord in its place (one chord a hit: a Crescendo's, else a final blow's)
	local streak = SwingConfig.Streak
	if hit.Crescendo then
		SwingSounds.Chord(familyName, SwingRules.StreakVoicing(hit.Crescendo, streak, hit.Big), hit.Big)
	elseif type(hit.Chord) == "table" then
		SwingSounds.Chord(familyName, hit.Chord, false)
	else
		local semitones = if type(hit.Note) == "number" then hit.Note else streak.BaseNote
		local note = play("Note" .. familyName, MIX.Note.Db + accent + quieter, SoundRules.Semitones(semitones))
		voiced(noteVoices, note, MIX.Note.VoiceFade)
	end
	-- the sparkle, a moment later
	local delay = MIX.Sparkle.DelayMin + math.random() * (MIX.Sparkle.DelayMax - MIX.Sparkle.DelayMin)
	task.delay(delay, play, "SwingSparkle", MIX.Sparkle.Db + mix.SparkleDb + quieter, 1)
	return true
end

-- Auto Pick's tap riding on your own contact (section 11): a brighter sparkle. False until it's uploaded.
function SwingSounds.Tick(): boolean
	if not ready("SwingSparkle") then
		return false
	end
	play("SwingSparkle", MIX.Sparkle.Db + 6, 2) -- (an octave up: still in C major)
	return true
end

function SwingSounds.Other(familyName: string?, tier: number?, at: Vector3)
	local others = MIX.Others
	local options = { RollOffMin = others.RollOffMin, RollOffMax = others.RollOffMax }
	local name = "Impact" .. (familyName or "Pick")
	if ready(name) then
		options.Volume = SoundRules.Level(MIX.Impact.Db + others.Db, MIX, math.random) -- (the cue's Volume is 1)
		options.Speed = SoundRules.Pitch(SwingRules.Curve(tier).ImpactPitch, MIX.Impact.Jitter, math.random)
		Audio.PlayAt(name, at, options)
	else
		options.Volume = SoundRules.Gain(others.Db)
		Audio.PlayAt("Tap", at, options)
	end
end

function SwingSounds.FinisherWhoosh(tier: number?): boolean
	if not ready("FinisherWhoosh") then
		return false
	end
	play("FinisherWhoosh", MIX.Finisher.Db, SoundRules.Pitch(SwingRules.Curve(tier).WhooshPitch, MIX.Finisher.Jitter, math.random))
	return true
end

-- The streak broke: the family's note falling from the one it had (semitones), each a step quieter.
function SwingSounds.Fizzle(familyName: string?, note: number)
	local fizzle = MIX.Fizzle
	local cue = "Note" .. (familyName or "Pick")
	local db = fizzle.Db + SwingConfig.Streak.Volume
	for i, fall in fizzle.Fall do
		local speed = SoundRules.Semitones(note + fall)
		local level = db + (i - 1) * fizzle.Step
		if i == 1 then
			play(cue, level, speed)
		else
			task.delay((i - 1) * fizzle.Gap, play, cue, level, speed)
		end
	end
end

return SwingSounds
