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
	-- Only rescues from Ancient Ice (level 21) down count; any Epic or better resets the count; the limit is 6 until the
	-- book has an Epic or better (the guaranteed first Epic, in whichever run first reaches level 21), then 50.
	local pity = LayerConfig.Pity
	check(pity and pity.Rarity == "Epic" and pity.After == 50 and pity.FirstRunAfter == 6,
		"the pity: an Epic or better within 50 counted rescues, the first within 6")
	check(string.find(text, "**The pity: an Epic or better within 50 rescues from Ancient Ice.**", 1, true) ~= nil
		and string.find(text, "**The guaranteed first Epic:** within 6 rescues of first reaching Ancient Ice (level 21), in whichever run that happens", 1, true) ~= nil,
		"...as the doc says")
	check(BlockRules.PityFromLevel() == 21, "the pity counts from Ancient Ice (level 21), the first layer with Epics")
	-- PityLeft assumes every level from there on is a layer with Epics for every player: the layers open without a
	-- rebirth (FloorLayer) reach that far
	local allOpen = true
	for level = BlockRules.PityFromLevel(), 500 do
		local layer = LayerConfig.LayerForLevel(level, LayerConfig.FloorLayer)
		allOpen = allOpen and BlockRules.PityCounts(layer.Number)
	end
	check(allOpen, "every level from 21 on is on a layer that counts, with only the floor layer open")
	check(not BlockRules.PityCounts(1) and not BlockRules.PityCounts(2) and BlockRules.PityCounts(3) and BlockRules.PityCounts(6),
		"only Ancient Ice and deeper count")
	local epicBook = { SnowBunny = 4, MiniYeti = 1 }
	local commonsOnly = { SnowBunny = 6, ArcticFoxKit = 5 }
	check(BlockRules.PityLimit({}) == 6 and BlockRules.PityLimit(commonsOnly) == 6 and BlockRules.PityLimit({ MiniYeti = 0 }) == 6,
		"the first run's limit (no Epic or better in the book yet): 6")
	check(BlockRules.PityLimit(epicBook) == 50 and BlockRules.PityLimit({ SpiritWhale = 1 }) == 50
		and BlockRules.PityLimit({ JingleReindeer = 1 }) == 50, "once the book has an Epic or better (a holiday one too): 50")
	check(BlockRules.PityDue(48, 6, epicBook) == nil and BlockRules.PityDue(49, 6, epicBook) == "Epic" and BlockRules.PityDue(400, 3, epicBook) == "Epic",
		"due once 49 counted rescues have passed without an Epic or better")
	check(BlockRules.PityDue(4, 3, commonsOnly) == nil and BlockRules.PityDue(5, 3, commonsOnly) == "Epic",
		"the first run: due once 5 have passed")
	check(BlockRules.PityDue(49, 2, epicBook) == nil and BlockRules.PityDue(400, 1, epicBook) == nil, "never above Ancient Ice")
	check(BlockRules.PityAfter(5, "Common", 3) == 6 and BlockRules.PityAfter(nil, "Rare", 6) == 1, "a rescue from Ancient Ice down counts one")
	check(BlockRules.PityAfter(5, "Common", 2) == 5 and BlockRules.PityAfter(5, "Uncommon", 1) == 5, "...a rescue above it doesn't")
	check(BlockRules.PityAfter(30, "Epic", 3) == 0 and BlockRules.PityAfter(30, "Legendary", 1) == 0 and BlockRules.PityAfter(30, "Mythic", 6) == 0,
		"an Epic or better resets the count, on any layer (a Mythic Block's too)")
	check(BlockRules.PityLeft(0, false, epicBook) == 50 and BlockRules.PityLeft(48, false, epicBook) == 2 and BlockRules.PityLeft(49, true, epicBook) == 1,
		"PityLeft: 50 from a fresh count, 2 the block before the pity's, 1 on it")
	check(BlockRules.PityLeft(0, false, {}) == 6 and BlockRules.PityLeft(5, true, commonsOnly) == 1, "...6 in the first run, 1 on its guaranteed Epic")
	check(BlockRules.PityLeft(49, false, epicBook) == 1, "above Ancient Ice with 49 counted: the first counted rescue")
	-- NextFloor: the pity and the first run's guaranteed Rare
	local atLeast, kind = BlockRules.NextFloor(0, 11, commonsOnly, 5, 3)
	check(atLeast == "Epic" and kind == "Pity", "both due: the pity's Epic (the higher) wins")
	atLeast, kind = BlockRules.NextFloor(0, 11, commonsOnly, 49, 2)
	check(atLeast == "Rare" and kind == "Guarantee", "the guaranteed Rare alone above Ancient Ice")
	atLeast, kind = BlockRules.NextFloor(4, 300, epicBook, 10, 6)
	check(atLeast == nil and kind == "Normal", "neither due: a normal block")
	-- nothing but a rescue puts an Epic or better in the book (the limit changes only when a rescue resets the count, so
	-- a shown count stays true): the advent calendar's pets are below Epic
	for day, reward in modules.EventConfig.Christmas.Advent.Doors do
		if reward.Kind == "Pet" then
			local creature = CreatureConfig.Get(reward.CreatureId)
			check(creature and ORDER[creature.Rarity] < ORDER.Epic, `advent door {day}'s pet is below Epic`)
		end
	end
	-- the pity's block rolls with luck; a raised Epic says "Guaranteed!", a Legendary or Mythic by itself keeps its odds
	check(LuckRules.TakesLuck("Pity") and LuckRules.ForBlock("Pity", 3) == 3 and LuckRules.ForBlock("Guarantee", 3) == 1,
		"the pity's block rolls with the player's luck (the guaranteed Rare's without)")
	check(R.IsGuaranteed("Pity", "Epic", "Epic") and not R.IsGuaranteed("Pity", "Epic", "Legendary") and not R.IsGuaranteed("Normal", nil, "Epic"),
		"a raised Epic is Guaranteed!; a Legendary on the pity's block isn't")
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
					-- (its title, rolled for it: never a word of its own name, and the exact "1 in X" counts that)
					for _, entry in modules.TitleRules.Odds(luck, creature.Id) do
						local repeats = false
						for word in string.gmatch(string.lower(creature.Name), "%a+") do
							for titleWord in string.gmatch(string.lower(entry.Id), "%a+") do
								repeats = repeats or word == titleWord
							end
						end
						check(not repeats, `{creature.Name} on the pity's block: no title repeats its name ({entry.Id})`)
						check(near(R.ResultChance("Pity", { Layer = number, Rarity = creature.Rarity, Luck = luck, CreatureId = creature.Id }, "Normal", luck, entry.Id),
							chance * modules.VariantRules.Chance("Normal", luck) * entry.Chance), `{creature.Name}: the pity block's exact 1 in X with {entry.Id}`)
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
	check(LuckOdds.PityText(37, false) == "within 37 rescues from Ancient Ice" and LuckOdds.PityText(1, false) == "within 1 rescue from Ancient Ice"
		and LuckOdds.PityText(5, true) == "this block!" and LuckOdds.PityText(nil, false) == nil,
		"the Luck window: \"within 37 rescues from Ancient Ice\", \"this block!\" on the pity's block")
	check(LuckOdds.PityName() == "EPIC OR BETTER", "...under EPIC OR BETTER")
	local note = LuckOdds.PityNote()
	check(note == "Pity: an Epic or better within 50 rescues from Ancient Ice (only blocks from level 21 count; the 50th is raised to Epic if it rolls lower), and your first one within 6.",
		"the odds panel's note says exactly how it counts")

	-- The promise always holds, over a long run: many players from a fresh save, every block rolled as IceBlockService
	-- rolls it (the guaranteed Rare and the pity from NextFloor; a waiting Mythic Block after the pity's block; Present
	-- Blocks never on a floor's block), rebirths past their rebirth level (back to level 1, the count kept), the book kept as
	-- the game keeps it. Checked: never 50 counted rescues in a row without an Epic or better, and every count the Luck
	-- window showed (BlockRules.PityLeft for the block in progress) kept.
	local rng = Random.new(20261216)
	local MYTHIC_ODDS = modules.MonetizationConfig.GetProduct("MythicBlock").Odds
	local GUARANTEE = CreatureConfig.FirstRunGuarantee
	local promisesKept, promisesBroken, blocksChecked, raised, longestGap, firstEpics = 0, 0, 0, 0, 0, {}
	for _ = 1, 60 do
		local data = { Rebirths = 0, CreaturesRescued = 0, BookSeen = {}, Pity = 0, BlockLevel = 1, MaxLayerOpened = LayerConfig.FloorLayer, MythicBlocks = 0 }
		local counted, gap, deadlines = 0, 0, {}
		for _ = 1, 1500 do
			if rng:NextNumber() < 0.01 then
				data.MythicBlocks += rng:NextInteger(1, 3)
			end
			local layer = LayerConfig.LayerForLevel(data.BlockLevel, data.MaxLayerOpened)
			local floor, rollKind = BlockRules.NextFloor(data.Rebirths, data.CreaturesRescued, data.BookSeen, data.Pity, layer.Number)
			local creature, isPity
			if rollKind ~= "Pity" and data.MythicBlocks > 0 then
				data.MythicBlocks -= 1
				creature = BlockRules.RollMythicBlock(MYTHIC_ODDS, rng:NextNumber(), rng:NextNumber())
			elseif floor == nil and layer.Number >= 3 and rng:NextNumber() < 0.03 then
				creature = CreatureConfig.Get(if rng:NextNumber() < 0.5 then "JingleReindeer" else "GingerbreadPenguin") -- (a Present Block)
			else
				local luck = if rollKind == "Guarantee" then 1 elseif rng:NextNumber() < 0.5 then 1 else 1 + rng:NextNumber() * 3
				creature = BlockRules.RollCreature(layer.Number, rng:NextNumber(0, 100), rng:NextNumber(), luck, floor)
				isPity = rollKind == "Pity"
				if isPity and creature.Rarity == "Epic" then
					raised += 1
				end
			end
			-- what the Luck window says while this block is in progress
			local left = BlockRules.PityLeft(data.Pity, isPity, data.BookSeen)
			table.insert(deadlines, counted + left)
			local counts = BlockRules.PityCounts(layer.Number)
			if ORDER[creature.Rarity] >= ORDER.Epic then
				promisesKept += #deadlines
				table.clear(deadlines)
				gap = 0
				if counts then
					counted += 1
				end
				if data.Rebirths == 0 and not firstEpics[data] then
					firstEpics[data] = data.BlockLevel
				end
			elseif counts then
				counted += 1
				gap += 1
				longestGap = math.max(longestGap, gap)
				for index = #deadlines, 1, -1 do
					if counted >= deadlines[index] then -- (that many counted rescues passed without an Epic or better)
						promisesBroken += 1
						table.remove(deadlines, index)
					end
				end
			end
			blocksChecked += 1
			-- the rescue, as IceBlockService does it
			data.Pity = BlockRules.PityAfter(data.Pity, creature.Rarity, layer.Number)
			data.BookSeen[creature.Id] = (data.BookSeen[creature.Id] or 0) + 1
			data.CreaturesRescued += 1
			data.BlockLevel += 1
			if data.BlockLevel > modules.RebirthConfig.RequiredLevelFor(data.Rebirths) and rng:NextNumber() < 0.08 then
				data.Rebirths += 1 -- (a rebirth: back to level 1, the count and the book kept)
				data.BlockLevel = 1
				data.MaxLayerOpened = math.max(data.MaxLayerOpened, modules.RebirthConfig.MaxLayerFor(data.Rebirths, LayerConfig.FloorLayer, #LayerConfig.Layers))
			end
		end
	end
	check(promisesBroken == 0, `every shown pity count is true ({promisesBroken} broken)`)
	check(longestGap <= 49, `never 50 counted rescues in a row without an Epic or better (at most {longestGap})`)
	local firstRunEpicBy = 0
	for _, level in firstEpics do
		firstRunEpicBy = math.max(firstRunEpicBy, level)
	end
	check(firstRunEpicBy <= 26, `every first run's first Epic or better comes by level 26 (the 6th counted rescue): by {firstRunEpicBy}`)
	check(blocksChecked == 90000 and promisesKept > 10000 and raised > 200, `the promise held on {promisesKept} blocks over {blocksChecked} ({raised} raised by the pity)`)

	return passed
end
