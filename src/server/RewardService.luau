--[[
RewardService: the free rewards (docs/GAME_DESIGN.md, "Social and events"; GameConfig.Group).
Server only.
 (The plaza's daily chest opens the 7-day calendar: DailyService.)
 - The group reward: members of the game's group earn +10% crystals (checked on join; the plaza's
   GroupPrompt says whether it's on). Player attribute InGroup.
 - The "Crystals" reward kind (PurchaseRewards), so codes (and later products) can give crystals.
Messages go to the player as GameEvent "Notice".
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.GameConfig)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local Economy = require(script.Parent.Economy)
local PlayerData = require(script.Parent.PlayerData)
local PlazaService = require(script.Parent.PlazaService)
local PurchaseRewards = require(script.Parent.PurchaseRewards)

local RewardService = {}

local members = {} -- [player] = true for group members
local gameEvent

local function notice(player: Player, text: string)
	gameEvent:FireClient(player, "Notice", { Text = text })
end

function RewardService.Start()
	gameEvent = ReplicatedStorage:WaitForChild("GameEvent")
	PurchaseRewards.Kinds.Crystals = {
		CanGive = function(player)
			return PlayerData.Edit(player) ~= nil, "Your data isn't ready yet."
		end,
		Give = function(player, reward, context)
			local data = PlayerData.Edit(player)
			local amount = if type(reward.Amount) == "number" then reward.Amount else 0
			if not data or amount <= 0 then
				return nil, "Couldn't give the crystals."
			end
			Economy.Grant(player, data, amount, context.Source or "Code", context.Sku or context.Key)
			if type(context.Granted) == "table" then -- (a code's reward tile: CodeService)
				table.insert(context.Granted, { Kind = "Crystals", Amount = amount })
			end
			PlayerData.Publish(player)
			return `{NumberFormat.Short(amount)} crystals`
		end,
	}
	Economy.AddExtra(function(player)
		return if members[player] then 1 + GameConfig.Group.Bonus else 1
	end)
	PlayerData.OnLoaded(function(player)
		local ok, isMember = pcall(player.IsInGroupAsync, player, GameConfig.Group.Id)
		members[player] = if ok and isMember == true then true else nil
		player:SetAttribute("InGroup", members[player] == true)
	end)
	Players.PlayerRemoving:Connect(function(player)
		members[player] = nil
	end)
	local group = PlazaService.Prompt("GroupPrompt")
	if group then
		group.Triggered:Connect(function(player)
			notice(player, if members[player] then "Group member: you earn +10% crystals!" else "Join the game's group for +10% crystals (then rejoin).")
		end)
	end
end

return RewardService
