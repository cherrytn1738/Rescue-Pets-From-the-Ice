--[[
WorldDressingRules (pure): what the world's dressing (WorldDressingConfig) must stay out of, and its small decisions,
shared by the server, the clients and tests/WorldDressing.spec.luau. Flat positions (x, z) in studs; a prop is a circle
round its centre (its footprint).

 * PlazaPoint(degrees, radius) -> x, z            a plaza point (0 = +Z, 90 = +X) in the world
 * PondPoint(x, z) -> x, z                        a point in the pond's frame (WorldDressingConfig.Pond: -Z toward the
                                                  plaza's middle, as Pond.FrameOf) in the world
 * KeepOuts()                                     every place kept clear round the plaza:
     - each path to a gate: a strip from the plaza's rim to the gate, the path's width and PathMargin each side;
     - each plot's square and TapMargin round it (a plot's own dressing is checked with the plot rules below);
     - the plaza's things: the leaderboards, the codes kiosk, the daily and group chests, the snow garden (where the
       VIP lounge stood), the spawn, the Christmas tree, the comet's crater, the showcase tower and the Hall of Fame's
       statues.
 * Blocking(x, z, radius, ignore?) -> name?       the first keep-out the circle overlaps (ignore: names to skip)
 * PlotKeepOuts()                                 the same inside a plot (plot space): the tapping spot, the footpath,
                                                  the gate, the ice's mound and ring, and every build pad
 * PlotBlocking(x, z, radius, ignore?) -> name?   ...the first one a circle in plot space overlaps
 * ZoneBlocking(zone) -> name?                    ...the first one a plot-space rectangle overlaps
 * PadExtras(pad) -> list                         a built pad's drifts (behind it, inside the walls) and lanterns
                                                  (each side), plot space: { Kind, CFrame, Radius } each
 * WanderCount(plots) -> number                   how many pets each of `plots` owned plots shows wandering
 * WanderPets(pets, equipped, count) -> list      which: the best pets not following their owner (PetRules' order),
                                                  { CreatureId, Golden?, Variant? } each
 * TopEntry(entries) -> entry?                    the Hall of Fame's choice among { UserId, Value, Joined }: the most,
                                                  ties to the earliest joined; nobody above 0: nil
 * StatuePet(pets) -> creature id?                the pet their statue shows: their best (PetRules' order, the
                                                  strongest first); nil with none
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)
local PetRules = require(ReplicatedStorage.PetRules)
local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)

local WorldDressingRules = {}

WorldDressingRules.PathWidth = 12 -- (PlazaService: every path is 12 studs wide)
WorldDressingRules.PathMargin = 3 -- studs kept clear beside every path
WorldDressingRules.PadMargin = 4 -- ...round every build pad (a station grows past its pad as it evolves)
WorldDressingRules.TapClear = 8 -- ...round the tapping spot
WorldDressingRules.RingClear = 4 -- ...round the ice's mound (the ring round the ice stands on it)

function WorldDressingRules.PlazaPoint(degrees: number, radius: number): (number, number)
	local a = math.rad(degrees)
	return math.sin(a) * radius, math.cos(a) * radius
end

function WorldDressingRules.PondPoint(x: number, z: number): (number, number)
	local pond = WorldDressingConfig.Pond
	local cx, cz = WorldDressingRules.PlazaPoint(pond.Degrees, pond.Radius)
	-- the pond's frame looks at the plaza's middle: its -Z is (-cx, -cz) / radius, its +X that turned (CFrame.lookAt)
	local lx, lz = -cx / pond.Radius, -cz / pond.Radius
	local rx, rz = -lz, lx
	return cx + rx * x - lx * z, cz + rz * x - lz * z
end

