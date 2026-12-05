--[[
LuckOdds: the odds a player is shown, with a given luck (docs/GAME_DESIGN.md, "Luck"). Pure; shared by the Luck window
(its RARITIES / VARIANTS / TITLES tabs, live with every luck source), the shop's SEE ODDS on a luck boost (this layer's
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
  Compare(layer, luckNow, luckWith) -> string   every mode's rows, now -> with, as text lines (the shop's SEE ODDS)
  NOTE                           Roblox's wording for rounded odds
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlockRules = require(ReplicatedStorage.BlockRules)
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

return LuckOdds
