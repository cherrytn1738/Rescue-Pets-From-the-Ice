--[[
TitleRules: pet titles' pure rules (docs/GAME_DESIGN.md, "Titles"; numbers in TitleConfig). Shared by the server
(IceBlockService rolls them with the block, PetService saves them), the client (names, stickers, the reveal, the Luck
window's TITLES tab, the Pets window) and the specs.

  Get(id) -> title?                  the title (nil: no title, or an unknown id)
  IdOf(id) -> string?                a saved Title field cleaned: a known id, else nil (no title)
  TierOf(id) -> tier?                its tier's entry (TitleConfig.Tiers)
  Tier(id) -> number                 0 no title, 1 Common .. 4 Mythic
  Odds(luck, creatureId?) -> { { Id, Chance } }   every title's chance (0-1): Rare and up times luck (1 to the cap), the
                                     Common titles sharing the rest equally (never below 0); adds up to 1. With a
                                     creature: a title that is already a word of its name ("Snowy" for the Snowy Owlet)
                                     is left out and its tier's other titles share its odds, so each tier keeps its listed
                                     total (Excluded)
  Excluded(id, creatureId) -> boolean   that title repeats a word of the creature's name
  Chance(id, luck, creatureId?) -> number   one title's chance (for that creature: 0 for an excluded title)
  TierOdds(luck) -> { { Id, Name, Count, Chance, Each } }   per tier: its titles, their chance in all and each one's
  Roll(u, luck, creatureId?) -> id   the title for a uniform roll u in [0, 1) (VariantRules.Precise for enough digits),
                                     never one of the creature's name words
  Protected(id) -> boolean           kept from make-room and "Delete all below" (TitleConfig.ProtectedFrom up)
  Announced(id) -> boolean           the whole server hears it, and it climbs the ladder by its own odds (AnnounceFrom)
  Analytics(id) -> boolean           the custom event TitleRolled (AnalyticsFrom up)
  Best(ids) -> id?                   the rarest of these titles (a Golden pet keeps the rarest of its five)
  Name(creatureName, variant, title) -> string   "Royal Frosted Seal Pup": title, variant, creature (any absent)
  ExcitementOneIn(oneIn, title, luck) -> number?   what the full/quick rule, the luck ladder and the bloom use: the
                                     creature x variant odds, or a Mythic title's own odds when rarer
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local LuckConfig = require(ReplicatedStorage.LuckConfig)
local TitleConfig = require(ReplicatedStorage.TitleConfig)
local VariantRules = require(ReplicatedStorage.VariantRules)

local TitleRules = {}

local tierById, titleById = {}, {}
for _, tier in TitleConfig.Tiers do
	tierById[tier.Id] = tier
end
for _, title in TitleConfig.Titles do
	titleById[title.Id] = title
end

local function luckOf(luck: number?): number
	return math.clamp(tonumber(luck) or 1, 1, LuckConfig.Cap)
end

function TitleRules.Get(id)
	return if type(id) == "string" then titleById[id] else nil
end

function TitleRules.IdOf(id): string?
	return if type(id) == "string" and titleById[id] then id else nil
end

function TitleRules.TierOf(id)
	local title = TitleRules.Get(id)
	return title and tierById[title.Tier]
end

function TitleRules.Tier(id): number
	local tier = TitleRules.TierOf(id)
	return if tier then tier.Tier else 0
end

-- the words of a creature's name, lower case ({ snowy = true, owlet = true })
local nameWords = {}
local function wordsOf(creatureId: string?)
	if type(creatureId) ~= "string" then
		return nil
	end
	local words = nameWords[creatureId]
	if not words then
		local creature = CreatureConfig.Get(creatureId)
		words = {}
		for word in string.gmatch(string.lower(creature and creature.Name or ""), "%a+") do
			words[word] = true
		end
		nameWords[creatureId] = words
	end
	return words
end

function TitleRules.Excluded(id: string?, creatureId: string?): boolean
	local words = wordsOf(creatureId)
	return words ~= nil and type(id) == "string" and words[string.lower(id)] == true
end

function TitleRules.Odds(luck: number?, creatureId: string?)
	local L = luckOf(luck)
	local words = wordsOf(creatureId)
	local function allowed(title)
		return not (words and words[string.lower(title.Id)])
	end
	-- each rare tier keeps its listed total (its titles' count x L / OneIn), shared by its allowed titles
	local tierTotal, tierAllowed = {}, {}
	local commonAllowed = 0
	for _, title in TitleConfig.Titles do
		local oneIn = tierById[title.Tier].OneIn
		if oneIn then
			tierTotal[title.Tier] = (tierTotal[title.Tier] or 0) + L / oneIn
			if allowed(title) then
				tierAllowed[title.Tier] = (tierAllowed[title.Tier] or 0) + 1
			end
		elseif allowed(title) then
			commonAllowed += 1
		end
	end
	local list, rare = {}, 0
	for _, title in TitleConfig.Titles do
		if tierById[title.Tier].OneIn and allowed(title) then
			local chance = tierTotal[title.Tier] / tierAllowed[title.Tier]
			rare += chance
			table.insert(list, { Id = title.Id, Chance = chance })
		end
	end
	local each = math.max(0, 1 - rare) / math.max(1, commonAllowed)
	local out = {}
	for _, title in TitleConfig.Titles do
		if not tierById[title.Tier].OneIn and allowed(title) then
			table.insert(out, { Id = title.Id, Chance = each })
		end
	end
	for _, entry in list do
		table.insert(out, entry)
	end
	return out
end

function TitleRules.Chance(id: string?, luck: number?, creatureId: string?): number
	for _, entry in TitleRules.Odds(luck, creatureId) do
		if entry.Id == id then
			return entry.Chance
		end
	end
	return 0
end

function TitleRules.TierOdds(luck: number?)
	local byTier = {}
	for _, entry in TitleRules.Odds(luck) do
		local tierId = titleById[entry.Id].Tier
		local row = byTier[tierId]
		if not row then
			row = { Id = tierId, Name = tierById[tierId].Name .. " titles", Count = 0, Chance = 0, Each = entry.Chance }
			byTier[tierId] = row
		end
		row.Count += 1
		row.Chance += entry.Chance
	end
	local out = {}
	for _, tier in TitleConfig.Tiers do
		if byTier[tier.Id] then
			table.insert(out, byTier[tier.Id])
		end
	end
	return out
end

function TitleRules.Roll(u: number, luck: number?, creatureId: string?): string
	-- the rarest at the bottom of the range: u near 0 is a Mythic title, the rest is spread over the Common ones
	local odds = TitleRules.Odds(luck, creatureId)
	local at = 0
	for index = #odds, 1, -1 do
		at += odds[index].Chance
		if u < at then
			return odds[index].Id
		end
	end
	return odds[1].Id
end

local function tierAtLeast(id, tierId: string): boolean
	return TitleRules.Tier(id) >= tierById[tierId].Tier
end

function TitleRules.Protected(id): boolean
	return tierAtLeast(id, TitleConfig.ProtectedFrom)
end

function TitleRules.Announced(id): boolean
	return tierAtLeast(id, TitleConfig.AnnounceFrom)
end

function TitleRules.Analytics(id): boolean
	return tierAtLeast(id, TitleConfig.AnalyticsFrom)
end

function TitleRules.Best(ids)
	local best, bestTier = nil, 0
	for _, id in ids do
		local tier = TitleRules.Tier(id)
		if tier > bestTier then
			best, bestTier = TitleRules.IdOf(id), tier
		end
	end
	return best
end

function TitleRules.Name(creatureName: string, variant: string?, title: string?): string
	local name = VariantRules.Label(creatureName, variant)
	local known = TitleRules.Get(title)
	return if known then `{known.Id} {name}` else name
end

function TitleRules.ExcitementOneIn(oneIn: number?, title: string?, luck: number?): number?
	if TitleRules.Announced(title) then
		local own = VariantRules.OneIn(TitleRules.Chance(title, luck))
		return if own then math.max(oneIn or 0, own) else oneIn
	end
	return oneIn
end

return TitleRules
