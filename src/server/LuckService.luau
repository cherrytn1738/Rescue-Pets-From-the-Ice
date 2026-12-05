--[[
LuckService: every player's luck (docs/GAME_DESIGN.md, "Luck"; numbers in LuckConfig, rules in LuckRules). Server only:
the server works luck out and applies it when it rolls a block (IceBlockService.SetLuck); the client only shows it.

Sources: Lucky Ice (a pass with Luck, GamePasses), the Luck Potion (data.LuckPotion: seconds left, counting down only
while the player is in the game, saved), Server Luck (everyone in this server, not saved), the rebirth rank and the
Creature Book's Golden page, plus a debug bonus for the session (Studio's debug menu).
Luck boosts bought with Robux are paid random items (MonetizationConfig's LuckBoost): where they're restricted
(PaidRandomPolicy, StudioPaidRandomRestricted) a Lucky Ice owner's luck and Server Luck don't apply; free luck does
(ranks, the Golden page, and every Luck Potion: one can't be bought there, so a potion they have came free). The
player attribute LuckRestricted (true) tells the Luck window why.

  LuckService.Multiplier(player) -> L        1 + the sum of the bonuses, capped (LuckRules.Multiplier)
  LuckService.Bonuses(player) -> { { Source, Bonus } }
  LuckService.AddPotion(player, seconds)     a potion's time added (a purchase, a gift, an advent door)
  LuckService.StartServerLuck(bonus, seconds, byName)  starts (or lengthens) Server Luck; everyone is told
  LuckService.SetDebugBonus(player, bonus)   a session-only bonus (0 = none)

Reward kinds (PurchaseRewards.Kinds): LuckPotion ({ Seconds }) and ServerLuck ({ Bonus, Seconds }).

Shown on attributes: the player's Luck (the multiplier), LuckSources (JSON { { Source, Bonus } }) and
LuckPotionEndsAt (server time the potion ends while they stay, 0 = none); Workspace's ServerLuckEndsAt (server time),
ServerLuckBonus and ServerLuckBy. GameEvent "ServerLuck" { By, Bonus, Minutes, Extended } to everyone.
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local EconomyRules = require(ReplicatedStorage.EconomyRules)
local LuckConfig = require(ReplicatedStorage.LuckConfig)
local LuckRules = require(ReplicatedStorage.LuckRules)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local MonetizationRules = require(ReplicatedStorage.MonetizationRules)
local Economy = require(script.Parent.Economy)
local GamePasses = require(script.Parent.GamePasses)
local PaidRandomPolicy = require(script.Parent.PaidRandomPolicy)
local PlayerData = require(script.Parent.PlayerData)
local PurchaseRewards = require(script.Parent.PurchaseRewards)

local LuckService = {}

local serverLuck = { endsAt = 0, bonus = 0, by = "" } -- os.clock() time
local debugBonus = {} -- [player] = number (session only)
local published = {} -- [player] = the last LuckSources text sent

local function passLuck(player: Player): number
	local total = 0
	for _, pass in MonetizationConfig.Passes do
		if pass.Luck and GamePasses.Owns(player, pass.Key) then
			total += pass.Luck
		end
	end
	return total
end

local function goldenBook(data): boolean
	if type(data) ~= "table" or type(data.BookSeen) ~= "table" then
		return false
	end
	for _, page in EconomyRules.BookPages(data) do
		if page.Complete and page.Reward.Luck then
			return true
		end
	end
	return false
end

function LuckService.ServerLuckOn(): boolean
	return os.clock() < serverLuck.endsAt
end

function LuckService.Bonuses(player: Player)
	local data = PlayerData.Get(player)
	local paidAllowed = PaidRandomPolicy.IsAllowed(player) -- (luck boosts are paid random items)
	local bonuses = LuckRules.Bonuses({
		LuckyIce = false, -- (the pass's own Luck, below: a pass may carry any amount)
		PotionLeft = if data then data.LuckPotion else 0,
		ServerLuck = paidAllowed and LuckService.ServerLuckOn(),
		Rebirths = if data then data.Rebirths else 0,
		GoldenBook = goldenBook(data),
		Debug = debugBonus[player],
	})
	local fromPasses = if paidAllowed then passLuck(player) else 0
	if fromPasses > 0 then
		table.insert(bonuses, 1, { Source = "LuckyIce", Bonus = fromPasses })
	end
	if serverLuck.bonus ~= LuckConfig.ServerLuck.Bonus and LuckService.ServerLuckOn() then
		for _, entry in bonuses do
			if entry.Source == "ServerLuck" then
				entry.Bonus = serverLuck.bonus -- (a debug Server Luck of another size)
			end
		end
	end
	return bonuses
end

function LuckService.Multiplier(player: Player): number
	return LuckRules.Multiplier(LuckService.Bonuses(player))
end

local function publish(player: Player, data)
	if player.Parent ~= Players then
		return
	end
	local bonuses = LuckService.Bonuses(player)
	local text = HttpService:JSONEncode(bonuses)
	local left = if data then data.LuckPotion or 0 else 0
	-- (the end time moves only when a potion is added: resent then, not every tick)
	local endsAt = if left > 0 then Workspace:GetServerTimeNow() + left else 0
	local shownEnd = player:GetAttribute("LuckPotionEndsAt") or 0
	if (endsAt == 0) ~= (shownEnd == 0) or math.abs(endsAt - shownEnd) > 2 then
		player:SetAttribute("LuckPotionEndsAt", endsAt)
	end
	local restricted = not PaidRandomPolicy.IsAllowed(player)
	if player:GetAttribute("LuckRestricted") ~= (restricted or nil) then
		player:SetAttribute("LuckRestricted", restricted or nil)
	end
	if published[player] ~= text then
		published[player] = text
		player:SetAttribute("LuckSources", text)
		player:SetAttribute("Luck", LuckRules.Multiplier(bonuses))
	end
end

function LuckService.Refresh(player: Player)
	publish(player, PlayerData.Get(player))
end

function LuckService.AddPotion(player: Player, seconds: number): boolean
	local data = PlayerData.Edit(player)
	if not data or type(seconds) ~= "number" or seconds <= 0 then
		return false
	end
	data.LuckPotion = LuckRules.PotionAdd(data.LuckPotion, seconds)
	PlayerData.MarkImportant(player)
	publish(player, data)
	return true
end

function LuckService.SetDebugBonus(player: Player, bonus: number)
	debugBonus[player] = if bonus > 0 then bonus else nil
	LuckService.Refresh(player)
end

function LuckService.StartServerLuck(bonus: number, seconds: number, byName: string)
	local now = os.clock()
	local wasRunning = now < serverLuck.endsAt
	serverLuck.endsAt = MonetizationRules.RushEndsAt(now, serverLuck.endsAt, seconds)
	serverLuck.bonus = if wasRunning then math.max(serverLuck.bonus, bonus) else bonus
	serverLuck.by = byName
	Workspace:SetAttribute("ServerLuckEndsAt", Workspace:GetServerTimeNow() + (serverLuck.endsAt - now))
	Workspace:SetAttribute("ServerLuckBonus", serverLuck.bonus)
	Workspace:SetAttribute("ServerLuckBy", byName)
	local event = ReplicatedStorage:FindFirstChild("GameEvent")
	if event then
		event:FireAllClients("ServerLuck", {
			By = byName,
			Bonus = serverLuck.bonus,
			Minutes = math.floor(seconds / 60 + 0.5),
			Extended = wasRunning,
		})
	end
	for _, player in Players:GetPlayers() do
		LuckService.Refresh(player)
	end
	print(`[Purchase] Server Luck by {byName}: +{math.floor(serverLuck.bonus * 100 + 0.5)}% luck until {math.floor(serverLuck.endsAt - now)} s from now`)
end

-- Server Luck ended early (the debug menu).
function LuckService.StopServerLuck()
	serverLuck.endsAt = 0
	Workspace:SetAttribute("ServerLuckEndsAt", 0)
	for _, player in Players:GetPlayers() do
		LuckService.Refresh(player)
	end
end

local Kinds = PurchaseRewards.Kinds

Kinds.LuckPotion = {
	CanGive = function(_, reward)
		return type(reward.Seconds) == "number" and reward.Seconds > 0, PurchaseRewards.UNKNOWN_KIND
	end,
	Give = function(player, reward)
		if not LuckService.AddPotion(player, reward.Seconds) then
			return nil, "Your data isn't ready yet."
		end
		local left = PlayerData.Get(player).LuckPotion
		return `a Luck Potion ({LuckRules.ItemLabel(LuckConfig.Potion.Bonus)}, {math.floor(left / 60 + 0.5)} minutes left)`
	end,
}

Kinds.ServerLuck = {
	CanGive = function(_, reward)
		return type(reward.Bonus) == "number" and reward.Bonus > 0 and type(reward.Seconds) == "number" and reward.Seconds > 0,
			PurchaseRewards.UNKNOWN_KIND
	end,
	Give = function(player, reward, context)
		local name = player.DisplayName
		if context and context.giftFrom then
			name = `{player.DisplayName} (a gift from {context.giftFrom})`
		end
		LuckService.StartServerLuck(reward.Bonus, reward.Seconds, name)
		return `Server Luck (+{math.floor(reward.Bonus * 100 + 0.5)}% luck for everyone, {math.floor(reward.Seconds / 60)} minutes)`
	end,
}

function LuckService.Start()
	-- the potion counts down only while its player is here (this tick runs for players in the game)
	Economy.OnTick(function(player, data, dt)
		if (data.LuckPotion or 0) > 0 then
			data.LuckPotion = LuckRules.PotionTick(data.LuckPotion, dt)
		end
		if serverLuck.endsAt > 0 and os.clock() >= serverLuck.endsAt then
			serverLuck.endsAt = 0
			Workspace:SetAttribute("ServerLuckEndsAt", 0)
		end
		publish(player, data)
	end)
	Players.PlayerRemoving:Connect(function(player)
		debugBonus[player] = nil
		published[player] = nil
	end)
end

return LuckService
