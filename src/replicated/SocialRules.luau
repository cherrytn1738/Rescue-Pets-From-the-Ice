--[[
SocialRules: the friend boost and invite referrals, as pure functions (no services; SocialConfig's numbers).
Used by SocialService (server) and PlayerData (the saved Referrals), tested by tests/Social.spec.luau.

A player's saved referrals (PlayerData, `Referrals`):
  { Count = referrals counted (0..MaxReferrals: each +5% crystals forever),
    Ids = the invitees already handled (user ids; one referral per invitee, ever),
    LastAt = os.time() of the last one counted (the cooldown),
    Pending = { { Id = invitee user id, Name = their display name, At = os.time() } } }
Pending is written by OTHER servers into the inviter's saved record (PlayerData.UpdateRecord) and lives in the store
only: the inviter's own saves merge it (MergePending), never overwrite it, like the GiftInbox. The invitee's side is
`ReferredBy` (the inviter's user id) in the invitee's own save.
]]
local SocialConfig = require(script.Parent.SocialConfig)

local SocialRules = {}

local BOOST = SocialConfig.FriendBoost
local REFERRAL = SocialConfig.Referral
local MAX_USER_ID = 2 ^ 53
local MAX_NAME = 40

local function isInteger(value, min: number, max: number): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and value >= min and value <= max
end

function SocialRules.IsUserId(value): boolean
	return isInteger(value, -MAX_USER_ID, MAX_USER_ID) and value ~= 0
end

-- Friend boost -------------------------------------------------------------------------------------

-- The friends that count (at most MaxFriends).
function SocialRules.CountedFriends(friendsHere: number): number
	if type(friendsHere) ~= "number" or friendsHere ~= friendsHere or friendsHere < 0 then
		return 0
	end
	return math.min(math.floor(friendsHere), BOOST.MaxFriends)
end

-- The crystal multiplier for this many friends in the server: 1 + 10% each, at most +50%.
function SocialRules.FriendMultiplier(friendsHere: number): number
	return 1 + BOOST.PerFriend * SocialRules.CountedFriends(friendsHere)
end

-- The friends cache's key for a pair of players (the same either way round).
function SocialRules.PairKey(a: number, b: number): string
	return if a < b then `{a}:{b}` else `{b}:{a}`
end

-- How many of `others` (user ids in the server, the player excluded) are the player's friends, from the cache of pairs
-- ({ [PairKey] = true/false }; a pair not checked yet counts as not friends).
function SocialRules.FriendsHere(userId: number, others: { number }, pairs): number
	local count = 0
	for _, other in others do
		if other ~= userId and pairs[SocialRules.PairKey(userId, other)] == true then
			count += 1
		end
	end
	return count
end

-- Referrals ----------------------------------------------------------------------------------------

-- Who invited this player, from their join data (Player:GetJoinData()): ReferredByPlayerId, if it's a real user id
-- and not the player themself. nil otherwise.
function SocialRules.ReferrerFrom(joinData, userId: number): number?
	local by = type(joinData) == "table" and joinData.ReferredByPlayerId
	if not SocialRules.IsUserId(by) or by == userId then
		return nil
	end
	return by
end

-- The crystal multiplier from referrals counted: 1 + 5% each, at most +25%.
function SocialRules.ReferralMultiplier(count: number): number
	if not isInteger(count, 0, math.huge) then
		return 1
	end
	return 1 + REFERRAL.BonusPerReferral * math.min(count, REFERRAL.MaxReferrals)
end

-- A pending entry, cleaned (nil if it can't be read).
function SocialRules.CleanEntry(entry)
	if type(entry) ~= "table" or not SocialRules.IsUserId(entry.Id) or not isInteger(entry.At, 0, math.huge) then
		return nil
	end
	local name = "A friend"
	if type(entry.Name) == "string" and #entry.Name > 0 and utf8.len(entry.Name) then
		-- (cut by characters, never inside one: a display name can be any script, and a broken character would make the
		-- whole save unwritable)
		local stop = utf8.offset(entry.Name, MAX_NAME + 1)
		name = if stop then string.sub(entry.Name, 1, stop - 1) else entry.Name
	end
	return { Id = entry.Id, Name = name, At = entry.At }
end

function SocialRules.New()
	return { Count = 0, Ids = {}, LastAt = 0, Pending = {} }
end

-- A saved Referrals, cleaned. Missing: a new one. Not a table, or a count that can't be read: nil (it pays +5% per
-- referral forever, so the load fails closed rather than guessing). Unreadable ids and entries are dropped; pending
-- entries already handled drop too.
function SocialRules.Clean(saved)
	if saved == nil then
		return SocialRules.New()
	end
	if type(saved) ~= "table" or not isInteger(saved.Count, 0, REFERRAL.MaxReferrals) then
		return nil
	end
	local clean = SocialRules.New()
	clean.Count = saved.Count
	clean.LastAt = if isInteger(saved.LastAt, 0, math.huge) then saved.LastAt else 0
	for _, id in (if type(saved.Ids) == "table" then saved.Ids else {}) do
		if SocialRules.IsUserId(id) and not table.find(clean.Ids, id) and #clean.Ids < REFERRAL.MaxIds then
			table.insert(clean.Ids, id)
		end
	end
	clean.Pending = SocialRules.MergePending(saved.Pending, clean.Ids)
	return clean
end

-- Whether a session's Referrals is valid to save (PlayerData's check before each save; Pending isn't there: it lives
-- in the store).
function SocialRules.IsClean(referrals): boolean
	if type(referrals) ~= "table" or not isInteger(referrals.Count, 0, REFERRAL.MaxReferrals)
		or not isInteger(referrals.LastAt, 0, math.huge) or type(referrals.Ids) ~= "table" or #referrals.Ids > REFERRAL.MaxIds then
		return false
	end
	for _, id in referrals.Ids do
		if not SocialRules.IsUserId(id) then
			return false
		end
	end
	return referrals.Pending == nil
end

-- The stored pending entries to keep: readable, not handled yet (not in ids), no repeats, at most MaxPending.
function SocialRules.MergePending(stored, ids: { number }): { any }
	local kept = {}
	for _, entry in (if type(stored) == "table" then stored else {}) do
		local clean = SocialRules.CleanEntry(entry)
		if clean and not table.find(ids, clean.Id) and #kept < REFERRAL.MaxPending then
			local repeated = false
			for _, other in kept do
				repeated = repeated or other.Id == clean.Id
			end
			if not repeated then
				table.insert(kept, clean)
			end
		end
	end
	return kept
end

-- Can a referral of `inviteeId` be written into this (clean) saved Referrals at `now`? -> ok, reason.
-- Refused: an invitee already handled or waiting (one referral per invitee), the inviter's referrals full
-- (MaxReferrals counted or waiting), one within the cooldown (CooldownSeconds since the last counted or waiting), or
-- too many waiting.
function SocialRules.CanQueue(referrals, inviteeId: number, now: number): (boolean, string?)
	if not SocialRules.IsUserId(inviteeId) then
		return false, "not a player"
	end
	if table.find(referrals.Ids, inviteeId) then
		return false, "already counted"
	end
	local latest = referrals.LastAt
	for _, entry in referrals.Pending do
		if entry.Id == inviteeId then
			return false, "already waiting"
		end
		latest = math.max(latest, entry.At)
	end
	if referrals.Count + #referrals.Pending >= REFERRAL.MaxReferrals then
		return false, "the inviter's referrals are full"
	end
	if latest > 0 and now - latest < REFERRAL.CooldownSeconds then
		return false, "cooldown"
	end
	if #referrals.Pending >= REFERRAL.MaxPending then
		return false, "too many waiting"
	end
	return true, nil
end

-- A saved record's Referrals with this referral added to Pending (after CanQueue said yes). Returns the record's new
-- Referrals table (a clean copy; Count, Ids and LastAt kept as stored).
function SocialRules.Queue(referrals, inviteeId: number, name: string, now: number)
	local updated = table.clone(referrals)
	updated.Ids = table.clone(referrals.Ids)
	updated.Pending = table.clone(referrals.Pending)
	table.insert(updated.Pending, SocialRules.CleanEntry({ Id = inviteeId, Name = name, At = now }))
	return updated
end

-- The inviter's session handles one arrived entry: the invitee is remembered (so it never counts twice), and it counts
-- while fewer than MaxReferrals have. Changes `referrals` in place. -> true when it counted (its rewards are due).
function SocialRules.Apply(referrals, entry): boolean
	if table.find(referrals.Ids, entry.Id) then
		return false
	end
	table.insert(referrals.Ids, entry.Id)
	while #referrals.Ids > REFERRAL.MaxIds do
		table.remove(referrals.Ids, 1)
	end
	if referrals.Count >= REFERRAL.MaxReferrals then
		return false
	end
	referrals.Count += 1
	referrals.LastAt = math.max(referrals.LastAt, entry.At)
	return true
end

return SocialRules
