--[[
Scenes (server, WorldDressingService): little scenes instead of single props (WorldDressingConfig.Scenes), in the gaps
between the paths beyond the plaza. Each is built from its Kind's recipe at its plaza point, on the snow, facing the
plaza's centre (in a scene's frame -Z is toward the plaza), as its own Atomic model (it streams in whole):
  PickaxeRock   a big rock with a pickaxe stuck in it, a lantern, ice crystals and a stump
  WoodCamp      pines, a woodpile, a chopping block with its axe, a crate
  SupplyCrates  stacked crates, a barrel, a sled leaning on a crate, a lantern
  PineGrove     a grove of pines, rocks and drifts
  SnowmanSled   a snowman, a sled and a crate
  CrystalRocks  rocks, ice crystal clusters and a pine
And the pond's (WorldDressingConfig.Pond.Side, the folder PondSide: each piece its own Atomic model, so the pets
steer round each one, PetFollow.client), on its rim, each piece facing the ice:
  CocoaStand    a wooden stall with a striped canopy, a steaming pot, mugs and twinkling lights (red, green and gold
                while the seasonal set shows, with a wreath; warm white otherwise)
  Bench         a bench looking over the ice (it doesn't collide: people cross the plaza here)
  Snowman       a snowman
The crates, rocks, stall and snowmen collide; nothing stands where anyone needs to walk (WorldDressingRules; the
spec).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local WorldDressingRules = require(ReplicatedStorage.WorldDressingRules)
local WorldShapes = require(ReplicatedStorage.WorldShapes)
local WorldDressingService = require(script.Parent.Parent.WorldDressingService)
local Pond = require(script.Parent.Pond)

local Scenes = {}

local WOOD, DARK = WorldDressingConfig.Wood, WorldDressingConfig.DarkWood
local ICE = Color3.fromRGB(170, 222, 255)
local ROCK = WorldDressingConfig.Ground.Rock
local Part, Cylinder, Post, Wedge = WorldShapes.Part, WorldShapes.Cylinder, WorldShapes.Post, WorldShapes.Wedge

local function crystals(model: Model, at: CFrame, scale: number)
	for k, shard in { { 1.2, 3.8, 0, 0, 6 }, { 0.9, 2.6, 0.9, 0.3, -24 }, { 0.8, 2.2, -0.8, 0.4, 28 } } do
		local p = Part(model, "Crystal", Vector3.new(shard[1], shard[2], shard[1]) * scale,
			at * CFrame.new(shard[3] * scale, shard[2] * scale / 2 - 0.3, shard[4] * scale) * CFrame.Angles(0, math.rad(40 * k), math.rad(shard[5])), ICE, Enum.Material.Glass)
		p.Transparency = 0.12
	end
end

local function log(model: Model, at: CFrame, length: number, diameter: number)
	Cylinder(model, "Log", length, diameter, at, WOOD, Enum.Material.Wood, true)
	for _, x in { -1, 1 } do
		Cylinder(model, "LogEnd", 0.06, diameter * 0.85, at * CFrame.new(x * length / 2, 0, 0), Color3.fromRGB(196, 160, 112), Enum.Material.Wood)
	end
end

local RECIPES = {}

function RECIPES.PickaxeRock(model: Model, f: CFrame)
	WorldShapes.Rock(model, f * CFrame.new(0, -0.4, 1) * CFrame.Angles(0, math.rad(20), 0), 5.5, ROCK)
	-- the head half buried in the snow on the rock's top (the cap's top is about 3.6 up), the handle up (the pick's
	-- handle runs along its -Y: turned over)
	WorldShapes.Pickaxe(model, f * CFrame.new(0.3, 3.65, 0.6) * CFrame.Angles(math.rad(-20), math.rad(15), math.rad(10)) * CFrame.Angles(math.pi, 0, 0), 1.3)
	WorldShapes.Lantern(model, f * CFrame.new(-4, 0, -2.5), 3, Color3.fromRGB(255, 196, 120))
	WorldShapes.Rock(model, f * CFrame.new(3.8, -0.2, 2.6), 1.8, ROCK)
	WorldShapes.Rock(model, f * CFrame.new(-3, -0.2, 3.4) * CFrame.Angles(0, 1, 0), 1.4, ROCK)
	crystals(model, f * CFrame.new(3.6, 0, -1.4), 0.9)
	Post(model, "Stump", 1.1, 1.6, f * CFrame.new(-5.2, 0, 1.6), DARK, Enum.Material.Wood, true)
	WorldShapes.Mound(model, "StumpSnow", Vector3.new(1.5, 0.3, 1.5), f * CFrame.new(-5.2, 1.15, 1.6), WorldShapes.Snow, Enum.Material.Snow)
end

