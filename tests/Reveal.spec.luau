-- Reveal spec: RevealRules, the rescue reveal's "1 in X" (its chance for every kind of block, luck, the rounding and
-- the text). The roulette itself: tests/Roulette.spec.luau. Run: python tools/run_specs.py Reveal
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end
	local function near(a, b)
		return a ~= nil and b ~= nil and math.abs(a - b) < 1e-9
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
	for _, name in { "CreatureConfig", "LayerConfig", "RebirthConfig", "LuckConfig", "LuckRules", "BlockRules", "MonetizationConfig", "EventConfig", "EventRules",
		"VariantConfig", "VariantRules", "TitleConfig", "TitleRules", "RevealRules" } do
		loadPure(name)
	end
	local R, CreatureConfig, LayerConfig = modules.RevealRules, modules.CreatureConfig, modules.LayerConfig
	local Monetization, EventRules, EventConfig = modules.MonetizationConfig, modules.EventRules, modules.EventConfig

	-- Rounding and the text -----------------------------------------------------------------------------
	check(R.Round(5) == 5 and R.Round(4.6) == 5 and R.Round(0.3) == 1, "under 100: the nearest whole number, at least 1")
	check(R.Round(66.7) == 67 and R.Round(99.4) == 99, "...1 in 67")
	check(R.Round(403) == 400 and R.Round(155) == 160, "under 1,000: the nearest 10 (1 in 400)")
	check(R.Round(1234) == 1200 and R.Round(9949) == 9900, "under 10,000: the nearest 100 (1 in 1,200)")
	check(R.Round(12345) == 12000, "then the nearest 1,000")
	check(R.Format(5) == "1 in 5" and R.Format(67) == "1 in 67" and R.Format(400) == "1 in 400", "the text: 1 in 5, 1 in 67, 1 in 400")
	check(R.Format(1200) == "1 in 1,200" and R.Format(12000) == "1 in 12,000" and R.Format(1234567) == "1 in 1,234,567", "...with thousands separated: 1 in 1,200")
	check(R.OneIn(0.2) == 5 and R.OneIn(nil) == nil and R.OneIn(0) == nil and R.OneIn(0 / 0) == nil, "OneIn: 1 / chance; none for no chance")

	-- A normal block: the layer's odds with luck, split among the rarity's creatures in the layer -------------
	local function poolCount(layer, rarity)
		local count = 0
		for _, creature in CreatureConfig.PoolForLayer(layer) do
			if creature.Rarity == rarity then
				count += 1
			end
		end
		return count
	end
	local mythics = poolCount(5, "Mythic")
	check(mythics > 0, "Primordial Ice can hold a Mythic")
	check(near(R.Chance("Normal", { Layer = 5, Rarity = "Mythic", Luck = 1 }), 0.00004 / mythics), "a Primordial Mythic: 0.004% / the Mythics in the pool")
	check(R.OneIn(R.Chance("Normal", { Layer = 5, Rarity = "Mythic", Luck = 1 })) == 50000, "...as 1 in 50,000")
	check(near(R.Chance("Normal", { Layer = 5, Rarity = "Mythic", Luck = 4 }), 0.00008 / mythics), "x4 luck doubles it (the rarity gets sqrt L)")
	local commons = poolCount(1, "Common")
	check(near(R.Chance("Normal", { Layer = 1, Rarity = "Common", Luck = 3 }), 0.75 / commons), "a Fresh Snow Common: 75% / the Commons (luck does nothing there)")
	check(near(R.Chance("Normal", { Layer = 5, Rarity = "Common", Luck = 4 }), (0.69946 - 0.10054) / poolCount(5, "Common")), "luck lowers a Common's chance (its share went to the rare ones)")
	check(R.Chance("Normal", { Layer = 1, Rarity = "Mythic", Luck = 1 }) == nil, "a rarity a layer can't roll: no chance")
	check(R.Chance("Normal", { Layer = 99, Rarity = "Common" }) == nil, "an unknown layer: no chance")
	-- the first run's guaranteed Rare: its normal odds, without luck
	check(near(R.Chance("Guarantee", { Layer = 2, Rarity = "Rare", Luck = 5 }), 0.048 / poolCount(2, "Rare")), "the guaranteed Rare: its normal odds, luck left out")

	-- A Mythic Block: its own odds, over the whole roster ---------------------------------------------------------
	local odds = Monetization.GetProduct("MythicBlock").Odds
	local roster = 0
	for _, creature in CreatureConfig.Creatures do
		if creature.Rarity == "Mythic" then
			roster += 1
		end
	end
	check(near(R.Chance("MythicBlock", { Rarity = "Mythic", Odds = odds, Luck = 5 }), 0.05 / roster), "a Mythic Block's Mythic: 5% / the Mythics in the roster (no luck)")
	check(near(R.Chance("MythicBlock", { Rarity = "Rare", Odds = odds }), 0.5 / (function()
		local n = 0
		for _, c in CreatureConfig.Creatures do
			if c.Rarity == "Rare" then
				n += 1
			end
		end
		return n
	end)()), "...its Rare: 50% / the Rares")
	check(R.Chance("MythicBlock", { Rarity = "Common", Odds = odds }) == nil, "a Mythic Block can't hold a Common")

	-- A Present Block: its own chance ------------------------------------------------------------------------------
	local presents = EventRules.PresentChance(EventConfig.Christmas, 5, CreatureConfig)
	check(#presents > 0, "a Present Block can hold its holiday creatures")
	for _, entry in presents do
		check(near(R.Chance("Present", { Chance = entry.Chance, Luck = 9 }), entry.Chance), `a Present's {entry.Id}: the present's own chance`)
	end
	check(R.Chance("Present", {}) == nil, "a Present without its chance: none")

	-- ResultChance: one definition, the same before and after OneIn ----------------------------------------------------
	-- (it was once also pasted inside OneIn, which redefined it on every call)
	local _, definitions = string.gsub(sources.RevealRules, "function RevealRules%.ResultChance", "")
	check(definitions == 1, "RevealRules defines ResultChance once")
	local resultChance = R.ResultChance
	R.OneIn(0.25)
	check(R.ResultChance == resultChance, "...and OneIn leaves it alone")
	local V = modules.VariantRules
	local function same(a, b) -- (relative: these chances are tiny)
		return a ~= nil and b ~= nil and math.abs(a - b) <= 1e-9 * math.abs(b)
	end
	local frozenCore = { Layer = 6, Rarity = "Mythic", Luck = 1 }
	check(same(R.ResultChance("Normal", frozenCore, "Celestial", 1, "Royal"), 0.00008 / poolCount(6, "Mythic") / 1e7 / 1000),
		"a Royal Celestial Frozen Core Mythic: 0.008% / the Mythics x 1 in 10 million x 1 in 1,000")
	check(V.OneIn(R.ResultChance("Normal", frozenCore, "Celestial", 1, "Royal")) == 2.5e14, "...1 in 250 trillion (two Mythics there)")
	check(same(R.ResultChance("Normal", frozenCore, "Celestial", 1), R.ResultChance("Normal", frozenCore, "Celestial", 1, nil)),
		"no title: the creature x variant odds")

	-- The clover: luck helped -----------------------------------------------------------------------------------------
	check(R.LuckHelped("Normal", "Rare", 2) and R.LuckHelped("Normal", "Mythic", 1.05), "luck above x1 on a Rare or rarer normal block: the clover")
	check(not R.LuckHelped("Normal", "Common", 3) and not R.LuckHelped("Normal", "Uncommon", 3), "...not on a Common or Uncommon")
	check(not R.LuckHelped("Normal", "Epic", 1), "...not without luck")
	check(not R.LuckHelped("MythicBlock", "Mythic", 3) and not R.LuckHelped("Present", "Rare", 3) and not R.LuckHelped("Guarantee", "Rare", 3),
		"...nor on a block luck doesn't touch")

	-- The first run's guaranteed Rare: "Guaranteed!", never a "1 in X" ----------------------------------------------
	check(R.IsGuaranteed("Guarantee", "Rare", "Rare"), "a guarantee's block that lands on the guarantee's rarity is guaranteed")
	check(not R.IsGuaranteed("Guarantee", "Rare", "Epic") and not R.IsGuaranteed("Guarantee", "Rare", "Legendary"),
		"...one that rolled rarer by itself keeps its real odds (the guarantee didn't change them)")
	check(not R.IsGuaranteed("Normal", nil, "Rare") and not R.IsGuaranteed("Normal", "Rare", "Rare") and not R.IsGuaranteed("Present", "Rare", "Rare")
		and not R.IsGuaranteed("MythicBlock", "Rare", "Rare") and not R.IsGuaranteed("Guarantee", nil, "Rare"),
		"...no other kind of block is")
	local everyNumber = { nil, 0, 1, 3, 30, 1320, 7040, 1e7, 1e12, 0 / 0, math.huge }
	local guaranteedOk = true
	for index = 1, 11 do
		local text, gift = R.Label(everyNumber[index], true)
		guaranteedOk = guaranteedOk and text == "Guaranteed!" and gift == true and not string.find(text, "1 in", 1, true)
			and not string.find(text, "%d")
	end
	check(guaranteedOk, "a guaranteed reveal shows \"Guaranteed!\" with the gift badge, never a \"1 in X\", whatever number comes with it")
	local text30, gift30 = R.Label(30, false)
	check(text30 == "1 in 30" and gift30 == false, "any other reveal shows its real odds, without the gift")
	check(R.Label(nil, false) == "" and R.Label(0, false) == "" and R.Label(0 / 0, false) == "", "...or nothing without odds")

	return passed
end
