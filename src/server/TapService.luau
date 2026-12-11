--[[
TapService: tapping the ice (docs/GAME_DESIGN.md, "Technical design" and "UI and controls"). Server
only.

The client counts taps and sends the total every GameConfig.Taps.BatchSeconds on TapBatch. The
server:
 - accepts a whole number only, and only from near the player's own block: within MaxDistance studs of its footprint
   (PlotService.BlockDistance), in their own plot. Lag-proof: where each player stands is sampled every
   SampleSeconds, and a batch counts if they were in range within RangeGrace seconds (they may have walked off since
   the contact); a batch from a player not seen in range yet (their position still on its way: the end of a dash)
   waits up to RangeWait seconds, then is dropped quietly. Batches are handled in order;
 - allows at most MaxPerSecond taps a second: a bucket that refills at that rate and holds at most
   BurstSeconds' worth, so a late batch isn't punished but an autoclicker can't beat the cap. Taps
   over the cap are quietly dropped (no log, no message: a fast clicker isn't a cheater);
 - hits the block with taps x EconomyRules.TapDamage (IceBlockService pays the crystals), each of the player's own taps
   harder by its Rhythm Streak step (SWING_SPEC section 14; SwingRules.ServerStreak, settings SwingConfig.Streak): the
   batch's third argument is the client's strike count after its last tap; the server keeps its own count (from 0 after
   a gap of BreakGap + BatchSeconds + ServerLag with no batch; never above its count plus the taps it allowed; 0 again
   on a rescue) and publishes it as the player attributes Streak and StreakStep before TapSeq. The streak's extra is
   damage to the ice only: crystals per tap never change (IceBlockService.Damage's iceExtra). Auto Pick neither builds
   nor keeps it;
 - answers each batch's sequence number (TapBatch's second argument, a whole number from 1): the block's HP is
   published at once, and the batch's real damage to the ice per hit (TapHits: SwingRules.EncodeHits, "seq d1 d2 ...",
   in the order they were struck: the client's damage numbers are corrected by it; none for taps it didn't take), then
   the player attribute TapSeq says the batch is counted. The client shows its own taps' damage
   at their contact, before the server has them (SwingRules.ShownHp), and drops that prediction once TapSeq passes the
   batch, whatever the server made of it (taps over the cap, out of range). The client never counts a contact from
   further than its tool reaches (SwingRules.Counts: well inside MaxDistance), so a tap shown as a full hit is one the
   server takes.
AddTaps(player, count) is the same path for taps the server makes itself; AutoTaps(player, count) lands the
Auto Pick pass's taps through the same bucket (so with your own taps they never pass the cap), quietly.
AutoSwings(player, count, spacing): Auto Pick's taps shown first (SWING_SPEC section 11): each, `spacing` seconds
apart, takes its token from the bucket, tells the owner (GameEvent "AutoSwing", { Id }: their client swings, rides it on
their own next contact, or strikes with the frost pick) and lands GameConfig.Taps.AutoPickLead seconds later; then the
player attribute AutoHit (its real damage, "id d") and AutoSeq = its Id (the client's predicted HP for it ends there).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EconomyRules = require(ReplicatedStorage.EconomyRules)
local GameConfig = require(ReplicatedStorage.GameConfig)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)
local Analytics = require(script.Parent.Analytics)
local Economy = require(script.Parent.Economy)
local IceBlockService = require(script.Parent.IceBlockService)
local PlayerData = require(script.Parent.PlayerData)
local PlotService = require(script.Parent.PlotService)

local TapService = {}

local autoIds = {} -- [player] = the last Auto Pick swing's id

local TAPS = GameConfig.Taps
local MAX_BATCH = 1000 -- anything bigger isn't a tap count
local MAX_SEQ = 2 ^ 31
local buckets = {} -- [player] = { tokens, at }
local tapListeners = {}
local nearAt = {} -- [player] = when they were last seen within MaxDistance of their block (os.clock)
local waiting = {} -- [player] = { { count, seq, claim, at, waitUntil } }: batches waiting for the player to be seen in range
local streaks = {} -- [player] = { Count, LastAt }: the Rhythm Streak as the server counts it (SwingRules.ServerStreak)

-- callback(player, taps) after taps land (the tutorial and analytics watch the first one).
function TapService.OnTaps(callback)
	table.insert(tapListeners, callback)
end

local function bucketOf(player: Player)
	local bucket = buckets[player]
	if not bucket then
		bucket = { tokens = TAPS.MaxPerSecond * TAPS.BurstSeconds, at = os.clock() }
		buckets[player] = bucket
	end
	local now = os.clock()
	bucket.tokens = math.min(TAPS.MaxPerSecond * TAPS.BurstSeconds, bucket.tokens + (now - bucket.at) * TAPS.MaxPerSecond)
	bucket.at = now
	return bucket
end

-- How many of `count` taps are allowed now (and takes them from the bucket); the rest are ignored.
function TapService.Allow(player: Player, count: number): number
	local bucket = bucketOf(player)
	local allowed = math.max(0, math.min(count, math.floor(bucket.tokens)))
	bucket.tokens -= allowed
	return allowed
end

-- The Auto Pick pass's taps: taken from the same bucket as the player's own (never logged as too fast).
function TapService.AutoTaps(player: Player, count: number): number
	local bucket = bucketOf(player)
	local allowed = math.min(count, math.floor(bucket.tokens))
	if allowed <= 0 then
		return 0
	end
	bucket.tokens -= allowed
	return TapService.AddTaps(player, allowed, "AutoPick")
end

function TapService.AutoSwings(player: Player, count: number, spacing: number)
	for i = 0, count - 1 do
		task.delay(i * spacing, function()
			if not player.Parent then -- (left)
				return
			end
			local bucket = bucketOf(player)
			if bucket.tokens < 1 then
				return -- (your own taps used the cap: no auto tap, nothing shown)
			end
			bucket.tokens -= 1
			local id = (autoIds[player] or 0) + 1
			autoIds[player] = id
			local gameEvent = ReplicatedStorage:FindFirstChild("GameEvent")
			if gameEvent then
				gameEvent:FireClient(player, "AutoSwing", { Id = id })
			end
			task.delay(TAPS.AutoPickLead, function()
				if player.Parent then
					local damage = TapService.AddTaps(player, 1, "AutoPick")
					player:SetAttribute("AutoHit", SwingRules.EncodeHits(id, if damage > 0 then { damage } else {}))
					player:SetAttribute("AutoSeq", id)
				end
			end)
		end)
	end
end

-- Lands `count` taps on the player's block. Returns the damage dealt. source: analytics ("Taps" or
-- "AutoPick"). iceExtra: the taps' damage to the ice times this (the Rhythm Streak: their multipliers' average), the
-- crystals unchanged.
function TapService.AddTaps(player: Player, count: number, source: string?, iceExtra: number?): number
	local data = PlayerData.Edit(player)
	if not data or count <= 0 then
		return 0
	end
	local damage = IceBlockService.Damage(player, data, count * EconomyRules.TapDamage(data), source or "Taps", iceExtra)
	if damage > 0 then
		Economy.RecordTaps(player, count)
		for _, callback in tapListeners do
			task.spawn(callback, player, count)
		end
	end
	return damage
