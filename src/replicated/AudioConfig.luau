--[[
AudioConfig: every sound and music track the game plays, in one place (Audio, SoundRules and UIKit read it).

Every sound effect here is original, made for this game: synthesised by tools/make_sfx.py into
store-assets/audio/<Name>.ogg and uploaded as group 921449746 (tools/upload_models.py; the ids are in
store-assets/audio/upload_manifest.json). Licence: the game's own. To change one, edit make_sfx.py, re-run
it, upload the changed files (a changed sound becomes a NEW asset id) and paste the new id below.

An entry: Id ("rbxassetid://...") or Ids (variants, one picked at random, never the same twice in a row),
Volume (0..1, at the default SFX slider), and optionally Speed (playback speed, changes the pitch),
PitchJitter (a random +-share of Speed each play: 0.05 = +-5%), Voices (copies that can sound at once; a
new play takes the oldest; default 1), StartAt (seconds to skip), Cooldown (seconds before the same sound
may play again; default 0.05), RollOffMin / RollOffMax (studs, for sounds in the world), Lifetime (seconds
a 3D sound is kept). A 2D cue may instead have Layers: a list of entries played together (each may start
Delay seconds later), with the cue's one Cooldown.

Names the UI kit plays: Ui.Click (a button press), Ui.Hover (the mouse onto anything clickable), Ui.Locked (a press on a button that can't act), Ui.Open
and Ui.Close (a window), Ui.Invalid (an error), Ui.Reward.
]]
local AudioConfig = {}

local function id(number: number): string
	return "rbxassetid://" .. number
end

-- The uploaded files (store-assets/audio/<Name>.ogg; original, made for this game, group 921449746).
local Files = {
	BookNew = id(116859084848172),
	BookPage = id(72693009271940),
	BuyBuilding = id(75418146893361),
	BuyUpgrade = id(75297340858020),
	Click = id(129253337286961),
	Crack1 = id(77419908506636),
	Crack2 = id(99080075358091),
	Crack3 = id(108098856889355),
	Crack4 = id(76333914492141),
	CrystalTick = id(139889104044428),
	CometBoom = id(132584989953974),
	CometChime = id(86941192793633),
	GoldenSparkle = id(83955552934976),
	Heartbeat = id(85965699278351),
	Hover = id(78999419117044),
	Nope = id(84881498913979),
	Rebirth = id(104386884141424),
	RescueCommon = id(106813164133930),
	RescueUncommon = id(132347920075228),
	RescueRare = id(76052515314353),
	RescueEpic = id(137387529764021),
	RescueLegendary = id(133679996816314),
	RescueMythic = id(115484746980726),
	Shatter = id(93089824607966),
	TapIce1 = id(110301587734075),
	TapIce2 = id(115366712568282),
	TapIce3 = id(112949786206615),
	TapIce4 = id(93468166243831),
	WindowClose = id(123968088944203),
	WindowOpen = id(112841126634548),
	-- the Christmas event
	SleighBells = id(87117245417727),
	PresentOpen = id(78347573352981),
}
AudioConfig.Files = Files

local TAP_VARIANTS = { Files.TapIce1, Files.TapIce2, Files.TapIce3, Files.TapIce4 }

-- Where the music and sound effects sliders start (0..1) until the player's own setting is known (the
-- MusicVolume / SfxVolume player attributes, from the saved Settings, whose default is 1 too). At the default
-- each sound plays at its Volume below; a lower slider scales every sound down.
AudioConfig.DefaultVolumes = { MusicVolume = 1, SfxVolume = 1 }

