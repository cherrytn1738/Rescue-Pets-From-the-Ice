--[[
RouletteConfig: the roulette reveal's numbers (docs/GAME_DESIGN.md, "The rescue moment"; rules RouletteRules, client
RescueReveal and RouletteView, sounds AudioConfig.Roulette). Every timing, tier and colour is here.

The full version (your own rescue, when RouletteRules.IsFull says so):
  1. letterbox bars slide in, the camera eases in close, the HUD hides, the music ducks
  2. the build-up on the real block: it trembles harder and cracks of light spread (shorter for common results)
  3. the break: the ice bursts (the next block comes straight in behind the overlay) and a creature SILHOUETTE pops up
     (solid dark, a thin rim in its rarity colour) with "1 in X" above it
  4. the roulette: Steps through real candidates from the roll's pool (sometimes a variant), each with its real odds,
     slowing down (ease-out), landing on the real result; a key press per step, the landing press on the last
  5. the luck ladder: one rung per tier the result reaches, each its sting; rays from Super, confetti and a flash from
     Ultra, a screen-filling burst on the top two
  6. the reveal: the creature in its real colours and variant look, the name big, the final "1 in X" (a clover when luck
     helped); then the bars leave, the camera returns exactly and the rescue banner, Book card and toasts follow
The quick version (everything else): the silhouette pops, fills in, "1 in X", one landing press; under a second, no
bars, no camera, no roulette.
]]
local RouletteConfig = {}

-- The full/quick rule (RouletteRules.IsFull): the full roulette only for a creature or variant new to the player, a
-- result of 1 in OneInAtLeast or rarer, or once CooldownSeconds have passed since the last full one. Reduced effects:
-- always quick.
RouletteConfig.Full = { OneInAtLeast = 100, CooldownSeconds = 20 }

-- The luck ladder: a result of 1 in From or rarer climbs to that rung. Rays (rotating behind the creature) from Super,
-- Confetti and a white Flash from Ultra, the screen-filling Burst on the top two (their stings have the flourish).
RouletteConfig.Ladder = {
	{ Id = "Lucky", Text = "Lucky!", From = 10, Colour = Color3.fromRGB(150, 255, 160) },
	{ Id = "VeryLucky", Text = "Very Lucky!", From = 100, Colour = Color3.fromRGB(120, 230, 255) },
	{ Id = "SuperLucky", Text = "Super Lucky!", From = 1000, Colour = Color3.fromRGB(255, 220, 90), Rays = true },
	{ Id = "UltraLucky", Text = "Ultra Lucky!", From = 10000, Colour = Color3.fromRGB(255, 130, 220), Rays = true, Confetti = true, Flash = true },
	{ Id = "InsanelyLucky", Text = "Insanely Lucky!", From = 1e6, Colour = Color3.fromRGB(190, 130, 255), Rays = true, Confetti = true, Flash = true },
	{ Id = "GlacierMiracle", Text = "Glacier Miracle!", From = 1e9, Colour = Color3.fromRGB(200, 250, 255), Rays = true, Confetti = true, Flash = true, Burst = true },
	{ Id = "AbsoluteZero", Text = "ABSOLUTE ZERO!", From = 1e12, Colour = Color3.fromRGB(110, 200, 255), Rays = true, Confetti = true, Flash = true, Burst = true },
}

-- Timings (seconds). "By tier" lists run from no rung (index 1) to the top rung (index #Ladder + 1).
RouletteConfig.Timing = {
	Bars = { Share = 0.12, In = 0.3, Out = 0.35 }, -- each bar's height (share of the screen)
	Camera = { Push = 0.32, In = 0.7, Out = 0.35 }, -- how far towards the block (share of the way), easing in and back
	BuildUp = { 0.5, 0.55, 0.65, 0.8, 0.95, 1.1, 1.35, 1.55 }, -- by tier: the build-up before the break
	Tremble = { 3, 3.5, 4.5, 5.5, 6.5, 7, 8, 9 }, -- by tier: the block's strongest shake (degrees)
	Cracks = { 5, 6, 8, 10, 12, 14, 18, 20 }, -- by tier: glowing crack lines by the break
	Pop = 0.25, -- the first silhouette pops in
	Steps = { Min = 8, Max = 14 }, -- the roulette's steps (the rarer the result, the more)
	FirstGap = 0.06, -- the first steps' spacing...
	LastGap = { 0.3, 0.32, 0.34, 0.36, 0.38, 0.4, 0.42, 0.44 }, -- ...slowing to this by the last (by tier)
	Ease = 2.2, -- how the gaps grow: gap = First + (Last - First) * k ^ Ease
	Land = 0.35, -- the beat after the landing press
	Rung = 0.36, -- each ladder rung
	TopRung = 0.6, -- the last rung holds this much longer
	Fill = 0.35, -- the silhouette fills in with its colours
	RevealHold = { 0.9, 1.0, 1.1, 1.25, 1.4, 1.55, 1.7, 1.8 }, -- by tier: the reveal stays up
	SkipTail = 0.8, -- after a tap: the result shows this long
}

-- The quick version (under a second): the pop, the fill, a beat, the fade.
RouletteConfig.Quick = { Pop = 0.14, Fill = 0.28, Hold = 0.33, Fade = 0.15 }

-- The candidates (RouletteRules.Candidates): the pool's creatures, weighted by chance ^ Flatten (so rarer ones show up
-- more than they really roll; their odds are always the real ones); a candidate is a variant VariantShare of the time,
-- the variant weighted by (1 / its chance) ^ -VariantFlatten (mostly Frosted and Crystal, a rare tease above).
-- NearMiss: the step before the landing is rarer than the result whenever the pool has one.
RouletteConfig.Candidates = { Flatten = 0.45, VariantShare = 0.22, VariantFlatten = 0.35, NearMiss = true }