function RECIPES.WoodCamp(model: Model, f: CFrame)
	WorldShapes.Pine(model, f * CFrame.new(-6, 0, 7), 22, true)
	WorldShapes.Pine(model, f * CFrame.new(1.5, 0, 8.5), 16, false)
	WorldShapes.Pine(model, f * CFrame.new(7, 0, 5.5), 19, true)
	-- the woodpile: logs in a little pyramid
	for row, count in { 3, 2, 1 } do
		for k = 1, count do
			local x = (k - (count + 1) / 2) * 1.05
			-- each log along Z, its end toward the plaza
			log(model, f * CFrame.new(-3.5 + x, 0.5 + (row - 1) * 0.9, -0.5) * CFrame.Angles(0, math.rad(90), 0), 3.6, 1)
		end
	end
	-- the chopping block and its axe
	Post(model, "Block", 1.3, 1.8, f * CFrame.new(2, 0, -1), DARK, Enum.Material.Wood, true)
	local axe = f * CFrame.new(2.1, 1.3, -1.1) * CFrame.Angles(0, math.rad(30), math.rad(-28))
	Part(model, "AxeHandle", Vector3.new(0.22, 2.6, 0.22), axe * CFrame.new(0, 1.2, 0), WOOD, Enum.Material.Wood)
	Wedge(model, "AxeHead", Vector3.new(0.18, 0.8, 0.9), axe * CFrame.new(0, 0.15, -0.35) * CFrame.Angles(0, math.rad(180), 0), Color3.fromRGB(150, 160, 176), Enum.Material.Metal)
	WorldShapes.Crate(model, f * CFrame.new(5, 0, -2) * CFrame.Angles(0, math.rad(18), 0), 2.2)
	WorldShapes.Drift(model, f * CFrame.new(-1, 0, 4), Vector3.new(6, 1.4, 3))
end

function RECIPES.SupplyCrates(model: Model, f: CFrame)
	WorldShapes.Crate(model, f * CFrame.new(-1.6, 0, 0.5) * CFrame.Angles(0, math.rad(8), 0), 2.6)
	WorldShapes.Crate(model, f * CFrame.new(1.2, 0, 0.8) * CFrame.Angles(0, math.rad(-12), 0), 2.6)
	WorldShapes.Crate(model, f * CFrame.new(-0.3, 2.6, 0.6) * CFrame.Angles(0, math.rad(25), 0), 2.2)
	WorldShapes.Barrel(model, f * CFrame.new(3.8, 0, -0.5))
	-- the sled leaning on the left crate's front: turned to face the crate, then its front tipped up onto it (its back
	-- end on the snow, its seat toward the plaza)
	WorldShapes.Sled(model, f * CFrame.new(-1.6, 2.1, -1.9) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(62), 0, 0))
	WorldShapes.Lantern(model, f * CFrame.new(4.6, 0, 2.6), 3, Color3.fromRGB(255, 196, 120))
	WorldShapes.Drift(model, f * CFrame.new(0, 0, 3.4), Vector3.new(7, 1.2, 2.6))
end

-- The cocoa stand's lights: warm white, or the season's colours while the seasonal set shows.
local SEASON_COLOURS = { Color3.fromRGB(230, 50, 50), Color3.fromRGB(60, 200, 90), Color3.fromRGB(255, 200, 70) }
local WARM = Color3.fromRGB(255, 214, 150)
local stallLights = {}

