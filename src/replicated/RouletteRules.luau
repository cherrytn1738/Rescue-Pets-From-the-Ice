--[[
RouletteRules: the roulette reveal's pure rules (docs/GAME_DESIGN.md, "The rescue moment"; numbers in RouletteConfig).
Shared by the client (RescueReveal) and the specs.

  LadderTier(oneIn) -> number         0 (no rung: under 1 in 10) .. #Ladder (ABSOLUTE ZERO!, 1 in a trillion or rarer)
  Rung(tier) -> ladder entry?         RouletteConfig.Ladder[tier]
  IsFull(args) -> (boolean, reason)   the full roulette or the quick version. args: { Reduced, First, FirstVariant,
                                      OneIn, SinceLast (seconds since the last full one, nil = never), HeadStart (a
                                      head start's block, RebirthConfig.HeadStart: no full one for the 20 s alone),
                                      Present (a Christmas Present Block: the same) }
  HoldSeconds(args) -> number         how long the next block waits after a rescue: a full reveal's Reveal time plus
                                      RouletteConfig.Full.HoldMargin, 0 for the quick version (IceBlockService)
  StepCount(tier) -> number           the roulette's steps: Steps.Min for no rung .. Steps.Max at the top
  Gaps(count, tier) -> { number }     the time from each step to the next (count - 1 of them), slowing down (ease-out)
  Timeline(tier, count?) -> { ... }   when everything happens (seconds from the start), the total in End; Climb: the
                                      ladder's climb (Climb below), Rungs: each of its visits' times in order
  Climb(tier, start, grand?, reduced?) -> ({ { Rung, At, Hold, Final } }, ends)   the luck ladder's climb: every rung
                                      from "Lucky!" up to the result's own (tier), in order, none above, the first at
                                      start, each holding RouletteConfig.Climb's Hold (shorter each time, never under
                                      MinHold) and the last its FinalHold (grand: GrandFinalHold); reduced: only the
                                      final rung (reduced effects: its word and sting, no ladder); ends: the reveal's time
  ClimbTimeline(tier) -> { ... }      the climb alone (the debug "play the ladder climb": no block, no roulette): the
                                      landing press, the climb, the reveal
  QuickRung(args) -> number           the rung the quick version shows: with reduced effects, the result's rung when the
                                      full version would have climbed (IsFull without Reduced), its word and sting only;
                                      0 otherwise
  CreatureChances(kind, layer, luck) -> { { Id, Rarity, Chance, Helped } }   every creature the roll could have given,
                                      its real chance (RevealRules.Chance, as the final reveal works it out) and whether
                                      luck raised it (RevealRules.LuckHelped): "Normal" with luck, "MythicBlock" the
                                      Mythic Block's odds, "Present" the Present Block's own pool and odds
                                      (EventRules.PresentChance), "Guarantee" the layer's odds without luck (only the
                                      guarantee's rarity and rarer, CreatureConfig.FirstRunGuarantee, since nothing else
                                      could have come out), "Pity" the pity's block (LayerConfig.Pity's rarity and rarer,
                                      with luck: RevealRules.Chance("Pity"))
  Candidates(args) -> { { CreatureId, Variant, Title, OneIn, Lucky } }   the roulette's steps, the last one the real
                                      result. Each step gets a title rolled like the real roll's (TitleRules.Roll with
                                      the roll's luck), and its "1 in X" is creature x variant x title worked out as the
                                      final reveal's (RevealRules.ResultChance, VariantRules.OneIn), its clover by
                                      RevealRules.Lucky. args: { Chances, VariantLuck, Result = { CreatureId, Variant,
                                      Title, OneIn, Lucky }, Count, Random = function() -> [0, 1) }
  Shown(step, guaranteed) -> { Text, Title, TitleTier, Clover }   what a step shows over its silhouette: its "1 in X"
                                      (RevealRules.Label: the same rounding and format as the final reveal), its title
                                      word and tier (1 Common .. 4 Mythic) and the clover; a guaranteed reveal (the first
                                      run's guaranteed Rare) none of them
  Grand(rarity) -> "Legendary" | "Mythic" | nil   the grand reveal's kind (RouletteConfig.Grand)
  GrandTimeline(kind, tier, reduced?) -> { ... }   the grand reveal's moments: Break, Pulses, Steps (the last three: the tease, the
                                      near miss, the final press), Tease, NearMiss, Landed, Slam, Climb and Rungs (none
                                      below the kind's LadderFrom, "Super Lucky!"; from it, the whole climb from
                                      "Lucky!"; reduced: the final rung only), Reveal, Leave, End
  GrandCandidates(args) -> list       Candidates, then the tease: the step before last but one a silhouette of the
                                      result's rarity (another creature when the pool has one), the next a lesser one
  RevealLevel(rarity, variant, oneIn) -> 1..7   the reveal bloom's level (RouletteConfig.RevealLevels): the rarity's,
                                      lifted to the result's ladder tier when it is a variant; Top from TopFromTier for any
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local EventConfig = require(ReplicatedStorage.EventConfig)
local EventRules = require(ReplicatedStorage.EventRules)
local LayerConfig = require(ReplicatedStorage.LayerConfig)
local LuckRules = require(ReplicatedStorage.LuckRules)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local RevealRules = require(ReplicatedStorage.RevealRules)
local RouletteConfig = require(ReplicatedStorage.RouletteConfig)
local TitleRules = require(ReplicatedStorage.TitleRules)
local VariantConfig = require(ReplicatedStorage.VariantConfig)
local VariantRules = require(ReplicatedStorage.VariantRules)

