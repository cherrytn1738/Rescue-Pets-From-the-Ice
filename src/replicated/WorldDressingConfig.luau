--[[
WorldDressingConfig: the world's dressing (docs/GAME_DESIGN.md, "World dressing"): what makes the plots and the plaza
feel full and alive. Nothing here changes gameplay: no rewards, no physics, nothing anyone collides with that stands
where they walk. Everything is built by code from these tables (nothing lives only in the place file):
 - the server (src/server/WorldDressing/*, started by WorldDressingService) builds the still things into
   Workspace.WorldDressing: the Hall of Fame's statues, the horizon, the ground, the little scenes, the pond and the
   skyline, and publishes what the clients need (a plot's wandering pets, the pads' ghosts, the seasonal set);
 - each client builds what moves or is only for it: the wandering pets (PlotPets.client), the pads' outlines, ghosts,
   drifts and lights (PadDressing.client), the wildlife (WorldLife.client) and the snowfall, wind and twinkling
   (WorldAmbience.client), near its camera only.

Units: studs and degrees. Plaza points: Degrees round the plaza's centre (0 = +Z, the path to plot 1, 90 = +X; every
path 45 degrees on: MapConfig.PlotCFrame) and Radius from its centre. Plot points: X, Z in plot space (MapConfig.
PlotPoint: from the centre of the ice, +Z toward the plaza).

Nothing may stand in the way of the paths, the gates, the ring round the ice, the tapping spot, the build pads, the
leaderboards, the codes kiosk, the daily and group chests, the snow garden (where the VIP lounge stood), the spawn, the
Christmas tree, the comet's crater or the showcase tower: WorldDressingRules says what each footprint overlaps, and
tests/WorldDressing.spec.luau checks every placement here. Phones first: plain Parts in few colours, shapes reused,
the far things (the horizon, the skyline) a handful of big parts; moving things on the client near the camera only.
]]
local WorldDressingConfig = {}

-- The seasonal set: the props that belong to one event only (the giant tree and its ornaments, candy canes, presents,
-- decorated pines, ribbons, the plots' string lights and wreaths: DecorService; and the dressing's own festive pieces).
-- They show while the set is On AND its Event is on (EventService). The January update sets On = false: every
-- seasonal prop goes, whatever the event's switch says. The debug menu can switch it for one test server
-- ("World: the seasonal set on or off"). The server publishes the result as the Workspace attribute SeasonalSet.
WorldDressingConfig.Seasonal = {
	Event = "Christmas",
	On = true,
	-- DecorService's Christmas props (moved here from EventConfig.Christmas.Decor). The tree stands in the plaza's
	-- middle; while it does, the spawn moves to SpawnAt (in front of it, facing it). TreeCollider: its invisible
	-- cylinder (radius, height). The presents and candy canes stand in a few clusters, never alone: a pile under the
	-- tree, round each decorated pine at the plaza's rim, and by the pond's cocoa stand. Each prop: its model, its
	-- plaza point, Turn (degrees more than facing the plaza's middle) and Scale (1 = the template's size).
	Christmas = {
		SpawnAt = Vector3.new(0, 0.5, 24),
		TreeCollider = { Radius = 12, Height = 14 },
		Props = {
			-- under the tree, on the side the spawn looks at
			{ Model = "PresentStackA", Radius = 18.5, Degrees = 40, Turn = 30 },
			{ Model = "PresentStackB", Radius = 17.5, Degrees = 54, Turn = -20 },
			{ Model = "PresentStackC", Radius = 19, Degrees = 68, Turn = 45 },
			{ Model = "CandyCane", Radius = 19.5, Degrees = 30, Turn = 70 },
			{ Model = "CandyCane", Radius = 18.5, Degrees = 80, Turn = -70 },
			-- behind the Hall of Fame
			{ Model = "DecoratedPine", Radius = 65, Degrees = 22.5 },
			{ Model = "PresentStackA", Radius = 63.5, Degrees = 15, Turn = 20 },
			{ Model = "CandyCane", Radius = 62, Degrees = 28.5, Turn = 60 },
			{ Model = "CandyCane", Radius = 68, Degrees = 18, Turn = -40, Scale = 0.8 },
			-- behind the daily chest
			{ Model = "DecoratedPine", Radius = 63, Degrees = 67.5 },
			{ Model = "PresentStackC", Radius = 61.5, Degrees = 59.5, Turn = -15 },
			{ Model = "CandyCane", Radius = 61, Degrees = 75, Turn = -60 },
			{ Model = "CandyCane", Radius = 66, Degrees = 62, Turn = 40, Scale = 0.8 },
			-- behind the group chest
			{ Model = "DecoratedPine", Radius = 63, Degrees = 112.5 },
			{ Model = "PresentStackB", Radius = 61.5, Degrees = 120.5, Turn = 25 },
			{ Model = "CandyCane", Radius = 61, Degrees = 105, Turn = 60 },
			{ Model = "CandyCane", Radius = 66, Degrees = 118, Turn = -40, Scale = 0.8 },
			-- by the pond's cocoa stand (WorldDressingConfig.Pond.Side)
			{ Model = "PresentStackA", Radius = 47.7, Degrees = 264.6, Turn = -25, Scale = 0.6 },
			{ Model = "CandyCane", Radius = 44.4, Degrees = 264.1, Turn = 80, Scale = 0.7 },
			{ Model = "CandyCane", Radius = 50.2, Degrees = 261.4, Turn = -60, Scale = 0.7 },
		},
	},
}

-- The dressing's wood (crates, posts, planks, the stall).
WorldDressingConfig.Wood = Color3.fromRGB(140, 98, 64)
WorldDressingConfig.DarkWood = Color3.fromRGB(96, 66, 46)

-- ==== 1. Your best pets wander in your plot
-- WorldDressing/PlotPets (server) publishes on each owned plot (attribute WanderPets, JSON: CreatureId, Golden,
-- Variant) up to PerPlot of the owner's best pets that aren't following them (PetRules' order: the strongest first),
-- and never more than MaxPerServer in the whole server: with many players each plot gets fewer
-- (WorldDressingRules.WanderCount). PlotPets.client shows them walking, resting and playing in the plot's Zones
-- (plot-space rectangles clear of the tapping spot, the footpath, the ice's mound and ring and the pads: the spec
-- checks). Each client shows at most MaxShown at once (MaxShownPhone on a touch screen or with reduced effects), the
-- nearest plots first (your own always), and none from a plot further than ShowDistance (ShowDistancePhone).
WorldDressingConfig.PlotPets = {
	PerPlot = 5,
	MaxPerServer = 24,
	PublishSeconds = 4,
	Zones = {
		{ MinX = 19, MaxX = 27, MinZ = -26, MaxZ = 28 }, -- right of the ice (seen from the tapping spot)
		{ MinX = -30, MaxX = -19, MinZ = -26, MaxZ = 28 }, -- left of it
		{ MinX = -14, MaxX = 14, MinZ = -30, MaxZ = -21 }, -- behind it
	},
	ShowDistance = 170,
	ShowDistancePhone = 95,
	MaxShown = 20,
	MaxShownPhone = 10,
	WalkSpeed = { 3.5, 6 }, -- studs a second, each pet its own
	WalkAtLeast = 4, -- studs: a new spot is at least this far
	RestSeconds = { 2.5, 8 },
	PlayChance = 0.3, -- after a walk: a Cheer (the pet "playing")
	FlyHeight = 2.5, -- flyers hover this high (plus a share of their size)
	AnimateDistance = 90, -- beyond this a pet stands still (as PetFollow's)
}

-- ==== 2. Plaza Hall of Fame
-- WorldDressing/HallOfFame: one ice statue per leaderboard (GameConfig.Leaderboards.Boards, in its order), for the
-- player in THIS server with the most of that board's value (its Field in the save: ties go to whoever joined first),
-- on a pedestal with the board's title and their name; checked every RefreshSeconds and rebuilt when the top player or
-- their best pet changes. The statue is their best pet (WorldDressingRules.StatuePet), the real pet model carved in
-- frosted ice (opaque Ice: Ice, its eyes Eyes), at most Statue.Height tall and Statue.Width across, standing on the
-- pedestal facing the plaza's centre. No pet yet, or nobody with any of the value: a frosted crystal (and "Be the
-- first!" for nobody).
WorldDressingConfig.HallOfFame = {
	Statues = { -- one per board, in order
		{ Degrees = 31, Radius = 56 },
		{ Degrees = 22.5, Radius = 57 },
		{ Degrees = 14, Radius = 56 },
	},
	RefreshSeconds = 10,
	Statue = { Height = 9, Width = 6.9 }, -- (1.5x the first size: the pets read from across the plaza)
	Pedestal = { Size = Vector3.new(4.6, 3.3, 4.6), Cap = 0.5 },
	Ice = Color3.fromRGB(200, 234, 255),
	Eyes = Color3.fromRGB(70, 120, 180),
	Stone = Color3.fromRGB(120, 150, 186),
	Plate = { Size = Vector3.new(4.2, 1.8), Title = Color3.fromRGB(255, 224, 120), Name = Color3.fromRGB(255, 255, 255) },
	Footprint = 3.2, -- studs round each statue's centre (the keep-out check)
}

-- ==== 3. A teaser on the horizon
-- WorldDressing/Horizon: a huge creature nobody has met yet, frozen inside a glacier beyond the hills, half hidden in
-- mist: the GlacierTeaser mesh (Meshes below): a smooth, rounded glacier wall with a giant horned serpent coiled
-- inside its clear ice, its head and glowing eyes turned toward the plaza. A Persistent model, seen from the plaza and
-- the plots.
WorldDressingConfig.Horizon = {
	Degrees = 202.5, -- (beyond the boards, to the right of the showcase as you face it from the spawn)
	Radius = 560,
	Sink = 8, -- studs into the hill
	Width = 300, -- (the mist along its foot)
	Mist = { Color = Color3.fromRGB(236, 244, 255), Rate = 3, Size = { 36, 64 }, Life = 16, Transparency = 0.66 },
}

-- ==== 4. Build pads
-- PadDressing.client, near the camera (ShowDistance): every empty pad gets a frosty outline (a rim of ice strips and
-- a frost crystal at each corner); on your own plot an empty pad also shows a faint ghost of its building's first
-- look (ReplicatedStorage.PadGhosts, copied from BuildingTemplates.<Id>.T1 by WorldDressing/Pads), slowly breathing.
-- A built pad gets snow drifts and two little lanterns at its back corners (away from the ice).
WorldDressingConfig.Pads = {
	ShowDistance = 120, -- (the plots whose centre is this near the camera; your own always)
	Outline = { Width = 0.45, Height = 0.18, Out = 0.35, Color = Color3.fromRGB(170, 226, 255), Transparency = 0.15, Crystal = 1.1 },
	Ghost = { Transparency = 0.72, Color = Color3.fromRGB(176, 222, 255), Breathe = 0.08, Seconds = 3 },
	Drift = { Size = Vector3.new(4.5, 1.5, 3), Out = 1.2 },
	Lantern = { Height = 3.2, Out = 1.6, Bulb = Color3.fromRGB(255, 200, 120) },
}

-- ==== 5. Wildlife
-- WorldLife.client, near the camera only (ShowDistance), plain parts:
--  - penguins that belly-slide down a path near you every so often, then stand and waddle off to the side;
--  - snow bunnies at Burrows that hop away when you come close (FleeDistance) and hop back once you've gone;
--  - a seal on an ice floe bobbing on one of the world's ponds;
--  - a few birds circling high over the plaza.
WorldDressingConfig.Wildlife = {
	ShowDistance = 220,
	Penguins = { Every = { 14, 28 }, Slide = { 24, 40 }, Speed = 13, From = 74, Waddle = 2.2 },
	Bunnies = {
		Burrows = { { Degrees = 58, Radius = 110 }, { Degrees = 238, Radius = 112 }, { Degrees = 347, Radius = 112 } },
		PerBurrow = 3,
		FleeDistance = 13,
		HopLength = 4,
		HopSeconds = 0.42,
		Home = 6, -- studs: how far from its burrow a bunny wanders when calm
	},
	Seal = { Degrees = 22.5, Radius = 252, Floe = 7 }, -- (the frozen pond between plots 1 and 2: build_world.luau)
	Birds = { Count = 4, Height = { 58, 74 }, Radius = { 38, 62 }, Seconds = { 26, 40 } },
}

-- ==== 6. Ambient motion
-- WorldAmbience.client: gentle snowfall round the camera (none with reduced effects on a phone; half on a PC), gusts of
-- wind blowing powder off the snow drifts near you, the bulbs of the fairy lights twinkling, and the lanterns dimmed
-- by day. The chimneys' smoke and the cocoa's steam are emitters on their props (the scenes, the skyline). The aurora
-- at night is DayNight.client's (LightingConfig.Aurora).
WorldDressingConfig.Ambient = {
	Snowfall = { Rate = 28, RatePhone = 10, Area = 90, Above = 34, Speed = { 2.5, 4.5 }, Size = { 0.18, 0.4 }, Life = 12 },
	Wind = { Every = { 6, 12 }, Gust = 1.3, Rate = 26, Distance = 110, Speed = { 6, 11 } },
	Twinkle = { Every = 0.12, Share = 0.12, Dim = 0.45 },
	Lanterns = { Day = 0.55 }, -- how much of a bulb's glow shows by day (full at dusk and night)
	Smoke = { Rate = 2.5, Life = { 6, 9 }, Size = { 5, 16 }, Rise = 5, Color = Color3.fromRGB(214, 220, 232) }, -- (seen from far)
	Steam = { Rate = 4, Life = { 1.6, 2.6 }, Size = { 0.6, 1.8 }, Rise = 2, Color = Color3.fromRGB(255, 255, 255) },
}

-- ==== 7. Ground
-- WorldDressing/Ground: every path is packed snow from the plaza to its plot's gate: a band a little darker than the
-- snow over PlazaService's path and a smoother, darker trodden middle, both laid in short overlapping pieces turned a
-- little each way so their edges wander (soft, never ruled lines), low snow banks heaped along both sides, and a few
-- footprints along some of them; trails of footprints and sled tracks cross the snow (flat parts, nothing to trip
-- on); patches of blue ice; drifts against the plots' front walls (outside) and side walls (inside); snow-capped rocks
-- in the gaps. Flat things lie on the snow (CanCollide off); rocks are small and stay clear of every keep-out.
WorldDressingConfig.Ground = {
	PathBanks = { Width = 4.4, Height = 0.5, Inset = 1.6, Color = Color3.fromRGB(232, 240, 250) },
	PackedPath = {
		-- lowest first; Lift is the top's height above the ground (PlazaService's path tops out at 0.4, the plaza's snow
		-- at 0.6). Blocks: pieces of Spacing studs, each overlapping the next by a third and turned up to Turn degrees.
		-- Discs: round pieces every Spacing studs, so the edge is soft scallops. Wander: how much each piece's width and
		-- place vary.
		Layers = {
			{ Name = "PackedSnow", Shape = "Block", Width = 10.6, Spacing = 7, Wander = 0.7, Turn = 2, Lift = 0.46, Color = Color3.fromRGB(206, 219, 237), Material = Enum.Material.Snow },
			{ Name = "TroddenSnow", Shape = "Disc", Width = 6.4, Spacing = 4.6, Wander = 0.8, Lift = 0.5, Color = Color3.fromRGB(190, 206, 228), Material = Enum.Material.Salt },
		},
		Prints = { -- footprints along some paths: the path, the stretch (shares of its length) and how far off its middle
			Color = Color3.fromRGB(176, 194, 220),
			Lift = 0.52,
			Along = {
				{ Path = 1, From = 0.15, To = 0.5, Off = -1.4 },
				{ Path = 4, From = 0.1, To = 0.4, Off = 1.6 },
				{ Path = 7, From = 0.2, To = 0.55, Off = 1.4 },
			},
		},
	},
	Footprints = {
		Step = 1.7,
		Diameter = 0.75, -- (round dents: a cylinder is a quarter of an oval's triangles, and there are 80-odd prints)
		Thickness = 0.06,
		Color = Color3.fromRGB(196, 214, 236),
		Trails = { -- plaza points, followed in order
			{ { 38, 71 }, { 50, 82 }, { 62, 94 } },
			{ { 252, 71 }, { 244, 84 }, { 248, 96 } },
			{ { 196, 72 }, { 206, 82 }, { 200, 92 } },
			{ { 326, 71 }, { 334, 84 }, { 342, 96 } },
		},
	},
	SledTracks = {
		Width = 0.28,
		Apart = 1.5,
		Color = Color3.fromRGB(188, 208, 232),
		Trails = {
			{ { 104, 94 }, { 118, 104 }, { 126, 112 } },
			{ { 284, 92 }, { 296, 82 }, { 300, 72 } },
		},
	},
	IcePatches = { -- plaza points and radius: flat blue ice
		{ Degrees = 31, Radius = 112, Size = 6 },
		{ Degrees = 76, Radius = 86, Size = 4 },
		{ Degrees = 214, Radius = 112, Size = 5 },
		{ Degrees = 257, Radius = 86, Size = 4 },
		{ Degrees = 347, Radius = 88, Size = 4.5 },
		{ Degrees = 124, Radius = 112, Size = 5 },
	},
	IceColor = Color3.fromRGB(150, 205, 245),
	WallDrifts = { -- plot points (every plot): against the front walls outside, the side walls inside
		{ X = -32, Z = 53.2, Size = Vector3.new(7, 2, 3.2) },
		{ X = 32, Z = 53.2, Size = Vector3.new(7, 2, 3.2) },
		{ X = -44, Z = 53, Size = Vector3.new(5, 1.6, 2.6) },
		{ X = 44, Z = 53, Size = Vector3.new(5, 1.6, 2.6) },
		{ X = -47, Z = -27, Size = Vector3.new(2.6, 1.8, 7) },
		{ X = 47, Z = -27, Size = Vector3.new(2.6, 1.8, 7) },
		{ X = -47, Z = 33, Size = Vector3.new(2.6, 1.6, 5) },
	},
	Rocks = { -- plaza points: snow-capped rocks in the gaps
		{ Degrees = 12, Radius = 84, Size = 2.4 },
		{ Degrees = 33, Radius = 86, Size = 2 },
		{ Degrees = 78, Radius = 82, Size = 2.6 },
		{ Degrees = 100, Radius = 85, Size = 1.8 },
		{ Degrees = 192, Radius = 84, Size = 2.2 },
		{ Degrees = 213, Radius = 86, Size = 2.6 },
		{ Degrees = 236, Radius = 82, Size = 2 },
		{ Degrees = 258, Radius = 85, Size = 2.4 },
		{ Degrees = 282, Radius = 84, Size = 2.2 },
		{ Degrees = 303, Radius = 86, Size = 2.6 },
		{ Degrees = 326, Radius = 82, Size = 2 },
		{ Degrees = 348, Radius = 84, Size = 2.4 },
	},
	Rock = Color3.fromRGB(112, 122, 138),
}

-- ==== 8. Little scenes
-- WorldDressing/Scenes: small groups that tell a story, in the gaps between the paths beyond the plaza (none where the
-- showcase tower stands). Each is built at its plaza point facing the plaza's centre, from its Kind's recipe; Footprint
-- is the circle the keep-out check uses. (The cocoa stand is the pond's now: Pond.Side.)
WorldDressingConfig.Scenes = {
	{ Kind = "PickaxeRock", Degrees = 22.5, Radius = 100, Footprint = 8 },
	{ Kind = "WoodCamp", Degrees = 67.5, Radius = 100, Footprint = 10 },
	{ Kind = "SupplyCrates", Degrees = 112.5, Radius = 100, Footprint = 9 },
	{ Kind = "PineGrove", Degrees = 247.5, Radius = 101, Footprint = 10 },
	{ Kind = "SnowmanSled", Degrees = 292.5, Radius = 100, Footprint = 8 },
	{ Kind = "CrystalRocks", Degrees = 337.5, Radius = 100, Footprint = 9 },
}

-- ==== 9. A frozen pond in the plaza
-- WorldDressing/Pond: decoration only: a sheet of blue ice just above the plaza's snow, a snowy rim, rocks, reeds, an
-- ice-fishing hole and a pair of skates. Nothing in it collides (you walk over it on the snow, so nothing slides and
-- nobody is ever stopped by it). Near the plaza's middle, between the tree and the third leaderboard. Side: the little
-- scene on its outer rim (Scenes builds it): the cocoa stand (with its steam, and its seasonal lights and wreath), two
-- benches looking over the ice and a snowman, clear of the boards, the spawn's and the tree's ways to the paths
-- (WorldDressingRules.PondPoint: X, Z in the pond's frame, -Z toward the plaza's middle; each faces the pond's
-- centre; Footprint: its circle for the keep-out check). The benches don't collide (people cross the plaza here).
WorldDressingConfig.Pond = {
	Degrees = 250,
	Radius = 28.5,
	Size = 11, -- the ice's radius
	Ice = Color3.fromRGB(140, 200, 245),
	Footprint = 13.4, -- the rim and its rocks
	Side = {
		{ Kind = "CocoaStand", X = 6.2, Z = 16.8, Footprint = 4 },
		{ Kind = "Bench", X = -9.4, Z = 13.5, Footprint = 2.6 },
		{ Kind = "Bench", X = -13.8, Z = 9.7, Footprint = 2.6 },
		{ Kind = "Snowman", X = -1, Z = 16, Footprint = 1.8, Height = 6 },
	},
}

-- ==== 10. The skyline
-- WorldDressing/Skyline: far things on the hills and mountains, each on the terrain where it stands (a ray down finds
-- it): an igloo village with a hut's chimney smoking and a mountain observatory (plain parts), and the IceCliffs and
-- FrozenWaterfall meshes (Meshes below). Sink: studs into the slope, so no edge floats. A Persistent model.
WorldDressingConfig.Skyline = {
	IglooVillage = { Degrees = 67.5, Radius = 350, Igloos = 5, Spread = 28 },
	IceCliffs = { Degrees = 247.5, Radius = 520, Sink = 7 },
	Waterfall = { Degrees = 292.5, Radius = 500, Sink = 6 },
	Observatory = { Degrees = 112.5, Radius = 700, Search = 70 }, -- (the highest ground within Search studs)
}

-- ==== The meshes (the horizon's glacier, the skyline's cliffs and waterfall, the small stand-in shapes)
-- Made in Blender by tools/blender/horizon_ice.py (original, low poly: 2.1-2.9k triangles each, 7.4k together) and
-- tools/blender/dressing_shapes.py, exported to store-assets/world/ and uploaded as models by the group 921449746
-- (python tools/upload_models.py store-assets/world/*.fbx; store-assets/world/upload_manifest.json).
-- WorldDressing/MeshModels loads them at run time (Height: the model's top in studs, from
-- store-assets/world/world_manifest.json, to check the import's scale). DressingShapes: a snow mound (the top of a
-- ball, 158 triangles where Roblox's ball is 432) and a 16-sided disc (46, a cylinder is 96), published to
-- ReplicatedStorage.DressingShapes for WorldShapes.Mound and WorldShapes.Disc on the server and the clients.
WorldDressingConfig.Meshes = {
	GlacierTeaser = { Id = 84441583223166, Height = 172.16 },
	IceCliffs = { Id = 89189607098905, Height = 123.8 },
	FrozenWaterfall = { Id = 74330901028434, Height = 108.18 },
	DressingShapes = { Id = 116227961351906, Height = 1 },
}

-- How the game draws each mesh, by its name: Palette = the buildings' palette texture (BuildingConfig.
-- PaletteTextureId: the colours painted in Blender), else Color; Material, Transparency, Reflectance, CastShadow.
WorldDressingConfig.MeshStyles = {
	GlacierTeaserBody = { Palette = true },
	GlacierTeaserShell = { Color = Color3.fromRGB(206, 238, 255), Material = Enum.Material.Glass, Transparency = 0.42, Reflectance = 0.06, CastShadow = false },
	GlacierTeaserCreature = { Color = Color3.fromRGB(26, 42, 78), CastShadow = false },
	GlacierTeaserEyeGlow = { Color = Color3.fromRGB(120, 230, 255), Material = Enum.Material.Neon, CastShadow = false },
	IceCliffsIce = { Palette = true },
	FrozenWaterfallRock = { Palette = true },
	FrozenWaterfallIce = { Palette = true, Reflectance = 0.08 },
	DressingMound = { Color = Color3.fromRGB(238, 245, 252), Material = Enum.Material.Snow },
	DressingDisc = { Color = Color3.fromRGB(238, 245, 252), Material = Enum.Material.Snow },
}

return WorldDressingConfig
