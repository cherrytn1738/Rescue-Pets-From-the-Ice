--[[
Pond (server, WorldDressingService): the frozen pond in the plaza (WorldDressingConfig.Pond). Decoration only: a sheet
of blue ice a hair above the plaza's snow with a lighter sheen and a few cracks, a ring of snow round it, rocks and
reeds on its rim, an ice-fishing hole with a rod stuck in the snow beside it, a bench facing the plaza's middle and a
pair of skates left on the ice. Nothing in it collides or can be touched: you walk over it on the snow, so it changes
no physics and stands in nobody's way. One Atomic model (it streams in whole).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local WorldDressingRules = require(ReplicatedStorage.WorldDressingRules)
local WorldShapes = require(ReplicatedStorage.WorldShapes)

local Pond = {}

local Part, Ball, Post, Ellipsoid, Cylinder = WorldShapes.Part, WorldShapes.Ball, WorldShapes.Post, WorldShapes.Ellipsoid, WorldShapes.Cylinder

-- A flat disc lying on the ground at `cframe` (a cylinder's axis turned up).
local function disc(model, name, diameter: number, thickness: number, cframe: CFrame, colour: Color3, material: Enum.Material)
	return Cylinder(model, name, thickness, diameter, cframe * CFrame.Angles(0, 0, math.rad(90)), colour, material)
end

function Pond.FrameOf(): CFrame
	local settings = WorldDressingConfig.Pond
	local x, z = WorldDressingRules.PlazaPoint(settings.Degrees, settings.Radius)
	local y = WorldShapes.PlazaTop
	-- -Z toward the plaza's middle (where the tree stands)
	return CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(0, y, 0))
end

function Pond.Build(): Model
	local settings = WorldDressingConfig.Pond
	local size = settings.Size
	local f = Pond.FrameOf()
	local model = Instance.new("Model")
	model.Name = "FrozenPond"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	-- the ice: a deep blue sheet, a paler sheen in the middle, the cracks
	local ice = disc(model, "Ice", size * 2, 0.14, f * CFrame.new(0, 0.07, 0), settings.Ice, Enum.Material.Ice)
	ice.Reflectance = 0.12
	disc(model, "Sheen", size * 1.25, 0.15, f * CFrame.new(1.2, 0.075, -0.8), settings.Ice:Lerp(Color3.new(1, 1, 1), 0.35), Enum.Material.Ice)
	for k, crack in { { -2.5, 1.5, 3.6, 25 }, { 2.8, -1.8, 2.8, -40 }, { -0.5, -3.6, 2.2, 75 }, { 3.6, 2.4, 1.8, 10 } } do
		Part(model, "Crack" .. k, Vector3.new(0.12, 0.02, crack[3]), f * CFrame.new(crack[1], 0.155, crack[2]) * CFrame.Angles(0, math.rad(crack[4]), 0), Color3.fromRGB(226, 242, 255), Enum.Material.SmoothPlastic)
	end

	-- the snowy rim: low mounds round the ice
	local rimCount = 14
	for k = 0, rimCount - 1 do
		local a = k / rimCount * math.pi * 2
		local r = size + 0.6
		local mound = Ellipsoid(model, "Rim", Vector3.new(4.2, 1.1, 2.2), f * CFrame.new(math.cos(a) * r, 0.05, math.sin(a) * r) * CFrame.Angles(0, -a + math.pi / 2, 0), WorldShapes.Snow, Enum.Material.Snow)
		mound.CastShadow = false
	end

	-- rocks on the rim's far side and left (the side facing the plaza's middle stays open, to look across the ice),
	-- reeds round it (angles from the pond's +X, 90 = away from the plaza's middle)
	for _, rock in { { 40, 1.6 }, { 122, 2.2 }, { 196, 1.3 } } do
		local a = math.rad(rock[1])
		WorldShapes.Rock(model, f * CFrame.new(math.cos(a) * (size + 1.2), -0.2, math.sin(a) * (size + 1.2)) * CFrame.Angles(0, a, 0), rock[2], WorldDressingConfig.Ground.Rock)
	end
	local reed, head = Color3.fromRGB(150, 132, 92), Color3.fromRGB(92, 64, 44)
	for _, clump in { 160, 250, 345 } do
		local a = math.rad(clump)
		local at = f * CFrame.new(math.cos(a) * (size + 0.2), 0, math.sin(a) * (size + 0.2))
		for k, stem in { { 0, 0, 3.2 }, { 0.5, 0.3, 2.6 }, { -0.4, 0.4, 2.9 }, { 0.2, -0.5, 2.2 } } do
			local lean = CFrame.Angles(math.rad(k * 4 - 8), 0, math.rad(6 - k * 3))
			Part(model, "Reed", Vector3.new(0.12, stem[3], 0.12), at * CFrame.new(stem[1], 0, stem[2]) * lean * CFrame.new(0, stem[3] / 2, 0), reed, Enum.Material.Grass)
			if k <= 2 then
				Part(model, "ReedHead", Vector3.new(0.28, 0.7, 0.28), at * CFrame.new(stem[1], 0, stem[2]) * lean * CFrame.new(0, stem[3] - 0.45, 0), head, Enum.Material.Fabric)
			end
		end
	end

	-- the ice-fishing hole and its rod, stuck in the snow at the rim
	disc(model, "Hole", 1.8, 0.17, f * CFrame.new(-3, 0.08, 2.4), Color3.fromRGB(24, 52, 92), Enum.Material.SmoothPlastic)
	disc(model, "HoleRim", 2.4, 0.16, f * CFrame.new(-3, 0.08, 2.4), Color3.fromRGB(214, 236, 255), Enum.Material.Snow)
	local rodBase = f * CFrame.new(-6.8, 0, 5.2)
	local rod = rodBase * CFrame.Angles(math.rad(-38), math.rad(-35), 0)
	Part(model, "Rod", Vector3.new(0.14, 5, 0.14), rod * CFrame.new(0, 2.2, 0), WorldDressingConfig.DarkWood, Enum.Material.Wood)
	local tip = (rod * CFrame.new(0, 4.7, 0)).Position
	local hole = (f * CFrame.new(-3, 0.2, 2.4)).Position
	local line = Part(model, "Line", Vector3.new(0.04, 0.04, (tip - hole).Magnitude), CFrame.lookAt((tip + hole) / 2, hole), Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic)
	line.CastShadow = false

	-- the bench on the far side, facing the plaza's middle
	local bench = f * CFrame.new(0, 0, size + 2.6)
	Part(model, "Seat", Vector3.new(5, 0.35, 1.2), bench * CFrame.new(0, 1.2, 0), WorldDressingConfig.Wood, Enum.Material.WoodPlanks)
	Part(model, "Back", Vector3.new(5, 1.2, 0.25), bench * CFrame.new(0, 2.1, 0.55) * CFrame.Angles(math.rad(-10), 0, 0), WorldDressingConfig.Wood, Enum.Material.WoodPlanks)
	for _, x in { -2.1, 2.1 } do
		Part(model, "Leg", Vector3.new(0.3, 1.2, 1), bench * CFrame.new(x, 0.6, 0), WorldDressingConfig.DarkWood, Enum.Material.Wood)
	end
	Ellipsoid(model, "SeatSnow", Vector3.new(1.8, 0.25, 0.9), bench * CFrame.new(1.2, 1.42, 0), WorldShapes.Snow, Enum.Material.Snow)

	-- a pair of skates on the ice by the bench
	for k, x in { -0.5, 0.5 } do
		local skate = f * CFrame.new(1.8 + x, 0.15, size - 2) * CFrame.Angles(0, math.rad(15 + k * 20), 0)
		Part(model, "Boot", Vector3.new(0.5, 0.55, 1.05), skate * CFrame.new(0, 0.42, 0.05), Color3.fromRGB(250, 250, 252), Enum.Material.SmoothPlastic)
		Part(model, "Shaft", Vector3.new(0.5, 0.45, 0.55), skate * CFrame.new(0, 0.9, 0.3), Color3.fromRGB(250, 250, 252), Enum.Material.SmoothPlastic)
		Part(model, "Blade", Vector3.new(0.08, 0.14, 1.25), skate * CFrame.new(0, 0.07, 0), Color3.fromRGB(176, 186, 200), Enum.Material.Metal)
		Ball(model, "Pompom", 0.3, skate * CFrame.new(0, 1.2, 0.45), Color3.fromRGB(220, 70, 70), Enum.Material.Fabric)
	end

	-- a little sign
	local signAt = f * CFrame.new(-size - 1.6, 0, -1.5) * CFrame.Angles(0, math.rad(30), 0) -- (facing the plaza's middle)
	Post(model, "SignPost", 2.6, 0.25, signAt, WorldDressingConfig.DarkWood, Enum.Material.Wood)
	local board = Part(model, "Sign", Vector3.new(2.8, 1, 0.18), signAt * CFrame.new(0, 2.4, 0), WorldDressingConfig.Wood, Enum.Material.Wood)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(280, 100)
	gui.LightInfluence = 0.3
	gui.MaxDistance = 90
	gui.Parent = board
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(255, 246, 226)
	text.TextStrokeTransparency = 0.3
	text.Text = "FROZEN POND"
	text.Parent = gui
	Ellipsoid(model, "SignSnow", Vector3.new(2.6, 0.28, 0.4), signAt * CFrame.new(0, 2.95, 0), WorldShapes.Snow, Enum.Material.Snow)

	-- nothing in the pond collides (WorldShapes.Rock's stone would)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
		end
	end
	return model
end

function Pond.Start(root: Folder)
	Pond.Build().Parent = root
end

return Pond
