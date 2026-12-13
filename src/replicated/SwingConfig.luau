--[[
SwingConfig: how each family of tools is held and swung (docs/GAME_DESIGN.md, "Tools"; the plan is
store-assets/visual-review/swings/SWING_SPEC.md). PickSwing.client plays it on every tap; PickService holds the tool
with its family's Grip.

Families (UpgradeConfig.Tools[tier].Family), each with its own variants that take turns:
 * Pick: the overhead strike and its two diagonals (Overhead, FromLeft, FromRight), arcing from the shoulders.
 * Hammer: a slam from high behind with a 20 ms hang at the top of the wind-up (Phases.Hang), a bigger impact (a
   stronger camera nudge, a chunkier chip burst): Slam, then SlamRight (down from over the right shoulder).
 * Axe: diagonal chops turning from the hips, alternating ChopLeft (from over the left shoulder) and ChopRight.
 * Sword: quick slashes in a 3-hit combo turning from the hips, SlashRight (sweeping in from the right), SlashLeft
   (back across from the left), SlashOverhead, with a trail during the slash.
 * Spear (the spears and the Ice Drill): drawn back, the point kept on the ice, then a straight thrust (Thrust,
   ThrustLow in turn); a drill's bit spins on the hit.
Each swing: the hold (the family's ready stance), the top of the wind-up (the hammer's hang), the contact (the tool's
frontmost point on the ice at the family's strike distance, the elbow nearly straight), a small rebound and the eased
return to exactly the hold. Phases: how long each part takes at tier 1 and speed 1 (WindUp, the hammer's Hang inside
it, Strike, Rebound, Return); SwingConfig.Rebuild works out WindUpEnd, ImpactAt (the contact) and Length (the track's
times) and the runtime Timing (with the HitStop: SwingRules.Timing), and retimes the poses (authored on the defaults),
so the Swing Lab can tune them. Contact first: the click only starts the swing; the hit's effects, its sound, its damage number,
the camera nudge and the counted tap all come at the contact (PickSwing). Markers: "StrikeStart" (the wind-up ends)
and "Contact" on their keyframes, for other players' copies of the effects (a later step).

Body: the upper body (UpperTorso, Head, the arms) is the variant's animation; the legs and the pelvis are its
<Variant>Stance (the pelvis turning away at the top and back at contact, the knees dropping into the hit, the feet
planted), played only while standing still, so walking legs stay free. Bend: the torso's limits, degrees back at the
wind-up and forward at contact (the spec checks every pose). Body.Arc scales the wind-up's turn from the contact pose,
Body.Hip the stance (the Lab's Body sliders). The hold's right arm loops while the tool is held (<Family>Hold,
PickSwing), so a swing starts and ends exactly where the arm already is.

Grip: the Tool.Grip for the family. Every tool model has its handle along +Y from its butt and its striking side
toward -X (tools/blender/tools_tiers.py); the grip turns that into the swing: picks, hammers and axes lead with the
-X side (the handle across the hand), swords hold the blade tilted 40 degrees up from the forearm, spears point along
the forearm.
Impact: the chip burst at the strike point (TapFeedback): Chips and Sparks scale the counts, ChipSize the chips.

Poses: per keyframe, per body part (the joint's Part1: RightUpperArm is the RightShoulder joint), { X, Y, Z } rotation
in degrees and an optional Move = { X, Y, Z } in studs (LowerTorso only: the pelvis dropping). These are the joint's
Transform (CFrame.Angles(X, Y, Z)), so they work for the classic Motor6D joints and the new AnimationConstraint ones
alike. R15 joints: X rotation raises an arm or a leg forward, Y twists, Z swings a right arm out to the side (a left one
across the body); the elbow flexes with +X, the wrist cocks the tool back with +X; Waist +Y turns the chest left, Waist
-X leans it forward; knees bend with -X. The poses are designed offline (tools/swing_design/specs.py: inverse
kinematics onto the ice, checked for the arc, the torso, the elbow, the tool against the ice and the body) and written
into the generated block below by `python tools/swing_design/specs.py luau`. EasingStyle: Roblox's CubicV2 (the legacy
Cubic runs In and Out the wrong way round).

AnimationIds: the uploaded Animation assets (group 921449746), made from these poses by
tools/make_swing_animations.py and uploaded with tools/upload_models.py. The swings' uploads (every one of the 73,
2026-12-10) are in SwingTuning.AnimationIds, which replace AnimationIds.R15's entries at load; AnimationIds.Old keeps
the earlier uploads (the old poses of the 24 variants) as each one's fallback, played if its new upload fails to load
(PickSwing, ToolFX: ContentProvider's preload). An R6 avatar, or a variant with neither, plays the default tool slash;
a missing fast chop, finisher, Heavy set, stance or hold leaves it out (a single swing, the Light set, no stance).
In Studio, StudioBuildsPoses (off) plays every animation built from the poses here instead (SwingAnimations.Register,
your screen only): for poses changed since the last upload.
]]
local SwingConfig = {}

SwingConfig.FadeIn = 0.04 -- the blend into a swing (from the hold, or from the last swing)
SwingConfig.DefaultSlashContact = 0.15 -- an R6 avatar's default tool slash (no uploaded swing): its contact, seconds
SwingConfig.StanceWhenSlowerThan = 0.5 -- studs/s: the stance (pelvis and knees) plays only while (nearly) standing still
SwingConfig.HoldFade = 0.15 -- the hold's blend in and out as a tool is taken out or put away
SwingConfig.EasingStyle = "CubicV2" -- Enum.PoseEasingStyle for every keyframe (SwingAnimations.Build)
-- Studio: play the animations built from these poses (registered, your screen only) in place of the uploads: only
-- while poses changed since the last upload are being tried (the uploads of 2026-12-10 are the poses here).
SwingConfig.StudioBuildsPoses = false
-- the swing trail (a sword's slash): mostly plain colour, the tier's spark colour (added light vanishes against snow)
SwingConfig.Trail = { Lifetime = 0.16, Transparency = { 0.1, 1 }, WidthScale = { 1, 0.3 }, LightEmission = 0.1, AfterImpact = 0.08 }
SwingConfig.BitSpin = { Speed = 40, Seconds = 0.45 } -- a drill bit's spin on the hit (radians/s, slowing to a stop)
-- The hit-stop (section 5): the chips and crystal bits launch as it ends, ChipBoost times faster (the pent-up feel).
SwingConfig.HitStop = { ChipBoost = 1.15 }
-- The smear (section 5): every tool's downswing trail, from the strike's start to AfterContact seconds after the
-- contact, between the Tip and a point on the handle's axis at Base x the tip's height above the grip; in the tool's
-- spark colour, its start transparency and lifetime by the tier's weight (SwingConfig.Weight.Smear, SwingRules.Curve).
SwingConfig.Smear = { Base = 0.65, AfterContact = 0.04, WidthScale = { 1, 0.5 }, LightEmission = 0.15 }

-- Phases at tier 1 (SWING_SPEC section 3): WindUp (from the click to the strike's start; the hammer's Hang is its last
-- part, held at the top), Strike (to the contact), Rebound, Return (to the hold). HitStop: the pause at the contact
-- (runtime, not in the track: SwingRules.Timing; section 5): the swing and its stance freeze on the contact pose and the
-- block holds its squash; the flash, the sound and the nudge start at contact, the chips launch as it ends. Bend: the
-- torso's limits in degrees (back at the wind-up, forward at contact). Body: Arc x the wind-up's turn, Hip x the stance.
-- Nudge: the camera's kick at contact (studs, seconds, a roll of Roll degrees), along each variant's strike direction
-- (Strikes: camera space, +X right, +Y up, +Z back: down for overheads, sideways for slashes, forward for a thrust).
SwingConfig.Families = {
	Pick = {
		Variants = { "Overhead", "FromLeft", "FromRight" },
		Phases = { WindUp = 0.045, Strike = 0.03, Rebound = 0.06, Return = 0.18 }, HitStop = 0.035,
		Bend = { Back = 12, Forward = 6 },
		Body = { Arc = 1, Hip = 1 },
		Nudge = { Strength = 0.22, Seconds = 0.1, Roll = 0.4 },
		Strikes = { Overhead = { 0, -1, 0.25 }, FromLeft = { 0.5, -1, 0.2 }, FromRight = { -0.5, -1, 0.2 },
			FastLeft = { 0.5, -1, 0.2 }, FastRight = { -0.5, -1, 0.2 } },
		Impact = { Chips = 1, ChipSize = 1, Sparks = 1 },
		Grip = CFrame.Angles(0, math.rad(90), 0),
	},
	Hammer = {
		Variants = { "Slam", "SlamRight" },
		Phases = { WindUp = 0.055, Hang = 0.02, Strike = 0.035, Rebound = 0.07, Return = 0.22 }, HitStop = 0.045,
		Bend = { Back = 15, Forward = 8 },
		Body = { Arc = 1, Hip = 1 },
		Nudge = { Strength = 0.35, Seconds = 0.14, Roll = 0.8 },
		Strikes = { Slam = { 0, -1, 0.3 }, SlamRight = { -0.4, -1, 0.3 }, FastLeft = { 0.3, -1, 0.3 }, FastRight = { -0.4, -1, 0.3 } },
		Impact = { Chips = 2, ChipSize = 1.5, Sparks = 1.3 },
		Grip = CFrame.Angles(0, math.rad(90), 0),
	},
	Axe = {
		Variants = { "ChopLeft", "ChopRight" },
		Phases = { WindUp = 0.04, Strike = 0.03, Rebound = 0.06, Return = 0.18 }, HitStop = 0.035,
		Bend = { Back = 4, Forward = 5 },
		Body = { Arc = 1, Hip = 1 },
		Nudge = { Strength = 0.25, Seconds = 0.1, Roll = 0.5 },
		Strikes = { ChopLeft = { 0.7, -0.7, 0.2 }, ChopRight = { -0.7, -0.7, 0.2 }, FastLeft = { 0.7, -0.7, 0.2 }, FastRight = { -0.7, -0.7, 0.2 } },
		Impact = { Chips = 1.4, ChipSize = 1.15, Sparks = 1 },
		Grip = CFrame.Angles(0, math.rad(90), 0),
	},
	Sword = {
		Variants = { "SlashRight", "SlashLeft", "SlashOverhead" },
		Phases = { WindUp = 0.03, Strike = 0.03, Rebound = 0.05, Return = 0.16 }, HitStop = 0.03,
		Bend = { Back = 3, Forward = 4 },
		Body = { Arc = 1, Hip = 1 },
		Nudge = { Strength = 0.16, Seconds = 0.08, Roll = 0.3 },
		Strikes = { SlashRight = { -1, -0.2, 0 }, SlashLeft = { 1, -0.2, 0 }, SlashOverhead = { 0, -1, 0.2 },
			FastLeft = { 1, -0.2, 0 }, FastRight = { -1, -0.2, 0 } },
		Impact = { Chips = 0.75, ChipSize = 0.9, Sparks = 1.6 },
		Trail = true,
		Grip = CFrame.Angles(math.rad(50), 0, 0),
	},
	Spear = {
		Variants = { "Thrust", "ThrustLow" },
		Phases = { WindUp = 0.04, Strike = 0.025, Rebound = 0.06, Return = 0.17 }, HitStop = 0.03,
		Bend = { Back = 6, Forward = 7 },
		Body = { Arc = 1, Hip = 1 },
		Nudge = { Strength = 0.2, Seconds = 0.09, Roll = 0.3 },
		Strikes = { Thrust = { 0, -0.1, -1 }, ThrustLow = { 0, -0.3, -1 }, FastLeft = { 0, -0.1, -1 }, FastRight = { 0, -0.3, -1 } },
		Impact = { Chips = 1, ChipSize = 0.85, Sparks = 1.2 },
		-- (held 0.25 studs further back along the shaft, so the long spears' butt ends pass clear of the chest)
		Grip = CFrame.new(0, -0.25, 0) * CFrame.Angles(math.rad(90), 0, 0),
	},
}
SwingConfig.FamilyOrder = { "Pick", "Hammer", "Axe", "Sword", "Spear" }

-- Weight by tier (SWING_SPEC section 8): w = (tier - 1) / (WeightTier - 1), 0 at tier 1 and 1 at tier 18 (the exclusive
-- tools' look tiers 19 and 20 sit just past it). Every factor grows with w; damage and the tap rate never change.
SwingConfig.WeightTier = 18
SwingConfig.Weight = {
	Playback = 0.55, -- the swing's time x (1 + 0.55 w): slower is heavier
	HitStop = 0.7, -- the hit-stop x (1 + 0.7 w)
	Nudge = 1.5, -- the camera nudge x (1 + 1.5 w)
	ChipCount = 0.8, ChipSize = 0.4, -- the chips' count x (1 + 0.8 w), their size x (1 + 0.4 w)
	ImpactPitch = 0.22, -- the impact sound's pitch x (1 - 0.22 w)
	WhooshPitch = 0.18, WhooshLength = 0.3, -- the whoosh's pitch x (1 - 0.18 w), its length x (1 + 0.3 w)
	Body = { From = 0.3, FromDb = -18, ToDb = -6 }, -- the body thump layer: from w 0.3, rising to -6 dB at w 1
	Smear = { Transparency = 0.8, TransparencyDrop = 0.55, Lifetime = 0.05, LifetimeGrowth = 0.08 }, -- 0.80 - 0.55 w, 0.05 + 0.08 w s
}

-- Rhythm (SWING_SPEC section 7): one click is one swing, one contact and one counted tap. A click while a swing hasn't
-- reached its cancel window (its contact, the hit-stop, then CancelAfter) waits in the buffer (at most BufferSize; one
-- older than BufferMaxAge seconds is dropped, so no stale swings); a click with the buffer full is dropped (no swing, no
-- tap). The next swing starts at the cancel window, blending in over FollowBlend from wherever the follow-through is.
-- The click rate is an exponential average of the gaps between clicks (RateSmoothing per click; a ResetGap pause starts
-- afresh): below HurryFrom taps a second every swing plays at its own speed; from there a swing plays quicker (up to
-- MaxSpeed times) so it reaches its cancel window as the next click arrives (SwingRules.SwingSpeed).
-- Fast: from EnterRate taps a second the fast chops take over (each family's <Family>FastLeft and FastRight in turn,
-- Length seconds each at speed 1: WindUp, then Strike to the contact, then up into the other's ready pose), back to
-- single swings after LeaveAfter clicks below LeaveRate. Their hit-stop is HitStop, every AccentEvery-th chop the accent
-- (AccentStop and AccentDb louder: volume only, never a pitch). A chop plays slower by tier (speed / (1 + TierSlow w))
-- but always fast enough to fit the click gap (at most MaxSpeed: SwingRules.ChopSpeed). The last chop of a run ends on
-- its ready pose and eases back to the hold over ReturnSeconds.
SwingConfig.Rhythm = {
	BufferSize = 2,
	BufferMaxAge = 0.35,
	CancelAfter = 0.025,
	FollowBlend = 0.05,
	RateSmoothing = 0.35,
	ResetGap = 0.6,
	HurryFrom = 3,
	MaxSpeed = 1.5,
	Fast = {
		EnterRate = 5.5, LeaveRate = 4, LeaveAfter = 2,
		WindUp = 0.03, Strike = 0.025, Length = 0.1,
		HitStop = 0.015, AccentStop = 0.03, AccentEvery = 3, AccentDb = 2,
		TierSlow = 0.2, MaxSpeed = 1.4, ReturnSeconds = 0.22,
		Nudge = 0.5, -- (a chop's camera nudge: this share of the family's)
	},
}

-- The Rhythm Streak (SWING_SPEC section 14; rules SwingRules.StreakStep / StreakStrikeMultiplier / StreakNote /
-- StreakCrescendo, the client's SwingRules.Streak, the server's SwingRules.ServerStreak; TapService applies it,
-- SwingStreak predicts it): strikes that land (contacts the server counts), not clicks, in a repeating cycle of
-- HitsPerStep x Steps strikes (32). Each strike plays the step's marimba note (an octave of the major scale: do, re, mi,
-- fa, sol, la, ti, high do, BaseNote semitones above the family's own do), a step up every HitsPerStep strikes; the
-- cycle's last strike is the Crescendo: the resolving chord (do, mi, sol, do' in the cycle's Voicings, every BigEvery-th
-- Crescendo in a row the Big one), Crescendo times the damage on that hit, and the streak starts again at the first
-- note. A gap longer than BreakGap between two strikes breaks it (the fizzle; back to the start). Each step above the
-- first adds BonusPerStep to the strike's damage to the ice (crystals per tap never change); it resets with the cycle.
-- The meter and the fizzle start from the cycle's second step (a real streak: more than HitsPerStep strikes). The
-- server allows a batch's lateness: ServerLag seconds on top of BreakGap and the batch time. Volume: dB on the chord and
-- the fizzle. Steps, ServerLag, Scale and the voicings are fixed (not in the Lab). Auto Pick neither builds nor keeps it.
-- Tuned with `python tools/economy_sim.py --streak` against the old streak (+6.25% a step to x1.5): see SWING_SPEC 14.
SwingConfig.Streak = {
	HitsPerStep = 4,
	BreakGap = 0.75,
	BonusPerStep = 0.08,
	Crescendo = 3,
	BigEvery = 4,
	BaseNote = 0,
	Volume = 0,
	Steps = 8,
	ServerLag = 0.4,
	Scale = { 0, 2, 4, 5, 7, 9, 11, 12 }, -- the major scale's octave: the semitones of steps 1-8
	-- the Crescendo's chord, semitones from the family's do, one voicing a cycle in turn (do-mi-sol-do in each), strummed
	-- Strum seconds apart from the lowest; the Big one (every BigEvery-th Crescendo in a row) a wider voicing
	Voicings = { { 0, 4, 7, 12 }, { 4, 7, 12, 16 }, { -5, 0, 4, 7, 12 }, { 0, 7, 12, 16 } },
	BigVoicing = { -12, 0, 4, 7, 12, 16 },
	Strum = 0.018,
}

-- Juice (client Juice and the pieces it feeds; pure rules JuiceRules; docs/GAME_DESIGN.md "Juice"): extra on-screen
-- effects while you tap. Everything grows with the Rhythm Streak: its heat goes from 0 at the first note to 1 at the top
-- note (JuiceRules.Heat), and an effect is Grow times bigger, more and warmer (Cold blue to Warm gold) at the top; the
-- Crescendo is the peak. Sizes are px at 1080p (times UIKit.HudPx()). Reduced effects: no shake, no flashes, most
-- particles off (each item says what stays). Drawn beneath the HUD and the damage numbers (the Juice screen's
-- DisplayOrder), hidden while a window is open or the HUD is hidden; every effect comes from a pool with a cap.
-- Every number here is a Swing Lab slider (the "Juice:" groups).
SwingConfig.Juice = {
	Cold = Color3.fromRGB(150, 220, 255), -- the first note's colour
	Warm = Color3.fromRGB(255, 205, 64), -- the top note's (the Crescendo's gold)
	Grow = 1, -- at the top note an effect is 1 + Grow times its size and count
	-- every flying sparkle, crystal glint and snowflake on screen comes from one pool of Sprites pictures (the oldest is
	-- reused past it). Phones (the touch layout) draw lighter: Phone.Sprites at most, and Phone.Shards x the shards and puffs.
	Sprites = 30,
	Phone = { Sprites = 22, Shards = 0.5, Stars = 4, Pops = 1, TrailSpacing = 30, Numbers = 4 }, -- (and the stars, pops and trail lighter)
	-- 1. the tap ripple: at the click or touch point (a gamepad: the block's middle), the moment you click: a frosty ring
	-- growing from Start to Size px across, Thickness px, and Sparkles little sparkles flying SparkleReach px out.
	-- Reduced effects: the ring only. 12: the ring and its sparkles take the click's rainbow hue (the sparkles White of
	-- the way to white).
	Ripple = { Seconds = 0.32, Start = 12, Size = 74, Thickness = 4, Transparency = 0.2, Sparkles = 1, SparkleSize = 16, SparkleReach = 44, Max = 4, White = 0.3 },
	-- 2. crystals to the counter: on each counted hit PerHit crystal shards burst BurstReach px off the contact point for
	-- Burst seconds, then fly in an arc (bowed up by Arc x the distance) into the crystal counter over Seconds, shrinking
	-- to EndSize of Size; each one landing bumps the counter (its icon Bump bigger). At most Max fly at once: past it a
	-- new shard merges into one already flying (it grows, up to MergeGrow, and bumps harder), so fast tapping stays
	-- clean. Reduced effects: one shard a hit.
	Crystals = { PerHit = 2, Max = 8, Burst = 0.12, BurstReach = 46, Seconds = 0.5, Arc = 0.3, Size = 30, EndSize = 0.6, Bump = 0.18, MergeGrow = 1.6 },
	-- 3. the frost edge glow: a soft glow on the screen's edges, Width of its short side deep, that builds with the
	-- streak: Faint (its transparency at the edge) in Cold blue at the first note to Full in Warm gold at the top,
	-- easing there over Rise seconds and breathing a little (Breathe). A break fades it out over Fade seconds; the
	-- Crescendo flares it to Flare in full gold for FlareSeconds, then it drops back to the first note's faint blue.
	-- Reduced effects: the glow without the flare.
	EdgeGlow = { Width = 0.12, Faint = 0.9, Full = 0.62, Flare = 0.25, FlareSeconds = 0.45, Rise = 0.25, Fade = 0.4, Breathe = 0.04 },
	-- 4. speed lines: while you're in the fast chops (PickSwing.Chopping), thin lines streak in from the screen's edges,
	-- Rate a second (more up the streak), each Length px long and Thickness thick, travelling Travel px inward over
	-- Seconds and never deeper than Depth of the way to the middle; at most Max at once; they fade in over FadeIn as the
	-- chops start. Reduced effects: none.
	SpeedLines = { Rate = 22, Max = 10, Length = 150, Thickness = 3, Travel = 110, Seconds = 0.22, Transparency = 0.55, Depth = 0.22, FadeIn = 0.25 },
	-- 5. the HP bar's reaction (BlockBar): a small shake on each of your hits (Shake px, bigger up the streak; the ends
	-- stay still), and a white chunk where the HP just went: it hangs for Hang seconds after the last hit, then drains to
	-- the fill over about Drain seconds; it never trails the fill by more than MaxLag of the bar. Reduced effects: the
	-- chunk without the shake.
	Bar = { Shake = 2, Hang = 0.3, Drain = 0.35, MaxLag = 0.25, Transparency = 0.1 },
	-- 6. the streak meter (StreakMeter): each note's pip hops Bounce px (meter units) as it lights and bounces back over
	-- Seconds, and Trail sparkles (more up the streak) run from it to the next pip over TrailSeconds. Reduced effects: the
	-- hop without the sparkles.
	Meter = { Bounce = 9, Seconds = 0.4, Trail = 3, TrailSize = 7, TrailSeconds = 0.3 },
	-- 7. the creature inside the ice (IceBlocks; its frozen model, moved as one, so it costs a few sums a frame): it
	-- struggles more as the block's HP goes (JuiceRules.Struggle: nothing until From of the HP is gone, then rising as
	-- the Power-th power to 1 at the end): it looks around (turning up to Look degrees, a new glance every LookEvery
	-- seconds, quicker near the end), wiggles (up to Wiggle degrees, Speed times a second) and shakes (Jitter studs at
	-- the end); each of your hits makes it flinch (Flinch degrees, gone in FlinchSeconds). On every block, yours and
	-- the others'; the flinch on yours. Reduced effects: half the wiggle and no jitter.
	Creature = { From = 0.08, Power = 1.6, Look = 24, LookEvery = 1.5, Wiggle = 8, Speed = 2.2, Jitter = 0.05, Flinch = 6, FlinchSeconds = 0.22 },
	-- 8. ice shards and snow puffs (TapFeedback, your own hits): on heavier hits and higher notes, bigger ice shards fly
	-- off the block towards the camera (JuiceRules.Shards: PerWeight x the tool's weight (0 at tier 1, 1 at tier 18) +
	-- PerHeat x the streak's heat + Heavy on a finisher, a Crescendo or a fast chop's accent, rounded, at most Max; none
	-- on a light hit early in a streak), Size studs long (x the tool's chip size), Toward of the way towards the camera,
	-- at Speed studs/s; each fades as it comes within Near studs of the camera. With them PuffShare snow puffs a shard
	-- (PuffSize studs). Reduced effects: none.
	Shards = { PerWeight = 2, PerHeat = 2, Heavy = 3, Max = 6, Size = 0.7, Toward = 0.7, Speed = 20, Life = 0.6, Near = 6, PuffShare = 0.6, PuffSize = 2.2 },
	-- 9. the Crescendo burst (with Crescendo's gold ring on the ground and the edge glow's flare): a gold shockwave ring
	-- across the screen from the block (to Ring x the screen's diagonal over RingSeconds, RingThickness px), a quick
	-- bloom pulse (the Lighting's bloom Bloom brighter, over BloomSeconds), and a shower of snowflake confetti
	-- (Confetti flakes, BigConfetti for the big one, ConfettiSize px, falling over ConfettiSeconds). Reduced effects:
	-- the ring only.
	Crescendo = { Ring = 1.1, RingSeconds = 0.55, RingThickness = 12, RingTransparency = 0.2, Bloom = 0.5, BloomSeconds = 0.35,
		Confetti = 18, BigConfetti = 26, ConfettiSize = 22, ConfettiSeconds = 1.5 },
	-- 10. rainbow damage numbers (TapFeedback): each new hit of yours takes the next colour round the rainbow, Colours in
	-- turn and round again: Step colours on at SlowRate taps a second or slower, easing up to FastStep at FastRate (so
	-- fast tapping flows through them quicker), and each number drifts Drift colours on as it floats up (always with
	-- the heavy dark outline). The Crescendo's shimmers through the whole rainbow (Shimmer times round a second) over a
	-- Gold outline GoldOutline px thick inside the dark one. A click's hue waits HueWait seconds for its contact's
	-- number (its stars and ring share it). Auto Pick's numbers keep their pale look.
	Rainbow = {
		Colours = {
			Color3.fromRGB(255, 92, 92), -- red
			Color3.fromRGB(255, 160, 56), -- orange
			Color3.fromRGB(255, 226, 64), -- yellow
			Color3.fromRGB(104, 230, 110), -- green
			Color3.fromRGB(84, 172, 255), -- blue
			Color3.fromRGB(190, 118, 255), -- purple
		},
		Step = 1, FastStep = 1.5, SlowRate = 3, FastRate = 10, Drift = 0.6, Shimmer = 1.2,
		Gold = Color3.fromRGB(255, 205, 64), GoldOutline = 3, HueWait = 0.6,
	},
	-- 10b. the damage numbers' font (every hit's and the Crescendo's, its "x3" too): Face, drawn at Scale x the
	-- number's size. Roblox sizes text by the font's line height: Luckiest Guy's line is tighter than Fredoka One's
	-- (1.0 against 1.21 of its em, the digits the same 0.76 of the em in both), so at one TextSize its digits draw
	-- 1.21x as tall; Scale 0.83 keeps them the size Fredoka One drew them. Never under DamageNumbers.MinPx.
	Font = { Face = Enum.Font.LuckiestGuy, Scale = 0.83 },
	-- 11. star burst: Count tiny stars and snowflakes (a Snowflakes share of them; Extra more at the top note) pop
	-- Reach px out of the click or touch over Seconds, Size px, in the click's hue. Reduced effects: none.
	Stars = { Count = 5, Extra = 1, Size = 14, Reach = 52, Seconds = 0.24, Snowflakes = 0.4 },
	-- 13. the trail: while you tap Rate times a second or faster (and Linger seconds after), a short rainbow sparkle trail
	-- follows the cursor or finger: a sparkle every Spacing px it moves (at most PerFrame a frame), Idle a second while
	-- it holds still, Size px, gone in Seconds; its colour runs Hue colours on every 100 px. Reduced effects: none (and
	-- none with a gamepad).
	Trail = { Rate = 5, Linger = 0.3, Spacing = 22, PerFrame = 3, Idle = 4, Size = 13, Seconds = 0.2, Hue = 1.6 },
	-- 14. crystal pops: one to Count tiny crystals (at random) pop out of the click, up at Up px/s and Side px/s apart, fall back under
	-- Gravity px/s^2, bounce once on a floor Floor px below the click (keeping Bounce of their speed) and fade over
	-- Seconds, Size px. Reduced effects: one.
	Pops = { Count = 2, Size = 16, Up = 320, Side = 130, Gravity = 2400, Floor = 34, Bounce = 0.45, Seconds = 0.5 },
	-- 15. the hit counter (StreakMeter): "x24", your hits in a row, just left of the streak meter while it shows (from
	-- From hits); it pops to Pop on each hit (back over PopSeconds), Text px (meter units), and turns from white to the
	-- rainbow as it grows (HueStep colours on a hit, fully coloured by Full hits). It resets when the streak breaks.
	Counter = { From = 5, Full = 32, HueStep = 0.5, Text = 30, Pop = 1.35, PopSeconds = 0.18, Gap = 10 },
	-- 16. falling damage numbers (TapFeedback): each of your hit's numbers pops in at the hit tilted TiltMin to TiltMax
	-- degrees either way (at random), is kicked up at Kick px/s with a sideways drift of up to Drift px/s either way,
	-- then falls under Gravity px/s^2 off the bottom of the screen, spinning up to Spin degrees a second, keeping its
	-- rainbow colour and fading only from FadeFrom of Seconds (gone by Seconds, or once it has left the screen). The
	-- Crescendo's is Crescendo.Size x bigger, hangs Crescendo.Hang seconds before it falls and falls at Crescendo.Gravity
	-- x the gravity (and Crescendo.Seconds x as long). At most Max on screen (Phone.Numbers on a phone): over it the
	-- oldest fades out in FadeSeconds. Reduced effects (or the juice off): they rise and fade in place, as before.
	Fall = {
		TiltMin = 10, TiltMax = 15, Kick = 380, Drift = 150, Gravity = 2400, Spin = 60, Seconds = 1.4, FadeFrom = 0.7,
		Max = 7, FadeSeconds = 0.12,
		Crescendo = { Size = 1.15, Hang = 0.35, Gravity = 0.5, Seconds = 1.4 },
	},
}

-- Reach (SWING_SPEC section 6): the tool really reaches the ice. Distances are horizontal, from the character's root to
-- the nearest point of the block's footprint (SwingRules.FaceDistance).
--  * Measured: where each tier's tool lands on the ice's surface at contact (its frontmost point, the furthest variant
--    0.05 into the ice and the others just short of it), measured from the poses and the tools' real points by
--    `python tools/swing_design/specs.py reach`; StrikeDistance (each family's first tier) plus PerTier a tier for a
--    family and tier not measured.
--  * A swing starts in place within the window [strike - Inside, strike + Outside]; further out (up to DashFrom) a
--    click dashes straight in to the strike distance on the face you're facing (off a corner, the camera picks
--    one of its two faces: SwingRules.DashTarget) at DashSpeed (eased in and out over DashEase), the swing timed
--    so its contact comes as the dash ends; any move input cancels the dash and the clicks waiting. Closer than the
--    window: a step back (StepBackSeconds). Beyond DashFrom: no swing, and a "Get closer" toast at most every
--    TooFarToastEvery seconds.
--  * Every swing turns the character to face the block over TurnSeconds (eased out); AutoRotate stays off until
--    contact + AutoRotateAfter, so walking while swinging strafes.
--  * At contact the tap counts only within strike + Outside + CountSlack (the tool reached the ice): never as far as
--    the server's limit (GameConfig.Taps.MaxDistance), so a tap the server would drop never shows a full hit.
SwingConfig.Reach = {
	StrikeDistance = { Pick = 3.71, Hammer = 4.1, Axe = 3.96, Sword = 4.83, Spear = 6.06 },
	Measured = {
		Pick = { [1] = 3.71, [4] = 4.40, [11] = 4.88, [17] = 5.23 },
		Hammer = { [2] = 4.10, [7] = 4.71, [12] = 4.97, [16] = 5.19 },
		Axe = { [3] = 3.96, [8] = 5.25, [14] = 6.04, [20] = 6.53 },
		Sword = { [5] = 4.83, [10] = 5.88, [13] = 6.19, [18] = 6.37, [19] = 6.08 },
		Spear = { [6] = 6.06, [9] = 5.96, [15] = 6.06 },
	},
	PerTier = 0.03,
	Inside = 0.6,
	Outside = 0.15,
	DashFrom = 24,
	DashSpeed = 40,
	DashEase = 0.06,
	StepBackSeconds = 0.15,
	TurnSeconds = 0.08,
	AutoRotateAfter = 0.12,
	CountSlack = 0.85,
	TooFarToastEvery = 3,
}

-- Auto Pick (SWING_SPEC section 11): the server sends each auto tap first (GameEvent "AutoSwing") and lands it
-- GameConfig.Taps.AutoPickLead later. Your client shows it: standing in reach and facing your block (within FaceDot),
-- a real swing (never moving you: no dash, no turn), its sounds Db quieter; when you clicked within RideWindow seconds
-- (tapping by hand), it rides on your own next contact (an extra chip burst, a tick and its damage number), or on none within
-- RideWait the frost pick shows it; out of reach (or walking, or facing away), a small frost pick strikes your block's
-- face itself (FrostPick: Length studs, raised Back degrees, the strike Strike seconds, held Hold, fading over Fade;
-- the final blow's FinisherScale times as big).
SwingConfig.AutoPick = {
	Db = -3,
	RideWindow = 0.5,
	RideWait = 0.35,
	FaceDot = 0.6,
	FrostPick = { Length = 1.8, Back = 75, Strike = 0.1, Hold = 0.06, Fade = 0.25, Offset = 0.15, FinisherScale = 1.5,
		Handle = Color3.fromRGB(170, 220, 245), Head = Color3.fromRGB(215, 248, 255), Transparency = 0.15 },
}

-- Other players' swings (SWING_SPEC section 11): at their swing's Contact marker, Chips times your own burst at their
-- tool's tip (on their block, the tip within Reach studs of it: never a swing in the air), and the impact
-- (AudioConfig.Swing.Others). At most PerPlayer a second from one player and Total from everyone (SoundRules.OtherSwings);
-- of their fast chops every ChopEvery-th; none beyond EffectsConfig.Rules.OtherPlotDistance from your camera.
SwingConfig.Others = { Chips = 0.5, Reach = 1.5, PerPlayer = 4, Total = 12, ChopEvery = 2 }

-- Predicted HP (SWING_SPEC section 10): your block's bar and crack stages show each counted contact's damage at once,
-- before the server has it. A sent batch the server hasn't answered (TapSeq) within MaxAge seconds stops counting.
SwingConfig.Predict = { MaxAge = 2 }

-- BEGIN GENERATED POSES: python tools/swing_design/specs.py luau (don't edit by hand) --------------------
-- Each family's hold (every swing starts and ends exactly on it; PickSwing loops its right arm while the tool
-- is held) and the rest stance (the legs and pelvis at rest).
local HOLD = {
	Pick = {
		UpperTorso = { 0, 0, 0 },
		Head = { 0, 0, 0 },
		RightUpperArm = { 20, 0, 0 },
		RightLowerArm = { 70, 0, 0 },
		RightHand = { 20, 0, 0 },
		LeftUpperArm = { 10, 0, 8 },
		LeftLowerArm = { 30, 0, 0 },
	},
	Hammer = {
		UpperTorso = { 0, 0, 0 },
		Head = { 0, 0, 0 },
		RightUpperArm = { 15, 0, 5 },
		RightLowerArm = { 90, 0, 0 },
		RightHand = { 35, 0, 0 },
		LeftUpperArm = { 10, 0, 8 },
		LeftLowerArm = { 30, 0, 0 },
	},
	Axe = {
		UpperTorso = { 0, 0, 0 },
		Head = { 0, 0, 0 },
		RightUpperArm = { 5, 0, 12 },
		RightLowerArm = { 55, 0, 0 },
		RightHand = { -10, 0, 0 },
		LeftUpperArm = { 10, 0, 8 },
		LeftLowerArm = { 30, 0, 0 },
	},
	Sword = {
		UpperTorso = { 0, 0, 0 },
		Head = { 0, 0, 0 },
		RightUpperArm = { 15, 0, 15 },
		RightLowerArm = { 50, 0, 0 },
		RightHand = { 10, 0, 0 },
		LeftUpperArm = { 10, 0, 8 },
		LeftLowerArm = { 30, 0, 0 },
	},
	Spear = {
		UpperTorso = { 0, 0, 0 },
		Head = { 0, 0, 0 },
		RightUpperArm = { 25, 0, 8 },
		RightLowerArm = { 75, 0, 0 },
		RightHand = { 0, 0, 0 },
		LeftUpperArm = { 10, 0, 8 },
		LeftLowerArm = { 30, 0, 0 },
	},
}
local STANCE_REST = {
	LowerTorso = { 0, 0, 0, Move = { 0, -0.094, 0 } },
	LeftUpperLeg = { 18.2, -1.7, -9 },
	LeftLowerLeg = { -32.7, 0, 0 },
	LeftFoot = { 14.5, -1.2, 9.1 },
	RightUpperLeg = { 24.9, 2, 8 },
	RightLowerLeg = { -27, 0, 0 },
	RightFoot = { 2.1, 1.6, -8.1 },
}

-- Every variant: { Time, Ease (the stretch to the next keyframe: Out decelerates, In accelerates, InOut both),
-- Phase, Markers?, Poses }, authored on the family's default Phases; <Variant>Stance: the legs and pelvis, the
-- same times (played only while standing). <Family>FastLeft / <Family>FastRight: the fast chops (100 ms each,
-- upper body only; each ends on the other's first pose, its Ready).
local AUTHORED = {
	-- Pick (strike distance 3.8) --------------------------------------------------------------------------------------
	Overhead = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = HOLD.Pick },
		{ Time = 0.045, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 10, -8, 0 },
			Head = { -10.9, 0.1, 0 },
			RightUpperArm = { 168, 0, 8 },
			RightLowerArm = { 45, 0, 0 },
			RightHand = { 18, 0, 0 },
			LeftUpperArm = { 105, 0, 22 },
			LeftLowerArm = { 70, 0, 0 },
		} },
		{ Time = 0.075, Ease = "Out", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -5, 4, 0 },
			Head = { -2.7, -10.6, 0 },
			RightUpperArm = { 63, 10, -5.6 },
			RightLowerArm = { 2.2, 0, 0 },
			RightHand = { 0.9, 6.2, 9.5 },
			LeftUpperArm = { 42, 0, 18 },
			LeftLowerArm = { 35, 0, 0 },
		} },
		{ Time = 0.135, Ease = "InOut", Phase = "Rebound", Poses = {
			UpperTorso = { -4, 4, 0 },
			Head = { -2.7, -10.6, 0 },
			RightUpperArm = { 66.5, 10, -5.6 },
			RightLowerArm = { 4.7, 0, 0 },
			RightHand = { 3.9, 6.2, 9.5 },
			LeftUpperArm = { 42, 0, 18 },
			LeftLowerArm = { 35, 0, 0 },
		} },
		{ Time = 0.315, Ease = "Out", Phase = "End", Poses = HOLD.Pick },
	},
	OverheadStance = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = STANCE_REST },
		{ Time = 0.045, Ease = "In", Phase = "Top", Poses = {
			LowerTorso = { 0, -7, 0, Move = { 0, -0.094, 0 } },
			LeftUpperLeg = { 14.3, 0.2, -10 },
			LeftLowerLeg = { -31, 0, 0 },
			LeftFoot = { 16.7, 4.2, 10 },
			RightUpperLeg = { 23, 5.1, 5.7 },
			RightLowerLeg = { -14.6, 0, 0 },
			RightFoot = { -6.5, 4.4, -7.7 },
		} },
		{ Time = 0.075, Ease = "Out", Phase = "Contact", Poses = {
			LowerTorso = { 0, 0, 2, Move = { 0, -0.124, 0 } },
			LeftUpperLeg = { 21.2, -5, -10.5 },
			LeftLowerLeg = { -41.9, 0, 0 },
			LeftFoot = { 21, 0.7, 10 },
			RightUpperLeg = { 25, 2.2, 6.1 },
			RightLowerLeg = { -27.5, 0, 0 },
			RightFoot = { 3.6, 0.6, -8.8 },
		} },
		{ Time = 0.135, Ease = "InOut", Phase = "Rebound", Poses = {
			LowerTorso = { 0, 0, 1.5, Move = { 0, -0.119, 0 } },
			LeftUpperLeg = { 20.4, -4.5, -10.1 },
			LeftLowerLeg = { -39.7, 0, 0 },
			LeftFoot = { 19.7, 0.7, 9.9 },
			RightUpperLeg = { 24.9, 2.5, 6.5 },
			RightLowerLeg = { -27.3, 0, 0 },
			RightFoot = { 3.4, 0.6, -8.8 },
		} },
		{ Time = 0.315, Ease = "Out", Phase = "End", Poses = STANCE_REST },
	},
	FromLeft = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = HOLD.Pick },
		{ Time = 0.045, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 8, 10, 0 },
			Head = { -10.6, -15.1, 0 },
			RightUpperArm = { 160, -10, -14 },
			RightLowerArm = { 50, 0, 0 },
			RightHand = { 18, 0, 0 },
			LeftUpperArm = { 95, 0, 10 },
			LeftLowerArm = { 75, 0, 0 },
		} },
		{ Time = 0.075, Ease = "Out", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -5, -3, 0 },
			Head = { -3, -12.3, 0 },
			RightUpperArm = { 66.5, 2.4, -10.3 },
			RightLowerArm = { 1.7, 0, 0 },
			RightHand = { -3.4, 0.8, 8.1 },
			LeftUpperArm = { 38, 0, 16 },
			LeftLowerArm = { 35, 0, 0 },
		} },
		{ Time = 0.135, Ease = "InOut", Phase = "Rebound", Poses = {
			UpperTorso = { -4, -3, 0 },
			Head = { -3, -12.3, 0 },
			RightUpperArm = { 70, 2.4, -10.3 },
			RightLowerArm = { 4.2, 0, 0 },
			RightHand = { -0.4, 0.8, 8.1 },
			LeftUpperArm = { 38, 0, 16 },
			LeftLowerArm = { 35, 0, 0 },
		} },
		{ Time = 0.315, Ease = "Out", Phase = "End", Poses = HOLD.Pick },
	},
	FromLeftStance = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = STANCE_REST },
		{ Time = 0.045, Ease = "In", Phase = "Top", Poses = {
			LowerTorso = { 0, -7, 0, Move = { 0, -0.094, 0 } },
			LeftUpperLeg = { 14.3, 0.2, -10 },
			LeftLowerLeg = { -31, 0, 0 },
			LeftFoot = { 16.7, 4.2, 10 },
			RightUpperLeg = { 23, 5.1, 5.7 },
			RightLowerLeg = { -14.6, 0, 0 },
			RightFoot = { -6.5, 4.4, -7.7 },
		} },
		{ Time = 0.075, Ease = "Out", Phase = "Contact", Poses = {
			LowerTorso = { 0, 0, 2, Move = { 0, -0.124, 0 } },
			LeftUpperLeg = { 21.2, -5, -10.5 },
			LeftLowerLeg = { -41.9, 0, 0 },
			LeftFoot = { 21, 0.7, 10 },
			RightUpperLeg = { 25, 2.2, 6.1 },
			RightLowerLeg = { -27.5, 0, 0 },
			RightFoot = { 3.6, 0.6, -8.8 },
		} },
		{ Time = 0.135, Ease = "InOut", Phase = "Rebound", Poses = {
			LowerTorso = { 0, 0, 1.5, Move = { 0, -0.119, 0 } },
			LeftUpperLeg = { 20.4, -4.5, -10.1 },
			LeftLowerLeg = { -39.7, 0, 0 },
			LeftFoot = { 19.7, 0.7, 9.9 },
			RightUpperLeg = { 24.9, 2.5, 6.5 },
			RightLowerLeg = { -27.3, 0, 0 },
			RightFoot = { 3.4, 0.6, -8.8 },
		} },
		{ Time = 0.315, Ease = "Out", Phase = "End", Poses = STANCE_REST },
	},
	FromRight = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = HOLD.Pick },
		{ Time = 0.045, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 9, -16, 0 },
			Head = { -10.9, 9.6, 0 },
			RightUpperArm = { 158, 0, 30 },
			RightLowerArm = { 45, 0, 0 },
			RightHand = { 12, 0, 0 },
			LeftUpperArm = { 110, 0, 28 },
			LeftLowerArm = { 65, 0, 0 },
		} },
		{ Time = 0.075, Ease = "Out", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -5, 9, 0 },
			Head = { -2.4, -7, 0 },
			RightUpperArm = { 67.5, 18.1, -5.6 },
			RightLowerArm = { 1.8, 0, 0 },
			RightHand = { -4.8, 8.5, 11.9 },
			LeftUpperArm = { 44, 0, 20 },
			LeftLowerArm = { 32, 0, 0 },
		} },
		{ Time = 0.135, Ease = "InOut", Phase = "Rebound", Poses = {
			UpperTorso = { -4, 9, 0 },
			Head = { -2.4, -7, 0 },
			RightUpperArm = { 71, 18.1, -5.6 },
			RightLowerArm = { 4.3, 0, 0 },
			RightHand = { -1.8, 8.5, 11.9 },
			LeftUpperArm = { 44, 0, 20 },
			LeftLowerArm = { 32, 0, 0 },
		} },
		{ Time = 0.315, Ease = "Out", Phase = "End", Poses = HOLD.Pick },
	},
	FromRightStance = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = STANCE_REST },
		{ Time = 0.045, Ease = "In", Phase = "Top", Poses = {
			LowerTorso = { 0, -7, 0, Move = { 0, -0.094, 0 } },
			LeftUpperLeg = { 14.3, 0.2, -10 },
			LeftLowerLeg = { -31, 0, 0 },
			LeftFoot = { 16.7, 4.2, 10 },
			RightUpperLeg = { 23, 5.1, 5.7 },
			RightLowerLeg = { -14.6, 0, 0 },
			RightFoot = { -6.5, 4.4, -7.7 },
		} },
		{ Time = 0.075, Ease = "Out", Phase = "Contact", Poses = {
			LowerTorso = { 0, 0, 2, Move = { 0, -0.124, -0.12 } },
			LeftUpperLeg = { 17, -4.7, -10.7 },
			LeftLowerLeg = { -43.7, 0, 0 },
			LeftFoot = { 26.9, 1.3, 10 },
			RightUpperLeg = { 23.3, 2.5, 6.1 },
			RightLowerLeg = { -35.4, 0, 0 },
			RightFoot = { 13, 0.2, -9 },
		} },
		{ Time = 0.135, Ease = "InOut", Phase = "Rebound", Poses = {
			LowerTorso = { 0, 0, 1.5, Move = { 0, -0.119, -0.09 } },
			LeftUpperLeg = { 17.4, -4.3, -10.2 },
			LeftLowerLeg = { -41.4, 0, 0 },
			LeftFoot = { 24.3, 1.1, 9.9 },
			RightUpperLeg = { 23.8, 2.7, 6.5 },
			RightLowerLeg = { -33.7, 0, 0 },
			RightFoot = { 10.7, 0.2, -8.9 },
		} },
		{ Time = 0.315, Ease = "Out", Phase = "End", Poses = STANCE_REST },
	},
	PickFastLeft = {
		{ Time = 0, Ease = "Out", Phase = "Ready", Poses = {
			UpperTorso = { -0.192, 1.8, 0 },
			Head = { -8.6, -14.2, 0 },
			RightUpperArm = { 101.1, -0.989, -11.5 },
			RightLowerArm = { 19.6, 0, 0 },
			RightHand = { 4.5, 1.1, 5.4 },
			LeftUpperArm = { 59.1, 0, 13.8 },
			LeftLowerArm = { 49.8, 0, 0 },
		} },
		{ Time = 0.03, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 1.4, 3.4, 0 },
			Head = { -10.6, -15.1, 0 },
			RightUpperArm = { 112.6, -2.8, -12 },
			RightLowerArm = { 25.5, 0, 0 },
			RightHand = { 7.2, 0.912, 4.4 },
			LeftUpperArm = { 66.1, 0, 13 },
			LeftLowerArm = { 54.7, 0, 0 },
		} },
		{ Time = 0.055, Ease = "InOut", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -5, -3, 0 },
			Head = { -2.8, -11.5, 0 },
			RightUpperArm = { 66.5, 4.3, -10.1 },
			RightLowerArm = { 1.7, 0, 0 },
			RightHand = { -3.4, 1.8, 8.6 },
			LeftUpperArm = { 38, 0, 16 },
			LeftLowerArm = { 35, 0, 0 },
		} },
		{ Time = 0.1, Ease = "Out", Phase = "End", Poses = {
			UpperTorso = { 0.095, -0.098, 0 },
			Head = { -8.9, 5.7, 0 },
			RightUpperArm = { 100.9, 12.7, 7 },
			RightLowerArm = { 17.4, 0, 0 },
			RightHand = { 0.359, 5.6, 8.1 },
			LeftUpperArm = { 68, 0, 22.9 },
			LeftLowerArm = { 44, 0, 0 },
		} },
	},
	PickFastRight = {
		{ Time = 0, Ease = "Out", Phase = "Ready", Poses = {
			UpperTorso = { 0.095, -0.098, 0 },
			Head = { -8.9, 5.7, 0 },
			RightUpperArm = { 100.9, 12.7, 7 },
			RightLowerArm = { 17.4, 0, 0 },
			RightHand = { 0.359, 5.6, 8.1 },
			LeftUpperArm = { 68, 0, 22.9 },
			LeftLowerArm = { 44, 0, 0 },
		} },
		{ Time = 0.03, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 1.8, -3.1, 0 },
			Head = { -10.9, 9.6, 0 },
			RightUpperArm = { 111.8, 10.3, 11.4 },
			RightLowerArm = { 22.7, 0, 0 },
			RightHand = { 2.6, 4.5, 6.5 },
			LeftUpperArm = { 76, 0, 23.9 },
			LeftLowerArm = { 48, 0, 0 },
		} },
		{ Time = 0.055, Ease = "InOut", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -5, 9, 0 },
			Head = { -2.8, -6.1, 0 },
			RightUpperArm = { 68.3, 20, -6.1 },
			RightLowerArm = { 1.6, 0, 0 },
			RightHand = { -6.3, 8.8, 12.7 },
			LeftUpperArm = { 44, 0, 20 },
			LeftLowerArm = { 32, 0, 0 },
		} },
		{ Time = 0.1, Ease = "Out", Phase = "End", Poses = {
			UpperTorso = { -0.192, 1.8, 0 },
			Head = { -8.6, -14.2, 0 },
			RightUpperArm = { 101.1, -0.989, -11.5 },
			RightLowerArm = { 19.6, 0, 0 },
			RightHand = { 4.5, 1.1, 5.4 },
			LeftUpperArm = { 59.1, 0, 13.8 },
			LeftLowerArm = { 49.8, 0, 0 },
		} },
	},
	-- Hammer (strike distance 4.2) ------------------------------------------------------------------------------------
	Slam = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = HOLD.Hammer },
		{ Time = 0.035, Ease = "Out", Phase = "Top", Poses = {
			UpperTorso = { 12, -8, 0 },
			Head = { -11.1, 0.9, 0 },
			RightUpperArm = { 158, 0, 10 },
			RightLowerArm = { 42, 0, 0 },
			RightHand = { 12, 0, 0 },
			LeftUpperArm = { 115, 0, 25 },
			LeftLowerArm = { 60, 0, 0 },
		} },
		{ Time = 0.055, Ease = "In", Phase = "Hang", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 13, -8, 0 },
			Head = { -11.1, 0.9, 0 },
			RightUpperArm = { 161, 0, 10 },
			RightLowerArm = { 44, 0, 0 },
			RightHand = { 15, 0, 0 },
			LeftUpperArm = { 115, 0, 25 },
			LeftLowerArm = { 60, 0, 0 },
		} },
		{ Time = 0.09, Ease = "Out", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -7, 4, 0 },
			Head = { 0, -9.6, 0 },
			RightUpperArm = { 52, 6.7, -9.5 },
			RightLowerArm = { 0.7, 0, 0 },
			RightHand = { 4.2, 4.4, 14.9 },
			LeftUpperArm = { 45, 0, 20 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.16, Ease = "InOut", Phase = "Rebound", Poses = {
			UpperTorso = { -5.5, 4, 0 },
			Head = { 0, -9.6, 0 },
			RightUpperArm = { 56, 6.7, -9.5 },
			RightLowerArm = { 3.7, 0, 0 },
			RightHand = { 7.7, 4.4, 14.9 },
			LeftUpperArm = { 45, 0, 20 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.38, Ease = "Out", Phase = "End", Poses = HOLD.Hammer },
	},
	SlamStance = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = STANCE_REST },
		{ Time = 0.035, Ease = "Out", Phase = "Top", Poses = {
			LowerTorso = { 0, -8, 0, Move = { 0, -0.094, 0 } },
			LeftUpperLeg = { 13.9, 0.7, -10.1 },
			LeftLowerLeg = { -31.1, 0, 0 },
			LeftFoot = { 17.1, 4.7, 10 },
			RightUpperLeg = { 22.8, 5.5, 5.4 },
			RightLowerLeg = { -12.9, 0, 0 },
			RightFoot = { -7.9, 5, -7.6 },
		} },
		{ Time = 0.055, Ease = "In", Phase = "Hang", Poses = {
			LowerTorso = { 0, -8, 0, Move = { 0, -0.094, 0 } },
			LeftUpperLeg = { 13.9, 0.7, -10.1 },
			LeftLowerLeg = { -31.1, 0, 0 },
			LeftFoot = { 17.1, 4.7, 10 },
			RightUpperLeg = { 22.8, 5.5, 5.4 },
			RightLowerLeg = { -12.9, 0, 0 },
			RightFoot = { -7.9, 5, -7.6 },
		} },
		{ Time = 0.09, Ease = "Out", Phase = "Contact", Poses = {
			LowerTorso = { 0, 0, 2, Move = { 0, -0.134, 0 } },
			LeftUpperLeg = { 22, -5.2, -10.5 },
			LeftLowerLeg = { -44.1, 0, 0 },
			LeftFoot = { 22.3, 0.8, 10.1 },
			RightUpperLeg = { 26.3, 2.4, 6.1 },
			RightLowerLeg = { -30.6, 0, 0 },
			RightFoot = { 5.4, 0.6, -8.9 },
		} },
		{ Time = 0.16, Ease = "InOut", Phase = "Rebound", Poses = {
			LowerTorso = { 0, 0, 1.5, Move = { 0, -0.129, 0 } },
			LeftUpperLeg = { 21.3, -4.7, -10.1 },
			LeftLowerLeg = { -42, 0, 0 },
			LeftFoot = { 21.1, 0.7, 10 },
			RightUpperLeg = { 26.2, 2.7, 6.5 },
			RightLowerLeg = { -30.4, 0, 0 },
			RightFoot = { 5.3, 0.6, -8.9 },
		} },
		{ Time = 0.38, Ease = "Out", Phase = "End", Poses = STANCE_REST },
	},
	SlamRight = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = HOLD.Hammer },
		{ Time = 0.035, Ease = "Out", Phase = "Top", Poses = {
			UpperTorso = { 11, -18, 0 },
			Head = { -11.3, 11, 0 },
			RightUpperArm = { 152, 0, 34 },
			RightLowerArm = { 40, 0, 0 },
			RightHand = { 12, 0, 0 },
			LeftUpperArm = { 115, 0, 30 },
			LeftLowerArm = { 55, 0, 0 },
		} },
		{ Time = 0.055, Ease = "In", Phase = "Hang", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 12, -18, 0 },
			Head = { -11.3, 11, 0 },
			RightUpperArm = { 155, 0, 34 },
			RightLowerArm = { 42, 0, 0 },
			RightHand = { 15, 0, 0 },
			LeftUpperArm = { 115, 0, 30 },
			LeftLowerArm = { 55, 0, 0 },
		} },
		{ Time = 0.09, Ease = "Out", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -7, 10, 0 },
			Head = { 0.3, -7.2, 0 },
			RightUpperArm = { 54.1, 12.7, -5.1 },
			RightLowerArm = { 0.4, 0, 0 },
			RightHand = { 1.2, 6.8, 17.2 },
			LeftUpperArm = { 48, 0, 22 },
			LeftLowerArm = { 28, 0, 0 },
		} },
		{ Time = 0.16, Ease = "InOut", Phase = "Rebound", Poses = {
			UpperTorso = { -5.5, 10, 0 },
			Head = { 0.3, -7.2, 0 },
			RightUpperArm = { 58.1, 12.7, -5.1 },
			RightLowerArm = { 3.4, 0, 0 },
			RightHand = { 4.7, 6.8, 17.2 },
			LeftUpperArm = { 48, 0, 22 },
			LeftLowerArm = { 28, 0, 0 },
		} },
		{ Time = 0.38, Ease = "Out", Phase = "End", Poses = HOLD.Hammer },
	},
	SlamRightStance = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = STANCE_REST },
		{ Time = 0.035, Ease = "Out", Phase = "Top", Poses = {
			LowerTorso = { 0, -8, 0, Move = { 0, -0.094, 0 } },
			LeftUpperLeg = { 13.9, 0.7, -10.1 },
			LeftLowerLeg = { -31.1, 0, 0 },
			LeftFoot = { 17.1, 4.7, 10 },
			RightUpperLeg = { 22.8, 5.5, 5.4 },
			RightLowerLeg = { -12.9, 0, 0 },
			RightFoot = { -7.9, 5, -7.6 },
		} },
		{ Time = 0.055, Ease = "In", Phase = "Hang", Poses = {
			LowerTorso = { 0, -8, 0, Move = { 0, -0.094, 0 } },
			LeftUpperLeg = { 13.9, 0.7, -10.1 },
			LeftLowerLeg = { -31.1, 0, 0 },
			LeftFoot = { 17.1, 4.7, 10 },
			RightUpperLeg = { 22.8, 5.5, 5.4 },
			RightLowerLeg = { -12.9, 0, 0 },
			RightFoot = { -7.9, 5, -7.6 },
		} },
		{ Time = 0.09, Ease = "Out", Phase = "Contact", Poses = {
			LowerTorso = { 0, 0, 2, Move = { 0, -0.134, 0 } },
			LeftUpperLeg = { 22, -5.2, -10.5 },
			LeftLowerLeg = { -44.1, 0, 0 },
			LeftFoot = { 22.3, 0.8, 10.1 },
			RightUpperLeg = { 26.3, 2.4, 6.1 },
			RightLowerLeg = { -30.6, 0, 0 },
			RightFoot = { 5.4, 0.6, -8.9 },
		} },
		{ Time = 0.16, Ease = "InOut", Phase = "Rebound", Poses = {
			LowerTorso = { 0, 0, 1.5, Move = { 0, -0.129, 0 } },
			LeftUpperLeg = { 21.3, -4.7, -10.1 },
			LeftLowerLeg = { -42, 0, 0 },
			LeftFoot = { 21.1, 0.7, 10 },
			RightUpperLeg = { 26.2, 2.7, 6.5 },
			RightLowerLeg = { -30.4, 0, 0 },
			RightFoot = { 5.3, 0.6, -8.9 },
		} },
		{ Time = 0.38, Ease = "Out", Phase = "End", Poses = STANCE_REST },
	},
	HammerFastLeft = {
		{ Time = 0, Ease = "Out", Phase = "Ready", Poses = {
			UpperTorso = { -0.329, -0.213, 0 },
			Head = { -8.4, -1.5, 0 },
			RightUpperArm = { 89.2, 5.4, -2.1 },
			RightLowerArm = { 15.1, 0, 0 },
			RightHand = { 6.5, 3.3, 10.1 },
			LeftUpperArm = { 69.6, 0, 21.8 },
			LeftLowerArm = { 40.5, 0, 0 },
		} },
		{ Time = 0.03, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 1.9, -1.6, 0 },
			Head = { -11.1, 0.9, 0 },
			RightUpperArm = { 101.6, 4.4, 0.107 },
			RightLowerArm = { 20, 0, 0 },
			RightHand = { 7.5, 2.7, 8.2 },
			LeftUpperArm = { 77.8, 0, 22.3 },
			LeftLowerArm = { 44, 0, 0 },
		} },
		{ Time = 0.055, Ease = "InOut", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -7, 4, 0 },
			Head = { -0.2, -8.7, 0 },
			RightUpperArm = { 52, 8.3, -8.6 },
			RightLowerArm = { 0.6, 0, 0 },
			RightHand = { 3.6, 5.1, 15.5 },
			LeftUpperArm = { 45, 0, 20 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.1, Ease = "Out", Phase = "End", Poses = {
			UpperTorso = { -0.636, 0.1, 0 },
			Head = { -8.5, 6.6, 0 },
			RightUpperArm = { 88.8, 9.2, 9.1 },
			RightLowerArm = { 14.3, 0, 0 },
			RightHand = { 4.3, 4.8, 11.5 },
			LeftUpperArm = { 71.7, 0, 24.8 },
			LeftLowerArm = { 37.5, 0, 0 },
		} },
	},
	HammerFastRight = {
		{ Time = 0, Ease = "Out", Phase = "Ready", Poses = {
			UpperTorso = { -0.636, 0.1, 0 },
			Head = { -8.5, 6.6, 0 },
			RightUpperArm = { 88.8, 9.2, 9.1 },
			RightLowerArm = { 14.3, 0, 0 },
			RightHand = { 4.3, 4.8, 11.5 },
			LeftUpperArm = { 71.7, 0, 24.8 },
			LeftLowerArm = { 37.5, 0, 0 },
		} },
		{ Time = 0.03, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 1.5, -3.2, 0 },
			Head = { -11.3, 11, 0 },
			RightUpperArm = { 100.4, 7.6, 13.6 },
			RightLowerArm = { 19, 0, 0 },
			RightHand = { 5.7, 3.9, 9.4 },
			LeftUpperArm = { 79.6, 0, 25.8 },
			LeftLowerArm = { 40.7, 0, 0 },
		} },
		{ Time = 0.055, Ease = "InOut", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -7, 10, 0 },
			Head = { -0.2, -6.4, 0 },
			RightUpperArm = { 54.3, 14.3, -4.5 },
			RightLowerArm = { 0.3, 0, 0 },
			RightHand = { 0.1, 7.4, 17.8 },
			LeftUpperArm = { 48, 0, 22 },
			LeftLowerArm = { 28, 0, 0 },
		} },
		{ Time = 0.1, Ease = "Out", Phase = "End", Poses = {
			UpperTorso = { -0.329, -0.213, 0 },
			Head = { -8.4, -1.5, 0 },
			RightUpperArm = { 89.2, 5.4, -2.1 },
			RightLowerArm = { 15.1, 0, 0 },
			RightHand = { 6.5, 3.3, 10.1 },
			LeftUpperArm = { 69.6, 0, 21.8 },
			LeftLowerArm = { 40.5, 0, 0 },
		} },
	},
	-- Axe (strike distance 4) ---------------------------------------------------------------------------------------
	ChopLeft = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = HOLD.Axe },
		{ Time = 0.04, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 3, 22, 0 },
			Head = { -10, -22.4, 0 },
			RightUpperArm = { 140, -10, -20 },
			RightLowerArm = { 50, 0, 0 },
			RightHand = { 15, 0, 0 },
			LeftUpperArm = { 30, 0, -20 },
			LeftLowerArm = { 40, 0, 0 },
		} },
		{ Time = 0.07, Ease = "Out", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -4, -6, 0 },
			Head = { -5.1, -9.9, 0 },
			RightUpperArm = { 57.9, -3.5, -21.3 },
			RightLowerArm = { 0.4, 0, 0 },
			RightHand = { -4, -6.7, 3.1 },
			LeftUpperArm = { 30, 0, -5 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.13, Ease = "InOut", Phase = "Rebound", Poses = {
			UpperTorso = { -3, -4, 0 },
			Head = { -5.1, -9.9, 0 },
			RightUpperArm = { 60.9, -3.5, -23.3 },
			RightLowerArm = { 3.4, 0, 0 },
			RightHand = { -1, -6.7, 3.1 },
			LeftUpperArm = { 30, 0, -5 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.31, Ease = "Out", Phase = "End", Poses = HOLD.Axe },
	},
	ChopLeftStance = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = STANCE_REST },
		{ Time = 0.04, Ease = "In", Phase = "Top", Poses = {
			LowerTorso = { 0, 18, 0, Move = { 0, -0.094, 0 } },
			LeftUpperLeg = { 20.4, -10.2, -4.6 },
			LeftLowerLeg = { -18.3, 0, 0 },
			LeftFoot = { 0.7, -9.7, 8.6 },
			RightUpperLeg = { 18.9, -3.9, 12.9 },
			RightLowerLeg = { -32.6, 0, 0 },
			RightFoot = { 12.5, -9.6, -11.2 },
		} },
		{ Time = 0.07, Ease = "Out", Phase = "Contact", Poses = {
			LowerTorso = { 0, 0, 2, Move = { 0, -0.124, 0 } },
			LeftUpperLeg = { 21.2, -5, -10.5 },
			LeftLowerLeg = { -41.9, 0, 0 },
			LeftFoot = { 21, 0.7, 10 },
			RightUpperLeg = { 25, 2.2, 6.1 },
			RightLowerLeg = { -27.5, 0, 0 },
			RightFoot = { 3.6, 0.6, -8.8 },
		} },
		{ Time = 0.13, Ease = "InOut", Phase = "Rebound", Poses = {
			LowerTorso = { 0, -2, 1.5, Move = { 0, -0.119, 0 } },
			LeftUpperLeg = { 19.7, -3.7, -10.5 },
			LeftLowerLeg = { -40.2, 0, 0 },
			LeftFoot = { 20.6, 1.8, 10 },
			RightUpperLeg = { 25.2, 3.1, 5.9 },
			RightLowerLeg = { -25.6, 0, 0 },
			RightFoot = { 1.8, 1.7, -8.5 },
		} },
		{ Time = 0.31, Ease = "Out", Phase = "End", Poses = STANCE_REST },
	},
	ChopRight = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = HOLD.Axe },
		{ Time = 0.04, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 3, -22, 0 },
			Head = { -8.7, 11.6, 0 },
			RightUpperArm = { 128, 0, 42 },
			RightLowerArm = { 38, 0, 0 },
			RightHand = { 12, 0, 0 },
			LeftUpperArm = { 60, 0, 35 },
			LeftLowerArm = { 60, 0, 0 },
		} },
		{ Time = 0.07, Ease = "Out", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -4, 8, 0 },
			Head = { -4.7, -8.5, 0 },
			RightUpperArm = { 53.4, 21.5, 5.6 },
			RightLowerArm = { 0.3, 0, 0 },
			RightHand = { -4, 13.9, 24.3 },
			LeftUpperArm = { 40, 0, 15 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.13, Ease = "InOut", Phase = "Rebound", Poses = {
			UpperTorso = { -3, 6, 0 },
			Head = { -4.7, -8.5, 0 },
			RightUpperArm = { 56.4, 21.5, 7.6 },
			RightLowerArm = { 3.3, 0, 0 },
			RightHand = { -1, 13.9, 24.3 },
			LeftUpperArm = { 40, 0, 15 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.31, Ease = "Out", Phase = "End", Poses = HOLD.Axe },
	},
	ChopRightStance = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = STANCE_REST },
		{ Time = 0.04, Ease = "In", Phase = "Top", Poses = {
			LowerTorso = { 0, -18, 0, Move = { 0, -0.094, 0 } },
			LeftUpperLeg = { 9.6, 5.8, -11.2 },
			LeftLowerLeg = { -30.9, 0, 0 },
			LeftFoot = { 20.3, 10, 10.4 },
			RightUpperLeg = { 22.6, 9.2, 2 },
			RightLowerLeg = { -1.6, 0, 0 },
			RightFoot = { -20.4, 9.5, -4.5 },
		} },
		{ Time = 0.07, Ease = "Out", Phase = "Contact", Poses = {
			LowerTorso = { 0, 0, 2, Move = { 0, -0.124, -0.13 } },
			LeftUpperLeg = { 16.6, -4.6, -10.7 },
			LeftLowerLeg = { -43.8, 0, 0 },
			LeftFoot = { 27.3, 1.3, 10 },
			RightUpperLeg = { 23.1, 2.5, 6.1 },
			RightLowerLeg = { -35.9, 0, 0 },
			RightFoot = { 13.6, 0.1, -9 },
		} },
		{ Time = 0.13, Ease = "InOut", Phase = "Rebound", Poses = {
			LowerTorso = { 0, 2, 1.5, Move = { 0, -0.119, -0.1 } },
			LeftUpperLeg = { 17.9, -5.3, -9.8 },
			LeftLowerLeg = { -41.3, 0, 0 },
			LeftFoot = { 23.9, 0, 9.9 },
			RightUpperLeg = { 23.1, 2, 7.1 },
			RightLowerLeg = { -35.1, 0, 0 },
			RightFoot = { 12.7, -0.9, -9.2 },
		} },
		{ Time = 0.31, Ease = "Out", Phase = "End", Poses = STANCE_REST },
	},
	AxeFastLeft = {
		{ Time = 0, Ease = "Out", Phase = "Ready", Poses = {
			UpperTorso = { -1.1, 5.7, 0 },
			Head = { -8.8, -19.1, 0 },
			RightUpperArm = { 92.2, -5.1, -20.4 },
			RightLowerArm = { 21.2, 0, 0 },
			RightHand = { 4, -3.4, 2.2 },
			LeftUpperArm = { 30, 0, -11.3 },
			LeftLowerArm = { 34.2, 0, 0 },
		} },
		{ Time = 0.03, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { -0.106, 9.6, 0 },
			Head = { -10, -22.4, 0 },
			RightUpperArm = { 103.6, -6.3, -20.3 },
			RightLowerArm = { 28, 0, 0 },
			RightHand = { 6.7, -2.6, 1.6 },
			LeftUpperArm = { 30, 0, -13.3 },
			LeftLowerArm = { 35.6, 0, 0 },
		} },
		{ Time = 0.055, Ease = "InOut", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -4, -6, 0 },
			Head = { -5, -9.2, 0 },
			RightUpperArm = { 57.9, -1.6, -20.7 },
			RightLowerArm = { 0.5, 0, 0 },
			RightHand = { -3.8, -5.8, 3.7 },
			LeftUpperArm = { 30, 0, -5 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.1, Ease = "Out", Phase = "End", Poses = {
			UpperTorso = { -0.982, -4.9, 0 },
			Head = { -7.8, 6.8, 0 },
			RightUpperArm = { 85.8, 13.3, 21.4 },
			RightLowerArm = { 16.5, 0, 0 },
			RightHand = { 2.2, 8.1, 14.2 },
			LeftUpperArm = { 48.6, 0, 23.6 },
			LeftLowerArm = { 42.9, 0, 0 },
		} },
	},
	AxeFastRight = {
		{ Time = 0, Ease = "Out", Phase = "Ready", Poses = {
			UpperTorso = { -0.982, -4.9, 0 },
			Head = { -7.8, 6.8, 0 },
			RightUpperArm = { 85.8, 13.3, 21.4 },
			RightLowerArm = { 16.5, 0, 0 },
			RightHand = { 2.2, 8.1, 14.2 },
			LeftUpperArm = { 48.6, 0, 23.6 },
			LeftLowerArm = { 42.9, 0, 0 },
		} },
		{ Time = 0.03, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 0.024, -9.2, 0 },
			Head = { -8.7, 11.6, 0 },
			RightUpperArm = { 96.5, 9.9, 26.6 },
			RightLowerArm = { 21.9, 0, 0 },
			RightHand = { 4.7, 6.1, 10.6 },
			LeftUpperArm = { 51.5, 0, 26.5 },
			LeftLowerArm = { 47.2, 0, 0 },
		} },
		{ Time = 0.055, Ease = "InOut", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -4, 8, 0 },
			Head = { -5, -7.7, 0 },
			RightUpperArm = { 53.8, 23.3, 5.7 },
			RightLowerArm = { 0.2, 0, 0 },
			RightHand = { -5.2, 14.3, 24.9 },
			LeftUpperArm = { 40, 0, 15 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.1, Ease = "Out", Phase = "End", Poses = {
			UpperTorso = { -1.1, 5.7, 0 },
			Head = { -8.8, -19.1, 0 },
			RightUpperArm = { 92.2, -5.1, -20.4 },
			RightLowerArm = { 21.2, 0, 0 },
			RightHand = { 4, -3.4, 2.2 },
			LeftUpperArm = { 30, 0, -11.3 },
			LeftLowerArm = { 34.2, 0, 0 },
		} },
	},
	-- Sword (strike distance 4.8) -------------------------------------------------------------------------------------
	SlashRight = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = HOLD.Sword },
		{ Time = 0.03, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 2, -25, 0 },
			Head = { -8.6, 13.6, 0 },
			RightUpperArm = { 80, 0, 75 },
			RightLowerArm = { 30, 0, 0 },
			RightHand = { -30, 0, 0 },
			LeftUpperArm = { 40, 0, 30 },
			LeftLowerArm = { 50, 0, 0 },
		} },
		{ Time = 0.06, Ease = "Out", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -3, 10, 0 },
			Head = { -7.4, -9.7, 0 },
			RightUpperArm = { 108.1, 3, -21.4 },
			RightLowerArm = { 4.9, 0, 0 },
			RightHand = { -69.1, -24.4, 10 },
			LeftUpperArm = { 25, 0, -25 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.11, Ease = "InOut", Phase = "Rebound", Poses = {
			UpperTorso = { -3, 12, 0 },
			Head = { -7.4, -9.7, 0 },
			RightUpperArm = { 108.1, 3, -26.4 },
			RightLowerArm = { 22.9, 0, 0 },
			RightHand = { -69.1, -24.4, 8 },
			LeftUpperArm = { 25, 0, -25 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.27, Ease = "Out", Phase = "End", Poses = HOLD.Sword },
	},
	SlashRightStance = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = STANCE_REST },
		{ Time = 0.03, Ease = "In", Phase = "Top", Poses = {
			LowerTorso = { 0, -20, 0, Move = { 0, -0.094, 0 } },
			LeftUpperLeg = { 8.7, 6.9, -11.3 },
			LeftLowerLeg = { -30.6, 0, 0 },
			LeftFoot = { 20.7, 11, 10.5 },
			RightUpperLeg = { 23.3, 10, 1.2 },
			RightLowerLeg = { -1.4, 0, 0 },
			RightFoot = { -21.9, 10.2, -3.7 },
		} },
		{ Time = 0.06, Ease = "Out", Phase = "Contact", Poses = {
			LowerTorso = { 0, 0, 2, Move = { 0, -0.124, 0 } },
			LeftUpperLeg = { 21.2, -5, -10.5 },
			LeftLowerLeg = { -41.9, 0, 0 },
			LeftFoot = { 21, 0.7, 10 },
			RightUpperLeg = { 25, 2.2, 6.1 },
			RightLowerLeg = { -27.5, 0, 0 },
			RightFoot = { 3.6, 0.6, -8.8 },
		} },
		{ Time = 0.11, Ease = "InOut", Phase = "Rebound", Poses = {
			LowerTorso = { 0, 3, 1.5, Move = { 0, -0.119, 0 } },
			LeftUpperLeg = { 21.5, -5.8, -9.4 },
			LeftLowerLeg = { -39, 0, 0 },
			LeftFoot = { 18.2, -1.1, 9.8 },
			RightUpperLeg = { 24.4, 1.5, 7.5 },
			RightLowerLeg = { -29.4, 0, 0 },
			RightFoot = { 5.7, -1.1, -9.3 },
		} },
		{ Time = 0.27, Ease = "Out", Phase = "End", Poses = STANCE_REST },
	},
	SlashLeft = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = HOLD.Sword },
		{ Time = 0.03, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 2, 45, 0 },
			Head = { -13.7, -32.6, 0 },
			RightUpperArm = { 90, -25, -55 },
			RightLowerArm = { 45, 0, 0 },
			RightHand = { -18, 0, 0 },
			LeftUpperArm = { 20, 0, -35 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.06, Ease = "Out", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -3, -8, 0 },
			Head = { -7.3, -5.3, 0 },
			RightUpperArm = { 86.8, 0.5, -20.3 },
			RightLowerArm = { 0, 0, 0 },
			RightHand = { -32, -10.7, 12.4 },
			LeftUpperArm = { 20, 0, -30 },
			LeftLowerArm = { 25, 0, 0 },
		} },
		{ Time = 0.11, Ease = "InOut", Phase = "Rebound", Poses = {
			UpperTorso = { -3, -11, 0 },
			Head = { -7.3, -5.3, 0 },
			RightUpperArm = { 86.8, 0.5, -11.3 },
			RightLowerArm = { 0, 0, 0 },
			RightHand = { -32, -10.7, 15.4 },
			LeftUpperArm = { 20, 0, -30 },
			LeftLowerArm = { 25, 0, 0 },
		} },
		{ Time = 0.27, Ease = "Out", Phase = "End", Poses = HOLD.Sword },
	},
	SlashLeftStance = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = STANCE_REST },
		{ Time = 0.03, Ease = "In", Phase = "Top", Poses = {
			LowerTorso = { 0, 30, 0, Move = { 0, -0.094, 0 } },
			LeftUpperLeg = { 19.2, -15, -2 },
			LeftLowerLeg = { -1.5, 0, 0 },
			LeftFoot = { -14.8, -15.6, 6.8 },
			RightUpperLeg = { 14.1, -9.7, 15 },
			RightLowerLeg = { -33.8, 0, 0 },
			RightFoot = { 16.9, -16, -12.7 },
		} },
		{ Time = 0.06, Ease = "Out", Phase = "Contact", Poses = {
			LowerTorso = { 0, 0, 2, Move = { 0, -0.124, -0.13 } },
			LeftUpperLeg = { 16.6, -4.6, -10.7 },
			LeftLowerLeg = { -43.8, 0, 0 },
			LeftFoot = { 27.3, 1.3, 10 },
			RightUpperLeg = { 23.1, 2.5, 6.1 },
			RightLowerLeg = { -35.9, 0, 0 },
			RightFoot = { 13.6, 0.1, -9 },
		} },
		{ Time = 0.11, Ease = "InOut", Phase = "Rebound", Poses = {
			LowerTorso = { 0, -3, 1.5, Move = { 0, -0.119, -0.1 } },
			LeftUpperLeg = { 15.8, -2.9, -10.7 },
			LeftLowerLeg = { -41.7, 0, 0 },
			LeftFoot = { 25.9, 2.7, 9.9 },
			RightUpperLeg = { 24.4, 3.8, 5.7 },
			RightLowerLeg = { -32.7, 0, 0 },
			RightFoot = { 9.5, 1.9, -8.6 },
		} },
		{ Time = 0.27, Ease = "Out", Phase = "End", Poses = STANCE_REST },
	},
	SlashOverhead = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = HOLD.Sword },
		{ Time = 0.03, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 3, -8, 0 },
			Head = { -6.4, 0.6, 0 },
			RightUpperArm = { 148.5, 11, 9 },
			RightLowerArm = { 20.8, 0, 0 },
			RightHand = { 54.6, -8.9, 17.2 },
			LeftUpperArm = { 60, 0, 25 },
			LeftLowerArm = { 50, 0, 0 },
		} },
		{ Time = 0.06, Ease = "Out", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -4, 4, 0 },
			Head = { -3.5, -10.4, 0 },
			RightUpperArm = { 96.3, 90, -0.2 },
			RightLowerArm = { 1.7, 0, 0 },
			RightHand = { -46.5, -0.1, -1.4 },
			LeftUpperArm = { 30, 0, 10 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.11, Ease = "InOut", Phase = "Rebound", Poses = {
			UpperTorso = { -3, 4, 0 },
			Head = { -3.5, -10.4, 0 },
			RightUpperArm = { 100.3, 90, -0.2 },
			RightLowerArm = { 1.7, 0, 0 },
			RightHand = { -42.5, -0.1, -1.4 },
			LeftUpperArm = { 30, 0, 10 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.27, Ease = "Out", Phase = "End", Poses = HOLD.Sword },
	},
	SlashOverheadStance = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = STANCE_REST },
		{ Time = 0.03, Ease = "In", Phase = "Top", Poses = {
			LowerTorso = { 0, -6, 0, Move = { 0, -0.094, 0 } },
			LeftUpperLeg = { 14.7, -0.3, -9.8 },
			LeftLowerLeg = { -30.8, 0, 0 },
			LeftFoot = { 16.3, 3.6, 9.9 },
			RightUpperLeg = { 23.2, 4.8, 6 },
			RightLowerLeg = { -16.2, 0, 0 },
			RightFoot = { -5.2, 3.9, -7.9 },
		} },
		{ Time = 0.06, Ease = "Out", Phase = "Contact", Poses = {
			LowerTorso = { 0, 0, 2, Move = { 0, -0.124, -0.1 } },
			LeftUpperLeg = { 17.7, -4.7, -10.6 },
			LeftLowerLeg = { -43.6, 0, 0 },
			LeftFoot = { 26, 1.2, 10 },
			RightUpperLeg = { 23.7, 2.5, 6.1 },
			RightLowerLeg = { -34.4, 0, 0 },
			RightFoot = { 11.6, 0.2, -9 },
		} },
		{ Time = 0.11, Ease = "InOut", Phase = "Rebound", Poses = {
			LowerTorso = { 0, 0, 1.5, Move = { 0, -0.119, -0.075 } },
			LeftUpperLeg = { 18, -4.4, -10.2 },
			LeftLowerLeg = { -41.2, 0, 0 },
			LeftFoot = { 23.6, 1, 9.9 },
			RightUpperLeg = { 24.1, 2.7, 6.5 },
			RightLowerLeg = { -32.8, 0, 0 },
			RightFoot = { 9.6, 0.3, -8.9 },
		} },
		{ Time = 0.27, Ease = "Out", Phase = "End", Poses = STANCE_REST },
	},
	SwordFastLeft = {
		{ Time = 0, Ease = "Out", Phase = "Ready", Poses = {
			UpperTorso = { 0.234, 26.3, 0 },
			Head = { -12.1, -25.6, 0 },
			RightUpperArm = { 89, -15.5, -43 },
			RightLowerArm = { 29.1, 0, 0 },
			RightHand = { -23.1, -3.6, 4.4 },
			LeftUpperArm = { 20, 0, -33.2 },
			LeftLowerArm = { 28.2, 0, 0 },
		} },
		{ Time = 0.03, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 1.3, 37.7, 0 },
			Head = { -13.7, -32.6, 0 },
			RightUpperArm = { 89.6, -21.3, -50.3 },
			RightLowerArm = { 38.8, 0, 0 },
			RightHand = { -20, -1.4, 1.7 },
			LeftUpperArm = { 20, 0, -34.3 },
			LeftLowerArm = { 29.3, 0, 0 },
		} },
		{ Time = 0.055, Ease = "InOut", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -3, -8, 0 },
			Head = { -7.3, -4.7, 0 },
			RightUpperArm = { 87.3, 1.8, -20.9 },
			RightLowerArm = { 0, 0, 0 },
			RightHand = { -32.4, -10.1, 12.5 },
			LeftUpperArm = { 20, 0, -30 },
			LeftLowerArm = { 25, 0, 0 },
		} },
		{ Time = 0.1, Ease = "Out", Phase = "End", Poses = {
			UpperTorso = { -0.38, -8.3, 0 },
			Head = { -8.4, 8, 0 },
			RightUpperArm = { 93, 2.1, 28 },
			RightLowerArm = { 18, 0, 0 },
			RightHand = { -48, -12.2, 5.4 },
			LeftUpperArm = { 32.9, 0, 3.8 },
			LeftLowerArm = { 40.5, 0, 0 },
		} },
	},
	SwordFastRight = {
		{ Time = 0, Ease = "Out", Phase = "Ready", Poses = {
			UpperTorso = { -0.38, -8.3, 0 },
			Head = { -8.4, 8, 0 },
			RightUpperArm = { 93, 2.1, 28 },
			RightLowerArm = { 18, 0, 0 },
			RightHand = { -48, -12.2, 5.4 },
			LeftUpperArm = { 32.9, 0, 3.8 },
			LeftLowerArm = { 40.5, 0, 0 },
		} },
		{ Time = 0.03, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 0.493, -14.5, 0 },
			Head = { -8.6, 13.6, 0 },
			RightUpperArm = { 88.3, 1.4, 45.3 },
			RightLowerArm = { 22.4, 0, 0 },
			RightHand = { -41.4, -7.7, 3.4 },
			LeftUpperArm = { 35.5, 0, 13.4 },
			LeftLowerArm = { 44, 0, 0 },
		} },
		{ Time = 0.055, Ease = "InOut", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -3, 10, 0 },
			Head = { -7.7, -9, 0 },
			RightUpperArm = { 107.4, 4.5, -23.7 },
			RightLowerArm = { 4.8, 0, 0 },
			RightHand = { -67.9, -25.6, 11.3 },
			LeftUpperArm = { 25, 0, -25 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.1, Ease = "Out", Phase = "End", Poses = {
			UpperTorso = { 0.234, 26.3, 0 },
			Head = { -12.1, -25.6, 0 },
			RightUpperArm = { 89, -15.5, -43 },
			RightLowerArm = { 29.1, 0, 0 },
			RightHand = { -23.1, -3.6, 4.4 },
			LeftUpperArm = { 20, 0, -33.2 },
			LeftLowerArm = { 28.2, 0, 0 },
		} },
	},
	-- Spear (strike distance 6.1) -------------------------------------------------------------------------------------
	Thrust = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = HOLD.Spear },
		{ Time = 0.04, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 6, -30, 0 },
			Head = { -9.5, 13.4, 0 },
			RightUpperArm = { -50, 30, 5 },
			RightLowerArm = { 130, 0, 0 },
			RightHand = { 0, 0, -10 },
			LeftUpperArm = { 40, 0, 20 },
			LeftLowerArm = { 45, 0, 0 },
		} },
		{ Time = 0.065, Ease = "Out", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -7, 10, 0 },
			Head = { -1.2, -13.4, 0 },
			RightUpperArm = { 101.3, 5.9, 9.5 },
			RightLowerArm = { 4.7, 0, 0 },
			RightHand = { -15.4, 2.7, -7.9 },
			LeftUpperArm = { 30, 0, 15 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.125, Ease = "InOut", Phase = "Rebound", Poses = {
			UpperTorso = { -5, 10, 0 },
			Head = { -1.2, -13.4, 0 },
			RightUpperArm = { 99.3, 5.9, 9.5 },
			RightLowerArm = { 16.7, 0, 0 },
			RightHand = { -15.4, 2.7, -7.9 },
			LeftUpperArm = { 30, 0, 15 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.295, Ease = "Out", Phase = "End", Poses = HOLD.Spear },
	},
	ThrustStance = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = STANCE_REST },
		{ Time = 0.04, Ease = "In", Phase = "Top", Poses = {
			LowerTorso = { 0, -14, 0, Move = { 0, -0.094, 0 } },
			LeftUpperLeg = { 11.4, 3.7, -10.9 },
			LeftLowerLeg = { -31.2, 0, 0 },
			LeftFoot = { 19.2, 7.9, 10.3 },
			RightUpperLeg = { 21.4, 7.6, 3.6 },
			RightLowerLeg = { -2.7, 0, 0 },
			RightFoot = { -17.1, 7.8, -6.1 },
		} },
		{ Time = 0.065, Ease = "Out", Phase = "Contact", Poses = {
			LowerTorso = { 0, 0, 2, Move = { 0, -0.124, 0 } },
			LeftUpperLeg = { 21.2, -5, -10.5 },
			LeftLowerLeg = { -41.9, 0, 0 },
			LeftFoot = { 21, 0.7, 10 },
			RightUpperLeg = { 25, 2.2, 6.1 },
			RightLowerLeg = { -27.5, 0, 0 },
			RightFoot = { 3.6, 0.6, -8.8 },
		} },
		{ Time = 0.125, Ease = "InOut", Phase = "Rebound", Poses = {
			LowerTorso = { 0, 0, 1.5, Move = { 0, -0.119, 0 } },
			LeftUpperLeg = { 20.4, -4.5, -10.1 },
			LeftLowerLeg = { -39.7, 0, 0 },
			LeftFoot = { 19.7, 0.7, 9.9 },
			RightUpperLeg = { 24.9, 2.5, 6.5 },
			RightLowerLeg = { -27.3, 0, 0 },
			RightFoot = { 3.4, 0.6, -8.8 },
		} },
		{ Time = 0.295, Ease = "Out", Phase = "End", Poses = STANCE_REST },
	},
	ThrustLow = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = HOLD.Spear },
		{ Time = 0.04, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 5, -28, 0 },
			Head = { -12.6, 11.8, 0 },
			RightUpperArm = { -45, 25, 0 },
			RightLowerArm = { 125, 0, 0 },
			RightHand = { -10, 0, -15 },
			LeftUpperArm = { 35, 0, 20 },
			LeftLowerArm = { 45, 0, 0 },
		} },
		{ Time = 0.065, Ease = "Out", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -6, 10, 0 },
			Head = { -7, -12.9, 0 },
			RightUpperArm = { 92.6, 8.4, 5.4 },
			RightLowerArm = { 4.3, 0, 0 },
			RightHand = { -14.8, 1.4, -2.9 },
			LeftUpperArm = { 30, 0, 15 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.125, Ease = "InOut", Phase = "Rebound", Poses = {
			UpperTorso = { -4, 10, 0 },
			Head = { -7, -12.9, 0 },
			RightUpperArm = { 90.6, 8.4, 5.4 },
			RightLowerArm = { 16.3, 0, 0 },
			RightHand = { -14.8, 1.4, -2.9 },
			LeftUpperArm = { 30, 0, 15 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.295, Ease = "Out", Phase = "End", Poses = HOLD.Spear },
	},
	ThrustLowStance = {
		{ Time = 0, Ease = "Out", Phase = "Hold", Poses = STANCE_REST },
		{ Time = 0.04, Ease = "In", Phase = "Top", Poses = {
			LowerTorso = { 0, -14, 0, Move = { 0, -0.094, 0 } },
			LeftUpperLeg = { 11.4, 3.7, -10.9 },
			LeftLowerLeg = { -31.2, 0, 0 },
			LeftFoot = { 19.2, 7.9, 10.3 },
			RightUpperLeg = { 21.4, 7.6, 3.6 },
			RightLowerLeg = { -2.7, 0, 0 },
			RightFoot = { -17.1, 7.8, -6.1 },
		} },
		{ Time = 0.065, Ease = "Out", Phase = "Contact", Poses = {
			LowerTorso = { 0, 0, 2, Move = { 0, -0.129, 0 } },
			LeftUpperLeg = { 21.6, -5.1, -10.5 },
			LeftLowerLeg = { -43, 0, 0 },
			LeftFoot = { 21.7, 0.8, 10 },
			RightUpperLeg = { 25.7, 2.3, 6.1 },
			RightLowerLeg = { -29.1, 0, 0 },
			RightFoot = { 4.5, 0.6, -8.9 },
		} },
		{ Time = 0.125, Ease = "InOut", Phase = "Rebound", Poses = {
			LowerTorso = { 0, 0, 1.5, Move = { 0, -0.124, 0 } },
			LeftUpperLeg = { 20.9, -4.6, -10.1 },
			LeftLowerLeg = { -40.9, 0, 0 },
			LeftFoot = { 20.4, 0.7, 10 },
			RightUpperLeg = { 25.6, 2.6, 6.5 },
			RightLowerLeg = { -28.9, 0, 0 },
			RightFoot = { 4.4, 0.6, -8.9 },
		} },
		{ Time = 0.295, Ease = "Out", Phase = "End", Poses = STANCE_REST },
	},
	SpearFastLeft = {
		{ Time = 0, Ease = "Out", Phase = "Ready", Poses = {
			UpperTorso = { 0.312, -12.5, 0 },
			Head = { -7.4, 6.8, 0 },
			RightUpperArm = { 16.3, 19.8, 6.6 },
			RightLowerArm = { 75.2, 0, 0 },
			RightHand = { -6.9, 1.2, -8.9 },
			LeftUpperArm = { 35.6, 0, 17.8 },
			LeftLowerArm = { 38.4, 0, 0 },
		} },
		{ Time = 0.03, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 2.8, -20, 0 },
			Head = { -9.5, 13.4, 0 },
			RightUpperArm = { -12.1, 24.1, 5.9 },
			RightLowerArm = { 98.7, 0, 0 },
			RightHand = { -3.9, 0.675, -9.4 },
			LeftUpperArm = { 37.5, 0, 18.8 },
			LeftLowerArm = { 41.2, 0, 0 },
		} },
		{ Time = 0.055, Ease = "InOut", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -7, 10, 0 },
			Head = { -1.2, -12.9, 0 },
			RightUpperArm = { 101.6, 6.6, 8.6 },
			RightLowerArm = { 4.7, 0, 0 },
			RightHand = { -15.8, 2.7, -7.6 },
			LeftUpperArm = { 30, 0, 15 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.1, Ease = "Out", Phase = "End", Poses = {
			UpperTorso = { 0.188, -11.4, 0 },
			Head = { -11.2, 5.7, 0 },
			RightUpperArm = { 15.3, 18, 2 },
			RightLowerArm = { 72.2, 0, 0 },
			RightHand = { -12.2, 0.613, -9.5 },
			LeftUpperArm = { 32.8, 0, 17.8 },
			LeftLowerArm = { 38.4, 0, 0 },
		} },
	},
	SpearFastRight = {
		{ Time = 0, Ease = "Out", Phase = "Ready", Poses = {
			UpperTorso = { 0.188, -11.4, 0 },
			Head = { -11.2, 5.7, 0 },
			RightUpperArm = { 15.3, 18, 2 },
			RightLowerArm = { 72.2, 0, 0 },
			RightHand = { -12.2, 0.613, -9.5 },
			LeftUpperArm = { 32.8, 0, 17.8 },
			LeftLowerArm = { 38.4, 0, 0 },
		} },
		{ Time = 0.03, Ease = "In", Phase = "Top", Markers = { "StrikeStart" }, Poses = {
			UpperTorso = { 2.2, -18.5, 0 },
			Head = { -12.6, 11.8, 0 },
			RightUpperArm = { -10.6, 21, 1.1 },
			RightLowerArm = { 94.8, 0, 0 },
			RightHand = { -11.3, 0.35, -11.9 },
			LeftUpperArm = { 33.8, 0, 18.8 },
			LeftLowerArm = { 41.2, 0, 0 },
		} },
		{ Time = 0.055, Ease = "InOut", Phase = "Contact", Markers = { "Contact" }, Poses = {
			UpperTorso = { -6, 10, 0 },
			Head = { -7, -12.7, 0 },
			RightUpperArm = { 92.8, 9, 4.6 },
			RightLowerArm = { 4.3, 0, 0 },
			RightHand = { -15.1, 1.4, -2.5 },
			LeftUpperArm = { 30, 0, 15 },
			LeftLowerArm = { 30, 0, 0 },
		} },
		{ Time = 0.1, Ease = "Out", Phase = "End", Poses = {
			UpperTorso = { 0.312, -12.5, 0 },
			Head = { -7.4, 6.8, 0 },
			RightUpperArm = { 16.3, 19.8, 6.6 },
			RightLowerArm = { 75.2, 0, 0 },
			RightHand = { -6.9, 1.2, -8.9 },
			LeftUpperArm = { 35.6, 0, 17.8 },
			LeftLowerArm = { 38.4, 0, 0 },
		} },
	},
}
-- END GENERATED POSES

