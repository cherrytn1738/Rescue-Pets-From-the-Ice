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
-- The reveal bloom's level (RouletteRules.RevealLevel; the sound AudioConfig.Roulette.Bloom): by the creature's rarity,
-- lifted to the luck ladder's tier for a variant (a Frosted common stays light, an Aurora reaches Epic's 4, a Celestial
-- Legendary's 5), and Top (7) for any result from the ladder's TopFromTier (Glacier Miracle, ABSOLUTE ZERO).
RouletteConfig.RevealLevels = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Top = 7, TopFromTier = 6 }

-- (the sounds, their styles and the music's duck: AudioConfig.Roulette)

return RouletteConfig
