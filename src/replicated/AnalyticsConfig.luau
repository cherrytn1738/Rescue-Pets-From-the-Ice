--[[
AnalyticsConfig: every funnel the game sends to Roblox's analytics (AnalyticsService), in one place.
Only the server sends them (src/server/Analytics.luau); events only record in a published game, so
Studio sends nothing and prints `[Analytics]` lines instead.

NEVER rename a step or a funnel, or reorder steps, once the game is live: the Creator Hub charts are
keyed by funnel name and step number, and a rename splits a chart in two. Add new steps at the end.

Roblox counts a step as reached when that step OR ANY LATER ONE is logged (a later step completes the
earlier ones), so the server only ever logs a funnel's steps in order (AnalyticsRules).

  Onboarding  one-time, per player (LogOnboardingFunnelStepEvent). A step reached early waits until
              every step before it is logged.
  Shops       recurring, one funnel session (a GUID) per visit to the shop (LogFunnelStepEvent).

Nothing personal is sent: the player object (which Roblox needs), step numbers and these names.
]]
local AnalyticsConfig = {}

-- The onboarding funnel. Step numbers are the list order. Each step:
--   { Key = "Joined", Name = "Joined" }   Key: what code passes to Analytics.Onboarding;
--                                         Name: what the Creator Hub chart shows (short, stable).
-- A step with Key "Joined" is logged by Analytics itself when a player's data loads; the game logs
-- every other step with Analytics.Onboarding(player, key).
-- The game's first-session funnel (docs/GAME_DESIGN.md, "Technical design": Joined, First tap, First
-- building, First rescue, First pet equipped, First upgrade, Tutorial done, First rebirth). The tutorial's last step
-- buys a tool, so First upgrade (a tool, Frost Touch, a building or ice upgrade) comes before Tutorial done.
-- docs/ANALYTICS.md lists every event.
AnalyticsConfig.Onboarding = {
	{ Key = "Joined", Name = "Joined" },
	{ Key = "FirstTap", Name = "First tap" },
	{ Key = "FirstBuilding", Name = "First building" },
	{ Key = "FirstRescue", Name = "First rescue" },
	{ Key = "FirstPetEquipped", Name = "First pet equipped" },
	{ Key = "FirstUpgrade", Name = "First upgrade" },
	{ Key = "TutorialDone", Name = "Tutorial done" },
	{ Key = "FirstRebirth", Name = "First rebirth" },
}

AnalyticsConfig.Shops = {
	-- The Robux shop window (SHOP button). Step 2 is a tap on an item's INFO button, or its buy
	-- button (which opens its card's purchase); step 3 is Roblox's purchase prompt opening from this
	-- visit; step 4 is the prompt closing with a purchase.
	Robux = {
		Funnel = "RobuxShop",
		Steps = { "Opened shop", "Viewed item", "Prompt shown", "Purchased" },
	},
}

-- Progression: two one-time funnels (each step logged once per player, ever), sent with the recurring
-- funnel API under one funnel session per player (a random id kept in the save, `Funnels.ProgressId`;
-- never the user id). Two funnels, not one, because layers and rebirth ranks don't come in a fixed
-- order against each other (layer 5 can come before or after rank 3), and a funnel step completes
-- every step before it. Layer steps are LayerConfig layer numbers 1-6; rank steps are the rebirth
-- counts of the ranks in `Ranks` (RebirthConfig.Ranks: rank 1 is the first rebirth).
AnalyticsConfig.Progression = {
	Layers = {
		Funnel = "LayersReached",
		Steps = { "Layer 1 Fresh Snow", "Layer 2 Blue Ice", "Layer 3 Ancient Ice", "Layer 4 Crystal Ice", "Layer 5 Primordial Ice", "Layer 6 Frozen Core" },
	},
	-- the daily calendar (DailyRules.FunnelStep): each day 1-7 of the first week once per player ever
	Daily = {
		Funnel = "DailyStreak",
		Steps = { "Day 1", "Day 2", "Day 3", "Day 4", "Day 5", "Day 6", "Day 7" },
	},
	Ranks = {
		Funnel = "RebirthRanks",
		-- every rank, 1 to 10 (set before launch: a live funnel's steps can't be inserted or reordered)
		Rebirths = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 },
		Steps = { "Rank 1 Ice Breaker", "Rank 2 Frost Finder", "Rank 3 Glacier Diver", "Rank 4 Crystal Carver", "Rank 5 Aurora Seeker",
			"Rank 6 Core Keeper", "Rank 7 Blizzard Warden", "Rank 8 Avalanche Hero", "Rank 9 Polar Champion", "Rank 10 Glacier Legend" },
	},
}

