--[[
AttackConfig: how every building physically attacks its plot's ice block (docs/GAME_DESIGN.md, "Buildings in detail":
"How each building attacks"). Client-side visuals only: they follow the server's building damage (the plot's Block
attribute BuildingsOn, IceBlockService) and change nothing the server decides. Read by BuildingAttacks (client),
AttackRules (pure rules) and tests/BuildingAttacks.spec.luau.

 * Buildings[id]:
     Kind      how it attacks: Peck (a pick on a scissor arm of rigid bars on pins), Glow (the lamp's head swivels and
               a pulse of heat travels to the block and melts a spot), Chisel (the wheel spins up and launches chisels
               that stab in, then pop out and fall), Drill (the bit plunges into the ground, a crack races over the
               snow and the bit erupts under the block), Swing (a wrecking ball on its boom's cable), Stream (a stream
               of cartoon fire), Arc (the pump heaves a lava blob on an arc), Beam (the mirror tilts to the sun,
               charges and snaps a beam to the block); every timing in Timings[Kind]
     Interval  seconds between attacks: { with 1 copy, with Rules.SpeedCap copies or more } (its own rhythm: picks
               fast, the crane slow, the beam steady)
     Strikes   hits per attack (each a chip burst; the first plays the sound, the others RepeatDb quieter or none)
     Height    where it strikes, as a share of the face's height (Rules.Soft.MaxHeight while the block waits for the
               player's final blow)
     Faces     which of the block's faces it can strike: "Sides" (the four upright faces) or "SidesTop" (the top too)
     Mark      the small mark it leaves where it lands (Marks below)
     Jolt      how far the block is pushed on a hit, studs (every kind but the turret's fire; the drill's is upward)
     Sound     its AudioConfig.Sfx cue, Db its level (dB from AudioConfig.Swing.Reference, like the swing's: a tap's
               impact is -4), RepeatDb (the attack's later strikes; nil: silent), Thump (the soft low thump under it)
     Fly       the station's own working parts that leave their place at tiers 1-4 (the pick on its arm, the drill's
               bit), by their names without the "<Id>T<tier>" and "U<n>" prefixes (the station's copy and its upgrade
               sets' copies all go); a tier may name an A and a B set (two picks or bits, Work and Work2: they take
               turns). Tier 5 (a dark tower, its parts merged) and a stand-in build their own pieces.
     Aim       the station's own parts that turn towards the strike at tiers 1-4 (the lamp's head, the turret's gun, the
               mirror), named like Fly: hidden while a copy of them turns about their middle, at most Rules.AimDegrees.
               The turret (the weighty pilot) turns its A parts about a real pivot instead: Yaw (parts that only turn
               about the vertical: the mount, the turret ring) and Axis, where the pivot is: { Attachment = name } or
               { Part = name } (the vertical through it; the pivot is where the barrel's line back from Work meets it),
               or { Centre = name } (a floating part turning about its own middle); YawMax (degrees) caps its turn
     Rig       the lamp's head, the mill's wheel, the pump's handle and the mirror (tiers 1-4): the parts that turn
               (Turn, about Pivot along Axis) or spin (Spin, about their own middle along SpinAxis).
               The crane (the weighty pilot), tiers 1-5: its long boom reaches over the block, so its ball hits the
               face still on its cable. Slew: the parts that turn with the boom (the boom and the superstructure on its
               turntable, tower or shoulder) about the vertical through the station's SlewAxis attachment; Swing: the
               ball (its upgrades' balls) and a rope, swinging rigidly on the cable about the Pivot attachment (the
               boom's tip); Chain: the chain's meshes, hidden while it swings link by link: Links copies of its first link
               (Link) along the cable; Back: how far (degrees) the ball is swung back; BoomRadius: the boom's thickness
               (studs, from its BoomHeel attachment to the Pivot), for your camera's view (Timings.Swing OcclusionFade)
     Whoosh    the cue played as the move that carries the strike starts (AttackMotion.Timeline's Whoosh: the pick's
               snap, the lamp's heat rising, the first chisel's throw, the drill's plunge, the crane's drop, the turret's
               shot, the lava's launch, the mirror's charge), WhooshDb its level (your own plot only; it never takes the
               sound gate's last place); Sound is then the impact at contact
     Phone     a heavy hit's phone layer (AttackPhone<X>: a crisp top, mostly 1-4 kHz) played with every impact at
               the impact's level + PhoneDb (the same 3D spot and roll-off, speed 1), since the impact's body is mostly
               under 250 Hz, which a phone speaker barely plays; the thump stays under it for headphones and PCs. Set by
               measurement (tools/attack_mix_render.py, a phone = everything under 300 Hz cut): the whole hit about
               6-8 dB under your tap, the impact and thump (the body) 7-10, through a phone 8-10 dB under the tap
     Tuned     its sound is tuned to the Rhythm Streak's C major (a note, a chord): it only ever plays at
               Rules.Sound.TunedSpeed (C, an octave down, or a fourth down: they stay in C major), never TierSpeed
     Tiers[1..5]  the look at each tier: Colour (the attack's main colour: flash, beam, flame, lava, sparks), Light
               (its hot core), Rim (a beam's saturated body, so it reads on snow by day), Piece (the flying chisels:
               handle and blade), Crack (the drill's crack line), Line (the pick's arm, a rope or chain: Colour, Width, Glow),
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
		Line = { Colour = accent.Main, Width = 0.5, Glow = 0.8 },
		Piece = { Colour = rgb(62, 60, 70), Material = Enum.Material.Metal, Glow = accent.Main }, Crack = accent.Main }
end

AttackConfig.Buildings = {
	IcePickPost = {
		Kind = "Peck", Interval = { 2.2, 0.9 }, Strikes = 1, Height = 0.5, Faces = "Sides", Mark = "Crack", Jolt = 0.08,
		Sound = "AttackIcePickPost", Db = -10.5, Thump = false, Whoosh = "AttackWhooshIcePickPost", WhooshDb = -15.5,
		-- the pick (the station's own: tiers 3-4 two, A and B on Work and Work2, taking turns) rides the end of its spring
		-- arm, a lazy-tongs of rigid bars on pins (Timings.Peck); the fence's posts peck the same way, with short arms
		Fly = {
			[1] = { A = { "Pick", "PickA", "PickAGlow" } },
			[2] = { A = { "Arm", "PickA", "PickAGlow" } },
			[3] = { A = { "PickA", "PickAGlow" }, B = { "PickB", "PickBGlow" } },
			[4] = { A = { "PickA", "PickAGlow" }, B = { "PickB", "PickBGlow" } },
		},
		-- Piece: the arm's bars (Colour, Material) and its pins (Glow: tiers 3-5, glowing)
		Tiers = {
			{ Colour = ICE_CHIP, Light = rgb(255, 255, 255), Piece = { Colour = rgb(150, 110, 70), Material = Enum.Material.Wood } },
			{ Colour = ICE_CHIP, Light = rgb(255, 230, 160), Piece = { Colour = rgb(205, 160, 70), Material = Enum.Material.Metal } },
			{ Colour = rgb(120, 220, 255), Light = rgb(210, 245, 255), Piece = { Colour = rgb(236, 244, 252), Material = Enum.Material.SmoothPlastic, Glow = rgb(110, 215, 255) } },
			{ Colour = rgb(160, 242, 255), Light = rgb(230, 250, 255), Piece = { Colour = rgb(214, 224, 248), Material = Enum.Material.SmoothPlastic, Glow = rgb(255, 214, 110) } },
			dark("IcePickPost"),
		},
	},
	HeatLamp = {
		Kind = "Glow", Interval = { 2.4, 1.2 }, Strikes = 1, Height = 0.5, Faces = "Sides", Mark = "Melt", Jolt = 0.05,
		Sound = "AttackHeatLamp", Db = -10, Thump = false, Tuned = true, Whoosh = "AttackWhooshHeatLamp", WhooshDb = -14.5,
		-- the lamp's head turns (yaw and pitch) about a real pivot (Pivot: { Centre = part }, { Top = part }: the top of its
		-- box, where it hangs), its Yaw parts (the yoke) only about the vertical there
		Rig = {
			[1] = { Aim = { "Lantern", "LanternGlow", "Bulbs", "BulbsGlow", "SunBulb", "SunBulbGlow" }, Pivot = { Top = "Lantern" } },
			[2] = { Aim = { "LampHead", "LampHeadGlow", "Bulbs", "BulbsGlow", "SunBulb", "SunBulbGlow" }, Pivot = { Top = "LampHead" } },
			[3] = { Aim = { "Head", "HeadGlow", "Bulbs", "BulbsGlow", "SunBulb", "SunBulbGlow" }, Pivot = { Centre = "Head" },
				Yaw = { "Yoke", "Reflector1", "Reflector1Glow", "Reflector2", "Reflector2Glow" } },
			[4] = { Aim = { "Lens", "LensGlow", "Bulbs", "BulbsGlow", "SunBulb", "SunBulbGlow" }, Pivot = { Centre = "Lens" } },
		},
		-- the heat's cone: a saturated Rim (reads on snow by day) round its glowing Light core, in a Colour glow
		Tiers = {
			{ Colour = rgb(255, 150, 60), Light = rgb(255, 215, 140), Rim = rgb(235, 95, 20) },
			{ Colour = rgb(255, 170, 70), Light = rgb(255, 230, 160), Rim = rgb(240, 110, 25) },
			{ Colour = rgb(60, 165, 255), Light = rgb(170, 230, 255), Rim = rgb(25, 105, 235) },
			{ Colour = rgb(255, 165, 40), Light = rgb(255, 235, 150), Rim = rgb(240, 105, 10) },
			dark("HeatLamp"),
		},
		Signature = { Colour = rgb(255, 210, 120), Light = rgb(255, 252, 235), Rim = rgb(255, 150, 30) }, -- white-hot sun bulb
	},
	ChiselMill = {
		Kind = "Chisel", Interval = { 2.8, 1.3 }, Strikes = 3, Height = 0.32, Faces = "Sides", Mark = "Crack", Jolt = 0.06,
		Sound = "AttackChiselMill", Db = -11, RepeatDb = -13, Thump = false, Tuned = true,
		Whoosh = "AttackWhooshChiselMill", WhooshDb = -15.5,
		-- the wheel (Spin, about its own SpinAxis through its middle) spins up and launches a chisel per strike
		Rig = {
			[1] = { Spin = { "Wheel" }, SpinAxis = "X" },
			[2] = { Spin = { "Wheel" }, SpinAxis = "X" },
			[3] = { Spin = { "Turbine", "TurbineGlow" }, SpinAxis = "X" },
			[4] = { Spin = { "Wheel", "WheelGems", "WheelGemsGlow" }, SpinAxis = "Z" },
		},
		-- Piece: the flying chisels' handles (Colour, Material) and blades (Glow: a glowing blade; none: iron)
		Tiers = {
			{ Colour = ICE_CHIP, Light = rgb(255, 255, 255), Piece = { Colour = rgb(150, 110, 70), Material = Enum.Material.Wood } },
			{ Colour = ICE_CHIP, Light = rgb(255, 225, 150), Piece = { Colour = rgb(205, 160, 70), Material = Enum.Material.Metal } },
			{ Colour = rgb(90, 200, 255), Light = rgb(200, 240, 255), Piece = { Colour = rgb(236, 244, 252), Material = Enum.Material.SmoothPlastic, Glow = rgb(90, 200, 255) } },
			{ Colour = rgb(150, 230, 255), Light = rgb(225, 250, 255), Piece = { Colour = rgb(214, 224, 248), Material = Enum.Material.SmoothPlastic, Glow = rgb(255, 214, 110) } },
			dark("ChiselMill"),
		},
	},
	IceDrill = {
		Kind = "Drill", Interval = { 3.2, 1.6 }, Strikes = 3, Height = 0.1, Faces = "Sides", Mark = "Bore", Jolt = 0.22,
		Sound = "AttackIceDrillErupt", Db = -13, Thump = true, Phone = "AttackPhoneDrill", PhoneDb = 3.5, Whoosh = "AttackWhooshIceDrill", WhooshDb = -13.5,
		-- the bit (the station's own; tier 3's two take turns) feeds down into the ground and erupts under the block
		Fly = {
			[1] = { A = { "BitA" } },
			[2] = { A = { "BitA", "BitAGlow" } },
			[3] = { A = { "BitA", "BitAGlow" }, B = { "BitB", "BitBGlow" } },
			[4] = { A = { "BitA", "BitAGlow", "BitACollar", "BitACollarGlow", "BitRing", "BitRingGlow" } },
		},
		-- Crack: the crack racing over the snow (tiers 3-5 glowing in the look's colour)
		Tiers = {
			{ Colour = ICE_CHIP, Light = rgb(255, 255, 255), Crack = rgb(96, 128, 160) },
			{ Colour = ICE_CHIP, Light = rgb(255, 220, 150), Crack = rgb(96, 128, 160) },
			{ Colour = rgb(60, 165, 255), Light = rgb(190, 230, 255) },
			{ Colour = rgb(130, 175, 255), Light = rgb(215, 230, 255) },
			dark("IceDrill"),
		},
	},
	WreckingCrane = {
		Kind = "Swing", Interval = { 4.8, 2.6 }, Strikes = 1, Height = 0.45, Faces = "Sides", Mark = "Crater", Jolt = 0.4,
		Sound = "AttackWreckingCrane", Db = -13, Thump = true, Phone = "AttackPhoneCrane", PhoneDb = -0.5, Whoosh = "AttackWhooshCrane", WhooshDb = -13.5,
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
		Sound = "AttackFlamethrowerTurretHit", Db = -10, RepeatDb = -12.5, Thump = false,
		Whoosh = "AttackFlamethrowerTurret", WhooshDb = -14,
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
		Sound = "AttackLavaPump", Db = -14.5, Thump = true, Phone = "AttackPhoneLava", PhoneDb = 5, Whoosh = "AttackWhooshLavaPump", WhooshDb = -14,
		-- the pump heaves: Turn parts rock about a real pivot (Pivot; Axis: the pivot part's own axis), Spin parts spin
		-- about their own SpinAxis, Aim parts turn (yaw and pitch) to the strike about Pivot and kick as it fires
		Rig = {
			[1] = { Turn = { "Lever" }, Pivot = { End = "Lever", Toward = "Pump" }, Axis = "X" },
			[2] = { Turn = { "Beam" }, Pivot = { Centre = "Beam" }, Axis = "X", Spin = { "Flywheel" }, SpinAxis = "X" },
			[3] = { Aim = { "Turret", "Nozzle", "NozzleGlow", "TurretRingGlow" }, Pivot = { Centre = "Turret" } },
			[4] = { Aim = { "Horn", "HornGlow", "HornRing", "HornRingGlow" }, Pivot = { Centre = "Horn" } },
		},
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
		Sound = "AttackSunMirrorTower", Db = -9.5, Thump = true, Phone = "AttackPhoneMirror", PhoneDb = -2, Tuned = true, Whoosh = "AttackWhooshSunMirrorTower",
		WhooshDb = -12.5,
		-- the mirror turns (yaw and pitch) about its middle: to the sun, then snaps to the block; its Yaw parts (the
		-- yoke, the fork) only about the vertical there
		Rig = {
			[1] = { Aim = { "Shield", "ShieldGlow", "PolishedMirror", "PolishedMirrorGlow", "RainbowLens", "RainbowLensGlow", "BeamGlow" },
				Pivot = { Centre = "Shield" }, Yaw = { "Yoke" } },
			[2] = { Aim = { "Mirror", "MirrorGlow", "PolishedMirror", "PolishedMirrorGlow", "RainbowLens", "RainbowLensGlow", "BeamGlow" },
				Pivot = { Centre = "Mirror" }, Yaw = { "MirrorFork" } },
			[3] = { Aim = { "Mirror", "MirrorGlow", "PolishedMirror", "PolishedMirrorGlow", "RainbowLens", "RainbowLensGlow", "BeamGlow" },
				Pivot = { Centre = "Mirror" } },
			[4] = { Aim = { "Mirror", "MirrorGlow", "MirrorRing", "MirrorRingGlow", "PolishedMirror", "PolishedMirrorGlow", "RainbowLens",
				"RainbowLensGlow", "BeamGlow" }, Pivot = { Centre = "Mirror" } },
		},
		-- the beam: a saturated Rim (reads on snow by day) round its white-hot Light core, in a Colour glow
		Tiers = {
			{ Colour = rgb(255, 225, 140), Light = rgb(255, 250, 215), Rim = rgb(255, 160, 30) },
			{ Colour = rgb(255, 230, 160), Light = rgb(255, 252, 230), Rim = rgb(250, 165, 40) },
			{ Colour = rgb(150, 225, 255), Light = rgb(235, 250, 255), Rim = rgb(40, 150, 255) },
			{ Colour = rgb(255, 205, 90), Light = rgb(255, 245, 200), Rim = rgb(250, 140, 20) },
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
	-- (a chip with Lines crack lines running out of it: LineColour, LineWidth and LineLength studs x the scale)
	Crack = { Colour = rgb(222, 240, 255), Material = Enum.Material.SmoothPlastic, Transparency = 0.1, Size = 0.9, Life = 2.8,
		Lines = 3, LineColour = rgb(110, 158, 210), LineWidth = 0.13, LineLength = 1.5 },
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
	-- the sounds (3D, so they come from where they happen; levels are dB from AudioConfig.Swing.Reference, as the tap's
	-- impact, whose Db is -4). Your own plot: each building's impact at its Db at the strike point on the block, its
	-- whoosh at the building; the levels put every impact 6-10 dB under your own tap while you tap (the heavy ones,
	-- drill, crane, lava and mirror, 6-8; the light ones 8-10), so taps and the streak stay on top. Within QuietAfterTap
	-- seconds of your tap DuckDb quieter, and within CrescendoDuck.Seconds of a chord (a Crescendo's, a final blow's)
	-- CrescendoDuck.Db quieter, so nothing covers it. RollOff: the 3D roll-off (studs from the camera) of your impacts
	-- (Impact: full level anywhere on your plot), your whooshes (Whoosh: from the building's pad, still reaching your
	-- block) and other plots' impacts (Other: OtherDb quieter, gone by 60 studs; no whooshes). At most MaxAtOnce building
	-- sounds play together on your plot (one lasts about Length seconds) and OtherMaxAtOnce from everyone else's; none
	-- closer than MinGap to the last of the same building; a whoosh never takes the last place, unless its building's last
	-- whoosh was over LeadStarve seconds ago. A higher tier sounds deeper (TierSpeed; a light
	-- Tuned sound stays on its C at every tier, TunedSpeed: a fourth down at tier 5 took the lamp's hum under the heavy
	-- buildings) and TierDb fuller a tier. A heavy hit (a building with Thump: the drill, crane, pump, mirror) plays
	-- lower and fuller than the light ones (HeavySpeed; a Tuned one an octave down, still a C: HeavyTunedSpeed) with the
	-- low thump under it at ThumpDb, and its phone layer over it (a building's Phone). Measured
	-- (tools/attack_mix_render.py, tier 5): the heavy impacts' spectral centroid 150-250 Hz, the light ones' 300-900 Hz.
	Sound = { OtherDb = -9, FadeFrom = 20, FadeTo = 60, MaxAtOnce = 3, OtherMaxAtOnce = 1, Length = 0.3, MinGap = 0.12,
		QuietAfterTap = 0.15, LeadStarve = 3, DuckDb = -2, CrescendoDuck = { Db = -9, Seconds = 0.9 }, ThumpDb = -15, Thump = "AttackThump",
		TierDb = 0.25, HeavySpeed = 0.9, HeavyTunedSpeed = 0.5,
		RollOff = {
			Impact = { Min = 80, Max = 260, Mode = Enum.RollOffMode.Inverse },
			Whoosh = { Min = 90, Max = 300, Mode = Enum.RollOffMode.Inverse },
			Other = { Min = 20, Max = 60, Mode = Enum.RollOffMode.Linear },
		},
		TierSpeed = { 1.06, 1, 0.96, 0.92, 0.85 }, TunedSpeed = { 1, 1, 1, 1, 1 } },
	-- an aiming part (Aim) turns at most this far towards the strike (degrees)
	AimDegrees = 24,
	-- marks on the block: at most this many at once (the oldest goes first)
	Marks = { Own = 8, Reduced = 4, Other = 0 },
	-- impact particle bursts on your own block, at most this many a second (a busy plot never floods the screen; one
	-- building alone never reaches it); a burst's particle count grows with the attack's scale up to BurstGrowth times
	-- (its particles' size grows in full). (Trimmed in the rollout's step 3: 14 a second and 1.6 times cost the phones
	-- about 0.2-0.6 ms of render a frame with all eight dark towers attacking.)
	ImpactsPerSecond = 8,
	BurstGrowth = 1.3,
	-- the jolt (every kind but the turret's Stream; each building's Jolt, the drill's upward): the block pushed along the
	-- hit and back over Seconds; never within QuietAfterTap of your own tap (the tap's squash is the player's), never on a
	-- soft or faded attack, the fence or another plot
	Jolt = { Seconds = 0.22, QuietAfterTap = 0.3 },
	-- a faded station (a later building owned): its attacks Scale times smaller, Db quieter, Interval times slower
	Faded = { Scale = 0.6, Db = -7, Interval = 1.4 },
	-- while the block waits on its last sliver for the player's final blow (AwaitTap): attacks keep going, but soft:
	-- smaller, quieter, slower, low on the block (never near the TAP! prompt above it), no flash or jolt
	Soft = { Scale = 0.7, Db = -5, Interval = 1.7, MaxHeight = 0.45 },
	-- the fence ring (old Ice Pick Posts): a post now and then pecks lightly
	Fence = { Interval = { 2.6, 1.6 }, Db = -19, Scale = 0.7 },
	-- an attack's flash where it lands (reduced effects keep it): seconds, and its size x the attack's scale
	Flash = { Seconds = 0.14, Size = 1.6, Glint = 1.1, GlintSeconds = 0.09 }, -- (Glint: the weighty pilot's white glint at contact)
	-- in-flight attacks when the block goes away (a rescue, a reveal): they hurry home this many times faster
	Abort = 3,
}

-- Each kind's timeline at speed 1, seconds (AttackMotion's <Kind>Times; AttackRules.Duration and StrikeTimes; faster
-- with more copies, up to Rules.MaxSpeed, but a hit-stop keeps its length in real time). All eight hit with weight:
-- anticipation, a fast strike, a hit-stop at contact, a jolt and chips on the block, a recoil that overshoots and
-- settles. Every time, curve and size below (AttackMotion: In, Out, InOut powers; Settle and Wobble: Bounces half-swings
-- past rest, Decay how fast they die away) is a Swing Lab slider (Tunables, group "Building attacks: tuning"). Sizes are
-- studs x the attack's scale (it grows with the tier: TierScale).
AttackConfig.Timings = {
	-- the Ice Pick Post (and the fence's posts): the pick winds back about its pivot (WindDegrees, InOut WindPower), a
	-- breath, then its spring arm, a lazy-tongs of rigid bars turning on pins (CellLength studs a cell; folded at
	-- FoldDegrees from its line), shoots out to the block (Snap, Out SnapPower) as the pick swings into line and bites
	-- ContactDepth into the face; the hit-stop; the arm springs back (Recoil, Out RecoilPower) as the pick kicks up
	-- (KickDegrees) and settles to rest (Settle). The arm fades in and out over ArmFade (it folds away into the post).
	Peck = { WindUp = 0.2, WindDegrees = 55, WindPower = 2, Hang = 0.04, Snap = 0.1, SnapPower = 2.6, ContactDepth = 0.25,
		HitStop = 0.05, Recoil = 0.3, RecoilPower = 2.2, KickDegrees = 16, Settle = 0.25, SettleBounces = 1.5, SettleDecay = 2.4,
		CellLength = 3.4, FoldDegrees = 86, BarWidth = 0.32, BarDepth = 0.18, PinSize = 0.42, ArmFade = 0.08 },
	-- the Chisel Mill: the wheel spins up (a whole number of Turns over the attack, fastest as the chisels leave) and
	-- launches a chisel every Gap from SpinUp; each flies Flight seconds on an arc (Apex: its height, a share of the
	-- distance), turning end over end (Flips) to stab in blade first StickDepth deep; the hit-stop; it quivers about its
	-- tip (QuiverDegrees, Wobble) for Stick seconds, then pops out (PopOut along the face's normal, PopUp, PopGravity,
	-- PopSpin degrees/s) and falls, fading over Fall. Each chisel Length long, Width wide; Spread: across the face.
	Chisel = { SpinUp = 0.3, Gap = 0.1, SpinDown = 0.6, Turns = 2, Flight = 0.26, Apex = 0.15, Flips = 1, HitStop = 0.05,
		StickDepth = 0.5, Stick = 0.22, QuiverDegrees = 7, QuiverBounces = 4, QuiverDecay = 1.5, PopOut = 7, PopUp = 9,
		PopGravity = 50, PopSpin = 540, Fall = 0.45, Length = 4.2, Width = 0.8, Spread = 1 },
	-- the Ice Drill: the bit spins up (SpinUp; Spin turns a second at full speed) and feeds down into the ground along its
	-- own axis (Plunge, Bury studs under), a crack races over the snow to the block (Race; CrackWidth wide, CrackJag of
	-- zigzag, CrackSegments pieces, fading over CrackLife), the bit erupts up under it at EruptAngle from the vertical into
	-- the face (Erupt, EruptDepth into it); the hit-stop; it grinds (Grind, GrindJitter) through the other strikes, sinks
	-- back (Sink) and rises out of the ground at the station, past rest and back (Rise, RiseBounces, RiseDecay)
	Drill = { SpinUp = 0.15, Plunge = 0.22, Race = 0.28, Erupt = 0.08, HitStop = 0.06, Grind = 0.4, Sink = 0.18, Rise = 0.3,
		RiseBounces = 1.3, RiseDecay = 2.4, Spin = 5, Bury = 1, EruptAngle = 35, EruptDepth = 0.4, GrindJitter = 0.1,
		CrackWidth = 0.35, CrackJag = 0.55, CrackSegments = 9, CrackLife = 1.3 },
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
	-- the Heat Lamp: the head turns to the block (Aim, settling past it: AimBounces, AimDecay; at most AimMax degrees),
	-- glows hotter (Heat: a glow of ChargeSize growing in it, the light warming to HeatLight, a Tremble of degrees), then
	-- a pulse of heat travels to the block along a shimmering cone (Travel, Out TravelPower; WidthLamp at the lamp,
	-- WidthBlock at the block, a hot core CoreShare of it in a soft halo HaloShare times it, ConeSee see-through,
	-- Shimmer: its ripples' speed); the hit-stop; the cone holds (Hold) and fades (Fade) as the head kicks back
	-- (KickDegrees) and turns back to rest (Return). The melt spot glows in the look's Light for MeltHot of its life, drips
	-- (DripRate a second for DripTime) and steams; the light flashes on the block (HitLight; LightRange)
	Glow = { Aim = 0.22, AimBounces = 1.2, AimDecay = 2.6, AimMax = 35, Heat = 0.3, ChargeSize = 1.4, Tremble = 1.5,
		Travel = 0.12, TravelPower = 1.6, HitStop = 0.05, Hold = 0.3, Fade = 0.3, Return = 0.35, ReturnBounces = 1.4, ReturnDecay = 2.6,
		KickDegrees = 4, WidthLamp = 0.8, WidthBlock = 3.2, CoreShare = 0.4, HaloShare = 1.8, ConeSee = 0.3, Shimmer = 3,
		LightRange = 14, HeatLight = 2.5, HitLight = 4, DripRate = 10, DripTime = 0.6, MeltHot = 0.45 },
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
	-- the Lava Pump: the pump heaves back (WindUp, InOut WindPower; HeaveDegrees: the lever, the beam), a breath, then
	-- its stroke (Stroke: StrokeDegrees past rest) launches a blob of lava (BlobSize: a glowing core in a darker rim
	-- RimShare bigger, RimSee see-through, stretched along its flight by Stretch) on an arc (Flight; Apex: a share of the
	-- distance, ApexLift studs more), dripping embers (TrailRate a second); it splats on the face (Splat) and is gone over
	-- Splash; the hit-stop; the pump settles (Settle). A turning nozzle (tiers 3-4) aims (at most AimMax degrees) and kicks
	-- up KickDegrees as it fires; a flywheel turns FlyTurns. The burn glows for BurnHot of its life; glowing drips run down
	-- (DripRate a second for DripTime) and cool. The light: LaunchLight at the nozzle, HitLight on the block.
	Arc = { WindUp = 0.25, WindPower = 2, HeaveDegrees = 18, Hang = 0.04, Stroke = 0.08, StrokeDegrees = 10, Flight = 0.42,
		Apex = 0.3, ApexLift = 3, HitStop = 0.06, Splat = 0.08, Splash = 0.35, Settle = 0.45, SettleBounces = 1.6, SettleDecay = 2.4,
		AimMax = 30, KickDegrees = 8, FlyTurns = 1, BlobSize = 1.5, RimShare = 1.3, RimSee = 0.35, Stretch = 0.8, TrailRate = 30,
		DripRate = 12, DripTime = 0.7, BurnHot = 0.5, LightRange = 14, LaunchLight = 3, HitLight = 4 },
	-- the Sun Mirror Tower: the mirror tilts to the sun (Tilt, at most TiltMax degrees), charges (Charge: a sunbeam from
	-- the sky into it, SkyLength studs long, SkyWidth wide, SkySee see-through; a glow of ChargeSize growing on it, the
	-- light to ChargeLight), snaps to the block (Snap, Out SnapPower; at most AimMax degrees) and the beam snaps on at
	-- contact (Width; a CoreShare core in a RimShare rim); the hit-stop; it burns (Burn: the other strikes, each a pulse
	-- PulseWidth wider), is cut (Cut) and the mirror turns back to rest (Return). The spot glows for SearHot of its life.
	Beam = { Tilt = 0.2, TiltMax = 25, Charge = 0.32, Snap = 0.07, SnapPower = 3, AimMax = 35, HitStop = 0.05, Burn = 0.5, Cut = 0.12,
		Return = 0.35, ReturnBounces = 1.4, ReturnDecay = 2.6, Width = 0.9, CoreShare = 0.45, RimShare = 1.6, PulseWidth = 0.35,
		SkyLength = 40, SkyWidth = 1.4, SkySee = 0.55, ChargeSize = 1.6, LightRange = 16, ChargeLight = 2.5, HitLight = 4, SearHot = 0.4 },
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
	-- (not bursts: the lava blob's embers in flight, Timings.Arc.TrailRate a second, and the burn's glowing drips,
	-- DripRate a second)
	-- (the drill's spray of ice where it bursts out of the ground, Count at once, up along its eruption)
	Erupt = { Texture = "IceChip", Fallback = "Snowflake", Colour = "Chip", Count = 14, Size = { 0.8, 0.3 }, Lifetime = { 0.5, 0.9 },
		Speed = { 12, 20 }, Spread = 30, Gravity = 45, Spin = 300 },
	LavaTrail = { Texture = "Ember", Colour = "Flame", Size = { 0.5, 0.1 }, Lifetime = { 0.3, 0.5 }, Speed = { 0.5, 1.5 },
		Spread = 180, Gravity = 20, LightEmission = 0.8 },
	LavaDrip = { Texture = "WaterDroplet", Colour = "Flame", Size = { 0.4, 0.25 }, Lifetime = { 0.5, 0.8 }, Speed = { 0.3, 1 },
		Spread = 20, Gravity = 25, Direction = "Down", LightEmission = 0.7 },
}
-- Each kind's bursts where it lands; from tier SparksFrom (Frost-tech) the mechanical ones (Peck, Chisel, Drill, Swing)
-- add sparks in the attack's colour. (The turret's splash is its fire's own: AttackConfig.Fire.)
AttackConfig.Impacts = {
	Peck = { "Chips" }, Chisel = { "Chips" }, Drill = { "BigChips", "Dust", "Puff" }, Swing = { "BigChips", "Dust", "Puff" },
	Glow = { "Steam", "Chips" }, Arc = { "Drops", "Steam", "Chips" }, Beam = { "Sparks", "Shimmer", "Chips" },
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

-- The attacks' numbers the Swing Lab tunes live (F4, group "Building attacks: tuning"; Sub: one of LabSubs): Path is
-- "<Kind>.<name>" in Timings ("Swing.WindUp", "Peck.Snap"), "Fire.<name>" in Fire ("Fire.Heat.3": a tier's; a colour's
-- channel: "Fire.Palettes.Fire.Body.R", 0-255), or "Look.<building id>.Tiers.<tier>.<key>.<channel>" a look's colour
-- ("Look.HeatLamp.Tiers.3.Light.G"; "...Piece.Colour.R": the pick's arm, the chisels). Each Min..Max, Step; Unit "s"
-- (shown in ms), "deg", "x".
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
	{ "Pick", "Ice Pick Post: the spring arm" },
	{ "Lamp", "Heat Lamp: the heat pulse" },
	{ "Mill", "Chisel Mill: the flying chisels" },
	{ "Drill", "Ice Drill: under the snow" },
	{ "Pump", "Lava Pump: the lava blob" },
	{ "Mirror", "Sun Mirror Tower: the sunbeam" },
	{ "IcePickPostColours", "Ice Pick Post colours (tiers 1-5)" },
	{ "HeatLampColours", "Heat Lamp colours (tiers 1-5)" },
	{ "ChiselMillColours", "Chisel Mill colours (tiers 1-5)" },
	{ "IceDrillColours", "Ice Drill colours (tiers 1-5)" },
	{ "LavaPumpColours", "Lava Pump colours (tiers 1-5)" },
	{ "SunMirrorTowerColours", "Sun Mirror Tower colours (tiers 1-5)" },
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
-- the other six's numbers (the rollout): each kind's, in its order
do
	local function add(sub, kind, list)
		for _, item in list do
			table.insert(AttackConfig.Tunables, tune(kind .. "." .. item[1], sub, item[2], item[3], item[4], item[5], item[6]))
		end
	end
	add("Pick", "Peck", {
		{ "WindUp", "Wind-up (the pick swings back)", 0.1, 0.4, 0.01, "s" }, { "WindDegrees", "Wind-up: how far back", 0, 90, 1, "deg" },
		{ "WindPower", "Wind-up: ease power", 1, 4, 0.1 }, { "Hang", "Breath at the top", 0, 0.15, 0.01, "s" },
		{ "Snap", "Snap: the arm shoots out", 0.05, 0.25, 0.01, "s" }, { "SnapPower", "Snap: slows as it lands", 1, 5, 0.1 },
		{ "ContactDepth", "Contact: into the face (studs)", 0, 0.8, 0.05 }, { "HitStop", "Hit-stop", 0.04, 0.08, 0.005, "s" },
		{ "Recoil", "Recoil: the arm springs back", 0.1, 0.6, 0.01, "s" }, { "RecoilPower", "Recoil: ease power", 1, 4, 0.1 },
		{ "KickDegrees", "Recoil: the pick kicks up", 0, 40, 1, "deg" }, { "Settle", "Pick settles", 0.1, 0.6, 0.01, "s" },
		{ "SettleBounces", "Settle: overshoots", 0, 4, 0.1 }, { "SettleDecay", "Settle: dying away", 1, 5, 0.1 },
		{ "CellLength", "Arm: studs a cell", 1.5, 6, 0.1 }, { "FoldDegrees", "Arm: folded at", 70, 89, 0.5, "deg" },
		{ "BarWidth", "Arm: bar width", 0.1, 0.8, 0.01 }, { "BarDepth", "Arm: bar depth", 0.05, 0.5, 0.01 },
		{ "PinSize", "Arm: pin size", 0.1, 1, 0.01 }, { "ArmFade", "Arm: fades in and out", 0, 0.3, 0.01, "s" },
	})
	add("Lamp", "Glow", {
		{ "Aim", "Head turns to aim", 0.1, 0.5, 0.01, "s" }, { "AimBounces", "Aim: overshoots", 0, 4, 0.1 },
		{ "AimDecay", "Aim: settles", 1, 5, 0.1 }, { "AimMax", "Aim: at most", 0, 60, 1, "deg" },
		{ "Heat", "Glows hotter", 0.1, 0.6, 0.01, "s" }, { "ChargeSize", "Glow in the head: size", 0.3, 4, 0.05 },
		{ "Tremble", "Trembles as it heats", 0, 5, 0.1, "deg" }, { "Travel", "Heat pulse travels", 0.05, 0.3, 0.01, "s" },
		{ "TravelPower", "Pulse: slows as it goes", 1, 3, 0.1 }, { "HitStop", "Hit-stop", 0.04, 0.08, 0.005, "s" },
		{ "Hold", "Cone holds", 0.05, 0.8, 0.01, "s" }, { "Fade", "Cone fades", 0.1, 0.8, 0.01, "s" },
		{ "Return", "Head turns back", 0.2, 0.6, 0.01, "s" }, { "ReturnBounces", "Return: overshoots", 0, 4, 0.1 },
		{ "ReturnDecay", "Return: settles", 1, 5, 0.1 }, { "KickDegrees", "Head kicks back at contact", 0, 15, 0.5, "deg" },
		{ "WidthLamp", "Cone width at the lamp", 0.2, 3, 0.05 }, { "WidthBlock", "Cone width at the block", 0.5, 8, 0.1 },
		{ "CoreShare", "Cone core: share", 0.1, 0.9, 0.01, "x" }, { "HaloShare", "Cone halo: width", 1, 4, 0.1, "x" },
		{ "ConeSee", "Cone: see-through", 0, 0.9, 0.05 }, { "Shimmer", "Cone: shimmer speed", 0, 10, 0.1 },
		{ "LightRange", "Light: range", 4, 40, 0.5 }, { "HeatLight", "Light: heating", 0, 10, 0.1 },
		{ "HitLight", "Light: on the block", 0, 15, 0.1 }, { "DripRate", "Melt drips (a second)", 0, 40, 1 },
		{ "DripTime", "Melt drips: how long", 0, 2, 0.05, "s" }, { "MeltHot", "Melt spot: glowing share of its life", 0, 1, 0.05, "x" },
	})
	add("Mill", "Chisel", {
		{ "SpinUp", "Wheel spins up", 0.1, 0.6, 0.01, "s" }, { "Gap", "Chisels: time apart", 0.03, 0.3, 0.01, "s" },
		{ "SpinDown", "Wheel slows down", 0.2, 1.2, 0.01, "s" }, { "Turns", "Wheel: turns", 0, 6, 1 },
		{ "Flight", "Chisel's flight", 0.12, 0.5, 0.01, "s" }, { "Apex", "Flight: arc height", 0, 0.5, 0.01, "x" },
		{ "Flips", "Flight: turns end over end", 0, 3, 1 }, { "HitStop", "Hit-stop", 0.04, 0.08, 0.005, "s" },
		{ "StickDepth", "Stabs in (studs)", 0, 1.5, 0.05 }, { "Stick", "Stuck in the ice", 0.05, 0.6, 0.01, "s" },
		{ "QuiverDegrees", "Quivers", 0, 20, 0.5, "deg" }, { "QuiverBounces", "Quiver: shakes", 1, 8, 0.1 },
		{ "QuiverDecay", "Quiver: dying away", 0.5, 4, 0.1 }, { "PopOut", "Pops out: speed off the face", 0, 20, 0.5 },
		{ "PopUp", "Pops out: speed up", 0, 20, 0.5 }, { "PopGravity", "Falling: gravity", 10, 120, 1 },
		{ "PopSpin", "Falling: spin", 0, 1440, 10, "deg" }, { "Fall", "Falls and fades", 0.2, 1, 0.01, "s" },
		{ "Length", "Chisel length", 1, 7, 0.05 }, { "Width", "Chisel width", 0.2, 1.6, 0.01 },
		{ "Spread", "Across the face", 0, 2, 0.05 },
	})
	add("Drill", "Drill", {
		{ "SpinUp", "Bit spins up", 0.05, 0.4, 0.01, "s" }, { "Plunge", "Plunges into the ground", 0.1, 0.5, 0.01, "s" },
		{ "Race", "Crack races to the block", 0.1, 0.6, 0.01, "s" }, { "Erupt", "Erupts under the block", 0.04, 0.2, 0.01, "s" },
		{ "HitStop", "Hit-stop", 0.04, 0.08, 0.005, "s" }, { "Grind", "Grinds", 0.1, 0.8, 0.01, "s" },
		{ "Sink", "Sinks back", 0.1, 0.4, 0.01, "s" }, { "Rise", "Rises at the station", 0.15, 0.6, 0.01, "s" },
		{ "RiseBounces", "Rise: overshoots", 0, 4, 0.1 }, { "RiseDecay", "Rise: settles", 1, 5, 0.1 },
		{ "Spin", "Spin (turns a second)", 0, 12, 0.1 }, { "Bury", "Buried under the snow (studs)", 0, 3, 0.1 },
		{ "EruptAngle", "Erupts at (from upright)", 0, 60, 1, "deg" }, { "EruptDepth", "Into the face (studs)", 0, 1.2, 0.05 },
		{ "GrindJitter", "Grind: judder", 0, 0.4, 0.01 }, { "CrackWidth", "Crack: width", 0.1, 1, 0.01 },
		{ "CrackJag", "Crack: zigzag", 0, 1.5, 0.05 }, { "CrackSegments", "Crack: pieces", 3, 16, 1 },
		{ "CrackLife", "Crack: fades over", 0.3, 3, 0.05, "s" },
	})
	add("Pump", "Arc", {
		{ "WindUp", "Pump heaves back", 0.1, 0.5, 0.01, "s" }, { "WindPower", "Heave: ease power", 1, 4, 0.1 },
		{ "HeaveDegrees", "Heave: how far", 0, 40, 1, "deg" }, { "Hang", "Breath at the top", 0, 0.15, 0.01, "s" },
		{ "Stroke", "Stroke (launches the lava)", 0.04, 0.2, 0.01, "s" }, { "StrokeDegrees", "Stroke: past rest", 0, 30, 1, "deg" },
		{ "Flight", "Lava's flight", 0.2, 0.8, 0.01, "s" }, { "Apex", "Flight: arc height", 0, 0.6, 0.01, "x" },
		{ "ApexLift", "Flight: more height (studs)", 0, 10, 0.1 }, { "HitStop", "Hit-stop", 0.04, 0.08, 0.005, "s" },
		{ "Splat", "Splats on the face", 0.03, 0.2, 0.01, "s" }, { "Splash", "Splash fades", 0.1, 0.8, 0.01, "s" },
		{ "Settle", "Pump settles", 0.2, 0.9, 0.01, "s" }, { "SettleBounces", "Settle: overshoots", 0, 4, 0.1 },
		{ "SettleDecay", "Settle: dying away", 1, 5, 0.1 }, { "AimMax", "Nozzle aims: at most", 0, 60, 1, "deg" },
		{ "KickDegrees", "Nozzle kicks up", 0, 20, 0.5, "deg" }, { "FlyTurns", "Flywheel turns", 0, 4, 1 },
		{ "BlobSize", "Lava blob: size", 0.5, 4, 0.05 }, { "RimShare", "Blob rim: bigger by", 1, 2, 0.01, "x" },
		{ "RimSee", "Blob rim: see-through", 0, 0.9, 0.05 }, { "Stretch", "Blob: stretched in flight", 0, 2, 0.05, "x" },
		{ "TrailRate", "Ember trail (a second)", 0, 80, 1 }, { "DripRate", "Glowing drips (a second)", 0, 40, 1 },
		{ "DripTime", "Glowing drips: how long", 0, 2, 0.05, "s" }, { "BurnHot", "Burn: glowing share of its life", 0, 1, 0.05, "x" },
		{ "LightRange", "Light: range", 4, 40, 0.5 }, { "LaunchLight", "Light: at the nozzle", 0, 10, 0.1 },
		{ "HitLight", "Light: on the block", 0, 15, 0.1 },
	})
	add("Mirror", "Beam", {
		{ "Tilt", "Mirror tilts to the sun", 0.1, 0.5, 0.01, "s" }, { "TiltMax", "Tilt: at most", 0, 50, 1, "deg" },
		{ "Charge", "Charges", 0.1, 0.8, 0.01, "s" }, { "Snap", "Snaps to the block", 0.03, 0.2, 0.005, "s" },
		{ "SnapPower", "Snap: slows as it lands", 1, 5, 0.1 }, { "AimMax", "Aim: at most", 0, 60, 1, "deg" },
		{ "HitStop", "Hit-stop", 0.04, 0.08, 0.005, "s" }, { "Burn", "Burns", 0.1, 1.2, 0.01, "s" },
		{ "Cut", "Beam cut", 0.04, 0.4, 0.01, "s" }, { "Return", "Mirror turns back", 0.2, 0.6, 0.01, "s" },
		{ "ReturnBounces", "Return: overshoots", 0, 4, 0.1 }, { "ReturnDecay", "Return: settles", 1, 5, 0.1 },
		{ "Width", "Beam width", 0.2, 3, 0.05 }, { "CoreShare", "Beam core: share", 0.1, 0.9, 0.01, "x" },
		{ "RimShare", "Beam rim: width", 1, 3, 0.05, "x" }, { "PulseWidth", "Pulses: wider by", 0, 1, 0.05, "x" },
		{ "SkyLength", "Sunbeam from the sky: length", 5, 120, 1 }, { "SkyWidth", "Sunbeam: width", 0.2, 4, 0.05 },
		{ "SkySee", "Sunbeam: see-through", 0, 0.95, 0.05 }, { "ChargeSize", "Glow on the mirror: size", 0.3, 4, 0.05 },
		{ "LightRange", "Light: range", 4, 40, 0.5 }, { "ChargeLight", "Light: charging", 0, 10, 0.1 },
		{ "HitLight", "Light: on the block", 0, 15, 0.1 }, { "SearHot", "Spot: glowing share of its life", 0, 1, 0.05, "x" },
	})
	-- each tier's colours: the attack's Colour and Light, the pick's arm and the chisels (Piece), the drill's crack
	local labels = { Colour = "colour", Light = "hot core", Rim = "rim", ["Piece.Colour"] = "arm / chisel", ["Piece.Glow"] = "pins / blades glow",
		Crack = "crack" }
	for _, id in { "IcePickPost", "HeatLamp", "ChiselMill", "IceDrill", "LavaPump", "SunMirrorTower" } do
		for tier = 1, 5 do
			local look = AttackConfig.Buildings[id].Tiers[tier]
			for _, key in { "Colour", "Light", "Rim", "Piece.Colour", "Piece.Glow", "Crack" } do
				local value = look
				for _, part in string.split(key, ".") do
					value = type(value) == "table" and value[part] or nil
				end
				if typeof(value) == "Color3" then
					for _, channel in { "R", "G", "B" } do
						table.insert(AttackConfig.Tunables, tune(`Look.{id}.Tiers.{tier}.{key}.{channel}`, id .. "Colours",
							`Tier {tier} {labels[key]}: {channel}`, 0, 255, 1))
					end
				end
			end
		end
	end
end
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
	local node = if parts[1] == "Fire" then AttackConfig.Fire elseif parts[1] == "Look" then AttackConfig.Buildings else AttackConfig.Timings[parts[1]]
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
