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

	-- Frost Cores = floor(cube root(crystals this run / 1,000,000)), +5% crystals each.
	check(string.find(text, "\\sqrt[3]{\\text{crystals earned this run} \\div 1{,}000{,}000}", 1, true) ~= nil
		and RebirthConfig.CrystalsPerCoreUnit == 1_000_000, "the Frost Core formula divides by 1,000,000 under a cube root")
	check(string.find(text, "Frost Cores, which add 5% crystals each", 1, true) and RebirthConfig.FrostCoreBonus == 0.05, "each Frost Core adds 5%")
	for crystals, cores in { [0] = 0, [999_999] = 0, [1_000_000] = 1, [7_999_999] = 1, [8_000_000] = 2, [27_000_000] = 3, [1e15] = 1000, [1e15 - 1e6] = 999 } do
		check(RebirthConfig.FrostCoresFor(crystals) == cores, `{crystals} crystals earn {cores} Frost Cores`)
	end

	-- When.
	local layer, level = string.match(text, "once the player reaches Layer (%d+) %(%a+ %a+, level (%d+)%)")
	check(tonumber(level) == RebirthConfig.RequiredLevel, "rebirth needs level 31")
	check(LayerConfig.Layers[tonumber(layer)].MinLevel == RebirthConfig.RequiredLevel, "...the first level of Layer 4")

	-- The rebirth goal (the HUD's "!" alert on the Rebirth tile once it's ready).
	check(string.find(text, 'a red "!" alert, gently bobbing, sits over the corner of the Rebirth menu tile', 1, true) ~= nil, "the doc tells of the ! alert")
	check(RebirthConfig.Goal(nil :: any, 1e9) == nil, "no level, no goal")
	local goal = RebirthConfig.Goal(25, 8_000_000)
	check(goal and not goal.Ready and goal.LevelsLeft == RebirthConfig.RequiredLevel - 25 and goal.Cores == 2,
		"at level 25: 6 levels to go, and the Frost Cores a rebirth would give now")
	local ready = RebirthConfig.Goal(RebirthConfig.RequiredLevel + 4, 27_000_000)
	check(ready and ready.Ready and ready.LevelsLeft == 0 and ready.Cores == 3, "from level 31: ready")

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
	check(RebirthConfig.FrostCoresFor(0 / 0) == 0 and RebirthConfig.FrostCoresFor(-5) == 0, "an unreadable or negative run earns 0 Frost Cores")
	return passed
end
