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
  5. the luck ladder's climb (Climb below): a ladder of all seven rungs slides in at the side, and the result climbs it
     from "Lucky!" one rung at a time to its own rung, each rung its own beat (a jump: a whoosh-up riser, a landing hit,
     the rung's sting a step up C major; the rung lights in its colour, its word slams in at the centre and knocks the
     last one away); the rungs above stay dim and take a padlock as the last rung lands; rays from Super, confetti and
     a flash from Ultra, a screen-filling burst on the top two, each only once the climb reaches it
  6. the reveal: the creature in its real colours and variant look, the name big, the final "1 in X" (a clover when luck
     helped); then the bars leave, the camera returns exactly and the rescue banner, Book card and toasts follow
The quick version (everything else): the silhouette pops, fills in, "1 in X", one landing press; under a second, no
bars, no camera, no roulette.
]]
local RouletteConfig = {}

-- The full/quick rule (RouletteRules.IsFull): the full roulette only for a creature or variant new to the player, a
-- result of 1 in OneInAtLeast or rarer, or once CooldownSeconds have passed since the last full one. Reduced effects:
-- always quick. A head start's block and a Present Block that holds a creature the player already has are never full
-- for the cooldown alone: only a new creature or variant, or a rare enough result. While a full reveal plays, the next
-- block stays on its sled until the reveal has shown the creature, plus HoldMargin seconds (the network's delay:
-- RouletteRules.HoldSeconds), so nothing can break it before then.
RouletteConfig.Full = { OneInAtLeast = 100, CooldownSeconds = 20, HoldMargin = 0.5 }

-- The luck ladder: a result of 1 in From or rarer climbs to that rung. Rays (rotating behind the creature) from Super,
-- Confetti and a white Flash from Ultra, the screen-filling Burst on the top two (their stings have the flourish). Each
-- rung's Colour lights it on the climb's ladder and colours its word.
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
	Land = 0.35, -- the beat after the landing press (then the climb's first jump lands: Climb)
	Fill = 0.35, -- the silhouette fills in with its colours
	RevealHold = { 0.9, 1.0, 1.1, 1.25, 1.4, 1.55, 1.7, 1.8 }, -- by tier: the reveal stays up
	SkipTail = 0.8, -- after a tap: the result shows this long
}

-- The luck ladder's climb (RouletteRules.Climb; drawn by RouletteView:Climb, played by RescueReveal; its sounds
-- AudioConfig.Roulette.Climb). The result always starts at "Lucky!" and climbs one rung at a time to its own rung: rung 1
-- lands Timing.Land after the roulette's landing press, then each rung holds Hold, a little shorter each time (x SpeedUp,
-- never under MinHold), and the result's own rung holds FinalHold (by that rung) before the reveal. The grand reveal climbs
-- the same way from "Lucky!" (only when it reaches its LadderFrom), its last rung holding GrandFinalHold. Reduced
-- effects get no climb: only the final rung's word and sting (the quick version stays up ReducedHold longer for them).
RouletteConfig.Climb = {
	Hold = 0.45, -- the first rung's hold (seconds, its landing to the next one's)
	SpeedUp = 0.95, -- each next hold is this times the one before ...
	MinHold = 0.35, -- ... never shorter than this
	FinalHold = { 0.9, 0.95, 1.0, 1.05, 1.1, 1.3, 1.45 }, -- by the result's rung: its longer hold before the reveal
	GrandFinalHold = 0.75, -- the grand reveal's last rung (then its creature rises out of the light)
	Lead = 0.14, -- each jump's sound starts this long before it lands: its whoosh-up riser (tools/make_sfx.py reads it)
	Jump = 0.16, -- the marker's leap from one rung to the next
	Appear = 0.3, -- the ladder slides in as the roulette lands
	ReducedHold = 0.6, -- reduced effects: the quick version stays up this much longer with the final rung's word
	ReducedWordAt = 0.42, -- ... its word and sting land this long into the quick version (after the fill)
	-- The ladder at the side (RouletteView): beside the creature's card, inside the letterbox, never over the creature,
	-- the "1 in X" or the name (it spans the card's height only). Sizes are shares of the screen's height (h).
	Look = {
		Span = 1.0, -- the ladder's height: share of the card's
		Gap = 0.045, -- between the card and the ladder (h)
		Margin = 0.025, -- from the screen's edge (h)
		Marker = 0.85, -- the marker's size: share of a rung's row
		Pill = 0.075, -- each rung's bar: width (h) ...
		PillHeight = 0.5, -- ... and height (share of its row)
		Word = 0.62, -- each rung's word beside its bar: share of its row (never under Look.MinTextPixels; no words where they don't fit)
		Rail = Color3.fromRGB(150, 190, 230), -- the ladder's two rails
		RailTransparency = 0.45,
		DimColour = Color3.fromRGB(64, 78, 104), -- a rung not reached
		DimTransparency = 0.35,
		DimWord = Color3.fromRGB(150, 165, 190),
		DimWordTransparency = 0.35,
		Pop = 1.6, -- a rung lighting pops to this size ...
		PopSeconds = 0.28, -- ... settling back over this
		FinalPop = 2.1, -- the result's own rung pops bigger
		Halo = 2.4, -- the glow ring a rung sends out as it lights (its size: x the bar's height)
		LockSize = 0.8, -- the padlock on each rung above the result: share of its row
		LockStagger = 0.06, -- the padlocks pop on one after another, from just above the result
		LockColour = Color3.fromRGB(200, 214, 235),
		Slam = 2.2, -- the centre word starts this big and slams down to its size ...
		SlamSeconds = 0.12, -- ... in this long, with a small overshoot
		KnockSeconds = 0.28, -- the word before it is knocked away over this long:
		KnockRise = 0.9, -- ... flying up (x its height),
		KnockSide = 1.2, -- ... sideways (x its height),
		KnockTurn = 22, -- ... and turning (degrees)
	},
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
	TitleWord = 0.6, -- each step's title word under its "1 in X": share of the "1 in X"'s height (at least MinTextPixels)
	Name = 0.075, -- the name
	Rung = 0.085, -- the ladder's words
	MinTextPixels = 14, -- never smaller (phones)
	Bars = Color3.fromRGB(0, 0, 0),
	Clover = true, -- a clover beside a "1 in X" when luck raised it (every step's and the final one: RevealRules.Lucky)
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
--  4. The ladder's climb (only when the result reaches rung LadderFrom, "Super Lucky!", or higher: below that the title
--     and "1 in X" are the peak, a small "Lucky!" after "LEGENDARY!" read as a step down; when it does, it climbs from
--     "Lucky!" like any other: Climb, its last rung GrandFinalHold) from RungsAfter after the slam; the reveal at least
--     RevealAfter after the slam:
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
		LadderFrom = 3, RungsAfter = 0.95, RevealAfter = 1.4, RevealHold = 2.2, SkipTail = 2.2,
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
		LadderFrom = 3, RungsAfter = 1.0, RevealAfter = 1.5, RevealHold = 2.4, SkipTail = 2.6,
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

-- The reveal bloom's level (RouletteRules.RevealLevel; the sound AudioConfig.Roulette.Bloom): by the creature's rarity,
-- lifted to the luck ladder's tier for a variant (a Frosted common stays light, an Aurora reaches Epic's 4, a Celestial
-- Legendary's 5), and Top (7) for any result from the ladder's TopFromTier (Glacier Miracle, ABSOLUTE ZERO).
RouletteConfig.RevealLevels = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Top = 7, TopFromTier = 6 }

