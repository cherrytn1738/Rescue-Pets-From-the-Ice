--[[
SocialService: the friend boost and invite referrals (docs/GAME_DESIGN.md, "Friend boost and invites";
SocialConfig, SocialRules). Server only.

Friend boost: +10% crystals for each of your Roblox friends in this server, at most +50%. Whether two players are
friends (Player:IsFriendsWith, which yields) is checked once per pair when the second one joins and cached until one
leaves. A crystal extra (Economy.AddExtra); player attributes FriendsHere (friends counted, 0-5) for the HUD's chip.
Studio: the Workspace switch StudioFriends (true) makes every pair friends (2-player tests), and the debug menu can
pretend a number for one player (PretendFriends).

Referrals: a brand-new player (PlayerData.IsNewPlayer: no save before this join) whose join data names a friend who
invited them (Player:GetJoinData().ReferredByPlayerId) is a referral, once ever (ReferredBy saved on them). They get a
welcome Luck Potion and the "Welcome! Your friend invited you" banner (GameEvent "ReferralWelcome"). The inviter's
reward is written into the inviter's saved record (PlayerData.UpdateRecord: Referrals.Pending, which their own saves
merge, like the GiftInbox), wherever they are: this server, another, or offline. The checks run against the stored
record (SocialRules.CanQueue): one referral per invitee, at most 5 counted, at most one per 10 minutes. When the
inviter's session finds it (on joining, or after any save; PlayerData.OnReferralsArrived) it counts: +5% crystals
forever (a crystal extra from Referrals.Count), a Luck Potion, and "<friend> joined from your invite!" (GameEvent
"ReferralJoined"). Sending invites is never rewarded. [Referral] lines in Output; analytics ReferralJoined and
ReferralRewarded.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SocialConfig = require(ReplicatedStorage.SocialConfig)
local SocialRules = require(ReplicatedStorage.SocialRules)
local Analytics = require(script.Parent.Analytics)
local Economy = require(script.Parent.Economy)
local LuckService = require(script.Parent.LuckService)
local PlayerData = require(script.Parent.PlayerData)

local SocialService = {}

local REFERRAL = SocialConfig.Referral

local pairs_ = {} -- [SocialRules.PairKey] = true/false (friends or not), for the players here
local pretend = {} -- [player] = friends to count instead (debug, this session)
local gameEvent

local function log(text: string)
	print("[Referral] " .. text)
end

local function studioFriends(): boolean
	return RunService:IsStudio() and Workspace:GetAttribute("StudioFriends") == true
end

local function userIds(): { number }
	local ids = {}
	for _, player in Players:GetPlayers() do
		table.insert(ids, player.UserId)
	end
	return ids
end

-- How many friends the player has in this server (before the cap).
function SocialService.FriendsHere(player: Player): number
	if pretend[player] then
		return pretend[player]
	end
	if studioFriends() then
		return #Players:GetPlayers() - 1
	end
	return SocialRules.FriendsHere(player.UserId, userIds(), pairs_)
end

local function publishFriends()
	for _, player in Players:GetPlayers() do
		player:SetAttribute("FriendsHere", SocialRules.CountedFriends(SocialService.FriendsHere(player)))
	end
end

-- Checks every pair the joining player makes with the players already here (once per pair).
local function checkPairs(player: Player)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local key = SocialRules.PairKey(player.UserId, other.UserId)
			if pairs_[key] == nil then
				local ok, friends = pcall(player.IsFriendsWith, player, other.UserId)
				pairs_[key] = ok and friends == true
			end
		end
	end
	publishFriends()
end

-- Debug: the player counts `count` friends here this session (nil: the real count).
function SocialService.PretendFriends(player: Player, count: number?)
	pretend[player] = count
	publishFriends()
end

-- The crystal multipliers (Economy extras), also for the debug menu's perks line.
function SocialService.FriendMultiplier(player: Player): number
	return SocialRules.FriendMultiplier(SocialService.FriendsHere(player))
end

function SocialService.ReferralMultiplier(player: Player): number
	local data = PlayerData.Edit(player)
	return if data then SocialRules.ReferralMultiplier(data.Referrals.Count) else 1
end

local function playerById(userId: number): Player?
	for _, player in Players:GetPlayers() do
		if player.UserId == userId then
			return player
		end
	end
	return nil
end

local function nameOf(userId: number): string
	local here = playerById(userId)
	if here then
		return here.DisplayName
	end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	return if ok and type(name) == "string" then name else "your friend"
end

-- Writes a referral of `invitee` into the inviter's saved record (wherever they are). Yields. -> ok, reason.
-- (options.IgnoreCooldown, AllowNewRecord and NoDeliver (an inviter here finds it on their next save, as if another
-- server wrote it): debug only)
function SocialService.QueueReferral(inviterId: number, invitee: { UserId: number, Name: string }, options): (boolean, string)
	options = options or {}
	local storeName, key = PlayerData.RecordOf(inviterId)
	local now = os.time()
	local reason = "not written"
	local committed = PlayerData.UpdateRecord(storeName, key, function(record)
		reason = nil
		if record == nil and not options.AllowNewRecord then
			reason = "the inviter has no save"
			return nil
		end
		local updated = if type(record) == "table" then table.clone(record) else {}
		local referrals = SocialRules.Clean(updated.Referrals)
		if not referrals then
			reason = "the inviter's referrals can't be read"
			return nil
		end
		local ok, refused = SocialRules.CanQueue(referrals, invitee.UserId, if options.IgnoreCooldown then math.huge else now)
		if not ok then
			reason = refused
			return nil
		end
		updated.Referrals = SocialRules.Queue(referrals, invitee.UserId, invitee.Name, now)
		return updated
	end)
	if not committed or reason then
		reason = reason or "the save didn't answer"
		log(`{invitee.Name} ({invitee.UserId}) -> inviter {inviterId}: NOT counted ({reason})`)
		return false, reason
	end
	log(`{invitee.Name} ({invitee.UserId}) -> inviter {inviterId}: queued in {storeName}/{key}`)
	-- the inviter is here: their next save finds it at once
	local inviter = playerById(inviterId)
	if inviter and not options.NoDeliver then
		task.spawn(PlayerData.SaveNow, inviter)
	end
	return true, "queued"
end

-- A brand-new player joined from `inviterId`'s invite: the welcome gift (once ever), and the inviter's reward queued.
-- Yields. (options.Force: the debug menu, which skips the new-player check)
function SocialService.ReferralJoin(player: Player, inviterId: number, options): (boolean, string)
	options = options or {}
	local data = PlayerData.Edit(player)
	if not data then
		return false, "data not ready"
	end
	if data.ReferredBy ~= nil then
		return false, "already referred"
	end
	if not options.Force and not PlayerData.IsNewPlayer(player) then
		log(`{player.Name} ({player.UserId}) joined from {inviterId}'s invite but isn't a new player: not a referral`)
		return false, "not a new player"
	end
	if inviterId == player.UserId then
		return false, "can't invite yourself"
	end
	data.ReferredBy = inviterId
	LuckService.AddPotion(player, REFERRAL.WelcomePotionSeconds)
	PlayerData.MarkImportant(player)
	local inviterName = nameOf(inviterId)
	gameEvent:FireClient(player, "ReferralWelcome", { From = inviterName, Minutes = REFERRAL.WelcomePotionSeconds // 60 })
	Analytics.Custom(player, "ReferralJoined")
	log(`{player.Name} ({player.UserId}) {if options.Force then "(debug)" else "is new and"} joined from {inviterName} ({inviterId})'s invite: welcome Luck Potion`)
	local queued, reason = SocialService.QueueReferral(inviterId, { UserId = player.UserId, Name = player.DisplayName }, options)
	return true, if queued then "welcomed; the inviter's reward is queued" else `welcomed; the inviter's reward was refused ({reason})`
end

-- The inviter's session handles referrals that arrived in their record.
local function arrived(player: Player, entries)
	local data = PlayerData.Edit(player)
	if not data then
		return
	end
	for _, entry in entries do
		if SocialRules.Apply(data.Referrals, entry) then
			LuckService.AddPotion(player, REFERRAL.PotionSeconds)
			gameEvent:FireClient(player, "ReferralJoined", {
				Name = entry.Name,
				Count = data.Referrals.Count,
				Bonus = math.floor((SocialRules.ReferralMultiplier(data.Referrals.Count) - 1) * 100 + 0.5),
				Minutes = REFERRAL.PotionSeconds // 60,
			})
			Analytics.Custom(player, "ReferralRewarded", data.Referrals.Count)
			log(`{player.Name} ({player.UserId}): {entry.Name} ({entry.Id}) joined from their invite: referral {data.Referrals.Count}/{REFERRAL.MaxReferrals}`)
		else
			log(`{player.Name} ({player.UserId}): {entry.Name} ({entry.Id}) arrived but didn't count (already {data.Referrals.Count}/{REFERRAL.MaxReferrals} or seen)`)
		end
	end
	player:SetAttribute("ReferralCount", data.Referrals.Count)
	PlayerData.MarkImportant(player)
	PlayerData.Publish(player)
end

function SocialService.Start()
	gameEvent = ReplicatedStorage:WaitForChild("GameEvent")
	Economy.AddExtra(SocialService.FriendMultiplier)
	Economy.AddExtra(SocialService.ReferralMultiplier)
	Players.PlayerAdded:Connect(checkPairs)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPairs, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		pretend[player] = nil
		for key in pairs_ do
			local a, b = string.match(key, "^(%-?%d+):(%-?%d+)$")
			if tonumber(a) == player.UserId or tonumber(b) == player.UserId then
				pairs_[key] = nil
			end
		end
		task.defer(publishFriends) -- (after the player is gone)
	end)
	Workspace:GetAttributeChangedSignal("StudioFriends"):Connect(publishFriends)
	PlayerData.OnReferralsArrived(arrived)
	PlayerData.OnLoaded(function(player, data)
		player:SetAttribute("ReferralCount", data.Referrals.Count)
		local ok, joinData = pcall(player.GetJoinData, player)
		local inviterId = SocialRules.ReferrerFrom(if ok then joinData else nil, player.UserId)
		if inviterId and data.ReferredBy == nil then
			SocialService.ReferralJoin(player, inviterId)
		end
	end)
end

return SocialService
