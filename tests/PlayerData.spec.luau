--[[
Spec for src/server/PlayerData.luau (schema 1).

Runs the REAL PlayerData module against fakes (tests/FakeDataStore.luau, fake players, a fake
clock). No live save, player or Instance is touched. Run: python tools/run_specs.py PlayerData

setfenv swaps the module's globals (game, workspace, os, task, require) for fakes, so the module
needs no test hooks. The game's MonetizationConfig and AnalyticsConfig are empty until this game
adds its products and onboarding steps, so the spec gives PlayerData test versions of both: one
test product and ten onboarding steps. The game configs (CreatureConfig, BuildingConfig,
UpgradeConfig, LayerConfig) are the real ones, and the save's fields are checked against the design
doc's "Data and code structure" table. A failed check errors with its message.
]]
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, "FAILED: " .. message)
		passed += 1
	end

	local FakeDataStore = assert(loadstring(sources.FakeDataStore))()
	local LIVE, STUDIO, FRESH = "IcePets_PlayerData", "IcePets_PlayerData_Studio", "IcePets_PlayerData_StudioFresh"

	-- Test configs (the real ones are empty for now).
	local testProducts = {
		TestProduct = { Key = "TestProduct", Name = "Test product", ProductId = 1, Reward = { Kind = "Test" } },
		OtherProduct = { Key = "OtherProduct", Name = "Other product", ProductId = 2, Reward = { Kind = "Test" } },
	}
	local TestMonetizationConfig = {
		Passes = {},
		Products = { testProducts.TestProduct, testProducts.OtherProduct },
		GetProduct = function(key)
			return testProducts[key]
		end,
		GetPass = function()
			return nil
		end,
		GetGiftable = function(key)
			return testProducts[key]
		end,
		IsPaidRandom = function()
			return false
		end,
	}
	local TestAnalyticsConfig = {
		Onboarding = { "S1", "S2", "S3", "S4", "S5", "S6", "S7", "S8", "S9", "S10" },
		Progression = { Layers = { Steps = { "L1", "L2", "L3", "L4", "L5", "L6" } }, Ranks = { Steps = { "R1", "R3", "R6", "R10" } },
			Daily = { Steps = { "D1", "D2", "D3", "D4", "D5", "D6", "D7" } } },
	}
	local STEPS = #TestAnalyticsConfig.Onboarding

	-- Loads a replicated module whose own requires (if any) see the test configs.
	local testReplicated = { MonetizationConfig = TestMonetizationConfig, AnalyticsConfig = TestAnalyticsConfig }
	local function loadShared(name)
		local chunk = assert(loadstring(sources[name], name))
		setfenv(chunk, setmetatable({
			game = {
				GetService = function()
					return testReplicated
				end,
			},
			script = { Parent = testReplicated },
			require = function(module)
				return module
			end,
		}, { __index = getfenv(1) }))
		return chunk()
	end
	local MonetizationRules = loadShared("MonetizationRules")
	local AnalyticsRules = loadShared("AnalyticsRules")
	testReplicated.MonetizationRules = MonetizationRules
	testReplicated.AnalyticsRules = AnalyticsRules
	testReplicated.WelcomeBackRules = loadShared("WelcomeBackRules")
	testReplicated.LuckConfig = loadShared("LuckConfig")
	testReplicated.VariantConfig = loadShared("VariantConfig")
	testReplicated.VariantRules = loadShared("VariantRules")
	testReplicated.TitleConfig = loadShared("TitleConfig")
	testReplicated.TitleRules = loadShared("TitleRules")
	testReplicated.DailyConfig = loadShared("DailyConfig")
	testReplicated.DailyRules = loadShared("DailyRules")
	testReplicated.GameConfig = loadShared("GameConfig")
	testReplicated.SocialConfig = loadShared("SocialConfig")
	testReplicated.SocialRules = loadShared("SocialRules")
	-- The game's real configs (the save checks ids against them).
	for _, name in { "LayerConfig", "CreatureConfig", "BuildingConfig", "UpgradeConfig", "EventConfig", "EventRules" } do
		testReplicated[name] = loadShared(name)
	end
	local CreatureConfig, LayerConfig = testReplicated.CreatureConfig, testReplicated.LayerConfig
	local realHttp = game:GetService("HttpService")

	-- A fake clock: task.wait moves time on instantly.
	local now = 1000000
	local spawnEnabled = false
	local fakeTask = {
		wait = function(seconds)
			now += seconds or 0
		end,
		-- Loops started inside Start() (the autosave loop) are dropped; later threads run at once.
		spawn = function(fn, ...)
			if spawnEnabled then
				fn(...)
			end
		end,
	}

	local function signal()
		local callbacks = {}
		return {
			Connect = function(_, fn)
				table.insert(callbacks, fn)
			end,
			Fire = function(_, ...)
				for _, fn in callbacks do
					fn(...)
				end
			end,
		}
	end

	local players = { PlayerAdded = signal(), PlayerRemoving = signal(), list = {} }
	function players:GetPlayers()
		return table.clone(self.list)
	end
	local function join(userId)
		local attributes = {}
		local player = { UserId = userId, Parent = players }
		function player:GetAttribute(name)
			return attributes[name]
		end
		function player:SetAttribute(name, value)
			attributes[name] = value
		end
		function player:Kick(reason)
			self.KickReason = reason
		end
		table.insert(players.list, player)
		players.PlayerAdded:Fire(player)
		return player
	end
	local function leave(player)
		players.PlayerRemoving:Fire(player) -- (Roblox fires it while Parent is still Players)
		table.remove(players.list, table.find(players.list, player))
		player.Parent = nil
	end

	local workspaceAttributes = {}
	local fakeWorkspace = {
		GetAttribute = function(_, name)
			return workspaceAttributes[name]
		end,
		SetAttribute = function(_, name, value)
			workspaceAttributes[name] = value
		end,
	}
	local inStudio = false
	local warnings = {} -- (every warn the module makes)
	local function warned(text)
		for _, line in warnings do
			if string.find(line, text, 1, true) then
				return true
			end
		end
		return false
	end
	local guid = 0
	local store = FakeDataStore.new()
	local closeCallback
	local services = {
		Players = players,
		DataStoreService = store.service,
		RunService = {
			IsStudio = function()
				return inStudio
			end,
		},
		HttpService = {
			GenerateGUID = function()
				guid += 1
				return "guid-" .. guid
			end,
			JSONEncode = function(_, value)
				return realHttp:JSONEncode(value)
			end,
		},
		ReplicatedStorage = testReplicated,
	}
	local env = setmetatable({
		game = {
			GetService = function(_, name)
				return assert(services[name], "unexpected service " .. name)
			end,
			BindToClose = function(_, fn)
				closeCallback = fn
			end,
		},
		workspace = fakeWorkspace,
		task = fakeTask,
		os = {
			clock = function()
				return now
			end,
			time = function()
				return math.floor(now)
			end,
		},
		require = function(module)
			return module
		end,
		print = function() end,
		warn = function(...)
			table.insert(warnings, table.concat({ ... }, " "))
		end,
	}, { __index = getfenv(1) })
	local chunk = assert(loadstring(sources.PlayerData, "PlayerData"))
	setfenv(chunk, env)
	local PlayerData = chunk()

	-- The store names are this game's own: never the Steal Pets ones.
	local storeNames = {}
	for name in string.gmatch(sources.PlayerData, '_STORE = "([^"]+)"') do
		storeNames[name] = true
	end
	check(storeNames[LIVE] and storeNames[STUDIO] and storeNames[FRESH], "the stores are " .. LIVE .. ", " .. STUDIO .. " and " .. FRESH)
	for _, oldName in { "PlayerData", "PlayerData_Studio", "PlayerData_StudioFresh" } do
		check(not storeNames[oldName], "the old game's store name " .. oldName .. " is not used")
	end
	check(PlayerData.SCHEMA_VERSION == 1, "the schema starts at 1")

	local loadedCalls = {}
	PlayerData.OnLoaded(function(player)
		table.insert(loadedCalls, player.UserId)
	end)
	PlayerData.Start()
	spawnEnabled = true

	local function record(userId, storeName)
		local saved = store.saved[storeName or LIVE]
		return saved and saved["Player_" .. userId]
	end
	local function put(userId, value)
		store.saved[LIVE] = store.saved[LIVE] or {}
		store.saved[LIVE]["Player_" .. userId] = value
	end

	-- New player: defaults, a lease, and the loaded callback.
	local newbie = join(1)
	local data = PlayerData.Get(newbie)
	check(PlayerData.IsReady(newbie), "a new player is ready")
	check(#data.Receipts == 0 and next(data.PendingGifts) == nil and #data.ReceivedGifts == 0 and #data.Codes == 0,
		"a new player starts with no receipts, gift intents, received gifts or codes")
	check(data.GiftInbox == nil and data.LeftAt == nil and data.Session == nil, "the inbox, leave time and lease never sit in the session's data")
	check(data.Funnels.Onboarding == 0 and #data.Funnels.Waiting == 0, "...and has logged no funnel steps")
	check(record(1).Session ~= nil and record(1).SchemaVersion == 1, "login writes schema 1 and claims the lease")
	check(table.find(loadedCalls, 1) ~= nil, "OnLoaded runs once the data is ready")
	check(newbie:GetAttribute("DataLoaded") == true, "DataLoaded is published")
	local copy = PlayerData.Get(newbie)
	table.insert(copy.Codes, "CHANGED")
	check(#PlayerData.Get(newbie).Codes == 0, "Get hands out a copy: changing it changes nothing")
	table.insert(PlayerData.Edit(newbie).Codes, "WELCOME")
	leave(newbie)
	check(record(1).Session == nil and record(1).Codes[1] == "WELCOME", "leaving saves and releases the lease")
	check(newbie:GetAttribute("DataLoaded") == false, "DataLoaded goes false on leaving")

	-- Rejoin: everything comes back.
	newbie = join(1)
	check(PlayerData.Get(newbie).Codes[1] == "WELCOME", "rejoining loads the saved data")
	leave(newbie)

	-- The game's fields (docs/GAME_DESIGN.md, "Data and code structure"): defaults for a new player.
	local starter = join(30)
	data = PlayerData.Get(starter)
	check(data.Crystals == 0 and data.CrystalsThisRun == 0 and data.CrystalsAllTime == 0, "a new player has no crystals")
	check(data.BlockLevel == 1 and data.CurrentBlock == nil, "...starts at block level 1 with no block rolled yet")
	check(next(data.Buildings) == nil and #data.Upgrades == 0, "...with no buildings or upgrades")
	check(#data.Pets == 0 and #data.Equipped == 0 and next(data.BookSeen) == nil, "...no pets, none equipped, an empty Creature Book")
	check(data.FrostCores == 0 and data.Rebirths == 0 and data.CreaturesRescued == 0, "...no Frost Cores, rebirths or rescues")
	check(data.Pity == 0, "...and the pity's count at 0 (rescues since the last Epic or better)")
	check(data.MaxLayerOpened == LayerConfig.FloorLayer, "...and every layer down to the floor layer (" .. LayerConfig.FloorLayer .. ") open")
	check(data.TutorialStep == 1, "...on the tutorial's first step")
	check(next(data.BookGolden) == nil and #data.BookNew == 0 and data.Daily.Day == 1 and data.Daily.LastClaim == 0 and data.Daily.Weeks == 0,
		"...no Golden page entries, no New! badges, the daily calendar on day 1, never claimed")
	check(next(data.ExclusiveTools) == nil and data.EquippedExclusive == nil, "...no exclusive tools")
	check(data.Settings.Music == 1 and data.Settings.Sounds == 1 and data.Settings.ReducedEffects == false, "...and default settings")
	check(type(starter:GetAttribute("Progress")) == "string", "the panels' Progress copy is published")
	check(starter:GetAttribute("Crystals") == 0 and starter:GetAttribute("BlockLevel") == 1, "display attributes are published")

	-- Every field of the design doc's table is in a new save (under this code's PascalCase names; the
	-- doc's codesRedeemed, lastOnline and purchaseIds are Codes, LeftAt and Receipts).
	local DesignDoc = assert(loadstring(sources.DesignDoc))()
	local doc = DesignDoc.new(sources["GAME_DESIGN.md"])
	local renamed = { codesRedeemed = "Codes", lastOnline = "LeftAt", purchaseIds = "Receipts" }
	local fieldRows = doc:Table({ "Field", "Type", "Reset on rebirth" })
	check(#fieldRows == 22, "the doc's save table has its 22 rows")
	for _, row in fieldRows do
		for docName in string.gmatch(row.Field, "[%a]+") do
			local name = renamed[docName] or (string.upper(string.sub(docName, 1, 1)) .. string.sub(docName, 2))
			local present = data[name] ~= nil or name == "CurrentBlock" or name == "LeftAt" or name == "EquippedTool"
				or name == "EquippedExclusive" or name == "ReferredBy" -- (absent: none yet)
			check(present, "the save has the doc's field " .. docName .. " (as " .. name .. ")")
		end
	end

	-- Progress is saved and comes back.
	local live = PlayerData.Edit(starter)
	live.Crystals, live.CrystalsThisRun, live.CrystalsAllTime = 1234.5, 2000, 1e40
	live.BlockLevel, live.CurrentBlock = 24, { CreatureId = "FrostDragonHatchling", HpLeft = 31.25, OneIn = 1200, OneInLucky = true, Pity = true }
	live.Pity = 23
	live.Buildings.IcePickPost, live.Buildings.HeatLamp = 12, 3
	table.insert(live.Upgrades, "Tool2")
	table.insert(live.Upgrades, "IcePickPostUpgrade1")
	table.insert(live.Pets, { Uid = "pet-1", CreatureId = "SnowBunny", Golden = false })
	table.insert(live.Pets, { Uid = "pet-2", CreatureId = "AuroraFox", Golden = true })
	table.insert(live.Equipped, "pet-2")
	live.BookSeen.SnowBunny, live.BookSeen.AuroraFox = 6, 1
	live.FrostCores, live.Rebirths, live.MaxLayerOpened, live.CreaturesRescued, live.TutorialStep = 7, 3, 6, 9, 5
	live.BookGolden.AuroraFox = true
	table.insert(live.BookNew, "SnowBunny")
	table.insert(live.BookNew, "Golden:AuroraFox") -- (a new Golden version's badge: the save must accept it)
	live.Daily.Day, live.Daily.LastClaim, live.Daily.Weeks = 6, 20415, 2
	live.ExclusiveTools.AuroraScythe, live.EquippedExclusive = true, "AuroraScythe"
	live.Settings.ReducedEffects, live.Settings.Music = true, 0.25
	leave(starter)
	local saved = record(30)
	check(saved.Crystals == 1234.5 and saved.CrystalsAllTime == 1e40 and saved.BlockLevel == 24, "crystals (fractional and huge) and the block level are saved")
	check(saved.CurrentBlock.CreatureId == "FrostDragonHatchling" and saved.CurrentBlock.HpLeft == 31.25, "the block in progress is saved with its creature and HP")
	check(saved.CurrentBlock.OneIn == 1200 and saved.CurrentBlock.OneInLucky == true, "...and its reveal's 1 in X (luck helped)")
	check(saved.Buildings.IcePickPost == 12 and saved.Buildings.HeatLamp == 3, "building counts are saved")
	starter = join(30)
	data = PlayerData.Get(starter)
	check(data.Crystals == 1234.5 and data.CrystalsThisRun == 2000 and data.BlockLevel == 24 and data.CurrentBlock.HpLeft == 31.25,
		"rejoining loads the crystals, level and block")
	check(data.CurrentBlock.OneIn == 1200 and data.CurrentBlock.OneInLucky == true, "...with its 1 in X")
	check(data.CurrentBlock.Pity == true and data.Pity == 23, "...the pity's block flag and the pity's count")
	-- A field the session clears leaves the record: a rescue clears CurrentBlock (the next one is rolled 4 s later), and
	-- leaving in between must not bring the rescued block back.
	do
		local cleared = PlayerData.Edit(starter)
		cleared.CurrentBlock, cleared.EquippedExclusive = nil, nil
		check(PlayerData.SaveNow(starter) and record(30).CurrentBlock == nil and record(30).EquippedExclusive == nil,
			"a cleared block and tool choice are gone from the record after a save (no rescued block coming back)")
		local again = PlayerData.Edit(starter)
		again.CurrentBlock = { CreatureId = "FrostDragonHatchling", HpLeft = 31.25, OneIn = 1200, OneInLucky = true }
		again.EquippedExclusive = "AuroraScythe"
	end
	check(data.Buildings.HeatLamp == 3 and data.Upgrades[2] == "IcePickPostUpgrade1" and #data.Pets == 2 and data.Pets[2].Golden == true,
		"...the buildings, upgrades and pets")
	check(data.Equipped[1] == "pet-2" and data.BookSeen.SnowBunny == 6 and data.FrostCores == 7 and data.Rebirths == 3
		and data.MaxLayerOpened == 6 and data.CreaturesRescued == 9 and data.TutorialStep == 5, "...and the rest")
	check(starter:GetAttribute("Crystals") == 1234.5 and starter:GetAttribute("Rebirths") == 3, "the attributes show the loaded values")
	check(data.BookNew[2] == "Golden:AuroraFox", "a Golden page New! badge is saved and loaded (it used to fail the save)")
	check(data.BookGolden.AuroraFox == true and data.BookNew[1] == "SnowBunny" and data.Daily.Day == 6 and data.Daily.LastClaim == 20415
		and data.Daily.Weeks == 2 and data.Settings.ReducedEffects == true and data.Settings.Music == 0.25,
		"the Golden page, New! badges, daily calendar and settings are saved")
	check(data.ExclusiveTools.AuroraScythe == true and data.EquippedExclusive == "AuroraScythe", "the exclusive tools and the one held are saved")
	leave(starter)

	-- Loading cleans what it can: unknown ids are dropped, a broken block is rolled again.
	put(31, {
		SchemaVersion = 1,
		CurrentBlock = { CreatureId = "Dinosaur", HpLeft = 10 },
		Buildings = { IcePickPost = 2, RetiredBuilding = 4, HeatLamp = 0 },
		Upgrades = { "IcePick4", "IcePick4", "Tool3", "NoSuchUpgrade", 5, "HeatLampUpgrade1" },
		Pets = {
			{ Uid = "a", CreatureId = "SealPup", Golden = "yes" },
			{ Uid = "a", CreatureId = "SealPup" },
			{ Uid = "b", CreatureId = "Dinosaur" },
			{ Uid = "", CreatureId = "SealPup" },
			"junk",
			{ Uid = "c", CreatureId = "MiniYeti", Golden = true },
		},
		Equipped = { "c", "c", "b", "nope", 7, "a" },
		BookSeen = { SealPup = 3, MiniYeti = "lots", Dinosaur = 2 },
		BookGolden = { SealPup = true, Dinosaur = true, MiniYeti = "yes" },
		BookNew = { "SealPup", "SealPup", "Dinosaur", "SnowBunny", "Golden:SealPup", "Golden:MiniYeti", "Golden:Nope", 5 },
		DailyClaimDay = 20400, -- (the old one-chest daily: dropped)
		ExclusiveTools = { FrostfangTwinblade = true, RetiredBlade = true, AuroraScythe = "yes" },
		EquippedExclusive = "AuroraScythe", -- (not owned: dropped)
		Settings = { Music = 7, Sounds = "loud" },
		TutorialStep = 99,
	})
	local messyGame = join(31)
	data = PlayerData.Get(messyGame)
	check(PlayerData.IsReady(messyGame) and data.CurrentBlock == nil, "a block with an unknown creature is rolled again")
	check(data.Buildings.IcePickPost == 2 and data.Buildings.RetiredBuilding == nil and data.Buildings.HeatLamp == nil, "unknown buildings and zero counts are dropped")
	check(table.concat(data.Upgrades, ",") == "Tool2,Tool3,Tool4,Tool5,Tool6,Tool7,HeatLampUpgrade1",
		"an old ice pick (IcePick4, the gold pick) turns into every tool up to the Gold Hammer; unknown, repeated and junk upgrades are dropped")
	check(#data.Pets == 2 and data.Pets[1].Uid == "a" and data.Pets[1].Golden == false and data.Pets[2].Uid == "c",
		"pets: repeated uids, unknown creatures, empty uids and junk are dropped; Golden is a boolean")
	check(#data.Equipped == 2 and data.Equipped[1] == "c" and data.Equipped[2] == "a", "equipped: only owned pets, each once")
	check(data.BookSeen.SealPup == 3 and data.BookSeen.MiniYeti == 1 and data.BookSeen.Dinosaur == nil, "the book keeps seen creatures (an unreadable count is 1) and drops unknown ones")
	check(data.TutorialStep == 6, "a tutorial step that can't be read counts as done")
	check(data.BookGolden.SealPup == true and data.BookGolden.Dinosaur == nil and data.BookGolden.MiniYeti == nil, "the Golden page keeps known creatures marked true")
	check(#data.BookNew == 2 and data.BookNew[1] == "SealPup" and data.BookNew[2] == "Golden:SealPup",
		"New! badges: only seen, known creatures, each once; a Golden page badge only for a Golden version made")
	check(data.DailyClaimDay == nil and data.Daily.Day == 1 and data.Settings.Music == 1 and data.Settings.Sounds == 1,
		"the old daily chest's day is dropped (a new calendar); unreadable settings fall back to defaults")
	check(data.ExclusiveTools.FrostfangTwinblade == true and data.ExclusiveTools.RetiredBlade == nil and data.ExclusiveTools.AuroraScythe == nil
		and data.EquippedExclusive == nil, "exclusive tools: unknown ids and other values drop; one held but not owned drops")
	check(data.Settings.AutoEquip == true, "auto-equip is on unless turned off")
	check(data.Settings.DayNight == true, "the day-night cycle is on unless turned off")
	leave(messyGame)
	local tooMany = {}
	for index = 1, CreatureConfig.Pets.InventorySize + 5 do
		table.insert(tooMany, { Uid = "p" .. index, CreatureId = "SnowBunny" })
	end
	local allUids = {}
	for index = 1, 10 do
		table.insert(allUids, "p" .. index)
	end
	put(32, { SchemaVersion = 1, Pets = tooMany, Equipped = allUids })
	local hoarderPets = join(32)
	data = PlayerData.Get(hoarderPets)
	local maxPets = CreatureConfig.Pets.InventorySize + CreatureConfig.Pets.OverLimit
	check(CreatureConfig.Pets.OverLimit == 5 and maxPets == 55, "a save holds a full inventory plus 5 over the limit (55)")
	check(#data.Pets == maxPets and #data.Equipped == CreatureConfig.Pets.MaxEquipSlots,
		"at most a full inventory plus the allowance (" .. maxPets .. ") and the maximum equip slots (" .. CreatureConfig.Pets.MaxEquipSlots .. ")")
	check(data.Pets[maxPets].Uid == "p" .. maxPets, "...the first ones kept, in order")
	leave(hoarderPets)

	-- Over the inventory size but inside the allowance: every pet loads, saves and loads again.
	local overPets = {}
	for index = 1, CreatureConfig.Pets.InventorySize + 3 do
		table.insert(overPets, { Uid = "o" .. index, CreatureId = "SnowBunny", Locked = true })
	end
	put(501, { SchemaVersion = 1, Pets = overPets })
	local overLimit = join(501)
	check(PlayerData.IsReady(overLimit) and #PlayerData.Get(overLimit).Pets == CreatureConfig.Pets.InventorySize + 3, "53 pets (3 over the limit) load")
	table.insert(PlayerData.Edit(overLimit).Pets, { Uid = "o54", CreatureId = "MiniYeti", Golden = false })
	table.insert(PlayerData.Edit(overLimit).Pets, { Uid = "o55", CreatureId = "MiniYeti", Golden = false })
	check(PlayerData.SaveNow(overLimit) and #record(501).Pets == maxPets, "55 pets save")
	leave(overLimit)
	local overAgain = join(501)
	check(PlayerData.IsReady(overAgain) and #PlayerData.Get(overAgain).Pets == maxPets and PlayerData.Get(overAgain).Pets[maxPets].Uid == "o55", "...and all 55 load again")
	table.insert(PlayerData.Edit(overAgain).Pets, { Uid = "o56", CreatureId = "MiniYeti", Golden = false })
	check(not PlayerData.SaveNow(overAgain), "a 56th pet is never saved (past the allowance)")
	leave(overAgain)

	-- Progress that can't be read fails closed, untouched.
	local broken = {
		{ Crystals = -5 }, { Crystals = "lots" }, { CrystalsThisRun = true }, { CrystalsAllTime = { 5 } },
		{ BlockLevel = 0 }, { BlockLevel = 2.5 }, { FrostCores = -1 }, { Rebirths = "3" }, { MaxLayerOpened = 0 },
		{ CreaturesRescued = 1.5 }, { Pity = 1.5 }, { Pity = -2 }, { Buildings = "oops" }, { Buildings = { IcePickPost = 2.5 } }, { Upgrades = "oops" },
		{ Pets = "oops" }, { Equipped = 5 }, { BookSeen = "oops" },
	}
	for index, fields in broken do
		local userId = 200 + index
		local stored = { SchemaVersion = 1 }
		local field, value = next(fields)
		stored[field] = value
		put(userId, stored)
		local player = join(userId)
		check(not PlayerData.IsReady(player) and player.KickReason ~= nil, `unreadable {field} ({tostring(value)}) fails closed`)
		leave(player)
		check(record(userId).Session == nil and record(userId)[field] ~= nil, `...and the record is left as it was`)
	end

	-- Invalid game data at runtime is never saved.
	local nextRuntimeId = 40
	for name, breakIt in {
		negativeCrystals = function(d) d.Crystals = -1 end,
		unknownBuilding = function(d) d.Buildings.Volcano = 1 end,
		equippedNotOwned = function(d) table.insert(d.Equipped, "ghost") end,
		badBlock = function(d) d.CurrentBlock = { CreatureId = "SnowBunny", HpLeft = -3 } end,
	} do
		nextRuntimeId += 1
		local player = join(nextRuntimeId)
		breakIt(PlayerData.Edit(player))
		check(not PlayerData.SaveNow(player) and player.KickReason ~= nil, "a runtime save with " .. name .. " is refused")
		leave(player)
	end

	-- Loading keeps what it doesn't know (the game's own fields until this code knows them).
	put(2, { SchemaVersion = 1, ExtraField = "keep me", Nested = { A = 1 } })
	local veteran = join(2)
	check(PlayerData.IsReady(veteran) and PlayerData.Get(veteran).ExtraField == "keep me", "an unknown field loads")
	leave(veteran)
	check(record(2).ExtraField == "keep me" and record(2).Nested.A == 1, "...and is kept by every save")
	put(21, { ExtraField = "no version" })
	local noVersion = join(21)
	check(PlayerData.IsReady(noVersion), "a record without a SchemaVersion loads as schema 1")
	leave(noVersion)
	check(record(21).SchemaVersion == 1 and record(21).ExtraField == "no version", "...and is saved with SchemaVersion = 1")

	-- Robux receipts and gifts.
	local arrivedGifts = {}
	PlayerData.OnGiftsArrived(function(player, gifts)
		for _, gift in gifts do
			table.insert(arrivedGifts, { userId = player.UserId, id = gift.Id })
		end
	end)
	for _, field in { "Receipts", "PendingGifts", "GiftInbox", "ReceivedGifts" } do
		put(47, { SchemaVersion = 1, [field] = "oops" })
		local broken = join(47)
		check(not PlayerData.IsReady(broken) and broken.KickReason ~= nil and record(47)[field] == "oops", field .. " that isn't a table fails closed, untouched")
		leave(broken)
	end
	local manyReceipts = { { Id = "keep", Product = "TestProduct", At = 5, For = 11 }, { Id = "" }, 5, { Id = "keep" }, { Id = string.rep("x", 100) } }
	for index = 1, 52 do
		table.insert(manyReceipts, { Id = "r" .. index, Product = "TestProduct", At = index })
	end
	put(48, {
		SchemaVersion = 1,
		Receipts = manyReceipts,
		PendingGifts = {
			TestProduct = { Recipient = 11, RecipientName = "Friend", Store = LIVE, Key = "Player_11", State = "purchased", At = 7 },
			OtherProduct = { Recipient = "nobody", Store = LIVE, Key = "Player_11", State = "prompted" },
			RetiredProduct = { Recipient = 11, Store = LIVE, Key = "Player_11", State = "prompted" },
		},
		ReceivedGifts = { "g1", "g1", 5 },
		GiftInbox = {
			{ Id = "g2", Product = "TestProduct", From = 10, FromName = "Giver" },
			{ Id = "g1", Product = "TestProduct", From = 10 },
			{ Id = "g3", Product = "RetiredProduct", From = 10 },
			{ Id = "g4", Product = "TestProduct", From = "ten" },
		},
	})
	local messy = join(48)
	data = PlayerData.Get(messy)
	check(PlayerData.IsReady(messy) and #data.Receipts == MonetizationRules.MaxReceipts and data.Receipts[#data.Receipts].Id == "r52",
		"unreadable or repeated receipts are dropped, and only the most recent " .. MonetizationRules.MaxReceipts .. " are kept")
	check(data.PendingGifts.TestProduct and data.PendingGifts.TestProduct.State == "purchased" and data.PendingGifts.OtherProduct == nil and data.PendingGifts.RetiredProduct == nil,
		"a readable gift intent is kept; a broken one, or one for a product no longer sold, is dropped")
	check(#data.ReceivedGifts == 1 and data.ReceivedGifts[1] == "g1", "received gift ids: repeats and junk are dropped")
	check(#arrivedGifts == 1 and arrivedGifts[1].userId == 48 and arrivedGifts[1].id == "g2",
		"at join, the queued gifts not yet received are handed to the gift system (bad and already-received ones dropped)")
	leave(messy)

	-- The owner's save MERGES the stored inbox: a gift another server adds meanwhile is kept, and a
	-- gift this session has given leaves it.
	local recipient = join(49)
	table.clear(arrivedGifts)
	local saved49 = store.saved[LIVE].Player_49
	saved49.GiftInbox = { { Id = "from-elsewhere", Product = "TestProduct", From = 10, FromName = "Giver" }, { Id = "given-here", Product = "TestProduct", From = 10 } }
	table.insert(PlayerData.Edit(recipient).ReceivedGifts, "given-here")
	check(PlayerData.SaveNow(recipient), "(the recipient saves)")
	check(#record(49).GiftInbox == 1 and record(49).GiftInbox[1].Id == "from-elsewhere", "a save keeps a gift another server queued and drops the one it has given")
	check(#arrivedGifts == 1 and arrivedGifts[1].id == "from-elsewhere", "...and hands the new gift to the gift system")
	-- A reset (debug) never forgets receipts: they are what stops a purchase paying twice.
	local live49 = PlayerData.Edit(recipient)
	table.insert(live49.Receipts, { Id = "paid-1", Product = "TestProduct", At = 1 })
	table.insert(live49.Codes, "SPENT")
	live49.Funnels.Onboarding = 4
	check(PlayerData.ResetToNew(recipient), "(a debug reset)")
	data = PlayerData.Get(recipient)
	check(data.Receipts[1].Id == "paid-1" and data.ReceivedGifts[1] == "given-here", "a debug reset keeps the receipts and received gifts")
	check(#data.Codes == 0 and data.Funnels.Onboarding == 0, "...and starts the codes and funnels again")
	check(live49 == PlayerData.Edit(recipient), "...in place: other modules' references to the live table stay valid")
	-- UpdateRecord: a write to any player's record (a gift), here or offline.
	check(PlayerData.UpdateRecord(LIVE, "Player_2", function(saved)
		saved.GiftInbox = { { Id = "offline-gift", Product = "TestProduct", From = 49, FromName = "Recipient" } }
		return saved
	end) and record(2).GiftInbox[1].Id == "offline-gift", "UpdateRecord writes into an offline player's record")
	check(select(1, PlayerData.RecordLocation(recipient)) == LIVE and select(2, PlayerData.RecordLocation(recipient)) == "Player_49",
		"RecordLocation says where a loaded player's record is")
	leave(recipient)
	PlayerData.OnGiftsArrived(nil)

	-- The daily calendar and the exclusive tools fail closed when they can't be read (a day paying twice, tools won).
	for _, broken in { { Daily = "oops" }, { Daily = { Day = 8, LastClaim = 0, Weeks = 0 } }, { Daily = { Day = 1, LastClaim = -1, Weeks = 0 } },
		{ Daily = { Day = 2, LastClaim = 5 } }, { ExclusiveTools = "oops" } } do
		broken.SchemaVersion = 1
		put(54, broken)
		local bad = join(54)
		check(not PlayerData.IsReady(bad) and bad.KickReason ~= nil, "a calendar or exclusive tools that can't be read fail closed")
		leave(bad)
	end

	-- Referrals (SocialRules): Count fails closed; Pending lives in the store only, and the owner's saves merge it (like
	-- the GiftInbox); ReferredBy is a user id or nothing.
	for _, broken in { "oops", { Count = 9 }, { Count = -1 }, { Count = 1.5 } } do
		put(53, { SchemaVersion = 1, Referrals = broken })
		local badRefs = join(53)
		check(not PlayerData.IsReady(badRefs) and badRefs.KickReason ~= nil and record(53).Referrals == broken,
			"Referrals that can't be read (or counts past the cap) fail closed, untouched")
		leave(badRefs)
	end
	local arrivedRefs = {}
	PlayerData.OnReferralsArrived(function(_, entries)
		for _, entry in entries do
			table.insert(arrivedRefs, entry.Id)
		end
	end)
	put(55, { SchemaVersion = 1, ReferredBy = 0, Referrals = { Count = 1, Ids = { 900, 900, "x" }, LastAt = 5,
		Pending = { { Id = 900, Name = "Counted", At = 1 }, { Id = 901, Name = "Waiting", At = 7 }, { Id = "bad", At = 2 } } } })
	local inviter = join(55)
	data = PlayerData.Get(inviter)
	check(data.Referrals.Count == 1 and #data.Referrals.Ids == 1 and data.Referrals.Ids[1] == 900 and data.Referrals.LastAt == 5,
		"saved referrals load cleaned (repeated and broken ids dropped)")
	check(data.Referrals.Pending == nil and data.ReferredBy == nil, "Pending never sits in the session's data; a ReferredBy that isn't a user id drops")
	check(#arrivedRefs == 1 and arrivedRefs[1] == 901, "at join, a waiting referral not handled yet arrives (handled and broken ones dropped)")
	check(not PlayerData.IsNewPlayer(inviter), "a player with a save isn't new")
	-- meanwhile another server queues one more, and this session handles 901: the next save keeps the new one only
	store.saved[LIVE].Player_55.Referrals.Pending = { { Id = 901, Name = "Waiting", At = 7 }, { Id = 902, Name = "New", At = 9 } }
	local liveRefs = PlayerData.Edit(inviter).Referrals
	table.insert(liveRefs.Ids, 901)
	liveRefs.Count, liveRefs.LastAt = 2, 7
	table.clear(arrivedRefs)
	check(PlayerData.SaveNow(inviter), "(the inviter saves)")
	check(#record(55).Referrals.Pending == 1 and record(55).Referrals.Pending[1].Id == 902 and record(55).Referrals.Count == 2,
		"a save keeps a referral another server queued, drops the one handled, and writes the count")
	check(#arrivedRefs == 1 and arrivedRefs[1] == 902, "...and hands the new one to the referral system")
	PlayerData.Edit(inviter).ReferredBy = 7
	check(PlayerData.ResetToNew(inviter) and PlayerData.Get(inviter).Referrals.Count == 2 and PlayerData.Get(inviter).ReferredBy == 7,
		"a debug reset keeps the referrals (both sides), so none counts twice")
	check(select(1, PlayerData.RecordOf(55)) == LIVE and select(2, PlayerData.RecordOf(55)) == "Player_55", "RecordOf: a player here, their session's record")
	check(select(1, PlayerData.RecordOf(99)) == LIVE and select(2, PlayerData.RecordOf(99)) == "Player_99", "RecordOf: anyone else, live outside Studio")
	inStudio = true
	workspaceAttributes.StudioFreshSave = true
	check(select(1, PlayerData.RecordOf(99)) == STUDIO, "RecordOf in Studio: the Studio store, never a throwaway or live record")
	workspaceAttributes.StudioFreshSave = nil
	inStudio = false
	leave(inviter)
	PlayerData.OnReferralsArrived(nil)
	local brandNew = join(56)
	check(PlayerData.IsNewPlayer(brandNew) and PlayerData.Get(brandNew).Referrals.Count == 0, "a player with no save is new, with no referrals")
	leave(brandNew)

	-- Redeemed promo codes.
	put(51, { SchemaVersion = 1, Codes = "oops" })
	local badCodes = join(51)
	check(not PlayerData.IsReady(badCodes) and badCodes.KickReason ~= nil and record(51).Codes == "oops", "Codes that isn't a list fails closed, untouched")
	leave(badCodes)
	put(52, { SchemaVersion = 1, Codes = { "RELEASE", "RELEASE", "release", 5, "BAD CODE", string.rep("A", 40), "WINTER", "OLDCODE" } })
	local messyCodes = join(52)
	data = PlayerData.Get(messyCodes)
	check(PlayerData.IsReady(messyCodes) and table.concat(data.Codes, ",") == "RELEASE,WINTER,OLDCODE",
		"redeemed codes: repeats, junk and too-long entries are dropped; a code no longer in the config stays")
	leave(messyCodes)
	local manyCodes = {}
	for index = 1, 205 do
		table.insert(manyCodes, "CODE" .. index)
	end
	put(53, { SchemaVersion = 1, Codes = manyCodes })
	local hoarder = join(53)
	data = PlayerData.Get(hoarder)
	check(#data.Codes == 200 and data.Codes[1] == "CODE6" and data.Codes[200] == "CODE205", "only the most recent 200 redeemed codes are kept")
	table.insert(PlayerData.Edit(hoarder).Codes, "not a code")
	check(not PlayerData.SaveNow(hoarder) and record(53).Codes[1] == "CODE6" and #record(53).Codes == 200,
		"a save with an unreadable redeemed code is refused (the stored record keeps its readable list)")
	leave(hoarder)

	-- LeftAt: the server's clock at every save, for offline earnings.
	local returning = join(64)
	check(PlayerData.TakeLeftAt(returning) == nil, "a new player has no leave time (pays nothing)")
	now += 30
	check(PlayerData.SaveNow(returning) and record(64).LeftAt == math.floor(now), "an autosave writes the server's time (a crash checkpoint)")
	check(PlayerData.Get(returning).LeftAt == nil, "the leave time never sits in the session's data")
	now += 45
	leave(returning)
	local leaveTime = math.floor(now)
	check(record(64).LeftAt == leaveTime and record(64).Session == nil, "the final save writes the leave time and releases the lease")
	now += 600
	local back = join(64)
	check(PlayerData.TakeLeftAt(back) == leaveTime, "the next join reads the leave time")
	check(PlayerData.TakeLeftAt(back) == nil, "...only once per session (offline earnings pay once)")
	leave(back)
	check(record(64).LeftAt == math.floor(now), "...and its own leave replaces it")
	for userId, junk in { [65] = "yesterday", [66] = -5, [67] = 12.5, [68] = 0 / 0, [69] = math.huge } do
		put(userId, { SchemaVersion = 1, LeftAt = junk })
		local player = join(userId)
		check(PlayerData.IsReady(player) and PlayerData.TakeLeftAt(player) == nil, `a leave time that can't be read ({tostring(junk)}) loads but pays nothing`)
		leave(player)
		check(record(userId).LeftAt == math.floor(now), "...and is replaced by a real one on leaving")
	end
	put(71, { SchemaVersion = 1, LeftAt = 1000 })
	local resetMe = join(71)
	check(PlayerData.ResetToNew(resetMe) and PlayerData.TakeLeftAt(resetMe) == nil, "a debug reset forgets the leave time")
	leave(resetMe)

	-- Funnels: how far the one-time analytics funnels have been logged.
	local fresh = join(96)
	PlayerData.Edit(fresh).Funnels.Onboarding, PlayerData.Edit(fresh).Funnels.Waiting = 3, { 6 }
	check(PlayerData.SaveNow(fresh) and record(96).Funnels.Onboarding == 3 and record(96).Funnels.Waiting[1] == 6,
		"funnel progress is saved, waiting steps too (a rejoin never logs a step twice)")
	leave(fresh)
	put(99, { SchemaVersion = 1, Funnels = { Onboarding = "lots", Waiting = { 1, 99, 5, 5 } } })
	local odd = join(99)
	data = PlayerData.Get(odd)
	check(PlayerData.IsReady(odd) and data.Funnels.Onboarding == STEPS and #data.Funnels.Waiting == 0,
		"unreadable funnel progress counts as done and never fails the load")
	leave(odd)
	put(100, { SchemaVersion = 1, Funnels = { Onboarding = 2, Waiting = { 5, 1, 5, 9, 12 } } })
	local waiting = join(100)
	data = PlayerData.Get(waiting)
	check(#data.Funnels.Waiting == 2 and data.Funnels.Waiting[1] == 5 and data.Funnels.Waiting[2] == 9, "waiting steps keep only later, known, unrepeated steps, in order")
	leave(waiting)
	put(101, { SchemaVersion = 1, Funnels = "nope" })
	local notTable = join(101)
	data = PlayerData.Get(notTable)
	check(PlayerData.IsReady(notTable) and data.Funnels.Onboarding == STEPS and data.Funnels.Layers == 6 and data.Funnels.Ranks == 4,
		"a Funnels that isn't a table counts as done (the progression funnels too)")
	leave(notTable)
	-- the progression funnels: how far each is logged, and the player's own funnel session id
	local progress = join(102)
	check(PlayerData.Edit(progress).Funnels.Layers == 0 and PlayerData.Edit(progress).Funnels.Ranks == 0 and PlayerData.Edit(progress).Funnels.ProgressId == nil,
		"a new player has logged no progression step and has no session id yet")
	PlayerData.Edit(progress).Funnels.Layers, PlayerData.Edit(progress).Funnels.Ranks = 3, 1
	PlayerData.Edit(progress).Funnels.ProgressId = "11111111-2222-3333-4444-555555555555"
	check(PlayerData.SaveNow(progress) and record(102).Funnels.Layers == 3 and record(102).Funnels.Ranks == 1
		and record(102).Funnels.ProgressId == "11111111-2222-3333-4444-555555555555", "progression counts and the session id are saved")
	leave(progress)
	put(103, { SchemaVersion = 1, Funnels = { Onboarding = 2, Waiting = {} } })
	local before = join(103)
	data = PlayerData.Get(before)
	check(PlayerData.IsReady(before) and data.Funnels.Layers == 0 and data.Funnels.Ranks == 0, "a save from before the progression funnels starts them at 0")
	leave(before)
	put(104, { SchemaVersion = 1, Funnels = { Onboarding = 2, Waiting = {}, Layers = 99, Ranks = -1, ProgressId = { "x" } } })
	local badProgress = join(104)
	data = PlayerData.Get(badProgress)
	check(PlayerData.IsReady(badProgress) and data.Funnels.Layers == 6 and data.Funnels.Ranks == 4 and data.Funnels.ProgressId == nil,
		"unreadable progression counts count as done, a bad session id is dropped, and the load never fails")
	leave(badProgress)

	-- Data that can't be read fails closed: no gameplay, a kick, and the record is never rewritten.
	put(3, { SchemaVersion = 99, ExtraField = "future" })
	local future = join(3)
	check(not PlayerData.IsReady(future) and future.KickReason ~= nil, "a newer schema than this server knows fails closed")
	check(future.KickReason == PlayerData.KICK_MESSAGES.Newer and warned("SchemaVersion 99"),
		"...told it's from a newer version, with the save's version fields against the code's in the log")
	leave(future)
	check(record(3).SchemaVersion == 99 and record(3).Session == nil and record(3).ExtraField == "future", "...and is left exactly as it was")
	-- A record saved by a newer version (more ids: GameConfig.SaveContentVersion) is never loaded, so its new pets
	-- can't be dropped and written back by an old server.
	local contentVersion = testReplicated.GameConfig.SaveContentVersion
	put(1301, { SchemaVersion = 1, ContentVersion = contentVersion + 1, Pets = { { Uid = "n", CreatureId = "NextYearsDragon" } } })
	local newer = join(1301)
	check(not PlayerData.IsReady(newer) and newer.KickReason ~= nil, "a record from a newer content version fails closed")
	check(newer.KickReason == PlayerData.KICK_MESSAGES.Newer, "...told it's from a newer version")
	leave(newer)
	check(record(1301).ContentVersion == contentVersion + 1 and record(1301).Pets[1].CreatureId == "NextYearsDragon",
		"...and its unknown pets are kept, untouched")
	local ran = false
	PlayerData.UpdateRecord(LIVE, "Player_1301", function(r)
		ran = true
		r.Touched = true
		return r
	end)
	check(not ran and record(1301).Touched == nil, "...and UpdateRecord (gifts, referrals) never rewrites it (their transform doesn't run)")
	put(1302, { SchemaVersion = 1, Crystals = 5 })
	local current = join(1302)
	check(PlayerData.IsReady(current) and PlayerData.Get(current).ContentVersion == contentVersion, "a record without a content version loads and gets this one")
	leave(current)
	check(record(1302).ContentVersion == contentVersion, "...which its saves write")
	put(4, "not a table")
	local junkRecord = join(4)
	leave(junkRecord)
	check(record(4) == "not a table" and junkRecord.KickReason ~= nil, "a record that isn't a table fails closed, untouched")
	check(junkRecord.KickReason == PlayerData.KICK_MESSAGES.Unreadable, "...told it couldn't be read and was left as it was")
	put(13, { SchemaVersion = 1, Session = "oops" })
	local badLease = join(13)
	leave(badLease)
	check(record(13).Session == "oops" and badLease.KickReason ~= nil, "an unreadable lease fails closed")

	-- An outage: bounded retries, then a failed session that never saves defaults.
	store.outage.Player_5 = true
	local unlucky = join(5)
	check(not PlayerData.IsReady(unlucky) and store.calls[LIVE .. "/Player_5"] == 6,
		"retries are bounded (3 attempts, then once more after a wait: 6)")
	check(unlucky.KickReason == PlayerData.KICK_MESSAGES.Unreachable, "...and the player is told the save servers couldn't be reached")
	check(unlucky.KickReason ~= nil and PlayerData.Edit(unlucky) == nil and PlayerData.Get(unlucky) == nil, "a failed load is kicked and has no data to play with")
	check(not PlayerData.SaveNow(unlucky), "...and can't save")
	leave(unlucky)
	check(record(5) == nil, "a failed load never writes defaults")
	store.outage.Player_5 = nil

	-- A DataStore hiccup that a retry fixes: the load goes through, nothing lost, no kick.
	put(150, { SchemaVersion = 1, Codes = { "HICCUP" }, Crystals = 42 })
	local failsLeft = 4 -- (more than one round's 3 attempts: only the second round gets through)
	setmetatable(store.outage, { __index = function(_, key)
		if key == "Player_150" and failsLeft > 0 then
			failsLeft -= 1
			return true
		end
		return nil
	end })
	local hiccup = join(150)
	setmetatable(store.outage, nil)
	check(PlayerData.IsReady(hiccup) and hiccup.KickReason == nil and PlayerData.Get(hiccup).Codes[1] == "HICCUP"
		and PlayerData.Get(hiccup).Crystals == 42, "a DataStore hiccup a retry fixes loads the save, with no kick")
	leave(hiccup)

	-- Saves from older code load and are brought up to date, never a kick.
	-- From main before the rarer tiers, the titles, the daily calendar and the head start: no Pity, no titles anywhere, the old
	-- one-chest DailyClaimDay, no Daily, Advent, ExclusiveTools, Referrals, JoinedAt or ContentVersion; the tutorial's
	-- old "done" (5).
	put(160, { SchemaVersion = 1, Crystals = 1234.5, CrystalsThisRun = 100, CrystalsAllTime = 5000, BlockLevel = 25, Rebirths = 1,
		FrostCores = 6, MaxLayerOpened = 2, CreaturesRescued = 30, TutorialStep = 5, Buildings = { IcePickPost = 3 },
		Upgrades = { "Tool2" }, Pets = { { Uid = "p1", CreatureId = "SnowBunny", Golden = false, Variant = "Frosted" } },
		Equipped = { "p1" }, BookSeen = { SnowBunny = 3 }, CurrentBlock = { CreatureId = "SnowBunny", HpLeft = 10, OneIn = 4 },
		Settings = { Music = 0.5 }, DailyClaimDay = 20000, Codes = { "ICELAUNCH" }, Receipts = {},
		Funnels = { Onboarding = 3, Waiting = {} }, LeftAt = math.floor(now) - 100 })
	local oldSave = join(160)
	data = PlayerData.Get(oldSave)
	check(PlayerData.IsReady(oldSave) and oldSave.KickReason == nil and not PlayerData.IsNewPlayer(oldSave),
		"a save from older code (before the pity, titles, daily calendar and head start) loads, with no kick")
	check(data.Crystals == 1234.5 and data.BlockLevel == 25 and data.Rebirths == 1 and data.Buildings.IcePickPost == 3
		and data.Pets[1].Variant == "Frosted" and data.Equipped[1] == "p1" and data.Codes[1] == "ICELAUNCH",
		"...keeping everything it had")
	check(data.Pity == 0 and data.Pets[1].Title == nil and next(data.BookTitles) == nil and data.CurrentBlock.Pity == nil
		and data.CurrentBlock.Title == nil and data.DailyClaimDay == nil and type(data.Daily) == "table"
		and next(data.ExclusiveTools) == nil and type(data.JoinedAt) == "number" and data.TutorialStep == 5,
		"...and the fields it lacks get their defaults (the pity at 0, no titles, a new calendar)")
	leave(oldSave)
	check(record(160).ContentVersion == testReplicated.GameConfig.SaveContentVersion and record(160).Pity == 0
		and record(160).Session == nil and record(160).DailyClaimDay == nil, "...and its first save writes it in today's shape")
	oldSave = join(160)
	check(PlayerData.IsReady(oldSave) and PlayerData.Get(oldSave).Crystals == 1234.5, "...which loads again")
	leave(oldSave)
	-- The barest save older code could have written: only its version.
	put(161, { SchemaVersion = 1 })
	local bare = join(161)
	check(PlayerData.IsReady(bare) and bare.KickReason == nil and PlayerData.Get(bare).Pity == 0 and PlayerData.Get(bare).BlockLevel == 1,
		"a save missing every newer field loads with defaults")
	leave(bare)
	-- A save from before SchemaVersion existed counts as schema 1.
	put(162, { Crystals = 7 })
	local unversioned = join(162)
	check(PlayerData.IsReady(unversioned) and PlayerData.Get(unversioned).Crystals == 7, "a save without SchemaVersion loads as schema 1")
	leave(unversioned)
	-- The head start isn't saved (EconomyRules works it out from Rebirths and the rebirth levels), so a save from before
	-- it needs nothing: a rebirthed save loads as it was.
	put(163, { SchemaVersion = 1, Rebirths = 3, BlockLevel = 4 })
	local rebirthed = join(163)
	check(PlayerData.IsReady(rebirthed) and PlayerData.Get(rebirthed).Rebirths == 3 and PlayerData.Get(rebirthed).HeadStart == nil,
		"a rebirthed save from before the head start loads as it was (nothing about the head start is saved)")
	leave(rebirthed)

	-- What players are told: plain, friendly and never blaming them (no "moderator", no "banned").
	for kind, message in PlayerData.KICK_MESSAGES do
		check(type(message) == "string" and #message > 20 and not string.find(string.lower(message), "moderator", 1, true)
			and not string.find(string.lower(message), "ban", 1, true), `the {kind} message is friendly`)
	end

	-- Another server's live lease is respected; a crashed server's expired lease is taken over.
	put(6, { SchemaVersion = 1, Session = { Id = "other-server", ExpiresAt = math.floor(now) + 600 } })
	local hopper = join(6)
	check(not PlayerData.IsReady(hopper) and record(6).Session.Id == "other-server", "a live lease elsewhere is never taken")
	check(hopper.KickReason == PlayerData.KICK_MESSAGES.Held, "...and the player is told their save is still closing elsewhere")
	leave(hopper)
	put(7, { SchemaVersion = 1, Codes = { "KEPT" }, Session = { Id = "crashed-server", ExpiresAt = math.floor(now) - 1 } })
	local crashed = join(7)
	check(PlayerData.IsReady(crashed) and record(7).Session.Id ~= "crashed-server", "an expired lease is taken over")
	check(PlayerData.Get(crashed).Codes[1] == "KEPT", "...with the data it held")
	leave(crashed)

	-- Lost response on the final save: the retry finds its own write and still releases.
	local lossy = join(8)
	table.insert(PlayerData.Edit(lossy).Codes, "LOSSY")
	store.loseResponse.Player_8 = true
	leave(lossy)
	check(record(8).Session == nil and record(8).Codes[1] == "LOSSY" and lossy.KickReason == nil, "a lost response on the final save still releases the lease")

	-- Autosave and important saves.
	local saver = join(9)
	local saverData = PlayerData.Edit(saver)
	table.insert(saverData.Codes, "FIRST")
	PlayerData.AutosaveTick()
	check(#record(9).Codes == 0, "nothing is saved before the autosave is due")
	PlayerData.MarkImportant(saver)
	PlayerData.AutosaveTick()
	check(record(9).Codes[1] == "FIRST", "an important change is saved on the next tick")
	table.insert(saverData.Codes, "QUICK")
	PlayerData.MarkImportant(saver)
	PlayerData.AutosaveTick()
	check(#record(9).Codes == 1, "...but a second one within 15 s waits (one key isn't written every 5 s)")
	now += 16
	PlayerData.AutosaveTick()
	check(record(9).Codes[2] == "QUICK", "...and is saved once 15 s have passed")
	table.remove(saverData.Codes, 2)
	table.insert(saverData.Codes, "SECOND")
	now += 75
	PlayerData.AutosaveTick()
	check(record(9).Codes[2] == "SECOND", "the autosave saves after about a minute")
	check(PlayerData.SaveNow(saver), "SaveNow confirms a save")

	-- Invalid runtime data is never saved: the session fails instead.
	saverData.Receipts = "broken"
	check(not PlayerData.SaveNow(saver) and record(9).Codes[2] == "SECOND" and saver.KickReason ~= nil, "invalid runtime data is refused and the session stops")
	check(not PlayerData.IsReady(saver), "...the session is no longer ready")
	leave(saver)
	check(type(record(9).Receipts) == "table", "...and leaving doesn't save it either")

	-- EquippedTool: the tool tier held (absent = the best owned). Saved and loaded; one that can't be read is dropped
	-- (the best is held) without failing the load; one not owned (after a rebirth) is kept and ignored (EconomyRules).
	local holder = join(130)
	check(PlayerData.Get(holder).EquippedTool == nil, "a new player has no tool choice (holds the best)")
	PlayerData.Edit(holder).EquippedTool = 3
	leave(holder)
	check(record(130).EquippedTool == 3, "the tool choice is saved")
	holder = join(130)
	check(PlayerData.Get(holder).EquippedTool == 3, "...and loads again")
	PlayerData.Edit(holder).EquippedTool = 2.5
	check(not PlayerData.SaveNow(holder), "a broken tool choice at runtime is refused, like any invalid field")
	leave(holder)
	for userId, broken in { [131] = 0, [132] = 19, [133] = 2.5, [134] = "five", [135] = true } do
		put(userId, { SchemaVersion = 1, EquippedTool = broken })
		local player = join(userId)
		check(PlayerData.IsReady(player) and PlayerData.Get(player).EquippedTool == nil,
			`an unreadable tool choice is dropped, the load goes on ({tostring(broken)})`)
		leave(player)
	end
	put(136, { SchemaVersion = 1, EquippedTool = 9, Upgrades = {} })
	local reborn = join(136)
	check(PlayerData.IsReady(reborn) and PlayerData.Get(reborn).EquippedTool == 9, "a choice not owned (after a rebirth) loads and waits (ToolTier falls back)")
	leave(reborn)

	-- Paid things the save holds: passes received as gifts, and Mythic Blocks not rolled yet.
	local buyer = join(120)
	data = PlayerData.Get(buyer)
	check(type(data.GiftedPasses) == "table" and next(data.GiftedPasses) == nil and data.MythicBlocks == 0, "a new player has no gifted passes and no Mythic Blocks waiting")
	PlayerData.Edit(buyer).GiftedPasses.VIP = true
	PlayerData.Edit(buyer).MythicBlocks = 2
	leave(buyer)
	check(record(120).GiftedPasses.VIP == true and record(120).MythicBlocks == 2, "a gifted pass and Mythic Blocks are saved")
	buyer = join(120)
	check(PlayerData.Get(buyer).GiftedPasses.VIP == true and PlayerData.Get(buyer).MythicBlocks == 2, "...and load again")
	check(PlayerData.ResetToNew(buyer) and PlayerData.Get(buyer).GiftedPasses.VIP == true and PlayerData.Get(buyer).MythicBlocks == 2,
		"a debug reset keeps what was paid for (gifted passes, Mythic Blocks)")
	leave(buyer)
	for userId, broken in { [121] = { GiftedPasses = "VIP" }, [122] = { MythicBlocks = -1 }, [123] = { MythicBlocks = 1.5 }, [124] = { MythicBlocks = "two" } } do
		broken.SchemaVersion = 1
		put(userId, broken)
		local player = join(userId)
		check(not PlayerData.IsReady(player), `an unreadable paid field fails closed ({userId})`)
		leave(player)
	end
	put(125, { SchemaVersion = 1, GiftedPasses = { VIP = true, AutoPick = "yes", [5] = true, ["Bad Key!"] = true, RetiredPass = true } })
	local cleaned = join(125)
	local gifted = PlayerData.Get(cleaned).GiftedPasses
	check(PlayerData.IsReady(cleaned) and gifted.VIP and gifted.RetiredPass and gifted.AutoPick == nil and gifted["Bad Key!"] == nil and gifted[5] == nil,
		"gifted passes: unreadable entries are dropped; a pass no longer sold is kept")
	leave(cleaned)

	-- The Luck Potion's time left (LuckPotion, seconds): saved, loaded, kept through a debug reset, capped, and a
	-- broken one fails closed.
	local drinker = join(1261)
	check(PlayerData.Get(drinker).LuckPotion == 0, "a new player has no Luck Potion time")
	PlayerData.Edit(drinker).LuckPotion = 600.5
	leave(drinker)
	check(record(1261).LuckPotion == 600.5, "the potion's seconds left are saved")
	drinker = join(1261)
	check(PlayerData.Get(drinker).LuckPotion == 600.5, "...and load again (it only counts down in the game)")
	check(PlayerData.ResetToNew(drinker) and PlayerData.Get(drinker).LuckPotion == 600.5, "a debug reset keeps the potion's time (it was paid for)")
	leave(drinker)
	put(1262, { SchemaVersion = 1, LuckPotion = 10 ^ 9 })
	local long = join(1262)
	check(PlayerData.IsReady(long) and PlayerData.Get(long).LuckPotion == testReplicated.LuckConfig.Potion.MaxSeconds, "more potion time than a save keeps is cut to the most")
	leave(long)
	-- pet variants: saved and loaded; absent or unknown = Normal (left out)
	put(1268, { SchemaVersion = 1, Pets = {
		{ Uid = "v1", CreatureId = "SealPup", Variant = "Aurora" },
		{ Uid = "v2", CreatureId = "SealPup", Variant = "Sparkly" },
		{ Uid = "v3", CreatureId = "SealPup", Variant = "Normal" },
		{ Uid = "v4", CreatureId = "SealPup" },
	}, CurrentBlock = { CreatureId = "SealPup", HpLeft = 4, Variant = "Crystal" } })
	local variantOwner = join(1268)
	local byUid = {}
	for _, p in PlayerData.Get(variantOwner).Pets do
		byUid[p.Uid] = p
	end
	check(byUid.v1.Variant == "Aurora" and byUid.v2.Variant == nil and byUid.v3.Variant == nil and byUid.v4.Variant == nil,
		"a pet's variant loads; an unknown or Normal one is left out (Normal)")
	check(PlayerData.Get(variantOwner).CurrentBlock.Variant == "Crystal", "the block's rolled variant loads")
	PlayerData.Edit(variantOwner).Pets[1].Variant = "Celestial"
	leave(variantOwner)
	local savedVariant
	for _, p in record(1268).Pets do
		if p.Uid == "v1" then
			savedVariant = p.Variant
		end
	end
	check(savedVariant == "Celestial", "a pet's variant is saved")
	-- pet titles (Pets[].Title, cosmetic): saved and loaded; absent or unknown = no title (left out). The block's
	-- rolled title and its exact "1 in X" too; BookTitles keeps each creature's rarest title (unknown entries dropped)
	put(1270, { SchemaVersion = 1, Pets = {
		{ Uid = "t1", CreatureId = "SealPup", Title = "Royal", Variant = "Frosted" },
		{ Uid = "t2", CreatureId = "SealPup", Title = "Eternal" },
		{ Uid = "t3", CreatureId = "SealPup", Title = 7 },
		{ Uid = "t4", CreatureId = "SealPup" },
	}, BookTitles = { SealPup = "Royal", SnowBunny = "Nope", NoSuchCreature = "Divine" },
		CurrentBlock = { CreatureId = "SealPup", HpLeft = 4, Title = "Divine", ExactOneIn = 4.2e21, OneIn = 1e13 } })
	local titled = join(1270)
	local titles = {}
	for _, p in PlayerData.Get(titled).Pets do
		titles[p.Uid] = p.Title or "none"
	end
	check(PlayerData.IsReady(titled) and titles.t1 == "Royal" and titles.t2 == "none" and titles.t3 == "none" and titles.t4 == "none",
		"a pet's title loads; an unknown or unreadable one is no title")
	local titledData = PlayerData.Get(titled)
	check(titledData.BookTitles.SealPup == "Royal" and titledData.BookTitles.SnowBunny == nil and titledData.BookTitles.NoSuchCreature == nil,
		"BookTitles loads; unknown titles and creatures are dropped")
	check(titledData.CurrentBlock.Title == "Divine" and titledData.CurrentBlock.ExactOneIn == 4.2e21 and titledData.CurrentBlock.OneIn == 1e13,
		"the block's rolled title and its odds load (big odds: up to 1 in 10^40)")
	PlayerData.Edit(titled).Pets[4].Title = "Ancient"
	PlayerData.Edit(titled).BookTitles.SnowBunny = "Sleepy"
	leave(titled)
	local savedTitle
	for _, p in record(1270).Pets do
		if p.Uid == "t4" then
			savedTitle = p.Title
		end
	end
	check(savedTitle == "Ancient" and record(1270).BookTitles.SnowBunny == "Sleepy", "a pet's title and the Book's titles are saved")
	put(1271, { SchemaVersion = 1, CurrentBlock = { CreatureId = "SealPup", HpLeft = 4, Title = "Eternal", ExactOneIn = -1 } })
	local oddTitle = join(1271)
	check(PlayerData.IsReady(oddTitle) and PlayerData.Get(oddTitle).CurrentBlock.Title == nil and PlayerData.Get(oddTitle).CurrentBlock.ExactOneIn == nil,
		"a block's unknown title or unreadable exact odds are dropped; the block stays")
	leave(oddTitle)
	for userId, breakIt in { [1272] = function(data)
		data.Pets = { { Uid = "x", CreatureId = "SealPup", Golden = false, Title = "Bogus" } }
	end, [1273] = function(data)
		data.BookTitles = { SealPup = "Bogus" }
	end } do
		local player = join(userId)
		breakIt(PlayerData.Edit(player))
		check(not PlayerData.SaveNow(player), `a session with an unknown title is never saved (the save check, {userId})`)
		leave(player)
	end
	-- the block's reveal "1 in X": an unreadable one is left out (the rescue works it out again), the block is kept
	put(1266, { SchemaVersion = 1, CurrentBlock = { CreatureId = "SnowBunny", HpLeft = 5, OneIn = -3, OneInLucky = "yes" } })
	local oddBlock = join(1266)
	local kept = PlayerData.Get(oddBlock).CurrentBlock
	check(PlayerData.IsReady(oddBlock) and kept and kept.CreatureId == "SnowBunny" and kept.OneIn == nil and kept.OneInLucky == nil,
		"an unreadable 1 in X is dropped; the block stays")
	leave(oddBlock)
	put(1267, { SchemaVersion = 1, CurrentBlock = { CreatureId = "SnowBunny", HpLeft = 5, OneIn = 12.5 } })
	local fractional = join(1267)
	check(PlayerData.Get(fractional).CurrentBlock.OneIn == nil, "...and a 1 in X that isn't a whole number")
	leave(fractional)
	for userId, broken in { [1263] = { LuckPotion = -5 }, [1264] = { LuckPotion = "lots" }, [1265] = { LuckPotion = 0 / 0 } } do
		broken.SchemaVersion = 1
		put(userId, broken)
		local player = join(userId)
		check(not PlayerData.IsReady(player), `an unreadable Luck Potion time fails closed ({userId})`)
		leave(player)
	end

	-- The Welcome Back screen's x2 offer (WelcomeBack = { Amount, At, Prompted? }): saved and loaded as it is; an
	-- unreadable one is simply no offer (it can only ever pay a receipt for a purchase made on it).
	local returning = join(126)
	check(PlayerData.Get(returning).WelcomeBack == nil, "a new player has no welcome-back offer")
	PlayerData.Edit(returning).WelcomeBack = { Amount = 1234.5, At = math.floor(now), Prompted = math.floor(now) }
	leave(returning)
	check(record(126).WelcomeBack.Amount == 1234.5 and record(126).WelcomeBack.Prompted == math.floor(now), "a prompted offer is saved")
	returning = join(126)
	local offer = PlayerData.Get(returning).WelcomeBack
	check(offer and offer.Amount == 1234.5 and offer.At == math.floor(now) and offer.Prompted == math.floor(now), "...and loads again, amount and times exact")
	check(PlayerData.ResetToNew(returning) and PlayerData.Get(returning).WelcomeBack ~= nil,
		"a debug reset keeps an offer whose purchase may be on its way (prompted, recent)")
	PlayerData.Edit(returning).WelcomeBack = { Amount = 50, At = math.floor(now) }
	check(PlayerData.ResetToNew(returning) and PlayerData.Get(returning).WelcomeBack == nil, "...but drops one that was never prompted")
	leave(returning)
	for userId, broken in {
		[127] = { Amount = "lots", At = 5 }, [128] = { Amount = 0 / 0, At = 5 }, [129] = { Amount = 10, At = -3 },
		[130] = { Amount = 10, At = 5, Prompted = 1.5 }, [131] = "an offer", [132] = { Amount = math.huge, At = 5 },
	} do
		put(userId, { SchemaVersion = 1, WelcomeBack = broken })
		local player = join(userId)
		check(PlayerData.IsReady(player) and PlayerData.Get(player).WelcomeBack == nil, `an unreadable welcome-back offer loads as no offer ({userId})`)
		leave(player)
	end

	-- Studio uses its own stores; live saves only on purpose.
	inStudio = true
	local tester = join(11)
	check(record(11) == nil and record(11, STUDIO) ~= nil, "Studio never touches the live store")
	table.insert(PlayerData.Edit(tester).Codes, "STUDIO")
	leave(tester)
	tester = join(11)
	check(PlayerData.Get(tester).Codes[1] == "STUDIO", "the Studio record keeps its own data between plays")
	leave(tester)
	fakeWorkspace:SetAttribute("StudioFreshSave", true)
	tester = join(11)
	check(#PlayerData.Get(tester).Codes == 0 and not store.opened[FRESH] and record(11, FRESH) == nil,
		"StudioFreshSave plays as a new player on a throwaway record in memory (no DataStore)")
	leave(tester)
	fakeWorkspace:SetAttribute("StudioFreshSave", nil)
	-- Fresh Player mode: the same throwaway new record, every Play
	fakeWorkspace:SetAttribute("StudioFreshPlayer", true)
	tester = join(11)
	check(PlayerData.FreshPlayerMode() and #PlayerData.Get(tester).Codes == 0 and record(11, FRESH) == nil,
		"Fresh Player mode plays as a brand-new player on a throwaway key")
	check(type(PlayerData.Get(tester).JoinedAt) == "number" and PlayerData.DaysSinceJoin(tester) == 0, "...who joined today (JoinedAt saved)")
	fakeWorkspace:SetAttribute("StudioDaysSinceJoin", 3)
	check(PlayerData.DaysSinceJoin(tester) == 3, "StudioDaysSinceJoin pretends the days since joining")
	fakeWorkspace:SetAttribute("StudioDaysSinceJoin", nil)
	PlayerData.Edit(tester).JoinedAt = now - 8 * 86400 - 5
	check(PlayerData.DaysSinceJoin(tester) == 8, "...otherwise they're counted from JoinedAt in whole days")
	leave(tester)
	fakeWorkspace:SetAttribute("StudioFreshPlayer", nil)
	check(not PlayerData.FreshPlayerMode(), "...and the mode is off without the switch")
	fakeWorkspace:SetAttribute("StudioUseLiveSaves", true)
	tester = join(14)
	check(record(14) ~= nil and record(14, STUDIO) == nil, "StudioUseLiveSaves (on purpose only) uses the live store")
	leave(tester)
	fakeWorkspace:SetAttribute("StudioUseLiveSaves", nil)

	-- Studio never kicks over a test save. Fresh Player mode doesn't even look at one: a broken Studio record held by
	-- another session changes nothing.
	local function putStudio(userId, value)
		store.saved[STUDIO] = store.saved[STUDIO] or {}
		store.saved[STUDIO]["Player_" .. userId] = value
	end
	putStudio(170, { SchemaVersion = 1, ContentVersion = 999, Session = { Id = "abrupt-play", ExpiresAt = math.floor(now) + 600 } })
	fakeWorkspace:SetAttribute("StudioFreshPlayer", true)
	local callsBefore = 0
	for _ in store.calls do
		callsBefore += 1
	end
	local fresh = join(170)
	local callsAfter = 0
	for _ in store.calls do
		callsAfter += 1
	end
	check(PlayerData.IsReady(fresh) and fresh.KickReason == nil and PlayerData.IsNewPlayer(fresh) and PlayerData.Get(fresh).Crystals == 0
		and callsAfter == callsBefore, "Fresh Player mode starts a clean new save without touching any DataStore or older test save")
	leave(fresh)
	fresh = join(170)
	check(PlayerData.IsReady(fresh) and PlayerData.IsNewPlayer(fresh), "...and again on the next Play")
	leave(fresh)
	fakeWorkspace:SetAttribute("StudioFreshPlayer", nil)
	check(record(170, STUDIO).ContentVersion == 999 and record(170, STUDIO).Session.Id == "abrupt-play", "...the test save left untouched")

	-- A Studio test save held by a Play that ended abruptly: no kick, a temporary in-memory copy of it, the store untouched.
	putStudio(171, { SchemaVersion = 1, Codes = { "HELDCOPY" }, Session = { Id = "abrupt-play", ExpiresAt = math.floor(now) + 600 } })
	table.clear(warnings)
	local heldTester = join(171)
	check(PlayerData.IsReady(heldTester) and heldTester.KickReason == nil and PlayerData.Get(heldTester).Codes[1] == "HELDCOPY"
		and warned("temporary save in memory"), "Studio: a held test save plays on a copy in memory, with a warning, never a kick")
	table.insert(PlayerData.Edit(heldTester).Codes, "NOTKEPT")
	leave(heldTester)
	check(record(171, STUDIO).Session.Id == "abrupt-play" and #record(171, STUDIO).Codes == 1, "...and the held save is never written")

	-- A Studio test save this code can't read (another branch's code wrote it): backed up, then reset, with a warning.
	putStudio(172, { SchemaVersion = 1, ContentVersion = 999, Codes = { "FROMOTHERBRANCH" }, Pets = { { Uid = "x", CreatureId = "NotYet" } } })
	table.clear(warnings)
	local branchTester = join(172)
	local backupKey
	for key in store.saved[STUDIO] do
		if string.match(key, "^Player_172_Unreadable_") then
			backupKey = key
		end
	end
	check(PlayerData.IsReady(branchTester) and branchTester.KickReason == nil and PlayerData.IsNewPlayer(branchTester)
		and #PlayerData.Get(branchTester).Codes == 0, "Studio: a test save from newer code is reset to a new save, never a kick")
	check(backupKey ~= nil and store.saved[STUDIO][backupKey].Codes[1] == "FROMOTHERBRANCH" and store.saved[STUDIO][backupKey].ContentVersion == 999,
		"...after a backup of it under its own key")
	check(warned("replaced with a NEW save") and warned("ContentVersion 999"), "...and Output says so, with the version fields")
	leave(branchTester)
	check(record(172, STUDIO).ContentVersion == testReplicated.GameConfig.SaveContentVersion and record(172, STUDIO).Session == nil,
		"...the new save is the Studio record from now on")
	putStudio(173, "not a table")
	local junkTester = join(173)
	check(PlayerData.IsReady(junkTester) and junkTester.KickReason == nil, "Studio: a junk test save is reset too")
	leave(junkTester)

	-- A place Studio can't use DataStores in (a local file not linked to the game): an in-memory save at once, no
	-- retries, no kick, and the next player goes straight to memory. (Last in the Studio checks: it stays for the session.)
	store.outage.Player_174 = "You must publish this place to the web to access DataStore."
	table.clear(warnings)
	local unpublished = join(174)
	check(PlayerData.IsReady(unpublished) and unpublished.KickReason == nil and PlayerData.IsNewPlayer(unpublished)
		and store.calls[STUDIO .. "/Player_174"] == 1, "Studio without DataStore access: a new in-memory save at once, no retries, no kick")
	check(warned("Open from Roblox"), "...and Output says how to get the Studio store back")
	table.insert(PlayerData.Edit(unpublished).Codes, "MEMORY")
	leave(unpublished)
	unpublished = join(174)
	check(PlayerData.IsReady(unpublished) and PlayerData.Get(unpublished).Codes[1] == "MEMORY", "...a rejoin in the same Play gets the in-memory save back")
	leave(unpublished)
	local second = join(175)
	check(PlayerData.IsReady(second) and store.calls[STUDIO .. "/Player_175"] == nil, "...and the next player goes straight to memory")
	leave(second)
	store.outage.Player_174 = nil
	inStudio = false

	-- More corrupt fields: amounts past the cap fail closed; a block or settings that can't be read are
	-- replaced (a new block is rolled, settings go back to defaults).
	put(150, { SchemaVersion = 1, Crystals = 1e301 })
	local tooRich = join(150)
	check(not PlayerData.IsReady(tooRich) and record(150).Crystals == 1e301, "crystals past the cap fail closed, untouched")
	leave(tooRich)
	-- every newer setting: a switch that isn't false stays on, a volume that isn't a number is full, any other is 0-1
	put(154, { SchemaVersion = 1, Settings = { Music = 0 / 0, Sounds = -3, ReducedEffects = "yes", AutoEquip = 0, DayNight = "off" } })
	local oddSettings = join(154)
	local s = PlayerData.Get(oddSettings).Settings
	check(PlayerData.IsReady(oddSettings) and s.Music == 1 and s.Sounds == 0 and s.ReducedEffects == false and s.AutoEquip == true and s.DayNight == true,
		"unreadable settings: NaN volume full, a negative one 0, a switch that isn't a boolean back to its default")
	leave(oddSettings)
	put(155, { SchemaVersion = 1, Settings = { Music = math.huge, Sounds = 0.5, ReducedEffects = true, AutoEquip = false, DayNight = false } })
	local offSettings = join(155)
	s = PlayerData.Get(offSettings).Settings
	check(s.Music == 1 and s.Sounds == 0.5 and s.ReducedEffects and s.AutoEquip == false and s.DayNight == false,
		"settings turned off stay off (auto-equip, the day-night cycle); an infinite volume is full")
	leave(offSettings)
	check(record(155).Settings.DayNight == false and record(155).Settings.AutoEquip == false, "...and are saved that way")
	put(151, { SchemaVersion = 1, CurrentBlock = { CreatureId = "SnowBunny", HpLeft = "lots" }, Settings = "loud" })
	local oddBlock = join(151)
	data = PlayerData.Get(oddBlock)
	check(PlayerData.IsReady(oddBlock) and data.CurrentBlock == nil, "a block whose HP can't be read is rolled again")
	check(data.Settings.Music == 1 and data.Settings.Sounds == 1 and data.Settings.ReducedEffects == false, "settings that aren't a table go back to the defaults")
	leave(oddBlock)

	-- A Mythic Block (bought with Robux) keeps its look through a rejoin; anything but true is dropped
	put(152, { SchemaVersion = 1, CurrentBlock = { CreatureId = "AuroraFox", HpLeft = 40, Mythic = true } })
	local mythicUid = join(152)
	data = PlayerData.Get(mythicUid)
	check(PlayerData.IsReady(mythicUid) and data.CurrentBlock.Mythic == true and data.CurrentBlock.HpLeft == 40, "a Mythic Block is loaded as one")
	PlayerData.Edit(mythicUid).CurrentBlock.HpLeft = 30
	leave(mythicUid)
	check(record(152).CurrentBlock.Mythic == true and record(152).CurrentBlock.HpLeft == 30, "a Mythic Block is saved as one")
	put(153, { SchemaVersion = 1, CurrentBlock = { CreatureId = "AuroraFox", HpLeft = 40, Mythic = "yes" } })
	local oddMythic = join(153)
	data = PlayerData.Get(oddMythic)
	check(PlayerData.IsReady(oddMythic) and data.CurrentBlock.Mythic == nil and data.CurrentBlock.HpLeft == 40, "a Mythic flag that isn't true is dropped, the block kept")
	leave(oddMythic)

	-- The Christmas event: a Present Block (CurrentBlock.Present), the advent calendar (Advent), the Santa hats switch
	put(156, { SchemaVersion = 1, CurrentBlock = { CreatureId = "GingerbreadPenguin", HpLeft = 25, Present = true } })
	local wrappedUid = join(156)
	data = PlayerData.Get(wrappedUid)
	check(PlayerData.IsReady(wrappedUid) and data.CurrentBlock.Present == true and data.CurrentBlock.CreatureId == "GingerbreadPenguin", "a Present Block (a holiday creature inside) loads as one")
	leave(wrappedUid)
	check(record(156).CurrentBlock.Present == true, "...and is saved as one")
	put(157, { SchemaVersion = 1, CurrentBlock = { CreatureId = "SnowBunny", HpLeft = 25, Present = 1 } })
	local oddPresent = join(157)
	check(PlayerData.IsReady(oddPresent) and PlayerData.Get(oddPresent).CurrentBlock.Present == nil, "a Present flag that isn't true is dropped, the block kept")
	leave(oddPresent)
	now = DateTime.fromUniversalTime(2026, 12, 10).UnixTimestamp -- (the advent calendar follows the real date: December 2026's)
	local elf = join(158)
	data = PlayerData.Get(elf)
	check(data.Advent.Year == 2026 and type(data.Advent.Opened) == "table" and #data.Advent.Opened == 0, "a new player's advent calendar: this year's, no door opened")
	check(data.Settings.SantaHats == true, "Santa hats are on unless turned off")
	table.insert(PlayerData.Edit(elf).Advent.Opened, 1)
	table.insert(PlayerData.Edit(elf).Advent.Opened, 4)
	PlayerData.Edit(elf).Settings.SantaHats = false
	leave(elf)
	check(record(158).Advent.Year == 2026 and #record(158).Advent.Opened == 2 and record(158).Settings.SantaHats == false, "opened doors and the hats switch are saved")
	elf = join(158)
	check(PlayerData.Get(elf).Advent.Opened[2] == 4 and PlayerData.Get(elf).Settings.SantaHats == false, "...and load again")
	leave(elf)
	put(159, { SchemaVersion = 1, Advent = { Year = 2026, Opened = { 2, 2, 0, 30, 1.5, "3", 24 } } })
	local messyAdvent = join(159)
	data = PlayerData.Get(messyAdvent)
	check(PlayerData.IsReady(messyAdvent) and #data.Advent.Opened == 2 and data.Advent.Opened[1] == 2 and data.Advent.Opened[2] == 24, "advent: repeats and days out of range drop")
	leave(messyAdvent)
	put(160, { SchemaVersion = 1, Advent = { Year = 2025, Opened = { 1, 2, 3 } } })
	local lastYear = join(160)
	check(PlayerData.IsReady(lastYear) and PlayerData.Get(lastYear).Advent.Year == 2026 and #PlayerData.Get(lastYear).Advent.Opened == 0, "last year's calendar: a new one starts empty")
	leave(lastYear)
	for userId, broken in { [161] = { Advent = "doors" }, [162] = { Advent = { Year = 2026, Opened = "1,2" } }, [163] = { Advent = 5 } } do
		broken.SchemaVersion = 1
		put(userId, broken)
		local player = join(userId)
		check(not PlayerData.IsReady(player), `this year's advent calendar that can't be read fails closed, so no door pays twice ({userId})`)
		leave(player)
	end
	put(164, { SchemaVersion = 1, Settings = { SantaHats = "no" }, BookSeen = { GingerbreadPenguin = 2, JingleReindeer = 1 },
		Pets = { { Uid = "h1", CreatureId = "JingleReindeer", Golden = true } } })
	local holiday = join(164)
	data = PlayerData.Get(holiday)
	check(data.Settings.SantaHats == true and data.BookSeen.GingerbreadPenguin == 2 and data.Pets[1].CreatureId == "JingleReindeer",
		"holiday pets and their Book entries are kept like any creature's; a hats switch that isn't a boolean is on")
	leave(holiday)

	-- Every saved field round-trips: a save with every field away from its default, then leave and rejoin.
	local fullUid = join(130)
	local full = PlayerData.Edit(fullUid)
	full.Crystals, full.CrystalsThisRun, full.CrystalsAllTime = 1234.5, 2345.5, 3456.5
	full.BlockLevel, full.CurrentBlock = 12, { CreatureId = "SealPup", HpLeft = 77 }
	full.Buildings.IcePickPost, full.Buildings.HeatLamp = 4, 2
	table.insert(full.Upgrades, "IcePickPostUpgrade1")
	table.insert(full.Pets, { Uid = "rt-1", CreatureId = "SnowBunny", Golden = false, Locked = true })
	table.insert(full.Pets, { Uid = "rt-2", CreatureId = "SealPup", Golden = true })
	table.insert(full.Equipped, "rt-2")
	full.BookSeen.SnowBunny, full.BookSeen.SealPup = 3, 1
	full.BookGolden.SealPup = true
	table.insert(full.BookNew, "SealPup")
	full.FrostCores, full.Rebirths, full.MaxLayerOpened, full.CreaturesRescued = 4, 2, 5, 11
	full.TutorialStep = 3 -- (not 6: an unreadable step loads as 6)
	full.Settings = { Music = 0.3, Sounds = 0.6, ReducedEffects = true, AutoEquip = false, DayNight = false, SantaHats = false }
	full.Advent.Opened = { 1, 7, 25 }
	full.Daily.Day, full.Daily.LastClaim, full.Daily.Weeks = 3, 20400, 1
	full.ExclusiveTools.FrostfangTwinblade, full.EquippedExclusive = true, "FrostfangTwinblade"
	table.insert(full.Codes, "ROUNDTRIP")
	full.GiftedPasses.AutoPick = true
	full.MythicBlocks = 1
	full.ReferredBy = 4242
	full.Referrals.Count, full.Referrals.LastAt = 2, 1234
	table.insert(full.Referrals.Ids, 11)
	table.insert(full.Referrals.Ids, -12)
	local before = realHttp:JSONEncode(full)
	leave(fullUid)
	fullUid = join(130)
	local after = PlayerData.Get(fullUid)
	local function sameFields(a, b, path)
		for key, value in a do
			if key == "Funnels" or key == "SchemaVersion" or key == "Session" or key == "LastWriteId" or key == "LeftAt" or key == "GiftInbox" then
				continue
			end
			local other = b[key]
			if type(value) == "table" and type(other) == "table" then
				sameFields(value, other, path .. "." .. tostring(key))
				sameFields(other, value, path .. "." .. tostring(key))
			else
				check(value == other, `{path}.{key} round-trips ({tostring(value)} vs {tostring(other)})`)
			end
		end
	end
	sameFields(realHttp:JSONDecode(before), after, "save")
	local fresh = PlayerData.Get(join(131))
	for key in fresh do
		check(after[key] ~= nil or key == "CurrentBlock", `the round trip covers the field {key}`)
	end
	leave(fullUid)

	-- Two servers, one save: a second live server can't take a held save; a stalled server whose lease
	-- ran out loses it (its saves are refused) and the record stays the new owner's.
	local players2 = { PlayerAdded = signal(), PlayerRemoving = signal(), list = {} }
	function players2:GetPlayers()
		return table.clone(self.list)
	end
	local services2 = table.clone(services)
	services2.Players = players2
	local server2Env = setmetatable({
		game = {
			GetService = function(_, name)
				return assert(services2[name], "unexpected service " .. name)
			end,
			BindToClose = function() end,
		},
		workspace = fakeWorkspace,
		task = fakeTask,
		os = env.os,
		require = env.require,
		print = function() end,
		warn = function() end,
	}, { __index = getfenv(1) })
	local chunk2 = assert(loadstring(sources.PlayerData, "PlayerData"))
	setfenv(chunk2, server2Env)
	local PlayerData2 = chunk2()
	spawnEnabled = false -- (Start's autosave loop would run forever under the instant fake spawn)
	PlayerData2.Start()
	spawnEnabled = true
	local function join2(userId)
		local attributes = {}
		local player = { UserId = userId, Parent = players2 }
		function player:GetAttribute(name)
			return attributes[name]
		end
		function player:SetAttribute(name, value)
			attributes[name] = value
		end
		function player:Kick(reason)
			self.KickReason = reason
		end
		table.insert(players2.list, player)
		players2.PlayerAdded:Fire(player)
		return player
	end
	local onA = join(140)
	table.insert(PlayerData.Edit(onA).Codes, "SERVERA")
	check(PlayerData.SaveNow(onA), "server A holds the save")
	local heldBy = record(140).Session and record(140).Session.Id
	local onB = join2(140)
	check(not PlayerData2.IsReady(onB) and onB.KickReason ~= nil, "server B can't load a save server A holds: the player is told and kicked there")
	check(record(140).Session.Id == heldBy and record(140).Codes[1] == "SERVERA", "...and B changed nothing in the record")
	check(PlayerData.SaveNow(onA) and record(140).Codes[1] == "SERVERA", "server A keeps saving")
	-- A stalls past its lease (no autosave renews it); B takes the expired lease over and saves.
	now += 200
	local onB2 = join2(140)
	check(PlayerData2.IsReady(onB2), "server B takes over a lease that expired")
	table.insert(PlayerData2.Edit(onB2).Codes, "SERVERB")
	check(PlayerData2.SaveNow(onB2), "...and saves")
	check(not PlayerData.IsReady(onA) and not PlayerData.SaveNow(onA), "server A stopped gameplay before its lease ran out, and can't save")
	PlayerData.AutosaveTick()
	check(onA.KickReason ~= nil, "...and its next autosave tick stops the session (the player is told and kicked)")
	check(record(140).Codes[2] == "SERVERB" and record(140).Session.Id ~= heldBy, "...and the record stays server B's")

	-- BeforeClose: the last word before the final save (the debug menu's Video section puts its changes back).
	local closing = {}
	PlayerData.BeforeClose(function(player, live)
		table.insert(closing, player.UserId)
		if player.UserId == 177 then
			table.clear(live.Codes)
			table.insert(live.Codes, "PUTBACK")
		end
	end)
	PlayerData.BeforeClose(function()
		error("a broken listener")
	end)
	local video = join(177)
	table.insert(PlayerData.Edit(video).Codes, "VIDEOONLY")
	leave(video)
	check(table.find(closing, 177) ~= nil and record(177).Codes[1] == "PUTBACK" and #record(177).Codes == 1,
		"BeforeClose runs before the final save, and what it changes is what's saved")
	check(record(177).Session == nil, "...a failing listener doesn't stop the save or the release")

	-- Shutdown saves everyone still here and releases their leases.
	local stayer = join(12)
	table.insert(PlayerData.Edit(stayer).Codes, "STAYER")
	closeCallback()
	check(record(12).Codes[1] == "STAYER" and record(12).Session == nil, "BindToClose saves and releases every session")

	return passed
end