local RouletteRules = {}

local LADDER = RouletteConfig.Ladder
local TIMING = RouletteConfig.Timing
local CLIMB = RouletteConfig.Climb

local ORDER = {}
for index, rarity in CreatureConfig.Rarities do
	ORDER[rarity.Id] = index
end

function RouletteRules.LadderTier(oneIn: number?): number
	local tier = 0
	if type(oneIn) == "number" and oneIn == oneIn then
		for index, rung in LADDER do
			if oneIn >= rung.From then
				tier = index
			end
		end
	end
	return tier
end

function RouletteRules.Rung(tier: number)
	return LADDER[tier]
end

function RouletteRules.Grand(rarity: string?): string?
	return if type(rarity) == "string" and RouletteConfig.Grand[rarity] then rarity else nil
end

function RouletteRules.IsFull(args): (boolean, string)
	if RouletteRules.Grand(args.Rarity) then
		return true, "a " .. args.Rarity -- (always, whatever the odds; reduced effects too, without its camera moves)
	end
	if args.Reduced then
		return false, "reduced effects"
	end
	if args.First then
		return true, "a new creature"
	end
	if args.FirstVariant then
		return true, "a new variant"
	end
	if type(args.OneIn) == "number" and args.OneIn >= RouletteConfig.Full.OneInAtLeast then
		return true, "1 in " .. RouletteConfig.Full.OneInAtLeast .. " or rarer"
	end
	if args.HeadStart then
		return false, "head start" -- (ice already beaten flies by: only a new or rare result stops it)
	end
	if args.Present then
		return false, "a Present repeat" -- (a holiday creature the player has: only a new or rare result plays in full)
	end
	if args.SinceLast == nil or args.SinceLast >= RouletteConfig.Full.CooldownSeconds then
		return true, "the first in " .. RouletteConfig.Full.CooldownSeconds .. " s"
	end
	return false, "quick"
end