-- Economy events: every crystal earned and spent (LogEconomyEvent, currency "Crystals"). Steady
-- flows (taps, buildings, rescues, the rush share) are added up per player and sent every
-- FlushSeconds (and when the player leaves or the server closes), so a player costs about one event a
-- minute; one-off flows (daily chest, codes, offline, bundles, upgrades) are sent at once.
-- Each source: TransactionType (Roblox's Enum.AnalyticsEconomyTransactionType name, or a custom one)
-- and Sku (the item column on the Creator Hub; a source with Sku = nil passes its own: a code, a
-- product key, a building id). NEVER rename a currency, source Sku or transaction type once live.
AnalyticsConfig.Economy = {
	Currency = "Crystals",
	FlushSeconds = 300,
	Sources = {
		Taps = { TransactionType = "Gameplay", Sku = "Taps", Batched = true },
		AutoPick = { TransactionType = "Gameplay", Sku = "AutoPick", Batched = true },
		Buildings = { TransactionType = "Gameplay", Sku = "Buildings", Batched = true },
		Rescue = { TransactionType = "Gameplay", Sku = "Rescue", Batched = true },
		-- the extra crystals a rush adds to taps, buildings and rescues (the part above x1): Comet Power's x2 breaking
		-- drops twice the crystals, the Server Frost Rush pays x2 crystals
		IceComet = { TransactionType = "Gameplay", Sku = "CometPower", Batched = true },
		ServerFrostRush = { TransactionType = "IAP", Sku = "ServerFrostRush", Batched = true },
		DailyChest = { TransactionType = "TimedReward", Sku = "DailyChest" }, -- (the old one-chest daily: no longer paid)
		DailyReward = { TransactionType = "TimedReward" }, -- Sku: the calendar's day (Day1 .. Day7)
		Offline = { TransactionType = "TimedReward", Sku = "Offline" },
		Code = { TransactionType = "Code" }, -- Sku: the code
		Bundle = { TransactionType = "IAP" }, -- Sku: the product key (CrystalPouch, ...)
		Advent = { TransactionType = "TimedReward" }, -- Sku: the door (Advent<day>), the Christmas advent calendar
		Debug = nil, -- (debug-menu crystals are never sent)
	},
	Sinks = {
		Building = { TransactionType = "Shop", Batched = true }, -- Sku: the building id
		Upgrade = { TransactionType = "Shop" }, -- Sku: the upgrade id
	},
}

-- Custom events (LogCustomEvent). NEVER rename one once live.
AnalyticsConfig.Custom = {
	CometSpawned = "IceCometSpawned", -- an Ice Comet landed: logged for every player in the server, value = players here
	CometTapped = "IceCometTapped", -- a player tapped it and got Comet Power: value = its breaking multiplier
	VariantRolled = "VariantRolled", -- a rescue rolled a rare variant (Aurora and up): value = the variant's tier (3-7)
	ReferralJoined = "ReferralJoined", -- a brand-new player joined from a friend's invite (logged on the new player)
	ReferralRewarded = "ReferralRewarded", -- an inviter's referral counted (logged on the inviter): value = referrals counted (1-5)
	TitleRolled = "TitleRolled", -- a rescue rolled an Epic or Mythic title: value = the title's tier (3 Epic, 4 Mythic)
	-- Counted (Analytics.Count): added up per player and sent with the batched crystal flows (every FlushSeconds, on
	-- leaving, at shutdown), value = how many since the last send.
	Crescendo = "Crescendo", -- the Rhythm Streak's Crescendo, as the server counts the streak (TapService)
	Finisher = "Finisher", -- the player's own hit broke their block (IceBlockService): CustomField01 "Taps" or "AutoPick"
	-- Sent at once:
	CodeRedeemed = "CodeRedeemed", -- a promo code paid out (CodeService): CustomField01 the code (only CodesConfig's codes)
	DailyClaimed = "DailyClaimed", -- the daily calendar paid a day (DailyService): value = the day (1-7), CustomField01 its rewards
}

-- Every custom event also carries CustomField02, how long ago the player joined, in these buckets (AnalyticsRules.DaysBucket:
-- "Day 0", "Day 1", "Days 2-6", "Days 7-13", "Days 14-29", "Days 30+"; from PlayerData.DaysSinceJoin).
AnalyticsConfig.DaysSinceJoin = { 0, 1, 2, 7, 14, 30 }

-- The ShopVisit RemoteEvent (the Robux shop window says it opened, closed, or an INFO was tapped).
AnalyticsConfig.VisitRate = { MinSeconds = 0.2, PerMinute = 40 }

-- The step number of an onboarding step's Key.
AnalyticsConfig.OnboardingStep = {}
for number, step in AnalyticsConfig.Onboarding do
	AnalyticsConfig.OnboardingStep[step.Key] = number
end

return AnalyticsConfig
