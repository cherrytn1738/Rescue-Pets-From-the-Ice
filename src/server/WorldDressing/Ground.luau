--[[
Ground (server, WorldDressingService): the ground's dressing (WorldDressingConfig.Ground).
 - Each path from the plaza to a gate gets low banks of packed snow along both sides (outside its 12 studs) and a plank
   boardwalk over its last stretch into the gate.
 - Trails of footprints and sled tracks across the snow; patches of blue ice. All flat, lying on the snow, CanCollide
   off: nothing to trip on or slide on.
 - Drifts against every plot's front walls (outside) and side walls (inside), and snow-capped rocks in the gaps
   between the paths.
Workspace.WorldDressing.Ground: one model for the plaza's ring (Paths, Trails, Rocks) and one per plot (its drifts),
each streaming with distance.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapConfig = require(ReplicatedStorage.MapConfig)
local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local WorldDressingRules = require(ReplicatedStorage.WorldDressingRules)
local WorldShapes = require(ReplicatedStorage.WorldShapes)

local Ground = {}

local SETTINGS = WorldDressingConfig.Ground

local function flat(part: BasePart)
	part.CastShadow = false
	part.CanCollide = false
end

local function plazaPoint(point): Vector3
	local x, z = WorldDressingRules.PlazaPoint(point[1], point[2])
	return Vector3.new(x, MapConfig.Ground, z)
end

-- Points every `step` studs along a polyline of plaza points, with the way it goes at each.
local function along(points, step: number): { { at: Vector3, way: Vector3 } }
	local out = {}
	local carry = 0
	for i = 1, #points - 1 do
		local a, b = plazaPoint(points[i]), plazaPoint(points[i + 1])
		local length = (b - a).Magnitude
		local way = (b - a).Unit
		local d = carry
		while d < length do
			table.insert(out, { at = a + way * d, way = way })
			d += step
		end
		carry = d - length
	end
	return out
end

local function paths(model: Model)
	local banks = SETTINGS.PathBanks
	local walk = SETTINGS.Boardwalk
	local half = WorldDressingRules.PathWidth / 2
	for index = 1, MapConfig.PlotCount do
		local front = MapConfig.PlotPoint(index, 0, MapConfig.PlotSize / 2, 0)
		local direction = Vector3.new(front.X, 0, front.Z).Unit
		local from = direction * (MapConfig.PlazaRadius + 1)
		local to = Vector3.new(front.X, 0, front.Z) - direction * 2
		local length = (to - from).Magnitude
		local frame = CFrame.lookAt(from, to)
		for _, side in { -1, 1 } do
			local bank = WorldShapes.Ellipsoid(model, "PathBank", Vector3.new(banks.Width, banks.Height * 2, length - walk.Length),
				frame * CFrame.new(side * (half + banks.Width / 2), MapConfig.Ground, -(length - walk.Length) / 2), banks.Color, Enum.Material.Snow)
			flat(bank)
		end
		-- the boardwalk: planks across the path's last stretch, just above it
		local count = math.floor(walk.Length / (walk.Plank + walk.Gap))
		for k = 0, count - 1 do
			local z = length - k * (walk.Plank + walk.Gap) - walk.Plank / 2
			local plank = WorldShapes.Part(model, "Plank", Vector3.new(WorldDressingRules.PathWidth - 1 + (k % 2) * 0.6, 0.18, walk.Plank),
				frame * CFrame.new((k % 3 - 1) * 0.15, MapConfig.Ground + 0.45, -z), walk.Color, Enum.Material.WoodPlanks)
			flat(plank)
		end
		for _, side in { -1, 1 } do -- the boardwalk's rails
			local rail = WorldShapes.Part(model, "Rail", Vector3.new(0.4, 0.3, walk.Length), frame * CFrame.new(side * (half - 0.3), MapConfig.Ground + 0.55, -(length - walk.Length / 2)), WorldDressingConfig.DarkWood, Enum.Material.Wood)
			flat(rail)
		end
	end
end

local function trails(model: Model)
	local prints = SETTINGS.Footprints
	for _, trail in prints.Trails do
		for k, step in along(trail, prints.Step) do
			local side = if k % 2 == 0 then 1 else -1
			local across = Vector3.new(-step.way.Z, 0, step.way.X)
			local at = step.at + across * side * 0.35
			at = Vector3.new(at.X, WorldShapes.GroundAt(at.X, at.Z) + 0.03, at.Z)
			local footprint = WorldShapes.Disc(model, "Footprint", prints.Diameter, prints.Thickness, CFrame.lookAt(at, at + step.way), prints.Color, Enum.Material.Snow)
			flat(footprint)
		end
	end
	local sled = SETTINGS.SledTracks
	for _, trail in sled.Trails do
		local points = along(trail, 2)
		for k = 1, #points - 1 do
			local a, b = points[k], points[k + 1]
			local across = Vector3.new(-a.way.Z, 0, a.way.X)
			for _, side in { -1, 1 } do
				local p0 = a.at + across * side * sled.Apart / 2
				local p1 = b.at + across * side * sled.Apart / 2
				p0 = Vector3.new(p0.X, WorldShapes.GroundAt(p0.X, p0.Z) + 0.04, p0.Z)
				p1 = Vector3.new(p1.X, WorldShapes.GroundAt(p1.X, p1.Z) + 0.04, p1.Z)
				local track = WorldShapes.Part(model, "SledTrack", Vector3.new(sled.Width, 0.05, (p1 - p0).Magnitude + 0.1),
					CFrame.lookAt((p0 + p1) / 2, p1), sled.Color, Enum.Material.Snow)
				flat(track)
			end
		end
	end
	for _, patch in SETTINGS.IcePatches do
		local centre = plazaPoint({ patch.Degrees, patch.Radius })
		centre = Vector3.new(centre.X, WorldShapes.GroundAt(centre.X, centre.Z), centre.Z)
		-- a few overlapping discs: an uneven patch
		for k, disc in { { 0, 0, 1 }, { 0.45, 0.2, 0.7 }, { -0.4, 0.35, 0.6 }, { 0.1, -0.5, 0.65 } } do
			local size = patch.Size * disc[3] * 2
			local ice = WorldShapes.Cylinder(model, "IcePatch", 0.12, size,
				CFrame.new(centre + Vector3.new(disc[1] * patch.Size, 0.04 + k * 0.004, disc[2] * patch.Size)) * CFrame.Angles(0, 0, math.rad(90)), SETTINGS.IceColor, Enum.Material.Ice)
			ice.Reflectance = 0.15
			flat(ice)
		end
	end
end

local function rocks(model: Model)
	for k, rock in SETTINGS.Rocks do
		local at = plazaPoint({ rock.Degrees, rock.Radius })
		local ground = WorldShapes.GroundAt(at.X, at.Z)
		WorldShapes.Rock(model, CFrame.new(at.X, ground - rock.Size * 0.1, at.Z) * CFrame.Angles(0, math.rad(k * 47), 0), rock.Size, SETTINGS.Rock)
	end
end

local function plotDrifts(root: Instance)
	for index = 1, MapConfig.PlotCount do
		local model = Instance.new("Model")
		model.Name = "Plot" .. index
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		for k, drift in SETTINGS.WallDrifts do
			local cframe = MapConfig.PlotCFrame(index) * CFrame.new(drift.X, 0, drift.Z) * CFrame.Angles(0, math.rad((k % 3 - 1) * 6), 0)
			WorldShapes.Drift(model, cframe, drift.Size).CanCollide = false
		end
		model.Parent = root
	end
end

function Ground.Start(root: Folder)
	local folder = Instance.new("Folder")
	folder.Name = "Ground"
	local ring = Instance.new("Model")
	ring.Name = "PlazaRing"
	paths(ring)
	trails(ring)
	rocks(ring)
	ring.Parent = folder
	plotDrifts(folder)
	folder.Parent = root
end

return Ground
