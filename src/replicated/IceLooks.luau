--[[
IceLooks: how the ice block looks (docs/GAME_DESIGN.md, "Glacier depth", "The ice block" and
"Technical design"). Display only; the client's IceBlocks draws from it.

 * Layers[n] (LayerConfig layer numbers): the ice's Color, Material, Transparency at the start (more
   frost, so the silhouette is a blur) and Clear (the transparency at the last crack stage), and an
   Extra effect: "Bubbles" (Ancient Ice), "Sparkles" (Crystal Ice), "Veins" (Primordial Ice),
   "InnerLight" (Frozen Core).
 * Glow[rarity]: the light inside the block, from the moment it arrives: none for Common; Mode "Pulse"
   (Legendary) breathes, "Rainbow" (Mythic) cycles the hue.
 * The redesigned look (below: New, LayerLooks, Rarities, Creature, Auras) is drawn by IceBlockLook.
 * Silhouette: the creature inside is SilhouetteShare of the block's height.
 * Stages (by crack stage 0-4): how the inside reads. 0 = a dark blur behind heavy frost; 1 hairline
   cracks; 2 chunks fall, the shape is clear; 3 the eyes show and blink; 4 it wiggles, the glow
   brightens, a heartbeat.
]]
local IceLooks = {}

IceLooks.Layers = {
	{ Color = Color3.fromRGB(240, 246, 255), Material = Enum.Material.Snow, Transparency = 0.32, Clear = 0.2 }, -- Fresh Snow: packed white snow, soft edges
	{ Color = Color3.fromRGB(170, 218, 255), Material = Enum.Material.Ice, Transparency = 0.42, Clear = 0.6 }, -- Blue Ice: clear pale blue
	{ Color = Color3.fromRGB(55, 105, 205), Material = Enum.Material.Ice, Transparency = 0.38, Clear = 0.55, Extra = "Bubbles" }, -- Ancient Ice
	{ Color = Color3.fromRGB(160, 238, 255), Material = Enum.Material.Glass, Transparency = 0.45, Clear = 0.62, Extra = "Sparkles" }, -- Crystal Ice
	{ Color = Color3.fromRGB(22, 98, 108), Material = Enum.Material.Ice, Transparency = 0.36, Clear = 0.52, Extra = "Veins", VeinColor = Color3.fromRGB(80, 255, 220) }, -- Primordial Ice
	-- (see-through dark ice: near-opaque black glass hid the silhouette, the veins and any rarity glow)
	{ Color = Color3.fromRGB(30, 34, 60), Material = Enum.Material.Ice, Transparency = 0.45, Clear = 0.6, Extra = "InnerLight", VeinColor = Color3.fromRGB(255, 120, 60) }, -- Frozen Core
}

IceLooks.Glow = {
	Uncommon = { Color = Color3.fromRGB(110, 230, 140), Brightness = 1.5, Range = 14 },
	Rare = { Color = Color3.fromRGB(110, 180, 255), Brightness = 2.5, Range = 18 },
	Epic = { Color = Color3.fromRGB(185, 95, 255), Brightness = 3, Range = 20 },
	-- (amber, not gold: gold light through the blue ice read lime green)
	Legendary = { Color = Color3.fromRGB(255, 120, 20), Brightness = 4, Range = 24, Mode = "Pulse" },
	Mythic = { Color = Color3.fromRGB(255, 255, 255), Brightness = 4.5, Range = 26, Mode = "Rainbow" },
}

-- The final blow (the block waits on its last sliver for its owner's own hit: the plot's AwaitTap): the light glows
-- brighter by Boost and pulses PulseSpeed times a second (Glow lights a Common block, which has none of its own), the
-- look's glow strengthens, and the block swells gently by Swell (a share of its size) with each pulse.
IceLooks.NextBlockFade = 0.3 -- seconds: the next block fading in once a grand reveal ends (IceBlocks.ShowNext)
IceLooks.Ready = { Glow = { Color = Color3.fromRGB(205, 240, 255), Brightness = 2.2, Range = 16 }, Boost = 1.6, PulseSpeed = 5, Swell = 0.035 }

-- Flying ice (the shatter's pieces, the crack stages' chunks, debris: Effects.Flying) fades out of the camera's way, like
-- PetFade does for pets: a piece whose nearest side comes within Near studs of the camera (fading in over Soft studs
-- before that), one drawn bigger than Big of the screen's height across (a slab right in front of the lens), or, while a
-- full reveal is up, one crossing the view of its silhouette (any of it over the reveal's card, nearer the camera than
-- CrossDepth of the way to the broken block). Fades out at InSpeed (quick), back at OutSpeed.
IceLooks.PieceFade = { Near = 4, Soft = 3, Big = 0.18, CrossDepth = 0.7, InSpeed = 25, OutSpeed = 6 }

