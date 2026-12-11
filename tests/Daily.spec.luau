-- Daily spec: the 7-day daily rewards calendar and the exclusive tools (DailyConfig, DailyRules, DailyService,
-- EconomyRules' exclusive tools; docs/GAME_DESIGN.md "Daily rewards"). The rules for real; the service with fake rewards.
-- Run: python tools/run_specs.py Daily
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end

	local replicated = {}
	local function loadShared(name)
		local chunk = assert(loadstring(sources[name], name))
		setfenv(chunk, setmetatable({
			game = { GetService = function()
				return replicated
			end },
			script = { Parent = replicated },
			require = function(module)
				return module
			end,
		}, { __index = getfenv(1) }))
		replicated[name] = chunk()
		return replicated[name]
	end
	for _, name in { "NumberFormat", "BuildingConfig", "CreatureConfig", "LayerConfig", "UpgradeConfig", "RebirthConfig", "LuckConfig",
		"LuckRules", "VariantConfig", "VariantRules", "TitleConfig", "TitleRules", "DailyConfig", "DailyRules", "EconomyRules" } do
		loadShared(name)
	end
	local DailyConfig, DailyRules, EconomyRules, UpgradeConfig = replicated.DailyConfig, replicated.DailyRules, replicated.EconomyRules, replicated.UpgradeConfig

	-- The calendar's days, as the design says ----------------------------------------------------------
	local days = DailyConfig.Days
	check(#days == 7, "seven days")
	local function kinds(entry)
		local list = {}
		for _, reward in entry.Rewards do
			table.insert(list, reward.Kind .. ":" .. tostring(reward.Minutes or reward.Count or reward.Id))
		end
		return table.concat(list, ",")
	end
	check(kinds(days[1]) == "Crystals:5", "day 1: 5 minutes of income")
	check(kinds(days[2]) == "LuckPotion:15", "day 2: a 15-minute Luck Potion")
	check(kinds(days[3]) == "Crystals:15", "day 3: 15 minutes of income")
	check(kinds(days[4]) == "CometPower:10", "day 4: 10 minutes of Comet Power")
	check(kinds(days[5]) == "Crystals:30,LuckPotion:15", "day 5: 30 minutes of income and a 15-minute Luck Potion")
	check(kinds(days[6]) == "ExclusiveTool:FrostfangTwinblade", "day 6: the Frostfang Twinblade")
	check(kinds(days[7]) == "ExclusiveTool:AuroraScythe,MythicBlock:1", "day 7: the Aurora Scythe and a free Mythic Block")
	check(kinds(days[6].Repeat) == "MythicBlock:1,LuckPotion:30", "day 6 after the first week: a Mythic Block and a 30-minute Luck Potion")
	check(kinds(days[7].Repeat) == "MythicBlock:3", "day 7 after the first week: Mythic Block x3")
	check(days[6].Style == "Frost" and days[7].Style == "Aurora" and days[7].Tag == "Limited!" and days[7].Name == "AURORA SCYTHE",
		"day 6 is the frosty tile; day 7 the tall aurora tile, Limited!, its name at the bottom")
	local Icons = loadShared("UITheme").Icons
	for day, entry in days do
		for _, shown in { entry, entry.Repeat } do
			check(Icons[shown.Picture] ~= nil and (shown.Badge == nil or Icons[shown.Badge] ~= nil), `day {day}: its pictures are uploaded icons`)
		end
		check(entry.Picture ~= "LuckPotion" and entry.Badge ~= "LuckPotion", `day {day}: never the boxed shop thumbnail (the tiles use the cut-out)`)
		check(type(entry.Title) == "string" and #entry.Title > 0 and type(entry.Picture) == "string", `day {day} has a title and a picture`)
		for _, reward in entry.Rewards do
			if reward.Kind == "ExclusiveTool" then
				check(UpgradeConfig.ExclusiveById[reward.Id] ~= nil, `day {day}'s tool {reward.Id} is an exclusive tool`)
			end
		end
	end

	-- One claim per UTC day; missing days never resets ------------------------------------------------
	check(DailyRules.Today(86400 * 20000) == 20000 and DailyRules.Today(86400 * 20001 - 1) == 20000, "a day is a UTC day")
	check(DailyRules.SecondsLeft(86400 * 20000 + 3600) == 82800, "the countdown runs to the next UTC midnight")
	local daily = DailyRules.New()
	local today = 20000
	local ok, day, weeks = DailyRules.Claim(daily, today)
	check(ok and day == 1 and weeks == 0 and daily.Day == 2 and daily.LastClaim == today, "a new player claims day 1")
	check(not DailyRules.Claim(daily, today) and daily.Day == 2, "a second claim the same UTC day is refused")
	ok, day = DailyRules.Claim(daily, today + 1)
	check(ok and day == 2, "the next UTC day: day 2")
	ok, day = DailyRules.Claim(daily, today + 9)
	check(ok and day == 3 and daily.Day == 4, "a week missed: the streak goes on (day 3), never back to day 1")
	for offset = 10, 13 do
		DailyRules.Claim(daily, today + offset)
	end
	check(daily.Day == 1 and daily.Weeks == 1, "after day 7: a new week starts at day 1, one week done")
	local view = DailyRules.View(daily, today + 13)
	check(view.Claimed == 7 and view.Ready == nil and view.Weeks == 0, "day 7 claimed today: the whole first week shows checked until tomorrow")
	view = DailyRules.View(daily, today + 14)
	check(view.Claimed == 0 and view.Ready == 1 and view.Weeks == 1, "the next day: week 2, day 1 ready")
	view = DailyRules.View({ Day = 4, LastClaim = today, Weeks = 0 }, today)
	check(view.Claimed == 3 and view.Ready == nil, "mid-week, claimed today: days 1-3 checked, nothing ready")
	check(DailyRules.FunnelStep({ Day = 4, LastClaim = 0, Weeks = 0 }) == 3 and DailyRules.FunnelStep({ Day = 2, LastClaim = 0, Weeks = 1 }) == 7,
		"the DailyStreak funnel: the first week's days claimed")

	-- Week 2's rewards, and a tool already owned
	check(DailyRules.Entry(6, 0, {}) == days[6] and DailyRules.Entry(6, 1, {}) == days[6].Repeat, "day 6: the Twinblade in week 1, the repeat after")
	check(DailyRules.Entry(7, 3, {}) == days[7].Repeat, "day 7 after the first week: Mythic Block x3")
	check(DailyRules.Entry(6, 0, { FrostfangTwinblade = true }) == days[6].Repeat, "a tool already owned: its day gives the repeat")
	check(DailyRules.Entry(3, 5, {}) == days[3], "days 1-5 are the same every week")

	-- Saves
	check(DailyRules.Clean(nil).Day == 1, "no saved calendar: a new one")
	for _, broken in { "x", { Day = 0, LastClaim = 0, Weeks = 0 }, { Day = 8, LastClaim = 0, Weeks = 0 }, { Day = 1, LastClaim = 1.5, Weeks = 0 }, { Day = 1, LastClaim = 0 } } do
		check(DailyRules.Clean(broken) == nil, "a calendar that can't be read fails closed")
	end

	-- Income-based amounts --------------------------------------------------------------------------------
	check(DailyRules.CrystalAmount(5, 0) == 5 * 60 * DailyConfig.MinimumPerSecond, "a brand-new player's 5 minutes still pays (the minimum income)")
	check(DailyRules.CrystalAmount(5, 1000) == 300000, "5 minutes at 1,000 a second: 300K")
	check(DailyRules.CrystalAmount(30, 2e12) == 30 * 60 * 2e12, "...and it keeps up at any stage")
	check(DailyRules.CrystalAmount(15, 0 / 0) == 15 * 60 * DailyConfig.MinimumPerSecond and DailyRules.CrystalAmount(15, math.huge) == 15 * 60 * DailyConfig.MinimumPerSecond,
		"a broken income pays the minimum")

	-- Exclusive tools: never weaker or stronger, kept through a rebirth -----------------------------------
	check(#UpgradeConfig.ExclusiveTools == 2 and UpgradeConfig.ExclusiveById.FrostfangTwinblade.Tier == 19 and UpgradeConfig.ExclusiveById.AuroraScythe.Tier == 20,
		"two exclusive tools, look tiers 19 and 20")
	check(UpgradeConfig.ExclusiveById.FrostfangTwinblade.Family == "Sword" and UpgradeConfig.ExclusiveById.AuroraScythe.Family == "Axe",
		"the Twinblade swings as a sword, the Scythe as an axe (their look tiers weigh them past tier 18: SwingConfig.Swing)")
	check(UpgradeConfig.ToolLook(19).Name == "Frostfang Twinblade" and UpgradeConfig.ToolLook(5).Name == "Steel Sword" and UpgradeConfig.ToolLook(21) == nil,
		"ToolLook finds any tool's look by its tier")
	local data = { Upgrades = { "Tool2", "Tool3", "Tool4", "Tool5" }, Buildings = {}, Pets = {}, Equipped = {}, BookSeen = {}, ExclusiveTools = {} }
	local base = EconomyRules.TapDamage(data)
	check(EconomyRules.ToolTier(data) == 5, "(the best tool owned: tier 5)")
	check(not EconomyRules.CanEquipExclusive(data, "AuroraScythe") and EconomyRules.HeldExclusive(data) == nil, "a tool not won can't be held")
	data.ExclusiveTools.AuroraScythe, data.EquippedExclusive = true, "AuroraScythe"
	check((EconomyRules.CanEquipExclusive(data, "AuroraScythe")) and EconomyRules.HeldExclusive(data).Id == "AuroraScythe", "a tool won can be held")
	check(EconomyRules.TapDamage(data) == base and EconomyRules.ToolTier(data) == 5, "holding it hits like the best tool owned this run")
	check(EconomyRules.ToolLookTier(data) == 20, "...with its own look (tier 20)")
	data.EquippedTool = 2
	check(EconomyRules.TapDamage(data) == base, "...even with a weaker tier chosen before (never weaker)")
	table.insert(data.Upgrades, "Tool6")
	check(EconomyRules.ToolTier(data) == 6 and EconomyRules.TapDamage(data) > base, "a better tool bought: the exclusive tool hits with it")
	data.Upgrades = {}
	check(EconomyRules.ToolTier(data) == 1 and EconomyRules.HeldExclusive(data) ~= nil, "after a rebirth (tools reset) it's still held, at the Wooden Pick's damage")
	check(table.find(replicated.RebirthConfig.ResetOnRebirth, "ExclusiveTools") == nil and table.find(replicated.RebirthConfig.KeptOnRebirth, "ExclusiveTools") ~= nil
		and table.find(replicated.RebirthConfig.KeptOnRebirth, "EquippedExclusive") ~= nil and table.find(replicated.RebirthConfig.KeptOnRebirth, "Daily") ~= nil,
		"a rebirth keeps the exclusive tools, the one held and the calendar")
	check(not EconomyRules.OwnsExclusive({ ExclusiveTools = { Nope = true } }, "Nope") and not EconomyRules.CanEquipExclusive(data, "Nope"), "unknown tools are never owned")

	-- The service, with fakes -------------------------------------------------------------------------------
	local given = {}
	local dailyEvents = {} -- Analytics.Custom's events
	local function record(name)
		return function(_, ...)
			table.insert(given, { name = name, args = { ... } })
		end
	end
	local saves = {}
	local income = 100
	local server = {
		Analytics = { Progress = record("Progress"), Custom = function(_, key, value, field)
			table.insert(dailyEvents, `{key} {value} {field}`)
		end },
		Economy = {
			SteadyIncome = function()
				return income
			end,
			Grant = function(_, d, amount, source, sku)
				d.Crystals += amount
				table.insert(given, { name = "Grant", args = { amount, source, sku } })
			end,
		},
		IceCometService = { GivePower = record("CometPower") },
		LuckService = { AddPotion = record("Potion") },
		PickService = { Refresh = record("Refresh") },
		PlayerData = {
			Edit = function(player)
				return saves[player]
			end,
			MarkImportant = function() end,
			Publish = function() end,
		},
		PlazaService = { Prompt = function()
			return nil
		end },
	}
	local clock = 86400 * 20000 + 50
	local chunk = assert(loadstring(sources.DailyService, "DailyService"))
	setfenv(chunk, setmetatable({
		game = { GetService = function(_, name)
			if name == "RunService" then
				return { IsStudio = function()
					return false
				end }
			elseif name == "Workspace" then
				return { GetAttribute = function() end }
			end
			return replicated
		end },
		script = { Parent = server },
		require = function(module)
			return module
		end,
		os = { time = function()
			return clock
		end, clock = os.clock },
		print = function() end,
	}, { __index = getfenv(1) }))
	local DailyService = chunk()
	local player = { Name = "Daily" }
	saves[player] = { Crystals = 0, MythicBlocks = 0, Daily = DailyRules.New(), ExclusiveTools = {} }
	local live = saves[player]
	local function claimDay(expected)
		table.clear(given)
		local result = DailyService.Claim(player)
		check(result.ok and result.Day == expected, `day {expected} is claimed`)
		clock += 86400
		return result
	end
	table.clear(dailyEvents)
	claimDay(1)
	check(#dailyEvents == 1 and dailyEvents[1] == "DailyClaimed 1 Crystals", "a claim sends DailyClaimed once: the day and its rewards (analytics)")
	check(given[1].name == "Grant" and given[1].args[1] == 5 * 60 * 100 and given[1].args[2] == "DailyReward" and given[1].args[3] == "Day1",
		"day 1 pays 5 minutes of income (the DailyReward source, sku Day1)")
	local again = DailyService.Claim(player)
	check(again.ok and again.Day == 2, "the next UTC day: day 2")
	local refused = DailyService.Claim(player) -- (the same UTC day as day 2's claim)
	check(not refused.ok and string.find(refused.message, "Come back in", 1, true), "a second claim the same day is refused with the countdown")
	check(#dailyEvents == 2, "...and a refused claim sends nothing")
	clock += 86400
	claimDay(3)
	claimDay(4)
	check(given[1].name == "CometPower" and given[1].args[1] == 600, "day 4: 10 minutes of Comet Power")
	claimDay(5)
	claimDay(6)
	check(live.ExclusiveTools.FrostfangTwinblade == true and live.EquippedExclusive == "FrostfangTwinblade", "day 6: the Twinblade is won and put in the hand")
	local seventh = claimDay(7)
	check(live.ExclusiveTools.AuroraScythe == true and live.MythicBlocks == 1 and live.EquippedExclusive == "AuroraScythe", "day 7: the Scythe in hand and a Mythic Block")
	check(seventh.Rewards[1].Kind == "ExclusiveTool" and seventh.Rewards[2].Kind == "MythicBlock", "the window is told what was given")
	check(live.Daily.Day == 1 and live.Daily.Weeks == 1, "a new week starts")
	for day = 1, 5 do
		claimDay(day)
	end
	claimDay(6)
	check(live.MythicBlocks == 2 and given[1].name == "Potion" and given[1].args[1] == 1800, "week 2's day 6: a Mythic Block and a 30-minute Luck Potion")
	claimDay(7)
	check(live.MythicBlocks == 5, "week 2's day 7: Mythic Block x3")
	income = 0
	claimDay(1)
	check(given[1].args[1] == 5 * 60 * DailyConfig.MinimumPerSecond, "no income: the minimum still pays")
	table.clear(given)
	local forced = DailyService.Claim(player, true)
	check(forced.ok and forced.Day == 2, "the debug's claim now: even if today's is claimed")
	return passed
end
