--[[
AdventService: the Christmas advent calendar (docs/GAME_DESIGN.md, "Christmas event"; EventConfig.Christmas.Advent).
Server only.

 - 25 doors, one a day from 1 to 25 December, by the server's UTC date (EventRules.AdventToday); a missed door still
   opens until the event is switched off. Before 1 December no door opens (today is 0). Nothing opens while the event is off. Studio: the Workspace attribute StudioAdventDay
   (1-25) pretends that's today's date (the debug menu's "Advent: pretend today is day N").
 - AdventRequest (RemoteFunction): ("Open", day) -> { ok, message, Day, Reward = { Kind, Amount?, Seconds?, CreatureId?,
   Golden? } }. The client sends only the door's number; the server checks it (a whole number 1-25, unlocked, not
   opened yet; at most one request every MIN_SECONDS) and gives the door's reward through PurchaseRewards, recording
   the door in the save (Advent.Opened) with no yield in between, so a door can't pay twice; then an important save.
 - Rewards: CrystalBundle (Seconds of the player's own income, at least Advent.Minimum crystals), CometPower (Seconds
   of Comet Power, IceCometService.GivePower), Pet (a pet, Golden or not: PetService.Give; a full inventory makes room
   like a rescue, PetRules.Admit; only past the over-limit allowance, with nothing to make room, is the door refused
   and kept closed).
 - The player attribute AdventToday (doors unlocked now, 0 while the event is off) tells the client which doors are
   ready; the opened doors reach it in the Progress copy (Advent). [Advent] lines in Studio.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local EventConfig = require(ReplicatedStorage.EventConfig)
local EventRules = require(ReplicatedStorage.EventRules)
local EventService = require(script.Parent.EventService)
local IceCometService = require(script.Parent.IceCometService)
local PetService = require(script.Parent.PetService)
local PlayerData = require(script.Parent.PlayerData)
local PurchaseRewards = require(script.Parent.PurchaseRewards)
local RobuxPerks = require(script.Parent.RobuxPerks)

local AdventService = {}

local EVENT = EventConfig.Christmas
local ADVENT = EVENT.Advent
local MIN_SECONDS = 0.4
local lastRequest = {}

local function log(text: string)
	if RunService:IsStudio() then
		print("[Advent] " .. text)
	end
end

-- Doors unlocked now: 0 while the event is off.
function AdventService.Today(): number
	if not EventService.IsOn(EVENT.Id) then
		return 0
	end
	local pretend = RunService:IsStudio() and Workspace:GetAttribute("StudioAdventDay")
	if type(pretend) == "number" and pretend >= 1 then
		return math.clamp(math.floor(pretend), 1, ADVENT.Days)
	end
	return EventRules.AdventToday(EVENT, os.time())
end

-- The door's reward, as a product PurchaseRewards understands (Minimum on a crystal door).
local function doorProduct(day: number)
	local reward = table.clone(ADVENT.Doors[day])
	if reward.Kind == "CrystalBundle" then
		reward.Minimum = ADVENT.Minimum
	end
	return { Key = "Advent" .. day, Name = "advent door " .. day, Reward = reward }
end

-- What the door gives this player now, for the client's reveal (the crystals worked out like the grant).
local function preview(player: Player, data, day: number)
	local reward = ADVENT.Doors[day]
	if reward.Kind == "CrystalBundle" then
		return { Kind = "Crystals", Amount = math.max(ADVENT.Minimum, RobuxPerks.BundleAmount(player, data, reward.Seconds)) }
	elseif reward.Kind == "CometPower" then
		return { Kind = "CometPower", Seconds = reward.Seconds }
	end
	return { Kind = "Pet", CreatureId = reward.CreatureId, Golden = reward.Golden == true }
end

function AdventService.Open(player: Player, day)
	local now = os.clock()
	if lastRequest[player] and now - lastRequest[player] < MIN_SECONDS then
		return { ok = false, message = "One door at a time!" }
	end
	lastRequest[player] = now
	local data = PlayerData.IsReady(player) and PlayerData.Edit(player)
	if not data then
		return { ok = false, message = "Your data is still loading." }
	end
	if not EventService.IsOn(EVENT.Id) then
		return { ok = false, message = "The advent calendar is closed." }
	end
	local today = AdventService.Today()
	local ok, why = EventRules.CanOpenDoor(EVENT, data.Advent.Opened, day, today)
	if not ok then
		log(`{player.Name} door {tostring(day)}: {why}`)
		return { ok = false, message = if why == "Future" then `Door {day} opens on {day} December!` elseif why == "Opened" then "You opened that door already." else "There's no such door." }
	end
	local shown = preview(player, data, day)
	-- grant and record together (Give never yields)
	local given, problem = PurchaseRewards.Give(player, doorProduct(day), { Source = "Advent", Sku = "Advent" .. day })
	if not given then
		log(`{player.Name} door {day}: refused ({problem})`)
		return { ok = false, message = problem or "That door won't open right now." }
	end
	table.insert(data.Advent.Opened, day)
	table.sort(data.Advent.Opened)
	PlayerData.MarkImportant(player)
	PlayerData.Publish(player)
	log(`{player.Name} opened door {day}: {given}`)
	return { ok = true, message = `Door {day}: {given}!`, Day = day, Reward = shown }
end

-- Debug: close every door again.
function AdventService.Reset(player: Player): number
	local data = PlayerData.Edit(player)
	if not data then
		error(`{player.Name}'s data isn't ready`, 0)
	end
	local count = #data.Advent.Opened
	table.clear(data.Advent.Opened)
	PlayerData.MarkImportant(player)
	PlayerData.Publish(player)
	return count
end

local function publishToday()
	local today = AdventService.Today()
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("AdventToday") ~= today then
			player:SetAttribute("AdventToday", today)
		end
	end
end

local Kinds = PurchaseRewards.Kinds

Kinds.CometPower = {
	CanGive = function(_, reward)
		return type(reward.Seconds) == "number" and reward.Seconds > 0, PurchaseRewards.UNKNOWN_KIND
	end,
	Give = function(player, reward)
		IceCometService.GivePower(player, reward.Seconds)
		return `{math.floor(reward.Seconds / 60 + 0.5)} minutes of Comet Power`
	end,
}

Kinds.Pet = {
	CanGive = function(player, reward)
		local data = PlayerData.Edit(player)
		if not CreatureConfig.Get(reward.CreatureId) then
			return false, PurchaseRewards.UNKNOWN_KIND
		end
		if not data or not PetService.HasRoom(data, reward.CreatureId) then
			return false, "Too many pets! Delete a pet to open this door."
		end
		return true
	end,
	Give = function(player, reward)
		local creature = CreatureConfig.Get(reward.CreatureId)
		if not PetService.Give(player, reward.CreatureId, reward.Golden == true) then
			return nil, "Too many pets! Delete a pet to open this door."
		end
		return `a {if reward.Golden then "Golden " else ""}{creature.Name}`
	end,
}

function AdventService.Start()
	local remote = ReplicatedStorage:WaitForChild("AdventRequest") :: RemoteFunction
	remote.OnServerInvoke = function(player, action, day)
		if action ~= "Open" then
			return { ok = false, message = "Unknown request" }
		end
		return AdventService.Open(player, day)
	end
	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute("AdventToday", AdventService.Today())
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
	EventService.OnChanged(publishToday)
	Workspace:GetAttributeChangedSignal("StudioAdventDay"):Connect(publishToday)
	task.spawn(function()
		while true do
			publishToday()
			task.wait(10)
		end
	end)
	log(`today is door {AdventService.Today()}`)
end

return AdventService
