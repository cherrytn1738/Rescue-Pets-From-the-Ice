-- World spec (Milestone 4): rebirths (RebirthService.Apply), the tutorial steps
-- (TutorialService.Advance), the daily chest (RewardService), leaderboard encoding (LeaderboardRules),
-- and the map and rush settings. Server modules load against fakes. Run: python tools/run_specs.py World
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end

	local modules = {}
	local function loadPure(name)
		local chunk = assert(loadstring(sources[name], name))
		setfenv(chunk, setmetatable({
			game = { GetService = function()
				return modules
			end },
			script = { Parent = modules },
			require = function(module)
				return module
			end,
		}, { __index = getfenv(1) }))
		modules[name] = chunk()
		return modules[name]
	end
	for _, name in { "BuildingConfig", "CreatureConfig", "LayerConfig", "RebirthConfig", "UpgradeConfig", "GameConfig", "NumberFormat", "VariantConfig", "VariantRules", "EconomyRules", "MapConfig", "LeaderboardRules", "AnalyticsConfig" } do
		loadPure(name)
	end
	local RebirthConfig, LayerConfig, GameConfig, MapConfig = modules.RebirthConfig, modules.LayerConfig, modules.GameConfig, modules.MapConfig

	local recorded = {}
	local function recorder(name)
		return function(...)
			table.insert(recorded, { name = name, args = { ... } })
		end
	end
	local function loadServer(name, server)
		local chunk = assert(loadstring(sources[name], name))
		setfenv(chunk, setmetatable({
			game = { GetService = function(_, service)
				if service == "ReplicatedStorage" then
					return modules
				end
				return { PlayerRemoving = { Connect = function() end } }
			end },
			script = { Parent = server },
			require = function(module)
				return module
			end,
		}, { __index = getfenv(1) }))
		return chunk()
	end

	local function save(overrides)
		local data = {
			Crystals = 1234, CrystalsThisRun = 8_000_000, CrystalsAllTime = 9e9, BlockLevel = 200, -- (deep enough for any rebirth)
			CurrentBlock = { CreatureId = "SnowBunny", HpLeft = 5 }, Buildings = { IcePickPost = 40 }, Upgrades = { "IcePick2" },
			Pets = { { Uid = "a", CreatureId = "SnowBunny", Golden = false } }, Equipped = { "a" }, BookSeen = { SnowBunny = 3 },
			BookGolden = {}, FrostCores = 1, Rebirths = 0, MaxLayerOpened = 5, CreaturesRescued = 3, TutorialStep = 1,
		}
		for key, value in overrides or {} do
			data[key] = value
		end
		return data
	end

	-- Rebirths ----------------------------------------------------------------------------------------
	local Rebirth = loadServer("RebirthService", {
		Analytics = {}, IceBlockService = {}, PetService = {}, PlayerData = {}, PlotService = {},
	})
	local first = RebirthConfig.RequiredLevelFor(0)
	local data = save({ BlockLevel = first - 1 })
	local cores, reason = Rebirth.Apply(data)
	check(cores == nil and reason == `Reach level {first} (Blue Ice) to rebirth.`, "the first rebirth needs level 19 (Blue Ice)")
	check(data.Crystals == 1234 and data.Buildings.IcePickPost == 40, "...and a refused rebirth changes nothing")
	local second = RebirthConfig.RequiredLevelFor(1)
	data = save({ Rebirths = 1, BlockLevel = second - 1 })
	cores, reason = Rebirth.Apply(data)
	check(cores == nil and reason == `Reach level {second} (Crystal Ice) to rebirth.` and data.Rebirths == 1, "the second needs level 32 (Crystal Ice)")
	data = save({ Rebirths = 1, BlockLevel = second })
	check(Rebirth.Apply(data) ~= nil and data.Rebirths == 2, "...and goes at level 32")
	data = save({ Rebirths = 3, BlockLevel = RebirthConfig.RequiredLevelFor(3) - 1, MaxLayerOpened = 6 })
	cores, reason = Rebirth.Apply(data)
	check(cores == nil and reason == `Reach level {RebirthConfig.RequiredLevelFor(3)} (Frozen Core) to rebirth.`, "the fourth needs level 59, in the Frozen Core")
	data = save()
	cores = Rebirth.Apply(data)
	check(cores == RebirthConfig.CoresPerRebirth + 2, "8M crystals this run earn 6 + floor(cube root(8)) = 8 Frost Cores")
	check(data.Crystals == 0 and data.CrystalsThisRun == 0 and data.BlockLevel == 1 and data.CurrentBlock == nil, "crystals, this run's total, the level and the block reset")
	check(next(data.Buildings) == nil and #data.Upgrades == 0, "buildings and upgrades reset")
	check(#data.Pets == 1 and data.Equipped[1] == "a" and data.BookSeen.SnowBunny == 3 and data.CrystalsAllTime == 9e9, "pets, the book and the all-time total are kept")
	check(data.FrostCores == 1 + RebirthConfig.CoresPerRebirth + 2 and data.Rebirths == 1, "Frost Cores add up; the rebirth counts")
	data = save({ CurrentBlock = { CreatureId = "AuroraFox", HpLeft = 5e9, Mythic = true } })
	Rebirth.Apply(data)
	check(data.CurrentBlock and data.CurrentBlock.CreatureId == "AuroraFox" and data.CurrentBlock.Mythic == true
		and data.CurrentBlock.HpLeft == LayerConfig.BlockHp(1) * RebirthConfig.HeadStartShare(1) and data.BlockLevel == 1,
		"a Mythic Block bought with Robux and still on the mound stays through a rebirth: the same creature, at level 1's head-start HP")
	data = save({ CurrentBlock = { CreatureId = "AuroraFox", HpLeft = 5e9 } })
	Rebirth.Apply(data)
	check(data.CurrentBlock == nil, "...an ordinary block is rolled again")
	data = save({ Rebirths = 2, CrystalsThisRun = 0 })
	check(Rebirth.Apply(data) == RebirthConfig.CoresPerRebirth and data.Rebirths == 3, "a rebirth with no crystals this run still gives the 6 flat Frost Cores")
	check(data.MaxLayerOpened == 6, "rebirth 3 (Glacier Diver) opens Layer 6, Frozen Core")
	data = save({ Rebirths = 9, MaxLayerOpened = 6 })
	Rebirth.Apply(data)
	check(data.MaxLayerOpened == 6, "rebirth 10's Layer 7 isn't in the game yet, so 6 stays the deepest")
	-- Ranks 4, 5, 7, 8 and 9: a free Mythic Block, waiting with any bought ones (the next block rolls it)
	data = save({ Rebirths = 3 })
	local _, freeBlocks = Rebirth.Apply(data)
	check(data.Rebirths == 4 and data.MythicBlocks == 1 and freeBlocks == 1, "rebirth 4 (Crystal Carver) gives a free Mythic Block")
	data = save({ Rebirths = 4, MythicBlocks = 2 })
	Rebirth.Apply(data)
	check(data.MythicBlocks == 3, "...it joins bought ones still waiting")
	for _, case in { { 0, 0 }, { 1, 0 }, { 2, 0 }, { 5, 0 }, { 6, 1 }, { 7, 1 }, { 8, 1 }, { 9, 0 }, { 12, 0 } } do
		data = save({ Rebirths = case[1], MythicBlocks = 0 })
		local _, given = Rebirth.Apply(data)
		check(data.MythicBlocks == case[2] and given == case[2], `rebirth {case[1] + 1} gives {case[2]} Mythic Blocks`)
	end
	data = save({ Rebirths = 3, CurrentBlock = { CreatureId = "AuroraFox", HpLeft = 5e9, Mythic = true } })
	Rebirth.Apply(data)
	check(data.CurrentBlock and data.CurrentBlock.Mythic and data.MythicBlocks == 1,
		"a bought Mythic Block on the mound stays; the rank's free one waits for the block after it")
	-- Exactly ResetOnRebirth is reset, to a new player's values; everything else is kept as it was (only
	-- FrostCores, Rebirths and MaxLayerOpened may grow).
	local NEW_PLAYER = { Crystals = 0, CrystalsThisRun = 0, BlockLevel = 1, CurrentBlock = "none", Buildings = "empty", Upgrades = "empty" }
	local full = save({
		BookNew = { "SnowBunny", "Golden:SnowBunny" }, Codes = { "THAWED" },
		Settings = { Music = 0.2, Sounds = 0.4, ReducedEffects = true, AutoEquip = false, DayNight = false },
		WelcomeBack = { Amount = 5000, At = 100, Prompted = 120 }, -- (a Welcome Back x2 purchase on its way)
		Receipts = { { Id = "r1", Product = "ShatterNow", At = 5 } }, GiftedPasses = { VIP = true }, MythicBlocks = 2,
		Daily = { Day = 4, LastClaim = 20400, Weeks = 1 }, ExclusiveTools = { FrostfangTwinblade = true }, EquippedExclusive = "FrostfangTwinblade",
		TutorialStep = 6, Funnels = { Onboarding = 3, Waiting = {} }, BookGolden = { SnowBunny = true },
	})
	local before = game:GetService("HttpService"):JSONEncode(full)
	Rebirth.Apply(full)
	local reset = {}
	for _, field in RebirthConfig.ResetOnRebirth do
		reset[field] = true
		local value, expected = full[field], NEW_PLAYER[field]
		check(expected ~= nil, `{field} has a known new-player value`)
		if expected == "none" then
			check(value == nil, `{field} is reset to none`)
		elseif expected == "empty" then
			check(type(value) == "table" and next(value) == nil, `{field} is reset to empty`)
		else
			check(value == expected, `{field} is reset to {expected}`)
		end
	end
	local GROWS = { FrostCores = true, Rebirths = true, MaxLayerOpened = true }
	local function same(a, b)
		if type(a) ~= "table" or type(b) ~= "table" then
			return a == b
		end
		for key, value in a do
			if not same(value, b[key]) then
				return false
			end
		end
		for key in b do
			if a[key] == nil then
				return false
			end
		end
		return true
	end
	for field, value in game:GetService("HttpService"):JSONDecode(before) do
		if not reset[field] then
			if GROWS[field] then
				check(full[field] >= value, `{field} is kept (it may grow)`)
			else
				check(same(full[field], value), `{field} is kept unchanged by a rebirth`)
			end
		end
	end

	-- The tutorial ------------------------------------------------------------------------------------
	local events = {}
	modules.GameEvent = { FireClient = function(_, _, kind, payload)
		table.insert(events, { kind = kind, payload = payload })
	end }
	modules.WaitForChild = function(self, name)
		return self[name]
	end
	local onboarded = {}
	local hook = function() end
	local Tutorial = loadServer("TutorialService", {
		Analytics = { Onboarding = function(_, key)
			table.insert(onboarded, key)
		end },
		Economy = { OnTick = hook }, IceBlockService = { OnRescue = hook }, PetService = { OnEquipChanged = hook },
		ShopService = { OnBought = hook }, TapService = { OnTaps = hook },
		PlayerData = { MarkImportant = hook, Publish = hook, OnLoaded = hook },
	})
	Tutorial.Start()
	local player = { Name = "New", UserId = 9 }
	local function advance(d)
		return Tutorial.Advance(player, d)
	end
	local t = save({ Crystals = 10, Buildings = {}, CreaturesRescued = 0, Equipped = {}, TutorialStep = 1 })
	check(not advance(t) and t.TutorialStep == 1, "step 1 (tap the ice) until 15 crystals")
	t.Crystals = 15
	check(advance(t) and t.TutorialStep == 2, "15 crystals: step 2, build an Ice Pick Post")
	t.Buildings.IcePickPost = 1
	advance(t)
	check(t.TutorialStep == 3, "the first building: step 3, free the first creature")
	t.CreaturesRescued = 1
	advance(t)
	check(t.TutorialStep == 4, "the first rescue: step 4, equip your new pet")
	t.Equipped = { "a" }
	t.Upgrades = {}
	advance(t)
	check(t.TutorialStep == 5, "a pet equipped: step 5, buy a better tool")
	check(table.find(onboarded, "TutorialDone") == nil, "...the tutorial isn't done yet")
	t.Upgrades = { "Tool2" }
	advance(t)
	check(t.TutorialStep == 6, "the Stone Hammer bought: the tutorial is done")
	check(table.find(onboarded, "TutorialDone") ~= nil, "...the funnel logs Tutorial done")
	local shown = events[#events]
	check(shown and shown.kind == "TutorialDone" and shown.payload.Code == "THAWED", "...and the tutorial code is shown")
	local veteran = save({ TutorialStep = 1, Crystals = 0, CreaturesRescued = 5, Equipped = { "a" }, Upgrades = { "Tool2", "Tool3" } })
	advance(veteran)
	check(veteran.TutorialStep == 6, "a player who has already done it all goes straight to the end")
	local reborn = save({ TutorialStep = 5, Crystals = 0, CreaturesRescued = 50, Equipped = { "a" }, Upgrades = {}, Rebirths = 1 })
	advance(reborn)
	check(reborn.TutorialStep == 6, "...and so does one who has rebirthed (tools reset, but they know UPGRADES)")
	local onlyBuilding = save({ TutorialStep = 5, Crystals = 1e6, CreaturesRescued = 5, Equipped = { "a" }, Upgrades = { "IcePickPostUpgrade1" } })
	advance(onlyBuilding)
	check(onlyBuilding.TutorialStep == 5, "another upgrade doesn't finish the tool step: it waits for a better tool")

	-- (the daily chest opens the 7-day calendar now: tests/Daily.spec.luau)

	-- Leaderboards ----------------------------------------------------------------------------------
	local L = modules.LeaderboardRules
	check(L.Encode(1e6, true) == 6000 and L.Encode(1e300, true) == 300000, "crystals are stored as floor(log10 x 1000)")
	check(math.abs(L.Decode(6000, true) - 1e6) < 1, "...and shown back")
	check(L.Encode(0.5, true) == 0 and L.Encode(0 / 0) == 0, "nothing below 1 is stored")
	check(L.Encode(37) == 37, "counts are stored as they are")
	check(L.StoreName("Crystals", true) ~= L.StoreName("Crystals", false), "Studio has its own boards")

	-- Map and rush settings ---------------------------------------------------------------------------
	check(MapConfig.PlotCount == 8, "eight plots per server")
	-- The name sign arches over the open front: a viewer's line of sight (eye 6 studs up) to the top of the
	-- tallest ice passes under its beam from anywhere on the path, highest at the arch for the farthest viewer
	-- (the plaza's centre). Its posts stand outside the opening.
	local arch = MapConfig.Arch
	local half = MapConfig.PlotSize / 2
	local iceTop = MapConfig.Mound.Height + LayerConfig.Block.HeightAtLevel50
	local far = MapConfig.RingRadius - half
	check(6 + (iceTop - 6) * far / (far + half) < arch.ClearHeight, "the tallest ice is in full view under the arch from the plaza and the path")
	check(arch.PostSize > 0 and arch.BeamHeight > 0 and MapConfig.Border.FrontGap / 2 + arch.PostSize <= MapConfig.PlotSize / 2, "the arch's posts stand on the front wall, outside the opening")
	for index = 1, MapConfig.PlotCount do
		local cf = MapConfig.PlotCFrame(index)
		local front = (cf * CFrame.new(0, 0, 1)).Position - cf.Position
		check(front:Dot(-cf.Position.Unit) > 0.99, `plot {index}'s open front (+Z) faces the plaza`)
		for other = index + 1, MapConfig.PlotCount do
			local gap = (MapConfig.PlotCFrame(other).Position - cf.Position).Magnitude
			check(gap > MapConfig.PlotSize * 1.05, `plots {index} and {other} don't overlap`)
		end
	end
	-- The owner's name boards stand on the front walls beside the gate's pillars (the visible pillars are twice the
	-- collision post's width), under the beam and above the wall, inside the plot.
	local board = arch.Board
	check(board.CentreX - board.Width / 2 > MapConfig.Border.FrontGap / 2 + 2 * arch.PostSize, "the name boards stand clear of the gate's pillars")
	check(board.CentreX + board.Width / 2 < half, "the name boards stay on the front walls")
	check(board.Bottom > MapConfig.Border.Height and board.Bottom + board.Height < arch.ClearHeight, "the name boards stand on the wall, low beside the gate")
	for _, name in { "PlotArch", "PlotStage", "PlotWallLong", "PlotWallShort" } do
		local id = MapConfig.PlotModels[name]
		check(type(id) == "number" and id > 0 and id % 1 == 0, name .. " has an asset id")
	end
	-- The ground inside a plot (drifts, ice patches: build_world.luau shapes them into the terrain) stays inside the
	-- plot and clear of every pad, the mound with the ice, and the footpath to the open front.
	local ground = MapConfig.PlotGround
	local mound = MapConfig.Mound.Size / 2
	check(ground.Footpath.FromZ > mound and ground.Footpath.Width < MapConfig.Border.FrontGap, "the footpath runs from the mound through the open front")
	local shapes = {}
	for _, drift in ground.Drifts do
		check(drift.Height > 0 and drift.Height < drift.Radius, "a drift is a low mound")
		table.insert(shapes, drift)
	end
	for _, patch in ground.IcePatches do
		table.insert(shapes, patch)
	end
	for _, shape in shapes do
		local where = `the ground shape at ({shape.X}, {shape.Z})`
		check(math.abs(shape.X) <= half and math.abs(shape.Z) <= half, where .. " is inside the plot")
		check(math.max(math.abs(shape.X), math.abs(shape.Z)) - shape.Radius > mound, where .. " is off the mound")
		check(math.abs(shape.X) - shape.Radius > ground.Footpath.Width / 2 or shape.Z + shape.Radius < ground.Footpath.FromZ, where .. " is off the footpath")
		for _, building in modules.BuildingConfig.Buildings do
			local pad = building.Pad
			local clear = pad.Size / 2 + shape.Radius
			check(math.abs(shape.X - pad.X) >= clear or math.abs(shape.Z - pad.Z) >= clear, where .. " is clear of the " .. building.Id .. " pad")
		end
	end
	-- The invisible ring round the ice (IceBlocks): about 1.5 studs out from the block (a character pressed against it
	-- still stands within every tool's reach: SwingConfig.Reach), still on the mound, so it never blocks the tap spot,
	-- the footpath or a pad; tall enough that nobody jumps over it.
	local ring = MapConfig.BlockRing
	loadPure("LuckConfig")
	loadPure("LuckRules")
	local tallest = loadPure("BlockRules").Height(500)
	local biggest = tallest * loadPure("IceLooks").BlockWidthShare
	local ringOut = biggest / 2 + ring.Gap + ring.Thickness
	check(ring.Gap >= 1 and ring.Gap <= 2, "the ring stands about 1.5 studs out from the ice")
	check(ringOut <= mound, "the ring stays on the mound, even round the biggest block")
	check(ringOut + 2 < MapConfig.TapSpot.Z and ringOut < ground.Footpath.FromZ, "...clear of the tap spot and the footpath")
	for _, building in modules.BuildingConfig.Buildings do
		local pad = building.Pad
		check(math.max(math.abs(pad.X), math.abs(pad.Z)) - pad.Size / 2 > ringOut, "the ring is clear of the " .. building.Id .. " pad")
	end
	check(ring.Height >= MapConfig.Mound.Height + 1 + tallest + 10, "nobody jumps over the ring")
	check(ring.Group ~= ring.DebrisGroup, "the ring and the flying pieces have their own collision groups")

	local comet = GameConfig.IceComet
	local cometText = sources["GAME_DESIGN.md"] or ""
	check(comet.MinSeconds == 300 and comet.MaxSeconds == 480, "an Ice Comet every 5-8 minutes")
	check(comet.StaySeconds == 60 and comet.PowerSeconds == 60 and comet.PowerMultiplier == 2, "it stays 60 s; Comet Power is x2 breaking for 60 s")
	check(comet.Radius >= 10 and comet.Radius <= 14, "tap it from about 12 studs")
	check(string.find(cometText, "Ice Comet", 1, true) ~= nil and string.find(cometText, "Golden Glacier", 1, true) == nil,
		"the design doc tells of the Ice Comet, not the Golden Glacier")
	check(GameConfig.Group.Bonus == 0.10 and GameConfig.Group.Id == 921449746, "the group reward: +10% for the game's group")
	-- the onboarding funnel: the doc's steps, in its order ("**Analytics funnels:** Joined, First tap, ..., plus a shop funnel")
	local funnelLine = string.match(cometText, "%*%*Analytics funnels:%*%* ([^\n]-), plus a shop funnel") or ""
	local docSteps = string.split(funnelLine, ", ")
	local onboarding = modules.AnalyticsConfig.Onboarding
	local sameSteps = funnelLine ~= "" and #onboarding == #docSteps
	for index, step in onboarding do
		sameSteps = sameSteps and docSteps[index] == step.Name
	end
	check(sameSteps, "the onboarding funnel has the doc's steps, in its order")

	-- the showcase dark tower: a dark tower building, beyond the plaza, clear of every path, plot, the tree and the crater
	local show = MapConfig.Showcase
	local BuildingConfig = modules.BuildingConfig
	check(BuildingConfig.Get(show.Building) ~= nil and BuildingConfig.DarkTowers[show.Building] == true, "the showcase is a dark tower")
	local a = math.rad(show.Degrees)
	local centre = Vector3.new(math.sin(a) * show.Radius, 0, math.cos(a) * show.Radius)
	local reach = math.max(show.Plinth.Radius + 1.5, show.Sign.Out + show.Sign.Size.X / 2) -- (the plinth's step and the sign)
	check(centre.Magnitude - reach > MapConfig.PlazaRadius, "the showcase stands beyond the plaza's edge (the tree, the crater, the boards)")
	local clearOfPaths, clearOfPlots = true, true
	for index = 1, MapConfig.PlotCount do
		local front = MapConfig.PlotPoint(index, 0, MapConfig.PlotSize / 2, 0)
		local dir = Vector3.new(front.X, 0, front.Z).Unit
		local along = centre:Dot(dir)
		local across = (centre - dir * along).Magnitude
		if along > MapConfig.PlazaRadius - reach and along < front.Magnitude + reach and across < 6 + reach + 2 then
			clearOfPaths = false -- (a path is 12 studs wide, from the plaza to the plot's front)
		end
		local local_ = MapConfig.PlotCFrame(index):PointToObjectSpace(centre)
		if math.abs(local_.X) < MapConfig.PlotSize / 2 + reach and math.abs(local_.Z) < MapConfig.PlotSize / 2 + reach then
			clearOfPlots = false
		end
	end
	check(clearOfPaths, "the showcase blocks no path")
	check(clearOfPlots, "the showcase is outside every plot")
	check(string.find(sources["GAME_DESIGN.md"] or "", "showcase dark tower", 1, true) ~= nil, "the design doc tells of the showcase dark tower")

	return passed
end