end

local function validSeq(seq): boolean
	return type(seq) == "number" and seq == seq and seq % 1 == 0 and seq >= 1 and seq <= MAX_SEQ
end

-- Is the player standing near their own block now (in their plot, within MaxDistance of its footprint)?
function TapService.InRange(player: Player): boolean
	if not PlotService.InOwnPlot(player) then
		return false
	end
	local distance = PlotService.BlockDistance(player)
	return distance ~= nil and distance <= TAPS.MaxDistance
end

-- In range now, or within the last RangeGrace seconds.
local function nearEnough(player: Player, now: number): boolean
	if TapService.InRange(player) then
		nearAt[player] = now
		return true
	end
	local at = nearAt[player]
	return at ~= nil and now - at <= TAPS.RangeGrace
end

-- The Rhythm Streak's count as the server has it, for the client (before TapSeq: it reads them with the batch's answer).
local function publishStreak(player: Player)
	local streak = streaks[player]
	local count = if streak then streak.Count or 0 else 0
	player:SetAttribute("Streak", count)
	player:SetAttribute("StreakStep", SwingRules.StreakStep(count, SwingConfig.Streak))
end

local function answer(player: Player, seq, damages: { number }?)
	publishStreak(player)
	if validSeq(seq) then
		IceBlockService.Publish(player) -- (the HP first: the client's prediction ends with TapSeq)
		player:SetAttribute("TapHits", SwingRules.EncodeHits(seq, damages or {}))
		player:SetAttribute("TapSeq", seq)
	end
end

-- The player's waiting batches, oldest first: each lands once they're seen near enough, or is dropped when its wait is
-- over; a batch never overtakes an older one.
local function flush(player: Player, now: number)
	local queue = waiting[player]
	while queue and queue[1] do
		local batch = queue[1]
		local damages = {} -- each hit's damage to the ice, in the order struck (the client's numbers: TapHits)
		if nearEnough(player, now) then
			local allowed = TapService.Allow(player, batch.count)
			local streak = streaks[player] or { Count = 0 }
			streaks[player] = streak
			local multipliers, hits, crescendos = SwingRules.ServerStreak(streak, batch.at, allowed, batch.claim, SwingConfig.Streak, TAPS.BatchSeconds)
			if crescendos > 0 then
				Analytics.Count(player, "Crescendo", nil, crescendos)
			end
			if allowed > 0 then
				local damage = TapService.AddTaps(player, allowed, "Taps", multipliers / allowed)
				if damage > 0 and multipliers > 0 then
					for i, m in hits do
						damages[i] = damage * m / multipliers -- (the batch's damage shared by each hit's multiplier)
					end
				end
			end
		elseif now < batch.waitUntil then
			return
		elseif RunService:IsStudio() then
			print(string.format("[Tap] dropped %d tap(s) from %s: %.1f studs from the ice (taps count within %.1f)", batch.count,
				player.Name, PlotService.BlockDistance(player) or -1, TAPS.MaxDistance))
		end
		table.remove(queue, 1)
		answer(player, batch.seq, damages)
	end
	waiting[player] = nil