-- The look
RouletteConfig.Look = {
	Backdrop = { Colour = Color3.fromRGB(6, 16, 34), Transparency = 0.45 }, -- behind the creature (full version)
	Silhouette = Color3.fromRGB(14, 22, 40), -- the solid dark creature
	Rim = 0.035, -- the rim's width (share of the creature's frame)
	Card = 0.46, -- the creature's frame: share of the screen's height (full)
	QuickCard = 0.24, -- ... in the quick version
	GrandCard = 0.36, -- ... in the grand reveal (Legendary, Mythic): a little smaller,
	GrandCentre = 0.54, -- ... and lower (its centre: share of the screen's height), so its title fits under the top bar
	Title = 0.1, -- the grand title ("LEGENDARY!"): share of the screen's height
	OneIn = 0.06, -- "1 in X": share of the screen's height
	Name = 0.075, -- the name
	Rung = 0.085, -- the ladder's words
	MinTextPixels = 14, -- never smaller (phones)
	Bars = Color3.fromRGB(0, 0, 0),
	Clover = true, -- a clover beside the final "1 in X" when luck helped
	RayCount = 12,
	ConfettiCount = 48, -- (reduced effects never get here: they play the quick version)
	Confetti = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(140, 220, 255), Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 140, 220) },
}
-- The grand reveal (RouletteRules.Grand, the Timeline from GrandTimeline): Legendary and Mythic creatures get their own
-- reveal on top of the ladder, always the full version whatever the odds (reduced effects too: no camera moves, no slow
-- motion, half the particles; the text, colours and sound stay). About 11 s for a Legendary, 13 s for a Mythic (with the
-- usual one or two rungs; a tap skips to the result). The Mythic has everything the Legendary has, bigger and in shifting
-- aurora and rainbow colours instead of gold.
--  1. Build-up (BuildUp s): the sky darkens (Darken, Tint), the ground shakes in Pulses (seconds; tools/make_sfx.py reads
--     them for the riser's heartbeat thumps), a beam of light shoots up out of the cracks at each pulse (BeamHeight
--     studs), embers and snow lift off the ground, the camera circles in (Orbit degrees, Push of the way).
--  2. The tease: Steps steps easing to LastGap; the step before last but one is a Legendary/Mythic silhouette, the next
--     a lesser one TeaseGap later (its "almost" note), then Silence seconds before the final press: the music fully
--     ducked, real silence once the "almost" note and before the landing hit's reversed-cymbal swell (its first
--     AudioConfig.Grand.HitLead seconds, which start HitLead - HitAt before the press).
--  3. The landing: the hit's boom HitAt after the final press: a white-gold slam, a shockwave ring across the ground,
--     a camera punch (Punch of the way, PunchFov degrees), slow motion (SlowSeconds at SlowRate), particles erupting,
--     Title slammed letter by letter (LetterGap s each) above "1 in X".
--  4. The ladder's rungs (only when the result reaches rung LadderFrom, "Super Lucky!", or higher: below that the title
--     and "1 in X" are the peak, a small "Lucky!" after "LEGENDARY!" read as a step down) from RungsAfter after the
--     slam, Rung s each; the reveal at least RevealAfter after the slam:
--     the creature rises out of the light (Rise s), its flourish and voice FlourishAt s in, the camera tilts up, god
--     rays (GodRays) behind it, an aura ring on the ground, its name big; the bars leave RevealHold s later (SkipTail
--     after a tap). The rescue jingle starts JingleLead s before the fanfare ends.
--  5. Everyone else: a tall beam (Beacon: Seconds, Height, Width) and a burst of sparks over the plot (RareWatch.client).
local GOLD = { Color3.fromRGB(255, 236, 160), Color3.fromRGB(255, 200, 70), Color3.fromRGB(255, 170, 40) }
local AURORA = { Color3.fromRGB(90, 255, 170), Color3.fromRGB(70, 220, 240), Color3.fromRGB(170, 110, 255), Color3.fromRGB(255, 120, 220) }
RouletteConfig.Grand = {
	Legendary = {
		Title = "LEGENDARY!",
		BuildUp = 3.0,
		Pulses = { 0.5, 1.15, 1.7, 2.15, 2.55, 2.85 },
		Steps = 12, LastGap = 0.42, TeaseGap = 0.5, Silence = 1.3,
		HitAt = 0.12, LetterGap = 0.07,
		LadderFrom = 3, RungsAfter = 1.1, Rung = 0.33, RevealAfter = 1.4, RevealHold = 2.2, SkipTail = 2.2,
		Rise = 1.0, FlourishAt = 0.45, VoiceAt = 0.45,
		Tremble = 7, Cracks = 16,
		Orbit = 28, Push = 0.3, Punch = 0.14, PunchFov = 8,
		SlowSeconds = 1.2, SlowRate = 0.25,
		BeamHeight = 45, GodRays = 10, Eruption = 90,
		Darken = 0.22, Tint = Color3.fromRGB(255, 228, 185),
		Colours = GOLD, Rainbow = false, Flash = Color3.fromRGB(255, 245, 210),
		JingleLead = 1.6,
		Beacon = { Seconds = 5, Height = 140, Width = 9, Sparks = 60 },
	},
	Mythic = {
		Title = "MYTHIC!",
		BuildUp = 3.6,
		Pulses = { 0.5, 1.15, 1.75, 2.3, 2.75, 3.15, 3.45 },
		Steps = 14, LastGap = 0.5, TeaseGap = 0.6, Silence = 1.4,
		HitAt = 0.12, LetterGap = 0.09,
		LadderFrom = 3, RungsAfter = 1.2, Rung = 0.33, RevealAfter = 1.5, RevealHold = 2.4, SkipTail = 2.6,
		Rise = 1.2, FlourishAt = 0.5, VoiceAt = 0.5,
		Tremble = 9, Cracks = 22,
		Orbit = 40, Push = 0.32, Punch = 0.18, PunchFov = 11,
		SlowSeconds = 1.6, SlowRate = 0.2,
		BeamHeight = 60, GodRays = 14, Eruption = 140,
		Darken = 0.3, Tint = Color3.fromRGB(200, 205, 255),
		Colours = AURORA, Rainbow = true, Flash = Color3.fromRGB(240, 250, 255),
		JingleLead = 1.8,
		Beacon = { Seconds = 5, Height = 170, Width = 12, Sparks = 90 },
	},
}

