-- FinalBlow spec: the final blow is the player's own (IceBlockService.Damage; docs/GAME_DESIGN.md, "The rescue").
-- Buildings never rescue: a building hit that would reach 0 HP holds the block on its last sliver (crystals still paid)
-- until the player's own hit (a tap or Auto Pick) rescues it; a full inventory's hold still wins; Shatter Now still
-- rescues at once. Run: python tools/run_specs.py FinalBlow
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end

	-- the shared modules, for real
	local modules = {}
	local gameEvents = {}
	modules.WaitForChild = function(_, name)
		assert(name == "GameEvent", name)
		return { FireClient = function(_, _, kind, payload)
			table.insert(gameEvents, { kind = kind, payload = payload })
		end }
	end
	modules.FindFirstChild = function()
		return nil
	end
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
	for _, name in { "BuildingConfig", "CreatureConfig", "LayerConfig", "RebirthConfig", "UpgradeConfig", "MonetizationConfig", "NumberFormat",
		"LuckConfig", "LuckRules", "BlockRules", "EventConfig", "EventRules", "RevealRules", "VariantConfig", "VariantRules", "TitleConfig", "TitleRules", "EconomyRules", "MapConfig", "RouletteConfig", "RouletteRules", "SwingConfig", "SwingRules" } do
		loadPure(name)
	end
	local LayerConfig = modules.LayerConfig
	-- (these checks are about blocks at full strength: the head start a rebirth gives is off until its own checks at the end)
	local headStartTo = modules.RebirthConfig.HeadStartTo
	modules.RebirthConfig.HeadStartTo = function()
		return 1
	end

	-- the server's neighbours, faked
	local crystals, rescued, room = {}, 0, true
	local tick, loaded
	local save
	local blockAttrs = {}
	local plot = { Block = {
		SetAttribute = function(_, key, value)
			blockAttrs[key] = value
		end,
		GetAttribute = function(_, key)
			return blockAttrs[key]
		end,
	} }
	local finishers = {} -- Analytics.Count's events
	local server = {
		Announcements = { Broadcast = function() end },
		Analytics = { Custom = function() end, Count = function(_, key, field)
			table.insert(finishers, `{key} {field}`)
		end },
		Economy = {
			DamageMultiplier = function()
				return 1
			end,
			CrystalMultiplier = function()
				return 1
			end,
			CrystalsPerSecond = function()
				return 0
			end,
			Grant = function(_, _, amount, source)
				crystals[source] = (crystals[source] or 0) + amount
			end,
			OnTick = function(callback)
				tick = callback
			end,
		},
		EventService = { IsOn = function()
			return false
		end, OnChanged = function() end },
		PetService = {
			HasRoom = function()
				return room
			end,
			Rescue = function()
				rescued += 1
				return { Uid = "pet" .. rescued }
			end,
		},
		PlayerData = {
			OnLoaded = function(callback)
				loaded = callback
			end,
			Edit = function()
				return save
			end,
			Get = function()
				return save
			end,
			IsReady = function()
				return true
			end,
			MarkImportant = function() end,
			Publish = function() end,
		},
		PlotService = {
			PlotOf = function()
				return plot
			end,
			IndexOf = function()
				return 1
			end,
			Assign = function() end,
		},
	}
	local services = {
		ReplicatedStorage = modules,
		Players = { GetPlayers = function()
			return {}
		end, PlayerRemoving = { Connect = function() end } },
		PhysicsService = {
			IsCollisionGroupRegistered = function()
				return true
			end,
			CollisionGroupSetCollidable = function() end,
		},
		ServerStorage = { FindFirstChild = function()
			return nil
		end },
		TextService = {},
		Workspace = { GetServerTimeNow = function()
			return 0
		end },
	}
	local chunk = assert(loadstring(sources.IceBlockService, "IceBlockService"))
	setfenv(chunk, setmetatable({
		game = { GetService = function(_, name)
			return assert(services[name], name)
		end },
		script = { Parent = server },
		require = function(module)
			return module
		end,
		task = { spawn = function() end, delay = function() end },
	}, { __index = getfenv(1) }))
	local IceBlockService = chunk()
	IceBlockService.Start()
	local player = { Name = "Tester", DisplayName = "Tester", UserId = 7, SetAttribute = function() end }
	save = {
		Crystals = 0, BlockLevel = 5, MaxLayerOpened = LayerConfig.FloorLayer, Rebirths = 1, CreaturesRescued = 10, BookSeen = { SnowBunny = 1 },
		BookGolden = {}, Pets = {}, Equipped = {}, Buildings = {}, Upgrades = {}, MythicBlocks = 0, VariantsSeen = {}, CurrentBlock = nil,
	}
	loaded(player, save)
	local function newBlock()
		IceBlockService.ForceNextVariant(player, "Normal")
		IceBlockService.Reroll(player)
		return save.CurrentBlock
	end
	local function publish()
		tick(player, save, 0) -- (no buildings: no damage, just the plot's attributes)
	end

	-- Buildings never rescue: they hold the block on its last sliver, crystals still paid for every point
	local block = newBlock()
	local hp = block.HpLeft
	check(hp > 1, "a fresh block has more than its last sliver")
	IceBlockService.Damage(player, save, hp * 3, "Buildings")
	publish()
	check(rescued == 0 and save.CurrentBlock == block, "a building hit past 0 HP doesn't rescue")
	check(block.HpLeft > 0 and block.HpLeft <= 1, "the block waits on its last sliver")
	check(math.abs((crystals.Buildings or 0) - hp * 3) < 1e-6, "crystals are paid for every point of the building's damage")
	check(blockAttrs.AwaitTap == true, "the plot says the block waits for the player's tap (AwaitTap)")
	IceBlockService.Damage(player, save, 1e6, "Buildings")
	check(rescued == 0 and block.HpLeft > 0, "more building hits still don't rescue")
	check(crystals.Buildings > hp * 3 + 1e5, "...and still pay their crystals")

	-- A tap rescues it (even a tiny one: the block was waiting for it)
	check(#finishers == 0, "buildings' hits count no finisher (analytics)")
	IceBlockService.Damage(player, save, 0.01, "Taps")
	check(rescued == 1 and save.CurrentBlock == nil, "the player's tap deals the final blow")
	check(#finishers == 1 and finishers[1] == "Finisher Taps", "...counted once as a Finisher (analytics, field Taps)")
	check(save.BlockLevel == 6, "the level goes up")
	publish()
	check(blockAttrs.AwaitTap == false, "after the rescue nothing waits")

	-- Auto Pick counts as the player's hit
	block = newBlock()
	IceBlockService.Damage(player, save, block.HpLeft + 5, "Buildings")
	check(rescued == 1 and block.HpLeft <= 1, "held again by the buildings")
	IceBlockService.Damage(player, save, 0.5, "AutoPick")
	check(rescued == 2, "an Auto Pick tap rescues it (the pass taps for the player)")
	check(#finishers == 2 and finishers[2] == "Finisher AutoPick", "...counted as a Finisher with field AutoPick")

	-- Taps alone break a block as before
	block = newBlock()
	IceBlockService.Damage(player, save, block.HpLeft / 2, "Taps")
	check(rescued == 2 and blockAttrs.AwaitTap ~= true, "taps take HP off as before")
	IceBlockService.Damage(player, save, block.HpLeft, "Taps")
	check(rescued == 3, "a tap that reaches 0 HP rescues straight away")
	block = newBlock()
	IceBlockService.Damage(player, save, block.HpLeft, nil)
	check(rescued == 4, "no source counts as a tap (TapService always names one)")

	-- A full inventory's hold wins: no prompt, its notice, and even a tap waits
	block = newBlock()
	room = false
	table.clear(gameEvents)
	IceBlockService.Damage(player, save, block.HpLeft * 2, "Buildings")
	publish()
	check(rescued == 4 and block.HpLeft <= 1, "a full inventory holds the block")
	check(blockAttrs.AwaitTap == false, "no TAP! prompt while a full inventory holds it")
	local noticed = false
	for _, event in gameEvents do
		noticed = noticed or (event.kind == "Notice" and event.payload.Error == true)
	end
	check(noticed, "its own 'Too many pets' notice shows")
	IceBlockService.Damage(player, save, 10, "Taps")
	check(rescued == 4 and save.CurrentBlock == block, "a tap can't rescue into a full inventory")
	check(not IceBlockService.Shatter(player), "nor can Shatter Now")
	room = true
	publish()
	check(blockAttrs.AwaitTap == true, "a pet deleted: the block now waits for the tap")
	IceBlockService.Damage(player, save, 1, "Taps")
	check(rescued == 5, "and the tap rescues it")

	-- Shatter Now still rescues at once, with or without the buildings' hold
	block = newBlock()
	check(IceBlockService.Shatter(player) and rescued == 6, "Shatter Now rescues a fresh block at once")
	block = newBlock()
	IceBlockService.Damage(player, save, block.HpLeft * 2, "Buildings")
	check(IceBlockService.Shatter(player) and rescued == 7, "...and a block the buildings hold")

	-- A new block never starts waiting
	block = newBlock()
	publish()
	check(blockAttrs.AwaitTap == false and block.HpLeft == LayerConfig.BlockHp(save.BlockLevel), "a new block starts whole, waiting for nothing")

	-- The Rhythm Streak (SWING_SPEC section 14): its extra hits the ice harder, the crystals stay the same
	local STREAK = modules.SwingConfig.Streak
	block = newBlock()
	crystals = {}
	local before = block.HpLeft
	IceBlockService.Damage(player, save, 10, "Taps")
	local plainHp, plainCrystals = before - block.HpLeft, crystals.Taps
	crystals = {}
	before = block.HpLeft
	IceBlockService.Damage(player, save, 10, "Taps", 1.25)
	check(math.abs((before - block.HpLeft) - plainHp * 1.25) < 1e-6, "a streak's x1.25 takes 1.25 times the HP")
	check(math.abs(crystals.Taps - plainCrystals) < 1e-9, "...and pays exactly the same crystals")
	crystals = {}
	before = block.HpLeft
	IceBlockService.Damage(player, save, 10, "Taps", 99)
	check(math.abs((before - block.HpLeft) - plainHp * modules.SwingRules.StreakCap(STREAK)) < 1e-6 and math.abs(crystals.Taps - plainCrystals) < 1e-9,
		"an extra past the cap is held to the streak's cap (the Crescendo's x" .. STREAK.Crescendo .. "), crystals unchanged")
	for _, bad in { 0 / 0, -1, 0.5, "2" } do
		before = block.HpLeft
		IceBlockService.Damage(player, save, 10, "Taps", bad)
		check(math.abs((before - block.HpLeft) - plainHp) < 1e-6, "a bad extra changes nothing (" .. tostring(bad) .. ")")
	end

	-- The first run's guaranteed Rare: its rescue never carries a "1 in X" (the reveal says "Guaranteed!")
	local function lastRescue()
		local found = nil
		for _, event in gameEvents do
			if event.kind == "Rescue" then
				found = event.payload
			end
		end
		return found
	end
	for _, variant in { "Normal", "Crystal" } do
		save.Rebirths, save.CreaturesRescued, save.BlockLevel, save.BookSeen = 0, 11, 12, { SnowBunny = 1 }
		IceBlockService.ForceNextVariant(player, variant)
		IceBlockService.Reroll(player)
		block = save.CurrentBlock
		local rarity = modules.CreatureConfig.Get(block.CreatureId).Rarity
		check(rarity ~= "Common" and rarity ~= "Uncommon", `the 12th rescue's block holds a Rare or better ({variant})`)
		check((block.Guaranteed == true) == (rarity == "Rare"), "...and is marked Guaranteed exactly when the guarantee made it a Rare")
		if block.Guaranteed then
			table.clear(gameEvents)
			IceBlockService.Damage(player, save, block.HpLeft * 2, "Taps")
			local payload = lastRescue()
			check(payload and payload.Guaranteed == true and payload.ExactOneIn == nil and payload.OneInLucky == nil and payload.Kind == "Guarantee",
				`a guaranteed rescue ({variant}) is sent as Guaranteed, with no exact "1 in X" and no clover`)
			check(payload and (if variant == "Normal" then payload.OneIn == nil else payload.OneIn == modules.VariantRules.OneIn(modules.VariantRules.Chance(variant, 1))),
				"...its reveal's rules follow the variant's own odds alone (none for a Normal one)")
			check(modules.RevealRules.Label(payload and (payload.ExactOneIn or payload.OneIn), payload and payload.Guaranteed) == "Guaranteed!",
				"...so the reveal reads \"Guaranteed!\"")
		end
	end

	-- The head start (RebirthConfig.HeadStart): after a rebirth, a block below the last rebirth's level is weaker but pays in full
	modules.RebirthConfig.HeadStartTo = headStartTo
	save.Rebirths, save.BlockLevel, save.CreaturesRescued = 1, 5, 40
	block = newBlock()
	local share = modules.RebirthConfig.HeadStartShare(1)
	local fullHp = LayerConfig.BlockHp(5)
	check(math.abs(block.HpLeft - fullHp * share) < 1e-6, "a head start's block starts with its share of the level's HP")
	table.clear(gameEvents)
	local paidBefore = crystals.Taps or 0
	IceBlockService.Damage(player, save, block.HpLeft * 3, "Taps")
	check(math.abs((crystals.Taps - paidBefore) - fullHp) < 1e-6, "...and pays a full block's crystals, never more for the overkill")
	local payload = lastRescue()
	check(payload and payload.HeadStart == true and payload.NewGround == nil and save.BlockLevel == 6, "its rescue is sent as a head start's")
	save.BlockLevel = headStartTo(1) - 1
	block = newBlock()
	table.clear(gameEvents)
	IceBlockService.Damage(player, save, block.HpLeft * 2, "Taps")
	payload = lastRescue()
	check(payload and payload.HeadStart == true and payload.NewGround == headStartTo(1), "the last head start block's rescue says new ground starts (NewGround = the level)")
	block = newBlock()
	check(block.HpLeft == LayerConfig.BlockHp(save.BlockLevel), "new ground's block has its full HP")

	-- A full reveal is never cut off: the next block waits on its sled until the reveal has shown its creature, even in
	-- the head start (its quick blocks broke in 2-3 s and ended a new creature's reveal before it showed)
	local R, sled = modules.RouletteRules, nil
	save.Rebirths, save.BlockLevel = 1, 5
	block = newBlock()
	save.BookSeen = {} -- (the block's creature is new to the player)
	table.clear(gameEvents)
	local before = rescued
	IceBlockService.Damage(player, save, block.HpLeft * 2, "Taps")
	payload = lastRescue()
	check(rescued == before + 1 and payload and payload.HeadStart == true and payload.First == true, "a head start's new creature is rescued")
	check(payload.Full == true, "...and the server calls its reveal full (the payload's Full)")
	publish()
	local hold = R.HoldSeconds({ Rarity = payload.Rarity, First = true, OneIn = payload.OneIn, HeadStart = true })
	sled = modules.EconomyRules.SledSeconds(save)
	check(hold > sled, `the reveal's hold ({hold} s) is longer than the head start's sled ({sled} s)`)
	check(math.abs(blockAttrs.ArriveAt - hold) < 0.1, `the next block arrives only after the creature has shown (ArriveAt {blockAttrs.ArriveAt})`)
	check(save.CurrentBlock == nil, "no block meanwhile: nothing can be broken until the reveal has shown the creature")
	IceBlockService.Damage(player, save, 1e9, "Taps")
	check(rescued == before + 1, "a tap meanwhile rescues nothing")
	-- a repeat in the head start keeps the quick reveal and its short sled
	block = newBlock()
	save.BookSeen = { [block.CreatureId] = 1 }
	block.OneIn, block.ExactOneIn, block.Variant, block.Title = 3, 3, nil, nil
	table.clear(gameEvents)
	IceBlockService.Damage(player, save, block.HpLeft * 2, "Taps")
	payload = lastRescue()
	publish()
	local quickRarity = modules.CreatureConfig.Get(payload.CreatureId).Rarity
	if not R.Grand(quickRarity) then
		check(payload.Full == false, "a head start's repeat: quick (Full = false)")
		check(math.abs(blockAttrs.ArriveAt - modules.EconomyRules.SledSeconds(save)) < 0.1, "...its next block on the short sled, no hold")
	end
	return passed
end