end

-- At most BatchesPerSecond TapBatch events a player (a burst of BatchBurst): a flood is dropped before any work.
local batchTokens = {} -- [player] = { tokens, at }
local function batchAllowed(player: Player, now: number): boolean
	local bucket = batchTokens[player]
	if not bucket then
		bucket = { tokens = TAPS.BatchBurst, at = now }
		batchTokens[player] = bucket
	end
	bucket.tokens = math.min(TAPS.BatchBurst, bucket.tokens + (now - bucket.at) * TAPS.BatchesPerSecond)
	bucket.at = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

local function onBatch(player: Player, count, seq, claim)
	if type(count) ~= "number" or count ~= count or count % 1 ~= 0 or count < 1 or count > MAX_BATCH then
		return
	end
	local now = os.clock()
	if not batchAllowed(player, now) then
		return -- (a flood of events: not even answered)
	end
	local queue = waiting[player] or {}
	waiting[player] = queue
	if #queue >= 20 then
		return -- (a flood while out of range: not even answered)
	end
	table.insert(queue, { count = count, seq = seq, claim = claim, at = now, waitUntil = now + TAPS.RangeWait })
	flush(player, now)
end

-- Every SampleSeconds: where each player stands (in range or not), and their waiting batches.
local sampledAt = -math.huge
local function sample()
	local now = os.clock()
	if now - sampledAt < TAPS.SampleSeconds then
		return
	end
	sampledAt = now
	for _, player in Players:GetPlayers() do
		if TapService.InRange(player) then
			nearAt[player] = now
		end
	end
	for player in waiting do
		flush(player, now)
	end
end

function TapService.Start()
	local remote = ReplicatedStorage:WaitForChild("TapBatch") :: RemoteEvent
	remote.OnServerEvent:Connect(onBatch)
	RunService.Heartbeat:Connect(sample)
	-- a rescue ends the streak (the next block starts from 0)
	IceBlockService.OnRescue(function(player)
		if streaks[player] then
			streaks[player].Count = 0
		end
		publishStreak(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
		batchTokens[player] = nil
		nearAt[player] = nil
		waiting[player] = nil
		streaks[player] = nil
		autoIds[player] = nil
	end)
end

return TapService
