-- Titles spec: TitleConfig against the design doc's Titles table, TitleRules (the odds adding up to 100%, luck on the
-- Rare, Epic and Mythic titles, the roll, names, what's protected and announced, the Golden pet's title), the exact
-- "1 in X" (creature x variant x title) and the inventory rules with titles. Run: python tools/run_specs.py Titles
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end
	local function near(a, b, tolerance)
		return math.abs(a - b) <= (tolerance or 1e-12)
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
	for _, name in { "BuildingConfig", "CreatureConfig", "LayerConfig", "RebirthConfig", "UpgradeConfig", "MonetizationConfig", "NumberFormat",
		"LuckConfig", "LuckRules", "BlockRules", "EventConfig", "VariantConfig", "VariantRules", "TitleConfig", "TitleRules", "RevealRules",
		"EconomyRules", "PetRules" } do
		loadPure(name)
	end
	local Config, T, V, Reveal, PetRules = modules.TitleConfig, modules.TitleRules, modules.VariantRules, modules.RevealRules, modules.PetRules
	local CreatureConfig, VariantConfig, LuckConfig = modules.CreatureConfig, modules.VariantConfig, modules.LuckConfig

	-- The list: about 50, in tiers, kid-friendly words that reuse no rarity, variant or ladder word ---------------------
	local counts, seen = {}, {}
	for _, title in Config.Titles do
		check(type(title.Id) == "string" and string.match(title.Id, "^%u%l+$") ~= nil, `{title.Id}: one capitalised word`)
		check(not seen[title.Id], `{title.Id} appears once`)
		seen[title.Id] = true
		counts[title.Tier] = (counts[title.Tier] or 0) + 1
	end
	check(#Config.Titles >= 45 and #Config.Titles <= 60, `about 50 titles ({#Config.Titles})`)
	check(counts.Common >= 38 and counts.Common <= 45 and counts.Rare == 6 and counts.Epic == 3 and counts.Mythic == 2,
		"about 40 Common, 6 Rare, 3 Epic, 2 Mythic")
	local taken = {}
	for _, rarity in CreatureConfig.Rarities do
		taken[string.lower(rarity.Id)] = true
	end
	for _, variant in VariantConfig.Variants do
		for word in string.gmatch(string.lower(variant.Name), "%a+") do
			taken[word] = true
		end
	end
	for _, word in { "lucky", "miracle", "golden", "zero", "absolute" } do
		taken[word] = true
	end
	for _, title in Config.Titles do
		check(not taken[string.lower(title.Id)], `{title.Id} reuses no rarity, variant or ladder word`)
	end

	-- The doc's Titles table ------------------------------------------------------------------------------------
	local DesignDoc = loadstring(sources.DesignDoc)()
	local doc = DesignDoc.new(sources["GAME_DESIGN.md"])
	local docTiers = 0
	for _, row in doc:Table({ "Title tier", "Titles", "Each title" }) do
		docTiers += 1
		local tier = row["Title tier"]
		local listed = 0
		for word in string.gmatch(row.Titles, "%a+") do
			listed += 1
			check(T.Get(word) and T.Get(word).Tier == tier, `the doc's {tier} title {word} is in TitleConfig as {tier}`)
		end
		check(listed == counts[tier], `the doc lists every {tier} title ({listed})`)
		local oneIn = tonumber((string.gsub(string.match(row["Each title"], "1 in ([%d,]+)") or "", ",", "")))
		for _, entry in Config.Tiers do
			if entry.Id == tier and entry.OneIn then
				check(oneIn == entry.OneIn, `{tier}: each 1 in {entry.OneIn}, as the doc`)
			end
		end
	end
	check(docTiers == #Config.Tiers, "the doc's table has every tier")

	-- The odds: the whole table adds up to 100%, with or without luck ------------------------------------------
	for _, luck in { 1, 1.5, 2, 4.6, LuckConfig.Cap, 50 } do
		local total, tiers = 0, 0
		for _, entry in T.Odds(luck) do
			check(entry.Chance >= 0, `x{luck}: no title below 0`)
			total += entry.Chance
		end
		check(near(total, 1, 1e-12), `x{luck}: the titles add up to 100%`)
		for _, tier in T.TierOdds(luck) do
			tiers += tier.Chance
			check(near(tier.Chance, tier.Each * tier.Count, 1e-12), `x{luck}: {tier.Name} in all = each x {tier.Count}`)
		end
		check(near(tiers, 1, 1e-12), `x{luck}: the tiers add up to 100%`)
	end
	check(near(T.Chance("Royal", 1), 1 / 1000) and near(T.Chance("Ancient", 1), 1 / 10000) and near(T.Chance("Divine", 1), 1 / 1e6),
		"Rare 1 in 1,000, Epic 1 in 10,000, Mythic 1 in 1,000,000 each")
	local commonEach = T.Chance("Sleepy", 1)
	check(1 / commonEach > 40 and 1 / commonEach < 44, `a Common title: about 1 in 42 (1 in {string.format("%.2f", 1 / commonEach)})`)
	check(near(T.Chance("Brave", 1), commonEach), "the Common titles share equally")
	local commonTotal = commonEach * counts.Common
	check(commonTotal > 0.99 and commonTotal < 0.9940, `the Common titles together: {string.format("%.4f", commonTotal * 100)}%`)
	-- luck: the full multiplier on Rare and up, the extra from the Common titles
	check(near(T.Chance("Royal", 2), 2 / 1000) and near(T.Chance("Divine", 2), 2 / 1e6), "x2 luck doubles every Rare, Epic and Mythic title")
	check(T.Chance("Sleepy", 2) < commonEach, "...taken from the Common titles")
	check(near(T.Chance("Royal", 50), LuckConfig.Cap / 1000), "luck is capped")

	-- The roll ------------------------------------------------------------------------------------------------
	check(T.Roll(0) == "Primordial" or T.Roll(0) == "Divine", "u = 0: a Mythic title (the rarest at the bottom)")
	check(T.Tier(T.Roll(1 - 1e-12)) == 1, "u near 1: a Common title")
	local tally, n = {}, 20000
	for i = 1, n do
		local id = T.Roll((i - 0.5) / n)
		tally[T.Tier(id)] = (tally[T.Tier(id)] or 0) + 1
	end
	check(tally[1] > n * 0.99 and (tally[2] or 0) > 0, "an even sweep of 20,000 rolls: Common titles about 99.4%, some Rare")
	local rareShare = 6 / 1000
	check(math.abs((tally[2] or 0) / n - rareShare) < 0.002, `Rare titles about 0.6% ({tally[2]})`)

	-- What a title means ------------------------------------------------------------------------------------
	check(T.IdOf("Royal") == "Royal" and T.IdOf("Bogus") == nil and T.IdOf(nil) == nil and T.IdOf(5) == nil, "a saved Title is cleaned to a known id or none")
	check(T.Tier(nil) == 0 and T.Tier("Sleepy") == 1 and T.Tier("Royal") == 2 and T.Tier("Ancient") == 3 and T.Tier("Divine") == 4, "tiers 0-4")
	check(not T.Protected("Sleepy") and T.Protected("Royal") and T.Protected("Primordial") and not T.Protected(nil), "Rare titles and up are protected")
	check(T.Announced("Divine") and not T.Announced("Ancient"), "a Mythic title is announced to the server")
	check(T.Analytics("Ancient") and T.Analytics("Divine") and not T.Analytics("Royal"), "TitleRolled for Epic and Mythic titles")
	check(T.Best({ "Sleepy", "Royal", nil, "Ancient", "Fluffy" }) == "Ancient" and T.Best({ "Sleepy" }) == "Sleepy" and T.Best({}) == nil,
		"a Golden pet keeps the rarest title of the five")
	check(T.Name("Seal Pup", "Frosted", "Royal") == "Royal Frosted Seal Pup" and T.Name("Snow Bunny", nil, "Sleepy") == "Sleepy Snow Bunny",
		"names: title, variant, creature")
	check(T.Name("Snow Bunny", "Normal", nil) == "Snow Bunny" and T.Name("Snow Bunny", nil, "Bogus") == "Snow Bunny", "no title (an old pet): the plain name")
	-- titles change nothing else: no bonus, no look
	local plain = modules.EconomyRules.PetBonusOf({ CreatureId = "SealPup" })
	check(modules.EconomyRules.PetBonusOf({ CreatureId = "SealPup", Title = "Primordial" }) == plain, "a title adds no bonus")

	-- The "1 in X": the exact result (creature x variant x title), as rolled ---------------------------------
	for layer = 2, 6 do
		for _, luck in { 1, 2 } do
			local args = { Layer = layer, Rarity = "Rare", Luck = luck }
			local base = Reveal.ResultChance("Normal", args, "Crystal", luck)
			for _, title in { "Sleepy", "Royal", "Divine" } do
				local exact = Reveal.ResultChance("Normal", args, "Crystal", luck, title)
				check(near(exact, base * T.Chance(title, luck), base * 1e-12), `layer {layer} x{luck}: a {title} Crystal Rare: creature x variant x title`)
			end
		end
	end
	local mythicOdds = modules.MonetizationConfig.GetProduct("MythicBlock").Odds
	local exactMythic = Reveal.ResultChance("MythicBlock", { Rarity = "Mythic", Odds = mythicOdds }, "Normal", 1, "Royal")
	check(near(exactMythic, Reveal.ResultChance("MythicBlock", { Rarity = "Mythic", Odds = mythicOdds }, "Normal", 1) / 1000, 1e-15),
		"a Mythic Block rolls titles too (without luck)")
	-- what the excitement follows: creature x variant, except a Mythic title's own odds
	check(T.ExcitementOneIn(5, "Royal", 1) == 5 and T.ExcitementOneIn(5, "Ancient", 1) == 5, "a common rescue with a Rare or Epic title stays a 1 in 5 for the rules")
	check(T.ExcitementOneIn(5, "Divine", 1) == 1e6 and T.ExcitementOneIn(5, "Divine", 2) == 5e5, "a Mythic title climbs the ladder by its own odds (with luck)")
	check(T.ExcitementOneIn(4e13, "Divine", 1) == 4e13, "...unless the creature and variant are rarer")
	-- the thumbnails' numbers: a Divine Absolute Zero Glacier Titan and a Royal Celestial one, Frozen Core, no luck
	local titan = CreatureConfig.Get("SpiritWhale")
	local core = modules.LayerConfig.Get(6)
	local args = { Layer = core.Number, Rarity = titan.Rarity, Luck = 1 }
	local divine = V.OneIn(Reveal.ResultChance("Normal", args, "AbsoluteZero", 1, "Divine"))
	local royal = V.OneIn(Reveal.ResultChance("Normal", args, "Celestial", 1, "Royal"))
	check(divine and divine > 1e20 and royal and royal > 1e12, `the thumbnails: {V.FormatFull(divine)} and {V.FormatFull(royal)}`)

	-- The inventory: Rare titles and up are kept like Crystal variants ---------------------------------------
	local pets = {}
	for i = 1, CreatureConfig.Pets.InventorySize do
		table.insert(pets, { Uid = "p" .. i, CreatureId = "SnowBunny", Golden = false, Title = if i == 1 then "Royal" else "Sleepy" })
	end
	local removed = PetRules.MakeRoom(pets, {}, "SnowBunny")
	check(removed ~= nil and removed ~= "p1", "make-room never takes a Rare-titled pet")
	check(table.find(PetRules.BelowRarity(pets, "Uncommon", {}), "p1") == nil and #PetRules.BelowRarity(pets, "Uncommon", {}) == #pets - 1,
		"'Delete all below' skips it too")
	local royalOnly = { { Uid = "a", CreatureId = "SnowBunny", Golden = false, Title = "Royal" } }
	for i = 2, CreatureConfig.Pets.InventorySize do
		table.insert(royalOnly, { Uid = "r" .. i, CreatureId = "SnowBunny", Golden = false, Title = "Heroic", Locked = nil })
	end
	check(PetRules.MakeRoom(royalOnly, {}, "SnowBunny") == nil, "an inventory of titled pets: nothing is removed")
	-- Golden combines ignore titles: five of the same creature and variant
	local five = {}
	for i, title in { "Sleepy", "Royal", "Fluffy", "Ancient", nil } do
		five[i] = { Uid = "g" .. i, CreatureId = "SealPup", Golden = false, Title = title }
	end
	five[5] = { Uid = "g5", CreatureId = "SealPup", Golden = false }
	local group = PetRules.CombineGroup(five, "g1", {})
	check(group and #group == 5, "five Seal Pups with different titles (and none) combine")
	check(PetRules.GoldenReady(five)[PetRules.KindOf(five[1])] ~= nil, "...and the Golden ready nudge counts them")

	-- No title repeats a word of its creature's name ("Snowy Snowy Owlet"): the roll skips it, its tier's other titles
	-- share its odds (each tier keeps its listed total) and the "1 in X" is that creature's exact odds ------------------
	local everyCreature = {}
	for _, creature in CreatureConfig.Creatures do
		table.insert(everyCreature, creature)
	end
	for _, creature in CreatureConfig.HolidayCreatures or {} do
		table.insert(everyCreature, creature)
	end
	local excludedSomewhere = 0
	for _, creature in everyCreature do
		local words = {}
		for word in string.gmatch(string.lower(creature.Name), "%a+") do
			words[word] = true
		end
		for _, luck in { 1, 2.5, LuckConfig.Cap } do
			local total, byTier, plainByTier = 0, {}, {}
			for _, entry in T.Odds(luck, creature.Id) do
				check(not words[string.lower(entry.Id)], `{creature.Name}: never "{entry.Id}" (a word of its name)`)
				check(entry.Chance > 0, `{creature.Name}: {entry.Id} can roll`)
				total += entry.Chance
				local tier = T.TierOf(entry.Id).Id
				byTier[tier] = (byTier[tier] or 0) + entry.Chance
			end
			for _, entry in T.Odds(luck) do
				local tier = T.TierOf(entry.Id).Id
				plainByTier[tier] = (plainByTier[tier] or 0) + entry.Chance
			end
			check(near(total, 1, 1e-9), `{creature.Name} at x{luck}: its titles add up to 100%`)
			for tier, chance in plainByTier do
				check(near(byTier[tier] or 0, chance, 1e-12), `{creature.Name} at x{luck}: the {tier} titles keep their listed total`)
			end
			for _, title in Config.Titles do
				if words[string.lower(title.Id)] then
					excludedSomewhere += 1
					check(T.Excluded(title.Id, creature.Id) and T.Chance(title.Id, luck, creature.Id) == 0, `{creature.Name}: "{title.Id}" excluded`)
				end
			end
		end
		-- the roll, across its whole range, never lands on a name word
		for i = 0, 2000 do
			local u = (i / 2001) ^ 3 -- (dense near 0, where the rare titles are)
			local rolled = T.Roll(u, 2.5, creature.Id)
			check(not words[string.lower(rolled)], `{creature.Name}: rolled "{rolled}"`)
		end
		-- the exact "1 in X" uses that creature's title odds
		local args = { Layer = math.max(creature.FirstLayer or 1, 1), Rarity = creature.Rarity, Luck = 1, CreatureId = creature.Id }
		local first = T.Odds(1, creature.Id)[1]
		local base = Reveal.Chance("Normal", args)
		if base then
			check(Reveal.ResultChance("Normal", args, "Normal", 1, first.Id) == base * V.Chance("Normal", 1) * first.Chance,
				`{creature.Name}: the exact odds use its own title odds`)
		end
	end
	check(excludedSomewhere > 0, "the rule matters: some creature has a title word in its name (the Snowy Owlet)")
	check(T.Excluded("Snowy", "SnowyOwlet") and not T.Excluded("Snowy", "SnowBunny"), "Snowy: excluded for the Snowy Owlet only")

	return passed
end
