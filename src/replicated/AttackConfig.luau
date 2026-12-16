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
               Palette (the turret: its fire's palette in Fire.Palettes), Signature (with the building's 5th upgrade,
               tiers 1-4: its signature colours)
 * TierScale: every attack grows with the look; the dark tower's at tower scale.
 * Fire: the Flamethrower Turret's cartoon fire (its palettes, each tier's heat and size, the stream, the flames, the
   embers, the splash, the steam and wisp, the light and the scorch), every number and colour a Swing Lab slider.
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
		-- real fire at tiers 1-4 (bigger and hotter each tier: Fire.Heat, Fire.Size), the dark tower's dark fire
		Tiers = {
			{ Colour = rgb(255, 132, 24), Light = rgb(255, 246, 200), Palette = "Fire" },
			{ Colour = rgb(255, 132, 24), Light = rgb(255, 246, 200), Palette = "Fire" },
			{ Colour = rgb(255, 132, 24), Light = rgb(255, 246, 200), Palette = "Fire" },
			{ Colour = rgb(255, 132, 24), Light = rgb(255, 246, 200), Palette = "Fire" },
			dark("FlamethrowerTurret"),
		},
		Signature = { Colour = rgb(170, 84, 255), Light = rgb(250, 244, 255), Palette = "Plasma" }, -- white-purple plasma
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
AttackConfig.Buildings.FlamethrowerTurret.Tiers[5].Palette = "Dark" -- (dark fire round a bright core: Fire.Palettes.Dark)

