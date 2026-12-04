--[[
LuckRules: luck's pure rules (docs/GAME_DESIGN.md, "Luck"; numbers in LuckConfig). Shared by the server (LuckService,
IceBlockService), the client (the Luck panel) and the specs.

  Multiplier(bonuses) -> L          1 + the sum of the bonuses ({ { Source, Bonus } } or a list of numbers), at most
                                    LuckConfig.Cap, never below 1
  Bonuses(state) -> { { Source, Bonus } }  the bonuses a player has, in LuckConfig.Sources order (only those above 0).
                                    state: { LuckyIce = bool, PotionLeft = seconds, ServerLuck = bool,
                                    Rebirths = number, GoldenBook = bool, Debug = number? }
  ApplyOdds(list, L) -> list        a layer's odds ({ { Rarity, Percent } }, adding up to 100) with luck: every rarity
                                    from LuckConfig.FromRarity up times L, the extra taken from Common, then Uncommon;
                                    if those run out, the lucky rarities share what's left in proportion (100% in all)
  PotionAdd(left, seconds) -> left  a potion's seconds added to what's left (at most Potion.MaxSeconds)
  PotionTick(left, dt) -> left      the potion's time after dt seconds in the game (never below 0)
  RankOf(rebirths) -> number        the rebirth rank luck counts (0-10)
  RarityLuck(L) -> number           the multiplier the rarities get: sqrt(L) (variants get the full L)
  ForBlock(kind, luck) -> number    the luck a block of this kind rolls with: a "Normal" block the player's luck; a
                                    "MythicBlock" (fixed, published odds), a "Present" and the first run's "Guarantee"
                                    none (1)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local LuckConfig = require(ReplicatedStorage.LuckConfig)
local RebirthConfig = require(ReplicatedStorage.RebirthConfig)

local LuckRules = {}

local ORDER = {}
for index, rarity in CreatureConfig.Rarities do
	ORDER[rarity.Id] = index
end

function LuckRules.Multiplier(bonuses): number
	local total = 1
	for _, entry in bonuses or {} do
		local bonus = if type(entry) == "table" then entry.Bonus else entry
		if type(bonus) == "number" and bonus == bonus and bonus > 0 then
			total += bonus
		end
	end
	return math.clamp(total, 1, LuckConfig.Cap)
end

function LuckRules.RankOf(rebirths: number?): number
	return math.clamp(math.floor(tonumber(rebirths) or 0), 0, #RebirthConfig.Ranks)
end

function LuckRules.Bonuses(state)
	local values = {
		LuckyIce = if state.LuckyIce then LuckConfig.LuckyIce else 0,
		Potion = if (state.PotionLeft or 0) > 0 then LuckConfig.Potion.Bonus else 0,
		ServerLuck = if state.ServerLuck then LuckConfig.ServerLuck.Bonus else 0,
		Rank = LuckRules.RankOf(state.Rebirths) * LuckConfig.PerRank,
		GoldenBook = if state.GoldenBook then LuckConfig.GoldenBook else 0,
		Debug = if type(state.Debug) == "number" then math.max(0, state.Debug) else 0,
	}
	local list = {}
	for _, source in LuckConfig.Sources do
		local bonus = values[source.Id]
		if bonus and bonus > 1e-9 then
			table.insert(list, { Source = source.Id, Bonus = bonus })
		end
	end
	return list
end

function LuckRules.ApplyOdds(list, luck: number?)
	local out = {}
	for _, entry in list do
		table.insert(out, { Rarity = entry.Rarity, Percent = entry.Percent })
	end
	luck = math.clamp(tonumber(luck) or 1, 1, LuckConfig.Cap)
	if luck <= 1 then
		return out
	end
	local from = ORDER[LuckConfig.FromRarity]
	local extra, lucky = 0, 0
	for _, entry in out do
		if ORDER[entry.Rarity] and ORDER[entry.Rarity] >= from then
			extra += entry.Percent * (luck - 1)
			entry.Percent *= luck
			lucky += entry.Percent
		end
	end
	for _, name in LuckConfig.TakeFrom do
		for _, entry in out do
			if entry.Rarity == name and extra > 0 then
				local take = math.min(entry.Percent, extra)
				entry.Percent -= take
				extra -= take
			end
		end
	end
	if extra > 1e-9 and lucky > 0 then
		-- (nothing left to take from: the lucky rarities share what the others leave, in proportion)
		local others = 0
		for _, entry in out do
			if not (ORDER[entry.Rarity] and ORDER[entry.Rarity] >= from) then
				others += entry.Percent
			end
		end
		local scale = (100 - others) / lucky
		for _, entry in out do
			if ORDER[entry.Rarity] and ORDER[entry.Rarity] >= from then
				entry.Percent *= scale
			end
		end
	end
	return out
end

-- The part of luck the rarity gets: its square root (Lucky Ice's x2 is x1.41 on the rarity), so paying for luck doesn't
-- take players to the depth wall twice as fast; variants keep the full multiplier (VariantRules).
function LuckRules.RarityLuck(luck: number?): number
	return math.sqrt(math.clamp(tonumber(luck) or 1, 1, LuckConfig.Cap))
end

function LuckRules.ForBlock(kind: string, luck: number?): number
	if kind == "Normal" then
		return math.clamp(tonumber(luck) or 1, 1, LuckConfig.Cap)
	end
	return 1
end

function LuckRules.PotionAdd(left: number?, seconds: number): number
	return math.min((tonumber(left) or 0) + seconds, LuckConfig.Potion.MaxSeconds)
end

function LuckRules.PotionTick(left: number?, dt: number): number
	return math.max(0, (tonumber(left) or 0) - dt)
end

return LuckRules