local function paintLights(seasonal: boolean)
	for k, bulb in stallLights do
		if bulb.Parent then
			local colour = if seasonal then SEASON_COLOURS[(k - 1) % #SEASON_COLOURS + 1] else WARM
			bulb:SetAttribute("BulbColor", colour)
			bulb.Color = colour
		end
	end
end

local seasonalHolder: Model? = nil
local seasonalFrame: CFrame? = nil
local function wreath(seasonal: boolean)
	if seasonalHolder then
		seasonalHolder:Destroy()
		seasonalHolder = nil
	end
	if not (seasonal and seasonalFrame) then
		return
	end
	local holder = Instance.new("Model")
	holder.Name = "SeasonalWreath"
	local at = seasonalFrame * CFrame.new(0, 1.4, -1.55) -- on the counter's front
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		-- (chunky leaves: cubes turned each a little, about 400 triangles fewer each than a ball)
		Part(holder, "Leaf", Vector3.one * 0.46, at * CFrame.new(math.cos(a) * 0.55, math.sin(a) * 0.55, 0) * CFrame.Angles(0, 0, a + math.rad(20)), Color3.fromRGB(40, 120, 60), Enum.Material.SmoothPlastic)
	end
	Part(holder, "Bow", Vector3.new(0.6, 0.35, 0.15), at * CFrame.new(0, -0.6, -0.1), Color3.fromRGB(210, 40, 40), Enum.Material.SmoothPlastic)
	holder.Parent = (seasonalFrame and Scenes.Stall) or nil
	seasonalHolder = holder
end

function RECIPES.CocoaStand(model: Model, f: CFrame)
	-- the counter faces the plaza (-Z); the cook stands behind it
	Part(model, "Counter", Vector3.new(6, 2.4, 1.8), f * CFrame.new(0, 1.2, -0.5), WOOD, Enum.Material.WoodPlanks, true)
	Part(model, "CounterTop", Vector3.new(6.4, 0.25, 2.2), f * CFrame.new(0, 2.5, -0.5), DARK, Enum.Material.Wood)
	for _, x in { -2.9, 2.9 } do
		Part(model, "Post", Vector3.new(0.35, 5.6, 0.35), f * CFrame.new(x, 2.8, -1.3), DARK, Enum.Material.Wood)
		Part(model, "BackPost", Vector3.new(0.35, 5.2, 0.35), f * CFrame.new(x, 2.6, 1.6), DARK, Enum.Material.Wood)
	end
	Part(model, "Back", Vector3.new(6, 3.2, 0.25), f * CFrame.new(0, 3.6, 1.65), WOOD, Enum.Material.WoodPlanks)
	-- the striped canopy, sloping toward the plaza
	for k = 0, 5 do
		local colour = if k % 2 == 0 then Color3.fromRGB(200, 60, 60) else Color3.fromRGB(250, 246, 240)
		Part(model, "Canopy", Vector3.new(1.1, 0.15, 3.8), f * CFrame.new(-2.75 + k * 1.1, 5.7, 0.15) * CFrame.Angles(math.rad(-14), 0, 0), colour, Enum.Material.Fabric)
	end
	WorldShapes.Mound(model, "CanopySnow", Vector3.new(6.4, 0.35, 3.4), f * CFrame.new(0, 6.05, 0.4) * CFrame.Angles(math.rad(-14), 0, 0), WorldShapes.Snow, Enum.Material.Snow)
	-- the sign
	local sign = Part(model, "Sign", Vector3.new(4.2, 1, 0.2), f * CFrame.new(0, 4.85, -1.95), Color3.fromRGB(70, 46, 32), Enum.Material.Wood)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(420, 100)
	gui.LightInfluence = 0.3
	gui.MaxDistance = 120
	gui.Parent = sign
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 226, 170)
	text.TextStrokeTransparency = 0.2
	text.Text = "HOT COCOA"
	text.Parent = gui
	-- the steaming pot and the mugs
	Post(model, "Pot", 1.1, 1.5, f * CFrame.new(1.6, 2.6, 0), Color3.fromRGB(60, 60, 70), Enum.Material.Metal)
	local steam = Part(model, "Steam", Vector3.new(1, 0.2, 1), f * CFrame.new(1.6, 3.75, 0), WorldShapes.Snow, Enum.Material.SmoothPlastic)
	steam.Transparency = 1
	WorldShapes.Emitter(steam, "Steam")
	for k, x in { -2.2, -1.4, -0.6 } do
		Post(model, "Mug", 0.55, 0.5, f * CFrame.new(x, 2.62, -1 + (k % 2) * 0.3), if k == 2 then Color3.fromRGB(80, 140, 220) else Color3.fromRGB(230, 90, 80), Enum.Material.SmoothPlastic)
	end
	-- string lights along the canopy's front edge, twinkling
	table.clear(stallLights)
	for k = 0, 9 do
		local x = -2.8 + k * 0.62
		local sag = math.sin(k / 9 * math.pi) * 0.35
		-- (each bulb a little cube on its corner: a Ball is about 400 triangles, a cube 12)
		local bulb = Part(model, "Bulb", Vector3.one * 0.26, f * CFrame.new(x, 5.15 - sag, -1.85) * CFrame.Angles(math.rad(45), math.rad(45), 0), WARM, Enum.Material.Neon)
		bulb.CastShadow = false
		bulb:SetAttribute("Twinkle", true)
		table.insert(stallLights, bulb)
	end
	seasonalFrame = f
	Scenes.Stall = model
end

function RECIPES.PineGrove(model: Model, f: CFrame)
	for _, pine in { { -6, 3, 24, true }, { -1, 7, 18, true }, { 4.5, 4, 21, true }, { 7.5, -1.5, 13, false }, { -4, -2.5, 11, false } } do
		WorldShapes.Pine(model, f * CFrame.new(pine[1], 0, pine[2]), pine[3], pine[4])
	end
	WorldShapes.Rock(model, f * CFrame.new(1.5, -0.2, -3.5), 2.4, ROCK)
	WorldShapes.Rock(model, f * CFrame.new(-7.5, -0.2, -0.5) * CFrame.Angles(0, 2, 0), 1.8, ROCK)
	WorldShapes.Drift(model, f * CFrame.new(2, 0, 1), Vector3.new(6, 1.5, 3.5))
	WorldShapes.Drift(model, f * CFrame.new(-4, 0, 6), Vector3.new(5, 1.3, 3))
