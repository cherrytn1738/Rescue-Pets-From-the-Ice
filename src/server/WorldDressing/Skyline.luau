--[[
Skyline (server, WorldDressingService): far things on the hills and mountains, so the horizon isn't bare dunes
(WorldDressingConfig.Skyline). Each stands on the terrain where it is (WorldShapes.GroundAt):
  IglooVillage  igloos round a wooden hut whose chimney smokes, lanterns and a woodpile, on the hills (plain parts)
  IceCliffs     a ridge of rounded, layered ice cliffs with snow on every ledge, far out (a mesh: MeshModels)
  Waterfall     a rounded rock cliff with a waterfall frozen down its middle in bulging columns, icicles along the
                lip and a frozen pool (a mesh: MeshModels)
  Observatory   on the highest mountain ground near its spot: a stone drum, a white dome with its slit and telescope,
                a lit window (plain parts)
One Persistent model: a client has it at any distance (StreamingEnabled would otherwise drop it past 240 studs).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local WorldDressingRules = require(ReplicatedStorage.WorldDressingRules)
local WorldShapes = require(ReplicatedStorage.WorldShapes)
local MeshModels = require(script.Parent.MeshModels)

local Skyline = {}

local Part, Ball, Post, Ellipsoid, Wedge = WorldShapes.Part, WorldShapes.Ball, WorldShapes.Post, WorldShapes.Ellipsoid, WorldShapes.Wedge

-- A spot on the terrain at a plaza point, facing the plaza's centre (-Z toward it).
local function spot(degrees: number, radius: number, sink: number?): CFrame
	local x, z = WorldDressingRules.PlazaPoint(degrees, radius)
	local y = WorldShapes.GroundAt(x, z) - (sink or 0)
	return CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(0, y, 0))
end

local function iglooVillage(parent: Instance)
	local settings = WorldDressingConfig.Skyline.IglooVillage
	local village = Instance.new("Model")
	village.Name = "IglooVillage"
	local centre = spot(settings.Degrees, settings.Radius)
	-- the hut in the middle, its door toward the plaza
	local hut = centre
	local wood, dark = WorldDressingConfig.Wood, WorldDressingConfig.DarkWood
	Part(village, "Hut", Vector3.new(14, 9, 11), hut * CFrame.new(0, 4, 0), wood, Enum.Material.WoodPlanks, true)
	Part(village, "Footing", Vector3.new(15, 6, 12), hut * CFrame.new(0, -3, 0), Color3.fromRGB(110, 104, 100), Enum.Material.Cobblestone) -- (on a slope)
	-- the roof: two wedges meeting at the ridge (a wedge's tall face is its back, +Z; it slopes down to its front)
	for _, side in { -1, 1 } do
		local turn = CFrame.Angles(0, if side > 0 then math.pi else 0, 0)
		Wedge(village, "Roof", Vector3.new(15.5, 5, 7), hut * CFrame.new(0, 11, side * 3.1) * turn, dark, Enum.Material.Wood)
		Wedge(village, "RoofSnow", Vector3.new(15.8, 4.4, 6.6), hut * CFrame.new(0, 11.5, side * 3.2) * turn, WorldShapes.Snow, Enum.Material.Snow)
	end
	local chimney = Part(village, "Chimney", Vector3.new(2.4, 6, 2.4), hut * CFrame.new(4, 14, 2), Color3.fromRGB(120, 96, 88), Enum.Material.Brick)
	local smoke = Part(village, "Smoke", Vector3.new(2, 0.2, 2), chimney.CFrame * CFrame.new(0, 3.1, 0), WorldShapes.Snow)
	smoke.Transparency = 1
	WorldShapes.Emitter(smoke, "Smoke")
	for _, x in { -3.5, 3.5 } do
		local window = Part(village, "Window", Vector3.new(2.4, 2.2, 0.2), hut * CFrame.new(x, 5, -5.55), Color3.fromRGB(255, 196, 110), Enum.Material.Neon)
		window.CastShadow = false
		window:SetAttribute("DressingBulb", true)
		window:SetAttribute("BulbColor", window.Color)
	end
	Part(village, "Door", Vector3.new(2.8, 5, 0.2), hut * CFrame.new(0, 2.5, -5.55), dark, Enum.Material.Wood)
	-- the igloos round it, each turned to face the hut
	local count = settings.Igloos
	for k = 1, count do
		local a = (k - 1) / count * math.pi * 2 + 0.6
		local x, z = math.cos(a) * settings.Spread, math.sin(a) * settings.Spread
		local at = centre * CFrame.new(x, 0, z)
		local radius = 6 + (k % 3) * 1.5
		-- on a slope, stand on the high side of its footprint (the dome's lower half fills the low side), so the
		-- hill never swallows half of it
		local ground = WorldShapes.GroundAt(at.X, at.Z)
		for _, offset in { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) } do
			local p = at.Position + offset * radius * 0.7
			ground = math.max(ground, WorldShapes.GroundAt(p.X, p.Z))
		end
		local here = Vector3.new(at.X, ground, at.Z)
		WorldShapes.Igloo(village, CFrame.lookAt(here, Vector3.new(centre.X, ground, centre.Z)), radius)
	end
	-- lanterns and a woodpile in front of the hut
	for _, x in { -9, 9 } do
		WorldShapes.Lantern(village, hut * CFrame.new(x, 0, -9), 5, Color3.fromRGB(255, 190, 110))
	end
	for row, n in { 3, 2 } do
		for k = 1, n do
			WorldShapes.Cylinder(village, "Log", 6, 1.4, hut * CFrame.new(10, 0.7 + (row - 1) * 1.25, -2 + (k - (n + 1) / 2) * 1.45), wood, Enum.Material.Wood)
		end
	end
	village.Parent = parent
end

-- The ice cliffs and the frozen waterfall: meshes (WorldDressing/MeshModels), each on the terrain at its spot, sunk a
-- little into the slope.
local function meshAt(parent: Instance, name: string, settings)
	local model = MeshModels.Load(name)
	if model then
		model:PivotTo(spot(settings.Degrees, settings.Radius, settings.Sink))
		model.Parent = parent
	end
end

-- The highest terrain within `search` studs of a plaza point (a coarse grid of rays down).
local function highestNear(degrees: number, radius: number, search: number): Vector3
	local x0, z0 = WorldDressingRules.PlazaPoint(degrees, radius)
	local best = Vector3.new(x0, WorldShapes.GroundAt(x0, z0), z0)
	local step = search / 4
	for dx = -search, search, step do
		for dz = -search, search, step do
			local y = WorldShapes.GroundAt(x0 + dx, z0 + dz)
			if y > best.Y then
				best = Vector3.new(x0 + dx, y, z0 + dz)
			end
		end
	end
	return best
end

local function observatory(parent: Instance)
	local settings = WorldDressingConfig.Skyline.Observatory
	local building = Instance.new("Model")
	building.Name = "Observatory"
	local top = highestNear(settings.Degrees, settings.Radius, settings.Search)
	local at = CFrame.lookAt(top - Vector3.new(0, 3, 0), Vector3.new(0, top.Y - 3, 0))
	local stone = Color3.fromRGB(150, 160, 176)
	Post(building, "Drum", 16, 30, at, stone, Enum.Material.Cobblestone, true)
	Post(building, "Band", 1.4, 31, at * CFrame.new(0, 15, 0), Color3.fromRGB(110, 118, 132), Enum.Material.Slate)
	Ball(building, "Dome", 29, at * CFrame.new(0, 16, 0), Color3.fromRGB(236, 240, 246), Enum.Material.SmoothPlastic, true)
	-- the slit, open toward the plaza, and the telescope poking out of it
	Part(building, "Slit", Vector3.new(4, 13, 1.6), at * CFrame.new(0, 24, -11.8) * CFrame.Angles(math.rad(-38), 0, 0), Color3.fromRGB(30, 36, 52), Enum.Material.SmoothPlastic)
	WorldShapes.Cylinder(building, "Telescope", 16, 3.2, at * CFrame.new(0, 26, -10) * CFrame.Angles(math.rad(38), math.rad(90), 0), Color3.fromRGB(70, 76, 96), Enum.Material.Metal)
	-- lit windows round the drum
	for k = 0, 3 do
		local a = math.rad(-30 + k * 20)
		local window = Part(building, "Window", Vector3.new(2.6, 4, 0.4), at * CFrame.Angles(0, a, 0) * CFrame.new(0, 8, -15), Color3.fromRGB(255, 214, 140), Enum.Material.Neon)
		window.CastShadow = false
		window:SetAttribute("DressingBulb", true)
		window:SetAttribute("BulbColor", window.Color)
	end
	-- a mast with a red light on top
	Part(building, "Mast", Vector3.new(0.8, 14, 0.8), at * CFrame.new(11, 21, 6), Color3.fromRGB(90, 96, 110), Enum.Material.Metal)
	local beacon = Ball(building, "Beacon", 1.6, at * CFrame.new(11, 28.5, 6), Color3.fromRGB(255, 70, 70), Enum.Material.Neon)
	beacon.CastShadow = false
	beacon:SetAttribute("Twinkle", true)
	building.Parent = parent
end

function Skyline.Start(root: Folder)
	local skyline = Instance.new("Model")
	skyline.Name = "Skyline"
	skyline.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	for _, build in { iglooVillage, observatory } do
		local ok, problem = pcall(build, skyline)
		if not ok then
			warn("[World] the skyline:", problem)
		end
	end
	skyline.Parent = root
	-- (the meshes load in their own thread: an asset's first load yields)
	task.spawn(function()
		meshAt(skyline, "IceCliffs", WorldDressingConfig.Skyline.IceCliffs)
		meshAt(skyline, "FrozenWaterfall", WorldDressingConfig.Skyline.Waterfall)
	end)
end

return Skyline
