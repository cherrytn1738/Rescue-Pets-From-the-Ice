-- Luck spec: LuckConfig against the design doc's Luck table, LuckRules (the formula, its cap, every source, what luck
-- doesn't touch, the potion's time) and BlockRules' odds with luck. Run: python tools/run_specs.py Luck
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end
	local function near(a, b)
		return math.abs(a - b) < 1e-6
	end

	local modules = {}
	local function loadPure(name)
		local chunk = assert(loadstring(sources[name], name))
		setfenv(chunk, setmetatable({
			game = { GetService = function() return modules end },
			script = { Parent = modules },
			require = function(module) return module end,
		}, { __index = getfenv(1) }))
		modules[name] = chunk()
		return modules[name]
	end
	for _, name in { "CreatureConfig", "LayerConfig", "RebirthConfig", "LuckConfig", "LuckRules", "BlockRules", "MonetizationConfig", "EventConfig",
		"VariantConfig", "VariantRules", "TitleConfig", "TitleRules", "LuckOdds" } do
		loadPure(name)
	end
	local LuckConfig, LuckRules, BlockRules, LayerConfig = modules.LuckConfig, modules.LuckRules, modules.BlockRules, modules.LayerConfig
	local Monetization, EventConfig = modules.MonetizationConfig, modules.EventConfig

	-- The doc's Luck table and cap ------------------------------------------------------------------------
	local DesignDoc = loadstring(sources.DesignDoc)()
	local doc = DesignDoc.new(sources["GAME_DESIGN.md"])
	local rows = doc:Table({ "Luck source", "Luck" })
	local function rowFor(start)
		for _, row in rows do
			if string.sub(row["Luck source"], 1, #start) == start then
				return row
			end
		end
		error("no Luck table row for " .. start)
	end
	local function percent(row)
		return tonumber(string.match(row.Luck, "%+(%d+)%%")) / 100
	end
	local function minutes(row)
		return tonumber(string.match(row.Luck, "(%d+) minutes"))
	end
	check(near(percent(rowFor("Lucky Ice")), LuckConfig.LuckyIce), "Lucky Ice is the doc's +100%")
	check(near(percent(rowFor("Luck Potion")), LuckConfig.Potion.Bonus) and minutes(rowFor("Luck Potion")) * 60 == LuckConfig.Potion.Seconds, "the Luck Potion is the doc's +100% for 15 minutes")
	check(near(percent(rowFor("Server Luck")), LuckConfig.ServerLuck.Bonus) and minutes(rowFor("Server Luck")) * 60 == LuckConfig.ServerLuck.Seconds, "Server Luck is the doc's +100% for 15 minutes")
	check(near(percent(rowFor("Each rebirth rank")), LuckConfig.PerRank), "each rank is the doc's +5%")
	check(near(percent(rowFor("Creature Book")), LuckConfig.GoldenBook), "the Golden page is the doc's +10%")
	local cap = tonumber(string.match(sources["GAME_DESIGN.md"], "capped at x(%d+)"))
	check(cap == LuckConfig.Cap, "the cap is the doc's x" .. tostring(cap))
	-- the items that give it
	local lucky = Monetization.GetPass("LuckyIce")
	check(lucky and near(lucky.Luck, LuckConfig.LuckyIce), "the Lucky Ice pass gives LuckConfig.LuckyIce")
	local potion, serverLuck = Monetization.GetProduct("LuckPotion"), Monetization.GetProduct("ServerLuck")
	check(potion and potion.ExpectedPrice == 49 and potion.Reward.Kind == "LuckPotion" and potion.Reward.Seconds == LuckConfig.Potion.Seconds, "the Luck Potion: 49 Robux, 15 minutes")
	check(serverLuck and serverLuck.ExpectedPrice == 99 and serverLuck.Reward.Kind == "ServerLuck" and serverLuck.Reward.Seconds == LuckConfig.ServerLuck.Seconds, "Server Luck: 99 Robux, 15 minutes")
	-- Luck boosts are paid random items (Roblox: "probability modifier items: luck boosts")
	for _, entry in { lucky, potion, serverLuck } do
		check(Monetization.IsPaidRandom(entry) and Monetization.IsLuckBoost(entry), entry.Key .. " is a paid random item (a luck boost)")
	end
	check(not Monetization.IsLuckBoost(Monetization.GetProduct("MythicBlock")) and Monetization.IsPaidRandom(Monetization.GetProduct("MythicBlock")),
		"the Mythic Block is a paid random item with its own odds, not a luck boost")
	for _, entry in Monetization.Products do
		check(not entry.LuckBoost or entry.Reward.Kind == "LuckPotion" or entry.Reward.Kind == "ServerLuck", entry.Key .. ": only luck items are luck boosts")
		if entry.Reward.Kind == "LuckPotion" or entry.Reward.Kind == "ServerLuck" then
			check(Monetization.IsLuckBoost(entry), entry.Key .. " changes luck: a paid random item")
		end
	end
	for _, entry in Monetization.Passes do
		check((entry.Luck ~= nil) == Monetization.IsLuckBoost(entry), entry.Key .. ": a pass with Luck is a luck boost, and only one")
	end
	local doors = 0
	for _, door in EventConfig.Christmas.Advent.Doors do
		if door.Kind == "LuckPotion" then
			doors += 1
			check(door.Seconds == LuckConfig.Potion.Seconds, "an advent Luck Potion lasts 15 minutes")
		end
	end
	check(doors == 3, "three advent doors give a Luck Potion")
	local golden
	for _, page in modules.CreatureConfig.Book do
		if page.Page == "Golden" then
			golden = page
		end
	end
	check(golden and near(golden.Luck, LuckConfig.GoldenBook), "the Golden page's reward includes its luck")

	-- The multiplier and its cap -------------------------------------------------------------------------
	check(LuckRules.Multiplier({}) == 1 and LuckRules.Multiplier(nil) == 1, "no bonuses: x1")
	check(near(LuckRules.Multiplier({ 1, 0.5 }), 2.5), "1 + the sum: +100% and +50% is x2.5")
	check(near(LuckRules.Multiplier({ { Source = "LuckyIce", Bonus = 1 }, { Source = "Rank", Bonus = 0.25 } }), 2.25), "...from source entries too")
	check(LuckRules.Multiplier({ 5, 5, 5 }) == LuckConfig.Cap, "capped at x10")
	check(LuckRules.Multiplier({ -3, 0 / 0, "x" }) == 1, "a negative, NaN or unreadable bonus adds nothing")

	-- Every source -----------------------------------------------------------------------------------------
	local function bonusOf(state, source)
		for _, entry in LuckRules.Bonuses(state) do
			if entry.Source == source then
				return entry.Bonus
			end
		end
		return 0
	end
	check(#LuckRules.Bonuses({}) == 0 and LuckRules.Multiplier(LuckRules.Bonuses({})) == 1, "a new player has no luck: x1")
	check(near(bonusOf({ LuckyIce = true }, "LuckyIce"), 1), "Lucky Ice: +100%")
	check(near(bonusOf({ PotionLeft = 10 }, "Potion"), 1) and bonusOf({ PotionLeft = 0 }, "Potion") == 0, "a potion with time left: +100%; used up: nothing")
	check(near(bonusOf({ ServerLuck = true }, "ServerLuck"), 1), "Server Luck: +100%")
	check(near(bonusOf({ Rebirths = 1 }, "Rank"), 0.05) and near(bonusOf({ Rebirths = 10 }, "Rank"), 0.5), "+5% per rank: rank 10 is +50%")
	check(near(bonusOf({ Rebirths = 25 }, "Rank"), 0.5), "...and no more past rank 10")
	check(near(bonusOf({ GoldenBook = true }, "GoldenBook"), 0.1), "the Golden page: +10%")
	local everything = LuckRules.Bonuses({ LuckyIce = true, PotionLeft = 60, ServerLuck = true, Rebirths = 10, GoldenBook = true })
	check(#everything == 5 and everything[1].Source == "LuckyIce" and everything[5].Source == "GoldenBook", "every source, in the panel's order")
	check(near(LuckRules.Multiplier(everything), 4.6), "all of them: 1 + 1 + 1 + 1 + 0.5 + 0.1 = x4.6")
	check(LuckRules.Multiplier(LuckRules.Bonuses({ LuckyIce = true, Debug = 20 })) == LuckConfig.Cap, "a debug bonus is capped too")

	-- The odds with luck -------------------------------------------------------------------------------------
	local function sum(list)
		local total = 0
		for _, entry in list do
			total += entry.Percent
		end
		return total
	end
	local function of(list, rarity)
		for _, entry in list do
			if entry.Rarity == rarity then
				return entry.Percent
			end
		end
		return 0
	end
	for _, layer in LayerConfig.Layers do
		local plain = BlockRules.Odds(layer)
		for _, luck in { 1, 1.05, 2, 2.5, 4.6, 10 } do
			local odds = BlockRules.Odds(layer, luck)
			check(near(sum(odds), 100), `{layer.Name} at x{luck}: the odds add up to 100%`)
			for _, entry in odds do
				check(entry.Percent >= -1e-9, `{layer.Name} at x{luck}: no rarity below 0%`)
			end
			check(of(odds, "Mythic") >= of(plain, "Mythic") - 1e-9 and of(odds, "Rare") >= of(plain, "Rare") - 1e-9, `{layer.Name} at x{luck}: luck never lowers a rare chance`)
		end
		check(near(of(BlockRules.Odds(layer, 1), "Common"), of(plain, "Common")), `{layer.Name}: x1 changes nothing`)
	end
	local layer5 = LayerConfig.Get(5) -- 69.946 / 20 / 8 / 2 / 0.05 / 0.004
	-- (the formula, on the plain odds with a full multiplier; BlockRules.Odds gives the rarities its square root)
	local plain5 = BlockRules.Odds(layer5)
	local doubled = modules.LuckRules.ApplyOdds(plain5, 2)
	check(near(of(doubled, "Rare"), 16) and near(of(doubled, "Epic"), 4) and near(of(doubled, "Legendary"), 0.1) and near(of(doubled, "Mythic"), 0.008), "x2 doubles Rare, Epic, Legendary and Mythic")
	check(near(of(doubled, "Common"), 69.946 - 10.054) and near(of(doubled, "Uncommon"), 20), "...the extra 10.054% taken from Common first")
	local x9 = modules.LuckRules.ApplyOdds(plain5, 9) -- (the rarities' extra: 8 x 10.054 = 80.432%)
	check(near(of(x9, "Common"), 0) and near(of(x9, "Uncommon"), 20 - (80.432 - 69.946)), "x9: Common runs out, the rest comes from Uncommon")
	local x10 = modules.LuckRules.ApplyOdds(plain5, 10)
	check(near(of(x10, "Common"), 0) and near(of(x10, "Uncommon"), 0), "x10: Common and Uncommon both gone")
	check(near(of(x10, "Rare") / of(x10, "Mythic"), 8 / 0.004), "...and the rare ones share 100% in their own proportion")
	local layer1 = LayerConfig.Get(1)
	check(near(of(BlockRules.Odds(layer1, 10), "Common"), 75), "Fresh Snow has no Rare: luck changes nothing there")
	-- the rebalance: the rarities get sqrt(L) (Lucky Ice: x1.41), variants the full L
	check(near(LuckRules.RarityLuck(2), math.sqrt(2)) and near(LuckRules.RarityLuck(1), 1) and near(LuckRules.RarityLuck(50), math.sqrt(LuckConfig.Cap)),
		"the rarities' luck: sqrt(L), capped like L")
	local lucky5 = BlockRules.Odds(layer5, 2)
	check(near(of(lucky5, "Mythic"), 0.004 * math.sqrt(2)) and near(of(lucky5, "Rare"), 8 * math.sqrt(2)), "Lucky Ice on Primordial Ice: Rare and up x1.41")
	check(near(of(BlockRules.Odds(layer5, 4), "Mythic"), 0.008), "x4 luck doubles the rarities (sqrt 4)")

	-- What luck doesn't touch ----------------------------------------------------------------------------------
	check(LuckRules.ForBlock("Normal", 3) == 3, "a normal block rolls with the player's luck")
	check(LuckRules.ForBlock("MythicBlock", 3) == 1, "a Mythic Block rolls its published odds (no luck)")
	check(LuckRules.ForBlock("Present", 3) == 1, "a Present Block's roll has no luck")
	check(LuckRules.ForBlock("Guarantee", 3) == 1, "the first run's guaranteed Rare has no luck")

	-- Honest labels: never just "x2 luck" (the rarities get the square root) ------------------------------------
	check(LuckRules.ItemLabel(1) == "x2 variant & title luck, x1.41 rarity luck", "+100%: x2 variant & title luck, x1.41 rarity luck")
	check(LuckRules.ItemBadge(1) == "x2 VARIANTS & TITLES\nx1.41 RARITIES", "...the shop's two-line badge")
	check(LuckRules.MultiplierText(2) == "x2" and LuckRules.MultiplierText(math.sqrt(10)) == "x3.16" and LuckRules.MultiplierText(1.5) == "x1.5", "multipliers read x2, x3.16, x1.5")
	for _, entry in { lucky, potion, serverLuck } do
		local source, bonus = LuckRules.ItemSource(entry)
		check(source ~= nil and near(bonus, 1), entry.Key .. ": its source and +100%")
		check(not string.find(entry.Description, "Doubles your luck", 1, true) and string.find(entry.Description, "x1.41 rarity luck", 1, true) ~= nil,
			entry.Key .. "'s description says what it really does")
	end
	check(LuckRules.ItemSource(Monetization.GetProduct("CrystalPouch")) == nil, "a crystal bundle isn't a luck boost")
	-- before purchase: the luck with the item
	check(near(LuckRules.WithItem({}, "Potion", 1), 2), "no luck + a potion: x2")
	check(near(LuckRules.WithItem({ { Source = "Rank", Bonus = 0.25 } }, "LuckyIce", 1), 2.25), "a rank's +25% and Lucky Ice: x2.25")
	check(near(LuckRules.WithItem({ { Source = "Potion", Bonus = 1 } }, "Potion", 1), 2), "a potion already running: another adds time, not luck")
	check(LuckRules.WithItem({ { Source = "LuckyIce", Bonus = 5 }, { Source = "Debug", Bonus = 5 } }, "ServerLuck", 1) == LuckConfig.Cap, "...capped at x10")

	-- The odds shown (the Luck window's tabs, the shop's ODDS) add up to 100% before rounding --------------------
	local LuckOdds = modules.LuckOdds
	for _, layer in LayerConfig.Layers do
		for _, luck in { 1, 1.41, 2, 4.6, 10 } do
			for _, mode in LuckOdds.Modes do
				local total = 0
				for _, row in LuckOdds.Rows(mode, layer, luck) do
					check(row.Chance >= 0, `{mode} on {layer.Name} at x{luck}: no chance below 0`)
					total += row.Chance
				end
				check(math.abs(total - 1) < 1e-9, `{mode} on {layer.Name} at x{luck}: the shown odds add up to 100%`)
			end
		end
	end
	check(LuckOdds.Value(0.6123) == "61%" and LuckOdds.Value(0.042) == "4.2%" and LuckOdds.Value(0.0038) == "0.38%", "percentages: 61%, 4.2%, 0.38%")
	check(LuckOdds.Value(1 / 500) == "0.2%" and LuckOdds.Value(1 / 5000) == "1 in 5,000" and LuckOdds.Value(0) == "0%" and LuckOdds.Value(0 / 0) == "–", "...a rare one as 1 in X")
	check(LuckOdds.Compact(1 / 1e7) == "1 in 10M" and LuckOdds.Compact(1 / 2.86e6) == "1 in 2.86M" and LuckOdds.Compact(1 / 1e13) == "1 in 10T"
		and LuckOdds.Compact(1 / 2860) == "1 in 2,860" and LuckOdds.Compact(0.25) == "25%", "the Luck window's compact odds: 1 in 10M, 1 in 2.86M, 1 in 10T")
	check(LuckOdds.NOTE == "Probabilities are rounded; total of displayed individual probabilities may not equal 100%.", "Roblox's note on rounded odds")
	local compare = LuckOdds.Compare(layer5, 1, 2)
	check(string.find(compare, "Mythic: 1 in 25,000 -> 1 in 17,700", 1, true) ~= nil and string.find(compare, LuckOdds.NOTE, 1, true) ~= nil,
		"the shop's ODDS: this layer's odds now -> with the item, and the note")
	-- the odds panel (OddsPanel: a luck boost's ODDS, a Mythic Block's INFO): every table adds up to 100% before rounding,
	-- and shows the same numbers as the rows
	for _, luck in { 1, 2, 3.5 } do
		for _, section in LuckOdds.Sections(layer5, luck, luck * 2) do
			local rows = { LuckOdds.Rows(section.Mode, layer5, luck), LuckOdds.Rows(section.Mode, layer5, luck * 2) }
			for column = 1, 2 do
				local total, same = 0, true
				for index, row in section.Rows do
					total += row.Chances[column] * row.Count
					local source = rows[column][index]
					same = same and row.Values[column] == LuckOdds.Value(source.Each or source.Chance)
				end
				check(math.abs(total - 1) < 1e-9, `the odds panel's {section.Mode} at x{luck} (column {column}) adds up to 100%`)
				check(same, `...and shows the rows' own numbers`)
			end
		end
	end
	local mythicOdds = Monetization.GetProduct("MythicBlock").Odds
	local fixed = LuckOdds.FixedSections(mythicOdds)
	check(#fixed == 3 and #fixed[1].Columns == 1 and fixed[1].Rows[1].Values[1] == "50%", "a Mythic Block's INFO: its rarities (50% Rare...), then variants and titles")
	for _, section in fixed do
		local total = 0
		for _, row in section.Rows do
			total += row.Chances[1] * row.Count
		end
		check(math.abs(total - 1) < 1e-9, `a Mythic Block's {section.Mode} add up to 100%`)
	end
	check(string.find(fixed[3].Rows[#fixed[3].Rows].Detail or "", "Divine", 1, true) ~= nil, "...every title tier lists its titles")

	-- The potion's time ------------------------------------------------------------------------------------------
	check(LuckRules.PotionAdd(0, 900) == 900 and LuckRules.PotionAdd(300, 900) == 1200, "another potion adds 15 minutes to what's left")
	check(LuckRules.PotionAdd(LuckConfig.Potion.MaxSeconds - 10, 900) == LuckConfig.Potion.MaxSeconds, "...up to the most a save keeps")
	check(LuckRules.PotionAdd(nil, 900) == 900, "...from nothing")
	check(LuckRules.PotionTick(900, 1) == 899 and LuckRules.PotionTick(0.5, 1) == 0 and LuckRules.PotionTick(nil, 1) == 0, "it counts down, never below 0")

	return passed
end
