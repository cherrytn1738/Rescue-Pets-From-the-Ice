--[[
CodeTiles: what the Codes window's reward tile shows for one reward a code gave (the server's
RedeemCode reply lists them: CodeRules.Item). Pure, so tests/Codes.spec.luau can check it.

CodeTiles.For(item) -> { Icon = an image id or nil, Text = the amount line }:
 * Crystals        the crystal, "+5K"
 * LuckPotion      the potion bottle, "15 MIN"
 * CometPower      the comet, "15 MIN"
 * MythicBlock     the Mythic Block, "x1"
 * ServerLuck, ServerFrostRush, ShatterNow   their shop pictures, the minutes ("NOW" for Shatter Now)
 * Pass            the pass's shop picture, "PASS"
 * Pet             the creature, "PET" (or "GOLDEN")
 * anything else   the Codes ticket, "+1"
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.NumberFormat)
local UITheme = require(ReplicatedStorage.UITheme)

local CodeTiles = {}

local function icon(key: string): string?
	local image = UITheme.Icons[key] or UITheme.ShopIcons[key]
	return if type(image) == "string" and image ~= "" then image else nil
end

-- 900 -> "15 MIN"; under a minute, "45 SEC".
function CodeTiles.Duration(seconds: number?): string
	seconds = if type(seconds) == "number" and seconds > 0 then seconds else 0
	if (seconds :: number) < 60 then
		return `{math.floor(seconds :: number)} SEC`
	end
	return `{math.floor((seconds :: number) / 60 + 0.5)} MIN`
end

function CodeTiles.For(item): { Icon: string?, Text: string }
	local kind = type(item) == "table" and item.Kind or nil
	if kind == "Crystals" then
		return { Icon = icon("Crystal"), Text = "+" .. NumberFormat.Short(tonumber(item.Amount) or 0) }
	elseif kind == "LuckPotion" then
		return { Icon = icon("LuckPotionCut"), Text = CodeTiles.Duration(item.Seconds) }
	elseif kind == "CometPower" then
		return { Icon = icon("IceComet"), Text = CodeTiles.Duration(item.Seconds) }
	elseif kind == "MythicBlock" then
		local count = tonumber(item.Count) or 1
		return { Icon = icon(if count > 1 then "MythicBlock3" else "MythicBlock"), Text = `x{count}` }
	elseif kind == "ServerLuck" or kind == "ServerFrostRush" then
		return { Icon = icon(kind), Text = CodeTiles.Duration(item.Seconds) }
	elseif kind == "ShatterNow" then
		return { Icon = icon("ShatterNow"), Text = "NOW" }
	elseif kind == "Pass" then
		return { Icon = icon(tostring(item.Pass)), Text = "PASS" }
	elseif kind == "Pet" then
		return { Icon = icon("Creature_" .. tostring(item.CreatureId)), Text = if item.Golden then "GOLDEN" else "PET" }
	end
	return { Icon = icon("Codes"), Text = "+1" }
end

return CodeTiles
