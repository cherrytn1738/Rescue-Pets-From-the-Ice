--[[
VariantRules: pet variants' pure rules (docs/GAME_DESIGN.md, "Variants"; numbers in VariantConfig). Shared by the server
(IceBlockService rolls them, PetService saves them), the client (looks, badges, the reveal) and the specs.

  Get(id) -> variant              the variant (unknown or absent: Normal)
  IdOf(id) -> string              a saved Variant field cleaned: a known id, else "Normal"
  Odds(luck) -> { { Id, Chance } }  every variant's chance (0-1) with luck: non-Normal ones times luck (1 to the cap),
                                  Normal the rest (never below 0: the rarest ones are tiny)
  Roll(u, luck) -> id             the variant for a uniform roll u in [0, 1) (use Precise for enough digits)
  Precise(a, b) -> u              two uniform draws made into one with about 52 bits (a 1 in 10 trillion chance needs it)
  Chance(id, luck) -> number      one variant's chance with luck
  Bonus(id) -> number             its breaking bonus multiplier
  Tier(id) -> number              0 Normal .. 7 Absolute Zero
  Protected(id) -> boolean        never removed to make room (Crystal and up)
  Announce(id) -> nil | "Server" | "Global"
  Label(creatureName, id) -> string   "Crystal Snow Bunny" ("Snow Bunny" for Normal)
  OneIn(chance) -> number         1 / chance, rounded: under 10,000 as RevealRules.Round; then 2 significant digits
  Format(x) -> string             "1 in 2,500", "1 in 80,000", "1 in 50 million", "1 in 4 quadrillion"
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LuckConfig = require(ReplicatedStorage.LuckConfig)
local VariantConfig = require(ReplicatedStorage.VariantConfig)

local VariantRules = {}

local byId = {}
for _, variant in VariantConfig.Variants do
	byId[variant.Id] = variant
end
local NORMAL = byId.Normal

function VariantRules.Get(id: string?)
	return (id and byId[id]) or NORMAL
end

function VariantRules.IdOf(id): string
	return if type(id) == "string" and byId[id] then id else "Normal"
end

local function luckOf(luck: number?): number
	return math.clamp(tonumber(luck) or 1, 1, LuckConfig.Cap)
end

function VariantRules.Odds(luck: number?)
	local L = luckOf(luck)
	local list, rare = {}, 0
	for _, variant in VariantConfig.Variants do
		if variant.OneIn then
			local chance = L / variant.OneIn
			rare += chance
			table.insert(list, { Id = variant.Id, Chance = chance })
		end
	end
	table.insert(list, 1, { Id = "Normal", Chance = math.max(0, 1 - rare) })
	return list
end

function VariantRules.Chance(id: string, luck: number?): number
	for _, entry in VariantRules.Odds(luck) do
		if entry.Id == id then
			return entry.Chance
		end
	end
	return 0
end

function VariantRules.Precise(a: number, b: number): number
	-- (a's top 26 bits, then b's 26 below them)
	local u = math.floor(a * 2 ^ 26) / 2 ^ 26 + math.floor(b * 2 ^ 26) / 2 ^ 52
	return math.clamp(u, 0, 1 - 2 ^ -52)
end

function VariantRules.Roll(u: number, luck: number?): string
	-- the rarest first, from the top of the range down, so u near 1 is Normal and a tiny u is Absolute Zero
	local odds = VariantRules.Odds(luck)
	local at = 0
	for index = #odds, 2, -1 do
		at += odds[index].Chance
		if u < at then
			return odds[index].Id
		end
	end
	return "Normal"
end

function VariantRules.Bonus(id: string?): number
	return VariantRules.Get(id).Bonus
end

function VariantRules.Tier(id: string?): number
	return VariantRules.Get(id).Tier
end

function VariantRules.Protected(id: string?): boolean
	return VariantRules.Tier(id) >= VariantRules.Tier(VariantConfig.ProtectedFrom)
end

function VariantRules.Announce(id: string?): string?
	local tier = VariantRules.Tier(id)
	if tier >= VariantRules.Tier(VariantConfig.GlobalFrom) then
		return "Global"
	elseif tier >= VariantRules.Tier(VariantConfig.AnnounceFrom) then
		return "Server"
	end
	return nil
end

function VariantRules.Label(creatureName: string, id: string?): string
	local variant = VariantRules.Get(id)
	return if variant.Id == "Normal" then creatureName else `{variant.Name} {creatureName}`
end

local function significant(x: number, digits: number): number
	if x <= 0 then
		return 0
	end
	local power = 10 ^ (math.floor(math.log10(x)) - digits + 1)
	return math.floor(x / power + 0.5) * power
end

function VariantRules.OneIn(chance: number?): number?
	if type(chance) ~= "number" or chance ~= chance or chance <= 0 then
		return nil
	end
	local x = 1 / chance
	if x < 100 then
		return math.max(1, math.floor(x + 0.5))
	elseif x < 1000 then
		return math.floor(x / 10 + 0.5) * 10
	elseif x < 10000 then
		return math.floor(x / 100 + 0.5) * 100
	end
	return significant(x, 2)
end

local WORDS = {
	{ 1e30, "nonillion" }, { 1e27, "octillion" }, { 1e24, "septillion" }, { 1e21, "sextillion" }, { 1e18, "quintillion" },
	{ 1e15, "quadrillion" }, { 1e12, "trillion" }, { 1e9, "billion" }, { 1e6, "million" },
}

local function commas(n: number): string
	local digits = string.format("%d", math.floor(n + 0.5))
	local grouped = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	return (string.gsub(grouped, "^,", ""))
end

function VariantRules.Format(x: number): string
	if x >= 1e33 then
		return "1 in " .. commas(x / 1e30) .. " nonillion"
	end
	for _, word in WORDS do
		if x >= word[1] then
			local value = x / word[1]
			local text = if value >= 100 or math.abs(value - math.floor(value + 0.5)) < 0.05 then tostring(math.floor(value + 0.5))
				else string.format("%.1f", value)
			return `1 in {text} {word[2]}`
		end
	end
	return "1 in " .. commas(x)
end

return VariantRules
