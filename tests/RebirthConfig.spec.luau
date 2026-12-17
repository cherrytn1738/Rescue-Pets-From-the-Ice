-- RebirthConfig matches docs/GAME_DESIGN.md ("Rebirth", "Pets", "Data and code structure").
-- Run: python tools/run_specs.py RebirthConfig
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, "FAILED: " .. message)
		passed += 1
	end

	local DesignDoc = assert(loadstring(sources.DesignDoc))()
	local doc = DesignDoc.new(sources["GAME_DESIGN.md"])
	local text = sources["GAME_DESIGN.md"]
	local RebirthConfig = assert(loadstring(sources.RebirthConfig))()
	local LayerConfig = assert(loadstring(sources.LayerConfig))()

	-- Frost Cores = CoresPerRebirth + floor(cube root(crystals this run / 1,000,000)), +5% crystals each.
	check(string.find(text, "\\sqrt[3]{\\text{crystals earned this run} \\div 1{,}000{,}000}", 1, true) ~= nil
		and RebirthConfig.CrystalsPerCoreUnit == 1_000_000, "the Frost Core formula divides by 1,000,000 under a cube root")
	check(string.find(text, "\\text{Frost Cores earned} = " .. RebirthConfig.CoresPerRebirth .. " + \\left\\lfloor", 1, true) ~= nil
		and RebirthConfig.CoresPerRebirth == 6, "every rebirth gives 6 Frost Cores on top of the cube root")
	check(string.find(text, "Frost Cores, which add 5% crystals each", 1, true) and RebirthConfig.FrostCoreBonus == 0.05, "each Frost Core adds 5%")
	for crystals, cores in { [0] = 0, [999_999] = 0, [1_000_000] = 1, [7_999_999] = 1, [8_000_000] = 2, [27_000_000] = 3, [1e15] = 1000, [1e15 - 1e6] = 999 } do
		check(RebirthConfig.CubeCoresFor(crystals) == cores, `{crystals} crystals: {cores} Frost Cores from the cube root`)
		check(RebirthConfig.FrostCoresFor(crystals) == RebirthConfig.CoresPerRebirth + cores, `{crystals} crystals earn {RebirthConfig.CoresPerRebirth + cores} Frost Cores`)
	end
	-- the first rebirth (a 10-minute run earns about a million crystals) is still a felt boost: +30% crystals, as before
	check(RebirthConfig.FrostCoresFor(600_000) * RebirthConfig.FrostCoreBonus >= 0.3 - 1e-9
		and string.find(text, "the first rebirth gives 6 Frost Cores, +30% crystals", 1, true) ~= nil, "the first rebirth gives at least +30% crystals")

	-- When: each rebirth needs a deeper level (the doc's table: the list, then LaterLevels more each).
	local levels = doc:Table({ "Rebirth", "Level needed", "Where" })
	local list = RebirthConfig.RequiredLevels
	check(#levels == #list + 1, "the doc lists every listed rebirth's level and the rule after them")
	for index, row in levels do
		local number = DesignDoc.Number(row["Level needed"])
		if index <= #list then
			check(list[index] == number and RebirthConfig.RequiredLevelFor(index - 1) == number, `rebirth {index} needs level {number}`)
			local layer = LayerConfig.LayerForLevel(number :: number, RebirthConfig.MaxLayerFor(index - 1, LayerConfig.FloorLayer, #LayerConfig.Layers))
			check(layer.Name == row.Where, `level {number} is in {row.Where} with {index - 1} rebirths`)
		else
			local last = list[#list]
			check(number == RebirthConfig.LaterLevels and RebirthConfig.RequiredLevelFor(index - 1) == last + number
				and RebirthConfig.RequiredLevelFor(index + 9) == last + 11 * number, `each rebirth after the list needs {number} more levels`)
			check(string.find(row["Level needed"], `({last + number}, {last + 2 * number},`, 1, true) ~= nil, "the doc's examples follow the rule")
		end
	end
	for rebirths = 1, 40 do
		check(RebirthConfig.RequiredLevelFor(rebirths) > RebirthConfig.RequiredLevelFor(rebirths - 1), `rebirth {rebirths + 1} needs a deeper level than rebirth {rebirths}`)
	end
	check(string.find(text, `the first rebirth is ready once the player reaches level {list[1]} (Blue Ice)`, 1, true) ~= nil
		and LayerConfig.LayerForLevel(list[1], LayerConfig.FloorLayer).Name == "Blue Ice", "the doc's When names the first rebirth's level")
	-- (the first run's guaranteed Rare comes by rescue 12, inside the first run)
	check(list[1] - 1 >= 12, "the first run has at least 12 rescues")

	-- The head start: after a rebirth, the levels below the last rebirth's fly by (the doc's "Head start" paragraph)
	local shares = RebirthConfig.HeadStart.HpShare
	check(string.find(text, "**Head start:** after a rebirth, every level below the one the last rebirth needed", 1, true) ~= nil, "the doc tells of the head start")
	check(RebirthConfig.HeadStartTo(0) == 1 and RebirthConfig.HeadStartTo(1) == list[1] and RebirthConfig.HeadStartTo(2) == list[2], "run 2's head start runs to level " .. list[1] .. ", run 3's to " .. list[2])
	local said = { [0.25] = "a quarter", [0.2] = "a fifth", [0.1] = "a tenth", [0.02] = "2%", [0.01] = "1%", [0.005] = "half a percent" }
	for index, share in shares do
		check(share > 0 and share < 1 and (index == 1 or share <= shares[index - 1]), `rank {index}'s share of the HP ({share}) is no bigger than the rank before's`)
		check(said[share] ~= nil and string.find(text, said[share], 1, true) ~= nil, `the doc names the share {share}`)
	end
	check(string.find(text, "a quarter in runs 2 and 3, a fifth in run 4, a tenth in run 5, 2% in runs 6 and 7, 1% in runs 8 and 9, then half a percent", 1, true) ~= nil
		and table.concat(shares, ",") == "0.25,0.25,0.2,0.1,0.02,0.02,0.01,0.01,0.005", "the doc's shares, run by run, are the config's")
	check(RebirthConfig.HeadStartShare(#shares + 5) == shares[#shares], "after the list, its last share")
	check(RebirthConfig.HeadStart.SledSeconds == 1 and string.find(text, "the next block slides in within a second", 1, true) ~= nil, "a head start's next block slides in within a second")

	-- The rebirth goal (the HUD's "!" alert on the Rebirth tile once it's ready).
	check(string.find(text, 'a red "!" alert, gently bobbing, sits over the corner of the Rebirth menu tile', 1, true) ~= nil, "the doc tells of the ! alert")
	check(RebirthConfig.Goal(nil :: any, 1e9) == nil, "no level, no goal")
	local first = list[1]
	local goal = RebirthConfig.Goal(first - 4, 8_000_000)
	check(goal and not goal.Ready and goal.LevelsLeft == 4 and goal.Cores == RebirthConfig.CoresPerRebirth + 2,
		"4 levels short of the first rebirth: 4 to go, and the Frost Cores a rebirth would give now")
	local ready = RebirthConfig.Goal(first + 4, 27_000_000)
	check(ready and ready.Ready and ready.LevelsLeft == 0 and ready.Cores == RebirthConfig.CoresPerRebirth + 3, "from the first rebirth's level: ready")
	local second = RebirthConfig.Goal(first + 4, 27_000_000, 1)
	check(second and not second.Ready and second.LevelsLeft == list[2] - first - 4, "after one rebirth, the goal is the second rebirth's level")

	-- Ranks.
	local ranks = doc:Table({ "Rank", "Title", "Name-tag and border colour", "Opens" })
	check(#ranks == #RebirthConfig.Ranks and #ranks == 10, "ten ranks, one for every rebirth from 1 to 10")
	for index, row in ranks do
		local rank = RebirthConfig.Ranks[index]
		check(rank.Rank == DesignDoc.Number(row.Rank) and rank.Title == row.Title, "rank " .. row.Rank .. " is " .. row.Title)
		check(rank.Colour == row["Name-tag and border colour"], row.Title .. " is " .. row["Name-tag and border colour"])
		local slot = tonumber(string.match(row.Opens, "(%d)%a%a pet slot"))
		local opens = tonumber(string.match(row.Opens, "Layer (%d+)"))
		check(rank.PetSlot == slot, row.Title .. " opens pet slot " .. tostring(slot))
		check(rank.OpensLayer == opens, row.Title .. " opens layer " .. tostring(opens))
		local freeBlock = string.find(row.Opens, "A free Mythic Block", 1, true) ~= nil
		check(rank.MythicBlocks == (if freeBlock then 1 else nil), row.Title .. (if freeBlock then " gives" else " doesn't give") .. " a free Mythic Block")
		check(rank.Rank == index, "rank " .. index .. " is in order, none skipped")
		check(typeof(RebirthConfig.ColourValues[rank.Colour]) == "Color3", row.Title .. "'s colour " .. rank.Colour .. " has a value")
		if opens and LayerConfig.Layers[opens] then
			check(LayerConfig.Layers[opens].RequiresRebirths == rank.Rank, "Layer " .. opens .. " needs rebirth " .. rank.Rank .. " in LayerConfig too")
		end
	end
	check(RebirthConfig.RankFor(0) == nil and RebirthConfig.RankFor(7).Title == "Blizzard Warden" and RebirthConfig.RankFor(15).Title == "Glacier Legend",
		"a player keeps the highest rank reached")
	-- every rank's colour is its own (name tags and plot borders tell ranks apart)
	local colours = {}
	for _, rank in RebirthConfig.Ranks do
		check(not colours[rank.Colour], rank.Title .. "'s colour isn't another rank's")
		colours[rank.Colour] = true
	end
	-- the free Mythic Blocks: ranks 4, 5, 7, 8 and 9 (3, 6 and 10 keep their slots and layers), each reached once
	for rebirths = 0, 12 do
		local rewards = RebirthConfig.RewardsAt(rebirths)
		local expected = table.find({ 4, 5, 7, 8, 9 }, rebirths) ~= nil
		check((rewards ~= nil and rewards.MythicBlocks == 1) == expected, `rebirth {rebirths}: {if expected then "a" else "no"} free Mythic Block`)
	end
	check(RebirthConfig.RewardsAt(3).PetSlot == 2 and RebirthConfig.RewardsAt(3).OpensLayer == 6 and RebirthConfig.RewardsAt(1) == nil,
		"rank 3's rewards are its slot and layer; rank 1 gives only its title")
	check(RebirthConfig.PetSlotsFor(0, 1) == 1 and RebirthConfig.PetSlotsFor(3, 1) == 2 and RebirthConfig.PetSlotsFor(9, 1) == 3
		and RebirthConfig.PetSlotsFor(10, 1) == 4, "slots: 1, then 2 at rebirth 3, 3 at 6, 4 at 10")
	check(RebirthConfig.MaxLayerFor(2, 5, #LayerConfig.Layers) == 5 and RebirthConfig.MaxLayerFor(3, 5, #LayerConfig.Layers) == 6
		and RebirthConfig.MaxLayerFor(10, 5, #LayerConfig.Layers) == 6, "rebirth 3 opens Frozen Core; Layer 7 waits for its update")

	-- What a rebirth resets, from the save table (PascalCase names in the save).
	local function pascal(name)
		return string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2)
	end
	for _, row in doc:Table({ "Field", "Type", "Reset on rebirth" }) do
		local resets = row["Reset on rebirth"]
		for docName in string.gmatch(row.Field, "%a+") do
			local name = pascal(docName)
			if string.find(resets, "^Yes") or (resets == "This run only" and docName == "crystalsThisRun") then
				check(table.find(RebirthConfig.ResetOnRebirth, name) ~= nil, name .. " resets on rebirth")
				check(table.find(RebirthConfig.KeptOnRebirth, name) == nil, name .. " isn't also kept")
			elseif string.find(resets, "^No") and not string.find(row.Field, "tutorialStep", 1, true) and docName ~= "purchaseIds" then
				check(table.find(RebirthConfig.KeptOnRebirth, name) ~= nil, name .. " is kept on rebirth")
			elseif resets == "This run only" then
				check(table.find(RebirthConfig.KeptOnRebirth, name) ~= nil, name .. " (all time) is kept")
			end
		end
	end

	-- Huge runs end (past 2^50 cores a double can't count by ones: the old loop never finished, freezing the server)
	for _, crystals in { 1e51, 1e54, 1e100, 1e300, math.huge } do
		local cores = RebirthConfig.FrostCoresFor(crystals)
		check(type(cores) == "number" and cores > 0, `{crystals} crystals: a rebirth's Frost Cores are worked out (no endless loop)`)
	end
	check(RebirthConfig.CubeCoresFor(0 / 0) == 0 and RebirthConfig.CubeCoresFor(-5) == 0
		and RebirthConfig.FrostCoresFor(0 / 0) == RebirthConfig.CoresPerRebirth, "an unreadable or negative run earns only the flat Frost Cores")
	return passed
end
