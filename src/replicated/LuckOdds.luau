--[[
LuckOdds: the odds a player is shown, with a given luck (docs/GAME_DESIGN.md, "Luck"). Pure; shared by the Luck window
(its RARITIES / VARIANTS / TITLES tabs, live with every luck source), the odds panel of a luck boost's ODDS button (OddsPanel: this layer's
odds now and with the item, before purchase: luck boosts are paid random items) and the specs.

  Rows(mode, layer, luck) -> { { Id, Name, Chance, Each?, Count? } }
      mode "Rarities": this layer's rarities (BlockRules.Odds: the rarity luck, √L)
           "Variants": every variant, Normal included (VariantRules.Odds: the full L)
           "Titles":   every title tier: its titles' chance in all (Chance) and each one's (Each), its Count and Colour
                       (TitleRules.TierOdds: the full L)
      Chance is 0-1; a mode's rows add up to exactly 1 before rounding (tests/Luck.spec.luau).
  Value(chance) -> string        what a row shows: a percentage ("61%", "4.2%", "0.38%") from 0.1% up, else "1 in X"
  Compact(chance) -> string      the same, short enough for the Luck window's table: "1 in 2,860", "1 in 10M", "1 in 1B",
                                 "1 in 10T" (the full "1 in X" is in the shop's ODDS and the Mythic Block's INFO)
  Compare(layer, luckNow, luckWith) -> string   every mode's rows, now -> with, as text lines
  NOTE                           Roblox's wording for rounded odds
  PityName() -> string           the pity's row name in the Luck window's RARITIES tab: "EPIC OR BETTER"
  PityText(left, thisBlock) -> string?  its value, from the player attributes PityLeft and PityBlock
                                 (BlockRules.PityLeft): "within 37 rescues from Ancient Ice", or "this block!" on the
                                 pity's own block; nil without a pity
  PityNote() -> string?          the odds panel's line: "Pity: an Epic or better within 50 rescues from Ancient Ice (only
                                 blocks from level 21 count; ...)"; nil without a pity
  Sections / FixedSections       the odds panel's tables (below)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlockRules = require(ReplicatedStorage.BlockRules)
local LayerConfig = require(ReplicatedStorage.LayerConfig)
local VariantRules = require(ReplicatedStorage.VariantRules)
local VariantConfig = require(ReplicatedStorage.VariantConfig)
local TitleConfig = require(ReplicatedStorage.TitleConfig)
local TitleRules = require(ReplicatedStorage.TitleRules)

local tierColour = {}
for _, tier in TitleConfig.Tiers do
	tierColour[tier.Id] = tier.Colour
end

local LuckOdds = {}

LuckOdds.NOTE = "Probabilities are rounded; total of displayed individual probabilities may not equal 100%."
LuckOdds.Modes = { "Rarities", "Variants", "Titles" }

function LuckOdds.Rows(mode: string, layer, luck: number?)
	local rows = {}
	if mode == "Rarities" then
		for _, entry in BlockRules.Odds(layer, luck) do
			table.insert(rows, { Id = entry.Rarity, Name = entry.Rarity, Chance = entry.Percent / 100 })
		end
	elseif mode == "Variants" then
		for _, entry in VariantRules.Odds(luck) do
			table.insert(rows, { Id = entry.Id, Name = VariantRules.Get(entry.Id).Name, Chance = entry.Chance })
		end
	elseif mode == "Titles" then
		for _, tier in TitleRules.TierOdds(luck) do
			table.insert(rows, { Id = "Title" .. tier.Id, Name = tier.Name, Chance = tier.Chance, Each = tier.Each, Count = tier.Count,
				Colour = tierColour[tier.Id] })
		end
	end
	return rows
end

function LuckOdds.PityName(): string
	return string.upper((if LayerConfig.Pity then LayerConfig.Pity.Rarity else "Epic") .. " or better")
end