-- UI sounds (UIKit buttons and windows).
AudioConfig.Ui = {
	Click = { Id = Files.Click, Volume = 0.35, PitchJitter = 0.04, Voices = 2 },
	-- the mouse moving onto anything clickable (HoverClick.client; desktop only): very short and very quiet
	Hover = { Id = Files.Hover, Volume = 0.07, PitchJitter = 0.03, Voices = 2, Cooldown = 0.08 },
	Locked = { Id = Files.Nope, Volume = 0.25, Cooldown = 0.3 },
	Open = { Id = Files.WindowOpen, Volume = 0.35 },
	Close = { Id = Files.WindowClose, Volume = 0.3 },
	Invalid = { Id = Files.Nope, Volume = 0.4, Cooldown = 0.3 },
	Reward = { Id = Files.BookNew, Volume = 0.5 },
}

-- Sound effects.
AudioConfig.Sfx = {
	-- your own taps on the ice (TapFeedback; capped by Rules.Tap): a soft, close "crystal-soft" tap (a low-mid tock, a
	-- muted crunch under 3 kHz, a faint glassy tail), easy on the ear after thousands of repeats
	Tap = { Ids = TAP_VARIANTS, Volume = 0.4, PitchJitter = 0.06, Voices = 3, Cooldown = 0 },
	-- your buildings' hits, now and then (IceBlocks; Rules.BuildingChip): the tap sound, lower and quiet
	BuildingChip = { Ids = TAP_VARIANTS, Volume = 0.12, Speed = 0.78, PitchJitter = 0.05 },
	-- your block's crack stages (20/40/60/80%), each deeper
	Crack1 = { Id = Files.Crack1, Volume = 0.4 },
	Crack2 = { Id = Files.Crack2, Volume = 0.45 },
	Crack3 = { Id = Files.Crack3, Volume = 0.5 },
	Crack4 = { Id = Files.Crack4, Volume = 0.55 },
	Shatter = { Id = Files.Shatter, Volume = 0.55 },
	-- the rescue jingle by rarity (your own; other plots: Rules.OtherPlots)
	RescueCommon = { Id = Files.RescueCommon, Volume = 0.45 },
	RescueUncommon = { Id = Files.RescueUncommon, Volume = 0.48 },
	RescueRare = { Id = Files.RescueRare, Volume = 0.5 },
	RescueEpic = { Id = Files.RescueEpic, Volume = 0.55 },
	RescueLegendary = { Id = Files.RescueLegendary, Volume = 0.6 },
	RescueMythic = { Id = Files.RescueMythic, Volume = 0.65 },
	GoldenSparkle = { Id = Files.GoldenSparkle, Volume = 0.45 }, -- a pet turned Golden
	CrystalTick = { Id = Files.CrystalTick, Volume = 0.06, PitchJitter = 0.08 }, -- income (Rules.CrystalTick)
	BuyBuilding = { Id = Files.BuyBuilding, Volume = 0.45 },
	BuyUpgrade = { Id = Files.BuyUpgrade, Volume = 0.45 },
	CodeRedeem = { Id = Files.BuyUpgrade, Volume = 0.45 },
	Rebirth = { Id = Files.Rebirth, Volume = 0.6 },
	BookPage = { Id = Files.BookPage, Volume = 0.5 }, -- a Creature Book page completed
	BookNew = { Id = Files.BookNew, Volume = 0.45 }, -- a new creature in the book
	BookReveal = { Id = Files.BookNew, Volume = 0.35 }, -- its card fills in (Book window)
	NewLayer = { Id = Files.Crack4, Volume = 0.55, Speed = 0.7 }, -- a deeper layer opened: a low rumble
	CometLand = { Id = Files.CometBoom, Volume = 0.6 }, -- the Ice Comet lands in the plaza: a low boom (everyone)
	CometTap = { Id = Files.CometChime, Volume = 0.55 }, -- you tap the Ice Comet: a flash, this chime and sparks
	Heartbeat = { Id = Files.Heartbeat, Volume = 0.35, Cooldown = 0.8 }, -- your block at 80%, every ~1.1 s
	-- the Christmas event: sleigh bells with every rescue jingle (IceBlocks) and a Present Block; the unwrapping pop of a
	-- Present Block and of an advent door
	SleighBells = { Id = Files.SleighBells, Volume = 0.4, Cooldown = 0.3 },
	PresentOpen = { Id = Files.PresentOpen, Volume = 0.5, Cooldown = 0.2 },
}

