-- CreatureConfig matches docs/GAME_DESIGN.md ("Pets", "Creature roster", "The Creature Book").
-- Run: python tools/run_specs.py CreatureConfig
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, "FAILED: " .. message)
		passed += 1
	end

	local DesignDoc = assert(loadstring(sources.DesignDoc))()
	local doc = DesignDoc.new(sources["GAME_DESIGN.md"])
	local text = sources["GAME_DESIGN.md"]
	local CreatureConfig = assert(loadstring(sources.CreatureConfig))()
	local LayerConfig = assert(loadstring(sources.LayerConfig))()

	local function layerNumberNamed(name)
		for _, layer in LayerConfig.Layers do
			if layer.Name == name then
				return layer.Number
			end
		end
		return nil
	end

	-- Rarities: bonus and glow.
	local bonusRows = doc:Table({ "Rarity", "Breaking bonus when equipped" })
	check(#bonusRows == #CreatureConfig.Rarities, "six rarities")
	for index, row in bonusRows do
		local rarity = CreatureConfig.Rarities[index]
		check(rarity.Id == row.Rarity, "rarity " .. index .. " is " .. row.Rarity)
		check(math.abs(rarity.Bonus - DesignDoc.Number(row["Breaking bonus when equipped"]) / 100) < 1e-9, row.Rarity .. " bonus is " .. row["Breaking bonus when equipped"])
		check(string.lower(rarity.Glow) == string.lower(DesignDoc.IdOf(row["Glow through the ice"])), row.Rarity .. " glows " .. row["Glow through the ice"])
	end
	for _, row in doc:Table({ "Rarity", "Glow through the ice" }) do
		local told = string.find(row["Glow through the ice"], "server is told", 1, true) ~= nil
		for rarityName in string.gmatch(row.Rarity, "%a+") do
			check(CreatureConfig.GetRarity(rarityName).Announce == told, rarityName .. (if told then " blocks are" else " blocks aren't") .. " announced")
		end
	end

	-- Pet sizes by rarity (x the base size, 3 studs).
	local sizeRows = doc:Table({ "Rarity", "Pet size" })
	check(#sizeRows == #CreatureConfig.Rarities, "a pet size for every rarity")
	for _, row in sizeRows do
		local rarity = CreatureConfig.GetRarity(row.Rarity)
		local scale = tonumber(string.match(row["Pet size"], "x([%d%.]+)"))
		check(rarity and scale and math.abs(rarity.PetScale - scale) < 1e-9, row.Rarity .. " pets are x" .. tostring(scale))
	end
	check(CreatureConfig.Pets.BaseSize == tonumber(string.match(sizeRows[1]["Pet size"], "%((%d+) studs%)")), "a Common pet is " .. sizeRows[1]["Pet size"])
	for _, creature in CreatureConfig.Creatures do
		local rarity = CreatureConfig.GetRarity(creature.Rarity)
		check(math.abs(CreatureConfig.PetSize(creature.Id) - CreatureConfig.Pets.BaseSize * rarity.PetScale) < 1e-9, creature.Id .. "'s size follows its rarity")
	end

	-- The roster (a renamed creature keeps its saved id: the doc's "Saved id" table).
	local savedId = {}
	for _, row in doc:Table({ "Creature", "Saved id" }) do
		savedId[row.Creature] = row["Saved id"]
	end
	local roster = doc:Table({ "Creature", "Rarity", "First found in", "Look" })
	check(#roster == 22 and #CreatureConfig.Creatures == 22, "22 creatures")
	local ids = {}
	for index, row in roster do
		local creature = CreatureConfig.Creatures[index]
		check(creature.Name == row.Creature and creature.Id == (savedId[row.Creature] or DesignDoc.IdOf(row.Creature)), "creature " .. index .. " is " .. row.Creature)
		check(creature.Rarity == row.Rarity, row.Creature .. " is " .. row.Rarity)
		check(creature.FirstLayer == layerNumberNamed(row["First found in"]), row.Creature .. " is first found in " .. row["First found in"])
		check(creature.Look == row.Look, row.Creature .. "'s look matches the doc")
		check(not ids[creature.Id], "ids are unique: " .. creature.Id)
		ids[creature.Id] = true
	end
	local poolLine = string.match(text, "%*%*Pool:%*%*[^\n]*%(([^%)]+)%)")
	for count, rarityName in string.gmatch(poolLine, "(%d+) (%a+)") do
		local have = 0
		for _, creature in CreatureConfig.Creatures do
			if creature.Rarity == rarityName then
				have += 1
			end
		end
		check(have == tonumber(count), rarityName .. ": " .. count .. " creatures")
	end
	-- Every rarity a layer can roll has a creature to roll.
	for _, layer in LayerConfig.Layers do
		for rarityName, odds in layer.Odds do
			local found = false
			for _, creature in CreatureConfig.PoolForLayer(layer.Number) do
				found = found or creature.Rarity == rarityName
			end
			check(odds <= 0 or found, layer.Name .. " can roll a " .. rarityName .. " creature")
		end
	end

	-- Pet rules.
	local pets = CreatureConfig.Pets
	check(tonumber(string.match(text, "%*%*Inventory:%*%* (%d+) pets")) == pets.InventorySize, "inventory of 50")
	local over, most = string.match(text, "up to (%d+) pets over the limit %((%d+)%)")
	check(tonumber(over) == pets.OverLimit and tonumber(most) == pets.InventorySize + pets.OverLimit, "a full inventory: up to 5 pets over the limit (55)")
	check(tonumber(string.match(text, "from (%d+) pets a \"!\" shows on the PETS button")) == pets.WarnAt, "the full warning from 45 pets")
	check(string.find(text, "**Equip slots:** 1 at the start", 1, true) and pets.BaseEquipSlots == 1, "1 equip slot at the start")
	check(tonumber(string.match(text, "for a maximum of (%d+)")) == pets.MaxEquipSlots, "at most 7 slots")
	check(tonumber(string.match(text, "combine (%d+) of the same pet %(the same creature AND variant%) into a Golden version with double the bonus")) == pets.GoldenCombineCount
		and pets.GoldenBonusMultiplier == 2, "5 make a Golden pet with double the bonus")
	check(tonumber(string.match(text, "or from the player's (%d+)%a%a rescue, even with the tutorial unfinished")) == pets.AutoEquipAfterRescues,
		"auto-equip also starts at the doc's rescue count")
	local guarantee = CreatureConfig.FirstRunGuarantee
	local rarity, byRescue = string.match(text, "who hasn't rescued a (%a+) or better gets one by their (%d+)%a%a rescue")
	check(guarantee and rarity == guarantee.Rarity and tonumber(byRescue) == guarantee.ByRescue, "the first run's guaranteed Rare is the doc's")

	-- Creature Book pages.
	local pages = doc:Table({ "Page completed", "Permanent reward" })
	check(#pages == #CreatureConfig.Book, "seven book pages")
	for index, row in pages do
		local page = CreatureConfig.Book[index]
		local name, count = string.match(row["Page completed"], "^(%a+) %(%D*(%d+)%)$")
		check(page.Page == name and page.Count == tonumber(count), "page " .. index .. " is " .. name .. " (" .. count .. ")")
		local reward = row["Permanent reward"]
		local bonus = string.match(reward, "%+(%d+)%% breaking")
		check(page.BreakingBonus == (if bonus then tonumber(bonus) / 100 else nil), name .. " page bonus: " .. reward)
		if string.find(reward, "frosty name-tag border", 1, true) then
			check(page.NameTagBorder == "Frosty", name .. " page: frosty border")
		elseif string.find(reward, "golden name-tag border", 1, true) then
			check(page.NameTagBorder == "Golden", name .. " page: golden border")
		end
		if string.find(reward, "aurora trail", 1, true) then
			check(page.Trail == "Aurora", name .. " page: aurora trail")
		end
		if string.find(reward, "Ice Keeper", 1, true) then
			check(page.Title == "Ice Keeper" and page.PickSkin == "Golden", name .. " page: Ice Keeper title and golden pick")
		end
		local luck = string.match(reward, "%+(%d+)%% luck")
		check(page.Luck == (if luck then tonumber(luck) / 100 else nil), name .. " page luck: " .. reward)
	end

	return passed
end