-- The rarity colours used by banners and labels (also the Book's page tabs).
IceLooks.RarityColors = {
	Common = Color3.fromRGB(205, 215, 230),
	Uncommon = Color3.fromRGB(110, 225, 130),
	Rare = Color3.fromRGB(90, 170, 255),
	Epic = Color3.fromRGB(185, 105, 255),
	Legendary = Color3.fromRGB(255, 200, 50),
	Mythic = Color3.fromRGB(255, 110, 200),
}

IceLooks.SilhouetteShare = 0.6
IceLooks.BlockWidthShare = 0.8 -- the block is this wide (and deep) for its height
IceLooks.SledDistance = 46 -- studs behind the mound the next block slides in from
IceLooks.SledSeconds = 0.9 -- the slide itself (the rest of the wait the block is out of sight)
IceLooks.GlowBoostAtStage4 = 1.8
IceLooks.Particles = { Chips = 5, Sparkles = 3, Shards = 26, Fountain = 40 } -- halved with reduced effects

-- The sparks your taps throw (and a sword's trail), by tool tier (docs/GAME_DESIGN.md, "Tools": "each tier gets
-- its own spark colour").
IceLooks.ToolSparks = {
	Color3.fromRGB(255, 170, 90), -- Wooden Pick: warm orange
	Color3.fromRGB(215, 215, 205), -- Stone Hammer: pale grey
	Color3.fromRGB(255, 140, 70), -- Copper Axe: copper
	Color3.fromRGB(235, 245, 255), -- Iron Pick: white-hot
	Color3.fromRGB(190, 220, 255), -- Steel Sword: steel blue
	Color3.fromRGB(140, 230, 255), -- Frost Spear: frost
	Color3.fromRGB(255, 215, 70), -- Gold Hammer: gold
	Color3.fromRGB(110, 245, 255), -- Crystal Axe: crystal cyan
	Color3.fromRGB(150, 205, 255), -- Ice Drill: ice blue
	Color3.fromRGB(90, 200, 255), -- Diamond Sword: diamond blue
	Color3.fromRGB(255, 120, 40), -- Flame Pick: fire
	Color3.fromRGB(255, 238, 90), -- Thunder Hammer: lightning
	Color3.fromRGB(90, 255, 170), -- Aurora Blade: aurora green
	Color3.fromRGB(255, 75, 30), -- Lava Axe: lava
	Color3.fromRGB(255, 240, 170), -- Starfall Spear: starlight
	Color3.fromRGB(90, 170, 255), -- Comet Hammer: comet blue
	Color3.fromRGB(205, 120, 255), -- Cosmic Pick: violet
	Color3.fromRGB(255, 170, 240), -- Starbreaker: starburst pink
	-- the exclusive tools (UpgradeConfig.ExclusiveTools: the daily calendar's), by their look tier
	[19] = Color3.fromRGB(170, 245, 255), -- Frostfang Twinblade: frost cyan-white
	[20] = Color3.fromRGB(140, 255, 200), -- Aurora Scythe: aurora green
}

-- The magical tools (tiers 11-18; docs/GAME_DESIGN.md, "The tools' look"): a soft light in the tool's spark colour
-- (Light: range in studs, brightness), the swing trail on every family (not only swords), and a hit effect in its
-- theme at the strike (Hit: a MagicHits entry). Reduced effects keeps the tools and drops all three (ToolFX).
-- The light grows brighter from tier 11 to tier 18 (the held aura's light: ToolAura).
IceLooks.ToolMagic = {
	[11] = { Hit = "Embers", Light = { 6, 0.7 } }, -- Flame Pick: fire
	[12] = { Hit = "Lightning", Light = { 6.5, 0.8 } }, -- Thunder Hammer
	[13] = { Hit = "Aurora", Light = { 7, 0.9 } }, -- Aurora Blade
	[14] = { Hit = "Lava", Light = { 7.5, 1.0 } }, -- Lava Axe
	[15] = { Hit = "Starfall", Light = { 8, 1.1 } }, -- Starfall Spear: falling stars
	[16] = { Hit = "Comet", Light = { 8.5, 1.25 } }, -- Comet Hammer: comet fire
	[17] = { Hit = "Cosmic", Light = { 9, 1.4 } }, -- Cosmic Pick: cosmic sparkles
	[18] = { Hit = "Starburst", Light = { 10, 1.6 } }, -- Starbreaker: the big starburst
	-- the exclusive tools, as strong as the top tiers
	[19] = { Hit = "FrostBurst", Light = { 9.5, 1.5 } }, -- Frostfang Twinblade: a burst of frost
	[20] = { Hit = "AuroraSweep", Light = { 10, 1.6 } }, -- Aurora Scythe: a sweep of aurora light
}
-- The themed hit effects: particles burst out of the strike point (EffectsConfig textures), along the face's normal.
--   Texture, Colours (start, end), Count, Speed {min, max}, Spread (degrees), Size {start, end} (studs), Life {min, max}
--   (seconds), Gravity (studs/s^2, + pulls down, - floats up), Spin (degrees/s), Light (0-1 additive: kept low, since added
--   light vanishes against snow and sky), and Flash {size, seconds} (a soft glow at the point).
local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end
IceLooks.MagicHits = {
	Embers = { Texture = "Ember", Colours = { c(255, 210, 70), c(255, 70, 20) }, Count = 22, Speed = { 5, 11 }, Spread = 60,
		Size = { 1.8, 0.3 }, Life = { 0.7, 1.1 }, Gravity = -10, Spin = 120, Light = 0.35, Flash = { 5, 0.2 } },
	Lightning = { Texture = "Sparkle", Colours = { c(255, 255, 220), c(255, 225, 60) }, Count = 18, Speed = { 10, 20 }, Spread = 80,
		Size = { 1.4, 0 }, Life = { 0.25, 0.45 }, Gravity = 0, Spin = 0, Light = 0.5, Flash = { 6, 0.16 } },
	Aurora = { Texture = "SoftGlow", Colours = { c(90, 255, 170), c(180, 120, 255) }, Count = 9, Speed = { 3, 6 }, Spread = 70,
		Size = { 3, 0 }, Life = { 0.9, 1.3 }, Gravity = -5, Spin = 40, Light = 0.3, Flash = { 4, 0.2 } },
	Lava = { Texture = "Ember", Colours = { c(255, 220, 80), c(230, 50, 10) }, Count = 16, Speed = { 10, 16 }, Spread = 45,
		Size = { 1.3, 0.5 }, Life = { 0.6, 0.95 }, Gravity = 34, Spin = 60, Light = 0.3, Flash = { 4, 0.16 } },
	Starfall = { Texture = "Star", Colours = { c(255, 250, 210), c(255, 210, 90) }, Count = 12, Speed = { 5, 11 }, Spread = 70,
		Size = { 1.8, 0.3 }, Life = { 0.8, 1.2 }, Gravity = 12, Spin = 180, Light = 0.4, Flash = { 4, 0.18 } },
	Comet = { Texture = "Sparkle", Colours = { c(200, 240, 255), c(60, 150, 255) }, Count = 18, Speed = { 8, 14 }, Spread = 45,
		Size = { 2.2, 0 }, Life = { 0.5, 0.85 }, Gravity = 4, Spin = 0, Light = 0.5, Flash = { 6, 0.22 } },
	Cosmic = { Texture = "Star", Colours = { c(230, 170, 255), c(120, 60, 255) }, Count = 14, Speed = { 3, 9 }, Spread = 90,
		Size = { 1.5, 0 }, Life = { 0.8, 1.2 }, Gravity = -3, Spin = 240, Light = 0.4, Flash = { 5, 0.2 } },
	Starburst = { Texture = "Star", Colours = { c(255, 245, 200), c(255, 140, 230) }, Count = 26, Speed = { 14, 28 }, Spread = 180,
		Size = { 3.2, 0 }, Life = { 0.6, 1.0 }, Gravity = 0, Spin = 200, Light = 0.5, Flash = { 11, 0.28 } },
	FrostBurst = { Texture = "Snowflake", Colours = { c(255, 255, 255), c(120, 225, 255) }, Count = 22, Speed = { 8, 16 }, Spread = 90,
		Size = { 1.6, 0.2 }, Life = { 0.6, 1.0 }, Gravity = 6, Spin = 220, Light = 0.4, Flash = { 7, 0.22 } },
	AuroraSweep = { Texture = "SoftGlow", Colours = { c(120, 255, 190), c(200, 120, 255) }, Count = 16, Speed = { 6, 12 }, Spread = 120,
		Size = { 3.2, 0 }, Life = { 0.7, 1.1 }, Gravity = -4, Spin = 60, Light = 0.4, Flash = { 9, 0.26 } },
	-- the middle tiers' small hits (ToolAuras[6-10].Hit)
	Frost = { Texture = "Snowflake", Colours = { c(240, 250, 255), c(150, 220, 255) }, Count = 9, Speed = { 4, 8 }, Spread = 70,
		Size = { 0.9, 0.2 }, Life = { 0.5, 0.8 }, Gravity = 6, Spin = 120, Light = 0.2 },
	GoldGlint = { Texture = "Sparkle", Colours = { c(255, 250, 200), c(255, 200, 50) }, Count = 8, Speed = { 5, 10 }, Spread = 60,
		Size = { 1.1, 0 }, Life = { 0.3, 0.5 }, Gravity = 4, Spin = 0, Light = 0.4 },
	CrystalShards = { Texture = "Sparkle", Colours = { c(220, 255, 255), c(90, 235, 255) }, Count = 10, Speed = { 6, 11 }, Spread = 70,
		Size = { 0.9, 0 }, Life = { 0.35, 0.6 }, Gravity = 8, Spin = 90, Light = 0.35 },
	FrostSpray = { Texture = "SoftGlow", Colours = { c(235, 248, 255), c(170, 215, 255) }, Count = 8, Speed = { 6, 10 }, Spread = 35,
		Size = { 1.4, 0.2 }, Life = { 0.35, 0.6 }, Gravity = 3, Spin = 30, Light = 0.15 },
	DiamondGlint = { Texture = "Star", Colours = { c(255, 255, 255), c(120, 210, 255) }, Count = 8, Speed = { 4, 9 }, Spread = 80,
		Size = { 1.0, 0 }, Life = { 0.3, 0.55 }, Gravity = 0, Spin = 160, Light = 0.4 },
}

-- The held aura (docs/GAME_DESIGN.md, "The tools' look"; client ToolAura): a player's tool shows their progress while
-- they walk round, like the buildings' auras. Tiers 1-5 none (plain materials); 6-10 a subtle aura in the tool's theme
-- and a small hit of their own (Hit: a MagicHits entry, ToolFX.Hit); 11-18 a strong one growing with the tier, their
-- glow meshes breathing (Pulse) and the magic light (ToolMagic.Light). It flares on each hit and on the "New tool!"
-- moment. Emitters (tool space: the Handle's axes, +Y up the handle, the striking side toward -X):
--   From "Head" (from the tool's biggest striking mesh: its whole volume) or "Point" (an attachment at Anchor, "Tip",
--   "TrailA", "TrailB" or "Mid" between the trail's ends, plus At); Dir (the way it emits, default up the handle);
--   Orbit { Radius, Normal, Speed } (the point circles the anchor: the Cosmic Pick's motes); Locked (to the tool);
--   Texture, Colours (start, end), Rate (/s), Life {min, max}, Size {start, end}, Speed {min, max}, Spread (degrees),
--   Gravity (+ pulls down, - floats up), Drag, Spin (degrees/s), Alpha (start transparency), Light (0-1 additive).
-- Extras: Arcs (flickering Beams between two points: the Thunder Hammer's fins), Ribbon (a waving Beam along the blade:
-- the Aurora Blade), Shift (the glow meshes whose names end in Part cycle through Colours every Seconds: the Aurora
-- Scythe's blade of shifting aurora light).
IceLooks.ToolAuraRules = {
	FirstTier = 6, -- tiers below have no aura
	OtherRate = 0.5, -- other players' tools: half rate within OtherDistance...
	OtherDistance = 70, -- ...and no particles, beams or light beyond
	-- your own tool: its particles (and trail) stop only while its head overlaps your ice block on screen (in front of
	-- it): never over your view of the block or the creature, and otherwise always on, close to the camera or not
	OverlapMargin = 4, -- pixels of slack round the block's box on screen
	HitFlare = { Seconds = 0.45, Rate = 3, Light = 2 }, -- every hit: rates x3, the light x2, easing back
	NewToolFlare = { Seconds = 1.6, Rate = 5, Light = 2.6 }, -- the "New tool!" moment
	Pulse = { Speed = 2.4, Depth = 0.4 }, -- tiers 11-18: the glow meshes breathe (Transparency 0 to Depth)
	-- how strong each tier's aura is: its particles' sizes times this, their rates times 1 + (Grow - 1) * GrowRate (not
	-- the Locked ones: the Starbreaker's star rays keep their size)
	Grow = { [6] = 1.5, [7] = 1.5, [8] = 1.55, [9] = 1.55, [10] = 1.6, [11] = 2.0, [12] = 2.05, [13] = 2.1, [14] = 2.2,
		[15] = 2.25, [16] = 2.3, [17] = 2.4, [18] = 2.5, [19] = 2.4, [20] = 2.5 },
	GrowRate = 0.7,
	Moving = { Speed = 3, Rate = 2 }, -- while the holder moves faster than Speed (studs/s): rates x Rate, a trail of particles
	-- tiers 11-18: a ribbon trail behind the striking end as the tool moves (walking, turning, swinging), in the tool's colour
	Trail = { FromTier = 11, Lifetime = 0.35, Transparency = { 0.45, 1 }, Width = { 1, 0.1 }, Light = 0.5, FromShare = 0.65 }, -- (FromShare:
	-- the trail runs from this share of the way along TrailA to TrailB, so only the outer third of a long blade trails)
	Golden = { c(255, 245, 190), c(255, 190, 40) }, -- the golden skin: every aura colour gold
	Candy = { c(255, 255, 255), c(230, 30, 50) }, -- the candy-cane skin: red and white sparkles
	CandySparkles = { Texture = "Sparkle", From = "Head", Rate = 5, Life = { 0.4, 0.7 }, Size = { 0.6, 0 }, Speed = { 0.2, 0.8 },
		Spread = 180, Light = 0.4 },
}
local V3 = Vector3.new
IceLooks.ToolAuras = {
	[6] = { Hit = "Frost", Emitters = { -- Frost Spear: frost mist and snowflakes
		{ Texture = "SoftGlow", From = "Head", Colours = { c(225, 245, 255), c(170, 220, 255) }, Rate = 2.5, Life = { 1.2, 1.8 },
			Size = { 1.0, 1.8 }, Speed = { 0.2, 0.6 }, Spread = 180, Gravity = 0.6, Alpha = 0.75, Light = 0.1 },
		{ Texture = "Snowflake", From = "Head", Colours = { c(255, 255, 255), c(190, 230, 255) }, Rate = 3, Life = { 1.2, 1.8 },
			Size = { 0.35, 0.15 }, Speed = { 0.4, 1 }, Spread = 180, Gravity = 2, Spin = 90, Light = 0.2 },
	} },
	[7] = { Hit = "GoldGlint", Emitters = { -- Gold Hammer: gold glints
		{ Texture = "Sparkle", From = "Head", Colours = { c(255, 250, 210), c(255, 205, 60) }, Rate = 3, Life = { 0.4, 0.7 },
			Size = { 0.7, 0 }, Speed = { 0, 0.2 }, Spread = 180, Light = 0.6 },
	} },
	[8] = { Hit = "CrystalShards", Emitters = { -- Crystal Axe: crystal sparkles
		{ Texture = "Sparkle", From = "Head", Colours = { c(230, 255, 255), c(100, 235, 255) }, Rate = 4, Life = { 0.5, 0.9 },
			Size = { 0.55, 0 }, Speed = { 0.2, 0.6 }, Spread = 180, Spin = 60, Light = 0.5 },
	} },
	[9] = { Hit = "FrostSpray", Emitters = { -- Ice Drill: a frosty spray off the bit
		{ Texture = "Snowflake", From = "Point", Anchor = "Tip", Dir = V3(0, 1, 0), Colours = { c(255, 255, 255), c(180, 225, 255) },
			Rate = 4, Life = { 0.4, 0.7 }, Size = { 0.35, 0.1 }, Speed = { 2, 4 }, Spread = 30, Gravity = 4, Spin = 120, Light = 0.2 },
		{ Texture = "SoftGlow", From = "Point", Anchor = "Tip", Dir = V3(0, 1, 0), Colours = { c(235, 248, 255), c(190, 225, 255) },
			Rate = 2, Life = { 0.5, 0.8 }, Size = { 0.6, 1.5 }, Speed = { 1, 2 }, Spread = 30, Alpha = 0.7, Light = 0.1 },
	} },
	[10] = { Hit = "DiamondGlint", Emitters = { -- Diamond Sword: diamond glints along the blade
		{ Texture = "Star", From = "Head", Colours = { c(255, 255, 255), c(140, 215, 255) }, Rate = 4, Life = { 0.3, 0.6 },
			Size = { 0.6, 0 }, Speed = { 0, 0.1 }, Spread = 180, Spin = 180, Light = 0.6 },
	} },
	[11] = { Emitters = { -- Flame Pick: embers and a heat shimmer
		{ Texture = "Ember", From = "Head", Colours = { c(255, 215, 80), c(255, 70, 20) }, Rate = 9, Life = { 0.8, 1.3 },
			Size = { 0.5, 0.1 }, Speed = { 0.8, 2.5 }, Spread = 40, Gravity = -6, Spin = 120, Light = 0.4 },
		{ Texture = "SoftGlow", From = "Head", Colours = { c(255, 170, 90), c(255, 110, 40) }, Rate = 3, Life = { 0.8, 1.2 },
			Size = { 1.0, 2.4 }, Speed = { 0.5, 1.2 }, Spread = 30, Gravity = -3, Alpha = 0.85, Light = 0.15 },
	} },
	[12] = { Emitters = { -- Thunder Hammer: crackling sparks, small arcs between the fins
		{ Texture = "Sparkle", From = "Head", Colours = { c(255, 255, 220), c(255, 225, 60) }, Rate = 10, Life = { 0.15, 0.3 },
			Size = { 0.7, 0 }, Speed = { 3, 7 }, Spread = 180, Light = 0.6 },
	}, Arcs = { From = { Anchor = "TrailA", At = V3(1.35, 1.5, 0) }, To = { Anchor = "TrailA", At = V3(-0.35, 1.5, 0) },
		Count = 2, Width = 0.08, Colour = c(255, 245, 150), Flicker = 0.08 } },
	[13] = { Emitters = { -- Aurora Blade: drifting aurora ribbons
		{ Texture = "SoftGlow", From = "Head", Colours = { c(90, 255, 170), c(180, 120, 255) }, Rate = 8, Life = { 0.6, 0.9 },
			Size = { 0.45, 0 }, Speed = { 0.1, 0.3 }, Spread = 25, Gravity = 0, Spin = 30, Alpha = 0.3, Light = 0.3 }, -- (small, on the blade: never a cloud over the avatar)
	}, Ribbon = { From = { Anchor = "TrailA", At = V3(0.4, 0, 0.3) }, To = { Anchor = "TrailB", At = V3(0.3, 0, 0.3) },
		Width = 0.35, Colours = { c(90, 255, 170), c(180, 120, 255) }, Wave = 1.2 } },
	[14] = { Emitters = { -- Lava Axe: dripping lava sparks, smoke from the cracks
		{ Texture = "Ember", From = "Head", Colours = { c(255, 210, 80), c(230, 50, 10) }, Rate = 11, Life = { 0.5, 0.9 },
			Size = { 0.45, 0.15 }, Speed = { 0, 1 }, Spread = 180, Gravity = 22, Spin = 60, Light = 0.35 },
		{ Texture = "SmokePuff", From = "Head", Colours = { c(120, 105, 100), c(80, 70, 72) }, Rate = 2.5, Life = { 0.8, 1.2 },
			Size = { 0.45, 1.1 }, Speed = { 0.4, 1 }, Spread = 30, Gravity = -3, Spin = 40, Alpha = 0.7, Light = 0 },
	} },
	[15] = { Emitters = { -- Starfall Spear: falling stars
		{ Texture = "Star", From = "Head", Colours = { c(255, 250, 210), c(255, 210, 90) }, Rate = 9, Life = { 0.8, 1.2 },
			Size = { 0.55, 0.15 }, Speed = { 0.5, 2 }, Spread = 180, Gravity = 10, Spin = 180, Light = 0.45 },
		{ Texture = "Sparkle", From = "Head", Colours = { c(255, 255, 230), c(255, 220, 120) }, Rate = 5, Life = { 0.3, 0.6 },
			Size = { 0.5, 0 }, Speed = { 0, 0.3 }, Spread = 180, Light = 0.5 },
	} },
	[16] = { Emitters = { -- Comet Hammer: a streaming comet tail
		{ Texture = "SoftGlow", From = "Point", Anchor = "Tip", At = V3(2.3, 0.1, 0), Dir = V3(1, 0.35, 0),
			Colours = { c(215, 245, 255), c(70, 150, 255) }, Rate = 12, Life = { 0.35, 0.55 }, Size = { 0.6, 0 }, Speed = { 5, 8 },
			Spread = 8, Drag = 1, Alpha = 0.15, Light = 0.5 }, -- (a thin tail off the head, not a glow over the avatar)
		{ Texture = "Sparkle", From = "Head", Colours = { c(230, 250, 255), c(100, 180, 255) }, Rate = 8, Life = { 0.3, 0.6 },
			Size = { 0.6, 0 }, Speed = { 0.3, 1 }, Spread = 180, Light = 0.5 },
	} },
	[17] = { Emitters = { -- Cosmic Pick: motes orbiting with the planets
		{ Texture = "Star", From = "Point", Anchor = "TrailA", At = V3(0.3, -0.2, 0), Orbit = { Radius = 1.6, Normal = V3(0.3, 0.3, 1), Speed = 2.2 },
			Colours = { c(240, 200, 255), c(140, 80, 255) }, Rate = 16, Life = { 0.5, 0.8 }, Size = { 0.45, 0 }, Speed = { 0, 0.2 },
			Spread = 180, Spin = 200, Light = 0.5 },
		{ Texture = "Sparkle", From = "Head", Colours = { c(255, 220, 255), c(180, 110, 255) }, Rate = 6, Life = { 0.4, 0.8 },
			Size = { 0.6, 0 }, Speed = { 0, 0.4 }, Spread = 180, Light = 0.5 },
	} },
	[18] = { Emitters = { -- Starbreaker: radiant star rays and sparks along the blade (its glow pulses)
		{ Texture = "Star", From = "Point", Anchor = "TrailA", At = V3(0, 0.75, 0), Locked = true, Colours = { c(255, 250, 220), c(255, 170, 235) },
			Rate = 1.6, Life = { 0.8, 1.0 }, Size = { 0.9, 1.15 }, Speed = { 0, 0 }, Spread = 0, Spin = 25, Alpha = 0.55, Light = 0.6 }, -- (on the blade's star)
		{ Texture = "Sparkle", From = "Head", Colours = { c(255, 245, 210), c(255, 150, 230) }, Rate = 12, Life = { 0.4, 0.8 },
			Size = { 0.6, 0 }, Speed = { 0.2, 0.8 }, Spread = 180, Spin = 120, Light = 0.6 },
	} },
	-- the exclusive tools (the daily calendar's), as strong as tiers 11-18
	[19] = { Emitters = { -- Frostfang Twinblade: frost mist curling off both fangs, snowflakes and glints
		{ Texture = "SoftGlow", From = "Head", Colours = { c(225, 250, 255), c(130, 215, 255) }, Rate = 5, Life = { 0.7, 1.1 },
			Size = { 0.5, 1.2 }, Speed = { 0.2, 0.6 }, Spread = 180, Gravity = 1, Alpha = 0.6, Light = 0.2 },
		{ Texture = "Snowflake", From = "Head", Colours = { c(255, 255, 255), c(170, 230, 255) }, Rate = 7, Life = { 0.7, 1.1 },
			Size = { 0.24, 0.06 }, Speed = { 0.3, 1 }, Spread = 180, Gravity = 3, Spin = 140, Light = 0.35 }, -- (small: never a blizzard over the avatar)
		{ Texture = "Sparkle", From = "Head", Colours = { c(255, 255, 255), c(150, 240, 255) }, Rate = 6, Life = { 0.3, 0.6 },
			Size = { 0.55, 0 }, Speed = { 0, 0.3 }, Spread = 180, Light = 0.6 },
	} },
	[20] = { Emitters = { -- Aurora Scythe: aurora motes drifting off the crescent, sparkles
		{ Texture = "SoftGlow", From = "Head", Colours = { c(120, 255, 190), c(200, 120, 255) }, Rate = 9, Life = { 0.6, 1.0 },
			Size = { 0.5, 0 }, Speed = { 0.1, 0.4 }, Spread = 40, Gravity = -1, Spin = 30, Alpha = 0.3, Light = 0.35 },
		{ Texture = "Star", From = "Head", Colours = { c(235, 255, 245), c(255, 150, 220) }, Rate = 6, Life = { 0.4, 0.8 },
			Size = { 0.38, 0 }, Speed = { 0.2, 0.7 }, Spread = 180, Spin = 160, Light = 0.55 },
	}, Ribbon = { From = { Anchor = "TrailA", At = V3(0, 0, 0.3) }, To = { Anchor = "TrailB", At = V3(0, 0, 0.3) },
		Width = 0.4, Colours = { c(120, 255, 190), c(200, 120, 255) }, Wave = 1.0 },
		Shift = { Part = "BladeGlow", Seconds = 6, Colours = { c(120, 255, 190), c(110, 220, 255), c(190, 130, 255), c(255, 150, 215) } } },
}

-- The hit effect a tier has (a MagicHits key): the magical tiers' (ToolMagic), else the middle tiers' (ToolAuras).
function IceLooks.ToolHit(tier: number): string?
	local magic = IceLooks.ToolMagic[tier]
	if magic then
		return magic.Hit
	end
	local aura = IceLooks.ToolAuras[tier]
	return aura and aura.Hit
end


-- The crystals (the tap spray, building-hit pops and the rescue fountain) by how many ice upgrade tiers the
-- player owns (Bigger Burst, Crystal Yield, Fast Sled: 7 in all): white, then blue, then gold.
IceLooks.CrystalColours = {
	{ MinTiers = 0, Color = Color3.fromRGB(235, 248, 255) },
	{ MinTiers = 3, Color = Color3.fromRGB(110, 200, 255) },
	{ MinTiers = 6, Color = Color3.fromRGB(255, 210, 80) },
}

-- The crystal colour for this many ice upgrade tiers.
function IceLooks.CrystalColour(iceTiers: number): Color3
	local colour = IceLooks.CrystalColours[1].Color
	for _, step in IceLooks.CrystalColours do
		if iceTiers >= step.MinTiers then
			colour = step.Color
		end
	end
	return colour
end

-- Building hits on your own block pop a few crystals, at most this often (seconds).
IceLooks.HitCrystalSeconds = 0.6

-- Rescue confetti in the rarity colour (your own rescues).
IceLooks.Confetti = 36

-- The ice block's look: the carved block (tools/blender/ice_block.py, one kit for every layer; per-layer atlases from
-- tools/make_ice_textures.py), drawn by IceBlockLook over IceBlocks' plain block (which stays the hitbox). Without
-- the kit template (ServerStorage.IceTemplates.Kit) the blocks keep the classic look above.
IceLooks.TemplateHeight = 14 -- the kit is built at the level-1 size and scaled with the level
IceLooks.Variants = 3 -- shape variants (snow cap, icicles, base crystals, bubbles), picked at random per block
IceLooks.New = {
	-- the shell's transparency: just above 0, so Roblox uses the atlas's alpha (frosty rims, a clear middle);
	-- each crack stage thins the frost (the creature gets clearer as you get closer to freeing it)
	ShellTransparency = 0.02,
	ThinPerStage = 0.075,
	CreatureLift = 0.05, -- the creature stands this far (times the height) above the block's bottom
	-- the soft glow behind the creature (a camera-facing beam): its size and depth times the height; how much it adds
	-- light and how bright it is are the layer's GlowEmission and GlowBrightness (added light reads on dark ice, a plain
	-- colour on white snow)
	Glow = { Size = 0.85, Behind = 0.24, Transparency = 0.3, Whiten = 0.1 },
	LightScale = 0.3, -- the block's point light (IceLooks.Glow) is this strong with this look: it flooded white snow
	Motes = { Rate = 2.5, Size = 0.6, Lifetime = { 3, 5 }, Speed = { 0.15, 0.5 } }, -- drifting motes (Epic and up)
	Mist = { Rate = 3.5, Size = { 2.5, 6 }, Lifetime = { 2.5, 4 }, Speed = { 1.2, 2.4 }, Transparency = 0.35 },
	Shimmer = { Period = 7, TileHeights = 4, Transparency = 0.5 }, -- a soft band sweeping across the faces
	Sparkles = { Rate = 6 }, -- Crystal Ice's sparkles in the ice
	TapSquash = { Amount = 0.03, Seconds = 0.16 }, -- every tap: squash and recover (restarts, never stacks)
	Chunks = { PerStage = { 1, 2 }, Life = 2.2 }, -- chunks breaking off at each crack stage
	Pieces = { Speed = { 10, 20 }, Up = { 16, 26 }, Life = 1.8, FadeFrom = 1.1 }, -- the shatter's pre-cut pieces
	-- the final blow's crack burst (SWING_SPEC section 10, IceBlockLook.CrackBurst): the pieces split Split studs apart
	-- and hold; a white flash (a Highlight's fill, FlashSeconds); the crack lines glow CrackColour (Neon) and dim to
	-- CrackHold; no rescue: the pieces close back over CloseSeconds with a frost shimmer (ShimmerColour, ShimmerSeconds)
	Burst = { Split = 0.15, PieceScale = 0.985, FlashSeconds = 0.2, CrackColour = Color3.fromRGB(215, 248, 255), CrackGrow = 1.02,
		CrackHold = 0.35, CloseSeconds = 0.12, ShimmerColour = Color3.fromRGB(190, 235, 255), ShimmerSeconds = 0.35 },
}

-- Each layer (LayerConfig numbers): its atlas (IceLooks.Textures key), an extra (the kit's Drifts, CrystalClusters or
-- Veins), DenseBubbles in place of the variant's bubbles, no icicles or base crystals on snow, the veins' colour, a
-- light inside, and how much the creature's glow adds light (GlowEmission: 0 a plain colour, 1 added light).
IceLooks.LayerLooks = {
	{ Atlas = "FreshSnow", Extra = "Drifts", NoCrystals = true, GlowEmission = 0, GlowBrightness = 1 },
	{ Atlas = "BlueIce", GlowEmission = 0.7, GlowBrightness = 1.6 },
	{ Atlas = "AncientIce", DenseBubbles = true, GlowEmission = 1, GlowBrightness = 2 },
	{ Atlas = "CrystalIce", Extra = "CrystalClusters", Sparkles = true, GlowEmission = 0.6, GlowBrightness = 1.4 },
	{ Atlas = "PrimordialIce", Extra = "Veins", VeinColor = Color3.fromRGB(80, 255, 220), GlowEmission = 1, GlowBrightness = 2 },
	{ Atlas = "FrozenCore", Extra = "Veins", VeinColor = Color3.fromRGB(255, 120, 50), InnerLight = Color3.fromRGB(255, 130, 60), GlowEmission = 1, GlowBrightness = 2 },
}

-- The creature inside, by rarity: its colour (the glow, its frosty outline and its eyes; Legendary amber, not gold,
-- which reads green through blue ice; Mythic cycles the rainbow), how strong the glow behind it is (Common: none),
-- and whether motes drift round it.
IceLooks.Rarities = {
	Common = { Colour = Color3.fromRGB(232, 242, 255), Glow = 0 },
	Uncommon = { Colour = Color3.fromRGB(110, 230, 140), Glow = 0.55 },
	Rare = { Colour = Color3.fromRGB(90, 175, 255), Glow = 0.7 },
	Epic = { Colour = Color3.fromRGB(190, 105, 255), Glow = 0.85, Motes = true },
	Legendary = { Colour = Color3.fromRGB(255, 140, 35), Glow = 1, Motes = true },
	Mythic = { Colour = Color3.fromRGB(255, 120, 220), Glow = 1, Motes = true, Rainbow = true },
}
IceLooks.Creature = {
	Outline = 0, -- the outline's transparency (a Highlight outline round the silhouette)
	Blink = { Every = { 3, 5.5 }, Seconds = 0.15 }, -- the glowing eyes blink now and then
	Reveal = { [3] = 0.22, [4] = 0.42 }, -- how much of its real colours shows through at crack stages 3 and 4
	RainbowSeconds = 8, -- Mythic: one turn of the rainbow
}

-- The rarity auras off the block (Epic and up): a soft ring of light behind the whole block (a beam, so it shows
-- across the plaza and never washes over the block or the creature), plus particles near you (the effect rules:
-- your plot at full rate, others at half within 60 studs, none beyond; reduced effects: the ring and fewer
-- particles, no rays or spirals).
IceLooks.Auras = {
	Epic = { Halo = 2.3, HaloTransparency = 0.5, Wisps = { Rate = 9, Colour = Color3.fromRGB(165, 95, 255) } },
	-- (stronger since the sunset: the warm snow and orange sky took some of its contrast)
	Legendary = {
		Halo = 2.6, HaloTransparency = 0.22, Pulse = { Speed = 2, Depth = 0.3 },
		Flames = { Rate = 34, Colour = Color3.fromRGB(255, 175, 40), Tip = Color3.fromRGB(255, 60, 10) },
		Embers = { Rate = 16, Colour = Color3.fromRGB(255, 140, 30) },
		Rays = { Count = 5, Length = 1.5, Width = { 0.18, 0.66 }, Spread = 44, Transparency = 0.25 },
	},
	Mythic = {
		Halo = 2.9, HaloTransparency = 0.3, PulseEvery = 3.5, PulseSeconds = 0.5,
		Sparkles = { Rate = 18, Orbiters = 2, LoopSeconds = 2.8 },
	},
	-- the ring and the flames are mostly plain colour (added light vanishes against bright snow and sky); the ring fades
	-- out towards the ground, so the stage under the block stays clean
	HaloEmission = 0.2,
	HaloBrightness = 1.4,
	HaloFadeBottom = 0.3,
	ParticleBox = 1.18, -- the flames and wisps come off a box this much wider than the block (outside the ice)
	FadeSeconds = 0.35, -- how fast an aura fades when the block shatters
	Burst = { Epic = 18, Legendary = 30, Mythic = 44 }, -- the shatter's extra burst in the aura's colour
}

-- BEGIN ASSET IDS (generated by tools/write_asset_ids.py from the upload manifests; don't edit by hand)
IceLooks.Textures = {
	FreshSnow = "rbxassetid://112783237432685",
	BlueIce = "rbxassetid://97114150892897",
	AncientIce = "rbxassetid://111223972877647",
	CrystalIce = "rbxassetid://126663887658563",
	PrimordialIce = "rbxassetid://100770305195930",
	FrozenCore = "rbxassetid://125764290350747",
	Glow = "rbxassetid://138336382402637",
	Shimmer = "rbxassetid://119012227357167",
	Halo = "rbxassetid://95835941638534",
	Ray = "rbxassetid://116885948215574",
	Flame = "rbxassetid://71126004192467",
}
IceLooks.KitModelId = 121512291794378
-- END ASSET IDS

return IceLooks
