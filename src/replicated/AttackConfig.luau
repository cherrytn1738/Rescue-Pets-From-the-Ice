--[[
AttackConfig: how every building physically attacks its plot's ice block (docs/GAME_DESIGN.md, "Buildings in detail":
"How each building attacks"). Client-side visuals only: they follow the server's building damage (the plot's Block
attribute BuildingsOn, IceBlockService) and change nothing the server decides. Read by BuildingAttacks (client),
AttackRules (pure rules) and tests/BuildingAttacks.spec.luau.

 * Buildings[id]:
     Kind      how it attacks: Peck (a pick on a spring), Glow (a warm light melting a spot), Chisel (a row of chisels
               hammering in turn), Drill (a bit boring up into the underside), Swing (a wrecking ball), Stream (a jet of
               fire), Arc (a lava jet arcing out of the ground), Beam (focused sunlight)
     Interval  seconds between attacks: { with 1 copy, with Rules.SpeedCap copies or more } (its own rhythm: picks
               fast, the crane slow, the beam steady)
     Strikes   hits per attack (each a chip burst; the first plays the sound, the others RepeatDb quieter or none)
     Height    where it strikes, as a share of the face's height (Rules.Soft.MaxHeight while the block waits for the
               player's final blow)
     Faces     which of the block's faces it can strike: "Sides" (the four upright faces) or "SidesTop" (the top too)
     Mark      the small mark it leaves where it lands (Marks below)
     Jolt      how far the block is pushed on a heavy hit, studs (0: none)
     Sound     its AudioConfig.Sfx cue, Db its level (dB from AudioConfig.Swing.Reference, like the swing's: a tap's
               impact is -4), RepeatDb (the attack's later strikes; nil: silent), Thump (the soft low thump under it)
     Fly       the station's own working parts that fly to the block at tiers 1-4, by their names without the
               "<Id>T<tier>" and "U<n>" prefixes (the station's copy and its upgrade sets' copies all go); a tier may
               name an A and a B set (two picks or bits, Work and Work2: they take turns). Tier 5 (a dark tower, its
               parts merged) and a stand-in build their own actor (BuildingAttacks: Actors).
     Aim       the station's own parts that turn towards the strike at tiers 1-4 (the lamp's head, the turret's gun, the
               mirror), named like Fly: hidden while a copy of them turns about their middle, at most Rules.AimDegrees.
               The turret (the weighty pilot) turns its A parts about a real pivot instead: Yaw (parts that only turn
               about the vertical: the mount, the turret ring) and Axis, where the pivot is: { Attachment = name } or
               { Part = name } (the vertical through it; the pivot is where the barrel's line back from Work meets it),
               or { Centre = name } (a floating part turning about its own middle); YawMax (degrees) caps its turn
     Rig       the crane (the weighty pilot), tiers 1-5: its long boom reaches over the block, so its ball hits the
               face still on its cable. Slew: the parts that turn with the boom (the boom and the superstructure on its
               turntable, tower or shoulder) about the vertical through the station's SlewAxis attachment; Swing: the
               ball (its upgrades' balls) and a rope, swinging rigidly on the cable about the Pivot attachment (the
               boom's tip); Chain: the chain's meshes, hidden while it swings link by link: Links copies of its first link
               (Link) along the cable; Back: how far (degrees) the ball is swung back; BoomRadius: the boom's thickness
               (studs, from its BoomHeel attachment to the Pivot), for your camera's view (Timings.Swing OcclusionFade)
     Whoosh    the cue played as the strike starts (the crane's drop, the turret's shot), WhooshDb its level; Sound is
               then the impact at contact
     Tuned     its sound is tuned to the Rhythm Streak's C major (a note, a chord): it only ever plays at
               Rules.Sound.TunedSpeed (octaves and fourths that stay in C major), never TierSpeed
     Tiers[1..5]  the look at each tier: Colour (the attack's main colour: flash, beam, flame, lava, sparks), Light
               (its hot core), Line (the spring, rope or chain from the station to a flying part: Colour, Width, Glow),
               Signature (with the building's 5th upgrade, tiers 1-4: its signature colours)
 * TierScale: every attack grows with the look; the dark tower's at tower scale.
 * Marks: what a hit leaves (a chip, a melt spot, a scorch, a burn), fading over Life seconds.
 * Rules: rhythm and speed caps, distances, caps (marks, sounds, impacts), faded stations, the soft attacks while the
   block waits for the final blow, the fence, other plots.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)

local AttackConfig = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

AttackConfig.Kinds = { "Peck", "Glow", "Chisel", "Drill", "Swing", "Stream", "Arc", "Beam" }
AttackConfig.TierScale = { 1, 1.15, 1.3, 1.5, 2.4 } -- Scrappy, Workshop, Frost-tech, Enchanted, the dark tower

local ROPE = { Colour = rgb(150, 110, 70), Width = 0.2, Glow = 0 }
local BRASS = { Colour = rgb(205, 160, 70), Width = 0.24, Glow = 0 }
local ICE_CHIP = rgb(225, 242, 255)

local function dark(id)
	local accent = EffectsConfig.Accents[id]
	return { Colour = accent.Main, Light = accent.Light, Deep = accent.Deep,
		Line = { Colour = accent.Main, Width = 0.5, Glow = 0.8 } }
end

AttackConfig.Buildings = {
	IcePickPost = {
		Kind = "Peck", Interval = { 2.2, 0.9 }, Strikes = 2, Height = 0.5, Faces = "Sides", Mark = "Chip", Jolt = 0,
		Sound = "AttackIcePickPost", Db = -22, RepeatDb = -25, Thump = false,
		Fly = {
			[1] = { A = { "Pick", "PickA", "PickAGlow" } },
			[2] = { A = { "Arm", "PickA", "PickAGlow" } },
			[3] = { A = { "PickA", "PickAGlow" }, B = { "PickB", "PickBGlow" } },
			[4] = { A = { "PickA", "PickAGlow" }, B = { "PickB", "PickBGlow" } },
		},
		Tiers = {
			{ Colour = ICE_CHIP, Light = rgb(255, 255, 255), Line = ROPE },
			{ Colour = ICE_CHIP, Light = rgb(255, 230, 160), Line = BRASS },
			{ Colour = rgb(120, 220, 255), Light = rgb(210, 245, 255), Line = { Colour = rgb(110, 215, 255), Width = 0.26, Glow = 0.6 } },
			{ Colour = rgb(160, 242, 255), Light = rgb(230, 250, 255), Line = { Colour = rgb(160, 242, 255), Width = 0.3, Glow = 0.8 } },
			dark("IcePickPost"),
		},
	},
	HeatLamp = {
		Kind = "Glow", Interval = { 2.4, 1.2 }, Strikes = 1, Height = 0.5, Faces = "Sides", Mark = "Melt", Jolt = 0,
		Sound = "AttackHeatLamp", Db = -21, Thump = false, Tuned = true,
		Aim = {
			[1] = { A = { "Lantern", "LanternGlow", "Reflector" } },
			[2] = { A = { "LampHead", "LampHeadGlow" } },
			[3] = { A = { "Head", "HeadGlow" } },
			[4] = { A = { "Lens", "LensGlow" } },
		},
		Tiers = {
			{ Colour = rgb(255, 150, 60), Light = rgb(255, 215, 140) },
			{ Colour = rgb(255, 170, 70), Light = rgb(255, 230, 160) },
			{ Colour = rgb(60, 165, 255), Light = rgb(170, 230, 255) },
			{ Colour = rgb(255, 165, 40), Light = rgb(255, 235, 150) },
			dark("HeatLamp"),
		},
		Signature = { Colour = rgb(255, 210, 120), Light = rgb(255, 252, 235) }, -- white-hot sun bulb
	},
	ChiselMill = {
		Kind = "Chisel", Interval = { 2.8, 1.3 }, Strikes = 3, Height = 0.32, Faces = "Sides", Mark = "Chip", Jolt = 0,
		Sound = "AttackChiselMill", Db = -22, RepeatDb = -25, Thump = false, Tuned = true,
		Fly = {
			[1] = { A = { "Chisels", "ChiselsGlow" } },
			[2] = { A = { "Chisels", "ChiselsGlow" } },
			[3] = { A = { "Chisels", "ChiselsGlow" } },
			[4] = { A = { "Chisels", "ChiselsGlow", "ChiselRunesGlow" } },
		},
		Tiers = {
			{ Colour = ICE_CHIP, Light = rgb(255, 255, 255), Line = ROPE },
			{ Colour = ICE_CHIP, Light = rgb(255, 225, 150), Line = BRASS },
			{ Colour = rgb(90, 200, 255), Light = rgb(200, 240, 255), Line = { Colour = rgb(90, 200, 255), Width = 0.34, Glow = 0.7 } },
			{ Colour = rgb(150, 230, 255), Light = rgb(225, 250, 255), Line = { Colour = rgb(150, 230, 255), Width = 0.4, Glow = 0.8 } },
			dark("ChiselMill"),
		},
	},
	IceDrill = {
		Kind = "Drill", Interval = { 3.2, 1.6 }, Strikes = 3, Height = 0.1, Faces = "Sides", Mark = "Bore", Jolt = 0,
		Sound = "AttackIceDrill", Db = -21, Thump = false,
		Fly = {
			[1] = { A = { "BitA" } },
			[2] = { A = { "BitA", "BitAGlow" } },
			[3] = { A = { "BitA", "BitAGlow" }, B = { "BitB", "BitBGlow" } },
			[4] = { A = { "BitA", "BitAGlow", "BitACollar", "BitACollarGlow", "BitRing", "BitRingGlow" } },
		},
		Tiers = {
			{ Colour = ICE_CHIP, Light = rgb(255, 255, 255) },
			{ Colour = ICE_CHIP, Light = rgb(255, 220, 150) },
			{ Colour = rgb(60, 165, 255), Light = rgb(190, 230, 255) },
			{ Colour = rgb(130, 175, 255), Light = rgb(215, 230, 255) },
			dark("IceDrill"),
		},
	},
	WreckingCrane = {
		Kind = "Swing", Interval = { 4.8, 2.6 }, Strikes = 1, Height = 0.45, Faces = "Sides", Mark = "Crater", Jolt = 0.4,
		Sound = "AttackWreckingCrane", Db = -17, Thump = true, Whoosh = "AttackWhooshCrane", WhooshDb = -23,
		Rig = {
			-- a wooden derrick: the long pole boom turns on the mast's post (the mast, the winch and the junk stay); the
			-- ball on its rope
			[1] = { Slew = { "Boom" }, Swing = { "Ball", "BallGlow", "Cable" }, Back = 34, BoomRadius = 0.7 },
			-- a steam crane: everything on the turntable turns (the deck stays); an iron chain
			[2] = { Slew = { "Turntable", "Cab", "CabGlow", "Boiler", "Counterweight", "CounterweightGlow", "Gantry", "Boom", "Pulley1", "Pulley2",
				"Lamp1", "Lamp1Glow", "Lamp2", "Lamp2Glow" }, Swing = { "Ball", "BallGlow" }, Chain = { "Chain", "Link" }, Link = { "Link" }, Links = 9,
				Back = 32, BoomRadius = 1.1 },
			-- a tower crane: the cab, the jib and the boom turn on top of the tower; a glowing chain
			[3] = { Slew = { "Cab", "CabGlow", "Jib", "JibGlow", "Boom", "BoomGlow", "Pulley1", "Counterweight", "CounterweightGlow",
				"Lamp1", "Lamp1Glow", "Lamp2", "Lamp2Glow" }, Swing = { "Ball", "BallGlow" }, Chain = { "ChainGlow", "LinkGlow" }, Link = { "LinkGlow" },
				Links = 10, Back = 30, BoomRadius = 1.2 },
			-- the floating arm turns on its orb shoulder (the columns and the dais stay); a rune chain
			[4] = { Slew = { "Shoulder", "Boom", "BoomGlow", "Pulley1", "Counterweight", "CounterweightGlow", "Lamp2", "Lamp2Glow" },
				Swing = { "Ball", "BallGlow" }, Chain = { "ChainGlow", "LinkGlow" }, Link = { "LinkGlow" }, Links = 10, Back = 28, BoomRadius = 1.1 },
			-- the Dread Crane: the spiked iron arm turns on its collar (the fortress stays); a black chain, the spiked ball
			[5] = { Slew = { "Boom", "BoomGlow" }, Swing = { "Ball", "BallGlow", "Better", "BetterGlow", "SignatureBallGlow" }, Chain = { "Chain", "Link" },
				Link = { "Link" }, Links = 18, Back = 24, BoomRadius = 2.2 },
		},
		Tiers = {
			{ Colour = ICE_CHIP, Light = rgb(255, 255, 255) },
			{ Colour = ICE_CHIP, Light = rgb(255, 225, 150) },
			{ Colour = rgb(110, 215, 255), Light = rgb(210, 245, 255) },
			{ Colour = rgb(255, 250, 150), Light = rgb(255, 255, 220) },
			dark("WreckingCrane"),
		},
	},
	FlamethrowerTurret = {
		Kind = "Stream", Interval = { 3.0, 1.6 }, Strikes = 3, Height = 0.42, Faces = "SidesTop", Mark = "Scorch", Jolt = 0,
		Sound = "AttackFlamethrowerTurretHit", Db = -22, RepeatDb = -27, Thump = false,
		Whoosh = "AttackFlamethrowerTurret", WhooshDb = -21,
		Aim = {
			-- a torch in an iron fork: it pitches on the fork's pin (Gear1) and turns a little on the post
			[1] = { A = { "Torch", "Head", "FlameGlow", "Nozzle", "NozzleGlow", "Pilot", "PilotGlow", "Plasma", "PlasmaGlow", "Gear1" },
				Yaw = {}, Axis = { Attachment = "Gear1" }, YawMax = 12 },
			-- a brass gun on a trunnion: the mount turns, the gun pitches in its yoke
			[2] = { A = { "Gun", "FlameGlow", "Nozzle", "NozzleGlow", "Pilot", "PilotGlow", "Plasma", "PlasmaGlow" },
				Yaw = { "Mount", "Gear1" }, Axis = { Part = "Mount" } },
			-- a crystal cannon: the turret turns on its pedestal, the cannon pitches between its cheeks
			[3] = { A = { "Cannon", "CannonGlow", "CannonCoilsGlow", "CannonFins", "CannonFinsGlow", "Chamber", "ChamberGlow", "FlameGlow",
				"Nozzle", "NozzleGlow", "Pilot", "PilotGlow", "Plasma", "PlasmaGlow" },
				Yaw = { "Turret", "TurretGlow", "Lamp1", "Lamp1Glow", "Lamp2", "Lamp2Glow" }, Axis = { Part = "Turret" } },
			-- a floating golden horn: it turns about its own middle
			[4] = { A = { "Horn", "HornGlow", "HornRing", "HornRingGlow", "FlameGlow", "Nozzle", "NozzleGlow", "Pilot", "PilotGlow", "Plasma", "PlasmaGlow" },
				Yaw = {}, Axis = { Centre = "Horn" } },
		},
		Tiers = {
			{ Colour = rgb(255, 120, 30), Light = rgb(255, 215, 120) },
			{ Colour = rgb(255, 135, 35), Light = rgb(255, 225, 140) },
			{ Colour = rgb(60, 120, 255), Light = rgb(175, 225, 255) },
			{ Colour = rgb(200, 80, 255), Light = rgb(255, 190, 110) },
			dark("FlamethrowerTurret"),
		},
		Signature = { Colour = rgb(190, 90, 255), Light = rgb(245, 235, 255) }, -- white-purple plasma
	},
	LavaPump = {
		Kind = "Arc", Interval = { 3.6, 2.0 }, Strikes = 1, Height = 0.75, Faces = "SidesTop", Mark = "Burn", Jolt = 0.18,
		Sound = "AttackLavaPump", Db = -19, Thump = true,
		Tiers = {
			{ Colour = rgb(225, 70, 10), Light = rgb(255, 165, 40) },
			{ Colour = rgb(230, 80, 15), Light = rgb(255, 175, 50) },
			{ Colour = rgb(235, 90, 20), Light = rgb(255, 190, 70) },
			{ Colour = rgb(240, 110, 20), Light = rgb(255, 210, 90) },
			dark("LavaPump"),
		},
	},
	SunMirrorTower = {
		Kind = "Beam", Interval = { 3.0, 2.0 }, Strikes = 3, Height = 0.6, Faces = "SidesTop", Mark = "Sear", Jolt = 0.12,
		Sound = "AttackSunMirrorTower", Db = -20, Thump = true, Tuned = true,
		Aim = {
			[1] = { A = { "Shield", "ShieldGlow", "PolishedMirror", "PolishedMirrorGlow" } },
			[2] = { A = { "Mirror", "MirrorGlow", "MirrorFork", "PolishedMirror", "PolishedMirrorGlow" } },
			[3] = { A = { "Mirror", "MirrorGlow", "PolishedMirror", "PolishedMirrorGlow" } },
			[4] = { A = { "Mirror", "MirrorGlow", "MirrorRing", "MirrorRingGlow", "PolishedMirror", "PolishedMirrorGlow" } },
		},
		Tiers = {
			{ Colour = rgb(255, 225, 140), Light = rgb(255, 250, 215) },
			{ Colour = rgb(255, 230, 160), Light = rgb(255, 252, 230) },
			{ Colour = rgb(150, 225, 255), Light = rgb(235, 250, 255) },
			{ Colour = rgb(255, 205, 90), Light = rgb(255, 245, 200) },
			dark("SunMirrorTower"),
		},
		Signature = { Rainbow = true }, -- the rainbow beam
	},
}
AttackConfig.Buildings.SunMirrorTower.Tiers[5].Rim = rgb(150, 60, 255) -- (the eclipse's dark-energy edge)

-- What a hit leaves on the ice: Colour (and To: the colour it fades to), Material, Transparency at the start, Size
-- (studs, x the attack's scale), Life (seconds to fade out).
AttackConfig.Marks = {
	Chip = { Colour = rgb(235, 246, 255), Material = Enum.Material.SmoothPlastic, Transparency = 0.15, Size = 0.9, Life = 2.5 },
	Crater = { Colour = rgb(215, 236, 252), Material = Enum.Material.SmoothPlastic, Transparency = 0.1, Size = 2.2, Life = 3 },
	Bore = { Colour = rgb(170, 205, 240), Material = Enum.Material.SmoothPlastic, Transparency = 0.15, Size = 1.1, Life = 3 },
	Melt = { Colour = rgb(150, 210, 255), Material = Enum.Material.Glass, Transparency = 0.3, Size = 1.7, Life = 3.5 },
	Scorch = { Colour = rgb(70, 52, 45), Material = Enum.Material.SmoothPlastic, Transparency = 0.25, Size = 1.8, Life = 3.5 },
	Burn = { Colour = rgb(255, 120, 25), To = rgb(120, 30, 10), Material = Enum.Material.Neon, Transparency = 0.05, Size = 1.5, Life = 3 },
	Sear = { Colour = rgb(255, 240, 170), To = rgb(255, 120, 30), Material = Enum.Material.Neon, Transparency = 0.05, Size = 0.9, Life = 2.5 },
}

AttackConfig.Rules = {
	-- the rhythm: Interval[1] with 1 copy, Interval[2] from SpeedCap copies (a log scale between), each attack a little
	-- early or late (Jitter: a share of the interval), so the plot never strikes in step; the attack's own animation plays
	-- faster as the interval shortens, up to MaxSpeed
	SpeedCap = 100,
	MaxSpeed = 1.6,
	Jitter = 0.15,
	-- other players' plots: simplified attacks (the motion and a flash: no particles, marks or jolts) within
	-- OtherDistance studs of the camera, none beyond
	OtherDistance = 70,
	-- the sounds: your own plot at each building's Db; another plot OtherDb quieter, fading to nothing between
	-- FadeFrom and FadeTo studs from the camera. At most MaxAtOnce building sounds play together on your plot (one
	-- lasts about Length seconds) and OtherMaxAtOnce from everyone else's; none closer than MinGap to the last of the
	-- same building; within QuietAfterTap seconds of your own tap DuckDb quieter, so a building never covers a tap
	-- A higher tier sounds deeper and fuller: TierSpeed (playback speed by tier; the Scrappy a little brighter, the dark
	-- tower lowest), TunedSpeed for a Tuned sound (C stays C at 1; 0.7492 = a fourth down, so a C major sound plays in G,
	-- still inside C major). ThumpDb: the soft low thump under a heavy hit.
	Sound = { OtherDb = -9, FadeFrom = 20, FadeTo = 60, MaxAtOnce = 3, OtherMaxAtOnce = 1, Length = 0.3, MinGap = 0.12,
		QuietAfterTap = 0.15, DuckDb = -6, ThumpDb = -18, Thump = "AttackThump",
		TierSpeed = { 1.06, 1, 0.96, 0.92, 0.85 }, TunedSpeed = { 1, 1, 1, 1, 0.7492 } },
	-- an aiming part (Aim) turns at most this far towards the strike (degrees)
	AimDegrees = 24,
	-- marks on the block: at most this many at once (the oldest goes first)
	Marks = { Own = 8, Reduced = 4, Other = 0 },
	-- impact particle bursts on your own block, at most this many a second (a busy plot never floods the screen)
	ImpactsPerSecond = 14,
	-- the jolt (Swing, Arc, Beam): the block pushed along the hit and back over Seconds; never within QuietAfterTap of your
	-- own tap (the tap's squash is the player's), never on a soft or faded attack, never on another plot
	Jolt = { Seconds = 0.22, QuietAfterTap = 0.3 },
	-- a faded station (a later building owned): its attacks Scale times smaller, Db quieter, Interval times slower
	Faded = { Scale = 0.6, Db = -7, Interval = 1.4 },
	-- while the block waits on its last sliver for the player's final blow (AwaitTap): attacks keep going, but soft:
	-- smaller, quieter, slower, low on the block (never near the TAP! prompt above it), no flash or jolt
	Soft = { Scale = 0.7, Db = -9, Interval = 1.7, MaxHeight = 0.45 },
	-- the fence ring (old Ice Pick Posts): a post now and then pecks lightly
	Fence = { Interval = { 2.6, 1.6 }, Db = -29, Scale = 0.7 },
	-- an attack's flash where it lands (reduced effects keep it): seconds, and its size x the attack's scale
	Flash = { Seconds = 0.14, Size = 1.6, Glint = 1.1, GlintSeconds = 0.09 }, -- (Glint: the weighty pilot's white glint at contact)
	-- in-flight attacks when the block goes away (a rescue, a reveal): they hurry home this many times faster
	Abort = 3,
}

-- Each kind's timeline at speed 1, seconds (AttackRules.Duration and StrikeTimes; faster with more copies, up to
-- Rules.MaxSpeed). Peck and Chisel: Out to the block, Strike per hit, Back home. Drill: Burrow along the ground, Rise
-- into the underside, Grind (the strikes), Sink. Swing: a pendulum (lands at the drop's end), below. Glow, Stream and
-- Beam first turn their lamp, gun or mirror towards the block (Aim). Glow: Rise (lands at its end), Hold, Fade. Stream:
-- Grow to the block, Blast (the strikes), Fade. Arc: Blobs of lava Spacing apart, each Fly seconds in the air (the
-- first lands at Fly), Tail. Beam: Focus, Burn (the strikes), Fade.
-- Swing (the Wrecking Crane) and Stream (the Flamethrower Turret) are the weighty pilot: anticipation, a fast strike, a
-- hit-stop at contact, a recoil that overshoots and settles; every time and curve below (AttackMotion: In, Out, InOut
-- powers; Settle and Wobble: Bounces half-swings past rest, Decay how fast they die away), each a Swing Lab slider
-- (Tunables, group "Building attacks: tuning").
AttackConfig.Timings = {
	Peck = { Out = 0.28, Strike = 0.13, Back = 0.34 },
	Chisel = { Out = 0.32, Strike = 0.14, Back = 0.36 },
	Drill = { Burrow = 0.4, Rise = 0.16, Grind = 0.55, Sink = 0.18 },
	Swing = {
		-- the boom turns to face the strike (InOut SlewPower) while the ball swings back; at most SlewMax degrees
		Slew = 0.34, SlewPower = 2.2, SlewMax = 30,
		-- anticipation: the ball swung back on its rigid cable to WindRoom of its tier's Back degrees (Rig), easing in and
		-- out (InOut WindPower), a breath at the top (Hang)
		WindUp = 0.3, WindRoom = 1, WindPower = 2.2, Hang = 0.06,
		-- the drop: a pendulum's quarter swing into the face in Drop seconds (still at the top, fastest at the face). The
		-- boom turns until the ball, hanging straight, is Gap studs from the face; it meets it ContactDepth of its reach in
		Drop = 0.11, Gap = 0.3, ContactDepth = 0.1,
		-- contact: the ball frozen HitStop seconds, squashed by Squash (at most 10%)
		HitStop = 0.07, Squash = 0.1,
		-- the rebound: off the face on its cable to Bounce of the wind-up's angle in Recoil seconds (fastest as it leaves),
		-- then to and fro, SettleSwings half-swings dying away (SettleDecay), at rest Settle seconds later
		Bounce = 0.5, Recoil = 0.32, Settle = 0.95, SettleSwings = 2, SettleDecay = 2.4,
		-- the boom turns back to rest SlewDelay after the hit, over SlewBack, past rest and back (Settle)
		SlewDelay = 0.08, SlewBack = 0.4, SlewBounces = 1.5, SlewDecay = 2.2,
		-- the chain (tiers 2-5) swings link by link: its bends sway at ChainFreq (Hz), damped by ChainDamping, pushed by
		-- every change of the ball's speed (ChainSway), at most ChainMax of its length
		ChainFreq = 2.6, ChainDamping = 0.22, ChainSway = 0.3, ChainMax = 0.22,
		-- a smear behind the ball as it drops, Smear seconds long
		Smear = 0.07,
		-- your own plot: the boom, its superstructure, rope and chain fade to OcclusionFade (LocalTransparencyModifier)
		-- while they would stand between your camera and the block, the TAP! prompt over it or a reveal, over FadeTime
		OcclusionFade = 0.8, FadeTime = 0.15,
		-- the whoosh's playback speed (the hammer's whoosh, lower and heavier)
		WhooshSpeed = 0.72,
	},
	Glow = { Aim = 0.2, Rise = 0.35, Hold = 0.4, Fade = 0.4 },
	Stream = {
		-- the gun turns to the strike and settles past it and back (Settle); at most YawMax and PitchMax degrees
		-- (the guns rest pointing 16-24 degrees down; the strike is about level: they lift 20-33 degrees to it)
		Aim = 0.24, AimBounces = 1.4, AimDecay = 2.6, YawMax = 28, PitchMax = 35,
		-- anticipation: the muzzle dips ChargeDegrees, slow then fast (In ChargePower), a glow growing in the nozzle
		Charge = 0.16, ChargeDegrees = 3, ChargePower = 2.2,
		-- the shot: the recoil kicks the muzzle up KickDegrees in Kick seconds (Out), and the fire's front travels to the
		-- block in Travel seconds (Out TravelPower)
		Kick = 0.045, KickDegrees = 7, Travel = 0.15, TravelPower = 1.4,
		-- contact: the stream and the gun hold HitStop seconds; then it blasts on for Blast seconds, its other strikes
		-- pulses of fire, each a smaller kick (PulseDegrees)
		HitStop = 0.05, Blast = 0.45, PulseDegrees = 3,
		-- each kick settles past rest and back over Settle (Wobble); the stream stops and its tail runs to the block in Cut;
		-- the gun turns back to rest over Return (Settle)
		Settle = 0.32, SettleBounces = 2.5, SettleDecay = 2.4, Cut = 0.12, Return = 0.36, ReturnBounces = 1.4, ReturnDecay = 2.8,
		-- the stream's width at the nozzle and at the block (studs, x the attack's scale); it leaves the nozzle along the
		-- barrel and bends to the block (Bend: its curve, a share of the distance), so a kick whips it
		WidthNozzle = 0.6, WidthBlock = 1.8, Bend = 0.3,
		-- the stream's look: how much each beam adds light (0: its own colour, which reads on snow by day; 1: light, which
		-- vanishes against snow and sky) and its see-through at the nozzle and at the block
		CoreGlow = 0.3, WideGlow = 0.1, CoreSee = 0.05, WideSee = 0.45,
	},
	Arc = { Fly = 0.5, Spacing = 0.045, Blobs = 7, Tail = 0.35 },
	Beam = { Aim = 0.22, Focus = 0.25, Burn = 1.0, Fade = 0.25 },
}

-- The bursts where an attack lands (your own plot with full effects only; at most Rules.ImpactsPerSecond a second):
-- Texture (EffectsConfig.Textures; Fallback while it isn't uploaded), Colour ("Chip", "Snow", "Steam", "Water", or the
-- attack's look: "Colour", "Light", "Flame" = Light to Colour), Count, Size { start, end } and Speed { min, max } (both
-- x the attack's scale), Lifetime, Spread (degrees), Gravity (studs/s^2, down; negative rises), Direction (from the
-- face: "Out", "Up", "Down", "Side"), LightEmission, Transparency { start, end }, Drag, Spin (degrees/s).
AttackConfig.Particles = {
	Chips = { Texture = "IceChip", Fallback = "Snowflake", Colour = "Chip", Count = 6, Size = { 0.55, 0.25 }, Lifetime = { 0.45, 0.8 },
		Speed = { 7, 12 }, Spread = 55, Gravity = 35, Spin = 300 },
	BigChips = { Texture = "IceChip", Fallback = "Snowflake", Colour = "Chip", Count = 14, Size = { 0.9, 0.35 }, Lifetime = { 0.5, 0.9 },
		Speed = { 9, 15 }, Spread = 70, Gravity = 35, Spin = 300 },
	Dust = { Texture = "Snowflake", Colour = "Chip", Count = 8, Size = { 0.45, 1.3 }, Lifetime = { 0.4, 0.7 }, Speed = { 8, 12 },
		Spread = 20, Gravity = 8, Direction = "Side", Transparency = { 0.2, 1 }, Drag = 3 },
	Puff = { Texture = "SmokePuff", Colour = "Snow", Count = 3, Size = { 1, 2.6 }, Lifetime = { 0.5, 0.8 }, Speed = { 2, 4 }, Spread = 60,
		Direction = "Up", Transparency = { 0.3, 1 }, Drag = 4 },
	Steam = { Texture = "SmokePuff", Colour = "Steam", Count = 4, Size = { 0.8, 2.8 }, Lifetime = { 0.8, 1.3 }, Speed = { 2, 4 },
		Spread = 25, Gravity = -3, Direction = "Up", Transparency = { 0.35, 1 }, Drag = 2 },
	Drips = { Texture = "WaterDroplet", Colour = "Water", Count = 3, Size = { 0.35, 0.25 }, Lifetime = { 0.5, 0.8 }, Speed = { 0.5, 1.5 },
		Spread = 30, Gravity = 30, Direction = "Down" },
	Fire = { Texture = "Flame", Fallback = "SoftGlow", Colour = "Flame", Count = 5, Size = { 1.4, 0.4 }, Lifetime = { 0.3, 0.5 },
		Speed = { 2, 5 }, Spread = 45, Gravity = -8, LightEmission = 1, Transparency = { 0.1, 1 } },
	-- the turret's stream splashing flat across the face it hits
	Splash = { Texture = "Flame", Fallback = "SoftGlow", Colour = "Flame", Count = 9, Size = { 1.5, 0.45 }, Lifetime = { 0.22, 0.4 },
		Speed = { 7, 13 }, Spread = 82, Gravity = -4, LightEmission = 1, Transparency = { 0.05, 1 }, Drag = 5 },
	Drops = { Texture = "Ember", Colour = "Flame", Count = 7, Size = { 0.6, 0.15 }, Lifetime = { 0.5, 0.9 }, Speed = { 8, 14 },
		Spread = 60, Gravity = 30, LightEmission = 1 },
	Sparks = { Texture = "Sparkle", Colour = "Flame", Count = 6, Size = { 0.6, 0.05 }, Lifetime = { 0.3, 0.6 }, Speed = { 8, 15 },
		Spread = 65, Gravity = 25, LightEmission = 1 },
	Shimmer = { Texture = "SoftGlow", Colour = "Light", Count = 2, Size = { 1.2, 2.4 }, Lifetime = { 0.6, 0.9 }, Speed = { 1.5, 3 },
		Spread = 15, Gravity = -2, Direction = "Up", LightEmission = 0.4, Transparency = { 0.8, 1 } },
	-- (not a burst: the fire flowing along the turret's jet while it blasts, Rate a second, and the drill's snow puffs as
	-- it burrows, Rate a second)
	Flow = { Texture = "Flame", Fallback = "SoftGlow", Colour = "Flame", Rate = 40, Size = { 0.8, 1.8 }, Lifetime = { 0.4, 0.4 },
		Spread = 5, LightEmission = 1, Transparency = { 0.15, 0.9 } },
	Burrow = { Texture = "SmokePuff", Colour = "Snow", Rate = 16, Size = { 0.8, 2 }, Lifetime = { 0.4, 0.7 }, Speed = { 1.5, 3 },
		Spread = 70, Transparency = { 0.3, 1 }, Drag = 3 },
	-- (not a burst: the turret's fire front as it travels to the block, Rate a second, left hanging along its path)
	FireHead = { Texture = "Flame", Fallback = "SoftGlow", Colour = "Flame", Rate = 110, Size = { 1.1, 2.0 }, Lifetime = { 0.14, 0.24 },
		Speed = { 0.5, 2 }, Spread = 30, Gravity = -5, LightEmission = 1, Transparency = { 0.1, 1 } },
}
-- Each kind's bursts where it lands; from tier SparksFrom (Frost-tech) the mechanical ones (Peck, Chisel, Drill, Swing)
-- add sparks in the attack's colour.
AttackConfig.Impacts = {
	Peck = { "Chips" }, Chisel = { "Chips" }, Drill = { "Chips", "Dust" }, Swing = { "BigChips", "Dust", "Puff" },
	Glow = { "Steam", "Drips" }, Stream = { "Splash", "Fire", "Steam" }, Arc = { "Drops", "Steam" }, Beam = { "Sparks", "Shimmer" },
	SparksFrom = 3, Mechanical = { Peck = true, Chisel = true, Drill = true, Swing = true },
}
AttackConfig.Colours = {
	Chip = rgb(225, 242, 255), Snow = rgb(245, 250, 255), Steam = rgb(232, 238, 246), Water = rgb(170, 215, 255),
	Iron = rgb(62, 60, 70), Stone = rgb(38, 33, 44), -- (the dark towers' and stand-ins' own attack pieces)
}

-- The weighty pilot's numbers the Swing Lab tunes live (F4, group "Building attacks: tuning"; Sub "Crane" or "Turret"):
-- Path is "Swing.<name>" or "Stream.<name>" in Timings. Each Min..Max, Step; Unit "s" (shown in ms), "deg", "x".
local function tune(path, sub, label, min, max, step, unit)
	return { Path = path, Sub = sub, Label = label, Min = min, Max = max, Step = step, Unit = unit }
end
AttackConfig.LabGroup = "Building attacks: tuning"
AttackConfig.Tunables = {
	tune("Swing.Slew", "Crane", "Boom turns to face", 0.1, 0.5, 0.01, "s"),
	tune("Swing.SlewPower", "Crane", "Boom turn: ease power", 1, 4, 0.1),
	tune("Swing.SlewMax", "Crane", "Boom turn: at most", 0, 45, 1, "deg"),
	tune("Swing.WindUp", "Crane", "Wind-up (ball swung back)", 0.15, 0.35, 0.01, "s"),
	tune("Swing.WindRoom", "Crane", "Wind-up: share of the tier's swing back", 0.2, 1.4, 0.05, "x"),
	tune("Swing.WindPower", "Crane", "Wind-up: ease power", 1, 4, 0.1),
	tune("Swing.Hang", "Crane", "Breath at the top", 0, 0.15, 0.01, "s"),
	tune("Swing.Drop", "Crane", "Drop into the face (pendulum)", 0.06, 0.2, 0.01, "s"),
	tune("Swing.Gap", "Crane", "Hanging straight: gap to the face", 0, 1.5, 0.05),
	tune("Swing.ContactDepth", "Crane", "Contact: into the face", 0, 0.2, 0.01, "x"),
	tune("Swing.HitStop", "Crane", "Hit-stop", 0.04, 0.08, 0.005, "s"),
	tune("Swing.Squash", "Crane", "Squash at contact", 0, 0.1, 0.01, "x"),
	tune("Swing.Bounce", "Crane", "Rebound: share of the wind-up", 0, 1, 0.05, "x"),
	tune("Swing.Recoil", "Crane", "Rebound off the face", 0.2, 0.4, 0.01, "s"),
	tune("Swing.Settle", "Crane", "Swings to rest", 0.4, 1.6, 0.05, "s"),
	tune("Swing.SettleSwings", "Crane", "Swings to rest: half-swings", 0.5, 4, 0.1),
	tune("Swing.SettleDecay", "Crane", "Swings to rest: dying away", 1, 5, 0.1),
	tune("Swing.SlewDelay", "Crane", "Boom back: waits after the hit", 0, 0.3, 0.01, "s"),
	tune("Swing.SlewBack", "Crane", "Boom swings back", 0.2, 0.4, 0.01, "s"),
	tune("Swing.SlewBounces", "Crane", "Boom back: overshoots", 0, 4, 0.1),
	tune("Swing.SlewDecay", "Crane", "Boom back: settles", 1, 5, 0.1),
	tune("Swing.ChainFreq", "Crane", "Chain: sway (Hz)", 1, 6, 0.1),
	tune("Swing.ChainDamping", "Crane", "Chain: damping", 0.05, 1, 0.01),
	tune("Swing.ChainSway", "Crane", "Chain: how much it trails and whips", 0, 0.8, 0.02, "x"),
	tune("Swing.ChainMax", "Crane", "Chain: at most (share of its length)", 0, 0.4, 0.01, "x"),
	tune("Swing.Smear", "Crane", "Smear length", 0, 0.15, 0.01, "s"),
	tune("Swing.OcclusionFade", "Crane", "Boom in your view: fades to", 0, 1, 0.05, "x"),
	tune("Swing.FadeTime", "Crane", "Boom in your view: fade time", 0.02, 0.5, 0.01, "s"),
	tune("Swing.WhooshSpeed", "Crane", "Whoosh pitch", 0.5, 1.2, 0.01, "x"),
	tune("Stream.Aim", "Turret", "Turns to aim", 0.1, 0.5, 0.01, "s"),
	tune("Stream.AimBounces", "Turret", "Aim: overshoots", 0, 4, 0.1),
	tune("Stream.AimDecay", "Turret", "Aim: settles", 1, 5, 0.1),
	tune("Stream.Charge", "Turret", "Charge (muzzle dips)", 0.15, 0.35, 0.01, "s"),
	tune("Stream.ChargeDegrees", "Turret", "Charge: dip", 0, 10, 0.5, "deg"),
	tune("Stream.Kick", "Turret", "Recoil kick", 0.02, 0.1, 0.005, "s"),
	tune("Stream.KickDegrees", "Turret", "Recoil kick: angle", 0, 15, 0.5, "deg"),
	tune("Stream.Travel", "Turret", "Fire travels to the block", 0.05, 0.3, 0.01, "s"),
	tune("Stream.TravelPower", "Turret", "Fire: slows as it goes", 1, 3, 0.1),
	tune("Stream.HitStop", "Turret", "Hit-stop", 0.04, 0.08, 0.005, "s"),
	tune("Stream.Blast", "Turret", "Blast", 0.2, 0.8, 0.01, "s"),
	tune("Stream.PulseDegrees", "Turret", "Later pulses: kick", 0, 8, 0.5, "deg"),
	tune("Stream.Settle", "Turret", "Kick settles", 0.2, 0.4, 0.01, "s"),
	tune("Stream.SettleBounces", "Turret", "Kick: overshoots", 0.5, 5, 0.1),
	tune("Stream.Cut", "Turret", "Stream's tail runs out", 0.05, 0.3, 0.01, "s"),
	tune("Stream.Return", "Turret", "Turns back to rest", 0.2, 0.6, 0.01, "s"),
	tune("Stream.ReturnBounces", "Turret", "Return: overshoots", 0, 4, 0.1),
	tune("Stream.WidthBlock", "Turret", "Stream width at the block", 0.6, 3, 0.1),
	tune("Stream.Bend", "Turret", "Stream bends from the barrel", 0, 0.6, 0.05, "x"),
	tune("Stream.CoreGlow", "Turret", "Stream core: light (0 colour, 1 glow)", 0, 1, 0.05),
	tune("Stream.WideGlow", "Turret", "Stream halo: light (0 colour, 1 glow)", 0, 1, 0.05),
	tune("Stream.CoreSee", "Turret", "Stream core: see-through", 0, 0.8, 0.05),
	tune("Stream.WideSee", "Turret", "Stream halo: see-through", 0, 0.9, 0.05),
}

-- A tunable's number now (path "Swing.WindUp"), and changes to them ({ [path] = number }, each kept in its range).
function AttackConfig.TuningGet(path: string): number?
	local kind, name = string.match(path, "^(%a+)%.(%a+)$")
	local timing = kind and AttackConfig.Timings[kind]
	local value = timing and timing[name]
	return if type(value) == "number" then value else nil
end

function AttackConfig.TuningSet(values)
	for _, entry in AttackConfig.Tunables do
		local value = values[entry.Path]
		if type(value) == "number" and value == value then
			local kind, name = string.match(entry.Path, "^(%a+)%.(%a+)$")
			AttackConfig.Timings[kind][name] = math.clamp(value, entry.Min, entry.Max)
		end
	end
end

function AttackConfig.Get(id: string)
	return AttackConfig.Buildings[id]
end

-- The look at a tier (1-5), with the building's signature colours at tiers 1-4 once its 5th upgrade is bought.
function AttackConfig.Look(id: string, tier: number, upgrades: number?)
	local spec = AttackConfig.Buildings[id]
	local look = spec and spec.Tiers[math.clamp(tier, 1, 5)]
	if look and spec.Signature and tier < 5 and (upgrades or 0) >= 5 then
		local merged = table.clone(look)
		for key, value in spec.Signature do
			merged[key] = value
		end
		return merged
	end
	return look
end

return AttackConfig
