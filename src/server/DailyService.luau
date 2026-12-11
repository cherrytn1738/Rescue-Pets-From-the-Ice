--[[
DailyService: the 7-day daily rewards calendar (docs/GAME_DESIGN.md, "Daily rewards"; DailyConfig, DailyRules). Server
only.

One claim per UTC day; a missed day never resets the streak (the next claim is simply the next day). The plaza's daily
chest (its DailyPrompt) opens the Daily window (GameEvent "OpenDaily"), and so does the HUD's DAILY button; the window
claims through the DailyRequest RemoteFunction ("Claim"; at most one request every 0.5 s). Rewards: minutes of the
player's own income (Economy.SteadyIncome, at least DailyConfig.MinimumPerSecond), Luck Potions, Comet Power, the
exclusive tools (kept forever, put straight into the hand), free Mythic Blocks. Analytics: the DailyStreak funnel
(Analytics.Progress), crystals as the DailyReward source. Studio: the Workspace attribute StudioDailyDay (a UTC day
number) pretends today is that day, on the server and every client (debug "Daily: pretend today is day N").
[Daily] lines in Output.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DailyRules = require(ReplicatedStorage.DailyRules)
local UpgradeConfig = require(ReplicatedStorage.UpgradeConfig)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local Analytics = require(script.Parent.Analytics)
local Economy = require(script.Parent.Economy)
local IceCometService = require(script.Parent.IceCometService)
local LuckService = require(script.Parent.LuckService)
local PickService = require(script.Parent.PickService)
local PlayerData = require(script.Parent.PlayerData)
local PlazaService = require(script.Parent.PlazaService)

local DailyService = {}

local REQUEST_GAP = 0.5
local lastRequest = {}
local gameEvent

-- Today's UTC day number (Studio: StudioDailyDay pretends another).
function DailyService.Today(): number
	local pretend = RunService:IsStudio() and Workspace:GetAttribute("StudioDailyDay")
	if type(pretend) == "number" and pretend > 0 then
		return math.floor(pretend)
	end
	return DailyRules.Today(os.time())
end

-- Gives one reward. -> what was given, for the window ({ Kind, Amount | Minutes | Id | Count }).
local function give(player: Player, data, reward, day: number)
	if reward.Kind == "Crystals" then
		local amount = DailyRules.CrystalAmount(reward.Minutes, Economy.SteadyIncome(player, data))
		Economy.Grant(player, data, amount, "DailyReward", "Day" .. day)
		return { Kind = "Crystals", Amount = amount, Minutes = reward.Minutes }
	elseif reward.Kind == "LuckPotion" then
		LuckService.AddPotion(player, reward.Minutes * 60)
		return { Kind = "LuckPotion", Minutes = reward.Minutes }
	elseif reward.Kind == "CometPower" then
		IceCometService.GivePower(player, reward.Minutes * 60)
		return { Kind = "CometPower", Minutes = reward.Minutes }
	elseif reward.Kind == "ExclusiveTool" then
		data.ExclusiveTools[reward.Id] = true
		data.EquippedExclusive = reward.Id -- (straight into the hand)
		return { Kind = "ExclusiveTool", Id = reward.Id, Name = UpgradeConfig.ExclusiveById[reward.Id].Name }
	elseif reward.Kind == "MythicBlock" then
		data.MythicBlocks += reward.Count
		return { Kind = "MythicBlock", Count = reward.Count }
	end
	warn("[Daily] unknown reward kind " .. tostring(reward.Kind))
	return nil
end

-- Claims today's reward. force (debug "claim now"): even if today's is claimed. -> { ok, message, Day, Weeks, Rewards }
function DailyService.Claim(player: Player, force: boolean?)
	local data = PlayerData.Edit(player)
	if not data then
		return { ok = false, message = "Your data isn't ready yet." }
	end
	local today = DailyService.Today()
	if force and not DailyRules.Ready(data.Daily, today) then
		data.Daily.LastClaim = today - 1
	end
	local ok, day, weeks = DailyRules.Claim(data.Daily, today)
	if not ok then
		local left = DailyRules.SecondsLeft(os.time())
		return { ok = false, message = `Come back in {left // 3600}h {(left % 3600) // 60}m!` }
	end
	local entry = DailyRules.Entry(day, weeks, data.ExclusiveTools)
	local given, words, kinds = {}, {}, {}
	for _, reward in entry.Rewards do
		local result = give(player, data, reward, day)
		if result then
			table.insert(given, result)
			table.insert(words, if result.Amount then `{NumberFormat.Short(result.Amount)} crystals` else result.Kind)
			table.insert(kinds, result.Kind)
		end
	end
	Analytics.Custom(player, "DailyClaimed", day, table.concat(kinds, "+"))
	PlayerData.MarkImportant(player)
	PlayerData.Publish(player)
	PickService.Refresh(player)
	Analytics.Progress(player)
	print(`[Daily] {player.Name} claimed day {day} (week {weeks + 1}): {table.concat(words, ", ")}`)
	return { ok = true, message = `Day {day} claimed!`, Day = day, Weeks = weeks, Rewards = given }
end

function DailyService.Start()
	gameEvent = ReplicatedStorage:WaitForChild("GameEvent")
	ReplicatedStorage:WaitForChild("DailyRequest").OnServerInvoke = function(player, action)
		local now = os.clock()
		if lastRequest[player] and now - lastRequest[player] < REQUEST_GAP then
			return { ok = false, message = "Slow down a little." }
		end
		lastRequest[player] = now
		if action == "Claim" then
			return DailyService.Claim(player)
		end
		return { ok = false, message = "Unknown request." }
	end
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
	local prompt = PlazaService.Prompt("DailyPrompt")
	if prompt then
		prompt.Triggered:Connect(function(player)
			gameEvent:FireClient(player, "OpenDaily", {})
		end)
	end
end

return DailyService
