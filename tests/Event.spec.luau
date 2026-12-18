-- Spec for the Christmas event: EventConfig against docs/GAME_DESIGN.md ("Christmas event"), the pure rules
-- (src/replicated/EventRules.luau: dates, Present Blocks, the advent calendar), the holiday creatures (CreatureConfig,
-- BlockRules), the real AdventService and EventService against fakes, and the players' Santa hats (PlayerHats, on Instances
-- that never reach the world). Nothing real is touched.
-- Run: python tools/run_specs.py Event
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, "FAILED: " .. message)
		passed += 1
	end

	local DesignDoc = assert(loadstring(sources.DesignDoc))()
	local doc = DesignDoc.new(sources["GAME_DESIGN.md"])
	local EventConfig = assert(loadstring(sources.EventConfig))()
	local EventRules = assert(loadstring(sources.EventRules))()
	local CreatureConfig = assert(loadstring(sources.CreatureConfig))()
	local LayerConfig = assert(loadstring(sources.LayerConfig))()
	local X = EventConfig.Christmas
	local function utc(y, m, d, h, mi, sec)
		return DateTime.fromUniversalTime(y, m, d, h or 0, mi or 0, sec or 0).UnixTimestamp
	end

	-- The config matches the doc --------------------------------------------------------------------
	local values = {}
	for _, row in doc:Table({ "Christmas event", "Value" }) do
		values[row["Christmas event"]] = row.Value
	end
	check(values.Switch == "On until switched off" and X.DefaultOn == true and X.Start == nil and X.End == nil, "no dates: the event is on until switched off, as the doc says")
	check(math.abs(X.PresentBlock.Chance * 100 - DesignDoc.Number(values["Present Block chance"])) < 1e-9, "1 in 8 new blocks is a Present Block")
	local weights = {}
	for _, entry in X.PresentBlock.Creatures do
		weights[entry.Id] = entry.Weight
	end
	check(weights.GingerbreadPenguin == DesignDoc.Number(values["Gingerbread Penguin share"]) and weights.JingleReindeer == DesignDoc.Number(values["Jingle Reindeer share"]),
		"Penguin 75%, Reindeer 25% where both can appear")
	local holidayRows = doc:Table({ "Holiday creature", "Rarity" })
	check(#holidayRows == #CreatureConfig.HolidayCreatures and #holidayRows == 2, "two holiday creatures")
	for index, row in holidayRows do
		local creature = CreatureConfig.HolidayCreatures[index]
		check(creature.Id == DesignDoc.IdOf(row["Holiday creature"]) and creature.Name == row["Holiday creature"], row["Holiday creature"] .. "'s id and name")
		check(creature.Rarity == row.Rarity and creature.Look == row.Look and creature.Holiday == "Christmas", row["Holiday creature"] .. "'s rarity, look and event")
		check(LayerConfig.Get(creature.FirstLayer).Name == row["First found in"], row["Holiday creature"] .. " is first found in " .. row["First found in"])
	end
	local doorRows = doc:Table({ "Advent door", "Reward" })
	check(#doorRows == X.Advent.Days and #X.Advent.Doors == 25 and X.Advent.Month == 12, "25 doors, 1 to 25 December")
	local lastCrystals, comets, potions = 0, 0, 0
	for index, row in doorRows do
		local door = X.Advent.Doors[index]
		check(DesignDoc.Number(row["Advent door"]) == index, "door " .. index .. " in order")
		if door.Kind == "CrystalBundle" then
			check(string.find(row.Reward, "minutes of income", 1, true) and door.Seconds == DesignDoc.Number(row.Reward) * 60, `door {index}: {row.Reward}`)
			check(door.Seconds >= lastCrystals, `door {index}: crystals grow towards Christmas`)
			lastCrystals = door.Seconds
		elseif door.Kind == "LuckPotion" then
			potions += 1
			check(row.Reward == "A 15-minute Luck Potion" and door.Seconds == 15 * 60, `door {index}: {row.Reward}`)
		elseif door.Kind == "CometPower" then
			comets += 1
			check(string.find(row.Reward, "Comet Power", 1, true) and door.Seconds == DesignDoc.Number(row.Reward) * 60, `door {index}: {row.Reward}`)
		else
			check(door.Kind == "Pet" and door.CreatureId == "GingerbreadPenguin" and door.Golden == true and row.Reward == "A Golden Gingerbread Penguin", "door 25: a Golden Gingerbread Penguin")
		end
	end
	check(comets == 3 and potions == 3 and X.Advent.Doors[25].Kind == "Pet", "three Comet Power doors, three Luck Potions, the pet on the 25th")
	check(X.Advent.Minimum == 100, "a crystal door is worth at least 100 crystals")

	-- Dates -----------------------------------------------------------------------------------------
	check(EventRules.DayNumber("1970-01-01") == 0 and EventRules.DayNumber("2026-12-01") * 86400 == utc(2026, 12, 1), "day numbers are UTC days since 1970")
	for _, time in { utc(2026, 12, 1), utc(2027, 1, 6, 23, 59, 59), utc(2028, 2, 29, 12), utc(1999, 12, 31, 23, 59, 59) } do
		local date = EventRules.Date(time)
		local real = DateTime.fromUnixTimestamp(time):ToUniversalTime()
		check(date.Year == real.Year and date.Month == real.Month and date.Day == real.Day, `EventRules.Date matches DateTime for {real.Year}-{real.Month}-{real.Day}`)
	end
	check(not pcall(EventRules.DayNumber, "1/12/2026"), "an unreadable date is a config error")
	check(EventRules.StartTime == nil and EventRules.EndTime == nil, "no start or end time any more")
	check(EventRules.IsOn(X, nil) and EventRules.IsOn(X, "On") and not EventRules.IsOn(X, "Off"), "on until switched off; the switch decides")
	check(EventRules.IsOn(X, "Calendar") and not EventRules.IsOn({ DefaultOn = false }, nil), "an unknown saved state is the default")
	check(EventRules.LiveAttribute("Christmas") == "ChristmasOn", "published as the Workspace attribute ChristmasOn")

	-- Present Blocks ----------------------------------------------------------------------------------
	check(EventRules.WrapsBlock(X, 0.124) and not EventRules.WrapsBlock(X, 0.126), "a roll under 1/8 wraps the block")
	check(not EventRules.WrapsBlock(X, 0, true), "a Mythic Block bought with Robux is never a Present Block")
	check(not EventRules.WrapsBlock(X, 0, false, true), "...nor the first run's guaranteed Rare")
	for _, roll in { 0, 0.5, 0.99 } do
		check(EventRules.PresentCreature(X, 1, roll, CreatureConfig) == "GingerbreadPenguin" and EventRules.PresentCreature(X, 2, roll, CreatureConfig) == "GingerbreadPenguin",
			"in Fresh Snow and Blue Ice a Present Block always holds the Penguin")
	end
	check(EventRules.PresentCreature(X, 3, 0.74, CreatureConfig) == "GingerbreadPenguin" and EventRules.PresentCreature(X, 3, 0.76, CreatureConfig) == "JingleReindeer",
		"from Ancient Ice: Penguin 75%, Reindeer 25%")
	check(EventRules.PresentCreature(X, 6, 0.999, CreatureConfig) == "JingleReindeer", "...in every deeper layer too")
	local total = 0
	for _, entry in EventRules.PresentChance(X, 4, CreatureConfig) do
		total += entry.Chance
	end
	check(math.abs(total - X.PresentBlock.Chance) < 1e-9 and #EventRules.PresentChance(X, 1, CreatureConfig) == 1, "the chances shown add up to the Present Block chance")
	-- a player's first Present Block comes early (the doc's "once they have freed N creature(s)")
	local firstAfter = tonumber(string.match(sources["GAME_DESIGN.md"], "once they have freed (%d+) creatures? %(the tutorial's%)"))
	check(firstAfter ~= nil and X.PresentBlock.FirstAfterRescues == firstAfter, "the first Present Block comes after the doc's number of rescues (" .. tostring(firstAfter) .. ")")
	check(not EventRules.FirstPresentDue(X, 0, {}), "before any rescue (the tutorial's block): not yet")
	check(EventRules.FirstPresentDue(X, firstAfter, {}) and EventRules.FirstPresentDue(X, 40, { SnowBunny = 3 }), "after it, with no holiday creature found: the next block is a Present Block")
	check(not EventRules.FirstPresentDue(X, 40, { GingerbreadPenguin = 1 }) and not EventRules.FirstPresentDue(X, 40, { JingleReindeer = 2 }), "once a holiday creature is found: back to 1 in 8")
	check(EventRules.FirstPresentDue(X, 5, nil) and not EventRules.FirstPresentDue(X, "x", {}), "a missing Book counts as empty; a bad count as none")
	-- a simulated season: about 1 in 8, about 75/25
	local random = Random.new(7)
	local wrapped, reindeer = 0, 0
	for _ = 1, 40000 do
		if EventRules.WrapsBlock(X, random:NextNumber()) then
			wrapped += 1
			if EventRules.PresentCreature(X, 4, random:NextNumber(), CreatureConfig) == "JingleReindeer" then
				reindeer += 1
			end
		end
	end
	check(math.abs(wrapped / 40000 - 0.125) < 0.01 and math.abs(reindeer / wrapped - 0.25) < 0.03, "40,000 blocks: about 1 in 8 wrapped, about a quarter of those Reindeer")

	-- Holiday creatures: real pets, never in a normal block, outside the Book ----------------------------
	check(CreatureConfig.Get("GingerbreadPenguin").Rarity == "Rare" and CreatureConfig.Get("JingleReindeer").Rarity == "Epic", "Get finds the holiday creatures")
	check(CreatureConfig.IsHoliday("JingleReindeer") and not CreatureConfig.IsHoliday("SnowBunny"), "IsHoliday tells them apart")
	check(#CreatureConfig.Creatures == 22, "the main roster is still 22 creatures")
	for layer = 1, 6 do
		for _, creature in CreatureConfig.PoolForLayer(layer) do
			check(not creature.Holiday, `layer {layer}'s normal pool has no holiday creature`)
		end
	end
	check(CreatureConfig.HolidayBook.PickSkin == "CandyCane", "the Holiday tab gives the candy-cane skin")
	check(not CreatureConfig.HolidayBookComplete({ GingerbreadPenguin = 3 }) and CreatureConfig.HolidayBookComplete({ GingerbreadPenguin = 1, JingleReindeer = 2 })
		and not CreatureConfig.HolidayBookComplete(nil), "...once both are rescued")
	local blockModules = { CreatureConfig = CreatureConfig, LayerConfig = LayerConfig }
	for _, name in { "RebirthConfig", "LuckConfig", "LuckRules" } do
		local chunk = assert(loadstring(sources[name], name))
		setfenv(chunk, setmetatable({
			game = { GetService = function() return blockModules end },
			require = function(module) return module end,
		}, { __index = getfenv() }))
		blockModules[name] = chunk()
	end
	local BlockRules = assert(loadstring(sources.BlockRules))
	setfenv(BlockRules, setmetatable({
		game = { GetService = function() return blockModules end },
		require = function(module) return module end,
	}, { __index = getfenv() }))
	BlockRules = BlockRules()
	local guarantee = CreatureConfig.FirstRunGuarantee
	check(BlockRules.NeedsFirstRunGuarantee(0, 20, { GingerbreadPenguin = 1, SnowBunny = 4 }, guarantee) == "Rare",
		"a Gingerbread Penguin (Rare) doesn't stand in for the first run's guaranteed Rare")
	check(BlockRules.NeedsFirstRunGuarantee(0, 20, { PolarBearCub = 1 }, guarantee) == nil, "...a main-roster Rare does")
	for _ = 1, 50 do
		local creature = BlockRules.RollMythicBlock({ { Name = "Rare", Chance = 0.5 }, { Name = "Epic", Chance = 0.5 } }, math.random(), math.random())
		check(not creature.Holiday, "a Mythic Block never rolls a holiday creature")
	end

	-- The advent calendar's rules --------------------------------------------------------------------
	check(EventRules.AdventYear(X, utc(2026, 11, 29)) == 2026 and EventRules.AdventYear(X, utc(2027, 1, 20)) == 2026, "November and January belong to December 2026's calendar")
	check(EventRules.AdventYear(X, utc(2027, 6, 30, 23, 59, 59)) == 2026 and EventRules.AdventYear(X, utc(2027, 7, 1)) == 2027, "a new calendar from July")
	check(EventRules.AdventToday(X, utc(2026, 11, 30, 23)) == 0 and EventRules.AdventToday(X, utc(2026, 12, 1)) == 1, "no door before 1 December; door 1 on the 1st")
	check(EventRules.AdventToday(X, utc(2026, 12, 13, 23, 59)) == 13 and EventRules.AdventToday(X, utc(2026, 12, 25)) == 25, "one door a day")
	check(EventRules.AdventToday(X, utc(2026, 12, 31)) == 25 and EventRules.AdventToday(X, utc(2027, 3, 5)) == 25, "after the 25th every door is unlocked (missed ones still open)")
	check(EventRules.AdventToday(X, utc(2027, 8, 1)) == 0 and EventRules.AdventToday(X, utc(2027, 12, 2)) == 2, "left on into next year: next December's calendar, on its dates")
	check(EventRules.CanOpenDoor(X, {}, 5, 5) and EventRules.CanOpenDoor(X, {}, 2, 5), "today's door and a missed one open")
	local ok, why = EventRules.CanOpenDoor(X, {}, 6, 5)
	check(not ok and why == "Future", "a future door never opens early")
	ok, why = EventRules.CanOpenDoor(X, { 2, 5 }, 5, 5)
	check(not ok and why == "Opened", "a door opens once")
	for _, bad in { 0, 26, 2.5, -1, 0 / 0, "3", nil, {} } do
		ok, why = EventRules.CanOpenDoor(X, {}, bad, 25)
		check(not ok and why == "BadDay", "a door number that isn't 1-25 is refused: " .. tostring(bad))
	end
	check(EventRules.ReadyDoors(X, { 1, 3 }, 5) == 3 and EventRules.ReadyDoors(X, {}, 0) == 0 and EventRules.ReadyDoors(X, {}, 99) == 25, "doors ready = unlocked and not opened")
	local season = utc(2026, 12, 10)
	local clean = EventRules.CleanAdvent({ Year = 2026, Opened = { 3, 3, 1, 0, 26, 2.5, "4", 25 } }, X, season)
	check(clean.Year == 2026 and #clean.Opened == 3 and clean.Opened[1] == 1 and clean.Opened[2] == 3 and clean.Opened[3] == 25, "a saved calendar: repeats and days out of range drop, sorted")
	check(#EventRules.CleanAdvent({ Year = 2025, Opened = { 1, 2 } }, X, season).Opened == 0 and #EventRules.CleanAdvent(nil, X, season).Opened == 0, "another year's calendar (or none) starts empty")
	check(#EventRules.CleanAdvent({ Year = 2026, Opened = { 1, 2 } }, X, utc(2027, 1, 3)).Opened == 2, "in January the December calendar is kept")

	-- The real AdventService, against fakes ------------------------------------------------------------
	local modules = { CreatureConfig = CreatureConfig, EventConfig = EventConfig, EventRules = EventRules }
	local eventOn, now, clock, studioDay = false, utc(2026, 12, 5, 12), 1000, nil
	local dataOf, important, published = {}, 0, 0
	local comet, pets = {}, {}
	local given = {}
	modules.EventService = { IsOn = function(id) return id == "Christmas" and eventOn end, OnChanged = function() end }
	modules.PlayerData = {
		IsReady = function(player) return dataOf[player] ~= nil end,
		Edit = function(player) return dataOf[player] end,
		MarkImportant = function() important += 1 end,
		Publish = function() published += 1 end,
	}
	modules.IceCometService = { GivePower = function(player, seconds) comet[player] = (comet[player] or 0) + seconds end }
	-- (the make-room rules themselves are in tests/MakeRoom.spec.luau: here a full inventory just goes over the limit)
	local maxPets = CreatureConfig.Pets.InventorySize + CreatureConfig.Pets.OverLimit
	local function hasRoom(data)
		return #data.Pets < maxPets
	end
	modules.PetService = { HasRoom = hasRoom, Give = function(player, creatureId, golden)
		local data = dataOf[player]
		if not hasRoom(data) then
			return false
		end
		table.insert(data.Pets, { CreatureId = creatureId, Golden = golden })
		table.insert(pets, { player = player, creatureId = creatureId, golden = golden })
		return true
	end }
	modules.RobuxPerks = { BundleAmount = function(_, _, seconds) return seconds * 2 end } -- (2 crystals a second)
	local kinds = {}
	modules.PurchaseRewards = {
		Kinds = kinds,
		UNKNOWN_KIND = "This reward isn't available yet.",
		Give = function(player, product, context)
			table.insert(given, { product = product, context = context })
			local reward = product.Reward
			if reward.Kind == "CrystalBundle" then
				local amount = math.max(reward.Minimum or 0, modules.RobuxPerks.BundleAmount(player, nil, reward.Seconds))
				dataOf[player].Crystals += amount
				return `{amount} crystals`
			end
			local kind = kinds[reward.Kind]
			local can, problem = kind.CanGive(player, reward, context)
			if not can then
				return nil, problem
			end
			return kind.Give(player, reward, context)
		end,
	}
	local workspaceAttributes = {}
	local fakeWorkspace = {
		GetAttribute = function(_, name) return if name == "StudioAdventDay" then studioDay else workspaceAttributes[name] end,
		GetAttributeChangedSignal = function() return { Connect = function() end } end,
	}
	local chunk = assert(loadstring(sources.AdventService, "AdventService"))
	setfenv(chunk, setmetatable({
		game = { GetService = function(_, name)
			if name == "ReplicatedStorage" then
				return modules
			elseif name == "Workspace" then
				return fakeWorkspace
			elseif name == "RunService" then
				return { IsStudio = function() return true end }
			elseif name == "Players" then
				return { GetPlayers = function() return {} end, PlayerAdded = { Connect = function() end }, PlayerRemoving = { Connect = function() end } }
			end
			error("unexpected service " .. name)
		end },
		script = { Parent = modules },
		require = function(module) return module end,
		os = { time = function() return now end, clock = function() return clock end },
		print = function() end,
	}, { __index = getfenv() }))
	local AdventService = chunk()
	check(type(kinds.CometPower) == "table" and type(kinds.Pet) == "table", "AdventService registers the CometPower and Pet reward kinds")
	local me = { Name = "Elf", UserId = 9 }
	local function open(day)
		clock += 1
		return AdventService.Open(me, day)
	end
	local reply = open(1)
	check(not reply.ok, "no data yet: refused")
	dataOf[me] = { Crystals = 0, Pets = {}, Advent = { Year = 2026, Opened = {} } }
	reply = open(1)
	check(not reply.ok and reply.message == "The advent calendar is closed." and #given == 0, "the event off: the calendar is closed")
	eventOn = true
	check(AdventService.Today() == 5, "on 5 December, five doors are unlocked")
	reply = open(1)
	check(reply.ok and dataOf[me].Crystals == 600 and dataOf[me].Advent.Opened[1] == 1, "door 1: 5 minutes of income (600 crystals at 2 a second), recorded")
	check(reply.Reward.Kind == "Crystals" and reply.Reward.Amount == 600 and reply.Day == 1, "...and the reply says what came out, for the reveal")
	check(given[1].product.Key == "Advent1" and given[1].context.Source == "Advent" and given[1].context.Sku == "Advent1", "...through PurchaseRewards, as Advent<day> (analytics source Advent)")
	check(important >= 1 and published >= 1, "...an important save is asked for")
	reply = open(1)
	check(not reply.ok and reply.message == "You opened that door already." and dataOf[me].Crystals == 600, "a door pays once")
	reply = open(6)
	check(not reply.ok and string.find(reply.message, "6 December", 1, true) ~= nil and #dataOf[me].Advent.Opened == 1, "a future door is refused")
	for _, bad in { 0, 26, "1", 1.5, {} } do
		reply = open(bad)
		check(not reply.ok and reply.message == "There's no such door.", "a door number from a client that isn't 1-25 is refused")
	end
	-- an exploiter's door numbers: NaN, infinities, negatives, huge, nothing, a boolean: refused, nothing saved or given
	local savesBefore, givenBefore, crystalsBefore = important, #given, dataOf[me].Crystals
	for _, bad in { 0 / 0, math.huge, -math.huge, -1, 1e308, -0.5, true } do
		reply = open(bad)
		check(not reply.ok and reply.message == "There's no such door.", "a junk door number (" .. tostring(bad) .. ") is refused")
	end
	reply = open(nil)
	check(not reply.ok, "no door number at all is refused")
	check(important == savesBefore and #given == givenBefore and dataOf[me].Crystals == crystalsBefore and #dataOf[me].Advent.Opened == 1,
		"...and none of them saved, gave or opened anything")
	for _ = 1, 20 do -- (a burst of requests: all but the first refused by the rate limit)
		AdventService.Open(me, 2)
	end
	check(not table.find(dataOf[me].Advent.Opened, 2) or #given == givenBefore + 1, "a burst of requests opens a door at most once")
	clock -= 0.1
	reply = AdventService.Open(me, 2)
	check(not reply.ok and reply.message == "One door at a time!", "requests closer than 0.4 s apart are refused")
	reply = open(3)
	check(reply.ok and table.find(dataOf[me].Advent.Opened, 3) ~= nil, "a missed door (3, on the 5th) still opens")
	studioDay = 25
	check(AdventService.Today() == 25, "Studio: StudioAdventDay pretends the date")
	reply = open(6)
	check(reply.ok and comet[me] == 600 and reply.Reward.Kind == "CometPower", "door 6: 10 minutes of Comet Power")
	dataOf[me].Crystals = 0
	modules.RobuxPerks.BundleAmount = function() return 3 end -- (a brand-new player's income)
	reply = open(2)
	check(reply.ok and dataOf[me].Crystals == 100, "a crystal door pays at least 100 crystals")
	for _ = 1, maxPets do
		table.insert(dataOf[me].Pets, { CreatureId = "SnowBunny", Locked = true })
	end
	reply = open(25)
	check(not reply.ok and string.find(reply.message, "Too many pets", 1, true) ~= nil and not table.find(dataOf[me].Advent.Opened, 25),
		"door 25 past the over-limit allowance (55 pets, none to make room): refused, the door stays closed")
	for _ = 1, CreatureConfig.Pets.OverLimit do
		table.remove(dataOf[me].Pets)
	end
	reply = open(25)
	check(reply.ok and #dataOf[me].Pets == CreatureConfig.Pets.InventorySize + 1, "a full inventory (50) no longer refuses the pet door")
	check(reply.ok and pets[1].creatureId == "GingerbreadPenguin" and pets[1].golden == true and table.find(dataOf[me].Advent.Opened, 25) ~= nil, "door 25: a Golden Gingerbread Penguin")
	check(AdventService.Reset(me) == 5 and #dataOf[me].Advent.Opened == 0, "debug: every door closes again")
	eventOn = false
	check(AdventService.Today() == 0, "the event off: no door unlocked")

	-- The real EventService, against fakes (Studio: nothing saved or sent) ------------------------------
	local attributes, changes = {}, {}
	local chunk2 = assert(loadstring(sources.EventService, "EventService"))
	now = utc(2026, 11, 20)
	setfenv(chunk2, setmetatable({
		game = { GetService = function(_, name)
			if name == "ReplicatedStorage" then
				return modules
			elseif name == "Workspace" then
				return { SetAttribute = function(_, key, value) attributes[key] = value end }
			elseif name == "RunService" then
				return { IsStudio = function() return true end }
			end
			return {} -- (DataStoreService, MessagingService, HttpService: never used in Studio)
		end },
		os = { time = function() return now end, clock = os.clock },
		task = { spawn = function(f, ...) if select("#", ...) > 0 then f(...) end end, wait = function() end },
		print = function() end,
		require = function(module) return module end,
	}, { __index = getfenv() }))
	local EventService = chunk2()
	EventService.OnChanged(function(id, on)
		table.insert(changes, { id = id, on = on })
	end)
	EventService.Start()
	check(EventService.IsOn("Christmas") and attributes.ChristmasOn == true, "20 November, nothing switched: on, published as ChristmasOn = true")
	EventService.SetHere("Christmas", "Off")
	check(not EventService.IsOn("Christmas") and attributes.ChristmasOn == false and changes[#changes].on == false, "the debug switch turns it off, and every listener hears")
	now = utc(2026, 12, 2)
	EventService.SetHere("Christmas", "Off")
	check(not EventService.IsOn("Christmas") and #changes == 2, "the date never switches it back on")
	local ok2, note = EventService.SetEverywhere("Christmas", "On")
	check(ok2 and string.find(note, "Studio", 1, true) ~= nil and EventService.IsOn("Christmas"), "the admin switch in Studio: this server only, nothing saved or sent")
	check(not EventService.SetHere("Easter", "On") and not EventService.SetHere("Christmas", "Maybe") and not EventService.SetHere("Christmas", "Calendar"), "an unknown event or state is refused (no Calendar any more)")


	-- Santa hats on players (the real PlayerHats, on real Instances that never reach the world) -----------------
	local SantaHatShape = assert(loadstring(sources.SantaHatShape))()
	local hatModules = { EventConfig = EventConfig, SantaHatShape = SantaHatShape }
	local hatsOn, hatsListener = true, nil
	local hatEvents = {
		IsOn = function(id) return id == "Christmas" and hatsOn end,
		OnChanged = function(callback) hatsListener = callback end,
	}
	local function signal()
		local list = {}
		return {
			Connect = function(_, f) table.insert(list, f) end,
			Fire = function(_, ...) for _, f in list do f(...) end end,
		}
	end
	local made = {}
	-- an avatar: a head (R15: a 1.2-stud head; R6: a 2x1x1 head drawn by its mesh), its HatAttachment and face
	local function avatar(kind, scale, withFace)
		local model = Instance.new("Model")
		model.Name = "Avatar" .. kind
		local head = Instance.new("Part")
		head.Name = "Head"
		head.Anchored = true
		head.Size = (if kind == "R6" then Vector3.new(2, 1, 1) else Vector3.new(1.2, 1.2, 1.2)) * scale
		if kind == "R6" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Head
			mesh.Scale = Vector3.new(1.25, 1.25, 1.25) * scale
			mesh.Parent = head
		end
		head.CFrame = CFrame.new(0, 50, 0)
		head.Parent = model
		local top = Instance.new("Attachment")
		top.Name = "HatAttachment"
		top.Position = Vector3.new(0, 0.6 * scale, 0)
		top.Parent = head
		if withFace ~= false then
			local face = Instance.new("Attachment")
			face.Name = "FaceFrontAttachment"
			face.Position = Vector3.new(0, 0, -0.6 * scale)
			face.Parent = head
		end
		table.insert(made, model)
		return model, head
	end
	-- an accessory on the head: a Handle box at an offset from the head, with a Decal and a PointLight (so the checks see
	-- every kind of thing a hat could have hidden), attached by the named attachment (or none)
	local function wear(model, head, accessoryType, size, offset, attachmentName, layered)
		local accessory = Instance.new("Accessory")
		accessory.Name = "Own" .. accessoryType.Name
		accessory.AccessoryType = accessoryType
		local handle = Instance.new(if layered then "MeshPart" else "Part") -- (a layered accessory's handle is a MeshPart)
		handle.Name = "Handle"
		handle.Anchored = true
		handle.Size = size
		handle.CFrame = head.CFrame * CFrame.new(offset)
		handle.Parent = accessory
		local decal = Instance.new("Decal")
		decal.Parent = handle
		local light = Instance.new("PointLight")
		light.Parent = handle
		if attachmentName then
			local attachment = Instance.new("Attachment")
			attachment.Name = attachmentName
			attachment.Parent = handle
		end
		if layered then
			Instance.new("WrapLayer").Parent = handle -- (3D clothing: layered hair)
		end
		accessory.Parent = model
		return accessory, handle, decal
	end
	local function santaOf(model)
		local hat = model:FindFirstChild("SantaHat")
		return if hat and hat:IsA("Accessory") and hat:GetAttribute("SantaHat") == true then hat else nil
	end
	local function heightOf(head, part)
		return head.CFrame:PointToObjectSpace(part.Position).Y
	end
	-- everything an avatar (or pet) has, our Santa hat aside (an avatar's: the Accessory with our attribute; a pet's: the
	-- Model SantaHat): each instance's parent, name, transparency, enabled, size and number of attributes
	local function ourHat(model)
		local hat = model:FindFirstChild("SantaHat")
		return if hat and (hat:GetAttribute("SantaHat") == true or hat:IsA("Model")) then hat else nil
	end
	local function snapshot(model)
		local list = {}
		local hat = ourHat(model)
		for _, item in model:GetDescendants() do
			if hat and (item == hat or item:IsDescendantOf(hat)) then
				continue
			end
			local any = item :: any
			local attributes = 0
			for _ in item:GetAttributes() do
				attributes += 1
			end
			list[item] = {
				Parent = item.Parent,
				Name = item.Name,
				Transparency = if item:IsA("BasePart") or item:IsA("Decal") then any.Transparency else nil,
				Modifier = if item:IsA("BasePart") then any.LocalTransparencyModifier else nil,
				Size = if item:IsA("BasePart") then any.Size else nil,
				Enabled = if item:IsA("Light") then any.Enabled else nil,
				Attributes = attributes,
			}
		end
		return list
	end
	-- nothing removed, hidden or changed: the same instances, each with the same values
	local function untouched(model, before)
		local after = snapshot(model)
		for item, was in before do
			local now = after[item]
			if not now then
				return false, item.Name .. " was removed"
			end
			for key, value in was do
				if now[key] ~= value then
					return false, `{item.Name}'s {key} changed`
				end
			end
		end
		for item in after do
			if not before[item] then
				return false, item.Name .. " was added to the avatar's own things"
			end
		end
		return true, ""
	end
	local respawned = signal()
	local playerOne = { Name = "Hatter", CharacterAdded = respawned, HasAppearanceLoaded = function() return true end }
	-- the live bug: a short hair that is a Hat-type accessory (attached at the HairAttachment), and glasses
	local first, firstHead = avatar("R15", 1)
	local _, hatHair, hatHairDecal = wear(first, firstHead, Enum.AccessoryType.Hat, Vector3.new(1.3, 0.4, 1.3), Vector3.new(0, 0.35, 0), "HairAttachment") -- (short: no higher than the head)
	local _, glasses = wear(first, firstHead, Enum.AccessoryType.Face, Vector3.new(1, 0.3, 0.2), Vector3.new(0, 0.1, -0.6), "FaceFrontAttachment")
	local firstBefore = snapshot(first)
	playerOne.Character = first
	local hatChunk = assert(loadstring(sources.PlayerHats, "PlayerHats"))
	setfenv(hatChunk, setmetatable({
		game = { GetService = function(_, name)
			if name == "ReplicatedStorage" then
				return hatModules
			elseif name == "Players" then
				return { PlayerAdded = signal(), GetPlayers = function() return { playerOne } end }
			end
			error("unexpected service " .. name)
		end },
		script = { Parent = { EventService = hatEvents } },
		require = function(module) return module end,
		print = function() end,
	}, { __index = getfenv() }))
	local PlayerHats = hatChunk()
	PlayerHats.Start()
	local santa = santaOf(first)
	check(santa ~= nil and #santa:GetChildren() == #SantaHatShape.PlayerPieces(1), "the event on: the avatar wears a Santa hat as an Accessory (every piece of the players' hat)")
	local same, why = untouched(first, firstBefore)
	check(same and hatHair.Transparency == 0 and hatHairDecal.Transparency == 0 and glasses.Transparency == 0,
		"the Santa hat never removes an accessory: a Hat-type hair and the glasses stay exactly as they were (" .. why .. ")")
	local hatTop, rimWidth = -math.huge, santa.Handle.Size.X
	for _, part in santa:GetChildren() do
		local top = firstHead.CFrame:PointToObjectSpace(part.Position).Y + part.Size.Magnitude / 2
		hatTop = math.max(hatTop, top)
	end
	check(math.abs(santa.Handle.Size.Z - rimWidth) < 0.01 and santa.Handle.Size.Y < rimWidth * 0.5,
		"...a round rim (as deep as wide, and flat)")
	check(hatTop - 0.6 < rimWidth * 1.3, "...about a head tall, not a tower (top " .. string.format("%.2f", hatTop - 0.6) .. " over the head)")
	local handle = santa:FindFirstChild("Handle")
	local weld = handle and handle:FindFirstChild("AccessoryWeld")
	check(weld ~= nil and weld.Part0 == handle and weld.Part1 == firstHead, "...welded to the head")
	local rimHeight = heightOf(firstHead, handle)
	check(rimHeight > 0.4 and rimHeight < 1.1, "...its rim on the top of the head (" .. string.format("%.2f", rimHeight) .. ")")
	check(math.abs(handle.Size.X - 1.2 * X.PlayerHat.RimWidth * X.PlayerHat.AnyHairWiden) < 0.05, "...the rim fitted to the head's width (a 1.2-stud head, a little wider over its short hair)")
	local solid = 0
	for _, part in santa:GetDescendants() do
		if part:IsA("BasePart") and (part.CanCollide or part.CanQuery or part.CanTouch or not part.Massless) then
			solid += 1
		end
	end
	check(solid == 0, "every box of the hat is massless and collides with nothing")
	PlayerHats.Dress(first, true)
	local count = 0
	for _, child in first:GetChildren() do
		if child.Name == "SantaHat" then
			count += 1
		end
	end
	check(count == 1, "dressing twice still gives one hat")

	-- every kind of avatar: dressed, undressed and dressed again, nothing of its own is ever removed or changed
	local kinds = {}
	local function kind(name, model, head, wantHat)
		table.insert(kinds, { Name = name, Model = model, Head = head, WantHat = wantHat, Before = snapshot(model) })
	end
	local bald, baldHead = avatar("R15", 1)
	kind("bald", bald, baldHead, true)
	local layered, layeredHead = avatar("R15", 1)
	wear(layered, layeredHead, Enum.AccessoryType.Hair, Vector3.new(1.6, 0.9, 1.6), Vector3.new(0, 0.45, 0.1), "HairAttachment", true)
	kind("layered (3D clothing) hair", layered, layeredHead, true)
	local hatter, hatterHead = avatar("R15", 1)
	wear(hatter, hatterHead, Enum.AccessoryType.Hair, Vector3.new(1.3, 0.4, 1.3), Vector3.new(0, 0.35, 0), "HairAttachment")
	wear(hatter, hatterHead, Enum.AccessoryType.Hat, Vector3.new(1.6, 0.8, 1.6), Vector3.new(0, 0.9, 0), "HatAttachment")
	kind("hair and a hat of its own", hatter, hatterHead, false)
	local cap, capHead = avatar("R15", 1)
	wear(cap, capHead, Enum.AccessoryType.Unknown, Vector3.new(1.3, 0.5, 1.4), Vector3.new(0, 0.6, 0), "HatAttachment") -- (an old catalog hat: no type)
	kind("an untyped hat", cap, capHead, false)
	local tall, tallHead = avatar("R15", 1)
	wear(tall, tallHead, Enum.AccessoryType.Hat, Vector3.new(1.4, 4, 1.4), Vector3.new(0, 1.8, 0), "HairAttachment") -- (rises 2.4 over the head)
	kind("hair too tall to sit on", tall, tallHead, false)
	local wide, wideHead = avatar("R15", 1)
	wear(wide, wideHead, Enum.AccessoryType.Hair, Vector3.new(3, 0.8, 3), Vector3.new(0, 0.5, 0), "HairAttachment")
	kind("hair too wide to sit on", wide, wideHead, false)
	local ownNamed, ownNamedHead = avatar("R15", 1)
	local namedSanta = wear(ownNamed, ownNamedHead, Enum.AccessoryType.Hat, Vector3.new(1.3, 0.8, 1.3), Vector3.new(0, 0.9, 0), "HatAttachment")
	namedSanta.Name = "SantaHat" -- (a catalog Santa hat of the avatar's own, without our attribute)
	kind("its own catalog Santa hat", ownNamed, ownNamedHead, false)
	local r6Cap, r6CapHead = avatar("R6", 1)
	wear(r6Cap, r6CapHead, Enum.AccessoryType.Hat, Vector3.new(0.6, 0.2, 0.6), Vector3.new(0, 0.2, 0), "HatAttachment") -- (drawn by its mesh's scale: its box is below the head's top)
	kind("R6 with a beanie drawn by its mesh's scale (worn at the HatAttachment)", r6Cap, r6CapHead, false)
	local r6Hair, r6HairHead = avatar("R6", 1)
	wear(r6Hair, r6HairHead, Enum.AccessoryType.Hat, Vector3.new(1.2, 0.5, 1.2), Vector3.new(0, 0.4, 0), "HairAttachment")
	kind("R6 with a Hat-type hair", r6Hair, r6HairHead, true)
	for round = 1, 3 do
		for _, entry in kinds do
			PlayerHats.Dress(entry.Model, round ~= 2)
		end
	end
	for _, entry in kinds do
		local ok, reason = untouched(entry.Model, entry.Before)
		check(ok, `the Santa hat never removes an accessory: {entry.Name}, nothing removed, hidden or changed ({reason})`)
		local fit = PlayerHats.Fit(entry.Model)
		check((santaOf(entry.Model) ~= nil) == entry.WantHat and (fit.Skip == nil) == entry.WantHat,
			`{entry.Name}: {if entry.WantHat then "wears the Santa hat" else "gets none (" .. tostring(fit.Skip) .. ")"}`)
	end
	check(ownNamed:FindFirstChild("SantaHat") == namedSanta and namedSanta.Parent == ownNamed, "...and its own accessory called SantaHat is never taken off")
	local layeredHat = santaOf(layered)
	check(layeredHat and heightOf(layeredHead, layeredHat.Handle) > heightOf(baldHead, santaOf(bald).Handle) + 0.1,
		"layered hair: the hat sits up on the hair")

	-- R6 (with and without its face attachment), a big head, big hair, hair hanging behind
	local r6 = avatar("R6", 1)
	PlayerHats.Dress(r6, true)
	check(santaOf(r6) ~= nil and math.abs(santaOf(r6).Handle.Size.X - 1.2 * X.PlayerHat.RimWidth) < 0.05, "R6: the hat fits the 1.2-stud head (from its face attachment)")
	local r6Bare = avatar("R6", 1, false)
	PlayerHats.Dress(r6Bare, true)
	check(santaOf(r6Bare) ~= nil and math.abs(santaOf(r6Bare).Handle.Size.X - 1.25 * X.PlayerHat.RimWidth) < 0.05, "R6 without a face attachment: from its head mesh (1.25 studs)")
	local big = avatar("R15", 2)
	PlayerHats.Dress(big, true)
	check(santaOf(big) ~= nil and math.abs(santaOf(big).Handle.Size.X - 2.4 * X.PlayerHat.RimWidth) < 0.1, "a head twice as big gets a hat twice as big")
	local plain, plainHead = avatar("R15", 1)
	PlayerHats.Dress(plain, true)
	local plainY = heightOf(plainHead, santaOf(plain).Handle)
	local bushy, bushyHead = avatar("R15", 1)
	wear(bushy, bushyHead, Enum.AccessoryType.Hair, Vector3.new(2.4, 2, 2.4), Vector3.new(0, 1, 0), "HairAttachment") -- (rises 1.4 over the head)
	PlayerHats.Dress(bushy, true)
	local bushyHat = santaOf(bushy)
	local lift = heightOf(bushyHead, bushyHat.Handle) - plainY
	check(lift > 0.5 and lift < 1.2 * X.PlayerHat.MaxLift + 0.01, "big hair: the hat sits up on the hair, not inside it (lifted " .. string.format("%.2f", lift) .. ")")
	check(bushyHat.Handle.Size.X > santaOf(plain).Handle.Size.X * 1.2, "...and widens to it")
	local ponytail, ponyHead = avatar("R15", 1)
	wear(ponytail, ponyHead, Enum.AccessoryType.Hair, Vector3.new(0.6, 2, 0.6), Vector3.new(0, 0, 1.6), "HairAttachment") -- (hangs behind)
	PlayerHats.Dress(ponytail, true)
	local ponyLift = heightOf(ponyHead, santaOf(ponytail).Handle) - plainY
	check(ponyLift > 0.1 and ponyLift < 1.2 * X.PlayerHat.AnyHairLift + 0.06, "hair hanging behind the head lifts the hat no more than any hair does (" .. string.format("%.2f", ponyLift) .. ")")
	local headless = Instance.new("Model")
	check(PlayerHats.Fit(headless) == nil, "no head: no fit")
	PlayerHats.Dress(headless, true)
	PlayerHats.Dress(nil, true)
	check(#headless:GetChildren() == 0, "...and no hat (nothing breaks)")
	headless:Destroy()

	-- a hat put on later: the Santa hat comes off (the hat itself untouched); taken off again, the Santa hat is back
	local lateHat, lateHandle = wear(first, firstHead, Enum.AccessoryType.Hat, Vector3.new(1, 1, 1), Vector3.new(0, 1, 0), "HatAttachment")
	task.wait(0.7)
	check(santaOf(first) == nil and lateHandle.Transparency == 0 and lateHat.Parent == first, "a hat put on later: the Santa hat makes way, the hat itself untouched")
	lateHat.Parent = nil
	task.wait(0.7)
	check(santaOf(first) ~= nil, "...taken off again: the Santa hat is back")
	lateHat:Destroy()

	-- the event switched off and on, and respawns
	hatsListener("Easter", false)
	check(santaOf(first) ~= nil, "another event switching doesn't touch the hats")
	hatsOn = false
	hatsListener("Christmas", false)
	local offSame, offWhy = untouched(first, firstBefore)
	check(santaOf(first) == nil and offSame, "the event off: the Santa hat is gone, the avatar exactly as it was (" .. offWhy .. ")")
	local again = avatar("R15", 1)
	playerOne.Character = again
	respawned:Fire(again)
	check(santaOf(again) == nil, "a respawn with the event off: no hat")
	hatsOn = true
	hatsListener("Christmas", true)
	check(santaOf(again) ~= nil, "the event on again: the hat goes back on")
	local third = avatar("R15", 1)
	playerOne.Character = third
	respawned:Fire(third)
	check(santaOf(third) ~= nil, "after a respawn the new avatar wears it again")

	-- the pets' Santa hats (SantaHat, client): put on and taken off, nothing of the pet's own is touched
	local petHatChunk = assert(loadstring(sources.SantaHat, "SantaHat"))
	setfenv(petHatChunk, setmetatable({
		game = { GetService = function(_, name)
			if name == "ReplicatedStorage" then
				return { EventRules = EventRules, SantaHatShape = SantaHatShape }
			end
			error("unexpected service " .. name)
		end },
		script = { Parent = {} },
		require = function(module) return module end,
	}, { __index = getfenv() }))
	local PetHat = petHatChunk()
	local pet = Instance.new("Model")
	pet.Name = "Pet"
	table.insert(made, pet)
	local bone = Instance.new("Part")
	bone.Name = "B_head"
	bone.Size = Vector3.new(0.2, 0.2, 0.2)
	bone.Transparency = 1
	bone.Anchored = true
	bone.Parent = pet
	for name, box in { Skull = { Vector3.new(1, 0.8, 1), Vector3.new(0, 0.4, 0) }, EarLeft = { Vector3.new(0.2, 0.5, 0.2), Vector3.new(-0.5, 0.9, 0) }, Tuft = { Vector3.new(0.3, 0.2, 0.3), Vector3.new(0, 0.9, 0) } } do
		local part = Instance.new("Part")
		part.Name = name
		part.Size = box[1]
		part.CFrame = bone.CFrame * CFrame.new(box[2])
		local petWeld = Instance.new("Weld")
		petWeld.Part0 = bone
		petWeld.Part1 = part
		petWeld.C0 = CFrame.new(box[2])
		petWeld.Parent = part
		Instance.new("Decal").Parent = part
		part.Parent = pet
	end
	local petBefore = snapshot(pet)
	local petHat = PetHat.Wear(pet, "SnowBunny")
	local petSame, petWhy = untouched(pet, petBefore)
	check(petHat ~= nil and petHat.Parent == pet and petSame, "a pet's Santa hat is only added: every part of the pet stays as it was (" .. petWhy .. ")")
	PetHat.Wear(pet, "SnowBunny")
	PetHat.Remove(pet)
	local removedSame, removedWhy = untouched(pet, petBefore)
	check(pet:FindFirstChild("SantaHat") == nil and removedSame, "...worn again and taken off: only its own hat goes, the pet exactly as it was (" .. removedWhy .. ")")

	for _, model in made do
		model:Destroy()
	end

	return passed
end