-- (the sounds, their styles and the music's duck: AudioConfig.Roulette)

-- The Swing Lab's group "Reveal: ladder climb" (F4; Studio): a slider for each of the climb's numbers, applied to the next
-- climb (the debug action "Reveal: play the ladder climb" and the Lab's Climb 1-7 buttons play one without a block).
-- Path: a key path into RouletteConfig ("Climb.Hold", "Climb.FinalHold.7", "Climb.Look.Gap"; a colour's channel 0-255:
-- "Ladder.3.Colour.R"); Sub: one of LabSubs. Unit "s" (shown in ms), "x", "deg".
local function tune(path, sub, label, min, max, step, unit)
	return { Path = path, Sub = sub, Label = label, Min = min, Max = max, Step = step, Unit = unit }
end
RouletteConfig.LabGroup = "Reveal: ladder climb"
RouletteConfig.LabSubs = {
	{ "Timing", "The climb's beats" },
	{ "Final", "The result's rung: its hold, by rung" },
	{ "Ladder", "The ladder at the side" },
	{ "Words", "The centre word: slam and knock" },
	{ "Colours", "Each rung's colour" },
}
RouletteConfig.Tunables = {
	tune("Climb.Hold", "Timing", "First rung's hold", 0.25, 0.7, 0.01, "s"),
	tune("Climb.SpeedUp", "Timing", "Each next hold (x the last)", 0.8, 1.0, 0.01, "x"),
	tune("Climb.MinHold", "Timing", "Shortest hold", 0.2, 0.6, 0.01, "s"),
	tune("Climb.GrandFinalHold", "Timing", "Grand reveal: last rung's hold", 0.3, 1.6, 0.05, "s"),
	tune("Climb.Jump", "Timing", "Marker's leap", 0.06, 0.35, 0.01, "s"),
	tune("Climb.Appear", "Timing", "Ladder slides in", 0.1, 0.6, 0.01, "s"),
	tune("Timing.Land", "Timing", "Landing press to the first rung", 0.15, 0.7, 0.01, "s"),
	tune("Climb.ReducedHold", "Timing", "Reduced effects: extra hold for the word", 0, 1.2, 0.05, "s"),
	tune("Climb.Look.Span", "Ladder", "Height (x the card's)", 0.6, 1.2, 0.05, "x"),
	tune("Climb.Look.Gap", "Ladder", "Gap from the card", 0, 0.15, 0.005),
	tune("Climb.Look.Margin", "Ladder", "Margin from the edge", 0, 0.1, 0.005),
	tune("Climb.Look.Marker", "Ladder", "Marker (x a row)", 0.4, 1.4, 0.05, "x"),
	tune("Climb.Look.Pill", "Ladder", "Rung bar width", 0.03, 0.15, 0.005),
	tune("Climb.Look.PillHeight", "Ladder", "Rung bar height (x a row)", 0.2, 0.9, 0.05, "x"),
	tune("Climb.Look.Word", "Ladder", "Rung word (x a row)", 0.4, 0.95, 0.01, "x"),
	tune("Climb.Look.DimTransparency", "Ladder", "Dim rungs: transparency", 0, 0.9, 0.05),
	tune("Climb.Look.Pop", "Ladder", "A rung's pop", 1, 2.5, 0.05, "x"),
	tune("Climb.Look.FinalPop", "Ladder", "The result's rung's pop", 1, 3, 0.05, "x"),
	tune("Climb.Look.PopSeconds", "Ladder", "Pop settles over", 0.1, 0.6, 0.01, "s"),
	tune("Climb.Look.Halo", "Ladder", "Glow ring (x the bar)", 1, 4, 0.1, "x"),
	tune("Climb.Look.LockSize", "Ladder", "Padlock (x a row)", 0.4, 1.2, 0.05, "x"),
	tune("Climb.Look.LockStagger", "Ladder", "Padlocks one after another", 0, 0.2, 0.01, "s"),
	tune("Look.Rung", "Words", "Centre word height (h)", 0.05, 0.14, 0.005),
	tune("Climb.Look.Slam", "Words", "Slam from (x its size)", 1, 3.5, 0.1, "x"),
	tune("Climb.Look.SlamSeconds", "Words", "Slam in over", 0.04, 0.3, 0.01, "s"),
	tune("Climb.Look.KnockSeconds", "Words", "Knocked away over", 0.1, 0.6, 0.01, "s"),
	tune("Climb.Look.KnockRise", "Words", "Knocked: up (x its height)", 0, 2.5, 0.05, "x"),
	tune("Climb.Look.KnockSide", "Words", "Knocked: sideways (x its height)", 0, 3, 0.05, "x"),
	tune("Climb.Look.KnockTurn", "Words", "Knocked: turn", 0, 60, 1, "deg"),
}
for rung = 1, #RouletteConfig.Ladder do
	table.insert(RouletteConfig.Tunables, tune(`Climb.FinalHold.{rung}`, "Final", `{RouletteConfig.Ladder[rung].Text} as the result`, 0.4, 2.2, 0.05, "s"))
end
for rung, entry in RouletteConfig.Ladder do
	for _, channel in { "R", "G", "B" } do
		table.insert(RouletteConfig.Tunables, tune(`Ladder.{rung}.Colour.{channel}`, "Colours", `{entry.Text} {channel}`, 0, 255, 1))
	end
end

-- (a tunable's place: the table holding it, its key and, for a colour, its channel)
local function place(path: string)
	local parts = string.split(path, ".")
	local last = #parts
	local channel = nil
	if parts[last] == "R" or parts[last] == "G" or parts[last] == "B" then
		channel = parts[last]
		last -= 1
	end
	local node: any = RouletteConfig
	for i = 1, last - 1 do
		node = node[tonumber(parts[i]) or parts[i]]
		if type(node) ~= "table" then
			return nil
		end
	end
	return node, tonumber(parts[last]) or parts[last], channel
end

-- A tunable's number now (a colour's channel 0-255), and changes to them ({ [path] = number }, each kept in its range).
function RouletteConfig.TuningGet(path: string): number?
	local node, key, channel = place(path)
	local value = node and node[key]
	if channel then
		if typeof(value) ~= "Color3" then
			return nil
		end
		local colour = value :: Color3
		local share = if channel == "R" then colour.R elseif channel == "G" then colour.G else colour.B
		return math.floor(share * 255 + 0.5)
	end
	return if type(value) == "number" then value else nil
end

function RouletteConfig.TuningSet(values)
	for _, entry in RouletteConfig.Tunables do
		local value = values[entry.Path]
		if type(value) == "number" and value == value then
			local node, key, channel = place(entry.Path)
			if node then
				value = math.clamp(value, entry.Min, entry.Max)
				if channel then
					local colour = node[key]
					if typeof(colour) == "Color3" then
						local r, g, b = colour.R * 255, colour.G * 255, colour.B * 255
						if channel == "R" then
							r = value
						elseif channel == "G" then
							g = value
						else
							b = value
						end
						node[key] = Color3.fromRGB(math.floor(r + 0.5), math.floor(g + 0.5), math.floor(b + 0.5))
					end
				else
					node[key] = value
				end
			end
		end
	end
end

return RouletteConfig
