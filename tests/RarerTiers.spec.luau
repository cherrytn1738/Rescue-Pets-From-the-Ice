-- The rarer tiers (docs/GAME_DESIGN.md, "Glacier depth"; docs/ODDS_PROPOSAL.md): every creature of a tier is at least
-- 3 times rarer than every creature of the tier below, on every layer, for a player without luck; every "1 in X" the
-- game shows (the reveal, the roulette, the Luck window's rows) is the tables' real odds; and the pity (LayerConfig.Pity)
-- keeps its promise: an Epic or better within the PityLeft the Luck window shows, every time.
-- Run: python tools/run_specs.py RarerTiers
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, "FAILED: " .. message)
		passed += 1
	end
	local function near(a, b)
		return a ~= nil and b ~= nil and math.abs(a - b) < 1e-9 * math.max(1, math.abs(b))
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
	for _, name in { "CreatureConfig", "LayerConfig", "RebirthConfig", "LuckConfig", "LuckRules", "BlockRules", "MonetizationConfig",
		"EventConfig", "EventRules", "RevealRules", "VariantConfig", "VariantRules", "TitleConfig", "TitleRules", "RouletteConfig",
		"RouletteRules", "LuckOdds" } do
		loadPure(name)
	end
	local CreatureConfig, LayerConfig, BlockRules = modules.CreatureConfig, modules.LayerConfig, modules.BlockRules
	local R, Roulette, LuckOdds, LuckRules = modules.RevealRules, modules.RouletteRules, modules.LuckOdds, modules.LuckRules
	local text = sources["GAME_DESIGN.md"]

	local ORDER = {}
	for index, rarity in CreatureConfig.Rarities do
		ORDER[rarity.Id] = index
	end
	local function countIn(layerNumber, rarity)
		local count = 0
		for _, creature in CreatureConfig.PoolForLayer(layerNumber) do
			if creature.Rarity == rarity then
				count += 1
			end
		end
		return count
	end

	-- 1. Each creature of a higher tier is at least 3x rarer than each of the tier below (no luck), and still rarer
	-- (strictly) with the luck x2.5 the proposal looked at --------------------------------------------------------
	for _, layer in LayerConfig.Layers do
		local present = {}
		for _, rarity in CreatureConfig.Rarities do
			if countIn(layer.Number, rarity.Id) > 0 then
				table.insert(present, rarity.Id)
			end
		end
		for index = 2, #present do
			local lower, higher = present[index - 1], present[index]
			local a = R.Chance("Normal", { Layer = layer.Number, Rarity = lower, Luck = 1 })
			local b = R.Chance("Normal", { Layer = layer.Number, Rarity = higher, Luck = 1 })
			check(a and b and a >= 3 * b - 1e-12, `{layer.Name}: each {higher} (1 in {b and math.floor(1 / b + 0.5)}) is at least 3x rarer than each {lower} (1 in {a and math.floor(1 / a + 0.5)})`)
			local la = R.Chance("Normal", { Layer = layer.Number, Rarity = lower, Luck = 2.5 })
			local lb = R.Chance("Normal", { Layer = layer.Number, Rarity = higher, Luck = 2.5 })
			check(la and lb and la > lb, `{layer.Name} with luck x2.5: each {higher} is still rarer than each {lower}`)
		end
	end
	-- a deeper layer is never worse for the rarer tiers (Rare and up, per creature)
	for number = 2, #LayerConfig.Layers do
		for _, rarity in { "Rare", "Epic", "Legendary", "Mythic" } do
			local before = R.Chance("Normal", { Layer = number - 1, Rarity = rarity, Luck = 1 })
			local now = R.Chance("Normal", { Layer = number, Rarity = rarity, Luck = 1 })
			if before then
				check(now and now >= before - 1e-12, `layer {number}: a {rarity} is at least as likely as on layer {number - 1}`)
			end
		end
	end
	-- the deep targets (docs/ODDS_PROPOSAL.md): in the Frozen Core a Rare 1 in 50+, an Epic 1 in 200+, a Legendary
	-- 1 in 2,000+, a Mythic 1 in 25,000+
	local core = #LayerConfig.Layers
	for rarity, target in { Rare = 50, Epic = 200, Legendary = 2000, Mythic = 25000 } do
		local chance = R.Chance("Normal", { Layer = core, Rarity = rarity, Luck = 1 })
		check(chance and 1 / chance >= target - 1e-6, `the Frozen Core: each {rarity} is 1 in {target} or rarer`)
	end

	-- 2. Every "1 in X" shown is the tables' -----------------------------------------------------------------------
	for _, layer in LayerConfig.Layers do
		for _, luck in { 1, 1.5, 2.5, 4, 10 } do
			local odds = BlockRules.Odds(layer, luck)
			local total = 0
			local byRarity = {}
			for _, entry in odds do
				total += entry.Percent
				byRarity[entry.Rarity] = entry.Percent
			end
			check(math.abs(total - 100) < 1e-9, `{layer.Name} at x{luck}: the odds add up to 100%`)
			-- the reveal's chance per creature: the rarity's share split among its creatures in the pool
			local sum = 0
			for _, creature in CreatureConfig.PoolForLayer(layer.Number) do
				local chance = R.Chance("Normal", { Layer = layer.Number, Rarity = creature.Rarity, Luck = luck })
				check(near(chance, byRarity[creature.Rarity] / 100 / countIn(layer.Number, creature.Rarity)),
					`{layer.Name} at x{luck}: {creature.Name}'s chance is its rarity's share / its rarity's creatures`)
				sum += chance
				if luck == 1 then
					check(near(chance, layer.Odds[creature.Rarity] / 100 / countIn(layer.Number, creature.Rarity)),
						`{layer.Name}: {creature.Name}'s chance with no luck is the table's percent / its rarity's creatures`)
				end
			end
			check(math.abs(sum - 1) < 1e-9, `{layer.Name} at x{luck}: every creature's chance adds up to 1`)
			-- the roulette's candidates: the same chances
			for _, entry in Roulette.CreatureChances("Normal", layer.Number, luck) do
				check(near(entry.Chance, R.Chance("Normal", { Layer = layer.Number, Rarity = entry.Rarity, Luck = luck })),
					`{layer.Name} at x{luck}: the roulette's {entry.Id} is the reveal's chance`)
			end
			-- the Luck window's RARITIES rows: the same shares
			local rows = LuckOdds.Rows("Rarities", layer, luck)
			check(#rows == #odds, `{layer.Name} at x{luck}: one Luck window row per rarity`)
			for _, row in rows do
				check(near(row.Chance, byRarity[row.Id] / 100), `{layer.Name} at x{luck}: the Luck window's {row.Id} row is its share`)
			end
		end
	end
	-- the numbers the doc gives (per creature, no luck), as the reveal shows them
	local function oneIn(layerNumber, rarity)
		return 1 / R.Chance("Normal", { Layer = layerNumber, Rarity = rarity, Luck = 1 })
	end
	check(near(oneIn(2, "Uncommon"), 20) and near(oneIn(6, "Uncommon"), 20), "an Uncommon is 1 in 20 from Blue Ice down")
	check(near(oneIn(2, "Rare"), 62.5) and near(oneIn(6, "Rare"), 62.5), "a Rare is 1 in 62.5 from Blue Ice down")
	check(near(oneIn(3, "Epic"), 400) and near(oneIn(4, "Epic"), 400) and near(oneIn(5, "Epic"), 250) and near(oneIn(6, "Epic"), 200),
		"an Epic: 1 in 400 (Ancient and Crystal Ice), 250, 200 (the Frozen Core)")
	check(near(oneIn(4, "Legendary"), 5000) and near(oneIn(5, "Legendary"), 4000) and near(oneIn(6, "Legendary"), 2000),
		"a Legendary: 1 in 5,000, 4,000, 2,000")
	check(near(oneIn(5, "Mythic"), 50000) and near(oneIn(6, "Mythic"), 25000), "a Mythic: 1 in 50,000, 25,000")
	check(string.find(text, "an Uncommon 1 in 20, a Rare 1 in 62.5, an Epic 1 in 400", 1, true) ~= nil
		and string.find(text, "a Legendary 1 in 5,000 (Crystal Ice) to 1 in 2,000, a Mythic 1 in 50,000 (Primordial Ice) to 1 in 25,000", 1, true) ~= nil,
		"the doc's per-creature numbers are written as the tables give them")
	-- the reveal's "1 in X" of a whole result (creature x variant x title) is the creature's x the variant's x the title's
	local frostWyrm = CreatureConfig.Get("FrostDragonHatchling")
	local args = { Layer = 6, Rarity = frostWyrm.Rarity, Luck = 1, CreatureId = frostWyrm.Id }
	local title = modules.TitleConfig.Titles[1].Id
	check(near(R.ResultChance("Normal", args, "Aurora", 1, title),
		(0.001 / countIn(6, "Legendary")) * modules.VariantRules.Chance("Aurora", 1) * modules.TitleRules.Chance(title, 1, frostWyrm.Id)),
		"a Frozen Core Frost Wyrm's whole result: its 1 in 2,000 x the variant's x the title's")

	-- 3. The pity --------------------------------------------------------------------------------------------------
	local pity = LayerConfig.Pity
	check(pity and pity.Rarity == "Epic" and pity.After == 50, "the pity: an Epic or better at least every 50 rescues")
	check(string.find(text, "**The pity: an Epic or better at least every 50 rescues.**", 1, true) ~= nil, "...as the doc says")
	check(BlockRules.PityFromLevel() == 21, "the pity starts in Ancient Ice (level 21), the first layer with Epics")
	-- PityLeft assumes every level from there on is a layer with Epics for every player: the layers open without a
	-- rebirth (FloorLayer) reach that far
	local allOpen = true
	for level = BlockRules.PityFromLevel(), 500 do
		local layer = LayerConfig.LayerForLevel(level, LayerConfig.FloorLayer)
		allOpen = allOpen and countIn(layer.Number, pity.Rarity) > 0
	end
	check(allOpen, "every level from 21 on is on a layer with Epics, with only the floor layer open")
	check(BlockRules.PityDue(48, 6) == nil and BlockRules.PityDue(49, 6) == "Epic" and BlockRules.PityDue(400, 3) == "Epic",
		"due once 49 rescues have passed without an Epic or better")
	check(BlockRules.PityDue(49, 2) == nil and BlockRules.PityDue(400, 1) == nil, "never on a layer without Epics")
	check(BlockRules.PityAfter(5, "Common") == 6 and BlockRules.PityAfter(nil, "Rare") == 1, "a rescue below Epic counts one")
	check(BlockRules.PityAfter(30, "Epic") == 0 and BlockRules.PityAfter(30, "Legendary") == 0 and BlockRules.PityAfter(30, "Mythic") == 0,
		"an Epic or better resets the count")
	check(BlockRules.PityLeft(0, 30, false) == 50 and BlockRules.PityLeft(48, 30, false) == 2 and BlockRules.PityLeft(49, 30, true) == 1,
		"PityLeft: 50 from a fresh count, 2 the block before the pity's, 1 on it")
	check(BlockRules.PityLeft(60, 15, false) == 7 and BlockRules.PityLeft(0, 1, false) == 50,
		"...the blocks before Ancient Ice counted in (level 15 with the pity due: the pity's block is level 21, the 7th)")
	-- NextFloor: the pity and the first run's guarantee
	local commonsOnly = { SnowBunny = 6, SealPup = 5 }
	local atLeast, kind = BlockRules.NextFloor(0, 11, commonsOnly, 49, 3)
	check(atLeast == "Epic" and kind == "Pity", "the pity and the guarantee both due: the pity's Epic (higher) wins")
	atLeast, kind = BlockRules.NextFloor(0, 11, commonsOnly, 49, 2)
	check(atLeast == "Rare" and kind == "Guarantee", "the guarantee alone on Blue Ice (no Epics there)")
	atLeast, kind = BlockRules.NextFloor(4, 300, commonsOnly, 10, 6)
	check(atLeast == nil and kind == "Normal", "neither due: a normal block")
	-- the pity's block rolls with luck; a raised Epic says "Guaranteed!", a Legendary or Mythic by itself keeps its odds
	check(LuckRules.TakesLuck("Pity") and LuckRules.ForBlock("Pity", 3) == 3 and LuckRules.ForBlock("Guarantee", 3) == 1,
		"the pity's block rolls with the player's luck (the guarantee's without)")
	check(R.IsGuaranteed("Pity", "Epic", "Epic") and not R.IsGuaranteed("Pity", "Epic", "Legendary") and not R.IsGuaranteed("Normal", nil, "Epic"),
		"a pity Epic is Guaranteed!; a Legendary on the pity's block isn't")
	for _, luck in { 1, 2.5 } do
		for number = 3, #LayerConfig.Layers do
			local layer = LayerConfig.Get(number)
			local sum = 0
			for _, creature in CreatureConfig.PoolForLayer(number) do
				local chance = R.Chance("Pity", { Layer = number, Rarity = creature.Rarity, Luck = luck })
				if ORDER[creature.Rarity] < ORDER.Epic then
					check(chance == nil, `{layer.Name}: the pity's block never holds a {creature.Rarity}`)
				else
					sum += chance
					if ORDER[creature.Rarity] > ORDER.Epic then
						check(near(chance, R.Chance("Normal", { Layer = number, Rarity = creature.Rarity, Luck = luck })),
							`{layer.Name} at x{luck}: a {creature.Rarity} on the pity's block keeps its normal odds`)
					end
				end
			end
			check(math.abs(sum - 1) < 1e-9, `{layer.Name} at x{luck}: the pity's block's chances add up to 1`)
			local rouletteSum = 0
			for _, entry in Roulette.CreatureChances("Pity", number, luck) do
				check(ORDER[entry.Rarity] >= ORDER.Epic, `{layer.Name}: the pity's roulette shows only Epic or better ({entry.Id})`)
				rouletteSum += entry.Chance
			end
			check(math.abs(rouletteSum - 1) < 1e-9, `{layer.Name} at x{luck}: the pity's roulette covers its whole roll`)
		end
	end
	check(not R.LuckHelped("Pity", "Epic", 3) and R.LuckHelped("Pity", "Legendary", 3), "luck helped a Legendary on the pity's block, never its Epic")
	-- the Luck window's line and the odds panel's note
	check(LuckOdds.PityText(1) == "this block!" and LuckOdds.PityText(37) == "within 37 rescues" and LuckOdds.PityText(nil) == nil,
		"the Luck window: \"within 37 rescues\", \"this block!\"")
	check(LuckOdds.PityName() == "EPIC OR BETTER", "...under EPIC OR BETTER")
	local note = LuckOdds.PityNote()
	check(note and string.find(note, "every 50 rescues from Ancient Ice down", 1, true) ~= nil, "the odds panel's note: every 50 rescues from Ancient Ice down")

	-- The promise always holds: many players' rescues, as IceBlockService rolls them (the pity before a waiting
	-- Mythic Block, never wrapped as a Present; rebirths back to level 1, the count kept), each block's PityLeft checked
	-- against when an Epic or better really came.
	local rng = Random.new(20261216)
	local MYTHIC_ODDS = modules.MonetizationConfig.GetProduct("MythicBlock").Odds
	local kept, checkedBlocks, raised = 0, 0, 0
	for _ = 1, 40 do
		local count, level, maxLayer, mythicWaiting = rng:NextInteger(0, 60), rng:NextInteger(1, 70), rng:NextInteger(5, 6), 0
		local deadlines = {}
		local rescues = 0
		for _ = 1, 400 do
			if rng:NextNumber() < 0.02 then
				mythicWaiting += 1
			end
			local layer = LayerConfig.LayerForLevel(level, maxLayer)
			local floor, rollKind = BlockRules.NextFloor(3, 1000, { SnowBunny = 1, FrostDragonHatchling = 1 }, count, layer.Number)
			local creature, isPity
			if rollKind ~= "Pity" and mythicWaiting > 0 then
				mythicWaiting -= 1
				creature = BlockRules.RollMythicBlock(MYTHIC_ODDS, rng:NextNumber(), rng:NextNumber())
			else
				local luck = if rng:NextNumber() < 0.5 then 1 else 1 + rng:NextNumber() * 3
				creature = BlockRules.RollCreature(layer.Number, rng:NextNumber(0, 100), rng:NextNumber(), luck, floor)
				isPity = rollKind == "Pity"
				if isPity and creature.Rarity == "Epic" then
					raised += 1
				end
			end
			-- what the Luck window says while this block is in progress
			local left = BlockRules.PityLeft(count, level, isPity)
			rescues += 1
			table.insert(deadlines, rescues + left - 1)
			if ORDER[creature.Rarity] >= ORDER.Epic then
				-- every promise made so far is kept by this rescue
				for _, deadline in deadlines do
					check(rescues <= deadline, "the pity's promise is kept (an Epic or better within PityLeft rescues)")
					kept += 1
				end
				table.clear(deadlines)
			end
			checkedBlocks += 1
			count = BlockRules.PityAfter(count, creature.Rarity)
			level += 1
			if level > 75 and rng:NextNumber() < 0.3 then
				-- a rebirth: the count is kept, but back at level 1 the blocks down to Ancient Ice count in again, so the
				-- Luck window shows a new, larger number from here (the doc says so); the old promises are replaced
				level = 1
				table.clear(deadlines)
			end
		end
		-- promises still open at the end: none may already be past due
		for _, deadline in deadlines do
			check(deadline >= rescues, "an open promise isn't past due")
		end
	end
	check(checkedBlocks == 16000 and kept > 1000 and raised > 50, `the promise held on {kept} blocks ({raised} raised by the pity)`)

	return passed
end
