--[[
RouletteRules: the roulette reveal's pure rules (docs/GAME_DESIGN.md, "The rescue moment"; numbers in RouletteConfig).
Shared by the client (RescueReveal) and the specs.

  LadderTier(oneIn) -> number         0 (no rung: under 1 in 10) .. #Ladder (ABSOLUTE ZERO!, 1 in a trillion or rarer)
  Rung(tier) -> ladder entry?         RouletteConfig.Ladder[tier]
  IsFull(args) -> (boolean, reason)   the full roulette or the quick version. args: { Reduced, First, FirstVariant,
                                      OneIn, SinceLast (seconds since the last full one, nil = never) }
  StepCount(tier) -> number           the roulette's steps: Steps.Min for no rung .. Steps.Max at the top
  Gaps(count, tier) -> { number }     the time from each step to the next (count - 1 of them), slowing down (ease-out)
  Timeline(tier, count?) -> { ... }   when everything happens (seconds from the start), the total in End
  CreatureChances(kind, layer, luck) -> { { Id, Rarity, Chance } }   every creature the roll could have given, and its
                                      real chance (RevealRules.Chance split per creature): "Normal" with luck,
                                      "MythicBlock" the Mythic Block's odds, otherwise ("Present", "Guarantee") the
                                      layer's odds without luck
  Candidates(args) -> { { CreatureId, Variant, OneIn } }   the roulette's steps, the last one the real result.
                                      args: { Chances, VariantLuck, Result = { CreatureId, Variant, OneIn }, Count,
                                      Random = function() -> [0, 1) }
  Grand(rarity) -> "Legendary" | "Mythic" | nil   the grand reveal's kind (RouletteConfig.Grand)
  GrandTimeline(kind, tier) -> { ... }   the grand reveal's moments: Break, Pulses, Steps (the last three: the tease, the
                                      near miss, the final press), Tease, NearMiss, Landed, Slam, Rungs (none below the
                                      kind's LadderFrom: "Super Lucky!"), Reveal, Leave, End
  GrandCandidates(args) -> list       Candidates, then the tease: the step before last but one a silhouette of the
                                      result's rarity (another creature when the pool has one), the next a lesser one
  ShownOneIn(oneIn, kind, rarity) -> number?   the "1 in X" players see for a roll of this kind and a creature of this
                                      rarity (RouletteConfig.ShownOdds): the real odds times the rarity's multiplier, a
                                      bought Mythic Block's real odds unchanged
  RevealLevel(rarity, variant, oneIn) -> 1..7   the reveal bloom's level (RouletteConfig.RevealLevels): the rarity's,
                                      lifted to the result's ladder tier when it is a variant; Top from TopFromTier for any
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local LayerConfig = require(ReplicatedStorage.LayerConfig)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local RevealRules = require(ReplicatedStorage.RevealRules)
local RouletteConfig = require(ReplicatedStorage.RouletteConfig)
local VariantConfig = require(ReplicatedStorage.VariantConfig)
local VariantRules = require(ReplicatedStorage.VariantRules)

local RouletteRules = {}

local LADDER = RouletteConfig.Ladder
local TIMING = RouletteConfig.Timing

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
	if args.SinceLast == nil or args.SinceLast >= RouletteConfig.Full.CooldownSeconds then
		return true, "the first in " .. RouletteConfig.Full.CooldownSeconds .. " s"
	end
	return false, "quick"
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
	line.Rungs = {}
	local at = line.Landed + TIMING.Land
	for rung = 1, tier do
		line.Rungs[rung] = at
		at += TIMING.Rung
	end
	if tier > 0 then
		at += TIMING.TopRung
	end
	line.Reveal = at
	line.Leave = line.Reveal + TIMING.Fill + byTier(TIMING.RevealHold, tier)
	line.End = line.Leave + TIMING.Bars.Out
	return line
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
				table.insert(out, { Id = creature.Id, Rarity = creature.Rarity, Chance = chance })
			end
		end
		return out
	end
	local layer = LayerConfig.Get(layerNumber or 1) or LayerConfig.Get(1)
	local args = { Layer = layer.Number, Luck = if kind == "Normal" then luck else 1 }
	for _, creature in CreatureConfig.PoolForLayer(layer.Number) do
		args.Rarity = creature.Rarity
		local chance = RevealRules.Chance("Normal", args)
		if chance and countIn(CreatureConfig.PoolForLayer(layer.Number), creature.Rarity) > 0 then
			table.insert(out, { Id = creature.Id, Rarity = creature.Rarity, Chance = chance })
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
	local chanceOf = {}
	for _, entry in chances do
		chanceOf[entry.Id] = entry.Chance
	end
	local function candidate(entry, variantId: string)
		local chance = entry.Chance * VariantRules.Chance(variantId, luck)
		return { CreatureId = entry.Id, Variant = variantId, OneIn = VariantRules.OneIn(chance) }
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
				made = candidate(entry, variantId)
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
				list[count - 1] = candidate(rarer[math.floor(random() * #rarer) + 1], "Normal")
			end
		end
	end
	-- the landing: the real result, with the server's own "1 in X"
	local variantId = VariantRules.IdOf(result.Variant)
	local oneIn = result.OneIn
	if oneIn == nil and chanceOf[result.CreatureId] then
		oneIn = VariantRules.OneIn(chanceOf[result.CreatureId] * VariantRules.Chance(variantId, luck))
	end
	table.insert(list, { CreatureId = result.CreatureId, Variant = variantId, OneIn = oneIn, Result = true })
	return list
end

function RouletteRules.GrandTimeline(kind: string, tier: number)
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
	line.Rungs = {}
	local at = line.Slam + grand.RungsAfter
	local rungs = if tier >= grand.LadderFrom then tier else 0 -- (below "Super Lucky!" the title is the peak)
	for rung = 1, rungs do
		line.Rungs[rung] = at
		at += grand.Rung
	end
	line.Reveal = math.max(if rungs > 0 then at + 0.15 else 0, line.Slam + grand.RevealAfter)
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
	local tease
	if #same > 0 then
		local entry = same[math.floor(random() * #same) + 1]
		tease = { CreatureId = entry.Id, Variant = "Normal", OneIn = VariantRules.OneIn(entry.Chance) }
	else
		tease = { CreatureId = result.CreatureId, Variant = "Normal", OneIn = list[count].OneIn }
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
		local entry = best[math.floor(random() * #best) + 1]
		list[count - 1] = { CreatureId = entry.Id, Variant = "Normal", OneIn = VariantRules.OneIn(entry.Chance) }
	end
	return list
end

function RouletteRules.ShownOneIn(oneIn: number?, kind: string?, rarity: string?): number?
	if type(oneIn) ~= "number" or oneIn ~= oneIn then
		return nil
	end
	local shown = RouletteConfig.ShownOdds
	if shown.RealFor[kind or "Normal"] then
		return oneIn
	end
	return oneIn * (shown.ByRarity[rarity or "Common"] or shown.ByRarity.Common)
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
