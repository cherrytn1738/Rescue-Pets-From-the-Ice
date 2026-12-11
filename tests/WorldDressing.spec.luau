-- WorldDressing spec: the world's dressing (WorldDressingConfig) stays out of everyone's way (WorldDressingRules' keep-
-- outs: the paths, the gates, the plots, the plaza's boards, kiosk, chests, snow garden, spawn, tree, crater and
-- showcase; inside a plot the tapping spot, the footpath, the gate, the ice's mound and ring and every build pad), the
-- wandering pets' choices, the Hall of Fame's pick and the seasonal set's switch (WorldDressingService).
-- Run: python tools/run_specs.py WorldDressing
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end

	-- modules load on first use, each against the others (require(ReplicatedStorage.X) -> modules.X)
	local modules
	local function loadPure(name)
		local chunk = assert(loadstring(assert(sources[name], name), name))
		setfenv(chunk, setmetatable({
			game = { GetService = function()
				return modules
			end },
			script = { Parent = modules },
			require = function(module)
				return module
			end,
		}, { __index = getfenv(1) }))
		local result = chunk()
		rawset(modules, name, result)
		return result
	end
	modules = setmetatable({}, { __index = function(_, name)
		if sources[name] then
			return loadPure(name)
		end
		return nil
	end })
	local Config, Rules, MapConfig, BuildingConfig = modules.WorldDressingConfig, modules.WorldDressingRules, modules.MapConfig, modules.BuildingConfig

	local function clear(name, x, z, radius, ignore)
		local blocking = Rules.Blocking(x, z, radius, ignore)
		check(blocking == nil, `{name} stands in the way of {blocking}`)
	end

	-- the keep-outs themselves
	local keeps = {}
	for _, keep in Rules.KeepOuts() do
		keeps[keep.Name] = keep
	end
	for _, name in { "BoardCrystals", "BoardRebirths", "BoardRescued", "CodesKiosk", "DailyChest", "GroupChest", "SnowGarden", "Spawn", "ChristmasTree", "CometCrater", "Showcase", "HallOfFame1" } do
		check(keeps[name] ~= nil, `the keep-outs include {name}`)
	end
	for index = 1, MapConfig.PlotCount do
		check(keeps["Path" .. index] and keeps["Plot" .. index], `the keep-outs include plot {index} and its path`)
	end
	-- a path's keep-out covers its middle line and its edges, but not well beside it
	local px, pz = Rules.PlazaPoint(90, 100)
	check(Rules.Blocking(px, pz, 0.5) == "Path3", "the middle of plot 3's path is kept clear")
	local ex, ez = Rules.PlazaPoint(90 + math.deg(math.atan2(8, 100)), 100)
	check(Rules.Blocking(ex, ez, 0.5) == "Path3", "...and two studs beyond its edge (its margin)")
	local fx, fz = Rules.PlazaPoint(67.5, 100)
	check(Rules.Blocking(fx, fz, 2) == nil, "...but not halfway to the next path")
	check(Rules.Blocking(0, 0, 1) == "ChristmasTree", "the plaza's middle is the tree's")

	-- 2. the Hall of Fame's statues
	for i, statue in Config.HallOfFame.Statues do
		local x, z = Rules.PlazaPoint(statue.Degrees, statue.Radius)
		clear("Hall of Fame statue " .. i, x, z, Config.HallOfFame.Footprint, { ["HallOfFame" .. i] = true })
	end
	check(#Config.HallOfFame.Statues == #modules.GameConfig.Leaderboards.Boards, "one statue per leaderboard")

	-- 8. the scenes, 9. the pond
	local kinds = {}
	for _, scene in Config.Scenes do
		local x, z = Rules.PlazaPoint(scene.Degrees, scene.Radius)
		clear("the scene " .. scene.Kind, x, z, scene.Footprint)
		kinds[scene.Kind] = true
	end
	for _, kind in { "PickaxeRock", "WoodCamp", "SupplyCrates", "PineGrove", "SnowmanSled", "CrystalRocks" } do
		check(kinds[kind], `the scenes include {kind}`)
	end
	local pondX, pondZ = Rules.PlazaPoint(Config.Pond.Degrees, Config.Pond.Radius)
	clear("the pond", pondX, pondZ, Config.Pond.Footprint)
	check(Config.Pond.Size + 2 < Config.Pond.Footprint, "the pond's footprint covers its rim")
	check(math.sqrt(pondX ^ 2 + pondZ ^ 2) + Config.Pond.Footprint < MapConfig.PlazaRadius, "the pond is in the plaza")
	check(Config.Pond.Size >= 10 and Config.Pond.Radius <= 29, "the pond is big and near the plaza's middle")
	-- the pond's scene: on its rim (not on the ice), in the plaza, clear of everything and of each other
	local cx, cz = Rules.PondPoint(0, 0)
	check(math.abs(cx - pondX) < 1e-6 and math.abs(cz - pondZ) < 1e-6, "PondPoint(0, 0) is the pond's centre")
	local fx2, fz2 = Rules.PondPoint(0, -1)
	check(math.abs(math.sqrt(fx2 ^ 2 + fz2 ^ 2) - (Config.Pond.Radius - 1)) < 1e-6, "the pond's -Z is toward the plaza's middle")
	local sideKinds, placed = {}, {}
	for i, piece in Config.Pond.Side do
		local x, z = Rules.PondPoint(piece.X, piece.Z)
		clear(`the pond's {piece.Kind} {i}`, x, z, piece.Footprint)
		local fromPond = math.sqrt((x - pondX) ^ 2 + (z - pondZ) ^ 2)
		check(fromPond >= Config.Pond.Footprint + piece.Footprint and fromPond <= Config.Pond.Footprint + piece.Footprint + 4,
			`the pond's {piece.Kind} {i} stands on its rim, beside it`)
		check(math.sqrt(x ^ 2 + z ^ 2) + piece.Footprint < MapConfig.PlazaRadius, `the pond's {piece.Kind} {i} is in the plaza`)
		for _, other in placed do
			check(math.sqrt((x - other.X) ^ 2 + (z - other.Z) ^ 2) >= piece.Footprint + other.Footprint,
				`the pond's {piece.Kind} {i} is clear of its {other.Kind}`)
		end
		table.insert(placed, { X = x, Z = z, Kind = piece.Kind, Footprint = piece.Footprint })
		sideKinds[piece.Kind] = (sideKinds[piece.Kind] or 0) + 1
	end
	check(sideKinds.CocoaStand == 1 and sideKinds.Bench == 2 and sideKinds.Snowman == 1, "the pond's scene: the cocoa stand, two benches, a snowman")

	-- 7. the ground's rocks and ice patches
	for i, rock in Config.Ground.Rocks do
		local x, z = Rules.PlazaPoint(rock.Degrees, rock.Radius)
		clear("rock " .. i, x, z, rock.Size)
	end
	for i, patch in Config.Ground.IcePatches do
		local x, z = Rules.PlazaPoint(patch.Degrees, patch.Radius)
		clear("ice patch " .. i, x, z, patch.Size)
	end
	-- the packed-snow paths: inside the path, lying on it, and their footprints in the trodden middle
	check(Config.Ground.Boardwalk == nil, "no plank boardwalk on the paths")
	local packed = Config.Ground.PackedPath
	local trodden = packed.Layers[#packed.Layers]
	for _, layer in packed.Layers do
		check(layer.Width + layer.Wander * 1.5 <= Rules.PathWidth, `{layer.Name} stays inside the path`)
		check(layer.Lift > 0.4 and layer.Lift < 0.6, `{layer.Name} lies over the path and under the plaza's snow`)
	end
	for i, stretch in packed.Prints.Along do
		check(stretch.Path >= 1 and stretch.Path <= MapConfig.PlotCount, `path footprints {i} are on a path`)
		check(stretch.From >= 0 and stretch.From < stretch.To and stretch.To <= 1, `path footprints {i} have a stretch`)
		check(math.abs(stretch.Off) + 0.35 + Config.Ground.Footprints.Diameter / 2 <= (trodden.Width - trodden.Wander) / 2,
			`path footprints {i} are in the trodden middle`)
	end
	for i, drift in Config.Ground.WallDrifts do
		local blocking = Rules.PlotBlocking(drift.X, drift.Z, math.max(drift.Size.X, drift.Size.Z) / 2)
		check(blocking == nil, `wall drift {i} is in the way of {blocking}`)
		check(math.abs(drift.X) <= MapConfig.PlotSize / 2 + 4 and math.abs(drift.Z) <= MapConfig.PlotSize / 2 + 4, `wall drift {i} is by the walls`)
	end

	-- 5. the bunnies' burrows (and the ground they wander) and the seal's floe
	for i, burrow in Config.Wildlife.Bunnies.Burrows do
		local x, z = Rules.PlazaPoint(burrow.Degrees, burrow.Radius)
		clear("burrow " .. i, x, z, Config.Wildlife.Bunnies.Home + 1)
	end
	local sealX, sealZ = Rules.PlazaPoint(Config.Wildlife.Seal.Degrees, Config.Wildlife.Seal.Radius)
	clear("the seal's floe", sealX, sealZ, Config.Wildlife.Seal.Floe)

	-- the seasonal set's Christmas props (the pile under the tree and the pines behind the chests on purpose: those are
	-- left out), in clusters: no candy cane or present stands alone
	local christmas = Config.Seasonal.Christmas
	check(christmas.CaneRadius == nil and christmas.CaneDegrees == nil, "no candy canes at the paths' entrances")
	local beside = { ChristmasTree = true, DailyChest = true, GroupChest = true }
	local spots = {}
	for i, prop in christmas.Props do
		local x, z = Rules.PlazaPoint(prop.Degrees, prop.Radius)
		clear(`Christmas prop {i} ({prop.Model})`, x, z, 2 * (prop.Scale or 1), beside)
		check(prop.Scale == nil or (prop.Scale > 0.4 and prop.Scale <= 1), `Christmas prop {i} keeps a sensible size`)
		table.insert(spots, { X = x, Z = z })
	end
	for i, prop in christmas.Props do
		local neighbours = 0
		for j, other in spots do
			if j ~= i and (spots[i].X - other.X) ^ 2 + (spots[i].Z - other.Z) ^ 2 < 10 ^ 2 then
				neighbours += 1
			end
		end
		local nearTree = spots[i].X ^ 2 + spots[i].Z ^ 2 < 22 ^ 2
		check(neighbours >= 1 or nearTree, `Christmas prop {i} ({prop.Model}) is in a cluster`)
	end
	check(Config.Seasonal.Event == "Christmas" and type(Config.Seasonal.On) == "boolean", "the seasonal set has its event and its switch")

	-- 1. the wandering pets' zones, and 4. the built pads' drifts and lanterns, inside every plot
	for i, zone in Config.PlotPets.Zones do
		local blocking = Rules.ZoneBlocking(zone)
		check(blocking == nil, `wander zone {i} overlaps {blocking}`)
		check(zone.MinX < zone.MaxX and zone.MinZ < zone.MaxZ, `wander zone {i} has a size`)
		local wall = MapConfig.PlotSize / 2 - 2
		check(math.max(math.abs(zone.MinX), math.abs(zone.MaxX), math.abs(zone.MinZ), math.abs(zone.MaxZ)) <= wall, `wander zone {i} is inside the walls`)
	end
	check(Rules.ZoneBlocking({ MinX = -2, MaxX = 2, MinZ = 22, MaxZ = 26 }) ~= nil, "a zone on the tapping spot is caught")
	for _, building in BuildingConfig.Buildings do
		local extras = Rules.PadExtras(building.Pad)
		check(#extras == 4, `{building.Id}'s pad gets two drifts and two lanterns`)
		for _, extra in extras do
			local p = extra.CFrame.Position
			local blocking = Rules.PlotBlocking(p.X, p.Z, extra.Radius, { ["Pad" .. building.Id] = true })
			check(blocking == nil, `{building.Id}'s {extra.Kind} is in the way of {blocking}`)
			local wall = MapConfig.PlotSize / 2 - MapConfig.Border.Thickness / 2
			check(math.abs(p.X) + extra.Radius * 0.5 < wall + 0.01 and math.abs(p.Z) + extra.Radius * 0.5 < wall + 0.01, `{building.Id}'s {extra.Kind} is inside the walls`)
		end
	end

	-- the ghost: the next building only
	check(Rules.GhostBuilding(function() return false end) == BuildingConfig.Buildings[1].Id, "a new plot's ghost is the first building")
	check(Rules.GhostBuilding(function(id) return id == BuildingConfig.Buildings[1].Id or id == BuildingConfig.Buildings[3].Id end) == BuildingConfig.Buildings[2].Id,
		"the ghost is the first building not built")
	check(Rules.GhostBuilding(function() return true end) == nil, "no ghost once every building stands")

	-- 3, 10: the far things are far (beyond the plots and their hills' foot)
	local beyond = MapConfig.RingRadius + MapConfig.PlotSize / 2 + 80
	check(Config.Horizon.Radius - 70 > beyond, "the horizon's glacier is beyond the plots (its mesh is 115 deep)")
	-- every mesh has an id and a height, and every mesh part name the builder makes has a style
	for name, entry in Config.Meshes do
		check(type(entry.Id) == "number" and entry.Id > 0 and type(entry.Height) == "number" and entry.Height > 0, `the mesh model {name} has an id and a height`)
	end
	for _, part in { "GlacierTeaserBody", "GlacierTeaserShell", "GlacierTeaserCreature", "GlacierTeaserEyeGlow", "IceCliffsIce", "FrozenWaterfallRock", "FrozenWaterfallIce" } do
		check(Config.MeshStyles[part] ~= nil, `the mesh {part} has a style`)
	end
	local skyline = Config.Skyline
	check(skyline.IglooVillage.Radius - skyline.IglooVillage.Spread - 12 > beyond, "the igloo village is beyond the plots")
	check(skyline.IceCliffs.Radius - 40 > beyond and skyline.Waterfall.Radius - 40 > beyond, "the cliffs and the waterfall are beyond the plots")
	check(skyline.Observatory.Radius - skyline.Observatory.Search > beyond, "the observatory is beyond the plots")

	-- how many pets wander per plot
	check(Rules.WanderCount(0) == 5 and Rules.WanderCount(1) == 5 and Rules.WanderCount(4) == 5, "up to 5 per plot while the server is quiet")
	check(Rules.WanderCount(5) == 4 and Rules.WanderCount(8) == 3, "fewer each with more plots (24 in the server at most)")
	for plots = 1, 12 do
		check(Rules.WanderCount(plots) * plots <= Config.PlotPets.MaxPerServer, `never more than {Config.PlotPets.MaxPerServer} in the server ({plots} plots)`)
	end

	-- which pets wander: the best that aren't following their owner
	local pets = {
		{ Uid = "a", CreatureId = "SnowBunny" },
		{ Uid = "b", CreatureId = "SpiritWhale", Variant = "Crystal" },
		{ Uid = "c", CreatureId = "FrostDragonHatchling" },
		{ Uid = "d", CreatureId = "PenguinChick", Golden = true },
		{ Uid = "e", CreatureId = "FrostMouse" },
	}
	local wander = Rules.WanderPets(pets, { "c" }, 3)
	check(#wander == 3, "at most the count")
	check(wander[1].CreatureId == "SpiritWhale" and wander[1].Variant == "Crystal", "the strongest first, with its variant")
	for _, pet in wander do
		check(pet.CreatureId ~= "FrostDragonHatchling", "an equipped pet follows its owner instead")
		check(pet.Uid == nil, "only the look is published (no uids)")
	end
	local golden = Rules.WanderPets(pets, {}, 5)
	local foundGolden = false
	for _, pet in golden do
		if pet.CreatureId == "PenguinChick" then
			foundGolden = pet.Golden == true
		end
	end
	check(#golden == 5 and foundGolden, "every pet when there's room, Golden kept")
	check(#Rules.WanderPets({}, {}, 5) == 0 and #Rules.WanderPets(nil, nil, 5) == 0, "no pets: nobody wanders")
	check(#Rules.WanderPets(pets, {}, 0) == 0, "a count of 0: nobody")

	-- the Hall of Fame's pick
	-- the statue: their best pet (PetRules' order)
	check(Rules.StatuePet({}) == nil and Rules.StatuePet(nil) == nil, "no pets: no pet statue")
	check(Rules.StatuePet({ { Uid = "a", CreatureId = "SnowBunny" }, { Uid = "b", CreatureId = "SpiritWhale" }, { Uid = "c", CreatureId = "SnowBunny" } }) == "SpiritWhale",
		"the statue is their strongest pet (the Glacier Titan over a Snow Bunny)")
	check(Rules.StatuePet({ { Uid = "a", CreatureId = "SnowBunny" }, "junk", { CreatureId = 5 } }) == "SnowBunny", "unreadable pets are skipped")
	check(Rules.TopEntry({}) == nil, "nobody: no statue")
	check(Rules.TopEntry({ { UserId = 1, Value = 0, Joined = 1 } }) == nil, "nobody above 0: no statue")
	local top = Rules.TopEntry({ { UserId = 1, Value = 10, Joined = 5 }, { UserId = 2, Value = 30, Joined = 9 }, { UserId = 3, Value = 30, Joined = 2 } })
	check(top and top.UserId == 3, "the most, ties to whoever joined first")

	-- the seasonal set's switch (WorldDressingService with a fake EventService and Workspace)
	local eventOn = true
	local attributes = {}
	local fakeEvents = {
		IsOn = function(id)
			return id == "Christmas" and eventOn
		end,
		OnChanged = function() end,
	}
	local chunk = assert(loadstring(sources.WorldDressingService, "WorldDressingService"))
	setfenv(chunk, setmetatable({
		game = { GetService = function(_, service)
			if service == "Workspace" then
				return { SetAttribute = function(_, key, value)
					attributes[key] = value
				end }
			end
			return modules
		end },
		script = { Parent = { EventService = fakeEvents } },
		require = function(module)
			return module
		end,
		task = { spawn = function(callback, ...)
			callback(...)
		end },
	}, { __index = getfenv(1) }))
	local Service = chunk()
	local heard = {}
	Service.OnSeasonalChanged(function(shown)
		table.insert(heard, shown)
	end)
	check(Service.SeasonalShown() == (Config.Seasonal.On == true), "the set follows the config while the event is on")
	Service.SetSeasonal(false)
	check(Service.SeasonalShown() == false and attributes.SeasonalSet == false, "switched off: nothing seasonal, published")
	check(heard[#heard] == false, "...and the props are told")
	Service.SetSeasonal(true)
	check(Service.SeasonalShown() == true and attributes.SeasonalSet == true and heard[#heard] == true, "switched on again: back")
	local count = #heard
	Service.SetSeasonal(true)
	check(#heard == count, "no change: nobody told twice")
	eventOn = false
	check(Service.SeasonalShown() == false, "the event off: the set goes too, whatever the switch")
	Service.SetSeasonal(nil)
	check(attributes.SeasonalSet == false, "back to the config with the event off: still off")

	return passed
end
