--[[
SwingConfig: how each family of tools is held and swung (docs/GAME_DESIGN.md, "Tools"). PickSwing.client plays it on
every tap; PickService holds the tool with its family's Grip.

Families (UpgradeConfig.Tools[tier].Family), each with its own variants that take turns:
 * Pick: the overhead strike and its two diagonals (Overhead, FromLeft, FromRight).
 * Hammer: a slower wind-up that hangs at the top, a heavy slam, a bigger impact (a stronger camera nudge, a
   chunkier chip burst): Slam, then SlamRight (down from over the right shoulder).
 * Axe: diagonal chops, alternating ChopLeft (down from over the left shoulder) and ChopRight.
 * Sword: quick slashes in a 3-hit combo, SlashRight (sweeping in from the right), SlashLeft (back across from the
   left), SlashOverhead, with a trail during the slash.
 * Spear (the spears and the Ice Drill): a forward thrust, Thrust and ThrustLow in turn, with a lunge; a drill's
   bit spins on the hit.
Each swing is a wind-up, the strike (ImpactAt: the contact), a small recoil, a follow-through and the recovery back to
the hold. Phases: how long each part takes (WindUp, Strike, FollowThrough, in seconds at speed 1); SwingConfig.Rebuild
works out WindUpEnd, ImpactAt (the contact) and Length from them and retimes the variants' poses to match (the poses are
authored on the phases' defaults), so the Swing Lab can tune them. Contact first (store-assets/visual-review/swings/SWING_SPEC.md): the click only starts the swing; the hit's
effects, its sound, the "+N", the camera nudge and the counted tap all come at the contact (PickSwing). A click while a
swing hasn't reached its contact waits (Rhythm: a small buffer) and starts at that contact, faster (up to MaxSpeed) and
part way into its wind-up. The knees' dip (the family's Dip animation) plays only while standing still, so a swing
while walking doesn't stiffen the legs.

Grip: the Tool.Grip for the family. Every tool model has its handle along +Y from its butt and its striking side
toward -X (tools/blender/tools_tiers.py); the grip turns that into the swing: picks, hammers and axes lead with the
-X side, swords hold the edges to the sides, spears point forward along the arm.
Impact: the chip burst at the strike point (TapFeedback): Chips and Sparks scale the counts, ChipSize the chips.

Poses: per keyframe, per body part (the joint's Part1: RightUpperArm is the RightShoulder joint), { X, Y, Z }
rotation in degrees and an optional Move = { X, Y, Z } in studs (LowerTorso only: the body dipping). These are the
joint's Transform, so they work for the classic Motor6D joints and the new AnimationConstraint ones alike.
R15 joints: X rotation raises an arm or a leg forward, Y twists, Z swings a right arm out to the side (a left one
across the body); Waist +Y turns the chest left, Waist -X leans it forward; knees bend with -X.

AnimationIds: the uploaded Animation assets (group 921449746), made from these poses by
tools/make_swing_animations.py and uploaded with tools/upload_models.py; 0 = not uploaded yet. An R6 avatar (if the
game's avatar settings allow one) or a missing id plays the default tool slash instead.
]]
local SwingConfig = {}

SwingConfig.FadeIn = 0.06 -- the blend into a swing from the hold (or from the last swing)
SwingConfig.DefaultSlashContact = 0.15 -- an R6 avatar's default tool slash (no uploaded swing): its contact, seconds
SwingConfig.DipWhenSlowerThan = 0.5 -- studs/s: the knees dip only while (nearly) standing still
-- the swing trail (a sword's slash): mostly plain colour, the tier's spark colour (added light vanishes against snow)
SwingConfig.Trail = { Lifetime = 0.16, Transparency = { 0.1, 1 }, WidthScale = { 1, 0.3 }, LightEmission = 0.1, AfterImpact = 0.08 }
SwingConfig.BitSpin = { Speed = 40, Seconds = 0.45 } -- a drill bit's spin on the hit (radians/s, slowing to a stop)

SwingConfig.Families = {
	Pick = {
		Variants = { "Overhead", "FromLeft", "FromRight" },
		Phases = { WindUp = 0.1, Strike = 0.07, FollowThrough = 0.39 }, MaxSpeed = 2.4,
		Nudge = { Strength = 0.12, Seconds = 0.09 },
		Dip = "Dip",
		Impact = { Chips = 1, ChipSize = 1, Sparks = 1 },
		Grip = CFrame.Angles(0, math.rad(90), 0),
	},
	Hammer = {
		Variants = { "Slam", "SlamRight" },
		Phases = { WindUp = 0.25, Strike = 0.07, FollowThrough = 0.46 }, MaxSpeed = 3,
		Nudge = { Strength = 0.32, Seconds = 0.15 },
		Dip = "HammerDip",
		Impact = { Chips = 2, ChipSize = 1.5, Sparks = 1.3 },
		Grip = CFrame.Angles(0, math.rad(90), 0),
	},
	Axe = {
		Variants = { "ChopLeft", "ChopRight" },
		Phases = { WindUp = 0.11, Strike = 0.07, FollowThrough = 0.38 }, MaxSpeed = 2.4,
		Nudge = { Strength = 0.15, Seconds = 0.1 },
		Dip = "Dip",
		Impact = { Chips = 1.4, ChipSize = 1.15, Sparks = 1 },
		Grip = CFrame.Angles(0, math.rad(90), 0),
	},
	Sword = {
		Variants = { "SlashRight", "SlashLeft", "SlashOverhead" },
		Phases = { WindUp = 0.07, Strike = 0.06, FollowThrough = 0.29 }, MaxSpeed = 2.2,
		Nudge = { Strength = 0.08, Seconds = 0.07 },
		Dip = "Dip",
		Impact = { Chips = 0.75, ChipSize = 0.9, Sparks = 1.6 },
		Trail = true,
		Grip = CFrame.new(),
	},
	Spear = {
		Variants = { "Thrust", "ThrustLow" },
		Phases = { WindUp = 0.12, Strike = 0.06, FollowThrough = 0.32 }, MaxSpeed = 2.4,
		Nudge = { Strength = 0.12, Seconds = 0.09 },
		Dip = "Lunge",
		Impact = { Chips = 1, ChipSize = 0.85, Sparks = 1.2 },
		Grip = CFrame.Angles(math.rad(90), 0, 0),
	},
}
SwingConfig.FamilyOrder = { "Pick", "Hammer", "Axe", "Sword", "Spear" }

-- The new swings' timing (store-assets/visual-review/swings/SWING_SPEC.md, section 3), in seconds from the click at
-- tier 1 and playback speed 1: the wind-up ends at WindUp (its last Hang seconds held at the top: the hammer's), the
-- strike lands at Contact, the hit-stop holds HitStop, the rebound ends at Rebound and the swing is back on the hold at
-- Length. Higher tiers play slower (SwingConfig.Weight, SwingRules.Timing). The Light and Heavy poses are authored on it.
local TIMING = {
	Pick = { WindUp = 0.045, Hang = 0, Contact = 0.075, HitStop = 0.035, Rebound = 0.17, Length = 0.35 },
	Hammer = { WindUp = 0.055, Hang = 0.02, Contact = 0.09, HitStop = 0.045, Rebound = 0.205, Length = 0.425 },
	Axe = { WindUp = 0.04, Hang = 0, Contact = 0.07, HitStop = 0.035, Rebound = 0.165, Length = 0.345 },
	Sword = { WindUp = 0.03, Hang = 0, Contact = 0.06, HitStop = 0.03, Rebound = 0.14, Length = 0.3 },
	Spear = { WindUp = 0.04, Hang = 0, Contact = 0.065, HitStop = 0.03, Rebound = 0.155, Length = 0.325 },
}
for name, timing in TIMING do
	SwingConfig.Families[name].Timing = timing
end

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
-- reached its contact waits in the buffer (at most BufferSize; one older than BufferMaxAge seconds is dropped, so no
-- stale swings); a click with the buffer full is dropped (no swing, no tap).
SwingConfig.Rhythm = {
	BufferSize = 2,
	BufferMaxAge = 0.35,
	CancelAfter = 0.025, -- the next swing may start this long after the hit-stop ends
}

-- Reach (SWING_SPEC section 6): the tool really reaches the ice. Distances are horizontal, from the character's root to
-- the nearest point of the block's footprint (SwingRules.FaceDistance).
--  * StrikeDistance: where the tip lands on the ice's surface at contact, per family at tier 1, plus PerTier a tier
--    (guesses until tools/tool_reach.py measures them from the new poses).
--  * A swing starts in place within the window [strike - Inside, strike + Outside]; further out (up to DashFrom) a
--    click dashes straight in to the strike distance on the face nearest the camera at DashSpeed (eased in and out
--    over DashEase), the swing timed so its contact comes as the dash ends; any move input cancels the dash and the
--    clicks waiting. Closer than the window: a step back (StepBackSeconds). Beyond DashFrom: no swing, and a "Get
--    closer" toast at most every TooFarToastEvery seconds.
--  * Every swing turns the character to face the block over TurnSeconds (eased out); AutoRotate stays off until
--    contact + AutoRotateAfter, so walking while swinging strafes.
--  * At contact the tap counts only within strike + Outside + CountSlack (the tool reached the ice): never as far as
--    the server's limit (GameConfig.Taps.MaxDistance), so a tap the server would drop never shows a full hit.
SwingConfig.Reach = {
	StrikeDistance = { Pick = 5.6, Hammer = 5.8, Axe = 5.4, Sword = 5.2, Spear = 6.2 },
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

-- Predicted HP (SWING_SPEC section 10): your block's bar and crack stages show each counted contact's damage at once,
-- before the server has it. A sent batch the server hasn't answered (TapSeq) within MaxAge seconds stops counting.
SwingConfig.Predict = { MaxAge = 2 }

-- The hold every swing starts and ends in (close to the default tool hold).
local HOLD = {
	RightUpperArm = { 80, 0, 0 },
	RightLowerArm = { 10, 0, 0 },
	RightHand = { 0, 0, 0 },
	LeftUpperArm = { 0, 0, 0 },
	LeftLowerArm = { 0, 0, 0 },
	UpperTorso = { 0, 0, 0 },
	Head = { 0, 0, 0 },
}

local function pose(overrides)
	local out = {}
	for part, angles in HOLD do
		out[part] = angles
	end
	for part, angles in overrides do
		out[part] = angles
	end
	return out
end

local LEGS = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }
local function legs(move, angles)
	local out = { LowerTorso = { 0, 0, 0, Move = move } }
	for i, part in LEGS do
		out[part] = angles[i] or { 0, 0, 0 }
	end
	return out
end

-- Easing of the stretch from a keyframe to the next: "Out" slows into the next pose, "In" speeds up into it.
-- (authored on each family's default Phases; SwingConfig.R15 is built from these by SwingConfig.Rebuild)
local AUTHORED = {
	-- Pick ----------------------------------------------------------------------------------------------------
	Overhead = {
		{ Time = 0, Ease = "Out", Poses = pose({}) },
		{ Time = 0.1, Ease = "In", Poses = pose({ -- the wind-up: the pick back over the shoulder
			RightUpperArm = { 175, 0, 10 }, RightLowerArm = { 25, 0, 0 }, RightHand = { 10, 0, 0 },
			LeftUpperArm = { 55, 0, -8 }, LeftLowerArm = { 30, 0, 0 },
			UpperTorso = { 10, -22, 0 }, Head = { -6, 18, 0 },
		}) },
		{ Time = 0.17, Ease = "Out", Poses = pose({ -- the strike
			RightUpperArm = { 62, 0, 0 }, RightLowerArm = { 6, 0, 0 }, RightHand = { -22, 0, 0 },
			LeftUpperArm = { 25, 0, -4 }, LeftLowerArm = { 20, 0, 0 },
			UpperTorso = { -14, 14, 0 }, Head = { 10, -10, 0 },
		}) },
		{ Time = 0.23, Ease = "Out", Poses = pose({ -- the recoil bounce
			RightUpperArm = { 72, 0, 0 }, RightLowerArm = { 12, 0, 0 }, RightHand = { -10, 0, 0 },
			LeftUpperArm = { 28, 0, -4 }, LeftLowerArm = { 22, 0, 0 },
			UpperTorso = { -8, 10, 0 }, Head = { 6, -7, 0 },
		}) },
		{ Time = 0.33, Ease = "Out", Poses = pose({ -- the follow-through
			RightUpperArm = { 52, 0, 0 }, RightLowerArm = { 6, 0, 0 }, RightHand = { -26, 0, 0 },
			LeftUpperArm = { 18, 0, -4 }, LeftLowerArm = { 16, 0, 0 },
			UpperTorso = { -11, 12, 0 }, Head = { 8, -8, 0 },
		}) },
		{ Time = 0.56, Ease = "Out", Poses = pose({}) },
	},
	FromLeft = {
		{ Time = 0, Ease = "Out", Poses = pose({}) },
		{ Time = 0.1, Ease = "In", Poses = pose({ -- the pick up over the left shoulder (the chest turned right)
			RightUpperArm = { 168, 0, -18 }, RightLowerArm = { 25, 0, 0 }, RightHand = { 10, 0, 0 },
			LeftUpperArm = { 40, 0, -18 }, LeftLowerArm = { 35, 0, 0 },
			UpperTorso = { 6, -30, 0 }, Head = { -4, 24, 0 },
		}) },
		{ Time = 0.17, Ease = "Out", Poses = pose({ -- down to the right
			RightUpperArm = { 60, 0, 18 }, RightLowerArm = { 6, 0, 0 }, RightHand = { -22, 0, 0 },
			LeftUpperArm = { 22, 0, -6 }, LeftLowerArm = { 20, 0, 0 },
			UpperTorso = { -12, -18, 0 }, Head = { 8, 14, 0 },
		}) },
		{ Time = 0.23, Ease = "Out", Poses = pose({
			RightUpperArm = { 70, 0, 14 }, RightLowerArm = { 12, 0, 0 }, RightHand = { -10, 0, 0 },
			LeftUpperArm = { 26, 0, -6 }, LeftLowerArm = { 22, 0, 0 },
			UpperTorso = { -7, -12, 0 }, Head = { 5, 9, 0 },
		}) },
		{ Time = 0.33, Ease = "Out", Poses = pose({
			RightUpperArm = { 52, 0, 22 }, RightLowerArm = { 6, 0, 0 }, RightHand = { -26, 0, 0 },
			LeftUpperArm = { 16, 0, -6 }, LeftLowerArm = { 16, 0, 0 },
			UpperTorso = { -10, -20, 0 }, Head = { 7, 15, 0 },
		}) },
		{ Time = 0.56, Ease = "Out", Poses = pose({}) },
	},
	FromRight = {
		{ Time = 0, Ease = "Out", Poses = pose({}) },
		{ Time = 0.1, Ease = "In", Poses = pose({ -- the pick up and out over the right shoulder (the chest turned left)
			RightUpperArm = { 162, 0, 30 }, RightLowerArm = { 25, 0, 0 }, RightHand = { 10, 0, 0 },
			LeftUpperArm = { 50, 0, -14 }, LeftLowerArm = { 30, 0, 0 },
			UpperTorso = { 8, 32, 0 }, Head = { -4, -26, 0 },
		}) },
		{ Time = 0.17, Ease = "Out", Poses = pose({ -- down across to the left
			RightUpperArm = { 62, 0, -12 }, RightLowerArm = { 6, 0, 0 }, RightHand = { -22, 0, 0 },
			LeftUpperArm = { 22, 0, -4 }, LeftLowerArm = { 20, 0, 0 },
			UpperTorso = { -12, 22, 0 }, Head = { 8, -18, 0 },
		}) },
		{ Time = 0.23, Ease = "Out", Poses = pose({
			RightUpperArm = { 72, 0, -8 }, RightLowerArm = { 12, 0, 0 }, RightHand = { -10, 0, 0 },
			LeftUpperArm = { 26, 0, -4 }, LeftLowerArm = { 22, 0, 0 },
			UpperTorso = { -7, 15, 0 }, Head = { 5, -11, 0 },
		}) },
		{ Time = 0.33, Ease = "Out", Poses = pose({
			RightUpperArm = { 54, 0, -16 }, RightLowerArm = { 6, 0, 0 }, RightHand = { -26, 0, 0 },
			LeftUpperArm = { 16, 0, -4 }, LeftLowerArm = { 16, 0, 0 },
			UpperTorso = { -10, 24, 0 }, Head = { 7, -18, 0 },
		}) },
		{ Time = 0.56, Ease = "Out", Poses = pose({}) },
	},
	-- the knees: a quick dip with the wind-up, lowest at the strike, back up with the recovery (picks, axes, swords)
	Dip = {
		{ Time = 0, Ease = "Out", Poses = legs({ 0, 0, 0 }, {}) },
		{ Time = 0.17, Ease = "Out", Poses = legs({ 0, -0.32, 0 }, { { 22, 0, 0 }, { -40, 0, 0 }, { 18, 0, 0 }, { 18, 0, 0 }, { -34, 0, 0 }, { 16, 0, 0 } }) },
		{ Time = 0.56, Ease = "Out", Poses = legs({ 0, 0, 0 }, {}) },
	},

	-- Hammer: up high and back, a moment's hang at the top, then the slam ---------------------------------------
	Slam = {
		{ Time = 0, Ease = "Out", Poses = pose({}) },
		{ Time = 0.2, Ease = "Out", Poses = pose({ -- the heavy wind-up: the hammer high behind the head, leaning back
			RightUpperArm = { 150, 0, 10 }, RightLowerArm = { 16, 0, 0 }, RightHand = { -30, 0, 0 },
			LeftUpperArm = { 140, 0, -24 }, LeftLowerArm = { 40, 0, 0 },
			UpperTorso = { 12, -14, 0 }, Head = { -10, 12, 0 },
		}) },
		{ Time = 0.25, Ease = "In", Poses = pose({ -- the hang at the top
			RightUpperArm = { 156, 0, 10 }, RightLowerArm = { 20, 0, 0 }, RightHand = { -30, 0, 0 },
			LeftUpperArm = { 145, 0, -24 }, LeftLowerArm = { 42, 0, 0 },
			UpperTorso = { 15, -15, 0 }, Head = { -11, 13, 0 },
		}) },
		{ Time = 0.32, Ease = "Out", Poses = pose({ -- the slam, leaning right into it
			RightUpperArm = { 72, 0, 0 }, RightLowerArm = { 2, 0, 0 }, RightHand = { -44, 0, 0 },
			LeftUpperArm = { 44, 0, -10 }, LeftLowerArm = { 18, 0, 0 },
			UpperTorso = { -24, 8, 0 }, Head = { 14, -6, 0 },
		}) },
		{ Time = 0.4, Ease = "Out", Poses = pose({ -- the bounce off the ice
			RightUpperArm = { 80, 0, 0 }, RightLowerArm = { 10, 0, 0 }, RightHand = { -32, 0, 0 },
			LeftUpperArm = { 44, 0, -10 }, LeftLowerArm = { 20, 0, 0 },
			UpperTorso = { -16, 6, 0 }, Head = { 9, -4, 0 },
		}) },
		{ Time = 0.52, Ease = "Out", Poses = pose({
			RightUpperArm = { 66, 0, 0 }, RightLowerArm = { 4, 0, 0 }, RightHand = { -44, 0, 0 },
			LeftUpperArm = { 34, 0, -8 }, LeftLowerArm = { 16, 0, 0 },
			UpperTorso = { -19, 7, 0 }, Head = { 11, -5, 0 },
		}) },
		{ Time = 0.78, Ease = "Out", Poses = pose({}) },
	},
	SlamRight = {
		{ Time = 0, Ease = "Out", Poses = pose({}) },
		{ Time = 0.2, Ease = "Out", Poses = pose({ -- high over the right shoulder (the chest turned left)
			RightUpperArm = { 145, 0, 34 }, RightLowerArm = { 16, 0, 0 }, RightHand = { -26, 0, 0 },
			LeftUpperArm = { 125, 0, -10 }, LeftLowerArm = { 40, 0, 0 },
			UpperTorso = { 12, 30, 0 }, Head = { -8, -22, 0 },
		}) },
		{ Time = 0.25, Ease = "In", Poses = pose({
			RightUpperArm = { 151, 0, 36 }, RightLowerArm = { 20, 0, 0 }, RightHand = { -26, 0, 0 },
			LeftUpperArm = { 130, 0, -10 }, LeftLowerArm = { 42, 0, 0 },
			UpperTorso = { 15, 32, 0 }, Head = { -9, -23, 0 },
		}) },
		{ Time = 0.32, Ease = "Out", Poses = pose({ -- down across to the left
			RightUpperArm = { 72, 0, -14 }, RightLowerArm = { 2, 0, 0 }, RightHand = { -44, 0, 0 },
			LeftUpperArm = { 40, 0, -8 }, LeftLowerArm = { 18, 0, 0 },
			UpperTorso = { -22, 20, 0 }, Head = { 13, -15, 0 },
		}) },
		{ Time = 0.4, Ease = "Out", Poses = pose({
			RightUpperArm = { 80, 0, -10 }, RightLowerArm = { 10, 0, 0 }, RightHand = { -32, 0, 0 },
			LeftUpperArm = { 38, 0, -8 }, LeftLowerArm = { 20, 0, 0 },
			UpperTorso = { -15, 15, 0 }, Head = { 8, -11, 0 },
		}) },
		{ Time = 0.52, Ease = "Out", Poses = pose({
			RightUpperArm = { 66, 0, -18 }, RightLowerArm = { 4, 0, 0 }, RightHand = { -44, 0, 0 },
			LeftUpperArm = { 28, 0, -6 }, LeftLowerArm = { 16, 0, 0 },
			UpperTorso = { -18, 22, 0 }, Head = { 10, -16, 0 },
		}) },
		{ Time = 0.78, Ease = "Out", Poses = pose({}) },
	},
	-- the hammer's knees: up on the wind-up, a deep dip with the slam
	HammerDip = {
		{ Time = 0, Ease = "Out", Poses = legs({ 0, 0, 0 }, {}) },
		{ Time = 0.22, Ease = "In", Poses = legs({ 0, 0.06, 0 }, { { -4, 0, 0 }, { 0, 0, 0 }, { -6, 0, 0 }, { -4, 0, 0 }, { 0, 0, 0 }, { -6, 0, 0 } }) },
		{ Time = 0.32, Ease = "Out", Poses = legs({ 0, -0.5, 0 }, { { 32, 0, 0 }, { -58, 0, 0 }, { 26, 0, 0 }, { 28, 0, 0 }, { -50, 0, 0 }, { 22, 0, 0 } }) },
		{ Time = 0.78, Ease = "Out", Poses = legs({ 0, 0, 0 }, {}) },
	},

	-- Axe: diagonal chops, the wrist snapping through ---------------------------------------------------------
	ChopLeft = {
		{ Time = 0, Ease = "Out", Poses = pose({}) },
		{ Time = 0.11, Ease = "In", Poses = pose({ -- up over the left shoulder (the chest turned right)
			RightUpperArm = { 158, 0, -34 }, RightLowerArm = { 22, 0, 0 }, RightHand = { -6, 0, 0 },
			LeftUpperArm = { 36, 0, -20 }, LeftLowerArm = { 38, 0, 0 },
			UpperTorso = { 6, -36, 0 }, Head = { -4, 28, 0 },
		}) },
		{ Time = 0.18, Ease = "Out", Poses = pose({ -- the chop, down to the right
			RightUpperArm = { 58, 0, 28 }, RightLowerArm = { 4, 0, 0 }, RightHand = { -26, 0, 0 },
			LeftUpperArm = { 22, 0, -6 }, LeftLowerArm = { 20, 0, 0 },
			UpperTorso = { -14, -16, 0 }, Head = { 9, 12, 0 },
		}) },
		{ Time = 0.24, Ease = "Out", Poses = pose({
			RightUpperArm = { 68, 0, 24 }, RightLowerArm = { 12, 0, 0 }, RightHand = { -12, 0, 0 },
			LeftUpperArm = { 26, 0, -6 }, LeftLowerArm = { 22, 0, 0 },
			UpperTorso = { -9, -11, 0 }, Head = { 6, 8, 0 },
		}) },
		{ Time = 0.34, Ease = "Out", Poses = pose({
			RightUpperArm = { 50, 0, 34 }, RightLowerArm = { 6, 0, 0 }, RightHand = { -28, 0, 0 },
			LeftUpperArm = { 16, 0, -6 }, LeftLowerArm = { 16, 0, 0 },
			UpperTorso = { -12, -20, 0 }, Head = { 8, 15, 0 },
		}) },
		{ Time = 0.56, Ease = "Out", Poses = pose({}) },
	},
	ChopRight = {
		{ Time = 0, Ease = "Out", Poses = pose({}) },
		{ Time = 0.11, Ease = "In", Poses = pose({ -- up and out over the right shoulder (the chest turned left)
			RightUpperArm = { 154, 0, 40 }, RightLowerArm = { 22, 0, 0 }, RightHand = { -6, 0, 0 },
			LeftUpperArm = { 48, 0, -16 }, LeftLowerArm = { 30, 0, 0 },
			UpperTorso = { 8, 36, 0 }, Head = { -4, -28, 0 },
		}) },
		{ Time = 0.18, Ease = "Out", Poses = pose({ -- the chop, down across to the left
			RightUpperArm = { 60, 0, -22 }, RightLowerArm = { 4, 0, 0 }, RightHand = { -26, 0, 0 },
			LeftUpperArm = { 22, 0, -4 }, LeftLowerArm = { 20, 0, 0 },
			UpperTorso = { -14, 24, 0 }, Head = { 9, -18, 0 },
		}) },
		{ Time = 0.24, Ease = "Out", Poses = pose({
			RightUpperArm = { 70, 0, -18 }, RightLowerArm = { 12, 0, 0 }, RightHand = { -12, 0, 0 },
			LeftUpperArm = { 26, 0, -4 }, LeftLowerArm = { 22, 0, 0 },
			UpperTorso = { -9, 17, 0 }, Head = { 6, -12, 0 },
		}) },
		{ Time = 0.34, Ease = "Out", Poses = pose({
			RightUpperArm = { 52, 0, -28 }, RightLowerArm = { 6, 0, 0 }, RightHand = { -28, 0, 0 },
			LeftUpperArm = { 16, 0, -4 }, LeftLowerArm = { 16, 0, 0 },
			UpperTorso = { -12, 26, 0 }, Head = { 8, -19, 0 },
		}) },
		{ Time = 0.56, Ease = "Out", Poses = pose({}) },
	},

	-- Sword: a quick 3-hit combo, the blade laid forward for the two sweeps ---------------------------------
	SlashRight = {
		{ Time = 0, Ease = "Out", Poses = pose({}) },
		{ Time = 0.07, Ease = "In", Poses = pose({ -- drawn back out to the right (the chest turned right)
			RightUpperArm = { 96, 0, 72 }, RightLowerArm = { 12, 0, 0 }, RightHand = { -76, 0, 0 },
			LeftUpperArm = { 34, 0, -20 }, LeftLowerArm = { 30, 0, 0 },
			UpperTorso = { 4, -30, 0 }, Head = { 0, 22, 0 },
		}) },
		{ Time = 0.13, Ease = "Out", Poses = pose({ -- swept across to the left
			RightUpperArm = { 92, 0, -24 }, RightLowerArm = { 6, 0, 0 }, RightHand = { -80, 0, 0 },
			LeftUpperArm = { 22, 0, -6 }, LeftLowerArm = { 22, 0, 0 },
			UpperTorso = { -6, 24, 0 }, Head = { 4, -16, 0 },
		}) },
		{ Time = 0.2, Ease = "Out", Poses = pose({ -- the follow-through
			RightUpperArm = { 86, 0, -44 }, RightLowerArm = { 10, 0, 0 }, RightHand = { -74, 0, 0 },
			LeftUpperArm = { 18, 0, -6 }, LeftLowerArm = { 18, 0, 0 },
			UpperTorso = { -4, 30, 0 }, Head = { 3, -20, 0 },
		}) },
		{ Time = 0.42, Ease = "Out", Poses = pose({}) },
	},
	SlashLeft = {
		{ Time = 0, Ease = "Out", Poses = pose({}) },
		{ Time = 0.07, Ease = "In", Poses = pose({ -- drawn across the body to the left (the chest turned left)
			RightUpperArm = { 78, 0, -62 }, RightLowerArm = { 30, 0, 0 }, RightHand = { -95, 0, 0 },
			LeftUpperArm = { 22, 0, -10 }, LeftLowerArm = { 26, 0, 0 },
			UpperTorso = { 2, 32, 0 }, Head = { 0, -22, 0 },
		}) },
		{ Time = 0.13, Ease = "Out", Poses = pose({ -- the backhand, swept out to the right
			RightUpperArm = { 92, 0, 32 }, RightLowerArm = { 8, 0, 0 }, RightHand = { -80, 0, 0 },
			LeftUpperArm = { 26, 0, -14 }, LeftLowerArm = { 24, 0, 0 },
			UpperTorso = { -6, -22, 0 }, Head = { 4, 16, 0 },
		}) },
		{ Time = 0.2, Ease = "Out", Poses = pose({
			RightUpperArm = { 88, 0, 54 }, RightLowerArm = { 12, 0, 0 }, RightHand = { -74, 0, 0 },
			LeftUpperArm = { 28, 0, -16 }, LeftLowerArm = { 24, 0, 0 },
			UpperTorso = { -4, -30, 0 }, Head = { 3, 20, 0 },
		}) },
		{ Time = 0.42, Ease = "Out", Poses = pose({}) },
	},
	SlashOverhead = {
		{ Time = 0, Ease = "Out", Poses = pose({}) },
		{ Time = 0.07, Ease = "In", Poses = pose({ -- the blade up over the head
			RightUpperArm = { 160, 0, 8 }, RightLowerArm = { 16, 0, 0 }, RightHand = { -20, 0, 0 },
			LeftUpperArm = { 50, 0, -10 }, LeftLowerArm = { 30, 0, 0 },
			UpperTorso = { 6, -16, 0 }, Head = { -6, 12, 0 },
		}) },
		{ Time = 0.13, Ease = "Out", Poses = pose({ -- straight down
			RightUpperArm = { 70, 0, 0 }, RightLowerArm = { 4, 0, 0 }, RightHand = { -48, 0, 0 },
			LeftUpperArm = { 24, 0, -4 }, LeftLowerArm = { 20, 0, 0 },
			UpperTorso = { -14, 10, 0 }, Head = { 10, -8, 0 },
		}) },
		{ Time = 0.2, Ease = "Out", Poses = pose({
			RightUpperArm = { 62, 0, 0 }, RightLowerArm = { 6, 0, 0 }, RightHand = { -52, 0, 0 },
			LeftUpperArm = { 18, 0, -4 }, LeftLowerArm = { 16, 0, 0 },
			UpperTorso = { -12, 10, 0 }, Head = { 8, -8, 0 },
		}) },
		{ Time = 0.42, Ease = "Out", Poses = pose({}) },
	},

	-- Spear: drawn back to the chest, then a straight thrust with the right shoulder driving forward ------------
	Thrust = {
		{ Time = 0, Ease = "Out", Poses = pose({}) },
		{ Time = 0.12, Ease = "In", Poses = pose({ -- drawn back, the point still on the ice (the chest turned right)
			RightUpperArm = { 58, 0, -12 }, RightLowerArm = { 62, 0, 0 }, RightHand = { -30, 0, 0 },
			LeftUpperArm = { 62, 0, -30 }, LeftLowerArm = { 30, 0, 0 },
			UpperTorso = { 4, -14, 0 }, Head = { 0, 12, 0 },
		}) },
		{ Time = 0.18, Ease = "Out", Poses = pose({ -- the thrust
			RightUpperArm = { 92, 0, -6 }, RightLowerArm = { 0, 0, 0 }, RightHand = { 6, 0, 0 },
			LeftUpperArm = { 22, 0, -12 }, LeftLowerArm = { 20, 0, 0 },
			UpperTorso = { -12, 22, 0 }, Head = { 6, -16, 0 },
		}) },
		{ Time = 0.25, Ease = "Out", Poses = pose({ -- the recoil
			RightUpperArm = { 86, 0, -4 }, RightLowerArm = { 14, 0, 0 }, RightHand = { -10, 0, 0 },
			LeftUpperArm = { 26, 0, -14 }, LeftLowerArm = { 22, 0, 0 },
			UpperTorso = { -8, 16, 0 }, Head = { 4, -12, 0 },
		}) },
		{ Time = 0.5, Ease = "Out", Poses = pose({}) },
	},
	ThrustLow = {
		{ Time = 0, Ease = "Out", Poses = pose({}) },
		{ Time = 0.12, Ease = "In", Poses = pose({
			RightUpperArm = { 52, 0, -12 }, RightLowerArm = { 62, 0, 0 }, RightHand = { -34, 0, 0 },
			LeftUpperArm = { 58, 0, -28 }, LeftLowerArm = { 32, 0, 0 },
			UpperTorso = { 6, -12, 0 }, Head = { 2, 10, 0 },
		}) },
		{ Time = 0.18, Ease = "Out", Poses = pose({ -- the thrust, aimed a little lower
			RightUpperArm = { 86, 0, -4 }, RightLowerArm = { 0, 0, 0 }, RightHand = { 0, 0, 0 },
			LeftUpperArm = { 20, 0, -12 }, LeftLowerArm = { 20, 0, 0 },
			UpperTorso = { -16, 20, 0 }, Head = { 9, -14, 0 },
		}) },
		{ Time = 0.25, Ease = "Out", Poses = pose({
			RightUpperArm = { 82, 0, -2 }, RightLowerArm = { 12, 0, 0 }, RightHand = { -6, 0, 0 },
			LeftUpperArm = { 24, 0, -14 }, LeftLowerArm = { 22, 0, 0 },
			UpperTorso = { -11, 14, 0 }, Head = { 6, -10, 0 },
		}) },
		{ Time = 0.5, Ease = "Out", Poses = pose({}) },
	},
	-- the spear's legs: a short lunge, the front knee bending and the body going forward and down
	Lunge = {
		{ Time = 0, Ease = "Out", Poses = legs({ 0, 0, 0 }, {}) },
		{ Time = 0.18, Ease = "Out", Poses = legs({ 0, -0.28, -0.3 }, { { -10, 0, 0 }, { -18, 0, 0 }, { 14, 0, 0 }, { 30, 0, 0 }, { -40, 0, 0 }, { 12, 0, 0 } }) },
		{ Time = 0.5, Ease = "Out", Poses = legs({ 0, 0, 0 }, {}) },
	},
}

-- Weightier swings for the bigger tools (docs/GAME_DESIGN.md, "How each family swings"). The same moves, never a
-- different one: tiers 1-10 swing as their family; 11-13 a stronger step (the same animations, a stronger camera nudge
-- and impact burst); 14-18 the family's Heavy swing: its own animations (each variant and the dip, "<Name>Heavy",
-- made from the family's poses below), the time stretched (Stretch) with a hang at the top of the wind-up (Hang), the
-- wind-up reaching further back and round (WindUp: each joint's turn from the hold, times this), the strike and the dip
-- a little deeper (Strike), a stronger nudge (none with reduced effects: Effects.Nudge) and a bigger impact burst. Its
-- MaxSpeed grows with its length, so the quickest swing is as quick as the family's: tapping speed never changes, and
-- tapping faster than a swing cuts into it (PickSwing), never queueing.
SwingConfig.Weights = {
	Strong = { FromTier = 11, Nudge = 1.3, Impact = 1.25 },
	Heavy = { FromTier = 14, Stretch = 1.18, Hang = 0.07, WindUp = 1.25, Strike = 1.1, Nudge = 1.6, NudgeSeconds = 1.25,
		Impact = { Chips = 1.6, ChipSize = 1.2, Sparks = 1.4 }, MaxNudge = 0.45 },
}

local function scaledPoses(poses, hold, k: number)
	if k == 1 then
		return poses
	end
	local out = {}
	for part, entry in poses do
		local base = hold[part] or { 0, 0, 0 }
		local scaled = { base[1] + (entry[1] - base[1]) * k, base[2] + (entry[2] - base[2]) * k, base[3] + (entry[3] - base[3]) * k }
		if entry.Move then
			scaled.Move = { entry.Move[1] * k, entry.Move[2] * k, entry.Move[3] * k }
		end
		out[part] = scaled
	end
	return out
end

-- The heavy version of a family's animation: the same keyframes, stretched, with the hang and the deeper turns.
local function heavyFrames(frames, family)
	local w = SwingConfig.Weights.Heavy
	local hold = frames[1].Poses
	local out = {}
	local topIndex = 1 -- (the last wind-up keyframe: the top, where the hang goes)
	for index, frame in frames do
		if frame.Time > 0 and frame.Time <= family.WindUpEnd + 1e-6 then
			topIndex = index
		end
	end
	for index, frame in frames do
		local t = frame.Time
		local time = if t <= family.WindUpEnd + 1e-6 then t * w.Stretch else t * w.Stretch + w.Hang
		local k = 1
		if t > 0 and t <= family.WindUpEnd + 1e-6 then
			k = w.WindUp
		elseif math.abs(t - family.ImpactAt) < 1e-6 then
			k = w.Strike
		end
		table.insert(out, { Time = time, Ease = frame.Ease, Poses = scaledPoses(frame.Poses, hold, k) })
		if index == topIndex and topIndex > 1 then -- the hang: a breath held at the top, easing into the strike
			table.insert(out, { Time = time + w.Hang, Ease = "In", Poses = scaledPoses(frame.Poses, hold, w.WindUp * 1.03) })
			out[#out - 1].Ease = "Out"
		end
	end
	return out
end

-- A dip's heavy version on a family's heavy timing (lowest at its strike, a little deeper).
local function heavyDip(frames, family)
	local w = SwingConfig.Weights.Heavy
	local hold = frames[1].Poses
	local out = {}
	for _, frame in frames do
		local t = frame.Time
		local time = if t <= family.WindUpEnd + 1e-6 then t * w.Stretch else t * w.Stretch + w.Hang
		if math.abs(t - family.ImpactAt) < 0.02 then -- (a shared dip's low point sits near each family's strike)
			time = family.ImpactAt * w.Stretch + w.Hang
		end
		local k = if t > 0 and t < frames[#frames].Time then w.Strike else 1
		table.insert(out, { Time = time, Ease = frame.Ease, Poses = scaledPoses(frame.Poses, hold, k) })
	end
	return out
end

-- Each family's phase boundaries as its poses were authored ({ 0, wind-up end, contact, end }), before any tuning.
local function boundaries(phases)
	local contact = phases.WindUp + phases.Strike
	return { 0, phases.WindUp, contact, contact + phases.FollowThrough }
end
local AUTHORED_AT = {}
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
		table.insert(out, { Time = retimeTime(frame.Time, from, to), Ease = frame.Ease, Poses = frame.Poses, Markers = frame.Markers })
	end
	return out
end

-- Works out every swing from the tunable numbers: each family's times from its Phases, its variants' poses retimed to
-- them, the Heavy (tiers 14-18) and Strong (11-13) swings. Run at load (after SwingTuning) and by the Swing Lab after
-- each change.
function SwingConfig.Rebuild()
	local R15 = {}
	for name, frames in AUTHORED do
		R15[name] = frames -- (the dips keep their own timing)
	end
	for familyName, family in SwingConfig.Families do
		local at = boundaries(family.Phases)
		family.WindUpEnd, family.ImpactAt, family.Length = at[2], at[3], at[4]
		for _, variant in family.Variants do
			R15[variant] = retime(AUTHORED[variant], AUTHORED_AT[familyName], at)
		end
	end
	SwingConfig.R15 = R15
	for familyName, family in SwingConfig.Families do
		family.Heavy, family.Strong = nil, nil
		local w = SwingConfig.Weights.Heavy
		local heavy = table.clone(family)
		heavy.Length = family.Length * w.Stretch + w.Hang
		heavy.WindUpEnd = family.WindUpEnd * w.Stretch + w.Hang
		heavy.ImpactAt = family.ImpactAt * w.Stretch + w.Hang
		heavy.MaxSpeed = family.MaxSpeed * heavy.Length / family.Length
		heavy.Nudge = { Strength = math.min(family.Nudge.Strength * w.Nudge, w.MaxNudge), Seconds = family.Nudge.Seconds * w.NudgeSeconds }
		heavy.Impact = { Chips = family.Impact.Chips * w.Impact.Chips, ChipSize = family.Impact.ChipSize * w.Impact.ChipSize,
			Sparks = family.Impact.Sparks * w.Impact.Sparks }
		heavy.Variants = {}
		for _, variant in family.Variants do
			table.insert(heavy.Variants, variant .. "Heavy")
			R15[variant .. "Heavy"] = heavyFrames(R15[variant], family)
		end
		heavy.Dip = familyName .. "DipHeavy"
		-- (the dip's length: the family's, stretched; a dip that's longer or shorter than its family keeps its own end)
		R15[heavy.Dip] = heavyDip(R15[family.Dip], family)
		heavy.Weight = "Heavy"
		family.Heavy = heavy
		local strong = table.clone(family)
		strong.Heavy = nil
		strong.Nudge = { Strength = family.Nudge.Strength * SwingConfig.Weights.Strong.Nudge, Seconds = family.Nudge.Seconds }
		strong.Impact = { Chips = family.Impact.Chips * SwingConfig.Weights.Strong.Impact,
			ChipSize = family.Impact.ChipSize * SwingConfig.Weights.Strong.Impact, Sparks = family.Impact.Sparks * SwingConfig.Weights.Strong.Impact }
		strong.Weight = "Strong"
		family.Strong = strong
		family.Weight = "Normal"
	end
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
	-- store-assets/animations/upload_manifest.json (group 921449746)
	R15 = {
		Overhead = 106668462275845, FromLeft = 110464574897720, FromRight = 111143080137346, Dip = 127243049876513,
		Slam = 112147726668578, SlamRight = 82847729121210, HammerDip = 123411023403962,
		ChopLeft = 80435661491688, ChopRight = 98358725240018,
		SlashRight = 88181411707133, SlashLeft = 119961855935717, SlashOverhead = 125195537816817,
		Thrust = 76853346354718, ThrustLow = 73611655188843, Lunge = 86353792297686,
		-- the heavy swings (tiers 14-18, SwingConfig.Weights.Heavy)
		OverheadHeavy = 137757208601765, FromLeftHeavy = 135264788331861, FromRightHeavy = 136339775105288,
		PickDipHeavy = 122823116003642, SlamHeavy = 71062875584512, SlamRightHeavy = 73342963324894,
		HammerDipHeavy = 138839439532047, ChopLeftHeavy = 122855098719747, ChopRightHeavy = 123696771368202,
		AxeDipHeavy = 97317755810212, SlashRightHeavy = 130658263772823, SlashLeftHeavy = 107713744184930,
		SlashOverheadHeavy = 73633798246627, SwordDipHeavy = 125047350906887, ThrustHeavy = 94581749513310,
		ThrustLowHeavy = 133898367206247, SpearDipHeavy = 98349034767414,
	},
}

-- A family's swing (UpgradeConfig.Tools[tier].Family), the Pick for an unknown one.
function SwingConfig.Family(name: string?)
	return SwingConfig.Families[name or "Pick"] or SwingConfig.Families.Pick
end

-- The swing a tool of this family and tier plays: the family's own (tiers 1-10), its Strong step (11-13) or its Heavy
-- swing (14-18).
function SwingConfig.Swing(name: string?, tier: number?)
	local family = SwingConfig.Family(name)
	tier = tier or 1
	if tier >= SwingConfig.Weights.Heavy.FromTier then
		return family.Heavy
	elseif tier >= SwingConfig.Weights.Strong.FromTier then
		return family.Strong
	end
	return family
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

-- How fast to play a swing that starts `sinceLast` seconds after the previous one began: normal speed for an
-- unhurried tap, faster (up to the family's MaxSpeed) when taps come quicker than a full swing.
function SwingConfig.SpeedFor(family, sinceLast: number?): number
	if not sinceLast or sinceLast >= family.Length then
		return 1
	end
	return math.clamp(family.Length / math.max(sinceLast, 0.01), 1, family.MaxSpeed)
end

-- The Swing Lab (SwingLab.client, Studio only: SWING_SPEC section 12) tunes these numbers live; its Save goes through
-- tools/swing_lab_save.py into SwingTuning.Values ({ [Path] = value }), applied here at load. Each entry: Path (into
-- SwingConfig, dots between keys; "%s" is the family's name for a per-family number), Group and Label (the Lab's
-- slider), Min, Max, Step, Unit ("s" shows as ms; "x" a factor; "studs"; "" a plain number), Poses (the change moves
-- the poses: the Lab rebuilds the animations it plays).
local TUNABLES = {
	{ Path = "Families.%s.Phases.WindUp", Group = "Timing", Label = "wind-up", Min = 0.015, Max = 0.4, Step = 0.005, Unit = "s", Poses = true },
	{ Path = "Families.%s.Phases.Strike", Group = "Timing", Label = "strike", Min = 0.015, Max = 0.2, Step = 0.005, Unit = "s", Poses = true },
	{ Path = "Families.%s.Phases.FollowThrough", Group = "Timing", Label = "follow-through", Min = 0.1, Max = 0.8, Step = 0.01, Unit = "s", Poses = true },
	{ Path = "FadeIn", Group = "Timing", Label = "blend in", Min = 0.02, Max = 0.1, Step = 0.005, Unit = "s" },
	{ Path = "Families.%s.Nudge.Strength", Group = "Hit", Label = "camera nudge", Min = 0, Max = 1, Step = 0.01, Unit = "studs" },
	{ Path = "Families.%s.Nudge.Seconds", Group = "Hit", Label = "nudge time", Min = 0.03, Max = 0.3, Step = 0.01, Unit = "s" },
	{ Path = "Families.%s.Impact.Chips", Group = "Hit", Label = "chip count", Min = 0.5, Max = 3, Step = 0.05, Unit = "x" },
	{ Path = "Families.%s.Impact.ChipSize", Group = "Hit", Label = "chip size", Min = 0.5, Max = 2, Step = 0.05, Unit = "x" },
	{ Path = "Families.%s.Impact.Sparks", Group = "Hit", Label = "sparks", Min = 0.5, Max = 3, Step = 0.05, Unit = "x" },
	{ Path = "Trail.Lifetime", Group = "Trail", Label = "lifetime", Min = 0.02, Max = 0.3, Step = 0.01, Unit = "s" },
	{ Path = "Trail.Transparency.1", Group = "Trail", Label = "start transparency", Min = 0, Max = 1, Step = 0.05, Unit = "" },
	{ Path = "Trail.WidthScale.1", Group = "Trail", Label = "width", Min = 0.5, Max = 2, Step = 0.05, Unit = "x" },
	{ Path = "Families.%s.MaxSpeed", Group = "Rhythm", Label = "fastest playback", Min = 1, Max = 4, Step = 0.1, Unit = "x" },
	{ Path = "Rhythm.BufferSize", Group = "Rhythm", Label = "click buffer", Min = 0, Max = 3, Step = 1, Unit = "" },
	{ Path = "Rhythm.BufferMaxAge", Group = "Rhythm", Label = "buffer age", Min = 0.1, Max = 0.6, Step = 0.01, Unit = "s" },
	{ Path = "Weights.Strong.Nudge", Group = "Weight", Label = "strong (11-13): nudge", Min = 1, Max = 2, Step = 0.05, Unit = "x" },
	{ Path = "Weights.Strong.Impact", Group = "Weight", Label = "strong (11-13): impact", Min = 1, Max = 2, Step = 0.05, Unit = "x" },
	{ Path = "Weights.Heavy.Stretch", Group = "Weight", Label = "heavy (14-18): stretch", Min = 1, Max = 1.6, Step = 0.01, Unit = "x", Poses = true },
	{ Path = "Weights.Heavy.Hang", Group = "Weight", Label = "heavy: hang at the top", Min = 0, Max = 0.15, Step = 0.005, Unit = "s", Poses = true },
	{ Path = "Weights.Heavy.WindUp", Group = "Weight", Label = "heavy: wind-up reach", Min = 1, Max = 1.6, Step = 0.01, Unit = "x", Poses = true },
	{ Path = "Weights.Heavy.Strike", Group = "Weight", Label = "heavy: strike depth", Min = 1, Max = 1.3, Step = 0.01, Unit = "x", Poses = true },
	{ Path = "Weights.Heavy.Nudge", Group = "Weight", Label = "heavy: nudge", Min = 1, Max = 2.5, Step = 0.05, Unit = "x" },
}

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
		entry.Family = family or nil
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
for name, id in SwingTuning.AnimationIds or {} do
	SwingConfig.AnimationIds.R15[name] = id -- (an animation rebuilt from tuned poses: its new upload)
end
local skipped = SwingConfig.Apply(SwingTuning.Values or {})
if #skipped > 0 then
	warn("[Swing] SwingTuning has numbers SwingConfig doesn't tune (left out): " .. table.concat(skipped, ", "))
end

return SwingConfig