-- What a hit leaves on the ice: Colour (and To: the colour it fades to), Material, Transparency at the start, Size
-- (studs, x the attack's scale), Life (seconds to fade out).
AttackConfig.Marks = {
	Chip = { Colour = rgb(235, 246, 255), Material = Enum.Material.SmoothPlastic, Transparency = 0.15, Size = 0.9, Life = 2.5 },
	Crater = { Colour = rgb(215, 236, 252), Material = Enum.Material.SmoothPlastic, Transparency = 0.1, Size = 2.2, Life = 3 },
	Bore = { Colour = rgb(170, 205, 240), Material = Enum.Material.SmoothPlastic, Transparency = 0.15, Size = 1.1, Life = 3 },
	Melt = { Colour = rgb(150, 210, 255), Material = Enum.Material.Glass, Transparency = 0.3, Size = 1.7, Life = 3.5 },
	-- (the turret's scorch glows in its fire's Body colour for Fire.ScorchHot of its life, then cools to this)
	Scorch = { Colour = rgb(62, 46, 40), Material = Enum.Material.SmoothPlastic, Transparency = 0.2, Size = 1.8, Life = 3.5 },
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
		-- the stream's width at the nozzle and at the block (studs, x the attack's scale and Fire.Size): tight from the
		-- nozzle, a little wider at the block; it leaves the nozzle along the barrel and bends to the block (Bend: its
		-- curve, a share of the distance), so a kick whips it. Its look: AttackConfig.Fire.
		WidthNozzle = 0.6, WidthBlock = 1.8, Bend = 0.3,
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
	Drops = { Texture = "Ember", Colour = "Flame", Count = 7, Size = { 0.6, 0.15 }, Lifetime = { 0.5, 0.9 }, Speed = { 8, 14 },
		Spread = 60, Gravity = 30, LightEmission = 1 },
	Sparks = { Texture = "Sparkle", Colour = "Flame", Count = 6, Size = { 0.6, 0.05 }, Lifetime = { 0.3, 0.6 }, Speed = { 8, 15 },
		Spread = 65, Gravity = 25, LightEmission = 1 },
	Shimmer = { Texture = "SoftGlow", Colour = "Light", Count = 2, Size = { 1.2, 2.4 }, Lifetime = { 0.6, 0.9 }, Speed = { 1.5, 3 },
		Spread = 15, Gravity = -2, Direction = "Up", LightEmission = 0.4, Transparency = { 0.8, 1 } },
	-- (not a burst: the drill's snow puffs as it burrows, Rate a second)
	Burrow = { Texture = "SmokePuff", Colour = "Snow", Rate = 16, Size = { 0.8, 2 }, Lifetime = { 0.4, 0.7 }, Speed = { 1.5, 3 },
		Spread = 70, Transparency = { 0.3, 1 }, Drag = 3 },
}
-- Each kind's bursts where it lands; from tier SparksFrom (Frost-tech) the mechanical ones (Peck, Chisel, Drill, Swing)
-- add sparks in the attack's colour. (The turret's splash is its fire's own: AttackConfig.Fire.)
AttackConfig.Impacts = {
	Peck = { "Chips" }, Chisel = { "Chips" }, Drill = { "Chips", "Dust" }, Swing = { "BigChips", "Dust", "Puff" },
	Glow = { "Steam", "Drips" }, Arc = { "Drops", "Steam" }, Beam = { "Sparks", "Shimmer" },
	SparksFrom = 3, Mechanical = { Peck = true, Chisel = true, Drill = true, Swing = true },
}
AttackConfig.Colours = {
	Chip = rgb(225, 242, 255), Snow = rgb(245, 250, 255), Steam = rgb(232, 238, 246), Water = rgb(170, 215, 255),
	Iron = rgb(62, 60, 70), Stone = rgb(38, 33, 44), -- (the dark towers' and stand-ins' own attack pieces)
}

-- The Flamethrower Turret's fire (BuildingAttacks, "The turret's fire"): cartoon fire that reads on white snow by day and
-- glows at dusk and at night. Sizes in studs x the attack's scale x the tier's Size; Glow is a LightEmission (0: its own
-- colour, solid, which shows on snow; 1: added light, which glows at night and vanishes on snow by day), Bright a
-- Brightness (over 1: brighter than its colour, it blooms), See a transparency. Every entry is a Swing Lab slider (group
-- "Building attacks: tuning").
AttackConfig.Fire = {
	-- tiers 1-4 (real fire) and 5 (the Darkfire Turret): bigger (Size) and hotter (Heat 0-1: a wider white-yellow core, a
	-- brighter glow and light) each tier
	Heat = { 0.15, 0.35, 0.6, 0.85, 0.75 },
	Size = { 0.9, 1, 1.1, 1.25, 1 },
	-- the stream: three beams of the FlameBand texture nested in one another (the rim, the body, the core: a share of the
	-- stream's width each; the core's share grows with the heat, CoreCool to CoreHot) and a soft halo round them
	-- (HaloShare); it flickers as its texture runs to the block (Scroll studs a second, the licks Length studs apart), a
	-- little see-through at the block's end (EndSee)
	BodyShare = 0.74, CoreCool = 0.24, CoreHot = 0.46, HaloShare = 2.6,
	BodyGlow = 0.1, BodyBright = 1.1, CoreGlow = 0.6, CoreBright = 1.8, HaloGlow = 1, HaloBright = 1.4, HaloSee = 0.6,
	EndSee = 0.15, Scroll = 9, Length = 2.6,
	-- the flame tongues along the stream (the palette's flipbook: each grows, flickers and shrinks over its life, Life
	-- seconds; TongueShrink: its end size, a share of its start; HeatBright: the heat's extra brightness), Rate a second
	-- from the nozzle while it blasts, and the fire's front (FrontRate a second) as it travels to the block
	TongueRate = 55, FrontRate = 120, TongueSize = 1.6, TongueShrink = 0.35, LifeMin = 0.2, LifeMax = 0.36, TongueSpread = 7,
	TongueGlow = 0.12, TongueBright = 1.1, HeatBright = 0.6,
	-- soft glows round the stream (light at dusk and night)
	GlowRate = 16, GlowSize = 2.6, GlowSee = 0.55, GlowBright = 1.4,
	-- embers: bright sparks flying off the stream (EmberRate a second) and bouncing back off the block (BounceCount a
	-- strike, BounceSpeed)
	EmberRate = 10, EmberSize = 0.32, EmberSpeed = 9, EmberLife = 0.55, EmberSpread = 35, EmberGravity = 24, EmberBright = 2.5,
	BounceCount = 7, BounceSpeed = 11,
	-- at the block, each strike (the later ones Later of it): a bright flash (glow sprites, FlashSize, FlashLife), the
	-- fire splashing across the face (Splash...), flames licking up it (LickCount a strike, LickRate a second while it
	-- blasts; rising at LickRise, lifted LickLift studs/s^2), steam hissing off it
	Later = 0.6, FlashSize = 3.6, FlashLife = 0.16, FlashBright = 2,
	SplashCount = 7, SplashSize = 1.5, SplashSpeed = 9, SplashLife = 0.3, SplashSpread = 80,
	LickCount = 8, LickRate = 26, LickSize = 1.7, LickRise = 7, LickLift = 14, LickLife = 0.5, LickSpread = 20,
	SteamCount = 5, SteamSize = 3, SteamLife = 1.2, SteamSee = 0.3,
	-- smoke: only a small grey wisp after the splash (never in the stream)
	WispCount = 2, WispSize = 1.6, WispLife = 1.3, WispSee = 0.5, Wisp = rgb(150, 152, 158),
	-- the light: the building's one light (the station's own, borrowed while it fires; one of its own if the station has
	-- none). It warms in the nozzle as it charges, flashes there as it fires and on the block at each strike, flickers
	-- through the blast and fades after the cut (LightFade). Your own plot, full effects only.
	LightRange = 16, ChargeLight = 1.5, NozzleLight = 3, SplashLight = 4, BlastLight = 1.5, LightFlicker = 0.25, LightFade = 0.18,
	-- the scorch glows in the fire's Body colour for ScorchHot of its life, then cools to the dark mark (Marks.Scorch)
	ScorchHot = 0.3,
	-- each palette: the stream's Rim (the cartoon outline), Body and Core, its Glow (the halo, the glow sprites, the
	-- light, the charge and the flashes) and its Ember colour; its flame tongues' flipbook (Tongues: EffectsConfig.Textures,
	-- its colours baked in by tools/make_particle_textures.py: TONGUE_PALETTES). Fire: a white-yellow core, bright
	-- orange, red-orange at the edge; Plasma (the 5th upgrade, tiers 1-4): violet round a white core; Dark (the Darkfire
	-- Turret): dark crimson round a bright pink-white core
	Palettes = {
		Fire = { Rim = rgb(214, 52, 14), Body = rgb(255, 132, 24), Core = rgb(255, 246, 200), Glow = rgb(255, 170, 60),
			Ember = rgb(255, 214, 100), Tongues = "FlameTongueFire" },
		Plasma = { Rim = rgb(92, 22, 180), Body = rgb(170, 84, 255), Core = rgb(250, 244, 255), Glow = rgb(200, 130, 255),
			Ember = rgb(236, 206, 255), Tongues = "FlameTonguePlasma" },
		Dark = { Rim = rgb(30, 0, 10), Body = rgb(150, 0, 30), Core = rgb(255, 200, 212), Glow = rgb(255, 40, 80),
			Ember = rgb(255, 130, 150), Tongues = "FlameTongueDark" },
	},
}