-- How long the next block must stay away after a rescue (seconds from the rescue), so a full reveal shows its creature
-- before anything can break the next block: the reveal's own Reveal time plus RouletteConfig.Full.HoldMargin. 0 for the
-- quick version. args: IsFull's. (The server keeps the block on its sled that long: IceBlockService.)
function RouletteRules.HoldSeconds(args): number
	if not RouletteRules.IsFull(args) then
		return 0
	end
	local tier = RouletteRules.LadderTier(args.OneIn)
	local grand = RouletteRules.Grand(args.Rarity)
	local line = if grand then RouletteRules.GrandTimeline(grand, tier, args.Reduced) else RouletteRules.Timeline(tier)
	return line.Reveal + RouletteConfig.Full.HoldMargin
end

-- (a by-tier list: tier 0 is its first entry)
local function byTier(list, tier: number): number
	return list[math.clamp(tier + 1, 1, #list)]
end

function RouletteRules.StepCount(tier: number): number
	local share = math.clamp(tier / #LADDER, 0, 1)
	return TIMING.Steps.Min + math.floor((TIMING.Steps.Max - TIMING.Steps.Min) * share + 0.5)
end

function RouletteRules.Gaps(count: number, tier: number): { number }
	local gaps = {}
	local last = byTier(TIMING.LastGap, tier)
	for i = 1, count - 1 do
		local k = (i - 1) / math.max(1, count - 2)
		gaps[i] = TIMING.FirstGap + (last - TIMING.FirstGap) * k ^ TIMING.Ease
	end
	return gaps
end

function RouletteRules.Timeline(tier: number, count: number?)
	count = count or RouletteRules.StepCount(tier)
	local line = {}
	line.Break = byTier(TIMING.BuildUp, tier)
	line.RouletteStart = line.Break + TIMING.Pop
	line.Steps = { line.RouletteStart }
	for i, gap in RouletteRules.Gaps(count, tier) do
		line.Steps[i + 1] = line.Steps[i] + gap
	end
	line.Landed = line.Steps[#line.Steps]
	local climb, ends = RouletteRules.Climb(tier, line.Landed + TIMING.Land)
	line.Climb, line.Rungs = climb, RouletteRules.ClimbTimes(climb)
	line.Reveal = ends
	line.Leave = line.Reveal + TIMING.Fill + byTier(TIMING.RevealHold, tier)
	line.End = line.Leave + TIMING.Bars.Out
	return line
end

function RouletteRules.Climb(tier: number, start: number, grand: boolean?, reduced: boolean?)
	local list = {}
	tier = math.clamp(math.floor(tier or 0), 0, #LADDER)
	if tier <= 0 then
		return list, start
	end
	local final = if grand then CLIMB.GrandFinalHold else (CLIMB.FinalHold[tier] or CLIMB.FinalHold[#CLIMB.FinalHold])
	if reduced then
		list[1] = { Rung = tier, At = start, Hold = final, Final = true }
		return list, start + final
	end
	local at, hold = start, CLIMB.Hold
	for rung = 1, tier do
		local entry = { Rung = rung, At = at, Final = rung == tier }
		entry.Hold = if entry.Final then final else math.max(CLIMB.MinHold, hold)
		table.insert(list, entry)
		at += entry.Hold
		hold *= CLIMB.SpeedUp
	end
	return list, at
end

-- (each visit's time, in order)
function RouletteRules.ClimbTimes(climb): { number }
	local times = {}
	for i, entry in climb do
		times[i] = entry.At
	end
	return times
end

function RouletteRules.ClimbTimeline(tier: number)
	local line = { Break = 0, RouletteStart = 0, Steps = { 0, 0.3 }, Landed = 0.3 } -- (a silhouette, then the landing press)
	local climb, ends = RouletteRules.Climb(tier, line.Landed + TIMING.Land)
	line.Climb, line.Rungs = climb, RouletteRules.ClimbTimes(climb)
	line.Reveal = ends
	line.Leave = line.Reveal + TIMING.Fill + byTier(TIMING.RevealHold, tier)
	line.End = line.Leave + TIMING.Bars.Out
	return line
end

function RouletteRules.QuickRung(args): number
	if not args.Reduced then
		return 0
	end
	local whole = table.clone(args)
	whole.Reduced = false
	if RouletteRules.Grand(args.Rarity) or not RouletteRules.IsFull(whole) then
		return 0 -- (the grand reveal is never quick: it has its own reduced climb, GrandTimeline)
	end
	return RouletteRules.LadderTier(args.OneIn)
end

local function countIn(list, rarity: string): number
	local count = 0
	for _, creature in list do
		if creature.Rarity == rarity then
			count += 1
		end
	end
	return count
end

function RouletteRules.CreatureChances(kind: string, layerNumber: number?, luck: number?)
	local out = {}
	if kind == "MythicBlock" then
		local product = MonetizationConfig.GetProduct("MythicBlock")
		for _, creature in CreatureConfig.Creatures do
			local chance = RevealRules.Chance("MythicBlock", { Rarity = creature.Rarity, Odds = product and product.Odds })
			if chance then
				table.insert(out, { Id = creature.Id, Rarity = creature.Rarity, Chance = chance, Helped = false })
			end
		end
		return out
	end
	if kind == "Present" then
		-- the Present Block's own pool and odds (the holiday creatures), as its reveal works them out
		for _, entry in EventRules.PresentChance(EventConfig.Christmas, layerNumber or 1, CreatureConfig) do
			local creature = CreatureConfig.Get(entry.Id)
			local chance = RevealRules.Chance("Present", { Chance = entry.Chance })
			if creature and chance then
				table.insert(out, { Id = creature.Id, Rarity = creature.Rarity, Chance = chance, Helped = false })
			end
		end
		return out
	end
	local layer = LayerConfig.Get(layerNumber or 1) or LayerConfig.Get(1)
	local args = { Layer = layer.Number, Luck = if LuckRules.TakesLuck(kind) then luck else 1 }
	local lowest = if kind == "Guarantee" then (ORDER[CreatureConfig.FirstRunGuarantee.Rarity] or 0)
		elseif kind == "Pity" and LayerConfig.Pity then (ORDER[LayerConfig.Pity.Rarity] or 0)
		else 0
	for _, creature in CreatureConfig.PoolForLayer(layer.Number) do
		args.Rarity = creature.Rarity
		local chance = RevealRules.Chance(if kind == "Pity" then "Pity" else "Normal", args)
		if chance and (ORDER[creature.Rarity] or 0) >= lowest and countIn(CreatureConfig.PoolForLayer(layer.Number), creature.Rarity) > 0 then
			table.insert(out, { Id = creature.Id, Rarity = creature.Rarity, Chance = chance,
				Helped = RevealRules.LuckHelped(kind, creature.Rarity, luck) })
		end
	end
	return out
end

-- a weighted pick: weights[i] >= 0, u in [0, 1)
local function pick(weights: { number }, u: number): number
	local total = 0
	for _, w in weights do
		total += w
	end
	local at, sum = u * total, 0
	for i, w in weights do
		sum += w
		if at < sum then
			return i
		end
	end
	return #weights
end

local VARIANT_LIST = {}
for _, variant in VariantConfig.Variants do
	if variant.OneIn then
		table.insert(VARIANT_LIST, variant)
	end
end

-- One step: a creature from the roll's pool (its CreatureChances entry), a variant and a title. Its "1 in X" is worked
-- out exactly as the final reveal's (RevealRules.ResultChance: the creature's chance x the variant's x the title's, the
-- roll's luck on both; VariantRules.OneIn), and its clover by the same rule (RevealRules.Lucky).
local function candidate(entry, variantId: string, titleId: string?, luck: number)
	local chance = entry.Chance * VariantRules.Chance(variantId, luck)
	if titleId ~= nil then
		chance *= TitleRules.Chance(titleId, luck, entry.Id)
	end
	return { CreatureId = entry.Id, Variant = variantId, Title = titleId, OneIn = VariantRules.OneIn(chance),
		Lucky = RevealRules.Lucky(entry.Helped, variantId, titleId, luck) }
end

-- a title rolled like the real roll's: weighted by the title table, with the roll's luck (most are Common)
local function rollTitle(random, luck: number, creatureId: string): string
	return TitleRules.Roll(random(), luck, creatureId)
end

function RouletteRules.Candidates(args)
	local random = args.Random
	local chances = args.Chances or {}
	local result = args.Result
	local count = math.max(2, args.Count or 8)
	local luck = args.VariantLuck or 1
	local tune = RouletteConfig.Candidates
	local creatureWeights = {}
	for i, entry in chances do
		creatureWeights[i] = entry.Chance ^ tune.Flatten
	end
	local variantWeights = {}
	for i, variant in VARIANT_LIST do
		variantWeights[i] = (1 / VariantRules.Chance(variant.Id, luck)) ^ -tune.VariantFlatten
	end
	local entryOf = {}
	for _, entry in chances do
		entryOf[entry.Id] = entry
	end
	local function same(a, b): boolean
		return a ~= nil and b ~= nil and a.CreatureId == b.CreatureId and a.Variant == b.Variant
	end
	local list = {}
	if #chances > 0 then
		for i = 1, count - 1 do
			local entry, variantId, made
			for _ = 1, 6 do -- (never the same step twice running, nor the result just before it lands)
				entry = chances[pick(creatureWeights, random())]
				variantId = "Normal"
				if random() < tune.VariantShare then
					variantId = VARIANT_LIST[pick(variantWeights, random())].Id
				end
				made = candidate(entry, variantId, rollTitle(random, luck, entry.Id), luck)
				if not same(made, list[i - 1]) and not (i == count - 1 and made.CreatureId == result.CreatureId) then
					break
				end
			end
			list[i] = made
		end
		-- the near miss: the step before the landing rarer than the result, when the pool has one
		local resultRarity = (CreatureConfig.Get(result.CreatureId) or {}).Rarity
		if tune.NearMiss and count >= 3 and resultRarity then
			local rarer = {}
			for _, entry in chances do
				if (ORDER[entry.Rarity] or 0) > (ORDER[resultRarity] or 0) then
					table.insert(rarer, entry)
				end
			end
			if #rarer > 0 then
				-- (its creature is rarer; its title is rolled like any other step's, never forced to a rare one)
				local picked = rarer[math.floor(random() * #rarer) + 1]
				list[count - 1] = candidate(picked, "Normal", rollTitle(random, luck, picked.Id), luck)
			end
		end
	end
	-- the landing: the real result with its real title, and the server's own "1 in X" (the final reveal's number)
	local variantId = VariantRules.IdOf(result.Variant)
	local titleId = TitleRules.IdOf(result.Title)
	local landing = { CreatureId = result.CreatureId, Variant = variantId, Title = titleId, OneIn = result.OneIn,
		Lucky = result.Lucky == true, Result = true }
	if landing.OneIn == nil and entryOf[result.CreatureId] then
		local worked = candidate(entryOf[result.CreatureId], variantId, titleId, luck)
		landing.OneIn = worked.OneIn
		if result.Lucky == nil then
			landing.Lucky = worked.Lucky
		end
	end
	table.insert(list, landing)
	return list
end

function RouletteRules.Shown(step, guaranteed: boolean?)
	if guaranteed then
		return { Text = "", Title = nil, TitleTier = 0, Clover = false }
	end
	local title = TitleRules.Get(step.Title)
	return {
		Text = (RevealRules.Label(step.OneIn, false)),
		Title = if title then title.Id else nil,
		TitleTier = TitleRules.Tier(step.Title),
		Clover = step.Lucky == true and step.OneIn ~= nil,
	}
end

function RouletteRules.GrandTimeline(kind: string, tier: number, reduced: boolean?)
	local grand = RouletteConfig.Grand[kind]
	local line = { Grand = kind }
	line.Break = grand.BuildUp
	line.Pulses = table.clone(grand.Pulses)
	line.RouletteStart = line.Break + TIMING.Pop
	line.Steps = { line.RouletteStart }
	local eased = grand.Steps - 2 -- (up to the tease, slowing down)
	for i = 1, eased - 1 do
		local k = (i - 1) / math.max(1, eased - 2)
		line.Steps[i + 1] = line.Steps[i] + TIMING.FirstGap + (grand.LastGap - TIMING.FirstGap) * k ^ TIMING.Ease
	end
	line.Tease = line.Steps[#line.Steps]
	line.NearMiss = line.Tease + grand.TeaseGap
	table.insert(line.Steps, line.NearMiss)
	line.Landed = line.NearMiss + grand.Silence
	table.insert(line.Steps, line.Landed)
	line.Slam = line.Landed + grand.HitAt
	local rungs = if tier >= grand.LadderFrom then tier else 0 -- (below "Super Lucky!" the title is the peak)
	local climb, ends = RouletteRules.Climb(rungs, line.Slam + grand.RungsAfter, true, reduced)
	line.Climb, line.Rungs = climb, RouletteRules.ClimbTimes(climb)
	line.Reveal = math.max(if rungs > 0 then ends else 0, line.Slam + grand.RevealAfter)
	line.Leave = line.Reveal + grand.RevealHold
	line.End = line.Leave + TIMING.Bars.Out
	return line
end

function RouletteRules.GrandCandidates(args)
	local list = RouletteRules.Candidates(args)
	local count = #list
	local result = args.Result
	local rarity = (CreatureConfig.Get(result.CreatureId) or {}).Rarity
	if count < 3 or not rarity then
		return list
	end
	local same, lesser = {}, {}
	for _, entry in args.Chances or {} do
		if entry.Rarity == rarity and entry.Id ~= result.CreatureId then
			table.insert(same, entry)
		elseif (ORDER[entry.Rarity] or 0) < (ORDER[rarity] or 0) then
			table.insert(lesser, entry)
		end
	end
	local random = args.Random
	local luck = args.VariantLuck or 1
	local tease
	if #same > 0 then
		local picked = same[math.floor(random() * #same) + 1]
		tease = candidate(picked, "Normal", rollTitle(random, luck, picked.Id), luck)
	else
		local own = nil
		for _, entry in args.Chances or {} do
			if entry.Id == result.CreatureId then
				own = entry
			end
		end
		tease = if own then candidate(own, "Normal", rollTitle(random, luck, own.Id), luck)
			else { CreatureId = result.CreatureId, Variant = "Normal", Title = list[count].Title, OneIn = list[count].OneIn, Lucky = list[count].Lucky }
	end
	list[count - 2] = tease
	if #lesser > 0 then
		-- the near miss: one of the rarest lesser creatures, so it reads as "almost"
		table.sort(lesser, function(a, b)
			return (ORDER[a.Rarity] or 0) > (ORDER[b.Rarity] or 0)
		end)
		local top = ORDER[lesser[1].Rarity]
		local best = {}
		for _, entry in lesser do
			if ORDER[entry.Rarity] == top then
				table.insert(best, entry)
			end
		end
		local picked = best[math.floor(random() * #best) + 1]
		list[count - 1] = candidate(picked, "Normal", rollTitle(random, luck, picked.Id), luck)
	end
	return list
end

function RouletteRules.RevealLevel(rarity: string?, variant: string?, oneIn: number?): number
	local levels = RouletteConfig.RevealLevels
	local level = levels[rarity or "Common"] or 1
	local tier = RouletteRules.LadderTier(oneIn)
	if tier >= levels.TopFromTier then
		return levels.Top
	end
	if variant and variant ~= "Normal" then
		level = math.max(level, tier)
	end
	return math.clamp(level, 1, levels.Top)
end

return RouletteRules
