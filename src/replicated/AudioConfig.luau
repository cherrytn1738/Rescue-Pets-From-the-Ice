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
	-- the roulette reveal (tools/make_sfx.py key_press, ladder, reveal_burst): every candidate style, uploaded
	KeyA1 = id(89775708199501),
	KeyA2 = id(138811277630694),
	KeyA3 = id(81442544070505),
	KeyA4 = id(112576875672720),
	KeyA5 = id(88129283351671),
	KeyA6 = id(133730320827207),
	KeyA7 = id(123584776258972),
	KeyA8 = id(127304923140978),
	KeyB1 = id(106262813250306),
	KeyB2 = id(78450204368894),
	KeyB3 = id(117090030561105),
	KeyB4 = id(71325390971761),
	KeyB5 = id(74162265002829),
	KeyB6 = id(88039213747863),
	KeyB7 = id(91169201507975),
	KeyB8 = id(92206227879603),
	KeyC1 = id(76254026271974),
	KeyC2 = id(138499420022153),
	KeyC3 = id(96922435560503),
	KeyC4 = id(79612406245088),
	KeyC5 = id(122187036989024),
	KeyC6 = id(98005889803595),
	KeyC7 = id(89369199004580),
	KeyC8 = id(113215446173001),
	KeyLandA = id(106519970595848),
	KeyLandB = id(100006619644430),
	KeyLandC = id(101259705782412),
	LadderA1 = id(112251961936967),
	LadderA2 = id(91311798614682),
	LadderA3 = id(133359316791095),
	LadderA4 = id(115083435507159),
	LadderA5 = id(85548089739741),
	LadderA6 = id(82504662606263),
	LadderA7 = id(76900693927645),
	LadderB1 = id(111490140855939),
	LadderB2 = id(125480016004902),
	LadderB3 = id(80327336228049),
	LadderB4 = id(88172982677466),
	LadderB5 = id(117870898086254),
	LadderB6 = id(99453033127211),
	LadderB7 = id(124076471740174),
	-- the luck ladder's climb (make_sfx.py climb_jump: sets A and B, rungs 1-7; Step mid-climb, Final the result's rung)
	ClimbStepA1 = id(135763848529666),
	ClimbStepA2 = id(81199152620691),
	ClimbStepA3 = id(95167321546128),
	ClimbStepA4 = id(118426111090601),
	ClimbStepA5 = id(137753240231007),
	ClimbStepA6 = id(82690528530945),
	ClimbStepA7 = id(90620100201910),
	ClimbStepB1 = id(93007566837354),
	ClimbStepB2 = id(81943245424482),
	ClimbStepB3 = id(127230789915789),
	ClimbStepB4 = id(93992860158897),
	ClimbStepB5 = id(85624909951841),
	ClimbStepB6 = id(88797320471732),
	ClimbStepB7 = id(123654792187308),
	ClimbFinalA1 = id(113415918353791),
	ClimbFinalA2 = id(100576558717807),
	ClimbFinalA3 = id(115609534937011),
	ClimbFinalA4 = id(124315387489431),
	ClimbFinalA5 = id(133462289730758),
	ClimbFinalA6 = id(93351551199748),
	ClimbFinalA7 = id(139264668493991),
	ClimbFinalB1 = id(132380850011026),
	ClimbFinalB2 = id(124278224649780),
	ClimbFinalB3 = id(109702413829503),
	ClimbFinalB4 = id(104520263922845),
	ClimbFinalB5 = id(130240030457975),
	ClimbFinalB6 = id(111968084472982),
	ClimbFinalB7 = id(81759011892998),
	RevealBurst = id(129433956290803),
	-- the reveal's bloom (make_sfx.py reveal_bloom: A and B, levels 1-7; RevealQuick = the quick reveal's short version)
	-- and the final blow's ready cue (ready_chime)
	RevealBloomA1 = id(118384926538393),
	RevealBloomA2 = id(70751593871217),
	RevealBloomA3 = id(127912223109432),
	RevealBloomA4 = id(97623212138104),
	RevealBloomA5 = id(77348665604958),
	RevealBloomA6 = id(84011023945851),
	RevealBloomA7 = id(92521369101300),
	RevealBloomB1 = id(114177824966850),
	RevealBloomB2 = id(120778208880040),
	RevealBloomB3 = id(129141838526791),
	RevealBloomB4 = id(136596249307882),
	RevealBloomB5 = id(114617999194198),
	RevealBloomB6 = id(131630820232722),
	RevealBloomB7 = id(78279426398742),
	RevealQuickA1 = id(105567044021446),
	RevealQuickA2 = id(129569989687212),
	RevealQuickA3 = id(80341966025603),
	RevealQuickA4 = id(84218455545033),
	RevealQuickA5 = id(116447671606618),
	RevealQuickA6 = id(80776319166400),
	RevealQuickA7 = id(123574679968518),
	RevealQuickB1 = id(122184115177421),
	RevealQuickB2 = id(84222447792183),
	RevealQuickB3 = id(99484569591473),
	RevealQuickB4 = id(135502715471117),
	RevealQuickB5 = id(129779606925501),
	RevealQuickB6 = id(110600134612366),
	RevealQuickB7 = id(136940086684578),
	ReadyChime = id(139988972150783),
	-- the grand reveal (make_sfx.py grand_riser, grand_almost, grand_hit and grand_fanfare A and B, the giants' voices)
	GrandRiserLegendary = id(101982681111217),
	GrandRiserMythic = id(138152118467495),
	GrandAlmost = id(79066443341292),
	GrandHitALegendary = id(72579761307677),
	GrandHitAMythic = id(129606304707371),
	GrandHitBLegendary = id(117670896127565),
	GrandHitBMythic = id(135531351528620),
	GrandFanfareALegendary = id(120983971561643),
	GrandFanfareAMythic = id(94114733817142),
	GrandFanfareBLegendary = id(137809618272348),
	GrandFanfareBMythic = id(89247884629020),
	VoiceWyrm = id(106129876604657),
	VoicePhoenix = id(128399370258561),
	VoiceKitsune = id(120653581696405),
	VoiceTitan = id(130300227916473),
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
	-- the daily calendar: the checkmark's stamp and the days 6-7 fanfare (make_sfx.py daily_stamp, daily_fanfare; original)
	DailyStamp = id(72379580473229),
	DailyFanfare = id(119771525811872),
	-- the swings, style A (SWING_SPEC.md sections 13 and 14; AudioConfig.Swing below): synthesised by tools/make_sfx.py into
	-- store-assets/audio/<Name>.ogg, uploaded as group 921449746 on 2026-12-10 (store-assets/audio/upload_manifest.json)
	WhooshPick = id(77521046049247), -- make_sfx.py whoosh("Pick"); original, licence: the game's own
	WhooshHammer = id(139478166471640), -- make_sfx.py whoosh("Hammer"); original, licence: the game's own
	WhooshAxe = id(124401879857890), -- make_sfx.py whoosh("Axe"); original, licence: the game's own
	WhooshSword = id(140266210208069), -- make_sfx.py whoosh("Sword"); original, licence: the game's own
	WhooshSpear = id(107422513057926), -- make_sfx.py whoosh("Spear"); original, licence: the game's own
	ImpactPick1 = id(89292533595660), -- make_sfx.py swing_impact("Pick", 1); original, licence: the game's own
	ImpactPick2 = id(118605857801844), -- make_sfx.py swing_impact("Pick", 2); original, licence: the game's own
	ImpactPick3 = id(121032052924169), -- make_sfx.py swing_impact("Pick", 3); original, licence: the game's own
	ImpactHammer1 = id(76315645136071), -- make_sfx.py swing_impact("Hammer", 1); original, licence: the game's own
	ImpactHammer2 = id(87339771866335), -- make_sfx.py swing_impact("Hammer", 2); original, licence: the game's own
	ImpactHammer3 = id(75205443155960), -- make_sfx.py swing_impact("Hammer", 3); original, licence: the game's own
	ImpactAxe1 = id(105272296779829), -- make_sfx.py swing_impact("Axe", 1); original, licence: the game's own
	ImpactAxe2 = id(106726701146210), -- make_sfx.py swing_impact("Axe", 2); original, licence: the game's own
	ImpactAxe3 = id(96638776937399), -- make_sfx.py swing_impact("Axe", 3); original, licence: the game's own
	ImpactSword1 = id(123514484975038), -- make_sfx.py swing_impact("Sword", 1); original, licence: the game's own
	ImpactSword2 = id(118887150945039), -- make_sfx.py swing_impact("Sword", 2); original, licence: the game's own
	ImpactSword3 = id(115277883945744), -- make_sfx.py swing_impact("Sword", 3); original, licence: the game's own
	ImpactSpear1 = id(111775881174732), -- make_sfx.py swing_impact("Spear", 1); original, licence: the game's own
	ImpactSpear2 = id(117382239526856), -- make_sfx.py swing_impact("Spear", 2); original, licence: the game's own
	ImpactSpear3 = id(117005836795372), -- make_sfx.py swing_impact("Spear", 3); original, licence: the game's own
	NotePick = id(75828069684366), -- make_sfx.py swing_note("Pick"); original, licence: the game's own
	NoteHammer = id(126886245414247), -- make_sfx.py swing_note("Hammer"); original, licence: the game's own
	NoteAxe = id(101671070096722), -- make_sfx.py swing_note("Axe"); original, licence: the game's own
	NoteSword = id(85706401448861), -- make_sfx.py swing_note("Sword"); original, licence: the game's own
	NoteSpear = id(127812339123700), -- make_sfx.py swing_note("Spear"); original, licence: the game's own
	SwingBody = id(75599504107671), -- make_sfx.py swing_body; original, licence: the game's own
	SwingSparkle1 = id(94103091702762), -- make_sfx.py swing_sparkle(1); original, licence: the game's own
	SwingSparkle2 = id(104413633669335), -- make_sfx.py swing_sparkle(2); original, licence: the game's own
	FinisherWhoosh = id(98612203964779), -- make_sfx.py finisher_whoosh; original, licence: the game's own
	FinisherImpact = id(115036848295131), -- make_sfx.py finisher_impact; original, licence: the game's own
	CrescendoBloom = id(87866886750781), -- make_sfx.py crescendo_bloom; original, licence: the game's own
	CrescendoShimmer = id(94608053673074), -- make_sfx.py crescendo_shimmer; original, licence: the game's own
	-- the building attacks (BuildingAttacks, AttackConfig), style A: synthesised by tools/make_sfx.py into
	-- store-assets/audio/<Name>.ogg, uploaded as group 921449746 on 2026-12-15 (store-assets/audio/upload_manifest.json)
	AttackIcePickPost = id(138995191406403), -- make_sfx.py attack_pick; original, licence: the game's own
	AttackHeatLamp = id(112776948172991), -- make_sfx.py attack_lamp (tuned: C4, G4); original, licence: the game's own
	AttackChiselMill = id(74599451924978), -- make_sfx.py attack_chisel (tuned: C5, G4); original, licence: the game's own
	AttackIceDrill = id(131089554274331), -- make_sfx.py attack_drill; original, licence: the game's own
	AttackWreckingCrane = id(70635603943027), -- make_sfx.py attack_crane; original, licence: the game's own
	AttackFlamethrowerTurret = id(137566356320036), -- make_sfx.py attack_flame; original, licence: the game's own
	AttackLavaPump = id(73213247851441), -- make_sfx.py attack_lava; original, licence: the game's own
	AttackSunMirrorTower = id(108068396229387), -- make_sfx.py attack_mirror (tuned: C4, G4, C5); original, licence: the game's own
	AttackThump = id(107376522762687), -- make_sfx.py attack_thump; original, licence: the game's own
	AttackPhoneCrane = id(140556785691656), -- make_sfx.py attack_phone_crane (the crane's clank, 1-4 kHz); original, licence: the game's own
	AttackPhoneDrill = id(128724700018300), -- make_sfx.py attack_phone_drill (the drill's crunch); original, licence: the game's own
	AttackPhoneLava = id(103144050653194), -- make_sfx.py attack_phone_lava (the lava's hiss-splat); original, licence: the game's own
	AttackPhoneMirror = id(111727894626341), -- make_sfx.py attack_phone_mirror (tuned: C6-C7, G6, E7); original, licence: the game's own
	-- the weighty attacks' pilot (2026-12-15): the turret's stream splashing on the ice (its whoomph is AttackFlamethrowerTurret)
	AttackFlamethrowerTurretHit = id(86130143068608), -- make_sfx.py attack_flame_hit; original, licence: the game's own
	-- the rollout (2026-12-15): the drill's eruption, and each of the six machines' whoosh as its strike's move starts
	AttackIceDrillErupt = id(119390626957769), -- make_sfx.py attack_drill_erupt; original, licence: the game's own
	AttackWhooshIcePickPost = id(96111193548004), -- make_sfx.py attack_whoosh_pick; original, licence: the game's own
	AttackWhooshHeatLamp = id(102986400129091), -- make_sfx.py attack_whoosh_lamp (tuned: C4, G4, C5); original, licence: the game's own
	AttackWhooshChiselMill = id(93320101859393), -- make_sfx.py attack_whoosh_chisel (unpitched); original, licence: the game's own
	AttackWhooshIceDrill = id(96095481064634), -- make_sfx.py attack_whoosh_drill; original, licence: the game's own
	AttackWhooshLavaPump = id(102867607469955), -- make_sfx.py attack_whoosh_pump; original, licence: the game's own
	AttackWhooshSunMirrorTower = id(118582874153610), -- make_sfx.py attack_whoosh_mirror (tuned: C4, G4, C5, E5, G5, C6); original, licence: the game's own
}
AudioConfig.Files = Files

local TAP_VARIANTS = { Files.TapIce1, Files.TapIce2, Files.TapIce3, Files.TapIce4 }

-- The roulette reveal's sounds (docs/GAME_DESIGN.md, "Sound and effects"). Every candidate is uploaded; AudioConfig.Roulette
-- picks the styles in use (one line to swap): the key press A (deepest, most muted thock), B (a little more clack) or C
-- (softer, poppier, "marbly": chosen), the ladder A (icy bells and chimes: chosen) or B (a warm synth pluck with sparkle).
local KEY_PRESSES = {
	KeyA = { Files.KeyA1, Files.KeyA2, Files.KeyA3, Files.KeyA4, Files.KeyA5, Files.KeyA6, Files.KeyA7, Files.KeyA8 },
	KeyB = { Files.KeyB1, Files.KeyB2, Files.KeyB3, Files.KeyB4, Files.KeyB5, Files.KeyB6, Files.KeyB7, Files.KeyB8 },
	KeyC = { Files.KeyC1, Files.KeyC2, Files.KeyC3, Files.KeyC4, Files.KeyC5, Files.KeyC6, Files.KeyC7, Files.KeyC8 },
}
AudioConfig.Roulette = {
	Press = "C", -- the key-press style ("A", "B", "C")
	Ladder = "A", -- the old ladder stings' style ("A", "B"): only the debug "Roulette: play a ladder climb" plays them now
	-- The luck ladder's climb (RouletteConfig.Climb, RescueReveal): one file a jump, started Climb.Lead before it lands: a
	-- whoosh-up riser, the landing hit and the rung's sting a step up C major (ClimbStep<set><rung> mid-climb,
	-- ClimbFinal<set><rung> the result's own rung: the full sting; the top two with the flourish and boom). Two sets, one
	-- line to swap: "A" icy bells, a snowy whoosh and a soft snow thump; "B" warm mallets and plucks, a reversed-bell swell
	-- and a tuned tom. tools/ladder_climb.py's listening analysis on 2026-12-16 preferred A (its hits land on time and
	-- stand 15 dB over the riser, B's tom 9 dB and up to 39 ms late; both in key, nothing above 6 kHz); the developer
	-- chose B after listening to both recordings (store-assets/audio/review/ladder_climb_A.ogg, _B.ogg).
	Climb = "B",
	-- each press a touch fuller and lower as the wheel slows: its PlaybackSpeed from FastSpeed (the first) to SlowSpeed
	-- (the last) and its volume up by SlowBoost
	FastSpeed = 1.0,
	SlowSpeed = 0.93,
	SlowBoost = 0.25,
	MusicDuckDb = -8, -- the music, while the letterbox bars are in
	-- the reveal's bloom (the instant the silhouette fills in with the real creature: under the rescue jingle, which moves
	-- there from the shatter for your own block): "A" a celesta-and-glass bloom, "B" a rounder bubble-pop with a glass-harp
	-- shimmer (chosen by tools/roulette_demos.py's listening analysis: as clear of the jingle, much less harsh above 6 kHz).
	-- Its level: RouletteRules.RevealLevel (rarity, a variant's ladder tier).
	Bloom = "B",
	BloomPop = 0.2, -- seconds into a bloom file its pop lands (it starts that much before the fill)
	QuickPop = 0.12, -- ... in a quick one
	-- each bloom's length by level (the music comes back up after it, not under it)
	BloomSeconds = { A = { 1.07, 1.1, 1.15, 1.31, 1.28, 1.43, 1.8 }, B = { 1.04, 1.16, 1.25, 1.34, 1.41, 1.5, 1.7 } },
}

-- The grand reveal's sounds (Legendary and Mythic: RouletteConfig.Grand, RescueReveal): the riser under the build-up (its
-- heartbeat on the ground pulses), the near miss's "almost" note, the landing hit (a reversed-cymbal swell, its boom
-- HitLead s into the file), the reveal fanfare and the giant's own voice. Two candidates for the hit and the fanfare:
-- "A" orchestral brass and timpani (chosen by tools/roulette_demos.py's listening analysis: as soft above 6 kHz, a
-- little more punch, its end leaves the jingle a little clearer), "B" synth-heavy epic with choir: one line to swap.
-- The music is fully ducked (FullDuckDb) from the near miss to the fanfare's end.
AudioConfig.Grand = {
	Style = "A",
	HitLead = 0.4,
	FullDuckDb = -80,
	FanfareSeconds = { A = { Legendary = 4.83, Mythic = 6.31 }, B = { Legendary = 4.77, Mythic = 6.3 } },
	Voices = { FrostDragonHatchling = "VoiceWyrm", SnowPhoenix = "VoicePhoenix", AuroraFox = "VoiceKitsune", SpiritWhale = "VoiceTitan" },
	TitanSlamAt = 1.0, -- (seconds into the Titan's voice its fists hit the ground: PetMotion's flourish slam)
}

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
	-- REBIRTH's nudge (HUD.client: the rebirth ready and nothing to buy), once a run: the ready chime, soft and a little low
	RebirthNudge = { Id = Files.ReadyChime, Volume = 0.2, Speed = 0.85, Cooldown = 5 },
}

-- Sound effects.
AudioConfig.Sfx = {
	-- your own taps on the ice (TapFeedback; capped by Rules.Tap): a soft, close "crystal-soft" tap (a low-mid tock, a
	-- muted crunch under 3 kHz, a faint glassy tail), easy on the ear after thousands of repeats
	Tap = { Ids = TAP_VARIANTS, Volume = 0.4, PitchJitter = 0.06, Voices = 3, Cooldown = 0 },
	-- your buildings' hits, now and then (IceBlocks; Rules.BuildingChip), only while the building attacks are off
	-- (StudioNoBuildingAttacks): the tap sound, lower and quiet
	BuildingChip = { Ids = TAP_VARIANTS, Volume = 0.12, Speed = 0.78, PitchJitter = 0.05 },
	-- the building attacks' hits (BuildingAttacks): Volume 1, since each play's volume is AttackRules.Volume (its level in
	-- dB from AttackConfig, faded with distance); no Cooldown here: AttackRules' sound gate caps them. No pitch jitter: a
	-- Tuned one stays in C major
	AttackIcePickPost = { Id = Files.AttackIcePickPost, Volume = 1, Voices = 3, Cooldown = 0 },
	AttackHeatLamp = { Id = Files.AttackHeatLamp, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackChiselMill = { Id = Files.AttackChiselMill, Volume = 1, Voices = 3, Cooldown = 0 },
	AttackIceDrill = { Id = Files.AttackIceDrill, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackWreckingCrane = { Id = Files.AttackWreckingCrane, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackFlamethrowerTurret = { Id = Files.AttackFlamethrowerTurret, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackLavaPump = { Id = Files.AttackLavaPump, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackSunMirrorTower = { Id = Files.AttackSunMirrorTower, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackThump = { Id = Files.AttackThump, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackPhoneCrane = { Id = Files.AttackPhoneCrane, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackPhoneDrill = { Id = Files.AttackPhoneDrill, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackPhoneLava = { Id = Files.AttackPhoneLava, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackPhoneMirror = { Id = Files.AttackPhoneMirror, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackFlamethrowerTurretHit = { Id = Files.AttackFlamethrowerTurretHit, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackIceDrillErupt = { Id = Files.AttackIceDrillErupt, Volume = 1, Voices = 2, Cooldown = 0 },
	-- each machine's whoosh as its strike's move starts (AttackMotion.Timeline's Whoosh; AttackConfig WhooshDb)
	AttackWhooshIcePickPost = { Id = Files.AttackWhooshIcePickPost, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackWhooshHeatLamp = { Id = Files.AttackWhooshHeatLamp, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackWhooshChiselMill = { Id = Files.AttackWhooshChiselMill, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackWhooshIceDrill = { Id = Files.AttackWhooshIceDrill, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackWhooshLavaPump = { Id = Files.AttackWhooshLavaPump, Volume = 1, Voices = 2, Cooldown = 0 },
	AttackWhooshSunMirrorTower = { Id = Files.AttackWhooshSunMirrorTower, Volume = 1, Voices = 2, Cooldown = 0 },
	-- the whoosh as a heavy attack's strike starts (the crane's ball dropping into its swing): the hammer's whoosh, slowed
	AttackWhooshCrane = { Id = Files.WhooshHammer, Volume = 1, Voices = 2, Cooldown = 0 },
	-- your block's crack stages (20/40/60/80%), each deeper
	Crack1 = { Id = Files.Crack1, Volume = 0.4 },
	Crack2 = { Id = Files.Crack2, Volume = 0.45 },
	Crack3 = { Id = Files.Crack3, Volume = 0.5 },
	Crack4 = { Id = Files.Crack4, Volume = 0.55 },
	Shatter = { Id = Files.Shatter, Volume = 0.55 },
	-- the roulette reveal (AudioConfig.Roulette picks the styles)
	RoulettePressA = { Ids = KEY_PRESSES.KeyA, Volume = 0.36, Shuffle = true, Voices = 3, Cooldown = 0 },
	RouletteLandA = { Id = Files.KeyLandA, Volume = 0.55 },
	RoulettePressB = { Ids = KEY_PRESSES.KeyB, Volume = 0.36, Shuffle = true, Voices = 3, Cooldown = 0 },
	RouletteLandB = { Id = Files.KeyLandB, Volume = 0.55 },
	RoulettePressC = { Ids = KEY_PRESSES.KeyC, Volume = 0.36, Shuffle = true, Voices = 3, Cooldown = 0 },
	RouletteLandC = { Id = Files.KeyLandC, Volume = 0.55 },
	LadderA1 = { Id = Files.LadderA1, Volume = 0.62 },
	LadderA2 = { Id = Files.LadderA2, Volume = 0.7 },
	LadderA3 = { Id = Files.LadderA3, Volume = 0.78 },
	LadderA4 = { Id = Files.LadderA4, Volume = 0.85 },
	LadderA5 = { Id = Files.LadderA5, Volume = 0.9 },
	LadderA6 = { Id = Files.LadderA6, Volume = 0.95 },
	LadderA7 = { Id = Files.LadderA7, Volume = 1.0 },
	LadderB1 = { Id = Files.LadderB1, Volume = 0.62 },
	LadderB2 = { Id = Files.LadderB2, Volume = 0.7 },
	LadderB3 = { Id = Files.LadderB3, Volume = 0.78 },
	LadderB4 = { Id = Files.LadderB4, Volume = 0.85 },
	LadderB5 = { Id = Files.LadderB5, Volume = 0.9 },
	LadderB6 = { Id = Files.LadderB6, Volume = 0.95 },
	LadderB7 = { Id = Files.LadderB7, Volume = 1.0 },
	RevealBurst = { Id = Files.RevealBurst, Volume = 0.55 },
	-- (the reveal's blooms, RevealBloom<style><level> and RevealQuick<style><level>: added below)
	-- your block waits on its last sliver for your own hit (the final blow): once per held block, soft
	ReadyChime = { Id = Files.ReadyChime, Volume = 0.3, Cooldown = 1 },
	-- the grand reveal: the loudest, biggest moment in the game (AudioConfig.Grand)
	GrandRiserLegendary = { Id = Files.GrandRiserLegendary, Volume = 0.75 },
	GrandRiserMythic = { Id = Files.GrandRiserMythic, Volume = 0.75 },
	GrandAlmost = { Id = Files.GrandAlmost, Volume = 0.5 },
	GrandHitALegendary = { Id = Files.GrandHitALegendary, Volume = 1 },
	GrandHitAMythic = { Id = Files.GrandHitAMythic, Volume = 1 },
	GrandHitBLegendary = { Id = Files.GrandHitBLegendary, Volume = 1 },
	GrandHitBMythic = { Id = Files.GrandHitBMythic, Volume = 1 },
	GrandFanfareALegendary = { Id = Files.GrandFanfareALegendary, Volume = 0.85 },
	GrandFanfareAMythic = { Id = Files.GrandFanfareAMythic, Volume = 0.85 },
	GrandFanfareBLegendary = { Id = Files.GrandFanfareBLegendary, Volume = 0.85 },
	GrandFanfareBMythic = { Id = Files.GrandFanfareBMythic, Volume = 0.85 },
	VoiceWyrm = { Id = Files.VoiceWyrm, Volume = 0.8 },
	VoicePhoenix = { Id = Files.VoicePhoenix, Volume = 0.8 },
	VoiceKitsune = { Id = Files.VoiceKitsune, Volume = 0.8 },
	VoiceTitan = { Id = Files.VoiceTitan, Volume = 0.8 },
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
	-- the daily calendar (DailyWindow.client): a claimed day's checkmark stamping on; days 6 and 7's big moment
	DailyStamp = { Id = Files.DailyStamp, Volume = 0.55, Cooldown = 0.2 },
	DailyFanfare = { Id = Files.DailyFanfare, Volume = 0.6, Cooldown = 1 },
}

-- The ladder climb's jumps by rung (1 Lucky! .. 7 ABSOLUTE ZERO!): a touch louder each rung, the result's own rung
-- louder still; the reveal's loudest sounds (the blooms stay under them), checked by tools/ladder_climb.py --analyse.
local CLIMB_VOLUMES = { Step = { 0.7, 0.74, 0.78, 0.82, 0.86, 0.9, 0.94 }, Final = { 0.8, 0.83, 0.86, 0.9, 0.93, 0.96, 1.0 } }
for _, set in { "A", "B" } do
	for rung = 1, 7 do
		for _, kind in { "Step", "Final" } do
			local name = `Climb{kind}{set}{rung}`
			AudioConfig.Sfx[name] = { Id = Files[name], Volume = CLIMB_VOLUMES[kind][rung], Cooldown = 0.05 }
		end
	end
end

-- The reveal's blooms by level (1 Common .. 6 Mythic, 7 a miracle): a touch louder each level, always under the jingle.
local BLOOM_VOLUMES = { 0.4, 0.43, 0.46, 0.5, 0.55, 0.6, 0.65 }
local QUICK_VOLUMES = { 0.36, 0.38, 0.4, 0.43, 0.46, 0.5, 0.54 }
for _, style in { "A", "B" } do
	for level = 1, 7 do
		AudioConfig.Sfx[`RevealBloom{style}{level}`] = { Id = Files[`RevealBloom{style}{level}`], Volume = BLOOM_VOLUMES[level], Cooldown = 0.2 }
		AudioConfig.Sfx[`RevealQuick{style}{level}`] = { Id = Files[`RevealQuick{style}{level}`], Volume = QUICK_VOLUMES[level], Cooldown = 0.1 }
	end
end

-- The swing's sounds (store-assets/visual-review/swings/SWING_SPEC.md, sections 13 and 14; SwingSounds plays them, the
-- rules are SoundRules' swing rules; spec tests/SoundRules.spec.luau), in the palette's style A (chosen 2026-12-10 from
-- store-assets/visual-review/swings-preview/sound-palette/): a crisp rounded "thock" and a short hard-candy crunch (the
-- impact, unpitched), the family's marimba note (the only layer the Rhythm Streak's scale pitches), a soft low-mid
-- thump on heavier tiers, a quiet tiny-bell sparkle after the hit. Original, made for this game by tools/make_sfx.py
-- (swing_impact, swing_note, swing_body, swing_sparkle, finisher_whoosh, finisher_impact, crescendo_bloom,
-- crescendo_shimmer; any layer can be a recording instead: store-assets/audio/recordings/README.md) into
-- store-assets/audio/<Name>.ogg; licence: the game's own. Uploaded as the group on 2026-12-10 (their ids are in Files,
-- each with its generator). A cue plays only the files that have loaded (Audio.Loaded: a file still in moderation, or
-- refused, never plays); with none loaded, your contact plays today's Tap instead, so a swing is never silent.
-- Every note is on C (do: each family's Note file is a C), so the streak's notes and the Crescendo's chords are the
-- note file at 2^(semitones/12). Levels are dB from Reference (the Sound.Volume of 0 dB: the impact's -4 dB is today's
-- tap, 0.4).
AudioConfig.Swing = {
	Reference = 0.63,
	VolumeJitterDb = 1, -- every play: a random +-1 dB
	-- at the strike's start; pitch jitter +-6%
	Whoosh = { Db = -14, Jitter = 0.06 },
	-- at contact: the family's 3 variants from a bag (never the last; with 4 or more, never the last two); +-3% pitch
	-- (it never carries a note); at most Voices at once, a new one fades the oldest out over VoiceFade seconds
	Impact = { Db = -4, Jitter = 0.03, Voices = 3, VoiceFade = 0.025 },
	-- the family's marimba note at contact: the streak's note (do on a lone tap), no jitter; at most Voices at once
	Note = { Db = -9, Voices = 3, VoiceFade = 0.025 },
	-- a low-mid thump under the impact from the tier's weight SwingConfig.Weight.Body.From, its level from there
	-- (FromDb) to tier 18 (ToDb); +-4% pitch
	Body = { Jitter = 0.04 },
	-- the tiny-bell sparkle DelayMin-DelayMax seconds after contact (in place of the old crackle); no pitch jitter (its
	-- bells are tuned to C major)
	Sparkle = { Db = -27, DelayMin = 0.008, DelayMax = 0.025 },
	-- the final blow (section 10): a longer whoosh, then a big thock, a crunch, a thump and a cascade of tiny bells
	Finisher = { Db = -2, Jitter = 0.04 },
	-- the Crescendo's chord (and a final blow's during a streak): the family's note at each of the voicing's semitones,
	-- strummed (SwingConfig.Streak.Strum), the bloom under it, the big one's shimmer; plus SwingConfig.Streak.Volume
	Chord = { Db = -8, BloomDb = -11, ShimmerDb = -9 },
	-- the streak breaks: the family's note falling (Fall semitones from the note it had), Gap seconds apart, each Step dB
	-- quieter; plus SwingConfig.Streak.Volume
	Fizzle = { Db = -12, Fall = { 0, -5, -8 }, Gap = 0.07, Step = -3 },
	-- from FromRate taps a second: impacts cut off at ImpactLength seconds, the whoosh on every WhooshEvery-th swing at
	-- WhooshDb and never within WhooshMinGap seconds of the last, the sparkle SparkleDb quieter (the fast chops' accent,
	-- every third, is SwingConfig.Rhythm.Fast.AccentDb louder: volume only)
	Fast = { FromRate = 6, ImpactLength = 0.12, WhooshEvery = 2, WhooshDb = -6, WhooshMinGap = 0.07, SparkleDb = -3 },
	-- other players' contacts (section 11): the impact only, Db under your own (until it's uploaded, the old Tap), as a
	-- 3D sound at the contact, full within RollOffMin studs and gone by RollOffMax
	Others = { Db = -10, RollOffMin = 8, RollOffMax = 60 },
}
-- the swing's files (make_sfx.py names), by cue: the cue's Ids are those that are in Files (none until uploaded)
local SWING_CUES = {
	WhooshPick = { "WhooshPick" }, WhooshHammer = { "WhooshHammer" }, WhooshAxe = { "WhooshAxe" },
	WhooshSword = { "WhooshSword" }, WhooshSpear = { "WhooshSpear" },
	ImpactPick = { "ImpactPick1", "ImpactPick2", "ImpactPick3" },
	ImpactHammer = { "ImpactHammer1", "ImpactHammer2", "ImpactHammer3" },
	ImpactAxe = { "ImpactAxe1", "ImpactAxe2", "ImpactAxe3" },
	ImpactSword = { "ImpactSword1", "ImpactSword2", "ImpactSword3" },
	ImpactSpear = { "ImpactSpear1", "ImpactSpear2", "ImpactSpear3" },
	NotePick = { "NotePick" }, NoteHammer = { "NoteHammer" }, NoteAxe = { "NoteAxe" },
	NoteSword = { "NoteSword" }, NoteSpear = { "NoteSpear" },
	SwingBody = { "SwingBody" },
	SwingSparkle = { "SwingSparkle1", "SwingSparkle2" },
	FinisherWhoosh = { "FinisherWhoosh" },
	FinisherImpact = { "FinisherImpact" },
	CrescendoBloom = { "CrescendoBloom" },
	CrescendoShimmer = { "CrescendoShimmer" },
}
AudioConfig.SwingFiles = SWING_CUES
for cueName, names in SWING_CUES do
	local ids = {}
	for _, fileName in names do
		if Files[fileName] then
			table.insert(ids, Files[fileName])
		end
	end
	-- Volume 1: SwingSounds sets each play's level (AudioConfig.Swing) and pitch (SoundRules) itself
	-- (a note cue plays chords: up to 6 at once; SwingSounds keeps the streak's notes to Note.Voices itself)
	local voices = if string.sub(cueName, 1, 6) == "Impact" then 3 elseif string.sub(cueName, 1, 4) == "Note" then 8 else 2
	AudioConfig.Sfx[cueName] = { Ids = ids, Volume = 1, Voices = voices, Cooldown = 0, Bag = true }
end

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
	-- Another plot's rescue jingle starts this long after its shatter. Your own block's jingle (and the Christmas sleigh
	-- bells) play at the reveal's fill instead, on the bloom's pop (RescueReveal), and at the shatter only when no reveal
	-- plays. (A new creature's book ding and a completed page's flourish play with the Book moment's card: BookMoment.client.)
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
