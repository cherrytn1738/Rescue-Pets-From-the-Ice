--[[
RevealRules: the rescue reveal's "1 in X" (docs/GAME_DESIGN.md, "The rescue moment"). Pure; shared by the server
(IceBlockService works X out when it rolls a block, and sends it with the rescue) and the specs.

X is how rare this creature was in the roll that made the block: 1 / (the rarity's chance / the creatures of that
rarity that roll could pick).
  - "Normal": the layer's odds with the player's luck at that moment (BlockRules.Odds), split evenly among the
    rarity's creatures in the layer's pool (CreatureConfig.PoolForLayer).
  - "Guarantee" (the first run's guaranteed Rare): its normal odds, without luck (the guarantee only raised it).
  - "Pity" (LayerConfig.Pity: the counted block that finds the pity's count at its limit less one, BlockRules.PityDue): rolled with the player's luck,
    a lower result raised to the pity's rarity. A rarer creature keeps its normal odds (the pity didn't change them); a
    creature of the pity's rarity gets that rarity's share plus everything below it (the raised results).
  - "MythicBlock": the Mythic Block's own odds, split among the rarity's creatures in the whole roster.
  - "Present": the Present Block's own odds (EventRules.PresentChance: the present's chance x the creature's share).

  RevealRules.Chance(kind, args) -> number in (0, 1], or nil
      args: { Layer = number, Rarity = string, Luck = number?, Odds = Mythic Block odds, Chance = a Present's chance,
              CreatureId = the creature (ResultChance's title odds for it: TitleRules.Odds) }
  RevealRules.OneIn(chance) -> number   1 / chance, rounded sensibly (RevealRules.Round)
  RevealRules.Round(x) -> number         under 100: the nearest whole number (at least 1); under 1,000: the nearest 10;
                                         under 10,000: the nearest 100; then the nearest 1,000
  RevealRules.Format(x) -> string        "1 in 5", "1 in 67", "1 in 400", "1 in 1,200"
  RevealRules.LuckHelped(kind, rarity, luck) -> boolean   luck raised this creature's chance in the roll
  RevealRules.Lucky(creatureHelped, variant, title, variantLuck) -> boolean   the small clover beside a "1 in X": luck
                                         raised the creature's chance (LuckHelped), or the roll had luck (variantLuck
                                         over 1) and the result is a variant or a Rare-or-rarer title. The final reveal
                                         and every roulette candidate follow it.
  RevealRules.ResultChance(kind, args, variant, variantLuck, title?) -> number?   the exact result's chance as rolled:
                                         the creature's (Chance) x its variant's (VariantRules.Chance with variantLuck: the
                                         player's full luck on a Normal block, none on the others) x its title's
                                         (TitleRules.Chance, the same luck) when a title is given. Every "1 in X" a player
                                         sees is VariantRules.OneIn of this: the real odds, never inflated.
  RevealRules.IsGuaranteed(kind, atLeast, rarity) -> boolean   the first run's guaranteed Rare: rolled as "Guarantee"
                                         and landing on the guarantee's rarity (its odds were raised to certain)
  RevealRules.Label(oneIn, guaranteed) -> (text, gift)   the reveal's line over the card: "Guaranteed!" with the gift
                                         badge for a guaranteed reveal (never a "1 in X"), else the real "1 in X" or ""
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlockRules = require(ReplicatedStorage.BlockRules)
local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local LayerConfig = require(ReplicatedStorage.LayerConfig)
local LuckConfig = require(ReplicatedStorage.LuckConfig)
local LuckRules = require(ReplicatedStorage.LuckRules)

local RevealRules = {}

local ORDER = {}
for index, rarity in CreatureConfig.Rarities do
	ORDER[rarity.Id] = index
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

function RevealRules.Chance(kind: string, args): number?
	if kind == "Present" then
		local chance = tonumber(args.Chance)
		return if chance and chance > 0 then math.min(chance, 1) else nil
	end
	if kind == "MythicBlock" then
		local share = nil
		for _, entry in args.Odds or {} do
			if entry.Name == args.Rarity then
				share = entry.Chance
			end
		end
		local count = countIn(CreatureConfig.Creatures, args.Rarity)
		return if share and share > 0 and count > 0 then share / count else nil
	end
	local layer = LayerConfig.Get(args.Layer)
	if not layer then
		return nil
	end
	local luck = if LuckRules.TakesLuck(kind) then args.Luck else 1
	local percent = nil
	local floor = if kind == "Pity" and LayerConfig.Pity then ORDER[LayerConfig.Pity.Rarity] else nil
	if floor and (ORDER[args.Rarity] or 0) < floor then
		return nil -- (the pity's block never holds anything lower)
	end
	local below = 0 -- (the pity's rarity also takes every lower result: they were raised to it)
	for _, entry in BlockRules.Odds(layer, luck) do
		if entry.Rarity == args.Rarity then
			percent = entry.Percent
		elseif floor and (ORDER[entry.Rarity] or 0) < floor then
			below += entry.Percent
		end
	end
	if percent and floor and ORDER[args.Rarity] == floor then
		percent += below
	end
	local count = countIn(CreatureConfig.PoolForLayer(layer.Number), args.Rarity)
	if not percent or percent <= 0 or count == 0 then
		return nil
	end
	return math.min(percent / 100 / count, 1)
end

function RevealRules.Round(x: number): number
	if x ~= x or x == math.huge then
		return 1
	end
	if x < 100 then
		return math.max(1, math.floor(x + 0.5))
	elseif x < 1000 then
		return math.floor(x / 10 + 0.5) * 10
	elseif x < 10000 then
		return math.floor(x / 100 + 0.5) * 100
	end
	return math.floor(x / 1000 + 0.5) * 1000
end

function RevealRules.OneIn(chance: number?): number?
	if type(chance) ~= "number" or chance ~= chance or chance <= 0 then
		return nil
	end
	return RevealRules.Round(1 / chance)
end

function RevealRules.Format(x: number): string
	local digits = tostring(math.floor(x))
	local grouped = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	grouped = string.gsub(grouped, "^,", "")
	return "1 in " .. grouped
end

function RevealRules.LuckHelped(kind: string, rarity: string, luck: number?): boolean
	if kind == "Pity" and LayerConfig.Pity and (ORDER[rarity] or 0) <= ORDER[LayerConfig.Pity.Rarity] then
		return false -- (the pity's rarity was certain on its block: luck didn't raise it)
	end
	return LuckRules.TakesLuck(kind) and (tonumber(luck) or 1) > 1 + 1e-9 and (ORDER[rarity] or 0) >= ORDER[LuckConfig.FromRarity]
end

function RevealRules.Lucky(creatureHelped: boolean?, variant: string?, title: string?, variantLuck: number?): boolean
	if creatureHelped then
		return true
	end
	if (tonumber(variantLuck) or 1) <= 1 + 1e-9 then
		return false
	end
	local VariantRules = require(ReplicatedStorage.VariantRules)
	local TitleRules = require(ReplicatedStorage.TitleRules)
	return VariantRules.IdOf(variant) ~= "Normal" or TitleRules.Tier(title) >= 2
end

-- The first run's guaranteed Rare and the pity's Epic: a block rolled as "Guarantee" or "Pity" whose creature has
-- exactly the floor's rarity. The floor made that rarity certain, so no "1 in X" would be honest: the reveal says
-- "Guaranteed!" instead. One that rolled rarer by itself (an Epic on the guarantee's block, a Legendary on the pity's)
-- keeps its real odds: the floor didn't change those.
function RevealRules.IsGuaranteed(kind: string, atLeast: string?, rarity: string?): boolean
	return (kind == "Guarantee" or kind == "Pity") and atLeast ~= nil and rarity == atLeast
end

RevealRules.GuaranteedText = "Guaranteed!"

-- The text over the reveal's card, and whether the gift badge goes beside it: "Guaranteed!" and the gift for a
-- guaranteed reveal, whatever number comes with it; otherwise the real odds ("1 in X", VariantRules.Format), or nothing.
function RevealRules.Label(oneIn: number?, guaranteed: boolean?): (string, boolean)
	if guaranteed then
		return RevealRules.GuaranteedText, true
	end
	if type(oneIn) == "number" and oneIn == oneIn and oneIn >= 1 then
		return require(ReplicatedStorage.VariantRules).Format(oneIn), false
	end
	return "", false
end

-- (VariantRules is required here, not at the top: VariantRules doesn't need RevealRules, so no cycle either way)
function RevealRules.ResultChance(kind: string, args, variant: string?, variantLuck: number?, title: string?): number?
	local creatureChance = RevealRules.Chance(kind, args)
	if not creatureChance then
		return nil
	end
	local VariantRules = require(ReplicatedStorage.VariantRules)
	local chance = creatureChance * VariantRules.Chance(VariantRules.IdOf(variant), variantLuck)
	if title ~= nil then
		local TitleRules = require(ReplicatedStorage.TitleRules)
		chance *= TitleRules.Chance(title, variantLuck, args.CreatureId) -- (for that creature: no title repeats its name)
	end
	return chance
end

return RevealRules
