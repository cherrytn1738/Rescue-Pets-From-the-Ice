-- Social spec: the friend boost and invite referrals (SocialConfig, SocialRules, SocialService; docs/GAME_DESIGN.md
-- "Friend boost and invites"). The rules for real; the service with fake players, saves and rewards. (The owner's save
-- merging Referrals.Pending is in PlayerData.spec.) Run: python tools/run_specs.py Social
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end

	local replicated = {}
	local function loadShared(name)
		local chunk = assert(loadstring(sources[name], name))
		setfenv(chunk, setmetatable({
			game = { GetService = function()
				return replicated
			end },
			script = { Parent = replicated },
			require = function(module)
				return module
			end,
		}, { __index = getfenv(1) }))
		replicated[name] = chunk()
		return replicated[name]
	end
	local SocialConfig = loadShared("SocialConfig")
	local SocialRules = loadShared("SocialRules")
	local REFERRAL = SocialConfig.Referral

	-- The numbers ---------------------------------------------------------------------------------
	check(SocialConfig.FriendBoost.PerFriend == 0.10 and SocialConfig.FriendBoost.MaxFriends == 5, "the friend boost is +10% a friend, 5 at most")
	check(REFERRAL.BonusPerReferral == 0.05 and REFERRAL.MaxReferrals == 5 and REFERRAL.CooldownSeconds == 600, "referrals: +5% each, 5 at most, 10-minute cooldown")
	check(REFERRAL.PotionSeconds == 900 and REFERRAL.WelcomePotionSeconds == 900, "both Luck Potions last 15 minutes")

	-- Friend boost: counting and the cap -----------------------------------------------------------
	local expected = { [0] = 1, 1.1, 1.2, 1.3, 1.4, 1.5, 1.5, 1.5 }
	for friends = 0, 7 do
		check(math.abs(SocialRules.FriendMultiplier(friends) - expected[friends]) < 1e-9, `{friends} friends here: crystals x{expected[friends]}`)
	end
	check(SocialRules.FriendMultiplier(-3) == 1 and SocialRules.FriendMultiplier(0 / 0) == 1, "nonsense counts give no boost")
	check(SocialRules.PairKey(5, 2) == SocialRules.PairKey(2, 5), "a pair's key is the same either way round")
	local cache = { [SocialRules.PairKey(1, 2)] = true, [SocialRules.PairKey(1, 3)] = false, [SocialRules.PairKey(2, 3)] = true }
	check(SocialRules.FriendsHere(1, { 1, 2, 3, 4 }, cache) == 1, "only the cached friends count (a pair not checked yet doesn't)")
	check(SocialRules.FriendsHere(2, { 1, 2, 3 }, cache) == 2, "friendship counts for both sides")

	-- Join data -------------------------------------------------------------------------------------
	check(SocialRules.ReferrerFrom(nil, 10) == nil and SocialRules.ReferrerFrom({}, 10) == nil, "no join data: no referrer")
	check(SocialRules.ReferrerFrom({ ReferredByPlayerId = 0 }, 10) == nil, "ReferredByPlayerId 0: no referrer")
	check(SocialRules.ReferrerFrom({ ReferredByPlayerId = 10 }, 10) == nil, "yourself: no referrer")
	check(SocialRules.ReferrerFrom({ ReferredByPlayerId = "20" }, 10) == nil and SocialRules.ReferrerFrom({ ReferredByPlayerId = 2.5 }, 10) == nil,
		"a referrer that isn't a whole user id: none")
	check(SocialRules.ReferrerFrom({ ReferredByPlayerId = 20 }, 10) == 20, "a friend's invite: their user id")

	-- Referral multiplier and the queue rules -------------------------------------------------------
	check(SocialRules.ReferralMultiplier(0) == 1 and math.abs(SocialRules.ReferralMultiplier(3) - 1.15) < 1e-9
		and math.abs(SocialRules.ReferralMultiplier(9) - 1.25) < 1e-9, "+5% per referral, +25% at most")
	local now = 1_000_000
	local fresh = SocialRules.Clean(nil)
	check(fresh.Count == 0 and #fresh.Ids == 0 and #fresh.Pending == 0, "no saved referrals: a new, empty record")
	check(SocialRules.Clean("x") == nil and SocialRules.Clean({ Count = 6 }) == nil, "unreadable referrals, or a count past the cap, fail closed")
	check((SocialRules.CanQueue(fresh, 50, now)), "a first referral can be queued")
	local one = SocialRules.Queue(fresh, 50, "Friend", now)
	check(#one.Pending == 1 and one.Pending[1].Id == 50 and #fresh.Pending == 0, "queuing adds to Pending (a copy)")
	check(select(2, SocialRules.CanQueue(one, 50, now + 3600)) == "already waiting", "one referral per invitee: a second write refused")
	check(select(2, SocialRules.CanQueue(one, 51, now + 60)) == "cooldown", "another within 10 minutes of a waiting one: refused")
	check((SocialRules.CanQueue(one, 51, now + REFERRAL.CooldownSeconds)), "...allowed once 10 minutes have passed")
	local counted = { Count = 2, Ids = { 7, 8 }, LastAt = now - 100, Pending = {} }
	check(select(2, SocialRules.CanQueue(counted, 7, now + 9999)) == "already counted", "an invitee already counted never counts again")
	check(select(2, SocialRules.CanQueue(counted, 9, now)) == "cooldown", "within 10 minutes of the last one counted: refused")
	local full = { Count = 4, Ids = { 1, 2, 3, 4 }, LastAt = 0, Pending = { { Id = 5, Name = "x", At = now - 9999 } } }
	check(select(2, SocialRules.CanQueue(full, 6, now)) == "the inviter's referrals are full", "5 counted or waiting: no more")

	-- The service, with fakes ------------------------------------------------------------------------
	local function signal()
		local callbacks = {}
		return {
			Connect = function(_, fn)
				table.insert(callbacks, fn)
			end,
			Fire = function(_, ...)
				for _, fn in callbacks do
					fn(...)
				end
			end,
		}
	end
	local friendships = { ["1:2"] = true, ["1:4"] = true }
	local friendChecks = 0
	local players = { PlayerAdded = signal(), PlayerRemoving = signal(), list = {} }
	function players:GetPlayers()
		return table.clone(self.list)
	end
	function players:GetNameFromUserIdAsync(id)
		return "User" .. id
	end
	local saves = {} -- [player] = live data
	local newPlayers = {}
	local records = {} -- [key] = a stored record (offline players)
	local potions, events, analytics, extras = {}, {}, {}, {}
	local loadedCallback, arrivalCallback
	local function makePlayer(userId, joinData)
		local attributes = {}
		local player = { UserId = userId, Name = "P" .. userId, DisplayName = "Player" .. userId }
		function player:GetAttribute(name)
			return attributes[name]
		end
		function player:SetAttribute(name, value)
			attributes[name] = value
		end
		function player:IsFriendsWith(other)
			friendChecks += 1
			return friendships[SocialRules.PairKey(self.UserId, other)] == true
		end
		function player:GetJoinData()
			return joinData or {}
		end
		return player
	end
	local function join(userId, isNew, joinData)
		local player = makePlayer(userId, joinData)
		saves[player] = { LuckPotion = 0, Referrals = SocialRules.New() }
		saves[player].Referrals.Pending = nil
		newPlayers[player] = isNew
		table.insert(players.list, player)
		players.PlayerAdded:Fire(player)
		loadedCallback(player, saves[player])
		return player
	end
	local function leave(player)
		players.PlayerRemoving:Fire(player)
		table.remove(players.list, table.find(players.list, player))
		saves[player] = nil
	end
	local server = {
		Analytics = { Custom = function(player, key, value)
			table.insert(analytics, { player = player, key = key, value = value })
		end },
		Economy = { AddExtra = function(callback)
			table.insert(extras, callback)
		end },
		LuckService = { AddPotion = function(player, seconds)
			potions[player] = (potions[player] or 0) + seconds
			return true
		end },
		PlayerData = {
			Edit = function(player)
				return saves[player]
			end,
			IsNewPlayer = function(player)
				return newPlayers[player] == true
			end,
			MarkImportant = function() end,
			Publish = function() end,
			SaveNow = function() end,
			RecordOf = function(userId)
				return "Store", "Player_" .. userId
			end,
			UpdateRecord = function(_, key, transform)
				local result = transform(if records[key] then table.clone(records[key]) else nil)
				if result then
					records[key] = result
				end
				return true
			end,
			OnLoaded = function(callback)
				loadedCallback = callback
			end,
			OnReferralsArrived = function(callback)
				arrivalCallback = callback
			end,
		},
	}
	replicated.GameEvent = { FireClient = function(_, player, kind, payload)
		table.insert(events, { player = player, kind = kind, payload = payload })
	end }
	replicated.WaitForChild = function(self, name)
		return self[name]
	end
	local workspaceAttributes = {}
	local services = {
		Players = players,
		ReplicatedStorage = replicated,
		RunService = { IsStudio = function()
			return false
		end },
		Workspace = {
			GetAttribute = function(_, name)
				return workspaceAttributes[name]
			end,
			GetAttributeChangedSignal = function()
				return signal()
			end,
		},
	}
	local clock = now
	local chunk = assert(loadstring(sources.SocialService, "SocialService"))
	setfenv(chunk, setmetatable({
		game = { GetService = function(_, name)
			return assert(services[name], name)
		end },
		script = { Parent = server },
		require = function(module)
			return module
		end,
		task = {
			spawn = function(fn, ...)
				fn(...)
			end,
			defer = function(fn, ...)
				fn(...)
			end,
		},
		os = { time = function()
			return clock
		end },
		print = function() end,
	}, { __index = getfenv(1) }))
	local SocialService = chunk()
	SocialService.Start()
	check(#extras == 2, "the friend boost and the referrals are crystal extras (Economy.AddExtra)")

	-- Friends here: checked once per pair, both sides, the cap, and leaving
	local a = join(1, false)
	local b = join(2, false)
	local c = join(3, false)
	check(a:GetAttribute("FriendsHere") == 1 and b:GetAttribute("FriendsHere") == 1 and c:GetAttribute("FriendsHere") == 0,
		"friends in the server count for both of them; a stranger counts none")
	check(friendChecks == 3, "each pair is checked once (IsFriendsWith yields: cached)")
	check(math.abs(extras[1](a) - 1.1) < 1e-9 and extras[1](c) == 1, "a friend here: +10% crystals")
	local d = join(4, false)
	check(a:GetAttribute("FriendsHere") == 2 and math.abs(extras[1](a) - 1.2) < 1e-9, "two friends: +20%")
	leave(b)
	check(a:GetAttribute("FriendsHere") == 1, "a friend leaving: the boost drops")
	SocialService.PretendFriends(a, 9)
	check(a:GetAttribute("FriendsHere") == 5 and math.abs(extras[1](a) - 1.5) < 1e-9, "more than 5 friends: +50% at most")
	SocialService.PretendFriends(a, nil)
	leave(c)
	leave(d)

	-- Referrals: a brand-new invitee, once
	records.Player_20 = { Crystals = 5 } -- (the inviter has a save, offline)
	local invitee = join(30, true, { ReferredByPlayerId = 20 })
	check(saves[invitee].ReferredBy == 20 and potions[invitee] == REFERRAL.WelcomePotionSeconds, "a brand-new invitee: ReferredBy saved and a welcome Luck Potion")
	local welcome
	for _, event in events do
		welcome = welcome or (event.player == invitee and event.kind == "ReferralWelcome" and event.payload)
	end
	check(welcome and welcome.From == "User20" and welcome.Minutes == 15, "...and the 'Welcome! Your friend invited you' banner names the friend")
	check(analytics[#analytics].key == "ReferralJoined", "...analytics ReferralJoined")
	check(#records.Player_20.Referrals.Pending == 1 and records.Player_20.Referrals.Pending[1].Id == 30 and records.Player_20.Crystals == 5,
		"the offline inviter's reward waits in their saved record (the rest of it untouched)")
	check(not (SocialService.ReferralJoin(invitee, 20)), "the same invitee never counts twice")
	check(potions[invitee] == REFERRAL.WelcomePotionSeconds and #records.Player_20.Referrals.Pending == 1, "...no second potion, nothing more queued")
	local returning = join(31, false, { ReferredByPlayerId = 20 })
	check(saves[returning].ReferredBy == nil and potions[returning] == nil, "a player who has played before isn't a referral")
	local selfInvite = join(32, true, { ReferredByPlayerId = 32 })
	check(saves[selfInvite].ReferredBy == nil and potions[selfInvite] == nil, "nobody refers themself")
	local orphan = join(33, true, { ReferredByPlayerId = 21 })
	check(saves[orphan].ReferredBy == 21 and potions[orphan] == REFERRAL.WelcomePotionSeconds and records.Player_21 == nil,
		"an inviter with no save: the newcomer is still welcomed, nothing is written for the inviter")
	-- the cooldown, then the cap, at write time
	local soon = join(34, true, { ReferredByPlayerId = 20 })
	check(saves[soon].ReferredBy == 20 and #records.Player_20.Referrals.Pending == 1, "a second referral within 10 minutes isn't counted for the inviter")
	for index = 1, 6 do
		clock += REFERRAL.CooldownSeconds
		join(40 + index, true, { ReferredByPlayerId = 20 })
	end
	check(#records.Player_20.Referrals.Pending == REFERRAL.MaxReferrals, "at most 5 referrals are counted per inviter")

	-- The inviter's session: each arrival counts once, with its rewards; past 5 nothing more
	records.Player_60 = nil
	local host = join(60, false)
	local entries = { { Id = 70, Name = "Ann", At = clock }, { Id = 71, Name = "Bo", At = clock } }
	table.clear(events)
	arrivalCallback(host, entries)
	check(saves[host].Referrals.Count == 2 and potions[host] == 2 * REFERRAL.PotionSeconds, "each arrival counts: +1 referral and a Luck Potion")
	check(events[1].kind == "ReferralJoined" and events[1].payload.Name == "Ann" and events[2].payload.Bonus == 10,
		"'<friend> joined from your invite!' with the bonus so far")
	check(analytics[#analytics].key == "ReferralRewarded" and analytics[#analytics].value == 2, "...analytics ReferralRewarded (value: referrals counted)")
	arrivalCallback(host, entries)
	check(saves[host].Referrals.Count == 2 and potions[host] == 2 * REFERRAL.PotionSeconds, "an arrival seen again counts nothing")
	check(math.abs(extras[2](host) - 1.10) < 1e-9, "two referrals: +10% crystals forever")
	local more = {}
	for index = 1, 5 do
		table.insert(more, { Id = 80 + index, Name = "N" .. index, At = clock })
	end
	arrivalCallback(host, more)
	check(saves[host].Referrals.Count == 5 and potions[host] == 5 * REFERRAL.PotionSeconds and math.abs(extras[2](host) - 1.25) < 1e-9,
		"the 6th and 7th don't count: +25% and five potions at most")
	check(#saves[host].Referrals.Ids == 7, "...but every invitee is remembered (so the save drops them from Pending)")
	return passed
end
