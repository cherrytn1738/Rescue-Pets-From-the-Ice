-- Economy spec: EconomyRules and BlockRules (pure rules), and the server's tap cap and shop
-- (TapService, ShopService) against fakes. Run: python tools/run_specs.py Economy
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end
	local function near(a, b)
		return math.abs(a - b) <= 1e-6 * math.max(1, math.abs(b))
	end

	local modules = {}
	local function loadPure(name)
		local chunk = assert(loadstring(sources[name], name))
		setfenv(chunk, setmetatable({
			game = { GetService = function()
				return modules
			end },
			script = { Parent = modules },
			require = function(module)
				return module
			end,
		}, { __index = getfenv(1) }))
		modules[name] = chunk()
		return modules[name]
	end
	for _, name in { "BuildingConfig", "CreatureConfig", "LayerConfig", "RebirthConfig", "UpgradeConfig", "GameConfig", "NumberFormat", "LuckConfig", "VariantConfig", "VariantRules", "TitleConfig", "TitleRules", "EconomyRules", "LuckConfig", "LuckRules", "BlockRules", "PetRules", "SwingConfig", "SwingRules" } do
		loadPure(name)
	end
	local R, B = modules.EconomyRules, modules.BlockRules
	local BuildingConfig, LayerConfig, UpgradeConfig = modules.BuildingConfig, modules.LayerConfig, modules.UpgradeConfig

	local function save(overrides)
		local data = {
			Crystals = 0, CrystalsThisRun = 0, CrystalsAllTime = 0, BlockLevel = 1, Buildings = {}, Upgrades = {},
			Pets = {}, Equipped = {}, BookSeen = {}, BookGolden = {}, FrostCores = 0, Rebirths = 0, MaxLayerOpened = 5,
		}
		for key, value in overrides or {} do
			data[key] = value
		end
		return data
	end

	-- Taps and the tools ------------------------------------------------------------------------------
	check(R.TapDamage(save()) == 1, "a new player taps for 1 (the Wooden Pick)")
	check(R.TapDamage(save({ Upgrades = { "Tool2", "Tool3", "Tool4" } })) == UpgradeConfig.Tools[4].TapDamage, "the Iron Pick taps for its damage")
	check(R.ToolTier(save({ Upgrades = { "Tool2" } })) == 2, "the tool tier is the best one owned")
	check(R.ToolTier(save({ Upgrades = { "IcePick3" } })) == 1, "an old ice pick id counts for nothing here (PlayerData turns it into tools on load)")
	check(string.find(R.Describe(UpgradeConfig.Get("Tool10")), "damage per tap", 1, true) ~= nil, "a tool's line says its damage per tap")

	-- Buildings ----------------------------------------------------------------------------------------
	local posts = save({ Buildings = { IcePickPost = 10 } })
	check(near(R.BuildingDps(posts, "IcePickPost"), 1), "10 Ice Pick Posts deal 1 damage a second")
	local upgraded = save({ Buildings = { IcePickPost = 10 }, Upgrades = { "IcePickPostUpgrade1", "IcePickPostUpgrade2" } })
	check(near(R.BuildingDps(upgraded, "IcePickPost"), 4), "two building upgrades double it twice")
	check(R.DetailLevel(upgraded, "IcePickPost") == 4, "detail level: 2 count milestones + 2 upgrades")
	local master = save({ Buildings = { HeatLamp = 100 }, Upgrades = { "HeatLampUpgrade1", "HeatLampUpgrade2", "HeatLampUpgrade3", "HeatLampUpgrade4", "HeatLampUpgrade5" } })
	check(R.IsMasterwork(master, "HeatLamp") and R.DetailLevel(master, "HeatLamp") == 10, "100 owned and 5 upgrades is a Masterwork")
	check(near(R.BuildingDps(master, "HeatLamp"), 100 * 1 * 32 * 1.1), "a Masterwork deals +10%")
	check(near(R.TotalBuildingDps(save({ Buildings = { IcePickPost = 10, HeatLamp = 2 } })), 3), "total building damage adds every building")

	-- Frost Touch: taps add a share of building damage
	local touch = save({ Buildings = { WreckingCrane = 1 }, Upgrades = { "FrostTouch1" } })
	check(near(R.TapDamage(touch), 1 + 0.01 * 280), "Frost Touch I: taps add 1% of building damage/s")

	-- Buying: the 1.15 curve, x10, Max
	local count, cost = R.BuildingPurchase(save({ Crystals = 0 }), "IcePickPost", 1)
	check(count == 1 and near(cost, 15), "the first Ice Pick Post costs 15")
	count, cost = R.BuildingPurchase(save({ Buildings = { IcePickPost = 3 } }), "IcePickPost", 10)
	check(count == 10 and near(cost, 15 * 1.15 ^ 3 * (1.15 ^ 10 - 1) / 0.15), "x10 costs the doc's sum")
	local rich = save({ Crystals = 1000 })
	count, cost = R.BuildingPurchase(rich, "IcePickPost", "Max")
	check(cost <= 1000 and BuildingConfig.CostOfNext(BuildingConfig.Get("IcePickPost"), 0, count + 1) > 1000, "Max buys as many as the crystals pay for")
	count = R.BuildingPurchase(save({ Crystals = 3 }), "IcePickPost", "Max")
	check(count == 1, "Max shows at least one copy's price")

	-- Upgrade unlock rules
	check(not R.UpgradeUnlocked(save(), "Tool3"), "tool tiers go in order")
	check(R.UpgradeUnlocked(save(), "Tool2"), "the Stone Hammer is open from the start")
	local deepTools = {}
	for tier = 2, 13 do
		table.insert(deepTools, "Tool" .. tier)
	end
	local gate = UpgradeConfig.Get("Tool14").UnlockLevel
	check(type(gate) == "number" and not R.UpgradeUnlocked(save({ Upgrades = deepTools, BlockLevel = gate - 1 }), "Tool14"), "the deep tools wait for their block level")
	local ok, reason = R.UpgradeUnlocked(save({ Upgrades = deepTools, BlockLevel = gate - 1 }), "Tool14")
	check(not ok and reason == `Reach level {gate}`, "...and say which level")
	check(R.UpgradeUnlocked(save({ Upgrades = deepTools, BlockLevel = gate }), "Tool14"), "...and open there")
	check(not R.UpgradeUnlocked(save(), "IcePickPostUpgrade1"), "a building upgrade needs a copy")
	check(R.UpgradeUnlocked(save({ Buildings = { IcePickPost = 1 } }), "IcePickPostUpgrade1"), "...one copy opens the 1st")
	check(not R.UpgradeUnlocked(save({ Buildings = { IcePickPost = 10 } }), "IcePickPostUpgrade2"), "the 2nd needs the 1st first")
	check(R.UpgradeUnlocked(save({ Buildings = { IcePickPost = 10 }, Upgrades = { "IcePickPostUpgrade1" } }), "IcePickPostUpgrade2"), "...and 10 copies")
	check(not R.UpgradeUnlocked(save(), "FrostTouch1") and R.UpgradeUnlocked(save({ Buildings = { WreckingCrane = 1 } }), "FrostTouch1"), "Frost Touch I needs a Wrecking Crane")
	check(not R.UpgradeUnlocked(save(), "CrystalYield2"), "ice upgrade tiers go in order")
	check(not R.UpgradeUnlocked(save({ Upgrades = { "Tool2" } }), "Tool2"), "an owned upgrade can't be bought again")
	local list = R.UpgradeList(save({ Buildings = { IcePickPost = 1 } }))
	for i = 2, #list do
		check(list[i - 1].Upgrade.Cost <= list[i].Upgrade.Cost, "the upgrade list is sorted by price")
	end

	-- Multipliers: pets and the Book boost breaking (damage); Frost Cores and Crystal Yield boost crystals per damage
	check(near(R.CrystalMultiplier(save()), 1) and near(R.DamageMultiplier(save()), 1), "a new player's multipliers are 1")
	check(near(R.CrystalMultiplier(save({ FrostCores = 4 })), 1.2), "each Frost Core adds 5% crystals")
	check(near(R.DamageMultiplier(save({ FrostCores = 4 })), 1), "...not damage")
	check(near(R.CrystalMultiplier(save({ Upgrades = { "CrystalYield1", "CrystalYield2" } })), 1.2), "Crystal Yield: +10% per tier")
	local pets = save({ Pets = { { Uid = "a", CreatureId = "SnowBunny", Golden = false }, { Uid = "b", CreatureId = "PolarBearCub", Golden = true } }, Equipped = { "a", "b" } })
	local common, rare = modules.CreatureConfig.GetRarity("Common").Bonus, modules.CreatureConfig.GetRarity("Rare").Bonus
	check(near(R.PetBonus(pets), common + rare * 2), "equipped pets add their bonuses (Golden doubles)")
	check(near(R.DamageMultiplier(pets, 2), (1 + common + rare * 2) * 2), "...they multiply damage, and the server's damage extras (Comet Power) on top")
	check(near(R.CrystalMultiplier(pets), 1), "...and not crystals per damage (more damage drops more crystals)")
	check(near(R.CrystalMultiplier(pets, 2), 2), "the server's crystal extras multiply crystals")
	-- the big number on each upgrade card (picture-first)
	check(R.Badge(UpgradeConfig.Get("Tool5")) == "30/tap", "a tool's card says its damage per tap")
	check(R.Badge(UpgradeConfig.Get("IcePickPostUpgrade1")) == "x2", "a building upgrade says x2")
	check(R.Badge(UpgradeConfig.Get("CrystalYield1")) == "+10%" and R.Badge(UpgradeConfig.Get("FastSled1")) == "-1 s"
		and R.Badge(UpgradeConfig.Get("BiggerBurst1")) == "45 s" and R.Badge(UpgradeConfig.Get("FrostTouch1")) == "+1%",
		"the ice upgrades and Frost Touch say their number")
	for _, upgrade in UpgradeConfig.Upgrades do
		check(R.Badge(upgrade) ~= "", "every upgrade has a big number: " .. upgrade.Id)
	end
	local book = save({ BookSeen = { SnowBunny = 1, PenguinChick = 2, FrostMouse = 1, PuffinPal = 1 } })
	check(near(R.BookBonus(book), 0.03), "a full Common page gives +3%")
	check(near(R.DamageMultiplier(book), 1.03) and near(R.CrystalMultiplier(book), 1), "...breaking, not crystals")
	check(R.BurstSeconds(save()) == 30 and R.BurstSeconds(save({ Upgrades = { "BiggerBurst1" } })) == 45, "Bigger Burst: 30 -> 45 s")
	check(R.SledSeconds(save()) == LayerConfig.Block.ArriveSeconds and R.SledSeconds(save({ Upgrades = { "FastSled1", "FastSled2" } })) == LayerConfig.Block.ArriveSeconds - 2, "Fast Sled: 1 s sooner per tier")

	-- The head start (RebirthConfig.HeadStart): after a rebirth, the blocks below the level the last rebirth needed
	local RebirthConfig = modules.RebirthConfig
	local HEAD = RebirthConfig.HeadStart
	check(RebirthConfig.HeadStartTo(0) == 1 and RebirthConfig.HeadStartShare(0) == 1, "no head start before the first rebirth")
	for rebirths = 1, 30 do
		check(RebirthConfig.HeadStartTo(rebirths) == RebirthConfig.RequiredLevelFor(rebirths - 1), `run {rebirths + 1}'s head start runs to the level rebirth {rebirths} needed`)
		local share = RebirthConfig.HeadStartShare(rebirths)
		check(share > 0 and share < 1 and share <= RebirthConfig.HeadStartShare(math.max(1, rebirths - 1)), `rank {rebirths}: a share of the HP, never more than the rank before's`)
	end
	check(RebirthConfig.HeadStartShare(#HEAD.HpShare + 20) == HEAD.HpShare[#HEAD.HpShare], "past the list, its last share")
	local first = RebirthConfig.RequiredLevelFor(0)
	local reborn = save({ Rebirths = 1, BlockLevel = first - 1 })
	local share1 = RebirthConfig.HeadStartShare(1)
	check(R.HeadStartTo(reborn) == first and R.InHeadStart(reborn) and not R.InHeadStart(reborn, first), "run 2: every level below the first rebirth's is the head start's")
	check(near(R.BlockHp(reborn), LayerConfig.BlockHp(first - 1) * share1) and near(R.BlockHp(reborn, first), LayerConfig.BlockHp(first)), "a head start's block has its share of the HP; new ground has all of it")
	check(R.BlockHp(save({ BlockLevel = 5 })) == LayerConfig.BlockHp(5) and not R.InHeadStart(save({ BlockLevel = 5 })), "a first run has no head start")
	-- a head start's block pays as much as a full one: the damage it takes (up to its HP) over the share
	local hp = R.BlockHp(reborn)
	check(near(R.CrystalDamage(reborn, hp / 4, hp), hp / 4 / share1), "a hit pays its damage over the share")
	check(near(R.CrystalDamage(reborn, hp * 10, hp), hp / share1) and near(hp / share1, LayerConfig.BlockHp(first - 1)), "...never more than the HP left: the whole block pays a full block's worth")
	check(R.CrystalDamage(save({ BlockLevel = 5 }), 123, 50) == 123, "a normal block pays every point of damage, as before")
	check(R.CrystalDamage(save({ Rebirths = 1, BlockLevel = first }), 123, 50) == 123, "...and so does new ground")
	check(R.SledSeconds(reborn) == math.min(LayerConfig.Block.ArriveSeconds, HEAD.SledSeconds) and R.SledSeconds(save({ Rebirths = 1, BlockLevel = first })) == LayerConfig.Block.ArriveSeconds,
		"a head start's next block slides in within its SledSeconds; new ground's at the normal pace")
	for _, upgrade in UpgradeConfig.Upgrades do
		check(R.Describe(upgrade) ~= "", `{upgrade.Id} has a description`)
	end

	-- Block rules --------------------------------------------------------------------------------------
	local layer1 = LayerConfig.Get(1)
	check(B.RollRarity(layer1, 0) == "Common" and B.RollRarity(layer1, 74.9) == "Common" and B.RollRarity(layer1, 75) == "Uncommon", "Fresh Snow: 75% Common, then Uncommon")
	local layer5 = LayerConfig.Get(5)
	check(B.RollRarity(layer5, 99.9965) == "Mythic" and B.RollRarity(layer5, 99.995) == "Legendary", "Primordial Ice's last 0.004% is Mythic, the 0.05% before it Legendary")
	check(B.RollRarity(layer5, 99.993, 4) == "Mythic" and B.RollRarity(layer5, 99.991, 4) ~= "Mythic", "x4 luck doubles the rarity chances (sqrt): Mythic 0.008%")
	local counts = {}
	for i = 0, 999 do
		local creature = B.RollCreature(1, i / 10, (i % 7) / 7)
		counts[creature.Rarity] = (counts[creature.Rarity] or 0) + 1
		check(creature.FirstLayer <= 1, "a Fresh Snow block only holds Fresh Snow creatures")
	end
	check(counts.Common == 750 and counts.Uncommon == 250, "1000 even rolls in Fresh Snow: 750 Common, 250 Uncommon")
	check(B.RollCreature(2, 96, 0).Rarity == "Rare" and B.RollCreature(2, 95, 0).Rarity == "Uncommon", "Blue Ice can hold a Rare (its last 4.8%)")
	-- The first run's guaranteed Rare (CreatureConfig.FirstRunGuarantee)
	local guarantee = modules.CreatureConfig.FirstRunGuarantee
	check(guarantee.Rarity == "Rare" and guarantee.ByRescue == 12, "first run: a Rare by the 12th rescue")
	local commonsOnly = { SnowBunny = 6, SealPup = 4 }
	check(B.NeedsFirstRunGuarantee(0, 10, commonsOnly, guarantee) == nil, "rescue 11: no guarantee yet")
	check(B.NeedsFirstRunGuarantee(0, 11, commonsOnly, guarantee) == "Rare", "rescue 12 with no Rare yet: the block must be at least Rare")
	check(B.NeedsFirstRunGuarantee(0, 20, commonsOnly, guarantee) == "Rare", "...and every block after it until one is rescued")
	check(B.NeedsFirstRunGuarantee(0, 11, { SnowBunny = 6, GlacierOtter = 1 }, guarantee) == nil
		and B.NeedsFirstRunGuarantee(0, 11, { MiniYeti = 1 }, guarantee) == nil, "not once a Rare or better is in the book")
	check(B.NeedsFirstRunGuarantee(0, 11, { GlacierOtter = 0, Nonsense = 3 }, guarantee) == "Rare", "a 0 count or an unknown id doesn't count")
	check(B.NeedsFirstRunGuarantee(1, 11, commonsOnly, guarantee) == nil, "never after a rebirth")
	local raisedOk = true
	for i = 0, 99 do
		local creature = B.RollCreature(2, i, (i % 5) / 5, false, "Rare")
		raisedOk = raisedOk and creature.Rarity == "Rare" and creature.FirstLayer <= 2
	end
	check(raisedOk, "in Blue Ice, every roll raised to Rare is a Blue Ice Rare")
	check(B.RollCreature(3, 99.9, 0, false, "Rare").Rarity == "Epic", "a roll already better than Rare stays better")
	check(B.RollCreature(1, 0, 0, false, "Rare").Rarity == "Uncommon", "in Fresh Snow (no Rares) it falls back, and the guarantee waits for the next block")
	check(B.Height(1) == 14 and B.Height(50) == 20 and B.Height(80) == 20, "the block is 14 studs at level 1, 20 by level 50")
	check(B.CrackStage(100, 100) == 0 and B.CrackStage(80, 100) == 1 and B.CrackStage(19, 100) == 4, "crack stages at 20/40/60/80%")

	-- The tap cap (TapService) against a fake clock ---------------------------------------------------
	local clock = 0
	local warnings = {}
	local landed = 0 -- taps that reached the block
	local lastExtra, onRescue -- the last batch's streak extra (IceBlockService.Damage's iceExtra); the rescue hook
	local heartbeat -- the server's per-frame sampler (TapService.Start connects it)
	local playersHere = {}
	local counted = {} -- Analytics.Count's events: [key] = how many
	local fakeServer = {
		Analytics = { Count = function(_, key, _, amount)
			counted[key] = (counted[key] or 0) + (amount or 1)
		end },
		Economy = { RecordTaps = function(_, count)
			landed += count
		end },
		IceBlockService = { Damage = function(_, _, amount, _, iceExtra)
			lastExtra = iceExtra
			-- (as the real one: the streak's extra hits the ice harder, capped; the damage multiplier is left out here)
			if type(iceExtra) == "number" and iceExtra > 1 then
				amount *= math.min(iceExtra, modules.SwingRules.StreakCap(modules.SwingConfig.Streak))
			end
			return amount
		end, OnRescue = function(callback)
			onRescue = callback
		end },
		PlayerData = { Edit = function()
			return save()
		end },
		PlotService = { InOwnPlot = function()
			return true
		end },
	}
	local delays = {} -- the fake task.delay's queue: { at, callback }
	local function runDelays(untilTime) -- (runs every delayed callback due by then, in time order)
		while true do
			table.sort(delays, function(a, b)
				return a.at < b.at
			end)
			local first = delays[1]
			if not first or first.at > untilTime then
				return
			end
			table.remove(delays, 1)
			clock = math.max(clock, first.at)
			first.callback()
		end
	end
	local fakeTask = setmetatable({ delay = function(seconds, callback)
		table.insert(delays, { at = clock + seconds, callback = callback })
	end }, { __index = task })
	local chunk = assert(loadstring(sources.TapService, "TapService"))
	setfenv(chunk, setmetatable({
		task = fakeTask,
		game = { GetService = function(_, name)
			if name == "ReplicatedStorage" then
				return modules
			end
			return {
				PlayerRemoving = { Connect = function() end },
				Heartbeat = { Connect = function(_, callback)
					heartbeat = callback
				end },
				GetPlayers = function()
					return playersHere
				end,
				IsStudio = function()
					return false
				end,
			}
		end },
		script = { Parent = fakeServer },
		require = function(module)
			return module
		end,
		os = { clock = function()
			return clock
		end },
		warn = function(message)
			table.insert(warnings, message)
		end,
	}, { __index = getfenv(1) }))
	local TapService = chunk()
	local tapper = { Name = "Tapper", UserId = 5 }
	check(modules.GameConfig.Taps.MaxPerSecond == 10, "the server takes at most 10 taps a second")
	check(TapService.Allow(tapper, 5) == 5, "a normal batch is allowed")
	check(TapService.Allow(tapper, 100) == 5, "a huge batch is cut to what's left of a second's taps")
	check(#warnings == 0, "...quietly: nobody is logged for tapping fast")
	clock = 0.5
	check(TapService.Allow(tapper, 10) == 5, "after 0.5 s, 5 more taps (10 a second)")
	local total = 0
	for step = 1, 40 do
		clock = 0.5 + step * 0.25
		total += TapService.Allow(tapper, 50)
	end
	check(total <= 10 * 10 + 1, "an autoclicker never beats 10 taps a second")
	check(#warnings == 0, "...and still nothing logged")

	-- A batch's sequence number (TapBatch's second argument): the block's HP is published first, then TapSeq answers it
	-- (the client's predicted HP of those taps ends there), whatever became of the taps
	local onBatch
	local order = {}
	modules.WaitForChild = function(_, name)
		assert(name == "TapBatch", name)
		return { OnServerEvent = { Connect = function(_, callback)
			onBatch = callback
		end } }
	end
	fakeServer.IceBlockService.Publish = function()
		table.insert(order, "Publish")
	end
	local inPlot, distance = true, 3
	fakeServer.PlotService.InOwnPlot = function()
		return inPlot
	end
	fakeServer.PlotService.BlockDistance = function()
		return distance
	end
	TapService.Start()
	modules.WaitForChild = nil
	check(type(heartbeat) == "function", "the server samples where players stand every frame")
	local attributes = {}
	local seqPlayer = { Name = "Seq", UserId = 6, SetAttribute = function(_, key, value)
		attributes[key] = value
		table.insert(order, key)
	end }
	playersHere = { seqPlayer }
	local function step(seconds) -- (the clock moves on, the sampler runs)
		clock += seconds
		heartbeat()
	end
	clock = 100
	onBatch(seqPlayer, 3, 1)
	check(attributes.TapSeq == 1 and order[#order] == "TapSeq" and order[#order - 1] == "TapHits" and order[#order - 2] == "Publish",
		"a batch is answered with its TapSeq, after the HP and its hits' damage (TapHits) are published")
	local hitSeq, hitDamages = modules.SwingRules.DecodeHits(attributes.TapHits)
	local tapDamage = modules.EconomyRules.TapDamage(save())
	check(hitSeq == 1 and #hitDamages == 3 and math.abs(hitDamages[1] - tapDamage) < 1e-9 * tapDamage,
		"TapHits: the batch's seq and each hit's damage to the ice (no streak yet: one tap's damage each)")
	check(table.find(order, "Streak") ~= nil and table.find(order, "Streak") < #order, "...and the streak's count before it (the client reads both with the answer)")
	check(landed == 3, "...and its taps land")
	onBatch(seqPlayer, 2)
	check(attributes.TapSeq == 1 and landed == 5, "a batch without a sequence number is counted, unanswered (an old client)")
	for _, bad in { 0, -1, 2.5, 0 / 0, math.huge, "7", 2 ^ 40 } do
		onBatch(seqPlayer, 1, bad)
		check(attributes.TapSeq == 1, "a sequence number that isn't a whole number from 1 is ignored (" .. tostring(bad) .. ")")
	end
	onBatch(seqPlayer, 0, 3)
	check(attributes.TapSeq == 1, "a batch that isn't a tap count isn't answered")

	-- Range (GameConfig.Taps.MaxDistance, from PlotService.BlockDistance): lag-proof, never a tap from far away
	local TAPS = modules.GameConfig.Taps
	check(TAPS.MaxDistance == 9 and TAPS.RangeGrace == 1 and TAPS.RangeWait == 0.3, "taps count within 9 studs, with a 1 s grace and a 0.3 s wait")
	step(0.2)
	distance = 12 -- walked off after the contact: the batch arrives with the player out of range
	landed = 0
	onBatch(seqPlayer, 2, 2)
	check(attributes.TapSeq == 2 and landed == 2, "a batch from a player in range within the last second counts (lag: they walked off since)")
	step(1.5) -- (out of range for more than the grace)
	landed = 0
	onBatch(seqPlayer, 2, 3)
	check(attributes.TapSeq == 2 and landed == 0, "a batch from a player not seen in range waits (their position may be on its way)")
	step(0.15)
	check(attributes.TapSeq == 2 and landed == 0, "...still waiting")
	distance = 5.6 -- the dash's end reaches the server
	step(0.12)
	check(attributes.TapSeq == 3 and landed == 2, "...and lands once they're seen in range")
	distance = 30
	step(1.5)
	landed = 0
	onBatch(seqPlayer, 1, 4)
	onBatch(seqPlayer, 1, 5)
	step(0.15)
	check(attributes.TapSeq == 3 and landed == 0, "far from the block: the batches wait...")
	step(0.2)
	check(attributes.TapSeq == 5 and landed == 0, "...and are dropped after RangeWait, still answered in order")
	step(1.5)
	onBatch(seqPlayer, 1, 6)
	onBatch(seqPlayer, 2, 7)
	distance = 4
	step(0.15)
	check(attributes.TapSeq == 7 and landed == 3, "waiting batches land in order once in range")
	inPlot = false
	distance = 4
	step(1.5)
	landed = 0
	onBatch(seqPlayer, 2, 8)
	step(0.4)
	check(attributes.TapSeq == 8 and landed == 0, "taps from outside the plot aren't counted, but the batch is still answered")
	inPlot = true

	-- The Rhythm Streak on the server (SWING_SPEC section 14): the batch's claim, bounded by what it counted
	local STREAK = modules.SwingConfig.Streak
	local SwingRules = modules.SwingRules
	check(type(onRescue) == "function", "a rescue resets the server's streak (IceBlockService.OnRescue)")
	onRescue(seqPlayer)
	check(attributes.Streak == 0 and attributes.StreakStep == 0, "...to 0, published")
	step(2)
	local sentSeq, strikes, extras = 8, 0, {}
	local perHitWorst, perHitCount, bonusHits = 0, 0, 0
	local cycle = STREAK.HitsPerStep * STREAK.Steps
	table.clear(counted)
	for batch = 1, 14 do -- 10 taps a second, in 0.25 s batches of 2-3 (the client's count rides along), past a Crescendo
		local count = if batch % 2 == 0 then 2 else 3
		strikes += count
		sentSeq += 1
		onBatch(seqPlayer, count, sentSeq, strikes)
		table.insert(extras, lastExtra)
		-- the damage numbers: each hit's damage as the server applied it, equal to what the client shows for that strike
		local seqHit, damages = SwingRules.DecodeHits(attributes.TapHits)
		check(seqHit == sentSeq and #damages == count, "every batch's TapHits: one damage per hit taken")
		for i, damage in damages do
			local strike = strikes - count + i
			local shown = SwingRules.HitDamage(modules.EconomyRules.TapDamage(save()), SwingRules.StreakStrikeMultiplier(strike, STREAK), STREAK)
			perHitWorst = math.max(perHitWorst, math.abs(damage - shown) / shown)
			perHitCount += 1
			if damage > shown / SwingRules.StreakStrikeMultiplier(strike, STREAK) * 1.0001 then
				bonusHits += 1
			end
			if strike % cycle == 0 then
				check(math.abs(damage / modules.EconomyRules.TapDamage(save()) - STREAK.Crescendo) < 1e-9, "the Crescendo's hit: x3 damage to the ice")
			end
		end
		step(0.25)
	end
	check(strikes >= cycle and perHitWorst < 1e-12, `every hit's damage is the number the client shows ({perHitCount} hits, the notes' bonus and the Crescendo included)`)
	check(bonusHits > 0, "...hits above do were worth more than a plain tap")
	check(counted.Crescendo == strikes // cycle and strikes // cycle == 1, "analytics counts each Crescendo once (Analytics.Count)")
	check(attributes.Streak == strikes and attributes.StreakStep == SwingRules.StreakStep(strikes, STREAK), "the server's count follows the client's strikes")
	local last = 0
	for i = 1, 2 do -- (the 14th batch: 2 taps)
		last += SwingRules.StreakStrikeMultiplier(strikes - 2 + i, STREAK)
	end
	check(math.abs(extras[#extras] - last / 2) < 1e-9, "the last batch's extra: its taps' multipliers, averaged")
	check(extras[1] == 1, "the first strikes get no bonus (the first note, do)")
	sentSeq += 1
	onBatch(seqPlayer, 2, sentSeq, 9999)
	check(attributes.Streak == strikes + 2, "a claim above what the server counted is held to its count plus the batch")
	strikes = strikes + 2
	step(0.25)
	sentSeq += 1
	onBatch(seqPlayer, 3, sentSeq, 1)
	check(attributes.Streak == 1, "a lower claim (the client saw a break inside the batch) is taken")
	check(math.abs(lastExtra * 3 - (SwingRules.StreakStrikeMultiplier(strikes + 1, STREAK)
		+ SwingRules.StreakStrikeMultiplier(strikes + 2, STREAK) + 1)) < 1e-9,
		"...its first taps finishing the old streak, its last starting the new one")
	step(STREAK.BreakGap + modules.GameConfig.Taps.BatchSeconds + STREAK.ServerLag + 0.1)
	sentSeq += 1
	onBatch(seqPlayer, 2, sentSeq, 50)
	check(attributes.Streak == 2, "a long gap with no batch: the server starts again from 0 (a claim past it is held)")
	sentSeq += 1
	onBatch(seqPlayer, 2, sentSeq, "lots")
	check(attributes.Streak == 0 and lastExtra == 1, "a claim that isn't a number: no streak, no bonus")
	check(attributes.TapSeq == sentSeq, "...and every batch still answered")

	-- Auto Pick's swings (SWING_SPEC section 11): each shown first (GameEvent "AutoSwing"), landing AutoPickLead later, then
	-- AutoSeq; from the same 10-a-second bucket as the player's own taps
	local fired = {}
	modules.FindFirstChild = function(_, name)
		if name == "GameEvent" then
			return { FireClient = function(_, who, kind, payload)
				table.insert(fired, { who = who, kind = kind, id = payload and payload.Id, at = clock })
			end }
		end
		return nil
	end
	local autoAttributes = {}
	local autoPlayer = { Name = "Auto", UserId = 7, Parent = "Players", SetAttribute = function(_, key, value)
		autoAttributes[key] = value
		autoAttributes[key .. "At"] = clock
	end }
	landed = 0
	clock += 10
	local start = clock
	TapService.AutoSwings(autoPlayer, 2, 0.5)
	runDelays(start + 0.05)
	check(#fired == 1 and fired[1].kind == "AutoSwing" and fired[1].id == 1 and fired[1].who == autoPlayer, "the first auto tap is shown at once (id 1)")
	check(landed == 0 and autoAttributes.AutoSeq == nil, "...and hasn't landed yet")
	runDelays(start + TAPS.AutoPickLead + 0.01)
	check(landed == 1 and autoAttributes.AutoSeq == 1, "it lands AutoPickLead later, then AutoSeq = 1")
	local autoId, autoDamages = SwingRules.DecodeHits(autoAttributes.AutoHit)
	check(autoId == 1 and #autoDamages == 1 and math.abs(autoDamages[1] - modules.EconomyRules.TapDamage(save())) < 1e-9 * autoDamages[1]
		and autoAttributes.AutoHitAt <= autoAttributes.AutoSeqAt, "...its damage published first (AutoHit \"id d\": the auto number's figure, no streak)")
	check(math.abs(autoAttributes.AutoSeqAt - start - TAPS.AutoPickLead) < 1e-9, "...AutoPickLead after it was shown")
	runDelays(start + 2)
	check(#fired == 2 and fired[2].id == 2 and math.abs(fired[2].at - start - 0.5) < 1e-9, "the second shown 0.5 s later (id 2)")
	check(landed == 2 and autoAttributes.AutoSeq == 2, "...and landed")
	TapService.Allow(autoPlayer, 1000) -- (the player's own taps used the whole bucket)
	TapService.AutoSwings(autoPlayer, 1, 0.5)
	runDelays(clock)
	check(#fired == 2 and landed == 2, "an empty bucket: no auto tap, nothing shown")
	TapService.AutoSwings(autoPlayer, 1, 0.5)
	autoPlayer.Parent = nil
	runDelays(clock + 1)
	check(#fired == 2, "a player who left gets none")
	modules.FindFirstChild = nil

	-- Steady income (Economy.SteadyIncome: crystal bundles and the daily chest): the HUD's rate with the
	-- permanent bonuses but no rushes, taps at least MonetizationConfig.BundleTapsPerSecond --------------------
	modules.MonetizationConfig = { BundleTapsPerSecond = 4 }
	modules.OfflineEarningsRules = {}
	local economyServer = { OfflineEarnings = {}, PlayerData = {} }
	local econClock = 100
	local econChunk = assert(loadstring(sources.Economy, "Economy"))
	setfenv(econChunk, setmetatable({
		game = { GetService = function(_, name)
			if name == "ReplicatedStorage" then
				return modules
			end
			return {}
		end },
		script = { Parent = economyServer },
		require = function(module)
			return module
		end,
		os = { clock = function()
			return econClock
		end },
	}, { __index = getfenv(1) }))
	local Economy = econChunk()
	local earner = { Name = "Earner", UserId = 6 }
	local save = { Buildings = { IcePickPost = 10 }, Upgrades = {}, Pets = {}, Equipped = {}, BookSeen = {}, BookGolden = {}, FrostCores = 4 }
	save.Pets = { { Uid = "p", CreatureId = "PolarBearCub", Golden = false } }
	save.Equipped = { "p" }
	Economy.AddExtra(function()
		return 2 -- a pass
	end)
	Economy.AddExtra(function()
		return 3 -- the Server Frost Rush
	end, true)
	Economy.AddDamageExtra(function()
		return 2 -- Comet Power
	end, true, "IceComet")
	local R2 = modules.EconomyRules
	local permanent = R2.CrystalMultiplier(save, 2) * R2.DamageMultiplier(save)
	check(near(Economy.CrystalMultiplier(earner, save), R2.CrystalMultiplier(save, 6)), "the crystal multiplier counts the rush")
	check(near(Economy.DamageMultiplier(earner, save), R2.DamageMultiplier(save, 2)), "the damage multiplier counts Comet Power and the pets")
	check(near(Economy.PermanentCrystalMultiplier(earner, save) * Economy.PermanentDamageMultiplier(earner, save), permanent),
		"...the permanent ones count neither rush")
	local idle = (modules.EconomyRules.TotalBuildingDps(save) + 4 * modules.EconomyRules.TapDamage(save)) * permanent
	check(near(Economy.SteadyIncome(earner, save), idle), "not tapping (the shop is open): taps count at 4 a second, no rush")
	Economy.RecordTaps(earner, 10 * modules.GameConfig.Taps.RateWindowSeconds)
	local tapping = (modules.EconomyRules.TotalBuildingDps(save) + 10 * modules.EconomyRules.TapDamage(save)) * permanent
	check(near(Economy.SteadyIncome(earner, save), tapping), "tapping 10 a second: the HUD's tap rate counts")
	check(Economy.SteadyIncome(earner, save) < Economy.CrystalsPerSecond(earner, save), "...still below the HUD's rate while a rush runs")

	-- One tap's crystals (TapValue, still published; the hits show their damage now): what one tap pays, rushes and passes included
	check(near(Economy.TapValue(earner, save), modules.EconomyRules.TapDamage(save) * Economy.DamageMultiplier(earner, save) * Economy.CrystalMultiplier(earner, save)),
		"TapValue is one tap's damage times both multipliers (what IceBlockService.Damage pays per tap)")
	check(Economy.TapValue(earner, save) > modules.EconomyRules.TapDamage(save) * permanent, "...and counts the rush running")

	return passed
end