-- When sounds play (SoundRules; tests/SoundRules.spec.luau).
AudioConfig.Rules = {
	-- Your taps always sound, but at most MaxOverlap at once (one lasts about Length seconds) and at least
	-- MinGap apart, so an autoclicker can't stack dozens. A fast streak lifts the pitch by up to StreakPitch.
	Tap = { MaxOverlap = 3, Length = 0.22, MinGap = 0.06, StreakPitch = 0.08, StreakMax = 20 },
	-- Buildings' hits on your own block: at most one chip every MinGap seconds, each time with Chance, and
	-- none within QuietAfterTap seconds of your own tap. Never from other plots.
	BuildingChip = { MinGap = 2.5, Chance = 0.45, QuietAfterTap = 0.8 },
	-- Other players' plots: only these rarities' rescue jingles, within MaxDistance studs, at Volume times
	-- the jingle's own. Their taps, cracks and shatters are silent.
	OtherPlots = { Rarities = { Legendary = true, Mythic = true }, MaxDistance = 60, Volume = 0.45 },
	-- The income tick: while crystals rise, a chance (Chance) every MinGap seconds, so it comes now and then
	-- rather than like a clock; not while you're tapping.
	CrystalTick = { MinGap = 2, Chance = 0.35, QuietAfterTap = 0.8 },
	-- The hover tick (HoverClick.client): at most one every MinGap seconds.
	Hover = { MinGap = 0.08 },
	-- A rescue's jingle starts this long after the shatter. (A new creature's book ding and a completed page's
	-- flourish play with the Book moment's card: BookMoment.client.)
	JingleDelay = 0.15,
}

-- Music (MusicPlayer.client): Plaza outside your plot, Plot inside it, looping, crossfading over FadeSeconds.
-- ORIGINAL instrumental tracks composed and synthesised for this game by tools/make_music.py (tune, harmony and every
-- sound made in code: no samples, no existing song), store-assets/audio/music/, uploaded as group 921449746.
-- Licence: the game's own work. (An empty id plays nothing and warns nothing.)
AudioConfig.Music = {
	FadeSeconds = 2.5,
	-- "Snowy Plaza": cheerful, light, wintry; 120 BPM, bells, celesta, plucked harp, soft synths, light percussion
	-- (WinterPlaza.ogg, 128 s loop)
	Plaza = { Id = id(114344352800264), Volume = 0.35 },
	-- "Warm Igloo": calm, cosy; 84 BPM, music box, felt piano, plucked harp, soft synth pad, hand bells, a brushed
	-- shaker (WinterPlot.ogg, 114 s loop)
	Plot = { Id = id(91954529561480), Volume = 0.3 },
}

-- A seasonal event's music: while the event is on (EventConfig; the Workspace attribute <Id>On) these replace Music's
-- Plaza and Plot tracks, and the normal ones come back when it ends. Original instrumental arrangements of carols in
-- the public domain, synthesised for this game by tools/make_music.py (store-assets/audio/music/) and uploaded as group
-- 921449746. Licence: the game's own arrangement of a public-domain melody.
AudioConfig.EventMusic = {
	Christmas = {
		-- "Jingle Bells" (James Lord Pierpont, 1857): cheerful, bells, piano and pizzicato (ChristmasPlaza.ogg, 95 s loop)
		Plaza = { Id = id(83249994207617), Volume = 0.35 },
		-- "O Christmas Tree" (O Tannenbaum: traditional German melody, Ernst Anschütz's version, 1824): calm, music box and
		-- felt piano (ChristmasPlot.ogg, 86 s loop)
		Plot = { Id = id(139543942528193), Volume = 0.3 },
	},
}

return AudioConfig
