--[[
SwingSounds (client): your swing's sounds (store-assets/visual-review/swings/SWING_SPEC.md, sections 13 and 14), through
Audio so the Sound effects volume applies. Levels, pitches and the fast-rate rules: AudioConfig.Swing and SoundRules'
swing rules; the tier's pitch and body level: SwingRules.Curve. Each cue plays nothing until its files are uploaded
(AudioConfig.SwingFiles); until the family's impact is, Contact answers false and TapFeedback plays today's Tap.
 * SwingSounds.Whoosh(familyName, tier, chop?, rate?)   at the strike's start (PickSwing): the family's whoosh, lower
                                          and longer by the tier's weight; from the fast rate only every other swing,
                                          quieter (SoundRules.WhooshGate); a fast chop's a little higher and quieter
 * SwingSounds.Contact(hit) -> boolean    at contact: the impact (the family's, from its bag; the tier's pitch, the
                                          streak's note), the body thump (heavier tools), the crystal tink (the note
                                          too), the ice crackle a moment later. hit: { Family, Tier, Rate?, Accent?,
                                          Note? (semitones: the Rhythm Streak's), Top? (the streak's top step: the
                                          sparkle) }. At most AudioConfig.Swing.Impact.Voices impacts sound at once
                                          (the oldest fades out); from the fast rate the impacts are cut short.
 * SwingSounds.FinisherWhoosh(tier)         the finisher's strike start (section 10): its longer, deeper whoosh in
                                          place of the family's
   (a hit with Finisher = true: the finisher's impact, a crunch, a boom and a glass burst, over the family's)
 * SwingSounds.Tick() -> boolean            Auto Pick's tap riding on your contact: a quieter, higher crystal tink
   (a hit's Db: every layer that much quieter: Auto Pick's own swing)
 * SwingSounds.Fizzle(tier, note)        the Rhythm Streak broke: three notes falling from the one it had (semitones)
 * SwingSounds.Chord(tier)               a final blow during a streak: the resolving chord in the streak's key
 * SwingSounds.Other(familyName, tier, note?, at)   another player's contact (section 11): their family's impact only,
                                          AudioConfig.Swing.Others.Db quieter, 3D at the contact (gone by its RollOffMax),
                                          at the tier's pitch and their streak's note; the old Tap until it's uploaded
 * SwingSounds.Ready(familyName) -> boolean   the family's impact can play (uploaded)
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

local function ready(cueName: string): boolean
	local entry = AudioConfig.Sfx[cueName]
	return entry ~= nil and entry.Ids ~= nil and #entry.Ids > 0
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

function SwingSounds.Contact(hit): boolean
	local familyName = hit.Family or "Pick"
	if not SwingSounds.Ready(familyName) then
		return false
	end
	local curve = SwingRules.Curve(hit.Tier)
	local mix = SoundRules.SwingMix(hit.Rate, MIX)
	local accent = if hit.Accent then SwingConfig.Rhythm.Fast.AccentDb else 0
	local note = if type(hit.Note) == "number" then SoundRules.Semitones(hit.Note) else 1
	local jitter = if hit.Note then MIX.Impact.StreakJitter else MIX.Impact.Jitter
	local impactSpeed = curve.ImpactPitch * note
	local now = os.clock()
	local quieter = if type(hit.Db) == "number" then hit.Db else 0 -- (Auto Pick's swing: SwingConfig.AutoPick.Db)

	-- the impact: at most Voices at once (a new one fades the oldest out), cut short at a fast rate
	local sound = play("Impact" .. familyName, MIX.Impact.Db + accent + quieter, SoundRules.Pitch(impactSpeed, jitter, math.random))
	if sound then
		local length = mix.ImpactLength or (if sound.TimeLength > 0 then sound.TimeLength / sound.PlaybackSpeed else 0.4)
		local steal = impactVoices:Start(now, length, sound)
		if steal and steal ~= sound then
			Audio.Fade(steal, MIX.Impact.VoiceFade)
		end
		if mix.ImpactLength then
			task.delay(mix.ImpactLength, Audio.Fade, sound, 0.015)
		end
	end
	-- the body thump (from the tier's weight Body.From)
	if curve.BodyDb then
		play("SwingBody", curve.BodyDb + quieter, SoundRules.Pitch(1, MIX.Body.Jitter, math.random))
	end
	-- the finisher: its own impact over the family's
	if hit.Finisher then
		play("FinisherImpact", MIX.Finisher.Db, SoundRules.Pitch(curve.ImpactPitch, MIX.Finisher.Jitter, math.random))
	end
	-- the crystal tink: the note, no jitter
	play("CrystalTink", MIX.Tink.Db + accent + quieter, impactSpeed)
	-- the streak's top: the sparkle on every strike, in the key
	local streak = SwingConfig.Streak
	if hit.Top and streak then
		play("StreakSparkle", MIX.Streak.SparkleDb + streak.Volume, curve.ImpactPitch * SoundRules.Semitones(streak.BaseNote))
	end
	-- the ice crackle, a moment later
	local delay = MIX.Crackle.DelayMin + math.random() * (MIX.Crackle.DelayMax - MIX.Crackle.DelayMin)
	task.delay(delay, play, "IceCrackle", MIX.Crackle.Db + mix.CrackleDb + quieter, SoundRules.Pitch(1, MIX.Crackle.Jitter, math.random))
	return true
end

-- Auto Pick's tap riding on your own contact (section 11): a quieter crystal tink. False until it's uploaded.
function SwingSounds.Tick(): boolean
	if not ready("CrystalTink") then
		return false
	end
	play("CrystalTink", MIX.Tink.Db - 3, SoundRules.Pitch(1.12, 0.02, math.random))
	return true
end

function SwingSounds.Other(familyName: string?, tier: number?, note: number?, at: Vector3)
	local others = MIX.Others
	local options = { RollOffMin = others.RollOffMin, RollOffMax = others.RollOffMax }
	local name = "Impact" .. (familyName or "Pick")
	if ready(name) then
		local speed = SwingRules.Curve(tier).ImpactPitch * (if note then SoundRules.Semitones(note) else 1)
		options.Volume = SoundRules.Level(MIX.Impact.Db + others.Db, MIX, math.random) -- (the cue's Volume is 1)
		options.Speed = SoundRules.Pitch(speed, if note then MIX.Impact.StreakJitter else MIX.Impact.Jitter, math.random)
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

-- The Rhythm Streak's own sounds (section 14), at the streak's Volume, in its key and the tier's pitch.
function SwingSounds.Fizzle(tier: number?, note: number)
	local streak = SwingConfig.Streak
	play("StreakFizzle", MIX.Streak.FizzleDb + streak.Volume, SwingRules.Curve(tier).ImpactPitch * SoundRules.Semitones(note))
end

function SwingSounds.Chord(tier: number?)
	local streak = SwingConfig.Streak
	play("StreakChord", MIX.Streak.ChordDb + streak.Volume, SwingRules.Curve(tier).ImpactPitch * SoundRules.Semitones(streak.BaseNote))
end

return SwingSounds