-- The "1 in X" players see (RouletteRules.ShownOneIn): a show number, the real odds times the creature's rarity's
-- multiplier (ByRarity), climbing steeply so the rarer tiers read huge: a common's 1 in 5 shows as 1 in 500, a Mythic's
-- 1 in 100 as 1 in 10 quadrillion. Each rarity's multiplier puts its smallest shown number above the rarity below's
-- largest on every layer and luck (the real odds overlap between rarities; tests/Roulette.spec.luau checks it). A
-- variant's odds multiply on top. Everything that decides (the full/quick rule, the luck ladder, the bloom's level) uses
-- the real odds, which the Luck window shows. RealFor: rolls shown with their real odds, unchanged: a bought Mythic Block
-- is a paid random item, whose odds must be shown as they are (its INFO lists them).
RouletteConfig.ShownOdds = {
	ByRarity = { Common = 100, Uncommon = 1e3, Rare = 1e5, Epic = 1e7, Legendary = 1e10, Mythic = 1e14 },
	RealFor = { MythicBlock = true },
}

-- The reveal bloom's level (RouletteRules.RevealLevel; the sound AudioConfig.Roulette.Bloom): by the creature's rarity,
-- lifted to the luck ladder's tier for a variant (a Frosted common stays light, an Aurora reaches Epic's 4, a Celestial
-- Legendary's 5), and Top (7) for any result from the ladder's TopFromTier (Glacier Miracle, ABSOLUTE ZERO).
RouletteConfig.RevealLevels = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Top = 7, TopFromTier = 6 }

-- (the sounds, their styles and the music's duck: AudioConfig.Roulette)

return RouletteConfig