-- (the layer the pity counts from: Ancient Ice)
local function pityLayerName(): string?
	local fromLevel = BlockRules.PityFromLevel()
	return if fromLevel then LayerConfig.LayerForLevel(fromLevel, #LayerConfig.Layers).Name else nil
end

local function ordinal(n: number): string
	local tens, ones = n % 100, n % 10
	local suffix = if tens >= 11 and tens <= 13 then "th" elseif ones == 1 then "st" elseif ones == 2 then "nd" elseif ones == 3 then "rd" else "th"
	return `{n}{suffix}`
end

function LuckOdds.PityText(left: number?, thisBlock: boolean?): string?
	local from = pityLayerName()
	if not LayerConfig.Pity or not from then
		return nil
	end
	if thisBlock then
		return "this block!"
	end
	if type(left) ~= "number" or left ~= left then
		return nil
	end
	left = math.max(1, math.floor(left))
	return `within {left} {if left == 1 then "rescue" else "rescues"} from {from}`
end

function LuckOdds.PityNote(): string?
	local pity = LayerConfig.Pity
	local fromLevel, from = BlockRules.PityFromLevel(), pityLayerName()
	if not pity or not fromLevel or not from then
		return nil
	end
	local first = pity.FirstRunAfter
	return `Pity: an {pity.Rarity} or better within {pity.After} rescues from {from} (only blocks from level {fromLevel} `
		.. `count; the {ordinal(pity.After)} is raised to {pity.Rarity} if it rolls lower)`
		.. (if first and first ~= pity.After then `, and your first one within {first}.` else ".")
end

local function trim(text: string): string
	return (string.gsub(text, "%.?0+%%$", "%%"))
end

function LuckOdds.Value(chance: number): string
	if type(chance) ~= "number" or chance ~= chance then
		return "–"
	elseif chance <= 0 then
		return "0%"
	end
	local percent = chance * 100
	if percent >= 10 then
		return string.format("%d%%", math.floor(percent + 0.5))
	elseif percent >= 1 then
		return trim(string.format("%.1f%%", percent))
	elseif percent >= 0.1 then
		return trim(string.format("%.2f%%", percent))
	end
	return VariantRules.Format(VariantRules.OneIn(chance) or 1)
end

local SHORT = { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" } }

function LuckOdds.Compact(chance: number): string
	local text = LuckOdds.Value(chance)
	local oneIn = type(chance) == "number" and chance > 0 and chance < 0.001 and VariantRules.OneIn(chance)
	if not oneIn or oneIn < 1e6 or oneIn >= 1e15 then
		return text
	end
	for _, step in SHORT do
		if oneIn >= step[1] then
			local value = oneIn / step[1]
			local digits = if value >= 100 then string.format("%d", math.floor(value + 0.5))
				elseif value >= 10 then string.format("%.1f", value) else string.format("%.2f", value)
			if string.find(digits, ".", 1, true) then
				digits = string.gsub(string.gsub(digits, "0+$", ""), "%.$", "")
			end
			return `1 in {digits}{step[2]}`
		end
	end
	return text
end

local HEADINGS = { Rarities = "Rarity", Variants = "Variant (on top)", Titles = "Title (on top)" }

function LuckOdds.Compare(layer, luckNow: number, luckWith: number): string
	local lines = {}
	local modes = table.clone(LuckOdds.Modes)
	for _, mode in modes do
		table.insert(lines, `{HEADINGS[mode] or mode}: now -> with it`)
		local now, with = LuckOdds.Rows(mode, layer, luckNow), LuckOdds.Rows(mode, layer, luckWith)
		for index, row in now do
			local after = with[index]
			local each = if row.Each and (row.Count or 1) > 1 then " each" else ""
			local a = LuckOdds.Value(row.Each or row.Chance)
			local b = LuckOdds.Value(after and (after.Each or after.Chance) or 0)
			table.insert(lines, `  {row.Name}{each}: {a}{if a ~= b then " -> " .. b else " (same)"}`)
		end
		table.insert(lines, "")
	end
	table.insert(lines, LuckOdds.NOTE)
	return table.concat(lines, "\n")
end

-- (the badge colours of the variant rows, for the window)
LuckOdds.VariantColours = VariantConfig.BadgeColours

local function colourOf(mode: string, row)
	if mode == "Variants" then
		return LuckOdds.VariantColours and LuckOdds.VariantColours[row.Id]
	elseif mode == "Titles" then
		return row.Colour
	end
	return nil -- (a rarity: the panel colours it by IceLooks.RarityColors)
end

local function titleNames(tierName: string): string
	local names = {}
	for _, title in TitleConfig.Titles do
		if `{title.Tier} titles` == tierName then
			table.insert(names, title.Id)
		end
	end
	return table.concat(names, ", ")
end

--[[
The odds panel's tables (OddsPanel, opened by a luck boost's ODDS and the Mythic Block's INFO):
  Sections(layer, luckNow, luckWith) -> { { Mode, Heading, Columns, Rows = { { Id, Name, Colour, Values = { now, with },
      Chances = { now, with } (a title tier's: each title's), Each (a tier of several), Count } } } }   a luck boost: every mode, now and with it (the numbers Compare writes)
  FixedSections(odds) -> the same with one column (CHANCE): a Mythic Block's rarities (its Odds), the variants and the
      titles without luck (a Mythic Block rolls without luck), each title tier's names as its Detail
Every section's chances add up to 1 before rounding.
]]
function LuckOdds.Sections(layer, luckNow: number, luckWith: number)
	local sections = {}
	for _, mode in LuckOdds.Modes do
		local now, with = LuckOdds.Rows(mode, layer, luckNow), LuckOdds.Rows(mode, layer, luckWith)
		local rows = {}
		for index, row in now do
			local after = with[index]
			local a, b = row.Each or row.Chance, after and (after.Each or after.Chance) or 0
			table.insert(rows, { Id = row.Id, Name = row.Name, Colour = colourOf(mode, row), Each = row.Each ~= nil and (row.Count or 1) > 1,
				Count = row.Count or 1, Chances = { a, b }, Values = { LuckOdds.Value(a), LuckOdds.Value(b) } })
		end
		table.insert(sections, { Mode = mode, Heading = HEADINGS[mode] or mode, Columns = { "NOW", "WITH IT" }, Rows = rows })
	end
	return sections
end

function LuckOdds.FixedSections(odds)
	local sections = {}
	local rarityRows = {}
	for _, odd in odds or {} do
		table.insert(rarityRows, { Id = odd.Name, Name = odd.Name, Count = 1, Chances = { odd.Chance },
			Values = { LuckOdds.Value(odd.Chance) } })
	end
	table.insert(sections, { Mode = "Rarities", Heading = "Rarity", Columns = { "CHANCE" }, Rows = rarityRows })
	for _, mode in { "Variants", "Titles" } do
		local rows = {}
		for _, row in LuckOdds.Rows(mode, nil, 1) do
			local value = row.Each or row.Chance
			table.insert(rows, { Id = row.Id, Name = row.Name, Colour = colourOf(mode, row), Each = row.Each ~= nil and (row.Count or 1) > 1,
				Count = row.Count or 1, Chances = { value }, Values = { LuckOdds.Value(value) }, Detail = if mode == "Titles" then titleNames(row.Name) else nil })
		end
		table.insert(sections, { Mode = mode, Heading = HEADINGS[mode] or mode, Columns = { "CHANCE" }, Rows = rows })
	end
	return sections
end

return LuckOdds
