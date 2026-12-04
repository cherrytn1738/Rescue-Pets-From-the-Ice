-- Reveal spec: RevealRules, the rescue reveal's "1 in X" (its chance for every kind of block, luck, the rounding and
-- the text) and RevealConfig's cutscenes against the doc. Run: python tools/run_specs.py Reveal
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
	for _, name in { "CreatureConfig", "LayerConfig", "RebirthConfig", "LuckConfig", "LuckRules", "BlockRules", "MonetizationConfig", "EventConfig", "EventRules", "RevealConfig", "RevealRules" } do
		loadPure(name)
	end
	local R, CreatureConfig, LayerConfig = modules.RevealRules, modules.CreatureConfig, modules.LayerConfig
	local Monetization, EventRules, EventConfig, RevealConfig = modules.MonetizationConfig, modules.EventRules, modules.EventConfig, modules.RevealConfig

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
	check(near(R.Chance("Normal", { Layer = 5, Rarity = "Mythic", Luck = 1 }), 0.005 / mythics), "a Primordial Mythic: 0.5% / the Mythics in the pool")
	check(R.OneIn(R.Chance("Normal", { Layer = 5, Rarity = "Mythic", Luck = 1 })) == R.Round(1 / (0.005 / mythics)), "...as 1 in X")
	check(near(R.Chance("Normal", { Layer = 5, Rarity = "Mythic", Luck = 4 }), 0.01 / mythics), "x4 luck doubles it (the rarity gets sqrt L)")
	local commons = poolCount(1, "Common")
	check(near(R.Chance("Normal", { Layer = 1, Rarity = "Common", Luck = 3 }), 0.75 / commons), "a Fresh Snow Common: 75% / the Commons (luck does nothing there)")
	check(near(R.Chance("Normal", { Layer = 5, Rarity = "Common", Luck = 4 }), 0.10 / poolCount(5, "Common")), "luck lowers a Common's chance (its share went to the rare ones)")
	check(R.Chance("Normal", { Layer = 1, Rarity = "Mythic", Luck = 1 }) == nil, "a rarity a layer can't roll: no chance")
	check(R.Chance("Normal", { Layer = 99, Rarity = "Common" }) == nil, "an unknown layer: no chance")
	-- the first run's guaranteed Rare: its normal odds, without luck
	check(near(R.Chance("Guarantee", { Layer = 2, Rarity = "Rare", Luck = 5 }), 0.10 / poolCount(2, "Rare")), "the guaranteed Rare: its normal odds, luck left out")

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

	-- The clover: luck helped -----------------------------------------------------------------------------------------
	check(R.LuckHelped("Normal", "Rare", 2) and R.LuckHelped("Normal", "Mythic", 1.05), "luck above x1 on a Rare or rarer normal block: the clover")
	check(not R.LuckHelped("Normal", "Common", 3) and not R.LuckHelped("Normal", "Uncommon", 3), "...not on a Common or Uncommon")
	check(not R.LuckHelped("Normal", "Epic", 1), "...not without luck")
	check(not R.LuckHelped("MythicBlock", "Mythic", 3) and not R.LuckHelped("Present", "Rare", 3) and not R.LuckHelped("Guarantee", "Rare", 3),
		"...nor on a block luck doesn't touch")

	-- The cutscenes: every rarity has one, longer and bigger with rarity ------------------------------------------------
	local last = 0
	for _, rarity in CreatureConfig.Rarities do
		local scene = RevealConfig.Scenes[rarity.Id]
		check(scene ~= nil and type(scene.Seconds) == "number", `{rarity.Id} has a cutscene`)
		check(scene.Seconds >= last, `{rarity.Id}'s cutscene is no shorter than the one before`)
		last = scene.Seconds
	end
	check(RevealConfig.Scenes.Common.Seconds >= 2.5 and RevealConfig.Scenes.Common.Seconds <= 3 and RevealConfig.Scenes.Uncommon.Seconds <= 3,
		"Common and Uncommon: about 2.5-3 s")
	check(math.abs(RevealConfig.Scenes.Rare.Seconds - 4) <= 0.5 and math.abs(RevealConfig.Scenes.Epic.Seconds - 5) <= 0.5, "Rare about 4 s, Epic about 5 s")
	check(RevealConfig.Scenes.Legendary.Seconds >= 7 and RevealConfig.Scenes.Mythic.Seconds <= 8, "Legendary and Mythic: about 7-8 s")
	check(RevealConfig.Scenes.Legendary.SlowMotion and RevealConfig.Scenes.Mythic.SlowMotion and not RevealConfig.Scenes.Common.SlowMotion,
		"the full cinematic (slow motion) for Legendary and Mythic only")
	check(RevealConfig.Reduced == "Common", "reduced effects: the Common version for every rarity")
	check(RevealConfig.MinTextPixels >= 13, "the 1 in X text at least 13 px on phones")

	return passed
end