end

function RECIPES.SnowmanSled(model: Model, f: CFrame)
	WorldShapes.Snowman(model, f * CFrame.new(-2, 0, 0) * CFrame.Angles(0, math.rad(-15), 0), 6)
	WorldShapes.Sled(model, f * CFrame.new(3, 0, 1.2) * CFrame.Angles(0, math.rad(55), 0))
	WorldShapes.Crate(model, f * CFrame.new(4.2, 0, 3.8) * CFrame.Angles(0, math.rad(-20), 0), 1.8)
	WorldShapes.Drift(model, f * CFrame.new(-1, 0, 3.5), Vector3.new(5, 1.2, 2.6))
end

function RECIPES.CrystalRocks(model: Model, f: CFrame)
	WorldShapes.Rock(model, f * CFrame.new(-2.5, -0.3, 1), 4, ROCK)
	WorldShapes.Rock(model, f * CFrame.new(2.5, -0.2, 2) * CFrame.Angles(0, 1.3, 0), 3, ROCK)
	WorldShapes.Rock(model, f * CFrame.new(0.4, -0.2, -2.6) * CFrame.Angles(0, 2.1, 0), 1.6, ROCK)
	crystals(model, f * CFrame.new(-0.2, 0, 0.2), 1.3)
	crystals(model, f * CFrame.new(4.4, 0, -1.5), 0.8)
	WorldShapes.Pine(model, f * CFrame.new(-5.5, 0, 5), 17, true)
end

-- The pond's benches: looking over the ice (-Z), not colliding (like the pond).
local function bench(model: Model, f: CFrame)
	Part(model, "Seat", Vector3.new(5, 0.35, 1.2), f * CFrame.new(0, 1.2, 0), WOOD, Enum.Material.WoodPlanks)
	Part(model, "Back", Vector3.new(5, 1.2, 0.25), f * CFrame.new(0, 2.1, 0.55) * CFrame.Angles(math.rad(-10), 0, 0), WOOD, Enum.Material.WoodPlanks)
	for _, x in { -2.1, 2.1 } do
		Part(model, "Leg", Vector3.new(0.3, 1.2, 1), f * CFrame.new(x, 0.6, 0), DARK, Enum.Material.Wood)
	end
	WorldShapes.Mound(model, "SeatSnow", Vector3.new(1.8, 0.25, 0.9), f * CFrame.new(1.2, 1.42, 0), WorldShapes.Snow, Enum.Material.Snow)
end

-- The pond's scene: each piece at its point in the pond's frame, on the plaza's snow, facing the pond's centre.
local function pondSide(folder: Folder)
	local pond = Pond.FrameOf()
	for k, piece in WorldDressingConfig.Pond.Side do
		local model = Instance.new("Model")
		model.Name = piece.Kind .. k
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		local at = (pond * CFrame.new(piece.X, 0, piece.Z)).Position
		local f = CFrame.lookAt(at, Vector3.new(pond.Position.X, at.Y, pond.Position.Z))
		if piece.Kind == "CocoaStand" then
			RECIPES.CocoaStand(model, f)
		elseif piece.Kind == "Bench" then
			bench(model, f)
		elseif piece.Kind == "Snowman" then
			WorldShapes.Snowman(model, f * CFrame.Angles(0, math.rad(-20), 0), piece.Height)
		else
			warn(`[World] the pond's scene has no {piece.Kind}`)
		end
		model.Parent = folder
	end
end

-- A scene's frame: its plaza point on the snow, facing the plaza's centre.
function Scenes.FrameOf(scene): CFrame
	local x, z = WorldDressingRules.PlazaPoint(scene.Degrees, scene.Radius)
	local y = WorldShapes.GroundAt(x, z)
	return CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(0, y, 0))
end

function Scenes.Start(root: Folder)
	local folder = Instance.new("Folder")
	folder.Name = "Scenes"
	for _, scene in WorldDressingConfig.Scenes do
		local recipe = RECIPES[scene.Kind]
		if not recipe then
			warn(`[World] no recipe for the scene {scene.Kind}`)
			continue
		end
		local model = Instance.new("Model")
		model.Name = scene.Kind
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		recipe(model, Scenes.FrameOf(scene))
		model.Parent = folder
	end
	local side = Instance.new("Folder")
	side.Name = "PondSide"
	pondSide(side)
	side.Parent = folder
	folder.Parent = root
	local function seasonal(shown: boolean)
		paintLights(shown)
		wreath(shown)
	end
	WorldDressingService.OnSeasonalChanged(seasonal)
	seasonal(WorldDressingService.SeasonalShown())
end

return Scenes
