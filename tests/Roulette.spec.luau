-- Roulette spec: RouletteRules and RouletteConfig, the roulette reveal (docs/GAME_DESIGN.md, "The rescue reveal: the
-- roulette"): the ladder against the doc's table, the full/quick rule, the steps and their slowing gaps, the timings, and
-- the candidates (real pool, real odds, variants sometimes, the result last). Run: python tools/run_specs.py Roulette
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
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
		"EventConfig", "EventRules", "RevealRules", "VariantConfig", "VariantRules", "TitleConfig", "TitleRules", "RouletteConfig", "RouletteRules" } do
		loadPure(name)
	end
	local R, Config, CreatureConfig, VariantRules = modules.RouletteRules, modules.RouletteConfig, modules.CreatureConfig, modules.VariantRules

	-- The ladder: the doc's table --------------------------------------------------------------------------------------
	local DesignDoc = loadstring(sources.DesignDoc)()
	local doc = DesignDoc.new(sources["GAME_DESIGN.md"])
	local rows = doc:Table({ "Ladder rung", "Result" })
	check(#rows == #Config.Ladder and #rows == 7, "seven rungs, as the doc")
	for index, row in rows do
		local rung = Config.Ladder[index]
		check(rung.Text == row["Ladder rung"], `rung {index}: "{row["Ladder rung"]}"`)
		local from = DesignDoc.Number(string.match(row["Result"], "1 in ([%d,]+)"))
		check(from == rung.From, `{rung.Text} from 1 in {from}`)
		local adds = row["Adds"]
		check((string.find(adds, "rays") ~= nil) == (rung.Rays == true), `{rung.Text}: rays as the doc`)
		check((string.find(adds, "confetti") ~= nil) == (rung.Confetti == true), `{rung.Text}: confetti as the doc`)
		check((string.find(adds, "burst") ~= nil) == (rung.Burst == true), `{rung.Text}: the burst as the doc`)
		if string.find(adds, "burst") then
			check(rung.Flash == true, `{rung.Text}: a flash with the burst`)
		end
	end
	-- the rung a result reaches
	local tiers = { { 1, 0 }, { 9, 0 }, { 10, 1 }, { 99, 1 }, { 100, 2 }, { 999, 2 }, { 1000, 3 }, { 9999, 3 }, { 10000, 4 },
		{ 999999, 4 }, { 1e6, 5 }, { 5e8, 5 }, { 1e9, 6 }, { 9.9e11, 6 }, { 1e12, 7 }, { 1e13, 7 } }
	for _, pair in tiers do
		check(R.LadderTier(pair[1]) == pair[2], `1 in {pair[1]}: rung {pair[2]}`)
	end
	check(R.LadderTier(nil) == 0 and R.LadderTier(0 / 0) == 0, "no odds: no rung")
	check(R.Rung(3).Text == "Super Lucky!" and R.Rung(0) == nil, "Rung(tier)")

	-- The "1 in X" players see is the real odds of that exact result, as rolled: never inflated (RouletteConfig has no
	-- ShownOdds, RouletteRules no ShownOneIn), for every kind of block
	check(Config.ShownOdds == nil and R.ShownOneIn == nil, "no show numbers: the odds shown are the real ones")
	local Reveal = modules.RevealRules
	local Monetization = modules.MonetizationConfig
	local mythicOdds = Monetization.GetProduct("MythicBlock").Odds
	local function countOf(list, rarity)
		local n = 0
		for _, creature in list do
			n += if creature.Rarity == rarity then 1 else 0
		end
		return n
	end
	for layer = 1, 6 do
		for _, luck in { 1, 2, 10 } do
			for _, entry in R.CreatureChances("Normal", layer, luck) do
				for _, variant in { "Normal", "Crystal", "AbsoluteZero" } do
					local rolled = entry.Chance * VariantRules.Chance(variant, luck)
					local chance = Reveal.ResultChance("Normal", { Layer = layer, Rarity = entry.Rarity, Luck = luck }, variant, luck)
					check(math.abs(chance - rolled) <= rolled * 1e-12 and VariantRules.OneIn(chance) == VariantRules.OneIn(rolled),
						`a Normal block on layer {layer} at x{luck}: {entry.Id} {variant} shows its rolled odds`)
				end
			end
		end
		-- the first run's guarantee: its normal odds without luck
		local guarantee = Reveal.ResultChance("Guarantee", { Layer = layer, Rarity = "Rare", Luck = 5 }, "Normal", 1)
		local plain = Reveal.Chance("Normal", { Layer = layer, Rarity = "Rare", Luck = 1 })
		check(guarantee == (plain and plain * VariantRules.Chance("Normal", 1)), `the guarantee on layer {layer}: its odds without luck`)
		-- ...and its roulette spins only through what the guarantee could give: Rare and rarer
		local rareOrBetter = true
		for _, entry in R.CreatureChances("Guarantee", layer, 5) do
			rareOrBetter = rareOrBetter and entry.Rarity ~= "Common" and entry.Rarity ~= "Uncommon"
		end
		check(rareOrBetter, `the guarantee's roulette on layer {layer}: Rare or rarer candidates only`)
	end
	for _, odd in mythicOdds do
		local chance = Reveal.ResultChance("MythicBlock", { Rarity = odd.Name, Odds = mythicOdds }, "Frosted", 1)
		local rolled = odd.Chance / countOf(CreatureConfig.Creatures, odd.Name) * VariantRules.Chance("Frosted", 1)
		check(math.abs(chance - rolled) <= rolled * 1e-12, `a Mythic Block's {odd.Name}: the published odds, as rolled`)
	end
	check(Reveal.ResultChance("Present", { Chance = 0.02 }, "Normal", 1) == 0.02 * VariantRules.Chance("Normal", 1), "a Present Block: its own odds")
	check(VariantRules.Format(VariantRules.OneIn(1 / 5)) == "1 in 5", "a common at 1 in 5 reads 1 in 5")
	check(R.LadderTier(5) == 0 and not R.IsFull({ OneIn = 5, SinceLast = 1 }), "the rules keep the real odds (a common stays quick, no rung)")

	-- The reveal bloom's level: the rarity, a variant lifted to its ladder tier, the top for a miracle
	check(R.RevealLevel("Common", nil, 3) == 1 and R.RevealLevel("Epic", nil, 400) == 4 and R.RevealLevel("Mythic", nil, 5000) == 6,
		"the bloom's level is the rarity's (Common 1, Epic 4, Mythic 6)")
	check(R.RevealLevel("Common", "Frosted", 50) == 1, "a Frosted common (1 in 50, Lucky!) stays light")
	check(R.RevealLevel("Common", "Aurora", 20000) == 4, "an Aurora common (1 in 20,000, Ultra Lucky!) blooms like an Epic")
	check(R.RevealLevel("Rare", "Celestial", 3e7) == 5, "a Celestial (Insanely Lucky!) blooms like a Legendary")
	check(R.RevealLevel("Legendary", "Crystal", 2e5) == 5, "a variant never lowers the rarity's level")
	check(R.RevealLevel("Common", nil, 2e9) == 7 and R.RevealLevel("Common", "AbsoluteZero", 1e13) == 7, "a Glacier Miracle or ABSOLUTE ZERO: the top level")
	check(R.RevealLevel(nil, nil, nil) == 1 and R.RevealLevel("Rare", "Normal", 1e5) == 3, "no rarity: 1; a Normal result keeps its rarity's level")
	local AudioConfig = loadPure("AudioConfig")
	for _, style in { "A", "B" } do
		for level = 1, 7 do
			local full, quick = AudioConfig.Sfx[`RevealBloom{style}{level}`], AudioConfig.Sfx[`RevealQuick{style}{level}`]
			check(full and quick and string.match(full.Id, "^rbxassetid://%d+$") and string.match(quick.Id, "^rbxassetid://%d+$"),
				`bloom {style}{level} and its quick version are uploaded sounds`)
		end
		check(#AudioConfig.Roulette.BloomSeconds[style] == 7, `bloom {style}: a length for every level`)
	end
	check(AudioConfig.Sfx["RevealBloom" .. AudioConfig.Roulette.Bloom .. "1"] ~= nil, "the chosen bloom style exists")
	check(AudioConfig.Sfx.ReadyChime and AudioConfig.Sfx.ReadyChime.Volume <= 0.35, "the final blow's ready cue is soft")

	-- The full/quick rule --------------------------------------------------------------------------------------------------
	check(R.IsFull({ First = true, OneIn = 2, SinceLast = 1 }), "a new creature: full")
	check(R.IsFull({ FirstVariant = true, OneIn = 2, SinceLast = 1 }), "a new variant: full")
	check(R.IsFull({ OneIn = 100, SinceLast = 1 }), "1 in 100: full")
	check(R.IsFull({ OneIn = 1e9, SinceLast = 0 }), "1 in a billion: full")
	check(not R.IsFull({ OneIn = 99, SinceLast = 19.9 }), "1 in 99, 19.9 s after the last full one: quick")
	check(R.IsFull({ OneIn = 3, SinceLast = 20 }), "20 s since the last full one: full")
	check(R.IsFull({ OneIn = 3, SinceLast = nil }), "no full one yet this session: full")
	check(not R.IsFull({ Reduced = true, First = true, OneIn = 1e12 }), "reduced effects: always quick")
	-- the grand reveal: a Legendary or Mythic is always the full version (reduced effects too), whatever the odds
	check(R.Grand("Legendary") == "Legendary" and R.Grand("Mythic") == "Mythic" and R.Grand("Epic") == nil and R.Grand(nil) == nil, "Grand(rarity)")
	check(R.IsFull({ Rarity = "Legendary", OneIn = 5, SinceLast = 1 }), "a Legendary at 1 in 5, 1 s after a full one: full")
	check(R.IsFull({ Rarity = "Mythic", Reduced = true, OneIn = 2, SinceLast = 0 }), "a Mythic with reduced effects: still full")
	check(not R.IsFull({ Rarity = "Epic", OneIn = 5, SinceLast = 1 }), "an Epic keeps the normal rule")
	check(Config.Full.OneInAtLeast == 100 and Config.Full.CooldownSeconds == 20, "the rule's numbers")

	-- Steps, gaps and timings ------------------------------------------------------------------------------------------------
	check(R.StepCount(0) == 8 and R.StepCount(#Config.Ladder) == 14, "8 steps for a plain result, 14 at the top")
	local previous = 0
	for tier = 0, #Config.Ladder do
		local count = R.StepCount(tier)
		check(count >= previous and count >= 8 and count <= 14, `rung {tier}: {count} steps`)
		previous = count
		local gaps = R.Gaps(count, tier)
		check(#gaps == count - 1, "a gap between each two steps")
		for i = 2, #gaps do
			check(gaps[i] >= gaps[i - 1], "each gap no shorter than the one before (ease-out)")
		end
		check(gaps[#gaps] > gaps[1] * 4, "it slows down a lot by the end")
		local line = R.Timeline(tier, count)
		check(#line.Steps == count and line.Landed == line.Steps[count], "one time per step, landing on the last")
		check(#line.Rungs == tier, "a rung for each tier reached")
		check(line.Break < line.RouletteStart and line.Landed < line.Reveal and line.Reveal < line.Leave and line.Leave < line.End, "in order")
	end
	local common = R.Timeline(0).End
	check(common >= 3 and common <= 4.2, `a common result: about 3-4 s ({common})`)
	local top = R.Timeline(#Config.Ladder).End
	check(top >= 8.5 and top <= 10.5, `ABSOLUTE ZERO!: about 9-10 s ({top})`)
	check(R.Timeline(6).End <= 10.5, "Glacier Miracle!: up to about 10 s")
	for tier = 1, #Config.Ladder do
		check(R.Timeline(tier).End > R.Timeline(tier - 1).End, `rung {tier} plays longer than rung {tier - 1}`)
	end
	local quick = Config.Quick
	check(quick.Pop + quick.Fill + quick.Hold + quick.Fade < 1, "the quick version: under a second")
	check(Config.Look.MinTextPixels >= 13, "the reveal's text never under 13 px")
	check(math.abs(Config.Timing.Bars.Share - 0.12) < 0.02, "letterbox bars about 12% each")

	-- The candidates: the roll's real pool and odds, the result last -----------------------------------------------------
	local chances = R.CreatureChances("Normal", 5, 3)
	local pool = CreatureConfig.PoolForLayer(5)
	check(#chances == #pool, "every creature of the layer's pool")
	local total = 0
	local inPool = {}
	for _, entry in chances do
		total += entry.Chance
		inPool[entry.Id] = entry.Chance
	end
	check(math.abs(total - 1) < 1e-6, "their chances add up to 1")
	local mythicChance = modules.RevealRules.Chance("Normal", { Layer = 5, Rarity = "Mythic", Luck = 3 })
	for _, entry in chances do
		if entry.Rarity == "Mythic" then
			check(math.abs(entry.Chance - mythicChance) < 1e-12, "each with its real chance, with luck")
		end
	end
	local mythicBlock = R.CreatureChances("MythicBlock")
	local blockTotal = 0
	for _, entry in mythicBlock do
		blockTotal += entry.Chance
		check(entry.Rarity ~= "Common", "a Mythic Block's candidates: never a Common")
	end
	check(math.abs(blockTotal - 1) < 1e-6, "a Mythic Block: the whole roster, its own odds")

	local rng = Random.new(11)
	local function random()
		return rng:NextNumber()
	end
	local result = { CreatureId = "SnowBunny", Variant = "Crystal", OneIn = 1234 }
	local variants, nearMiss, rounds = 0, 0, 200
	for _ = 1, rounds do
		local count = math.random(8, 14)
		local list = R.Candidates({ Chances = chances, VariantLuck = 3, Result = result, Count = count, Random = random })
		check(#list == count, "a candidate per step")
		local last = list[count]
		check(last.Result and last.CreatureId == "SnowBunny" and last.Variant == "Crystal" and last.OneIn == 1234, "lands on the real result, its own 1 in X")
		for i = 1, count - 1 do
			local c = list[i]
			check(inPool[c.CreatureId] ~= nil, "every step from the roll's pool")
			local expected = VariantRules.OneIn(inPool[c.CreatureId] * VariantRules.Chance(c.Variant, 3))
			check(c.OneIn == expected, "each with its real odds (creature x variant, with luck)")
			if c.Variant ~= "Normal" then
				variants += 1
			end
			if i > 1 then
				check(not (c.CreatureId == list[i - 1].CreatureId and c.Variant == list[i - 1].Variant) or i == count - 1, "never the same step twice running")
			end
		end
		check(list[count - 1].CreatureId ~= "SnowBunny", "the step before the landing isn't the result")
		local before = CreatureConfig.Get(list[count - 1].CreatureId)
		if before.Rarity ~= "Common" then
			nearMiss += 1
		end
	end
	check(variants > 0, "sometimes a variant")
	check(nearMiss == rounds, "the step before a Common result: a rarer near miss")
	-- a result outside the pool (a holiday creature from a Present Block) still lands
	local present = R.Candidates({ Chances = R.CreatureChances("Present", 3), Result = { CreatureId = "JingleReindeer", OneIn = 40 }, Count = 9, Random = random })
	check(present[9].CreatureId == "JingleReindeer" and present[9].OneIn == 40, "a holiday creature lands too")
	-- no pool at all: just the result
	local alone = R.Candidates({ Chances = {}, Result = { CreatureId = "SnowBunny" }, Count = 8, Random = random })
	check(#alone == 1 and alone[1].Result, "no pool: the result alone")

	-- The grand reveal's timeline ---------------------------------------------------------------------------------------------
	for kind, target in { Legendary = 11, Mythic = 13 } do
		local grand = Config.Grand[kind]
		check(grand and type(grand.Title) == "string" and #grand.Colours >= 3, `{kind}: its title and colours`)
		check(#grand.Pulses >= 4 and grand.Pulses[#grand.Pulses] < grand.BuildUp, `{kind}: ground pulses inside the build-up`)
		for i = 2, #grand.Pulses do
			check(grand.Pulses[i] > grand.Pulses[i - 1], `{kind}: pulses in order`)
		end
		local typical = if kind == "Legendary" then 2 else 3 -- (the usual rungs: a plain Legendary is about 1 in 100-1,000)
		local line = R.GrandTimeline(kind, typical)
		check(math.abs(line.End - target) <= 0.75, `{kind}: about {target} s in all ({string.format("%.2f", line.End)})`)
		check(#line.Steps == grand.Steps and line.Landed == line.Steps[#line.Steps], `{kind}: {grand.Steps} steps, landing on the last`)
		check(line.Tease == line.Steps[#line.Steps - 2] and line.NearMiss == line.Steps[#line.Steps - 1], `{kind}: the tease, then the near miss`)
		check(math.abs(line.Landed - line.NearMiss - grand.Silence) < 1e-9 and grand.Silence >= 0.8, `{kind}: the silence before the final press`)
		for i = 2, #line.Steps - 2 do
			check(line.Steps[i] - line.Steps[i - 1] >= (line.Steps[2] - line.Steps[1]) - 1e-9, `{kind}: it slows down`)
		end
		check(line.Break == grand.BuildUp and line.RouletteStart > line.Break, `{kind}: the roulette after the build-up`)
		check(line.Slam > line.Landed and line.Reveal >= line.Slam + grand.RevealAfter, `{kind}: slam, then the reveal`)
		check(grand.LadderFrom == 3, `{kind}: its ladder only from "Super Lucky!"`)
		local shown = if typical >= grand.LadderFrom then typical else 0
		check(#line.Rungs == shown, `{kind}: {shown} rungs for rung {typical}`)
		if shown > 0 then
			check(line.Rungs[1] > line.Slam and line.Reveal > line.Rungs[shown], `{kind}: the ladder between slam and reveal`)
		end
		for tier = 0, grand.LadderFrom - 1 do
			check(#R.GrandTimeline(kind, tier).Rungs == 0, `{kind}: no ladder at rung {tier} (the title is the peak)`)
		end
		check(#R.GrandTimeline(kind, grand.LadderFrom).Rungs == grand.LadderFrom, `{kind}: the whole ladder from "Super Lucky!"`)
		check(math.abs(line.Leave - line.Reveal - grand.RevealHold) < 1e-9 and line.End > line.Leave, `{kind}: the reveal holds, then the bars leave`)
		check(R.GrandTimeline(kind, 7).End > line.End, `{kind}: a variant up the ladder takes a little longer`)
	end
	check(R.GrandTimeline("Mythic", 3).End > R.GrandTimeline("Legendary", 3).End + 1, "a Mythic's is longer than a Legendary's")

	-- The grand roulette's tease: a giant silhouette, then a lesser one, then the result
	local rng = Random.new(5)
	local legendary, mythic = nil, nil
	for _, creature in CreatureConfig.Creatures do
		if creature.Rarity == "Legendary" and not legendary then
			legendary = creature
		elseif creature.Rarity == "Mythic" and not mythic then
			mythic = creature
		end
	end
	for _, giant in { legendary, mythic } do
		local chances = R.CreatureChances("Normal", 6, 1)
		for round = 1, 20 do
			local list = R.GrandCandidates({ Chances = chances, VariantLuck = 1, Result = { CreatureId = giant.Id, Variant = "Normal", OneIn = 500 },
				Count = Config.Grand[giant.Rarity].Steps, Random = function() return rng:NextNumber() end })
			local n = #list
			check(n == Config.Grand[giant.Rarity].Steps and list[n].CreatureId == giant.Id and list[n].Result, `{giant.Rarity}: lands on the result`)
			local tease = CreatureConfig.Get(list[n - 2].CreatureId)
			check(tease.Rarity == giant.Rarity, `{giant.Rarity}: the step before last but one is a {giant.Rarity} silhouette`)
			local near = CreatureConfig.Get(list[n - 1].CreatureId)
			local order = {}
			for index, rarity in CreatureConfig.Rarities do
				order[rarity.Id] = index
			end
			check(order[near.Rarity] < order[giant.Rarity], `{giant.Rarity}: then a lesser one (round {round})`)
			check(list[n - 1].OneIn ~= nil and list[n - 2].OneIn ~= nil, "their real odds")
		end
	end

	return passed
end