-- A palette by name (a look's Palette; Fire if it has none).
function AttackConfig.FirePalette(name: string?)
	return AttackConfig.Fire.Palettes[name or "Fire"] or AttackConfig.Fire.Palettes.Fire
end

-- The weighty pilot's numbers the Swing Lab tunes live (F4, group "Building attacks: tuning"; Sub: one of LabSubs):
-- Path is "Swing.<name>" or "Stream.<name>" in Timings, or "Fire.<name>" in Fire ("Fire.Heat.3": a tier's; a colour's
-- channel: "Fire.Palettes.Fire.Body.R", 0-255). Each Min..Max, Step; Unit "s" (shown in ms), "deg", "x".
local function tune(path, sub, label, min, max, step, unit)
	return { Path = path, Sub = sub, Label = label, Min = min, Max = max, Step = step, Unit = unit }
end
AttackConfig.LabGroup = "Building attacks: tuning"
AttackConfig.LabSubs = { -- (in the Lab's order: each Sub and its heading)
	{ "Crane", "Wrecking Crane" },
	{ "Turret", "Flamethrower Turret: aim, charge, kick" },
	{ "Fire", "Flamethrower Turret: the fire" },
	{ "FireColours", "Fire colours (tiers 1-4)" },
	{ "PlasmaColours", "Plasma colours (the 5th upgrade)" },
	{ "DarkColours", "Dark fire colours (the Darkfire Turret)" },
}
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
	tune("Stream.WidthNozzle", "Fire", "Stream width at the nozzle", 0.2, 1.5, 0.05),
	tune("Stream.WidthBlock", "Fire", "Stream width at the block", 0.6, 3, 0.1),
	tune("Stream.Bend", "Turret", "Stream bends from the barrel", 0, 0.6, 0.05, "x"),
}
-- the fire's numbers: each tier's heat and size, then the rest of AttackConfig.Fire in its order
do
	local function fire(name, label, min, max, step, unit)
		table.insert(AttackConfig.Tunables, tune("Fire." .. name, "Fire", label, min, max, step, unit))
	end
	for tier = 1, 5 do
		local name = if tier == 5 then "the Darkfire Turret" else "tier " .. tier
		fire("Heat." .. tier, `Heat, {name}`, 0, 1, 0.05)
		fire("Size." .. tier, `Size, {name}`, 0.5, 2, 0.05, "x")
	end
	fire("BodyShare", "Stream body: share of its width", 0.4, 0.95, 0.01, "x")
	fire("CoreCool", "Stream core: share, coolest", 0.1, 0.6, 0.01, "x")
	fire("CoreHot", "Stream core: share, hottest", 0.2, 0.8, 0.01, "x")
	fire("HaloShare", "Stream halo: width", 1, 5, 0.1, "x")
	fire("BodyGlow", "Stream body: glow", 0, 1, 0.05)
	fire("BodyBright", "Stream body: brightness", 0.5, 3, 0.05)
	fire("CoreGlow", "Stream core: glow", 0, 1, 0.05)
	fire("CoreBright", "Stream core: brightness", 0.5, 4, 0.05)
	fire("HaloGlow", "Stream halo: glow", 0, 1, 0.05)
	fire("HaloBright", "Stream halo: brightness", 0.5, 4, 0.05)
	fire("HaloSee", "Stream halo: see-through", 0, 0.95, 0.05)
	fire("EndSee", "Stream: see-through at the block", 0, 0.8, 0.05)
	fire("Scroll", "Stream: flicker speed (studs/s)", 0, 30, 0.5)
	fire("Length", "Stream: licks apart (studs)", 0.5, 8, 0.1)
	fire("TongueRate", "Flames along the stream (a second)", 0, 150, 1)
	fire("FrontRate", "Flames at the fire's front (a second)", 0, 300, 5)
	fire("TongueSize", "Flame size", 0.3, 4, 0.05)
	fire("TongueShrink", "Flame: end size (share)", 0, 1, 0.05, "x")
	fire("LifeMin", "Flame life: shortest", 0.1, 0.5, 0.01, "s")
	fire("LifeMax", "Flame life: longest", 0.15, 0.6, 0.01, "s")
	fire("TongueSpread", "Flames: spread", 0, 40, 1, "deg")
	fire("TongueGlow", "Flames: glow", 0, 1, 0.05)
	fire("TongueBright", "Flames: brightness", 0.5, 3, 0.05)
	fire("HeatBright", "Flames: brighter with heat", 0, 2, 0.05)
	fire("GlowRate", "Glows round the stream (a second)", 0, 60, 1)
	fire("GlowSize", "Glow size", 0.5, 8, 0.1)
	fire("GlowSee", "Glow: see-through", 0, 0.95, 0.05)
	fire("GlowBright", "Glow: brightness", 0.5, 4, 0.05)
	fire("EmberRate", "Embers off the stream (a second)", 0, 40, 1)
	fire("EmberSize", "Ember size", 0.05, 1, 0.01)
	fire("EmberSpeed", "Ember speed", 1, 30, 0.5)
	fire("EmberLife", "Ember life", 0.2, 1.5, 0.05, "s")
	fire("EmberSpread", "Embers: spread", 0, 90, 1, "deg")
	fire("EmberGravity", "Embers: gravity", 0, 60, 1)
	fire("EmberBright", "Embers: brightness", 0.5, 5, 0.1)
	fire("BounceCount", "Embers bouncing off the block (a strike)", 0, 20, 1)
	fire("BounceSpeed", "Bouncing embers: speed", 1, 30, 0.5)
	fire("Later", "Later strikes: share of the first's", 0, 1, 0.05, "x")
	fire("FlashSize", "Flash on the block: size", 0.5, 8, 0.1)
	fire("FlashLife", "Flash on the block: time", 0.05, 0.4, 0.01, "s")
	fire("FlashBright", "Flash on the block: brightness", 0.5, 5, 0.1)
	fire("SplashCount", "Splash flames (a strike)", 0, 20, 1)
	fire("SplashSize", "Splash flame size", 0.3, 4, 0.05)
	fire("SplashSpeed", "Splash speed", 1, 25, 0.5)
	fire("SplashLife", "Splash flame life", 0.1, 0.6, 0.01, "s")
	fire("SplashSpread", "Splash spread", 20, 90, 1, "deg")
	fire("LickCount", "Flames licking up the face (a strike)", 0, 20, 1)
	fire("LickRate", "Flames licking up the face (a second, blasting)", 0, 60, 1)
	fire("LickSize", "Licking flame size", 0.3, 4, 0.05)
	fire("LickRise", "Licking flames: rise speed", 0, 15, 0.5)
	fire("LickLift", "Licking flames: lift", 0, 30, 0.5)
	fire("LickLife", "Licking flame life", 0.15, 1, 0.01, "s")
	fire("LickSpread", "Licking flames: spread", 0, 60, 1, "deg")
	fire("SteamCount", "Steam puffs (a strike)", 0, 12, 1)
	fire("SteamSize", "Steam size", 0.5, 6, 0.1)
	fire("SteamLife", "Steam life", 0.3, 2.5, 0.05, "s")
	fire("SteamSee", "Steam: see-through", 0, 0.95, 0.05)
	fire("WispCount", "Smoke wisps after the splash", 0, 5, 1)
	fire("WispSize", "Wisp size", 0.3, 4, 0.05)
	fire("WispLife", "Wisp life", 0.3, 3, 0.05, "s")
	fire("WispSee", "Wisp: see-through", 0, 0.95, 0.05)
	fire("LightRange", "Light: range", 4, 40, 0.5)
	fire("ChargeLight", "Light: charging", 0, 10, 0.1)
	fire("NozzleLight", "Light: firing", 0, 15, 0.1)
	fire("SplashLight", "Light: strike flash", 0, 15, 0.1)
	fire("BlastLight", "Light: blasting", 0, 10, 0.1)
	fire("LightFlicker", "Light: flicker", 0, 1, 0.05, "x")
	fire("LightFade", "Light: flash fades", 0.05, 0.6, 0.01, "s")
	fire("ScorchHot", "Scorch: glowing share of its life", 0, 1, 0.05, "x")
	-- the colours, each channel 0-255: each palette's, and the wisp's
	local colourLabels = { Rim = "rim (outline)", Body = "body", Core = "core", Glow = "glow and light", Ember = "embers" }
	for _, palette in { { "Fire", "FireColours" }, { "Plasma", "PlasmaColours" }, { "Dark", "DarkColours" } } do
		for _, key in { "Rim", "Body", "Core", "Glow", "Ember" } do
			for _, channel in { "R", "G", "B" } do
				table.insert(AttackConfig.Tunables, tune(`Fire.Palettes.{palette[1]}.{key}.{channel}`, palette[2],
					`{palette[1]} {colourLabels[key]}: {channel}`, 0, 255, 1))
			end
		end
	end
	for _, channel in { "R", "G", "B" } do
		fire("Wisp." .. channel, `Wisp colour: {channel}`, 0, 255, 1)
	end
end

-- A tunable's place: the table holding it and its key ("Swing.WindUp": Timings.Swing, "WindUp"; "Fire.Heat.3": Fire.Heat,
-- 3; "Fire.Palettes.Fire.Body.R": the colour's table and key, and its channel "R").
local CHANNELS = { R = true, G = true, B = true }
local function place(path: string)
	local parts = string.split(path, ".")
	local node = if parts[1] == "Fire" then AttackConfig.Fire else AttackConfig.Timings[parts[1]]
	local last = #parts
	local channel = nil
	if CHANNELS[parts[last]] and last >= 3 then
		channel = parts[last]
		last -= 1
	end
	for index = 2, last - 1 do
		if type(node) ~= "table" then
			return nil
		end
		node = node[tonumber(parts[index]) or parts[index]]
	end
	if type(node) ~= "table" or last < 2 then
		return nil
	end
	return node, tonumber(parts[last]) or parts[last], channel
end

-- A tunable's number now (path "Swing.WindUp"; a colour's channel 0-255), and changes to them ({ [path] = number },
-- each kept in its range).
function AttackConfig.TuningGet(path: string): number?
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

function AttackConfig.TuningSet(values)
	for _, entry in AttackConfig.Tunables do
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
