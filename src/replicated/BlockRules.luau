--[[
BlockRules: the ice block's pure rules (docs/GAME_DESIGN.md, "Glacier depth" and "The ice block"),
shared by the server (IceBlockService), the client's ice look and the specs.

  Odds(layer, luck)                the layer's odds { { Rarity, Percent } } with luck (a multiplier, 1 or nil
                                   = none: LuckRules.ApplyOdds)
  RollRarity(layer, roll, luck)    the rarity for a roll in [0, 100): walks the layer's odds with luck.
  RollCreature(layerNumber, rarityRoll, pickRoll, luck, atLeast)  the creature: the rarity (raised to
                                   atLeast when given and the roll is lower), then one of the
                                   pool's creatures of that rarity (pickRoll in [0, 1)). A rarity
                                   with nobody in the pool falls back to the next rarity down.
  NeedsFirstRunGuarantee(rebirths, rescued, bookSeen, guarantee)  the rarity the next block must
                                   be at least (CreatureConfig.FirstRunGuarantee), or nil: only
                                   with 0 rebirths, from rescue number ByRescue on, while no
                                   creature of that rarity or better is in the book (holiday
                                   creatures don't count).
  PityDue(count, layerNumber)      the pity's rarity (LayerConfig.Pity) when the next block from the ice must be at
                                   least that: count (the save's Pity, rescues since the last of that rarity or rarer) has
                                   reached After - 1 and the layer's pool has that rarity; else nil.
  PityAfter(count, rarity)         the count after a rescue of that rarity: 0 for the pity's rarity or rarer, else + 1.
  PityFromLevel()                  the first block level whose layer's pool has the pity's rarity (21: Ancient Ice).
  PityLeft(count, level, isPityBlock)  the most rescues until a creature of the pity's rarity or rarer, the block in
                                   progress (at `level`) included: 1 on the pity's own block. Always kept: the pity's
                                   block goes before a waiting Mythic Block and is never wrapped as a Present.
  NextFloor(rebirths, rescued, bookSeen, count, layerNumber) -> (atLeast?, kind)   how the next block from the ice
                                   rolls: "Pity" (the pity's rarity at least, with luck), "Guarantee" (the first run's
                                   guaranteed Rare, without luck) or "Normal" (nil).
  RollMythicBlock(odds, roll, pickRoll)  the Mythic Block product's creature: the rarity from its own
                                   odds ({ { Name, Chance } }, adding up to 1; roll in [0, 1)), then one
                                   of that rarity from the whole roster, so its odds hold on any layer.
  Height(level)                    the block's height in studs (14 at level 1, 20 by level 50).
  CrackStage(hpLeft, hpMax)        0-4: how many of the crack stages (20/40/60/80%) are reached.
  DamageShare(hpLeft, hpMax)       0-1.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local LayerConfig = require(ReplicatedStorage.LayerConfig)
local LuckRules = require(ReplicatedStorage.LuckRules)

local BlockRules = {}

local RARITY_ORDER = {}
for index, rarity in CreatureConfig.Rarities do
	RARITY_ORDER[rarity.Id] = index
end

-- The layer's odds as an ordered list { { Rarity, Percent } }, with the player's luck (a multiplier, 1 = none): the
-- rarities get its square root (LuckRules.RarityLuck, then LuckRules.ApplyOdds).
function BlockRules.Odds(layer, luck: number?)
	local list = {}
	for _, rarity in CreatureConfig.Rarities do
		local percent = layer.Odds[rarity.Id]
		if percent and percent > 0 then
			table.insert(list, { Rarity = rarity.Id, Percent = percent })
		end
	end
	return LuckRules.ApplyOdds(list, LuckRules.RarityLuck(luck))
end

function BlockRules.RollRarity(layer, roll: number, luck: number?): string
	local odds = BlockRules.Odds(layer, luck)
	local total = 0
	for _, entry in odds do
		total += entry.Percent
	end
	local at = roll * total / 100
	for _, entry in odds do
		if at < entry.Percent then
			return entry.Rarity
		end
		at -= entry.Percent
	end
	return odds[#odds].Rarity
end

function BlockRules.RollMythicBlock(odds, roll: number, pickRoll: number)
	local rarity = odds[#odds].Name
	local at = roll
	for _, entry in odds do
		if at < entry.Chance then
			rarity = entry.Name
			break
		end
		at -= entry.Chance
	end
	local matching = {}
	for _, creature in CreatureConfig.Creatures do
		if creature.Rarity == rarity then
			table.insert(matching, creature)
		end
	end
	return matching[math.clamp(math.floor(pickRoll * #matching) + 1, 1, #matching)]
end

function BlockRules.NeedsFirstRunGuarantee(rebirths: number, rescued: number, bookSeen, guarantee): string?
	if rebirths ~= 0 or rescued + 1 < guarantee.ByRescue then
		return nil
	end
	local wanted = RARITY_ORDER[guarantee.Rarity]
	for creatureId, count in bookSeen do
		local creature = CreatureConfig.Get(creatureId)
		-- (a holiday creature from a Present Block doesn't count: the guarantee is a Rare of the main roster)
		if creature and not creature.Holiday and count > 0 and RARITY_ORDER[creature.Rarity] >= wanted then
			return nil
		end
	end
	return guarantee.Rarity
end

local function poolHas(layerNumber: number, rarity: string): boolean
	for _, creature in CreatureConfig.PoolForLayer(layerNumber) do
		if creature.Rarity == rarity then
			return true
		end
	end
	return false
end

function BlockRules.PityDue(count: number?, layerNumber: number): string?
	local pity = LayerConfig.Pity
	if not pity or (tonumber(count) or 0) < pity.After - 1 or not poolHas(layerNumber, pity.Rarity) then
		return nil
	end
	return pity.Rarity
end

function BlockRules.PityAfter(count: number?, rarity: string): number
	local pity = LayerConfig.Pity
	if not pity then
		return 0
	end
	if (RARITY_ORDER[rarity] or 0) >= RARITY_ORDER[pity.Rarity] then
		return 0
	end
	return (tonumber(count) or 0) + 1
end

function BlockRules.PityFromLevel(): number?
	local pity = LayerConfig.Pity
	if not pity then
		return nil
	end
	for _, layer in LayerConfig.Layers do
		if poolHas(layer.Number, pity.Rarity) then
			return layer.MinLevel
		end
	end
	return nil
end

function BlockRules.PityLeft(count: number?, level: number, isPityBlock: boolean?): number?
	local pity = LayerConfig.Pity
	local fromLevel = BlockRules.PityFromLevel()
	if not pity or not fromLevel then
		return nil
	end
	if isPityBlock then
		return 1
	end
	-- the block in progress is one rescue; the next block comes at level + 1 with the count one higher (unless this one
	-- resets it, which only comes sooner), and the pity's block is the first at count After - 1 from fromLevel down
	return 2 + math.max(pity.After - (tonumber(count) or 0) - 2, fromLevel - level - 1, 0)
end

function BlockRules.NextFloor(rebirths: number, rescued: number, bookSeen, count: number?, layerNumber: number): (string?, string)
	local guarantee = BlockRules.NeedsFirstRunGuarantee(rebirths, rescued, bookSeen, CreatureConfig.FirstRunGuarantee)
	local pity = BlockRules.PityDue(count, layerNumber)
	if pity and (not guarantee or RARITY_ORDER[pity] >= RARITY_ORDER[guarantee]) then
		return pity, "Pity"
	end
	if guarantee then
		return guarantee, "Guarantee"
	end
	return nil, "Normal"
end

function BlockRules.RollCreature(layerNumber: number, rarityRoll: number, pickRoll: number, luck: number?, atLeast: string?)
	local layer = LayerConfig.Get(layerNumber)
	local rarity = BlockRules.RollRarity(layer, rarityRoll, luck)
	if atLeast and RARITY_ORDER[atLeast] and RARITY_ORDER[rarity] < RARITY_ORDER[atLeast] then
		rarity = atLeast
	end
	local pool = CreatureConfig.PoolForLayer(layerNumber)
	for index = RARITY_ORDER[rarity], 1, -1 do
		local wanted = CreatureConfig.Rarities[index].Id
		local matching = {}
		for _, creature in pool do
			if creature.Rarity == wanted then
				table.insert(matching, creature)
			end
		end
		if #matching > 0 then
			return matching[math.clamp(math.floor(pickRoll * #matching) + 1, 1, #matching)]
		end
	end
	return pool[1]
end

function BlockRules.Height(level: number): number
	local block = LayerConfig.Block
	local t = math.clamp((level - 1) / 49, 0, 1)
	return block.HeightAtFirstLevel + (block.HeightAtLevel50 - block.HeightAtFirstLevel) * t
end

function BlockRules.DamageShare(hpLeft: number, hpMax: number): number
	if hpMax <= 0 then
		return 1
	end
	return math.clamp(1 - hpLeft / hpMax, 0, 1)
end

function BlockRules.CrackStage(hpLeft: number, hpMax: number): number
	local percent = BlockRules.DamageShare(hpLeft, hpMax) * 100 + 1e-9 -- (20% of 100 HP is 20%, not 19.999...)
	local stage = 0
	for index, threshold in LayerConfig.Block.CrackStages do
		if threshold < 100 and percent >= threshold then
			stage = index
		end
	end
	return stage
end

return BlockRules