-- The Heavy pose set (SWING_SPEC section 8): every variant's "<Variant>Heavy" and "<Variant>HeavyStance", on the same
-- timeline as the variant, the wind-up's turn from the contact pose Arc times as big (the same contact, so the tool still
-- lands on the ice; the torso kept inside its Bend) and the stance's turn and drop Hip times as big. A tool of weight w
-- plays the variant at weight 1 - w and its Heavy set at w (blended: SwingConfig.Swing); slower, longer stops and
-- stronger effects come from the weight curve (SwingConfig.Weight, SwingRules.Curve). FromTier: the review tools' heavy
-- strips start there (nothing in the game reads it).
SwingConfig.Weights = {
	Heavy = { Arc = 1.08, Hip = 1.5, FromTier = 14 },
}

-- The finisher (SWING_SPEC section 10): the swing whose contact is predicted to break the block (TapFeedback.FinalNext)
-- plays its family's "<Family>Finisher" in place of the next variant, even in fast chop. It is the family's Variants
-- one (Variants) with a bigger wind-up (the turn from the contact pose Arc times as big, per family, the torso kept inside the
-- family's Bend), a Hang seconds hold at the top and its contact Later seconds after the family's (the pick: 110 ms at
-- tier 1), the stance Hip times as deep; slower by the tier like every swing. At contact: the hit-stop HitStop +
-- HitStopPerWeight x w (no other tier growth), the camera nudge Nudge times the swing's, the camera's field of view
-- punched Fov.Degrees narrower over Fov.Seconds (off with reduced effects), the finisher's whoosh and impact
-- (AudioConfig.Swing.Finisher), and the block's crack burst (IceBlockLook.CrackBurst). ConfirmSeconds (plus the ping):
-- how long the burst waits for the server's rescue before it closes back (IceBlocks).
SwingConfig.Finisher = {
	Variants = { Pick = "Overhead", Hammer = "Slam", Axe = "ChopLeft", Sword = "SlashRight", Spear = "Thrust" },
	-- (the spear's wind-up is a draw-back: past x1.15 its butt end reaches the chest; the sword's overhead slash put the
	-- hilt into the head at x1.2 and more, so its finisher is the SlashRight sweep: tools/swing_design/specs.py built)
	Arc = { Pick = 1.4, Hammer = 1.4, Axe = 1.4, Sword = 1.4, Spear = 1.15 },
	Hang = 0.025,
	Later = 0.035,
	Hip = 1.5,
	HitStop = 0.11,
	HitStopPerWeight = 0.05,
	Nudge = 2.5,
	Fov = { Degrees = 4, Seconds = 0.15 },
	ConfirmSeconds = 0.5,
}

-- Poses k times as far from `base` (each part's angles and Move; parts missing from base count from 0).
local function scaledPoses(poses, base, k: number)
	if k == 1 then
		return poses
	end
	local out = {}
	for part, entry in poses do
		local from = base[part] or { 0, 0, 0 }
		local scaled = { from[1] + (entry[1] - from[1]) * k, from[2] + (entry[2] - from[2]) * k, from[3] + (entry[3] - from[3]) * k }
		if entry.Move then
			local fromMove = from.Move or { 0, 0, 0 }
			scaled.Move = { fromMove[1] + (entry.Move[1] - fromMove[1]) * k, fromMove[2] + (entry.Move[2] - fromMove[2]) * k,
				fromMove[3] + (entry.Move[3] - fromMove[3]) * k }
		end
		out[part] = scaled
	end
	return out
end

-- The torso kept inside the family's bend: back (+X) at most Bend.Back, forward (-X) at most Bend.Forward.
local function withinBend(poses, bend)
	local torso = poses.UpperTorso
	if not torso or (torso[1] <= bend.Back and torso[1] >= -bend.Forward) then
		return poses
	end
	local out = table.clone(poses)
	out.UpperTorso = { math.clamp(torso[1], -bend.Forward, bend.Back), torso[2], torso[3] }
	return out
end

local function frameOf(frames, phase: string)
	for _, frame in frames do
		if frame.Phase == phase then
			return frame
		end
	end
	return nil
end

-- A frame list with new poses for the wind-up's keyframes (Top, Hang): reshape(frame) -> poses.
local function reshaped(frames, reshape)
	local out = {}
	for _, frame in frames do
		local copy = table.clone(frame)
		if frame.Phase == "Top" or frame.Phase == "Hang" then
			copy.Poses = reshape(frame)
		end
		table.insert(out, copy)
	end
	return out
end

-- Each family's phase boundaries: { 0, the top, the hang's end (the strike starts), contact, rebound's end, end }.
local function boundaries(phases)
	local hang = phases.Hang or 0
	local contact = phases.WindUp + phases.Strike
	return { 0, phases.WindUp - hang, phases.WindUp, contact, contact + phases.Rebound, contact + phases.Rebound + phases.Return }
end
local FAST_AUTHORED_AT = { 0, 0.03, 0.055, 0.1 } -- (the fast chops' keyframes as authored: tools/swing_design/fam.py FAST_T)
local AUTHORED_AT = {} -- (as the poses were authored, before any tuning)
for name, family in SwingConfig.Families do
	AUTHORED_AT[name] = boundaries(family.Phases)
end

-- A keyframe time moved from one set of phase boundaries to another: linearly within each phase.
local function retimeTime(t: number, from, to): number
	for i = 2, #from do
		if t <= from[i] + 1e-9 or i == #from then
			local span = from[i] - from[i - 1]
			local share = if span > 1e-9 then (t - from[i - 1]) / span else 1
			return to[i - 1] + (to[i] - to[i - 1]) * share
		end
	end
	return t
end
local function retime(frames, from, to)
	local same = true
	for i = 1, #from do
		if math.abs(from[i] - to[i]) > 1e-9 then
			same = false
		end
	end
	if same then
		return frames
	end
	local out = {}
	for _, frame in frames do
		local copy = table.clone(frame)
		copy.Time = retimeTime(frame.Time, from, to)
		table.insert(out, copy)
	end
	return out
end

-- Works out every swing from the tunable numbers: each family's times from its Phases (and its runtime Timing), its
-- variants' and stances' poses (Body) retimed to them, its hold loop, its Heavy pose set and its fast chops. Run at
-- load (after SwingTuning) and by the Swing Lab after each change.
function SwingConfig.Rebuild()
	local R15 = {}
	local w = SwingConfig.Weights.Heavy
	for familyName, family in SwingConfig.Families do
		local phases = family.Phases
		local at = boundaries(phases)
		family.WindUpEnd, family.ImpactAt, family.Length = at[3], at[4], at[6]
		-- the runtime timeline at tier 1 (SwingRules.Timing): the hit-stop holds the contact before the rebound
		local contact = at[4]
		local rebound = contact + family.HitStop + phases.Rebound
		family.Timing = { WindUp = phases.WindUp, Hang = phases.Hang or 0, Contact = contact, HitStop = family.HitStop,
			Rebound = rebound, Length = rebound + phases.Return }
		-- the hold: the right arm, looped while the tool is held
		local hold = HOLD[familyName]
		family.Hold = familyName .. "Hold"
		local arm = { RightUpperArm = hold.RightUpperArm, RightLowerArm = hold.RightLowerArm, RightHand = hold.RightHand }
		R15[family.Hold] = { { Time = 0, Ease = "Out", Phase = "Hold", Poses = arm }, { Time = 1, Ease = "Out", Phase = "Hold", Poses = arm } }
		family.Heavy = nil
		local heavy = { Variants = {}, Weight = "Heavy", WindUpEnd = family.WindUpEnd, ImpactAt = family.ImpactAt, Length = family.Length }
		for _, variant in family.Variants do
			local authored = AUTHORED[variant]
			local contactPoses = frameOf(authored, "Contact").Poses
			local swing = reshaped(authored, function(frame)
				return withinBend(scaledPoses(frame.Poses, contactPoses, family.Body.Arc), family.Bend)
			end)
			local stance = AUTHORED[variant .. "Stance"]
			if family.Body.Hip ~= 1 then
				local scaled = {}
				for _, frame in stance do
					local copy = table.clone(frame)
					copy.Poses = scaledPoses(frame.Poses, STANCE_REST, family.Body.Hip)
					table.insert(scaled, copy)
				end
				stance = scaled
			end
			R15[variant] = retime(swing, AUTHORED_AT[familyName], at)
			R15[variant .. "Stance"] = retime(stance, AUTHORED_AT[familyName], at)
			-- the Heavy set (blended in by the tier's weight): the same timeline, a bigger wind-up and hips
			local light = R15[variant]
			local lightContact = frameOf(light, "Contact").Poses
			R15[variant .. "Heavy"] = reshaped(light, function(frame)
				return withinBend(scaledPoses(frame.Poses, lightContact, w.Arc), family.Bend)
			end)
			local heavyStance = {}
			for _, frame in R15[variant .. "Stance"] do
				local copy = table.clone(frame)
				copy.Poses = scaledPoses(frame.Poses, STANCE_REST, w.Hip)
				table.insert(heavyStance, copy)
			end
			R15[variant .. "HeavyStance"] = heavyStance
			table.insert(heavy.Variants, variant .. "Heavy")
		end
		family.Heavy = heavy
		-- the finisher (SwingConfig.Finisher): the light variant's frames on a later timeline, a bigger wind-up held at
		-- its top for Hang (the strike's start moves to the hang's end), the stance deeper
		local finish = SwingConfig.Finisher
		local finishOf = finish.Variants[familyName] or family.Variants[1]
		local later = finish.Later
		local finishAt = { 0, at[3] + later - finish.Hang, at[3] + later, at[4] + later, at[5] + later, at[6] + later }
		local light = R15[finishOf]
		local lightContact = frameOf(light, "Contact").Poses
		local function moved(frame)
			local copy = table.clone(frame)
			copy.Time = retimeTime(frame.Time, at, finishAt)
			return copy
		end
		local finisher = {}
		local hasHang = frameOf(light, "Hang") ~= nil
		for _, frame in light do
			local copy = moved(frame)
			if frame.Phase == "Top" or frame.Phase == "Hang" then
				copy.Poses = withinBend(scaledPoses(frame.Poses, lightContact, finish.Arc[familyName] or 1), family.Bend)
			end
			if frame.Phase == "Top" and not hasHang then
				-- (no hang of its own: the top is held, a copy at the hang's end carries the strike's start)
				copy.Markers, copy.Ease = nil, "Out"
				table.insert(finisher, copy)
				local hang = table.clone(copy)
				hang.Time, hang.Phase, hang.Ease, hang.Markers = finishAt[3], "Hang", frame.Ease, frame.Markers
				table.insert(finisher, hang)
			else
				table.insert(finisher, copy)
			end
		end
		local finisherStance = {}
		for _, frame in R15[finishOf .. "Stance"] do
			local copy = moved(frame)
			copy.Poses = scaledPoses(frame.Poses, STANCE_REST, finish.Hip)
			table.insert(finisherStance, copy)
			if frame.Phase == "Top" and not hasHang then
				local hang = table.clone(copy)
				hang.Time, hang.Phase = finishAt[3], "Hang"
				table.insert(finisherStance, hang)
			end
		end
		family.Finisher = { Name = familyName .. "Finisher", Stance = familyName .. "FinisherStance", Variant = finishOf,
			WindUpEnd = finishAt[3], ImpactAt = finishAt[4], Length = finishAt[6] }
		R15[family.Finisher.Name] = finisher
		R15[family.Finisher.Stance] = finisherStance
		-- the fast chops (Rhythm.Fast): authored at 30 ms / 55 ms / 100 ms, retimed to the tunable times
		local fast = SwingConfig.Rhythm.Fast
		local chopAt = { 0, fast.WindUp, fast.WindUp + fast.Strike, fast.Length }
		family.Fast = { Left = familyName .. "FastLeft", Right = familyName .. "FastRight",
			WindUpEnd = chopAt[2], ImpactAt = chopAt[3], Length = chopAt[4] }
		for _, side in { "Left", "Right" } do
			local name = family.Fast[side]
			R15[name] = retime(AUTHORED[name], FAST_AUTHORED_AT, chopAt)
		end
		family.Weight = "Light"
	end
	SwingConfig.R15 = R15
	SwingConfig.Holds = HOLD
	SwingConfig.StanceRest = STANCE_REST
end

-- The stance that goes with a variant (its legs and pelvis), and whether an animation loops (a hold).
function SwingConfig.StanceOf(variant: string): string
	return variant .. "Stance"
end
function SwingConfig.IsHold(name: string): boolean
	return string.sub(name, -4) == "Hold"
end

-- The Pose tree an Animation needs (each part under its joint's Part0), R15.
SwingConfig.R15Parents = {
	LowerTorso = "HumanoidRootPart",
	UpperTorso = "LowerTorso",
	Head = "UpperTorso",
	RightUpperArm = "UpperTorso",
	RightLowerArm = "RightUpperArm",
	RightHand = "RightLowerArm",
	LeftUpperArm = "UpperTorso",
	LeftLowerArm = "LeftUpperArm",
	LeftHand = "LeftLowerArm",
	RightUpperLeg = "LowerTorso",
	RightLowerLeg = "RightUpperLeg",
	RightFoot = "RightLowerLeg",
	LeftUpperLeg = "LowerTorso",
	LeftLowerLeg = "LeftUpperLeg",
	LeftFoot = "LeftLowerLeg",
}

SwingConfig.AnimationIds = {
	-- the OLD poses (uploaded by 2026-12-03, group 921449746): SwingTuning.AnimationIds replaces them at load with the
	-- swings' uploads, and AnimationIds.Old keeps them as the fallback
	R15 = {
		Overhead = 106668462275845, FromLeft = 110464574897720, FromRight = 111143080137346,
		Slam = 112147726668578, SlamRight = 82847729121210,
		ChopLeft = 80435661491688, ChopRight = 98358725240018,
		SlashRight = 88181411707133, SlashLeft = 119961855935717, SlashOverhead = 125195537816817,
		Thrust = 76853346354718, ThrustLow = 73611655188843,
		-- the heavy swings (tiers 14-18, SwingConfig.Weights.Heavy)
		OverheadHeavy = 137757208601765, FromLeftHeavy = 135264788331861, FromRightHeavy = 136339775105288,
		SlamHeavy = 71062875584512, SlamRightHeavy = 73342963324894,
		ChopLeftHeavy = 122855098719747, ChopRightHeavy = 123696771368202,
		SlashRightHeavy = 130658263772823, SlashLeftHeavy = 107713744184930,
		SlashOverheadHeavy = 73633798246627, ThrustHeavy = 94581749513310,
		ThrustLowHeavy = 133898367206247,
		-- (the holds, stances, fast chops and finishers: only in SwingTuning.AnimationIds)
	},
}


-- A family's swing (UpgradeConfig.Tools[tier].Family), the Pick for an unknown one.
function SwingConfig.Family(name: string?)
	return SwingConfig.Families[name or "Pick"] or SwingConfig.Families.Pick
end

-- The swing a tool of this family and tier plays: the family's own, and how much of its Heavy pose set blends in (the
-- tier's weight w, 0 at tier 1 to 1 at tier 18; the exclusive tools' tiers 19-20 the Heavy set alone).
function SwingConfig.Swing(name: string?, tier: number?)
	local family = SwingConfig.Family(name)
	local w = math.max(0, ((tier or 1) - 1) / (SwingConfig.WeightTier - 1))
	return family, math.min(w, 1)
end

-- The length of the animation `name` (its last keyframe).
function SwingConfig.LengthOf(name: string): number
	local frames = SwingConfig.R15[name]
	return if frames then frames[#frames].Time else 0
end

-- A CFrame for one pose entry ({ X, Y, Z, Move = { X, Y, Z }? } in degrees and studs).
function SwingConfig.PoseCFrame(entry): CFrame
	local move = entry.Move or { 0, 0, 0 }
	return CFrame.new(move[1], move[2], move[3]) * CFrame.Angles(math.rad(entry[1]), math.rad(entry[2]), math.rad(entry[3]))
end

-- The family's next variant after `previous` (they take turns in order; never the same one twice running).
function SwingConfig.NextVariant(family, previous: string?): string
	local variants = family.Variants
	local index = previous and table.find(variants, previous) or 0
	return variants[(index % #variants) + 1]
end


-- The Swing Lab (SwingLab.client, Studio only: SWING_SPEC section 12) tunes these numbers live; its Save goes through
-- tools/swing_lab_save.py into SwingTuning.Values ({ [Path] = value }), applied here at load. Each entry: Path (into
-- SwingConfig, dots between keys; "%s" is the family's name for a per-family number), Group and Label (the Lab's
-- slider), Min, Max, Step, Unit ("s" shows as ms; "x" a factor; "studs"; "" a plain number), Poses (the change moves
-- the poses: the Lab rebuilds the animations it plays).
local TUNABLES = {
	{ Path = "Families.%s.Phases.WindUp", Group = "Timing", Label = "wind-up", Min = 0.015, Max = 0.15, Step = 0.005, Unit = "s", Poses = true },
	{ Path = "Families.Hammer.Phases.Hang", Group = "Timing", Label = "hang at the top", Min = 0.005, Max = 0.05, Step = 0.005, Unit = "s", Poses = true, Family = "Hammer" },
	{ Path = "Families.%s.Phases.Strike", Group = "Timing", Label = "strike", Min = 0.015, Max = 0.08, Step = 0.005, Unit = "s", Poses = true },
	{ Path = "Families.%s.Phases.Rebound", Group = "Timing", Label = "rebound", Min = 0.02, Max = 0.12, Step = 0.005, Unit = "s", Poses = true },
	{ Path = "Families.%s.Phases.Return", Group = "Timing", Label = "return to the hold", Min = 0.1, Max = 0.4, Step = 0.01, Unit = "s", Poses = true },
	{ Path = "FadeIn", Group = "Timing", Label = "blend in", Min = 0.02, Max = 0.1, Step = 0.005, Unit = "s" },
	{ Path = "Families.%s.Body.Arc", Group = "Body", Label = "arc size", Min = 0.6, Max = 1.4, Step = 0.02, Unit = "x", Poses = true },
	{ Path = "Families.%s.Body.Hip", Group = "Body", Label = "hips (standing)", Min = 0, Max = 1.6, Step = 0.05, Unit = "x", Poses = true },
	{ Path = "Families.%s.Nudge.Strength", Group = "Hit", Label = "camera nudge", Min = 0, Max = 1, Step = 0.01, Unit = "studs" },
	{ Path = "Families.%s.Nudge.Seconds", Group = "Hit", Label = "nudge time", Min = 0.03, Max = 0.3, Step = 0.01, Unit = "s" },
	{ Path = "Families.%s.Nudge.Roll", Group = "Hit", Label = "roll kick (degrees)", Min = 0, Max = 3, Step = 0.1, Unit = "" },
	{ Path = "Families.%s.HitStop", Group = "Hit", Label = "hit-stop", Min = 0, Max = 0.12, Step = 0.005, Unit = "s" },
	{ Path = "HitStop.ChipBoost", Group = "Hit", Label = "chips' launch after the stop", Min = 1, Max = 1.6, Step = 0.05, Unit = "x" },
	{ Path = "Families.%s.Impact.Chips", Group = "Hit", Label = "chip count", Min = 0.5, Max = 3, Step = 0.05, Unit = "x" },
	{ Path = "Families.%s.Impact.ChipSize", Group = "Hit", Label = "chip size", Min = 0.5, Max = 2, Step = 0.05, Unit = "x" },
	{ Path = "Families.%s.Impact.Sparks", Group = "Hit", Label = "sparks", Min = 0.5, Max = 3, Step = 0.05, Unit = "x" },
	{ Path = "Trail.Lifetime", Group = "Trail", Label = "lifetime", Min = 0.02, Max = 0.3, Step = 0.01, Unit = "s" },
	{ Path = "Trail.Transparency.1", Group = "Trail", Label = "start transparency", Min = 0, Max = 1, Step = 0.05, Unit = "" },
	{ Path = "Trail.WidthScale.1", Group = "Trail", Label = "width", Min = 0.5, Max = 2, Step = 0.05, Unit = "x" },
	{ Path = "Weight.Smear.Transparency", Group = "Trail", Label = "smear: start transparency (tier 1)", Min = 0, Max = 1, Step = 0.05, Unit = "" },
	{ Path = "Weight.Smear.TransparencyDrop", Group = "Trail", Label = "smear: less see-through by tier 18", Min = 0, Max = 0.8, Step = 0.05, Unit = "" },
	{ Path = "Weight.Smear.Lifetime", Group = "Trail", Label = "smear: lifetime (tier 1)", Min = 0.02, Max = 0.2, Step = 0.01, Unit = "s" },
	{ Path = "Weight.Smear.LifetimeGrowth", Group = "Trail", Label = "smear: longer by tier 18", Min = 0, Max = 0.2, Step = 0.01, Unit = "s" },
	{ Path = "Smear.AfterContact", Group = "Trail", Label = "smear: on after the contact", Min = 0, Max = 0.1, Step = 0.005, Unit = "s" },
	{ Path = "Smear.Base", Group = "Trail", Label = "smear: inner edge (x the tip's height)", Min = 0.2, Max = 0.95, Step = 0.05, Unit = "x" },
	{ Path = "Weight.Playback", Group = "Weight", Label = "slower by tier 18 (x 1 + this)", Min = 0, Max = 1, Step = 0.05, Unit = "x" },
	{ Path = "Weight.HitStop", Group = "Weight", Label = "longer hit-stop by tier 18", Min = 0, Max = 1.5, Step = 0.05, Unit = "x" },
	{ Path = "Weight.Nudge", Group = "Weight", Label = "stronger nudge by tier 18", Min = 0, Max = 3, Step = 0.1, Unit = "x" },
	{ Path = "Weight.ChipCount", Group = "Weight", Label = "more chips by tier 18", Min = 0, Max = 2, Step = 0.05, Unit = "x" },
	{ Path = "Weight.ChipSize", Group = "Weight", Label = "bigger chips by tier 18", Min = 0, Max = 1, Step = 0.05, Unit = "x" },
	{ Path = "Weights.Heavy.Arc", Group = "Weight", Label = "heavy set: arc size", Min = 1, Max = 1.4, Step = 0.01, Unit = "x", Poses = true },
	{ Path = "Weights.Heavy.Hip", Group = "Weight", Label = "heavy set: hips", Min = 1, Max = 2, Step = 0.05, Unit = "x", Poses = true },
	{ Path = "Finisher.Arc.%s", Group = "Finisher", Label = "wind-up's arc", Min = 1, Max = 1.6, Step = 0.02, Unit = "x", Poses = true },
	{ Path = "Finisher.Hang", Group = "Finisher", Label = "hang at the top", Min = 0, Max = 0.08, Step = 0.005, Unit = "s", Poses = true },
	{ Path = "Finisher.Later", Group = "Finisher", Label = "contact later by", Min = 0, Max = 0.1, Step = 0.005, Unit = "s", Poses = true },
	{ Path = "Finisher.Hip", Group = "Finisher", Label = "hips", Min = 1, Max = 2, Step = 0.05, Unit = "x", Poses = true },
	{ Path = "Finisher.HitStop", Group = "Finisher", Label = "hit-stop (tier 1)", Min = 0.03, Max = 0.2, Step = 0.005, Unit = "s" },
	{ Path = "Finisher.HitStopPerWeight", Group = "Finisher", Label = "longer hit-stop by tier 18", Min = 0, Max = 0.1, Step = 0.005, Unit = "s" },
	{ Path = "Finisher.Nudge", Group = "Finisher", Label = "camera nudge", Min = 1, Max = 4, Step = 0.1, Unit = "x" },
	{ Path = "Finisher.Fov.Degrees", Group = "Finisher", Label = "FOV punch (degrees)", Min = 0, Max = 10, Step = 0.5, Unit = "" },
	{ Path = "Finisher.Fov.Seconds", Group = "Finisher", Label = "FOV punch time", Min = 0.05, Max = 0.4, Step = 0.01, Unit = "s" },
	{ Path = "Rhythm.BufferSize", Group = "Rhythm", Label = "click buffer", Min = 0, Max = 3, Step = 1, Unit = "" },
	{ Path = "Rhythm.BufferMaxAge", Group = "Rhythm", Label = "buffer age", Min = 0.1, Max = 0.6, Step = 0.01, Unit = "s" },
	{ Path = "Rhythm.CancelAfter", Group = "Rhythm", Label = "cancel window after the stop", Min = 0, Max = 0.1, Step = 0.005, Unit = "s" },
	{ Path = "Rhythm.FollowBlend", Group = "Rhythm", Label = "blend into the next swing", Min = 0.02, Max = 0.12, Step = 0.005, Unit = "s" },
	{ Path = "Rhythm.RateSmoothing", Group = "Rhythm", Label = "rate smoothing (per click)", Min = 0.1, Max = 1, Step = 0.05, Unit = "" },
	{ Path = "Rhythm.HurryFrom", Group = "Rhythm", Label = "quicker swings from (taps/s)", Min = 1, Max = 6, Step = 0.25, Unit = "" },
	{ Path = "Rhythm.MaxSpeed", Group = "Rhythm", Label = "quickest single swing", Min = 1, Max = 2.5, Step = 0.05, Unit = "x" },
	{ Path = "Rhythm.Fast.EnterRate", Group = "Rhythm", Label = "fast chops from (taps/s)", Min = 3, Max = 10, Step = 0.25, Unit = "" },
	{ Path = "Rhythm.Fast.LeaveRate", Group = "Rhythm", Label = "back to swings below (taps/s)", Min = 2, Max = 8, Step = 0.25, Unit = "" },
	{ Path = "Rhythm.Fast.WindUp", Group = "Rhythm", Label = "chop: wind-up", Min = 0.01, Max = 0.06, Step = 0.005, Unit = "s", Poses = true },
	{ Path = "Rhythm.Fast.Strike", Group = "Rhythm", Label = "chop: strike", Min = 0.01, Max = 0.05, Step = 0.005, Unit = "s", Poses = true },
	{ Path = "Rhythm.Fast.Length", Group = "Rhythm", Label = "chop: length", Min = 0.07, Max = 0.16, Step = 0.005, Unit = "s", Poses = true },
	{ Path = "Rhythm.Fast.HitStop", Group = "Rhythm", Label = "chop: hit-stop", Min = 0, Max = 0.04, Step = 0.005, Unit = "s" },
	{ Path = "Rhythm.Fast.AccentStop", Group = "Rhythm", Label = "chop: accent's hit-stop", Min = 0, Max = 0.06, Step = 0.005, Unit = "s" },
	{ Path = "Rhythm.Fast.AccentDb", Group = "Rhythm", Label = "chop: accent's volume (dB)", Min = 0, Max = 6, Step = 0.5, Unit = "" },
	{ Path = "Rhythm.Fast.TierSlow", Group = "Rhythm", Label = "chop: slower by tier 18", Min = 0, Max = 0.5, Step = 0.05, Unit = "x" },
	{ Path = "Rhythm.Fast.ReturnSeconds", Group = "Rhythm", Label = "after the last chop: back to the hold", Min = 0.1, Max = 0.4, Step = 0.01, Unit = "s" },
	-- the Rhythm Streak (section 14): the Lab also sends these to the server (Studio), so its damage matches
	{ Path = "Streak.HitsPerStep", Group = "Streak", Label = "strikes per note", Min = 2, Max = 8, Step = 1, Unit = "", Server = true },
	{ Path = "Streak.BreakGap", Group = "Streak", Label = "breaks after a gap of", Min = 0.3, Max = 1.5, Step = 0.05, Unit = "s", Server = true },
	{ Path = "Streak.BonusPerStep", Group = "Streak", Label = "damage bonus per note", Min = 0, Max = 0.1, Step = 0.0025, Unit = "x", Server = true },
	{ Path = "Streak.Crescendo", Group = "Streak", Label = "the Crescendo's damage", Min = 1, Max = 6, Step = 0.25, Unit = "x", Server = true },
	{ Path = "Streak.BigEvery", Group = "Streak", Label = "a big Crescendo every", Min = 2, Max = 8, Step = 1, Unit = "" },
	{ Path = "Streak.BaseNote", Group = "Streak", Label = "the scale's base note (semitones)", Min = -12, Max = 12, Step = 1, Unit = "" },
	{ Path = "Streak.Strum", Group = "Streak", Label = "the chord's strum", Min = 0, Max = 0.06, Step = 0.002, Unit = "s" },
	{ Path = "Streak.Volume", Group = "Streak", Label = "chord and fizzle volume (dB)", Min = -20, Max = 6, Step = 0.5, Unit = "" },
	-- Juice (SwingConfig.Juice): the effects while you tap
	{ Path = "Juice.Grow", Group = "Juice", Label = "bigger and more at the top note (x 1 + this)", Min = 0, Max = 3, Step = 0.05, Unit = "x" },
	{ Path = "Juice.Sprites", Group = "Juice", Label = "sparkles on screen at most", Min = 8, Max = 96, Step = 1, Unit = "" },
	{ Path = "Juice.Phone.Sprites", Group = "Juice", Label = "on a phone: sparkles at most", Min = 8, Max = 96, Step = 1, Unit = "" },
	{ Path = "Juice.Phone.Shards", Group = "Juice", Label = "on a phone: shards and puffs x", Min = 0, Max = 1, Step = 0.05, Unit = "x" },
	{ Path = "Juice.Phone.Stars", Group = "Juice", Label = "on a phone: stars at most", Min = 0, Max = 12, Step = 1, Unit = "" },
	{ Path = "Juice.Phone.Pops", Group = "Juice", Label = "on a phone: crystal pops at most", Min = 0, Max = 6, Step = 1, Unit = "" },
	{ Path = "Juice.Phone.TrailSpacing", Group = "Juice", Label = "on a phone: trail sparkle spacing", Min = 4, Max = 80, Step = 1, Unit = "px" },
	{ Path = "Juice.Ripple.White", Group = "Juice: ripple", Label = "sparkles towards white", Min = 0, Max = 1, Step = 0.05, Unit = "" },
	{ Path = "Juice.Rainbow.Step", Group = "Juice: rainbow", Label = "colours on a hit (slow)", Min = 0, Max = 3, Step = 0.05, Unit = "" },
	{ Path = "Juice.Rainbow.FastStep", Group = "Juice: rainbow", Label = "colours on a hit (fast)", Min = 0, Max = 3, Step = 0.05, Unit = "" },
	{ Path = "Juice.Rainbow.SlowRate", Group = "Juice: rainbow", Label = "slow up to", Min = 0, Max = 12, Step = 0.5, Unit = "/s" },
	{ Path = "Juice.Rainbow.FastRate", Group = "Juice: rainbow", Label = "fast from", Min = 1, Max = 15, Step = 0.5, Unit = "/s" },
	{ Path = "Juice.Rainbow.Drift", Group = "Juice: rainbow", Label = "drift as it floats up", Min = 0, Max = 3, Step = 0.05, Unit = "" },
	{ Path = "Juice.Rainbow.Shimmer", Group = "Juice: rainbow", Label = "Crescendo shimmer speed", Min = 0, Max = 5, Step = 0.1, Unit = "/s" },
	{ Path = "Juice.Rainbow.GoldOutline", Group = "Juice: rainbow", Label = "Crescendo gold outline", Min = 0, Max = 8, Step = 0.5, Unit = "px" },
	{ Path = "Juice.Rainbow.HueWait", Group = "Juice: rainbow", Label = "click's hue waits", Min = 0.1, Max = 2, Step = 0.05, Unit = "s" },
	{ Path = "Juice.Stars.Count", Group = "Juice: stars", Label = "stars a click", Min = 0, Max = 12, Step = 1, Unit = "" },
	{ Path = "Juice.Stars.Extra", Group = "Juice: stars", Label = "more at the top note", Min = 0, Max = 6, Step = 1, Unit = "" },
	{ Path = "Juice.Stars.Size", Group = "Juice: stars", Label = "size", Min = 4, Max = 40, Step = 1, Unit = "px" },
	{ Path = "Juice.Stars.Reach", Group = "Juice: stars", Label = "reach", Min = 10, Max = 160, Step = 1, Unit = "px" },
	{ Path = "Juice.Stars.Seconds", Group = "Juice: stars", Label = "seconds", Min = 0.1, Max = 1.5, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Stars.Snowflakes", Group = "Juice: stars", Label = "share of snowflakes", Min = 0, Max = 1, Step = 0.05, Unit = "" },
	{ Path = "Juice.Trail.Rate", Group = "Juice: trail", Label = "from taps a second", Min = 1, Max = 12, Step = 0.5, Unit = "/s" },
	{ Path = "Juice.Trail.Linger", Group = "Juice: trail", Label = "lingers after", Min = 0, Max = 2, Step = 0.05, Unit = "s" },
	{ Path = "Juice.Trail.Spacing", Group = "Juice: trail", Label = "a sparkle every", Min = 4, Max = 80, Step = 1, Unit = "px" },
	{ Path = "Juice.Trail.PerFrame", Group = "Juice: trail", Label = "at most a frame", Min = 1, Max = 10, Step = 1, Unit = "" },
	{ Path = "Juice.Trail.Idle", Group = "Juice: trail", Label = "sparkles a second when still", Min = 0, Max = 30, Step = 1, Unit = "/s" },
	{ Path = "Juice.Trail.Size", Group = "Juice: trail", Label = "size", Min = 4, Max = 40, Step = 1, Unit = "px" },
	{ Path = "Juice.Trail.Seconds", Group = "Juice: trail", Label = "fades in", Min = 0.05, Max = 1, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Trail.Hue", Group = "Juice: trail", Label = "colours every 100 px", Min = 0, Max = 6, Step = 0.1, Unit = "" },
	{ Path = "Juice.Pops.Count", Group = "Juice: crystal pops", Label = "crystals a click at most", Min = 0, Max = 6, Step = 1, Unit = "" },
	{ Path = "Juice.Pops.Size", Group = "Juice: crystal pops", Label = "size", Min = 4, Max = 40, Step = 1, Unit = "px" },
	{ Path = "Juice.Pops.Up", Group = "Juice: crystal pops", Label = "up speed", Min = 0, Max = 800, Step = 10, Unit = "px/s" },
	{ Path = "Juice.Pops.Side", Group = "Juice: crystal pops", Label = "sideways speed", Min = 0, Max = 400, Step = 10, Unit = "px/s" },
	{ Path = "Juice.Pops.Gravity", Group = "Juice: crystal pops", Label = "gravity", Min = 100, Max = 4000, Step = 50, Unit = "px/s2" },
	{ Path = "Juice.Pops.Floor", Group = "Juice: crystal pops", Label = "bounce floor below the click", Min = 0, Max = 120, Step = 1, Unit = "px" },
	{ Path = "Juice.Pops.Bounce", Group = "Juice: crystal pops", Label = "speed kept in the bounce", Min = 0, Max = 0.95, Step = 0.05, Unit = "" },
	{ Path = "Juice.Pops.Seconds", Group = "Juice: crystal pops", Label = "seconds", Min = 0.1, Max = 2, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Counter.From", Group = "Juice: hit counter", Label = "shown from hits", Min = 1, Max = 32, Step = 1, Unit = "" },
	{ Path = "Juice.Counter.Full", Group = "Juice: hit counter", Label = "full rainbow at hits", Min = 2, Max = 200, Step = 1, Unit = "" },
	{ Path = "Juice.Counter.HueStep", Group = "Juice: hit counter", Label = "colours on a hit", Min = 0, Max = 2, Step = 0.05, Unit = "" },
	{ Path = "Juice.Counter.Text", Group = "Juice: hit counter", Label = "text size", Min = 12, Max = 60, Step = 1, Unit = "px" },
	{ Path = "Juice.Counter.Pop", Group = "Juice: hit counter", Label = "pop on a hit", Min = 1, Max = 2, Step = 0.05, Unit = "x" },
	{ Path = "Juice.Counter.PopSeconds", Group = "Juice: hit counter", Label = "pop seconds", Min = 0.05, Max = 0.6, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Counter.Gap", Group = "Juice: hit counter", Label = "gap to the meter", Min = 0, Max = 40, Step = 1, Unit = "px" },
	{ Path = "Juice.Fall.TiltMin", Group = "Juice: falling numbers", Label = "tilt at least", Min = 0, Max = 45, Step = 1, Unit = "deg" },
	{ Path = "Juice.Fall.TiltMax", Group = "Juice: falling numbers", Label = "tilt at most", Min = 0, Max = 45, Step = 1, Unit = "deg" },
	{ Path = "Juice.Fall.Kick", Group = "Juice: falling numbers", Label = "kick up", Min = 0, Max = 1200, Step = 10, Unit = "px/s" },
	{ Path = "Juice.Fall.Drift", Group = "Juice: falling numbers", Label = "sideways drift up to", Min = 0, Max = 600, Step = 10, Unit = "px/s" },
	{ Path = "Juice.Fall.Gravity", Group = "Juice: falling numbers", Label = "gravity", Min = 100, Max = 6000, Step = 50, Unit = "px/s2" },
	{ Path = "Juice.Fall.Spin", Group = "Juice: falling numbers", Label = "spin up to", Min = 0, Max = 360, Step = 5, Unit = "deg/s" },
	{ Path = "Juice.Fall.Seconds", Group = "Juice: falling numbers", Label = "fall time at most", Min = 0.3, Max = 4, Step = 0.05, Unit = "s" },
	{ Path = "Juice.Fall.FadeFrom", Group = "Juice: falling numbers", Label = "fades from (share of the time)", Min = 0, Max = 0.95, Step = 0.05, Unit = "" },
	{ Path = "Juice.Fall.Max", Group = "Juice: falling numbers", Label = "on screen at most", Min = 1, Max = 16, Step = 1, Unit = "" },
	{ Path = "Juice.Phone.Numbers", Group = "Juice: falling numbers", Label = "on a phone: at most", Min = 1, Max = 16, Step = 1, Unit = "" },
	{ Path = "Juice.Fall.FadeSeconds", Group = "Juice: falling numbers", Label = "over the cap: fade in", Min = 0.02, Max = 0.5, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Fall.Crescendo.Size", Group = "Juice: falling numbers", Label = "Crescendo: bigger by", Min = 1, Max = 2, Step = 0.05, Unit = "x" },
	{ Path = "Juice.Fall.Crescendo.Hang", Group = "Juice: falling numbers", Label = "Crescendo: hangs", Min = 0, Max = 1.5, Step = 0.05, Unit = "s" },
	{ Path = "Juice.Fall.Crescendo.Gravity", Group = "Juice: falling numbers", Label = "Crescendo: gravity x", Min = 0.1, Max = 1, Step = 0.05, Unit = "x" },
	{ Path = "Juice.Fall.Crescendo.Seconds", Group = "Juice: falling numbers", Label = "Crescendo: time x", Min = 1, Max = 3, Step = 0.05, Unit = "x" },
	{ Path = "Juice.Ripple.Seconds", Group = "Juice: ripple", Label = "time", Min = 0.1, Max = 0.8, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Ripple.Start", Group = "Juice: ripple", Label = "start size (px)", Min = 0, Max = 60, Step = 1, Unit = "" },
	{ Path = "Juice.Ripple.Size", Group = "Juice: ripple", Label = "end size (px)", Min = 20, Max = 200, Step = 1, Unit = "" },
	{ Path = "Juice.Ripple.Thickness", Group = "Juice: ripple", Label = "ring thickness (px)", Min = 1, Max = 12, Step = 0.5, Unit = "" },
	{ Path = "Juice.Ripple.Transparency", Group = "Juice: ripple", Label = "ring start transparency", Min = 0, Max = 0.9, Step = 0.05, Unit = "" },
	{ Path = "Juice.Ripple.Sparkles", Group = "Juice: ripple", Label = "sparkles", Min = 0, Max = 10, Step = 1, Unit = "" },
	{ Path = "Juice.Ripple.SparkleSize", Group = "Juice: ripple", Label = "sparkle size (px)", Min = 4, Max = 40, Step = 1, Unit = "" },
	{ Path = "Juice.Ripple.SparkleReach", Group = "Juice: ripple", Label = "sparkle reach (px)", Min = 10, Max = 140, Step = 2, Unit = "" },
	{ Path = "Juice.Crystals.PerHit", Group = "Juice: crystals", Label = "shards a hit", Min = 0, Max = 6, Step = 1, Unit = "" },
	{ Path = "Juice.Crystals.Max", Group = "Juice: crystals", Label = "flying at once (then they merge)", Min = 1, Max = 30, Step = 1, Unit = "" },
	{ Path = "Juice.Crystals.Burst", Group = "Juice: crystals", Label = "burst off the ice", Min = 0, Max = 0.4, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Crystals.BurstReach", Group = "Juice: crystals", Label = "burst reach (px)", Min = 0, Max = 150, Step = 2, Unit = "" },
	{ Path = "Juice.Crystals.Seconds", Group = "Juice: crystals", Label = "flight to the counter", Min = 0.15, Max = 1.5, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Crystals.Arc", Group = "Juice: crystals", Label = "arc (x the distance)", Min = 0, Max = 0.8, Step = 0.02, Unit = "x" },
	{ Path = "Juice.Crystals.Size", Group = "Juice: crystals", Label = "shard size (px)", Min = 8, Max = 70, Step = 1, Unit = "" },
	{ Path = "Juice.Crystals.EndSize", Group = "Juice: crystals", Label = "size at the counter", Min = 0.2, Max = 1.5, Step = 0.05, Unit = "x" },
	{ Path = "Juice.Crystals.Bump", Group = "Juice: crystals", Label = "counter bump", Min = 0, Max = 0.6, Step = 0.01, Unit = "x" },
	{ Path = "Juice.Crystals.MergeGrow", Group = "Juice: crystals", Label = "a merged shard grows up to", Min = 1, Max = 3, Step = 0.05, Unit = "x" },
	{ Path = "Juice.EdgeGlow.Width", Group = "Juice: edge glow", Label = "depth (x the short side)", Min = 0.03, Max = 0.35, Step = 0.01, Unit = "x" },
	{ Path = "Juice.EdgeGlow.Faint", Group = "Juice: edge glow", Label = "transparency at the first note", Min = 0.5, Max = 1, Step = 0.01, Unit = "" },
	{ Path = "Juice.EdgeGlow.Full", Group = "Juice: edge glow", Label = "transparency at the top note", Min = 0.2, Max = 1, Step = 0.01, Unit = "" },
	{ Path = "Juice.EdgeGlow.Flare", Group = "Juice: edge glow", Label = "the Crescendo's flare (transparency)", Min = 0, Max = 1, Step = 0.01, Unit = "" },
	{ Path = "Juice.EdgeGlow.FlareSeconds", Group = "Juice: edge glow", Label = "flare time", Min = 0.1, Max = 1.5, Step = 0.01, Unit = "s" },
	{ Path = "Juice.EdgeGlow.Rise", Group = "Juice: edge glow", Label = "easing to a new note", Min = 0.02, Max = 1, Step = 0.01, Unit = "s" },
	{ Path = "Juice.EdgeGlow.Fade", Group = "Juice: edge glow", Label = "fade on a break", Min = 0.05, Max = 1.5, Step = 0.01, Unit = "s" },
	{ Path = "Juice.EdgeGlow.Breathe", Group = "Juice: edge glow", Label = "breathing", Min = 0, Max = 0.15, Step = 0.005, Unit = "" },
	{ Path = "Juice.SpeedLines.Rate", Group = "Juice: speed lines", Label = "lines a second", Min = 0, Max = 60, Step = 1, Unit = "" },
	{ Path = "Juice.SpeedLines.Max", Group = "Juice: speed lines", Label = "at most at once", Min = 1, Max = 30, Step = 1, Unit = "" },
	{ Path = "Juice.SpeedLines.Length", Group = "Juice: speed lines", Label = "length (px)", Min = 20, Max = 400, Step = 5, Unit = "" },
	{ Path = "Juice.SpeedLines.Thickness", Group = "Juice: speed lines", Label = "thickness (px)", Min = 1, Max = 10, Step = 0.5, Unit = "" },
	{ Path = "Juice.SpeedLines.Travel", Group = "Juice: speed lines", Label = "travel inward (px)", Min = 0, Max = 400, Step = 5, Unit = "" },
	{ Path = "Juice.SpeedLines.Seconds", Group = "Juice: speed lines", Label = "a line's life", Min = 0.08, Max = 0.8, Step = 0.01, Unit = "s" },
	{ Path = "Juice.SpeedLines.Transparency", Group = "Juice: speed lines", Label = "transparency", Min = 0, Max = 0.95, Step = 0.05, Unit = "" },
	{ Path = "Juice.SpeedLines.Depth", Group = "Juice: speed lines", Label = "never deeper than (x to the middle)", Min = 0.05, Max = 0.5, Step = 0.01, Unit = "x" },
	{ Path = "Juice.SpeedLines.FadeIn", Group = "Juice: speed lines", Label = "fade in as the chops start", Min = 0, Max = 1, Step = 0.05, Unit = "s" },
	{ Path = "Juice.Bar.Shake", Group = "Juice: HP bar", Label = "shake a hit (px)", Min = 0, Max = 8, Step = 0.25, Unit = "" },
	{ Path = "Juice.Bar.Hang", Group = "Juice: HP bar", Label = "white chunk hangs", Min = 0, Max = 1, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Bar.Drain", Group = "Juice: HP bar", Label = "then drains over", Min = 0.05, Max = 1.5, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Bar.MaxLag", Group = "Juice: HP bar", Label = "chunk at most (x the bar)", Min = 0.02, Max = 0.6, Step = 0.01, Unit = "x" },
	{ Path = "Juice.Bar.Transparency", Group = "Juice: HP bar", Label = "chunk transparency", Min = 0, Max = 0.9, Step = 0.05, Unit = "" },
	{ Path = "Juice.Meter.Bounce", Group = "Juice: streak meter", Label = "a lit pip's hop", Min = 0, Max = 30, Step = 0.5, Unit = "" },
	{ Path = "Juice.Meter.Seconds", Group = "Juice: streak meter", Label = "hop and bounce", Min = 0.1, Max = 1, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Meter.Trail", Group = "Juice: streak meter", Label = "sparkles to the next pip", Min = 0, Max = 8, Step = 1, Unit = "" },
	{ Path = "Juice.Meter.TrailSize", Group = "Juice: streak meter", Label = "sparkle size", Min = 2, Max = 20, Step = 0.5, Unit = "" },
	{ Path = "Juice.Meter.TrailSeconds", Group = "Juice: streak meter", Label = "sparkles' run", Min = 0.1, Max = 1, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Creature.From", Group = "Juice: creature", Label = "starts struggling at (x the HP gone)", Min = 0, Max = 0.8, Step = 0.01, Unit = "x" },
	{ Path = "Juice.Creature.Power", Group = "Juice: creature", Label = "builds (1 even, more: later)", Min = 0.5, Max = 4, Step = 0.1, Unit = "" },
	{ Path = "Juice.Creature.Look", Group = "Juice: creature", Label = "looks around (degrees)", Min = 0, Max = 60, Step = 1, Unit = "" },
	{ Path = "Juice.Creature.LookEvery", Group = "Juice: creature", Label = "a glance every", Min = 0.3, Max = 4, Step = 0.05, Unit = "s" },
	{ Path = "Juice.Creature.Wiggle", Group = "Juice: creature", Label = "wiggle at the end (degrees)", Min = 0, Max = 25, Step = 0.5, Unit = "" },
	{ Path = "Juice.Creature.Speed", Group = "Juice: creature", Label = "wiggles a second", Min = 0.5, Max = 6, Step = 0.1, Unit = "" },
	{ Path = "Juice.Creature.Jitter", Group = "Juice: creature", Label = "shake at the end (studs)", Min = 0, Max = 0.3, Step = 0.01, Unit = "" },
	{ Path = "Juice.Creature.Flinch", Group = "Juice: creature", Label = "flinch on a hit (degrees)", Min = 0, Max = 20, Step = 0.5, Unit = "" },
	{ Path = "Juice.Creature.FlinchSeconds", Group = "Juice: creature", Label = "flinch time", Min = 0.05, Max = 0.6, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Shards.PerWeight", Group = "Juice: shards", Label = "shards by tier 18", Min = 0, Max = 6, Step = 0.25, Unit = "" },
	{ Path = "Juice.Shards.PerHeat", Group = "Juice: shards", Label = "shards at the top note", Min = 0, Max = 6, Step = 0.25, Unit = "" },
	{ Path = "Juice.Shards.Heavy", Group = "Juice: shards", Label = "shards on a finisher, Crescendo or accent", Min = 0, Max = 8, Step = 0.25, Unit = "" },
	{ Path = "Juice.Shards.Max", Group = "Juice: shards", Label = "at most a hit", Min = 0, Max = 12, Step = 1, Unit = "" },
	{ Path = "Juice.Shards.Size", Group = "Juice: shards", Label = "shard length (studs)", Min = 0.2, Max = 2, Step = 0.05, Unit = "studs" },
	{ Path = "Juice.Shards.Toward", Group = "Juice: shards", Label = "towards the camera", Min = 0, Max = 1, Step = 0.05, Unit = "" },
	{ Path = "Juice.Shards.Speed", Group = "Juice: shards", Label = "speed (studs/s)", Min = 4, Max = 50, Step = 1, Unit = "" },
	{ Path = "Juice.Shards.Life", Group = "Juice: shards", Label = "a shard's life", Min = 0.2, Max = 1.5, Step = 0.05, Unit = "s" },
	{ Path = "Juice.Shards.Near", Group = "Juice: shards", Label = "fades near the camera (studs)", Min = 1, Max = 15, Step = 0.5, Unit = "studs" },
	{ Path = "Juice.Shards.PuffShare", Group = "Juice: shards", Label = "snow puffs a shard", Min = 0, Max = 2, Step = 0.05, Unit = "x" },
	{ Path = "Juice.Shards.PuffSize", Group = "Juice: shards", Label = "puff size (studs)", Min = 0.5, Max = 6, Step = 0.1, Unit = "studs" },
	{ Path = "Juice.Crescendo.Ring", Group = "Juice: Crescendo", Label = "shockwave reach (x the screen)", Min = 0.3, Max = 2, Step = 0.05, Unit = "x" },
	{ Path = "Juice.Crescendo.RingSeconds", Group = "Juice: Crescendo", Label = "shockwave time", Min = 0.15, Max = 1.5, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Crescendo.RingThickness", Group = "Juice: Crescendo", Label = "shockwave thickness (px)", Min = 2, Max = 40, Step = 1, Unit = "" },
	{ Path = "Juice.Crescendo.RingTransparency", Group = "Juice: Crescendo", Label = "shockwave transparency", Min = 0, Max = 0.9, Step = 0.05, Unit = "" },
	{ Path = "Juice.Crescendo.Bloom", Group = "Juice: Crescendo", Label = "bloom pulse", Min = 0, Max = 2, Step = 0.05, Unit = "" },
	{ Path = "Juice.Crescendo.BloomSeconds", Group = "Juice: Crescendo", Label = "bloom pulse time", Min = 0.1, Max = 1, Step = 0.01, Unit = "s" },
	{ Path = "Juice.Crescendo.Confetti", Group = "Juice: Crescendo", Label = "snowflake confetti", Min = 0, Max = 40, Step = 1, Unit = "" },
	{ Path = "Juice.Crescendo.BigConfetti", Group = "Juice: Crescendo", Label = "confetti on the big one", Min = 0, Max = 40, Step = 1, Unit = "" },
	{ Path = "Juice.Crescendo.ConfettiSize", Group = "Juice: Crescendo", Label = "confetti size (px)", Min = 6, Max = 60, Step = 1, Unit = "" },
	{ Path = "Juice.Crescendo.ConfettiSeconds", Group = "Juice: Crescendo", Label = "confetti fall", Min = 0.4, Max = 3, Step = 0.05, Unit = "s" },
}

-- The Lab's slider groups, in its order (a tunable's Group is one of these).
SwingConfig.LabGroups = { "Timing", "Body", "Hit", "Trail", "Rhythm", "Weight", "Finisher", "Streak", "Juice", "Juice: ripple", "Juice: crystals", "Juice: edge glow", "Juice: speed lines", "Juice: HP bar", "Juice: streak meter", "Juice: creature", "Juice: shards", "Juice: Crescendo", "Juice: rainbow", "Juice: stars", "Juice: trail", "Juice: crystal pops", "Juice: hit counter", "Juice: falling numbers" }

local function pathKeys(path: string)
	local keys = {}
	for key in string.gmatch(path, "[^%.]+") do
		table.insert(keys, tonumber(key) or key)
	end
	return keys
end

-- The number at a tunable's path (nil: no such number).
function SwingConfig.Get(path: string): number?
	local node = SwingConfig
	for _, key in pathKeys(path) do
		if type(node) ~= "table" then
			return nil
		end
		node = node[key]
	end
	return if type(node) == "number" then node else nil
end

-- The tunables, one per family for a family's number: { Path, Family?, Group, Label, Min, Max, Step, Unit, Poses }.
SwingConfig.Tunables = {}
SwingConfig.TunableByPath = {}
for _, template in TUNABLES do
	local families = if string.find(template.Path, "%s", 1, true) then SwingConfig.FamilyOrder else { false }
	for _, family in families do
		local entry = table.clone(template)
		entry.Path = if family then string.format(template.Path, family) else template.Path
		entry.Family = family or template.Family -- (a number of one family only names it)
		assert(SwingConfig.Get(entry.Path) ~= nil, "SwingConfig has no number at " .. entry.Path)
		table.insert(SwingConfig.Tunables, entry)
		SwingConfig.TunableByPath[entry.Path] = entry
	end
end

-- A value for a tunable, within its range and on its step (nil: not a number).
function SwingConfig.Clean(path: string, value): number?
	local entry = SwingConfig.TunableByPath[path]
	if not entry or type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	value = math.clamp(value, entry.Min, entry.Max)
	if entry.Step >= 1 then
		value = math.floor(value / entry.Step + 0.5) * entry.Step
	end
	return value
end

-- Sets tunables ({ [Path] = value }) and rebuilds the swings. Unknown paths are skipped (returned, for a warning).
function SwingConfig.Apply(values): { string }
	local skipped = {}
	for path, value in values do
		local clean = SwingConfig.Clean(path, value)
		if clean == nil then
			table.insert(skipped, path)
			continue
		end
		local keys = pathKeys(path)
		local node = SwingConfig
		for i = 1, #keys - 1 do
			node = node[keys[i]]
		end
		node[keys[#keys]] = clean
	end
	SwingConfig.Rebuild()
	return skipped
end

-- Every tunable's hand-written value (what the Lab saves against: only the numbers that differ are saved).
SwingConfig.Defaults = {}
for _, entry in SwingConfig.Tunables do
	SwingConfig.Defaults[entry.Path] = SwingConfig.Get(entry.Path)
end

-- The Lab's saved tuning (generated: tools/swing_lab_save.py). A fresh copy of SwingConfig made outside the place (a
-- tool's clone) finds it beside it, as the game's does in ReplicatedStorage.
local parent = script and script.Parent
local tuningModule = if typeof(parent) == "Instance" then parent:FindFirstChild("SwingTuning")
	elseif type(parent) == "table" then parent.SwingTuning -- (a spec's stand-in for ReplicatedStorage)
	else nil
local SwingTuning = if tuningModule then require(tuningModule) else { Values = {}, AnimationIds = {} }
SwingConfig.AnimationIds.Old = table.clone(SwingConfig.AnimationIds.R15) -- (each one's fallback: see AnimationIds)
for name, id in SwingTuning.AnimationIds or {} do
	SwingConfig.AnimationIds.R15[name] = id -- (an animation rebuilt from tuned poses: its new upload)
end
local skipped = SwingConfig.Apply(SwingTuning.Values or {})
if #skipped > 0 then
	warn("[Swing] SwingTuning has numbers SwingConfig doesn't tune (left out): " .. table.concat(skipped, ", "))
end

return SwingConfig
