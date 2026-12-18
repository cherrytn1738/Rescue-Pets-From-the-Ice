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
	-- a rebirth's head start: ice already beaten flies by, so its 20 s rule doesn't stop it for a full reveal...
	check(not R.IsFull({ HeadStart = true, OneIn = 3, SinceLast = 25 }) and not R.IsFull({ HeadStart = true, OneIn = 3, SinceLast = nil }), "a head start's common result: quick, however long since the last full one")
	-- ...but anything new or rare still gets one
	check(R.IsFull({ HeadStart = true, First = true, OneIn = 2, SinceLast = 1 }) and R.IsFull({ HeadStart = true, OneIn = 100, SinceLast = 1 })
		and R.IsFull({ HeadStart = true, Rarity = "Legendary", OneIn = 5, SinceLast = 1 }), "a head start's new creature, 1 in 100 or grand reveal: still full")
	check(Config.Full.OneInAtLeast == 100 and Config.Full.CooldownSeconds == 20, "the rule's numbers")
	-- a Present Block: a holiday creature the player already has is quick, like any repeat, however long since the last
	-- full one; the first of each, and a rare enough result, still full
	check(not R.IsFull({ Present = true, Rarity = "Rare", OneIn = 20, SinceLast = 25 }) and not R.IsFull({ Present = true, OneIn = 20, SinceLast = nil }),
		"a Present repeat: quick, even 20 s after the last full one")
	check(R.IsFull({ Present = true, First = true, OneIn = 2, SinceLast = 1 }), "a Present's first of a creature: full")
	check(R.IsFull({ Present = true, FirstVariant = true, OneIn = 2, SinceLast = 1 }), "a Present's new variant: full")
	check(R.IsFull({ Present = true, OneIn = 100, SinceLast = 1 }) and R.IsFull({ Present = true, Rarity = "Legendary", OneIn = 5, SinceLast = 1 }),
		"a Present's 1 in 100 or grand result: full")

	-- The hold: the next block waits on its sled until a full reveal has shown its creature (IceBlockService) -------------
	check(type(Config.Full.HoldMargin) == "number" and Config.Full.HoldMargin > 0 and Config.Full.HoldMargin <= 1, "the hold's margin")
	check(R.HoldSeconds({ OneIn = 3, SinceLast = 1 }) == 0, "a quick reveal: no hold")
	check(R.HoldSeconds({ HeadStart = true, OneIn = 3, SinceLast = 25 }) == 0, "a head start's repeat: no hold (it flies by)")
	check(R.HoldSeconds({ Present = true, OneIn = 20, SinceLast = 25 }) == 0, "a Present repeat: no hold")
	check(R.HoldSeconds({ Reduced = true, First = true, OneIn = 3 }) == 0, "reduced effects: quick, no hold")
	for _, args in {
		{ HeadStart = true, First = true, OneIn = 2, SinceLast = 1 },
		{ HeadStart = true, FirstVariant = true, OneIn = 25, SinceLast = 1 },
		{ HeadStart = true, OneIn = 1e6, SinceLast = 1 },
		{ First = true, OneIn = 3 },
		{ Present = true, First = true, OneIn = 40 },
	} do
		local tier = R.LadderTier(args.OneIn)
		local hold = R.HoldSeconds(args)
		check(hold == R.Timeline(tier).Reveal + Config.Full.HoldMargin, `a full reveal (1 in {args.OneIn}): held until its creature shows ({hold} s)`)
		check(hold > 2, "longer than a head start's sled (the cut-off of the pre-launch run came at 2.78 s)")
	end
	for _, rarity in { "Legendary", "Mythic" } do
		for _, reduced in { false, true } do
			local args = { Rarity = rarity, Reduced = reduced, HeadStart = true, OneIn = 500, SinceLast = 1 }
			check(R.HoldSeconds(args) == R.GrandTimeline(rarity, R.LadderTier(500), reduced).Reveal + Config.Full.HoldMargin,
				`a {rarity} grand reveal{if reduced then " (reduced)" else ""}: held until it shows`)
		end
	end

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
	check(top >= 9 and top <= 12, `ABSOLUTE ZERO!: within about 12 s, the climb included ({top})`)
	check(R.Timeline(6).End <= 11.5, "Glacier Miracle!: up to about 11 s")
	for tier = 1, #Config.Ladder do
		check(R.Timeline(tier).End > R.Timeline(tier - 1).End, `rung {tier} plays longer than rung {tier - 1}`)
	end
	local quick = Config.Quick
	check(quick.Pop + quick.Fill + quick.Hold + quick.Fade < 1, "the quick version: under a second")
	check(Config.Look.MinTextPixels >= 13, "the reveal's text never under 13 px")
	check(math.abs(Config.Timing.Bars.Share - 0.12) < 0.02, "letterbox bars about 12% each")

	-- The ladder climb (RouletteRules.Climb): from "Lucky!" one rung at a time up to the result's rung, none above ----------
	local CLIMB = Config.Climb
	check(#CLIMB.FinalHold == #Config.Ladder, "a final hold for every rung")
	for tier = 0, #Config.Ladder do
		local climb, ends = R.Climb(tier, 10)
		check(#climb == tier, `rung {tier}: {tier} visits`)
		local at = 10
		for index, visit in climb do
			check(visit.Rung == index, `rung {tier}: visit {index} is rung {index} (from Lucky!, in order)`)
			check(visit.Rung <= tier, `rung {tier}: never above the result's rung`)
			check(math.abs(visit.At - at) < 1e-9, `rung {tier}: each rung lands as the last one's hold ends`)
			check(visit.Final == (index == tier), `rung {tier}: only the last visit is the result's own rung`)
			if visit.Final then
				check(visit.Hold == CLIMB.FinalHold[tier] and visit.Hold > CLIMB.Hold, `rung {tier}: the result's rung holds longer ({visit.Hold})`)
			else
				check(visit.Hold >= 0.35 - 1e-9 and visit.Hold <= 0.45 + 1e-9, `rung {tier}: a step holds 0.35-0.45 s ({visit.Hold})`)
				check(index == 1 or visit.Hold <= climb[index - 1].Hold + 1e-9, `rung {tier}: the climb speeds up, never slows`)
			end
			at += visit.Hold
		end
		check(math.abs(ends - at) < 1e-9, `rung {tier}: the climb ends after its last hold`)
		local line = R.Timeline(tier)
		check(#line.Climb == tier and #line.Rungs == tier, `rung {tier}: the timeline carries the climb`)
		if tier > 0 then
			local last = line.Climb[tier]
			check(math.abs(line.Climb[1].At - line.Landed - Config.Timing.Land) < 1e-9, `rung {tier}: "Lucky!" lands Land after the landing press`)
			check(math.abs(line.Reveal - last.At - last.Hold) < 1e-9, `rung {tier}: the reveal as the result's rung's hold ends`)
		end
		local reduced = R.Climb(tier, 0, false, true)
		check(#reduced == math.min(tier, 1) and (tier == 0 or (reduced[1].Rung == tier and reduced[1].Final)),
			`rung {tier}, reduced effects: only the final rung`)
	end
	-- the grand reveal: no ladder below LadderFrom; from there the same climb from "Lucky!", its last rung GrandFinalHold
	for _, kind in { "Legendary", "Mythic" } do
		local grand = Config.Grand[kind]
		for tier = 0, #Config.Ladder do
			local line = R.GrandTimeline(kind, tier)
			local expected = if tier >= grand.LadderFrom then tier else 0
			check(#line.Climb == expected, `{kind} at rung {tier}: {expected} visits`)
			for index, visit in line.Climb do
				check(visit.Rung == index and visit.At > line.Slam, `{kind} at rung {tier}: from "Lucky!" up, after the slam`)
			end
			if expected > 0 then
				check(line.Climb[expected].Hold == CLIMB.GrandFinalHold, `{kind}: its last rung holds GrandFinalHold`)
				local reducedLine = R.GrandTimeline(kind, tier, true)
				check(#reducedLine.Climb == 1 and reducedLine.Climb[1].Rung == tier, `{kind} at rung {tier}, reduced effects: the final rung only`)
			end
		end
	end
	-- the quick version: no climb; with reduced effects, a result that would have been full gets its final rung's word
	check(R.QuickRung({ OneIn = 2e4, SinceLast = 1 }) == 0, "the quick version without reduced effects: no rung")
	check(R.QuickRung({ Reduced = true, OneIn = 2e4, SinceLast = 1 }) == R.LadderTier(2e4), "reduced effects, a full-worthy result: its rung's word")
	check(R.QuickRung({ Reduced = true, OneIn = 5, SinceLast = 1 }) == 0, "reduced effects, a plain quick result: no rung")
	check(R.QuickRung({ Reduced = true, Rarity = "Mythic", OneIn = 2e4, SinceLast = 1 }) == 0, "a grand result: its own climb, never the quick word")
	check(R.Timeline(#Config.Ladder).End - R.Timeline(0).End < 8, "the climb never drags the rarest reveal out")
	-- every Lab tunable resolves (the Swing Lab's "Reveal: ladder climb" group)
	for _, entry in Config.Tunables do
		local value = Config.TuningGet(entry.Path)
		check(type(value) == "number" and value >= entry.Min - 1e-9 and value <= entry.Max + 1e-9, `Lab: {entry.Path} = {tostring(value)} within its slider`)
	end
	local before = Config.Climb.Hold
	Config.TuningSet({ ["Climb.Hold"] = 0.4 })
	check(Config.Climb.Hold == 0.4, "Lab: TuningSet changes the config")
	Config.TuningSet({ ["Climb.Hold"] = before })
	local colour = Config.Ladder[3].Colour
	Config.TuningSet({ ["Ladder.3.Colour.G"] = 10 })
	check(math.abs(Config.Ladder[3].Colour.G * 255 - 10) < 0.6 and math.abs(Config.Ladder[3].Colour.R - colour.R) < 1e-6, "Lab: a colour's channel")
	Config.Ladder[3].Colour = colour
	-- the climb's sounds: both sets, every rung, step and final
	for _, set in { "A", "B" } do
		for rung = 1, #Config.Ladder do
			for _, kind in { "Step", "Final" } do
				local cue = AudioConfig.Sfx[`Climb{kind}{set}{rung}`]
				check(cue and type(cue.Id) == "string" and string.match(cue.Id, "^rbxassetid://%d+$") ~= nil, `the climb's Climb{kind}{set}{rung} has its upload`)
			end
		end
	end
	check(AudioConfig.Roulette.Climb == "A" or AudioConfig.Roulette.Climb == "B", "the chosen climb set exists")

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
	local TitleRules = modules.TitleRules
	local EventRules, EventConfig = modules.EventRules, modules.EventConfig
	local order = {}
	for index, rarity in CreatureConfig.Rarities do
		order[rarity.Id] = index
	end
	-- What the final reveal shows for a result, worked out as the server does (IceBlockService's oneInFor): the
	-- creature's chance for that kind of block x the variant's x the title's, the roll's luck on both (none but on a
	-- Normal block), VariantRules.OneIn; and its clover (luck raised the creature, or a variant or a Rare+ title with luck)
	local function finalFor(kind, layer, luck, creatureId, variant, title)
		local creature = CreatureConfig.Get(creatureId)
		local args = { Layer = layer, Rarity = creature.Rarity, Luck = luck, CreatureId = creatureId }
		if kind == "MythicBlock" then
			args.Odds = mythicOdds
		elseif kind == "Present" then
			for _, entry in EventRules.PresentChance(EventConfig.Christmas, layer, CreatureConfig) do
				if entry.Id == creatureId then
					args.Chance = entry.Chance
				end
			end
		end
		local variantLuck = if kind == "Normal" then luck else 1
		local oneIn = VariantRules.OneIn(Reveal.ResultChance(kind, args, variant, variantLuck, title))
		local lucky = Reveal.LuckHelped(kind, creature.Rarity, luck) or (variant ~= "Normal" and variantLuck > 1 + 1e-9)
			or (TitleRules.Tier(title) >= 2 and variantLuck > 1 + 1e-9)
		return oneIn, oneIn ~= nil and lucky
	end
	local function checkSteps(list, kind, layer, luck, label)
		for i = 1, #list - 1 do
			local c = list[i]
			check(TitleRules.Get(c.Title) ~= nil, `{label}: step {i} has a title`)
			local oneIn, lucky = finalFor(kind, layer, luck, c.CreatureId, c.Variant, c.Title)
			check(c.OneIn == oneIn, `{label}: step {i} ({c.Title} {c.Variant} {c.CreatureId}) shows 1 in {c.OneIn}, the final reveal's way gives {oneIn}`)
			check(c.Lucky == lucky, `{label}: step {i}'s clover as the final reveal's rule`)
			local shown = R.Shown(c, false)
			check(shown.Text == VariantRules.Format(oneIn) and shown.Title == c.Title and shown.Clover == lucky,
				`{label}: step {i} shows its "1 in X", its title and its clover`)
		end
	end

	local result = { CreatureId = "SnowBunny", Variant = "Crystal", Title = "Royal", OneIn = 1234, Lucky = true }
	local variants, nearMiss, rounds = 0, 0, 200
	local titled, commonTitles, nearCommon = 0, 0, 0
	for _ = 1, rounds do
		local count = math.random(8, 14)
		local list = R.Candidates({ Chances = chances, VariantLuck = 3, Result = result, Count = count, Random = random })
		check(#list == count, "a candidate per step")
		local last = list[count]
		check(last.Result and last.CreatureId == "SnowBunny" and last.Variant == "Crystal" and last.Title == "Royal" and last.OneIn == 1234
			and last.Lucky == true, "lands on the real result, its real title, its own 1 in X and clover")
		checkSteps(list, "Normal", 5, 3, "a Normal block at x3")
		for i = 1, count - 1 do
			local c = list[i]
			check(inPool[c.CreatureId] ~= nil, "every step from the roll's pool")
			if c.Variant ~= "Normal" then
				variants += 1
			end
			titled += 1
			commonTitles += if TitleRules.Tier(c.Title) == 1 then 1 else 0
			if i > 1 then
				check(not (c.CreatureId == list[i - 1].CreatureId and c.Variant == list[i - 1].Variant) or i == count - 1, "never the same step twice running")
			end
		end
		check(list[count - 1].CreatureId ~= "SnowBunny", "the step before the landing isn't the result")
		local before = CreatureConfig.Get(list[count - 1].CreatureId)
		if before.Rarity ~= "Common" then
			nearMiss += 1
		end
		nearCommon += if TitleRules.Tier(list[count - 1].Title) == 1 then 1 else 0
	end
	check(variants > 0, "sometimes a variant")
	check(nearMiss == rounds, "the step before a Common result: a rarer near miss")
	check(commonTitles / titled > 0.9, `the steps' titles rolled like the real roll's: mostly Common ({commonTitles} of {titled})`)
	check(nearCommon / rounds > 0.9, `the near miss's title is rolled like any step's, never forced rare ({nearCommon} of {rounds} Common)`)

	-- every kind of block: its steps' numbers worked out as its final reveal's
	for _, case in { { "Normal", 1, 1 }, { "Normal", 6, 10 }, { "Guarantee", 2, 1 }, { "MythicBlock", 4, 1 }, { "Present", 3, 1 }, { "Present", 1, 1 } } do
		local kind, layer, luck = case[1], case[2], case[3]
		local pool = R.CreatureChances(kind, layer, luck)
		check(#pool > 0, `{kind} on layer {layer}: a pool`)
		local pick = pool[#pool]
		local exact, lucky = finalFor(kind, layer, luck, pick.Id, "Frosted", "Sleepy")
		for round = 1, 20 do
			local list = R.Candidates({ Chances = pool, VariantLuck = if kind == "Normal" then luck else 1, Count = 10, Random = random,
				Result = { CreatureId = pick.Id, Variant = "Frosted", Title = "Sleepy", OneIn = exact, Lucky = lucky } })
			checkSteps(list, kind, layer, luck, `{kind} on layer {layer} at x{luck}, round {round}`)
			-- the landing's number is the final reveal's
			check(R.Shown(list[#list], false).Text == (Reveal.Label(exact, false)), `{kind}: the last number shown is the final reveal's`)
			if kind == "Present" then
				for _, c in list do
					check(CreatureConfig.Get(c.CreatureId).Holiday == "Christmas", "a Present Block's steps: its own holiday pool")
				end
			end
		end
	end
	-- a landing without the server's number works its own out the same way
	local own = R.Candidates({ Chances = chances, VariantLuck = 3, Count = 8, Random = random,
		Result = { CreatureId = "SnowBunny", Variant = "Aurora", Title = "Noble" } })
	check(own[8].OneIn == finalFor("Normal", 5, 3, "SnowBunny", "Aurora", "Noble"), "a landing without the server's number: worked out the same way")

	-- the first run's guaranteed Rare: its steps show no odds, no titles and no clover
	local guaranteePool = R.CreatureChances("Guarantee", 2, 1)
	local guarantee = R.Candidates({ Chances = guaranteePool, VariantLuck = 1, Count = 9, Random = random,
		Result = { CreatureId = guaranteePool[1].Id, Variant = "Normal", Title = "Sleepy" } })
	for _, c in guarantee do
		local shown = R.Shown(c, true)
		check(shown.Text == "" and shown.Title == nil and shown.Clover == false, "a guaranteed reveal's step: no odds, no title")
	end
	check(Reveal.Label(500, true) == Reveal.GuaranteedText, "...and its result: \"Guaranteed!\"")

	-- a result outside the pool (a holiday creature) still lands
	local present = R.Candidates({ Chances = R.CreatureChances("Normal", 3, 1), Result = { CreatureId = "JingleReindeer", Title = "Cozy", OneIn = 40 }, Count = 9, Random = random })
	check(present[9].CreatureId == "JingleReindeer" and present[9].OneIn == 40 and present[9].Title == "Cozy", "a holiday creature lands too")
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
			checkSteps(list, "Normal", 6, 1, `{giant.Rarity}'s grand roulette, round {round}`)
		end
	end

	return passed
end
