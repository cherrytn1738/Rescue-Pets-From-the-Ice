--[[
PetRules: the pet rules as pure functions (docs/GAME_DESIGN.md, "Pets"), shared by the server
(PetService), the Pets panel and the specs.

  Slots(rebirths, passSlots)     equip slots: 1, plus rebirth ranks (2nd at 3, 3rd at 6, 4th at 10),
                                 plus the slot passes, at most CreatureConfig.Pets.MaxEquipSlots.
  Best(pets, slots)              the uids Equip Best would equip: the highest bonuses.
  CombineGroup(pets, uid, equipped)  the five uids a Golden combine would use for that pet (the pet
                                 itself plus four more non-Golden, unlocked copies of the same creature,
                                 unequipped ones first), or nil when there aren't five (or it's locked).
  KindOf(pet) -> "creature:variant"   a Golden combine needs five of the same kind (creature AND variant; titles don't
                                 count: the Golden pet keeps the rarest title of the five, TitleRules.Best)
  Keeps(pet) -> boolean          never removed to make room or by "Delete all below": locked, Golden, a variant from
                                 Crystal up or a title from Rare up
  GoldenReady(pets) -> { [kind] = uid }   the kinds a Golden combine could be made from now (five
                                 non-Golden, unlocked copies; equipped ones count, as in CombineGroup), each with the
                                 uid of its first copy in display order (the Pets window's "Golden ready" sticker).
                                 The HUD's "!" on PETS shows while it isn't empty.
  Sorted(pets)                   the inventory in display order: best bonus first.
  BelowRarity(pets, rarityId, equipped)  the uids "Delete all below <rarity>" deletes: every pet of a
                                 lower rarity that isn't locked, equipped or Golden.
  SameSet(a, b)                  whether two uid lists hold the same uids (auto-equip's "nothing new").
  Admit(pets, equipped, creatureId) -> "Add" | "Replace" | "Full", uid?
                                 how a new pet (rescued, an advent door, a bought Mythic Block) joins: "Add" while
                                 there's room; with the inventory full (InventorySize), "Replace" names the pet that
                                 makes room (MakeRoom); with none, "Add" again up to OverLimit pets over the size;
                                 past that "Full" (the block waits, the door stays closed: nothing is ever lost).
  MakeRoom(pets, equipped, creatureId) -> uid?   the weakest pet that isn't locked, equipped or Golden, lowest rarity
                                 first, and only of the new pet's rarity or lower.
  MaxPets()                      InventorySize + OverLimit: the most a save holds.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local RebirthConfig = require(ReplicatedStorage.RebirthConfig)
local TitleRules = require(ReplicatedStorage.TitleRules)
local VariantRules = require(ReplicatedStorage.VariantRules)

local PetRules = {}

function PetRules.Slots(rebirths: number, passSlots: number): number
	local pets = CreatureConfig.Pets
	return math.min(pets.MaxEquipSlots, RebirthConfig.PetSlotsFor(rebirths, pets.BaseEquipSlots) + passSlots)
end

local RARITY_RANK = {}
for index, rarity in CreatureConfig.Rarities do
	RARITY_RANK[rarity.Id] = index
end

local function better(a, b): boolean
	local bonusA, bonusB = EconomyRules.PetBonusOf(a), EconomyRules.PetBonusOf(b)
	if bonusA ~= bonusB then
		return bonusA > bonusB
	end
	if a.CreatureId ~= b.CreatureId then
		return a.CreatureId < b.CreatureId
	end
	return a.Uid < b.Uid
end

function PetRules.Sorted(pets)
	local list = table.clone(pets)
	table.sort(list, better)
	return list
end

function PetRules.Best(pets, slots: number)
	local best = {}
	for index, pet in PetRules.Sorted(pets) do
		if index > slots then
			break
		end
		table.insert(best, pet.Uid)
	end
	return best
end

-- A pet's kind for a Golden combine: its creature and its variant (five of the same creature AND variant).
function PetRules.KindOf(pet): string
	return pet.CreatureId .. ":" .. VariantRules.IdOf(pet.Variant)
end

-- Kept like a locked pet: a variant from Crystal up, or a title from Rare up, is never removed to make room or by
-- "Delete all below".
local function keeps(pet): boolean
	return pet.Locked == true or pet.Golden == true or VariantRules.Protected(pet.Variant) or TitleRules.Protected(pet.Title)
end
PetRules.Keeps = keeps

function PetRules.CombineGroup(pets, uid: string, equipped)
	local target
	for _, pet in pets do
		if pet.Uid == uid then
			target = pet
		end
	end
	if not target or target.Golden or target.Locked then
		return nil
	end
	local group = { target.Uid }
	-- unequipped copies first, so a combine takes as few equipped pets as possible
	for _, wantEquipped in { false, true } do
		for _, pet in pets do
			if #group >= CreatureConfig.Pets.GoldenCombineCount then
				break
			end
			local isEquipped = table.find(equipped, pet.Uid) ~= nil
			if pet.Uid ~= uid and not pet.Golden and not pet.Locked and PetRules.KindOf(pet) == PetRules.KindOf(target) and isEquipped == wantEquipped then
				table.insert(group, pet.Uid)
			end
		end
	end
	if #group < CreatureConfig.Pets.GoldenCombineCount then
		return nil
	end
	return group
end

function PetRules.GoldenReady(pets)
	local counts = {}
	for _, pet in pets do
		if not pet.Golden and not pet.Locked then
			local kind = PetRules.KindOf(pet)
			counts[kind] = (counts[kind] or 0) + 1
		end
	end
	local ready = {}
	for _, pet in PetRules.Sorted(pets) do
		local kind = PetRules.KindOf(pet)
		if not pet.Golden and not pet.Locked and not ready[kind] and counts[kind] >= CreatureConfig.Pets.GoldenCombineCount then
			ready[kind] = pet.Uid
		end
	end
	return ready
end

function PetRules.RarityRank(rarityId: string): number
	return RARITY_RANK[rarityId] or 0
end

function PetRules.BelowRarity(pets, rarityId: string, equipped)
	local limit = RARITY_RANK[rarityId]
	local uids = {}
	if not limit then
		return uids
	end
	for _, pet in pets do
		local creature = CreatureConfig.Get(pet.CreatureId)
		if creature and RARITY_RANK[creature.Rarity] < limit and not keeps(pet) and not table.find(equipped, pet.Uid) then
			table.insert(uids, pet.Uid)
		end
	end
	return uids
end

function PetRules.MaxPets(): number
	return CreatureConfig.Pets.InventorySize + CreatureConfig.Pets.OverLimit
end

function PetRules.MakeRoom(pets, equipped, creatureId: string): string?
	local newcomer = CreatureConfig.Get(creatureId)
	local limit = newcomer and RARITY_RANK[newcomer.Rarity]
	if not limit then
		return nil
	end
	-- the weakest is the last in display order (lowest bonus; Golden, locked and equipped pets are never picked)
	local sorted = PetRules.Sorted(pets)
	for index = #sorted, 1, -1 do
		local pet = sorted[index]
		local creature = CreatureConfig.Get(pet.CreatureId)
		local rank = creature and RARITY_RANK[creature.Rarity]
		if rank and rank <= limit and not keeps(pet) and not table.find(equipped, pet.Uid) then
			return pet.Uid
		end
	end
	return nil
end

function PetRules.Admit(pets, equipped, creatureId: string): (string, string?)
	if #pets < CreatureConfig.Pets.InventorySize then
		return "Add", nil
	end
	local uid = PetRules.MakeRoom(pets, equipped, creatureId)
	if uid then
		return "Replace", uid
	end
	if #pets < PetRules.MaxPets() then
		return "Add", nil
	end
	return "Full", nil
end

function PetRules.SameSet(a, b): boolean
	if #a ~= #b then
		return false
	end
	for _, uid in a do
		if not table.find(b, uid) then
			return false
		end
	end
	return true
end

return PetRules
