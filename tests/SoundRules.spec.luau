-- SoundRules spec: when the game's sounds play (src/replicated/SoundRules.luau, settings in
-- AudioConfig.Rules): the tap-sound cap against an autoclicker, the other-plot rescue jingle rule (rarity
-- and distance), the building chip, the income tick and variant picking; plus AudioConfig's own entries.
-- Run: python tools/run_specs.py SoundRules
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end
	local function load(name)
		return assert(loadstring(sources[name], name))()
	end
	local SoundRules = load("SoundRules")
	local AudioConfig = load("AudioConfig")
	local RULES = AudioConfig.Rules

	-- The tap cap ---------------------------------------------------------------------------------------
	-- An autoclicker at 100 taps a second for 3 seconds: never more than MaxOverlap tap sounds at once,
	-- never two closer than MinGap, and the taps still sound (most of the time there is one playing).
	local tap = RULES.Tap
	check(tap.MaxOverlap >= 1 and tap.MaxOverlap <= 4, "a small overlap cap")
	local limiter = SoundRules.TapLimiter(tap)
	local played, lastAt, mostAtOnce = 0, -math.huge, 0
	for i = 0, 299 do
		local now = i / 100
		if limiter:Allow(now) then
			played += 1
			check(now - lastAt >= tap.MinGap - 1e-9, "taps sound at least MinGap apart")
			lastAt = now
		end
		mostAtOnce = math.max(mostAtOnce, limiter:Playing(now))
	end
	check(mostAtOnce <= tap.MaxOverlap, `at most {tap.MaxOverlap} tap sounds at once (saw {mostAtOnce})`)
	check(played <= 3 / tap.MinGap + 1, "an autoclicker can't play more than one sound per MinGap")
	check(played >= 3 * tap.MaxOverlap / tap.Length * 0.5, `fast tapping still sounds ({played} in 3 s)`)
	-- a normal fast player (8 taps a second) hears every tap
	local human = SoundRules.TapLimiter(tap)
	local heard = 0
	for i = 0, 23 do
		if human:Allow(i / 8) then
			heard += 1
		end
	end
	check(heard == 24, "every tap sounds at 8 taps a second")
	-- a crazy burst at one instant gives one sound, not dozens
	local burst = SoundRules.TapLimiter(tap)
	local inBurst = 0
	for _ = 1, 50 do
		if burst:Allow(10) then
			inBurst += 1
		end
	end
	check(inBurst == 1, "50 taps in the same frame play one sound")
	-- the streak pitch
	check(SoundRules.TapSpeed(0, tap) == 1, "a single tap at normal pitch")
	check(math.abs(SoundRules.TapSpeed(tap.StreakMax, tap) - (1 + tap.StreakPitch)) < 1e-9, "a long streak at most StreakPitch higher")
	check(SoundRules.TapSpeed(tap.StreakMax * 5, tap) == SoundRules.TapSpeed(tap.StreakMax, tap), "the streak pitch is capped")
	check(tap.StreakPitch <= 0.15, "the streak lift stays small")

	-- Rescue jingles: own plot always, other plots only the rarest, nearby, quieter -------------------------
	local other = RULES.OtherPlots
	check(other.MaxDistance == 60, "other plots are heard within 60 studs")
	check(other.Volume > 0 and other.Volume < 1, "other plots' jingles are quieter")
	for _, rarity in { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" } do
		local cue, volume = SoundRules.RescueCue(true, rarity, 500, other)
		check(cue == "Rescue" .. rarity and volume == 1, `your own {rarity} jingle always plays, at full volume, at any distance`)
		check(AudioConfig.Sfx[cue] ~= nil, `a jingle for {rarity}`)
		local near = SoundRules.RescueCue(false, rarity, 10, other)
		local rare = rarity == "Legendary" or rarity == "Mythic"
		check((near ~= nil) == rare, `another plot's {rarity} jingle {if rare then "plays" else "is silent"} nearby`)
	end
	local cue, volume = SoundRules.RescueCue(false, "Mythic", 60, other)
	check(cue == "RescueMythic" and volume == other.Volume, "another plot's Mythic at exactly 60 studs, quieter")
	check(SoundRules.RescueCue(false, "Mythic", 60.5, other) == nil, "...and not past 60 studs")
	check(SoundRules.RescueCue(false, "Legendary", 0 / 0, other) == nil, "an unknown distance is silent")
	check(SoundRules.RescueCue(true, nil, 0, other) == nil, "no rarity, no jingle")
	-- jingles grow grander: each rarity's jingle at least as loud as the one below
	local lastVolume = 0
	for _, rarity in { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" } do
		check(AudioConfig.Sfx["Rescue" .. rarity].Volume >= lastVolume, `{rarity}'s jingle isn't quieter than the rarity below`)
		lastVolume = AudioConfig.Sfx["Rescue" .. rarity].Volume
	end

	-- Building chips: own plot only, occasional, never right after a tap ----------------------------------
	local chips = RULES.BuildingChip
	local always = function()
		return 0
	end
	local gate = SoundRules.ChipGate(chips, always)
	check(not gate:Allow(100, false, nil), "never a chip from another plot")
	local chipCount = 0
	for i = 0, 999 do -- a building hitting your block 10 times a second for 100 seconds
		if gate:Allow(i / 10, true, nil) then
			chipCount += 1
		end
	end
	check(chipCount <= 100 / chips.MinGap + 1, `at most one chip every {chips.MinGap} s ({chipCount} in 100 s)`)
	check(chipCount >= 1, "chips do happen")
	local quiet = SoundRules.ChipGate(chips, always)
	check(not quiet:Allow(50, true, 50 - chips.QuietAfterTap / 2), "no chip just after your own tap")
	check(quiet:Allow(50, true, 50 - chips.QuietAfterTap - 0.01), "...a chip once the tap is past")
	local never = SoundRules.ChipGate(chips, function()
		return 0.999
	end)
	check(not never:Allow(10, true, nil), "a failed chance plays nothing")
	check(chips.Chance > 0 and chips.Chance < 1, "chips are a chance, not every gap")
	check(AudioConfig.Sfx.BuildingChip.Volume <= AudioConfig.Sfx.Tap.Volume / 2, "a chip is much quieter than a tap")

	-- The income tick -------------------------------------------------------------------------------------
	local tick = SoundRules.TickGate(RULES.CrystalTick, always)
	local ticks = 0
	for i = 0, 99 do -- crystals rising 4 times a second for 25 seconds (and every chance taken)
		if tick:Allow(i / 4, nil) then
			ticks += 1
		end
	end
	check(ticks <= 25 / RULES.CrystalTick.MinGap + 1, "the income tick is occasional")
	check(RULES.CrystalTick.Chance > 0 and RULES.CrystalTick.Chance < 1, "...and a chance, so it isn't a clock")
	local unlucky = SoundRules.TickGate(RULES.CrystalTick, function()
		return 0.999
	end)
	check(not unlucky:Allow(5, nil) and not unlucky:Allow(5 + RULES.CrystalTick.MinGap / 2, nil), "a missed chance waits a full gap")
	check(not SoundRules.TickGate(RULES.CrystalTick, always):Allow(10, 9.9), "no tick while tapping")
	check(AudioConfig.Sfx.CrystalTick.Volume <= 0.1, "the income tick is very soft")

	-- Variants never repeat back to back ----------------------------------------------------------------
	local seed = 7
	local function random(n)
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed % n + 1
	end
	local last = nil
	local seen = {}
	for _ = 1, 200 do
		local pick = SoundRules.PickVariant(4, last, random)
		check(pick >= 1 and pick <= 4 and pick ~= last, "a variant in range, never the last one again")
		seen[pick] = true
		last = pick
	end
	check(#seen == 4, "every variant gets played")
	check(SoundRules.PickVariant(1, 1, random) == 1, "one variant always plays")

	-- The roulette's key presses: a shuffle bag (every variant once per round, a new order each round, never the same
	-- variant twice in a row, even across rounds)
	local bag, previous, rounds = {}, nil, {}
	local rng = Random.new(5)
	local function rand(n)
		return rng:NextInteger(1, n)
	end
	for round = 1, 30 do
		local seenThisRound = {}
		for _ = 1, 8 do
			local pick = SoundRules.ShuffleNext(bag, 8, rand)
			check(pick >= 1 and pick <= 8, "a variant 1-8")
			check(pick ~= previous, "never the same press twice in a row")
			check(not seenThisRound[pick], "each variant once per round")
			seenThisRound[pick] = true
			previous = pick
		end
		rounds[round] = true
	end
	check(SoundRules.ShuffleNext({}, 1, rand) == 1, "one variant: always it")
	-- every key-press style has at least 6 variants, uploaded; the chosen styles exist
	local roulette = AudioConfig.Roulette
	for _, style in { "A", "B", "C" } do
		local cue = AudioConfig.Sfx["RoulettePress" .. style]
		check(cue and cue.Shuffle and #cue.Ids >= 6, `key-press style {style}: at least 6 shuffled variants`)
		check(AudioConfig.Sfx["RouletteLand" .. style] ~= nil, `key-press style {style}: a landing press`)
	end
	for _, style in { "A", "B" } do
		local last = 0
		for tier = 1, 7 do
			local cue = AudioConfig.Sfx[`Ladder{style}{tier}`]
			check(cue ~= nil and cue.Volume >= last, `ladder {style} tier {tier}: each a little louder`)
			last = cue.Volume
		end
	end
	check(AudioConfig.Sfx["RoulettePress" .. roulette.Press] and AudioConfig.Sfx[`Ladder{roulette.Ladder}1`], "the chosen styles exist (one line to swap)")
	check(roulette.MusicDuckDb == -8, "the music ducks 8 dB")

	-- AudioConfig's entries -----------------------------------------------------------------------------
	local ids = {}
	for name, soundId in AudioConfig.Files do
		check(string.match(soundId, "^rbxassetid://%d+$") ~= nil, `{name} has a real asset id`)
		check(not ids[soundId], `{name}'s id is its own`)
		ids[soundId] = true
	end
	for listName, list in { Sfx = AudioConfig.Sfx, Ui = AudioConfig.Ui } do
		for name, entry in list do
			local entryIds = entry.Ids or { entry.Id }
			-- (the swing's cues wait for their upload: SWING_SPEC step 13)
			check(#entryIds >= 1 or (listName == "Sfx" and AudioConfig.SwingFiles[name] ~= nil), `{listName}.{name} has a sound`)
			for _, soundId in entryIds do
				check(ids[soundId], `{listName}.{name} uses an uploaded file`)
			end
			check(type(entry.Volume) == "number" and entry.Volume > 0 and entry.Volume <= 1, `{listName}.{name} has a volume in 0..1`)
			check((entry.PitchJitter or 0) <= 0.1, `{listName}.{name} jitters its pitch only a little`)
		end
	end
	check(#AudioConfig.Sfx.Tap.Ids >= 3 and (AudioConfig.Sfx.Tap.PitchJitter or 0) > 0, "taps have variants and a random pitch")
	for _, name in { "Click", "Locked", "Open", "Close", "Invalid" } do
		check(AudioConfig.Ui[name] ~= nil, `the UI kit's {name} sound`)
	end
	for stage = 1, 4 do
		check(AudioConfig.Sfx["Crack" .. stage] ~= nil, `crack stage {stage} has a sound`)
	end
	for _, name in { "Shatter", "GoldenSparkle", "BuyBuilding", "BuyUpgrade", "Rebirth", "BookPage", "BookNew", "Heartbeat", "CometLand", "CometTap" } do
		check(AudioConfig.Sfx[name] ~= nil, `the {name} sound`)
	end
	-- music: the two original winter tracks (tools/make_music.py), and the event's two carols, all uploaded
	for _, name in { "Plaza", "Plot" } do
		local track = AudioConfig.Music[name]
		check(track and type(track.Id) == "string" and string.match(track.Id, "^rbxassetid://%d+$") ~= nil and track.Volume > 0 and track.Volume <= 1,
			`the {name} music has an uploaded track`)
		local carol = AudioConfig.EventMusic.Christmas[name]
		check(carol and string.match(carol.Id, "^rbxassetid://%d+$") ~= nil and carol.Id ~= track.Id, `the Christmas {name} music is its own track`)
	end
	check(AudioConfig.Music.FadeSeconds > 0, "music crossfades")

	-- The swing's sounds (SWING_SPEC section 13; AudioConfig.Swing) ----------------------------------------------
	local MIX = AudioConfig.Swing
	local files, impacts = 0, 0
	for cueName, names in AudioConfig.SwingFiles do
		files += #names
		check(AudioConfig.Sfx[cueName] ~= nil and AudioConfig.Sfx[cueName].Bag, `{cueName}: a cue drawing from a bag`)
		if string.sub(cueName, 1, 6) == "Impact" then
			impacts += 1
			check(#names == 3, `{cueName}: 3 variants (pitch, volume and the bag do the rest)`)
		end
	end
	check(impacts == 5 and files == 32, "32 uploads: 5 families' impacts, whooshes and notes, and the shared layers")
	for cueName, names in AudioConfig.SwingFiles do
		check(#AudioConfig.Sfx[cueName].Ids == #names, `{cueName}: every file uploaded (an id each)`)
	end
	for _, family in { "Pick", "Hammer", "Axe", "Sword", "Spear" } do
		check(AudioConfig.SwingFiles["Whoosh" .. family] and AudioConfig.SwingFiles["Impact" .. family] and AudioConfig.SwingFiles["Note" .. family],
			`{family}: its own whoosh, impact and marimba note`)
	end
	check(MIX.Whoosh.Db == -14 and MIX.Impact.Db == -4 and MIX.Note.Db == -9 and MIX.Sparkle.Db == -27 and MIX.Finisher.Db == -2
		and MIX.Chord.Db == -8, "the layers' levels (section 13's table)")
	check(math.abs(MIX.Reference * SoundRules.Gain(MIX.Impact.Db) - AudioConfig.Sfx.Tap.Volume) < 0.01, "the impact is as loud as today's tap")
	check(MIX.Impact.Jitter == 0.03 and MIX.Whoosh.Jitter == 0.06 and MIX.Body.Jitter == 0.04 and MIX.Note.Jitter == nil,
		"pitch jitter: impact +-3%, whoosh +-6%, thump +-4%, the note none (it is the streak's scale)")
	-- levels: within +-1 dB of the layer's
	local lowest, highest = math.huge, 0
	for i = 1, 400 do
		local level = SoundRules.Level(MIX.Impact.Db, MIX, math.random)
		lowest, highest = math.min(lowest, level), math.max(highest, level)
	end
	check(lowest >= MIX.Reference * SoundRules.Gain(MIX.Impact.Db - 1) - 1e-9 and highest <= MIX.Reference * SoundRules.Gain(MIX.Impact.Db + 1) + 1e-9,
		"each play within +-1 dB")
	check(highest / lowest > SoundRules.Gain(1.5), "...and it really varies")
	check(math.abs(SoundRules.Semitones(12) - 2) < 1e-9 and math.abs(SoundRules.Semitones(7) - 1.4983) < 1e-3, "a note's speed: 2^(semitones/12)")
	local pitchLow, pitchHigh = math.huge, 0
	for i = 1, 400 do
		local speed = SoundRules.Pitch(0.8, 0.05, math.random)
		pitchLow, pitchHigh = math.min(pitchLow, speed), math.max(pitchHigh, speed)
	end
	check(pitchLow >= 0.8 * 0.95 - 1e-9 and pitchHigh <= 0.8 * 1.05 + 1e-9 and pitchHigh > pitchLow, "the pitch within +-jitter")
	-- the bag: 3 variants never the last one again; 5 never the last two
	for _, count in { 3, 5 } do
		local bag, recent, used = {}, {}, {}
		local memory = if count >= 4 then 2 else 1
		local ok = true
		for i = 1, 600 do
			local pick = SoundRules.BagNext(bag, count, math.random)
			for back = 1, math.min(memory, #recent) do
				if recent[#recent - back + 1] == pick then
					ok = false
				end
			end
			table.insert(recent, pick)
			used[pick] = (used[pick] or 0) + 1
		end
		check(ok, `the bag of {count}: never among the last {memory}`)
		local all = true
		for index = 1, count do
			all = all and (used[index] or 0) > 600 / count * 0.6
		end
		check(all, `the bag of {count}: every variant used often`)
	end
	-- the fast rules: from 6 taps a second
	check(not SoundRules.SwingMix(5.9, MIX).Fast and SoundRules.SwingMix(5.9, MIX).ImpactLength == nil, "under 6 a second: whole impacts")
	local fastMix = SoundRules.SwingMix(10, MIX)
	check(fastMix.Fast and fastMix.ImpactLength == 0.12 and fastMix.SparkleDb == -3, "from 6 a second: impacts end at 120 ms, the sparkle 3 dB down")
	check(not SoundRules.SwingMix(nil, MIX).Fast, "a single tap: no fast rules")
	local gate = SoundRules.WhooshGate(MIX)
	local whooshes, quiet, lastWhoosh, closest = 0, true, -math.huge, math.huge
	for i = 0, 99 do
		local now = i / 10
		local plays, db = gate:Allow(now, 10)
		if plays then
			whooshes += 1
			quiet = quiet and db == -6
			closest = math.min(closest, now - lastWhoosh)
			lastWhoosh = now
		end
	end
	check(whooshes == 50 and quiet and closest >= 0.07, "at 10 a second: a whoosh on every other swing, 6 dB down, never within 70 ms")
	local slow = SoundRules.WhooshGate(MIX)
	local every = true
	for i = 0, 9 do
		local plays, db = slow:Allow(i / 3, 3)
		every = every and plays and db == 0
	end
	check(every, "at 3 a second: a whoosh on every swing at its own level")
	-- at most 3 impacts at once: the 4th takes the oldest
	local voices = SoundRules.Voices(MIX.Impact.Voices)
	local sounding, maxSounding, stolenOldest = {}, 0, true
	for i = 1, 50 do
		local now = i / 10
		local steal = voices:Start(now, 0.4, i)
		if steal then
			stolenOldest = stolenOldest and steal == i - 3
		end
		local count = 0
		for _, voice in voices.playing do
			if voice.ends > now then
				count += 1
			end
		end
		maxSounding = math.max(maxSounding, count)
	end
	check(maxSounding == 3 and stolenOldest, "at most 3 impacts at once, the oldest fading out for a new one")
	check(MIX.Impact.VoiceFade == 0.025, "...over 25 ms")

	-- Other players' contacts (SWING_SPEC section 11; SoundRules.OtherSwings, settings SwingConfig.Others: checked in
	-- tests/SwingConfig.spec.luau): their impact only, quieter, 3D; capped per player, in total, and in fast chop
	local others = MIX.Others
	check(others and others.Db == -10 and others.RollOffMax == 60 and others.RollOffMin < others.RollOffMax, "others' impacts: -10 dB, gone by 60 studs")
	local OTHERS = { PerPlayer = 4, Total = 12, ChopEvery = 2 }
	local gate = SoundRules.OtherSwings(OTHERS)
	check(not gate:Allow(0, "a", false, 71, 70), "none beyond the distance")
	check(not gate:Allow(0, "a", false, 0 / 0, 70), "...nor at a distance that isn't a number")
	local shown = 0
	for i = 0, 99 do -- one player tapping 10 a second for 10 s
		if gate:Allow(i / 10, "a", false, 20, 70) then
			shown += 1
		end
	end
	check(shown == 40, `one player at 10 a second: 4 a second shown ({shown} in 10 s)`)
	local inWindow, worst = {}, 0
	local everyone = SoundRules.OtherSwings(OTHERS)
	for i = 0, 199 do -- six players tapping 10 a second each, 10 s
		local now = i / 20
		for p = 1, 6 do
			if everyone:Allow(now + p * 0.001, p, false, 30, 70) then
				table.insert(inWindow, now)
			end
		end
		while inWindow[1] and now - inWindow[1] >= 1 - 1e-6 do -- (a sliding second: the step exactly 1 s back is out)
			table.remove(inWindow, 1)
		end
		worst = math.max(worst, #inWindow)
	end
	check(worst <= 12, `six players: at most 12 a second from everyone (saw {worst})`)
	local chops = SoundRules.OtherSwings(OTHERS)
	local chopShown = 0
	for i = 0, 9 do -- fast chops at 2.5 a second: under the cap, so only the every-other rule counts
		if chops:Allow(i * 0.4, "c", true, 10, 70) then
			chopShown += 1
		end
	end
	check(chopShown == 5, `of a player's fast chops, every second one ({chopShown} of 10)`)
	local single = SoundRules.OtherSwings(OTHERS)
	local slowShown = 0
	for i = 0, 9 do
		if single:Allow(i * 0.5, "s", false, 10, 70) then
			slowShown += 1
		end
	end
	check(slowShown == 10, "single swings at 2 a second: every one")
	single:Forget("s")
	check(single.players.s == nil and single.chops.s == nil, "Forget (they left) drops their counts")

	-- The hover tick (HoverClick.client): an uploaded sound, very quiet, at most one every 0.08 s
	local hover = AudioConfig.Ui.Hover
	check(hover ~= nil and type(hover.Id) == "string" and string.match(hover.Id, "^rbxassetid://%d+$") ~= nil, "Ui.Hover has an uploaded id")
	check(hover ~= nil and hover.Volume > 0 and hover.Volume <= 0.12, "the hover tick is very quiet")
	check(hover ~= nil and hover.Volume < AudioConfig.Ui.Click.Volume, "...quieter than a click")
	check(RULES.Hover and RULES.Hover.MinGap == 0.08, "at most one hover tick every 0.08 s")
	check(hover ~= nil and (hover.Cooldown or 0) >= RULES.Hover.MinGap, "...the sound's own cooldown agrees")

	return passed
end