-- The plaza's things (PlazaService: boards at 58 studs, 157.5 + 45 * i; the codes kiosk at 58, 292.5; the chests at
-- 50, 67.5 and 112.5; the snow garden at 62, 337.5), the spawn and the tree (WorldDressingConfig.Seasonal), the
-- comet's crater (PlazaService.CometSpot) and the showcase tower (MapConfig.Showcase).
local function plazaThings()
	local things = {}
	local function add(name: string, degrees: number, radius: number, size: number)
		local x, z = WorldDressingRules.PlazaPoint(degrees, radius)
		table.insert(things, { Name = name, Kind = "Circle", X = x, Z = z, Radius = size })
	end
	for i, id in { "BoardCrystals", "BoardRebirths", "BoardRescued" } do
		add(id, 157.5 + 45 * (i - 1), 58, 11) -- (16 wide, and room to stand and read it)
	end
	add("CodesKiosk", 292.5, 58, 10)
	add("DailyChest", 67.5, 50, 7)
	add("GroupChest", 112.5, 50, 7)
	add("SnowGarden", 337.5, 62, 14)
	local spawnAt = WorldDressingConfig.Seasonal.Christmas.SpawnAt
	table.insert(things, { Name = "Spawn", Kind = "Circle", X = spawnAt.X, Z = spawnAt.Z, Radius = 8 })
	table.insert(things, { Name = "ChristmasTree", Kind = "Circle", X = 0, Z = 0, Radius = 15 })
	table.insert(things, { Name = "CometCrater", Kind = "Circle", X = 0, Z = -34, Radius = 14 })
	local showcase = MapConfig.Showcase
	add("Showcase", showcase.Degrees, showcase.Radius, showcase.Plinth.Radius + 6)
	local fame = WorldDressingConfig.HallOfFame
	for i, statue in fame.Statues do -- (the dressing's own, so nothing else crowds them)
		add("HallOfFame" .. i, statue.Degrees, statue.Radius, fame.Footprint)
	end
	return things
end

function WorldDressingRules.KeepOuts()
	local list = plazaThings()
	for index = 1, MapConfig.PlotCount do
		local front = MapConfig.PlotPoint(index, 0, MapConfig.PlotSize / 2, 0)
		table.insert(list, { Name = "Path" .. index, Kind = "Path", X = front.X, Z = front.Z, From = MapConfig.PlazaRadius - 2,
			HalfWidth = WorldDressingRules.PathWidth / 2 + WorldDressingRules.PathMargin })
		table.insert(list, { Name = "Plot" .. index, Kind = "Plot", CFrame = MapConfig.PlotCFrame(index),
			Half = MapConfig.PlotSize / 2 + MapConfig.TapMargin })
	end
	return list
end

local function overlaps(keep, x: number, z: number, radius: number): boolean
	if keep.Kind == "Circle" then
		return (x - keep.X) ^ 2 + (z - keep.Z) ^ 2 < (radius + keep.Radius) ^ 2
	elseif keep.Kind == "Path" then
		-- a strip from the plaza's rim to the gate (X, Z)
		local length = math.sqrt(keep.X ^ 2 + keep.Z ^ 2)
		local ux, uz = keep.X / length, keep.Z / length
		local along = x * ux + z * uz
		local across = math.abs(-x * uz + z * ux)
		return along > keep.From - radius and along < length + radius and across < keep.HalfWidth + radius
	elseif keep.Kind == "Plot" then
		local p = keep.CFrame:PointToObjectSpace(Vector3.new(x, keep.CFrame.Position.Y, z))
		return math.abs(p.X) < keep.Half + radius and math.abs(p.Z) < keep.Half + radius
	else -- "Box": a plot-space rectangle
		return x + radius > keep.MinX and x - radius < keep.MaxX and z + radius > keep.MinZ and z - radius < keep.MaxZ
	end
end

function WorldDressingRules.Blocking(x: number, z: number, radius: number, ignore: { [string]: boolean }?): string?
	for _, keep in WorldDressingRules.KeepOuts() do
		if not (ignore and ignore[keep.Name]) and overlaps(keep, x, z, radius) then
			return keep.Name
		end
	end
	return nil
end

function WorldDressingRules.PlotKeepOuts()
	local list = {}
	local tap = MapConfig.TapSpot
	table.insert(list, { Name = "TapSpot", Kind = "Circle", X = tap.X, Z = tap.Z, Radius = WorldDressingRules.TapClear })
	local footpath = MapConfig.PlotGround.Footpath
	local pathHalf = footpath.Width / 2 + 2
	table.insert(list, { Name = "Footpath", Kind = "Box", MinX = -pathHalf, MaxX = pathHalf, MinZ = footpath.FromZ - 2, MaxZ = MapConfig.PlotSize / 2 + MapConfig.TapMargin })
	local gate = MapConfig.Border.FrontGap / 2
	table.insert(list, { Name = "Gate", Kind = "Box", MinX = -gate, MaxX = gate, MinZ = MapConfig.PlotSize / 2 - 6, MaxZ = MapConfig.PlotSize / 2 + MapConfig.TapMargin })
	local mound = MapConfig.Mound.Size / 2 + WorldDressingRules.RingClear
	table.insert(list, { Name = "Mound", Kind = "Box", MinX = -mound, MaxX = mound, MinZ = -mound, MaxZ = mound })
	for _, building in BuildingConfig.Buildings do
		local pad = building.Pad
		local half = pad.Size / 2 + WorldDressingRules.PadMargin
		table.insert(list, { Name = "Pad" .. building.Id, Kind = "Box", MinX = pad.X - half, MaxX = pad.X + half, MinZ = pad.Z - half, MaxZ = pad.Z + half })
	end
	return list
end

function WorldDressingRules.PlotBlocking(x: number, z: number, radius: number, ignore: { [string]: boolean }?): string?
	for _, keep in WorldDressingRules.PlotKeepOuts() do
		if not (ignore and ignore[keep.Name]) and overlaps(keep, x, z, radius) then
			return keep.Name
		end
	end
	return nil
end

function WorldDressingRules.ZoneBlocking(zone): string?
	for _, keep in WorldDressingRules.PlotKeepOuts() do
		local hit
		if keep.Kind == "Box" then
			hit = zone.MaxX > keep.MinX and zone.MinX < keep.MaxX and zone.MaxZ > keep.MinZ and zone.MinZ < keep.MaxZ
		else -- a circle: its nearest point in the rectangle
			local nx = math.clamp(keep.X, zone.MinX, zone.MaxX)
			local nz = math.clamp(keep.Z, zone.MinZ, zone.MaxZ)
			hit = (nx - keep.X) ^ 2 + (nz - keep.Z) ^ 2 < keep.Radius ^ 2
		end
		if hit then
			return keep.Name
		end
	end
	return nil
end

function WorldDressingRules.PadExtras(pad)
	local settings = WorldDressingConfig.Pads
	-- the pad's frame as PlotService places a station: on the pad, facing the ice (its back, +Z, away from it)
	local frame = CFrame.lookAt(Vector3.new(pad.X, 0, pad.Z), Vector3.new(0, 0, 0))
	local half = pad.Size / 2
	local wall = MapConfig.PlotSize / 2 - MapConfig.Border.Thickness / 2 - 1.5 -- (drifts stay this far in)
	local drift, lantern = settings.Drift, settings.Lantern
	local list = {}
	for _, side in { -1, 1 } do
		local p = (frame * CFrame.new(side * half * 0.55, 0, half + drift.Out + drift.Size.Z / 2)).Position
		local at = CFrame.new(math.clamp(p.X, -wall, wall), 0, math.clamp(p.Z, -wall, wall)) * frame.Rotation * CFrame.Angles(0, math.rad(side * 12), 0)
		table.insert(list, { Kind = "Drift", CFrame = at, Radius = math.max(drift.Size.X, drift.Size.Z) / 2 })
		table.insert(list, { Kind = "Lantern", CFrame = frame * CFrame.new(side * (half + lantern.Out), 0, 0), Radius = 0.6 })
	end
	return list
end

-- The building whose empty pad shows the ghost on your plot: the next to buy, the first in BuildingConfig's order (the
-- cheapest) not built yet; nil once all eight stand. (One ghost: every empty pad's ghost cost 57k triangles and 79 draw
-- calls at the tapping spot, each ghost's meshes their own draw calls.)
function WorldDressingRules.GhostBuilding(isBuilt: (string) -> boolean): string?
	for _, building in BuildingConfig.Buildings do
		if not isBuilt(building.Id) then
			return building.Id
		end
	end
	return nil
end

function WorldDressingRules.WanderCount(plots: number): number
	local settings = WorldDressingConfig.PlotPets
	if plots <= 0 then
		return settings.PerPlot
	end
	return math.clamp(math.floor(settings.MaxPerServer / plots), 0, settings.PerPlot)
end

function WorldDressingRules.WanderPets(pets, equipped, count: number)
	local following = {}
	for _, uid in equipped or {} do
		following[uid] = true
	end
	local list = {}
	for _, pet in PetRules.Sorted(pets or {}) do
		if #list >= count then
			break
		end
		if type(pet) == "table" and type(pet.CreatureId) == "string" and not following[pet.Uid] then
			table.insert(list, { CreatureId = pet.CreatureId, Golden = if pet.Golden then true else nil, Variant = pet.Variant })
		end
	end
	return list
end

function WorldDressingRules.StatuePet(pets): string?
	local list = {}
	for _, pet in (if type(pets) == "table" then pets else {}) do
		if type(pet) == "table" and type(pet.CreatureId) == "string" and type(pet.Uid) == "string" then
			table.insert(list, pet)
		end
	end
	local best = PetRules.Sorted(list)[1]
	return if best then best.CreatureId else nil
end

function WorldDressingRules.TopEntry(entries)
	local best = nil
	for _, entry in entries do
		if entry.Value > 0 and (best == nil or entry.Value > best.Value or (entry.Value == best.Value and entry.Joined < best.Joined)) then
			best = entry
		end
	end
	return best
end

return WorldDressingRules
