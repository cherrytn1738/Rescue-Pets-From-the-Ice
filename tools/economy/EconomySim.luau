--[[
EconomySim: plays the game's economy from the real config modules (LayerConfig, BuildingConfig,
UpgradeConfig, CreatureConfig, RebirthConfig) and the real rules (EconomyRules, BlockRules,
PetRules), and checks the design doc's targets (docs/GAME_DESIGN.md, "Economy"):
  - the first building within 30 s
  - the first rescue within 60 s
  - the first rebirth ready after about 10 minutes (level RebirthConfig.RequiredLevelFor(0)), each later run longer
    (RequiredLevelFor(rebirths): run 2 about 19 minutes, run 3 about 27, run 4 about 34, later runs about 20-45; the
    Frozen Core about 1.4 hours in; tools/rebirth_pacing.py)
  - a new tool about every 2-3 minutes in the first run, the top tools only in later runs (layers 5-6)
  - taps a meaningful share of the damage all run (the share at each layer, with and without Frost Touch)
Run: python tools/economy_sim.py  (Studio open in Edit mode, like the spec runner)
     python tools/economy_sim.py --first   (the first runs only: quicker)

The simulated player:
  - taps at a steady rate (each scenario sets taps per second), only while a block is on the mound;
  - deals the final blow itself (IceBlockService: the buildings hold a block on its last sliver until the player's own
    tap or Auto Pick's; crystals still paid): a block the buildings bring to 0 waits for the next tap of the tick
    (sources.SimNoFinalBlow: the old rule, buildings rescue too, to compare);
  - buys greedily: whatever item pays for itself soonest (cost / extra income, plus the time to
    afford it), as soon as it can afford it. "Income" counts the dead time while the sled brings the
    next block and the rescue fountain, so Fast Sled and Bigger Burst are valued too;
  - keeps every rescued pet, equips the best ones it has slots for, and combines 5 into a Golden;
  - rebirths (RebirthService's rules) as soon as its rebirth is ready (the run's level, RebirthConfig.RequiredLevelFor:
    the HUD's "!" and the gold nudge; sources.SimRebirth "ready", the default), or with SimRebirth "pull" (the rule
    before 2026-12-16's fast rebirth, for a comparison) once it is past the rebirth level and a new block would take
    longer than REBIRTH_WHEN_BLOCK_OVER seconds to break; either way at the latest when the run passes MAX_RUN_MINUTES.
Pet rolls use a fixed seed, so a run repeats exactly. Every tap speed plays its first run on three seeds (averaged), and
the 4 taps/s player plays the same three seeds run after run (ten runs each).
]]
return function(sources)
	local modules = {}
	local function load(name)
		local chunk = assert(loadstring(sources[name], name))
		setfenv(chunk, setmetatable({
			game = { GetService = function(_, service)
				assert(service == "ReplicatedStorage", "the sim only has the replicated modules")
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
	for _, name in { "GameConfig", "BuildingConfig", "CreatureConfig", "LayerConfig", "RebirthConfig", "UpgradeConfig", "NumberFormat", "LuckConfig", "VariantConfig", "VariantRules", "TitleConfig", "TitleRules", "EconomyRules", "LuckConfig", "LuckRules", "BlockRules", "PetRules", "MonetizationConfig" } do
		load(name)
	end
	if sources.SimOnly == "streak" or sources.SimOnly == "first2h" or sources.SimOnly == "states" then
		for _, name in { "SwingTuning", "SwingConfig", "SwingRules" } do
			load(name)
		end
	end
	local BuildingConfig, LayerConfig, RebirthConfig, UpgradeConfig = modules.BuildingConfig, modules.LayerConfig, modules.RebirthConfig, modules.UpgradeConfig
	-- (tools/rebirth_pacing.py's probes: another rebirth curve, SimRequiredLevels (JSON list) and SimLaterLevels, or
	-- another flat part of the Frost Cores, SimCoresPerRebirth)
	if sources.SimRequiredLevels then
		RebirthConfig.RequiredLevels = game:GetService("HttpService"):JSONDecode(sources.SimRequiredLevels)
	end
	if sources.SimLaterLevels then
		RebirthConfig.LaterLevels = tonumber(sources.SimLaterLevels)
	end
	if sources.SimCoresPerRebirth then
		RebirthConfig.CoresPerRebirth = tonumber(sources.SimCoresPerRebirth)
	end
	-- (another head start: SimHeadStart "off" (none, as before it) or JSON { HpShare, SledSeconds })
	if sources.SimHeadStart == "off" then
		RebirthConfig.HeadStartTo = function()
			return 1
		end
	elseif sources.SimHeadStart then
		for key, value in game:GetService("HttpService"):JSONDecode(sources.SimHeadStart) do
			RebirthConfig.HeadStart[key] = value
		end
	end
	local EconomyRules, BlockRules, PetRules, CreatureConfig = modules.EconomyRules, modules.BlockRules, modules.PetRules, modules.CreatureConfig
	local NumberFormat = modules.NumberFormat

	local DT = 0.25
	local FINAL_BLOW = sources.SimNoFinalBlow == nil -- (the player's own hit breaks the block: IceBlockService)
	local HELD_HP = 1 -- (IceBlockService's last sliver)
	-- (sources.SimYield: the runner starts the sim in the background; it pauses a moment every half second of work, so
	-- Studio keeps answering and the result can be collected afterwards)
	local lastBreath = os.clock()
	local function breathe()
		if sources.SimYield and os.clock() - lastBreath > 0.5 then
			task.wait()
			lastBreath = os.clock()
		end
	end
	-- Most players are in the game's group (+10% crystals, GameConfig.Group), so the simulated player is too.
	local GROUP = 1 + modules.GameConfig.Group.Bonus
	-- The damage multiplier (equipped pets: breaking) and the crystal multiplier (Book, Crystal Yield, Frost Cores,
	-- the group) for this save.
	local function damageMult(data)
		return if EconomyRules.DamageMultiplier then EconomyRules.DamageMultiplier(data) else 1
	end
	local function crystalMult(data)
		return (if EconomyRules.CrystalMultiplier then EconomyRules.CrystalMultiplier(data) else EconomyRules.Multiplier(data)) * GROUP
	end

	local function newSave()
		return {
			Crystals = 0, CrystalsThisRun = 0, CrystalsAllTime = 0, BlockLevel = 1, Buildings = {}, Upgrades = {},
			Pets = {}, Equipped = {}, BookSeen = {}, BookGolden = {}, FrostCores = 0, Rebirths = 0,
			MaxLayerOpened = LayerConfig.FloorLayer, CreaturesRescued = 0,
		}
	end

	local function deepCopy(value)
		if type(value) ~= "table" then
			return value
		end
		local copy = {}
		for k, v in value do
			copy[k] = deepCopy(v)
		end
		return copy
	end

	-- Steady-state crystals per second for this save at `taps` taps a second, counting the sled's dead
	-- time and the rescue fountain.
	-- a block's full HP for this save (the head start's share below the last rebirth's level: EconomyRules.BlockHp)
	local function blockHp(data)
		return if EconomyRules.BlockHp then EconomyRules.BlockHp(data) else LayerConfig.BlockHp(data.BlockLevel)
	end

	local function income(data, taps)
		local damage = (EconomyRules.TapDamage(data) * taps + EconomyRules.TotalBuildingDps(data)) * damageMult(data)
		local mult = crystalMult(data)
		if damage <= 0 then
			return 0
		end
		local blockTime = LayerConfig.BlockHp(data.BlockLevel) / damage
		local cycle = blockTime + EconomyRules.SledSeconds(data)
		local perSecond = damage * mult
		return (perSecond * blockTime + EconomyRules.BurstSeconds(data) * perSecond) / cycle
	end

	-- Every item the player could buy now (or save up for): { kind, id, cost, apply(data) }.
	local function candidates(data)
		local list = {}
		for _, building in BuildingConfig.Buildings do
			local owned = data.Buildings[building.Id] or 0
			table.insert(list, { kind = "Building", id = building.Id, cost = BuildingConfig.Cost(building, owned), apply = function(d)
				d.Buildings[building.Id] = (d.Buildings[building.Id] or 0) + 1
			end })
		end
		for _, upgrade in UpgradeConfig.Upgrades do
			if EconomyRules.UpgradeUnlocked(data, upgrade.Id) then
				table.insert(list, { kind = "Upgrade", id = upgrade.Id, cost = upgrade.Cost, apply = function(d)
					table.insert(d.Upgrades, upgrade.Id)
				end })
			end
		end
		return list
	end

	-- The item that pays back soonest: cost / extra income + time to afford it.
	local function bestBuy(data, taps)
		local now = income(data, taps)
		local best, bestScore = nil, math.huge
		for _, item in candidates(data) do
			local copy = deepCopy(data)
			item.apply(copy)
			local gain = income(copy, taps) - now
			if gain > 0 then
				local wait = math.max(0, item.cost - data.Crystals) / math.max(now, 1e-9)
				local score = item.cost / gain + wait
				if score < bestScore then
					best, bestScore = item, score
				end
			end
		end
		return best
	end

	local REBIRTH_WHEN_BLOCK_OVER = 240 -- seconds: a block slower than this to break, past the rebirth level, means rebirth
	local MAX_RUN_MINUTES = 75
	local REBIRTH_RULE = sources.SimRebirth or "ready"
	-- the level this save's next rebirth needs (RebirthConfig.RequiredLevelFor; a config from before it: RequiredLevel)
	local function requiredLevel(data): number
		return if RebirthConfig.RequiredLevelFor then RebirthConfig.RequiredLevelFor(data.Rebirths or 0) else RebirthConfig.RequiredLevel
	end

	local function mmss(seconds)
		if not seconds then
			return "never"
		end
		return string.format("%d:%02d", seconds // 60, math.floor(seconds % 60))
	end

	-- The next block's creature: a Mythic Block waiting (a rank's free one) rolls from the Mythic Block's odds, like
	-- IceBlockService; otherwise the layer's roll.
	local MYTHIC_ODDS = modules.MonetizationConfig.GetProduct("MythicBlock").Odds
	local RANK_BLOCKS = sources.SimNoRankBlocks == nil -- (--no-rank-blocks: the ranks' free Mythic Blocks left out)
	-- Luck (LuckRules, as LuckService works it out): luckMode "none" (no luck at all), "free" (the ranks' +5% each and
	-- the Golden page's +10%: every player's; the default), "lucky" (free + Lucky Ice) or "potion" (lucky + a Luck Potion
	-- drunk at the start of every run: 15 minutes of play).
	local luckMode = sources.SimLuck or "free"
	-- The Rhythm Streak (SwingConfig.Streak, SwingRules; --streak): streakOn, the player's own taps (never Auto Pick's)
	-- climb its cycle (a note every HitsPerStep strikes, the cycle's last the Crescendo), the block's damage times the
	-- strike's multiplier (SwingRules.StreakStrikeMultiplier); crystals stay the tap's
	-- (IceBlockService pays them before the streak). It starts again at 0 with every rescue (the final blow resolves
	-- it); a steady tapper never breaks it otherwise (BreakGap is 0.75 s).
	local streakOn = false
	local function strikeMultiplier(strike: number): number
		local SwingRules, STREAK = modules.SwingRules, modules.SwingConfig.Streak
		return SwingRules.StreakStrikeMultiplier(strike, STREAK)
	end
	-- the average multiplier of a block's first n strikes (the rebirth rule's estimate of a slow block)
	local function streakAverage(n: number): number
		if not streakOn or n < 1 then
			return 1
		end
		local total, count = 0, math.floor(n)
		for strike = 1, math.min(count, 2000) do
			total += strikeMultiplier(strike)
		end
		if count > 2000 then
			total += (count - 2000) * strikeMultiplier(2000)
		end
		return total / count
	end
	local LuckRules = modules.LuckRules
	local function goldenPage(data)
		local count = 0
		for _ in data.BookGolden or {} do
			count += 1
		end
		return count >= #CreatureConfig.Creatures
	end
	local function luckOf(data, t)
		if luckMode == "none" then
			return 1
		end
		return LuckRules.Multiplier(LuckRules.Bonuses({
			LuckyIce = luckMode == "lucky" or luckMode == "potion",
			PotionLeft = if luckMode == "potion" and (t or 0) < modules.LuckConfig.Potion.Seconds then 1 else 0,
			Rebirths = data.Rebirths,
			GoldenBook = goldenPage(data),
		}))
	end
	-- (then the variant, as IceBlockService: full luck on a normal block, none on a Mythic Block; the rarity gets sqrt(L)
	-- inside BlockRules.Odds)
	local VariantRules = modules.VariantRules
	local titleRng = nil
	-- (every block rolls as IceBlockService rolls it: BlockRules.NextFloor gives the first run's guaranteed Rare (no
	-- luck) and the pity (LayerConfig.Pity: data.Pity counts the rescues from Ancient Ice since the last creature of its
	-- rarity or rarer; once it reaches the limit less one (BlockRules.PityLimit: the first run's FirstRunAfter, then
	-- After), the next block from the ice there is raised to it at least, with luck, ahead of a waiting Mythic Block).
	-- Every roll's kind and luck come back as a third value, for --odds' rescue log: oddsMode = { log }; its pity is
	-- SimPity's, or the config's without it.)
	local oddsMode = nil
	local function rollNext(data, layer, rng, t)
		local atLeast, kind = BlockRules.NextFloor(data.Rebirths, data.CreaturesRescued or 0, data.BookSeen, data.Pity, layer.Number)
		if kind ~= "Pity" and (data.MythicBlocks or 0) > 0 then
			data.MythicBlocks -= 1
			local creature = BlockRules.RollMythicBlock(MYTHIC_ODDS, rng:NextNumber(), rng:NextNumber())
			return creature, VariantRules.Roll(VariantRules.Precise(rng:NextNumber(), rng:NextNumber()), 1), { kind = "MythicBlock", luck = 1 }
		end
		local luck = if kind == "Guarantee" then 1 else luckOf(data, t)
		local creature = BlockRules.RollCreature(layer.Number, rng:NextNumber(0, 100), rng:NextNumber(), luck, atLeast)
		return creature, VariantRules.Roll(VariantRules.Precise(rng:NextNumber(), rng:NextNumber()), luck), { kind = kind, luck = luck, atLeast = atLeast }
	end

	-- RebirthService's rules: Frost Cores for the run, the rank's layers and slots, the run's fields reset, the rank's
	-- free Mythic Blocks.
	local function rebirth(data)
		local cores = RebirthConfig.FrostCoresFor(data.CrystalsThisRun)
		data.FrostCores += cores
		data.Rebirths += 1
		data.MaxLayerOpened = math.max(data.MaxLayerOpened, RebirthConfig.MaxLayerFor(data.Rebirths, LayerConfig.FloorLayer, #LayerConfig.Layers))
		data.Crystals, data.CrystalsThisRun, data.BlockLevel = 0, 0, 1
		data.Buildings, data.Upgrades = {}, {}
		data.Equipped = PetRules.Best(data.Pets, PetRules.Slots(data.Rebirths, 0))
		local rewards = RebirthConfig.RewardsAt(data.Rebirths)
		if RANK_BLOCKS and rewards and rewards.MythicBlocks then
			data.MythicBlocks = (data.MythicBlocks or 0) + rewards.MythicBlocks
		end
		return cores
	end

	-- One run, from a fresh run (level 1, nothing bought) until the rebirth (or `scenario.minutes`).
	-- scenario: { taps (the player's own a second), auto (Auto Pick's a second: under the server's cap with the player's,
	-- never in the streak; optional), minutes (a run that long, no rebirth) or limitSeconds (stop by then, rebirth still
	-- allowed), events (a list to fill with the run's firsts: --first2h), sampleEvery (seconds, 60 by default) }
	local function playRun(data, scenario, rng, clock)
		local taps = scenario.taps
		local auto = math.min(scenario.auto or 0, math.max(0, modules.GameConfig.Taps.MaxPerSecond - taps))
		local autoCarry = 0
		local t = 0
		local events = scenario.events
		local function event(kind, detail)
			if events then
				table.insert(events, { t = math.floor(t + 0.5), kind = kind, detail = detail })
			end
		end
		local afk = false
		local hp = blockHp(data)
		local layer = LayerConfig.LayerForLevel(1, data.MaxLayerOpened)
		local creature, variant, rolled = rollNext(data, layer, rng, 0)
		local sledLeft = 0
		local log = { firstBuilding = nil, firstRescue = nil, layers = {}, rescues = 0, levelAt = {}, coresAt = {},
			tools = {}, share = {}, pace = {}, lastRescue = 0, tiers = {}, held = 0 }
		local target = nil
		local tapCarry = 0
		local strikes = 0 -- (the Rhythm Streak: this block's strikes so far)
		local nextReview = 0
		local limit = scenario.limitSeconds or (scenario.minutes or MAX_RUN_MINUTES) * 60
		local sampleEvery = scenario.sampleEvery or 60
		local seenHere = {} -- (--first2h: the creatures rescued so far, for "a new creature")
		for id in data.BookSeen do
			seenHere[id] = true
		end
		local rebirthNow = false
		local nextSample = 0
		log.samples = {}

		local function rescue()
			strikes = 0
			log.rescues += 1
			log.byRarity = log.byRarity or {}
			log.byRarity[creature.Rarity] = (log.byRarity[creature.Rarity] or 0) + 1
			log.firstRescue = log.firstRescue or t
			clock.rescues = (clock.rescues or 0) + 1
			data.CreaturesRescued = (data.CreaturesRescued or 0) + 1
			if oddsMode then
				-- (the rescue log: when, which layer, how it was rolled, what came out; then what the Luck window showed
				-- for this block (BlockRules.PityLeft: within N counted rescues), whether it counted for the pity, the run's
				-- crystals so far and the block's level)
				table.insert(oddsMode.log, { math.floor((clock.elapsed or 0) + t + 0.5), layer.Number, rolled.kind,
					math.floor(rolled.luck * 1000 + 0.5) / 1000, creature.Rarity, creature.Id,
					BlockRules.PityLeft(data.Pity, rolled.kind == "Pity", data.BookSeen) or -1,
					BlockRules.PityCounts(layer.Number), math.floor(data.CrystalsThisRun), data.BlockLevel })
			end
			data.Pity = BlockRules.PityAfter(data.Pity, creature.Rarity, layer.Number)
			if clock.rescues == 1 then
				event("FirstRescue", creature.Id)
			end
			if not seenHere[creature.Id] then
				seenHere[creature.Id] = true
				event("NewCreature", creature.Id)
			end
			local burst = EconomyRules.BurstSeconds(data) * (EconomyRules.TapDamage(data) * (taps + auto) + EconomyRules.TotalBuildingDps(data)) * damageMult(data) * crystalMult(data)
			-- the time since the last rescue (the sled ride included), under the layer this block was in
			local pace = log.pace[layer.Number] or { time = 0, count = 0 }
			log.pace[layer.Number] = pace
			pace.time += t - log.lastRescue
			pace.count += 1
			log.lastRescue = t
			data.Crystals += burst
			data.CrystalsThisRun += burst
			data.BookSeen[creature.Id] = (data.BookSeen[creature.Id] or 0) + 1
			-- a Book page completed: when (this run's minute and the total time played)
			if clock.pages then
				for _, page in CreatureConfig.Book do
					if not clock.pages[page.Page] and CreatureConfig.GetRarity(page.Page) then
						local done = true
						for _, c in CreatureConfig.Creatures do
							if c.Rarity == page.Page and not data.BookSeen[c.Id] then
								done = false
								break
							end
						end
						if done then
							clock.pages[page.Page] = { run = clock.run or 1, t = t, total = (clock.elapsed or 0) + t }
						end
					end
				end
			end
			-- the new pet joins as in the game (PetRules.Admit): a full inventory makes room by dropping its weakest pet
			local admit, replaced = PetRules.Admit(data.Pets, data.Equipped, creature.Id)
			if admit == "Replace" then
				for i, p in data.Pets do
					if p.Uid == replaced then
						table.remove(data.Pets, i)
						break
					end
				end
			end
			if admit ~= "Full" then
				-- (a cosmetic title, from its own random stream so the rolls above stay the same: it only changes which pets
				-- make-room may take, TitleRules.Protected)
				titleRng = titleRng or Random.new(97)
				local title = modules.TitleRules.Roll(VariantRules.Precise(titleRng:NextNumber(), titleRng:NextNumber()), 1)
				table.insert(data.Pets, { Uid = tostring(clock.uid), CreatureId = creature.Id, Golden = false,
					Variant = if variant ~= "Normal" then variant else nil, Title = title })
				if variant ~= "Normal" then
					log.variants = log.variants or {}
					log.variants[variant] = (log.variants[variant] or 0) + 1
				end
				clock.uid += 1
			end
			-- combine any five of a kind
			for _, pet in table.clone(data.Pets) do
				local group = PetRules.CombineGroup(data.Pets, pet.Uid, data.Equipped)
				if group then
					for _, uid in group do
						for i, p in data.Pets do
							if p.Uid == uid then
								table.remove(data.Pets, i)
								break
							end
						end
					end
					table.insert(data.Pets, { Uid = "g" .. clock.uid, CreatureId = pet.CreatureId, Golden = true, Variant = pet.Variant })
					clock.uid += 1
					data.BookGolden[pet.CreatureId] = true
					break
				end
			end
			data.Equipped = PetRules.Best(data.Pets, PetRules.Slots(data.Rebirths, 0))
			data.BlockLevel += 1
			log.levelAt[data.BlockLevel] = t
			layer = LayerConfig.LayerForLevel(data.BlockLevel, data.MaxLayerOpened)
			if not log.layers[layer.Number] then
				log.layers[layer.Number] = t
				event("Layer", layer.Number)
			end
			if data.BlockLevel >= requiredLevel(data) and not log.readyAt then
				log.readyAt = t
				event("RebirthReady", data.BlockLevel)
			end
			sledLeft = EconomyRules.SledSeconds(data)
			hp = blockHp(data)
			-- back on new ground: the head start is over (the level the last rebirth needed)
			if EconomyRules.HeadStartTo and data.Rebirths > 0 and data.BlockLevel == EconomyRules.HeadStartTo(data) then
				log.newGroundAt = t
				event("NewGround", data.BlockLevel)
			end
			creature, variant, rolled = rollNext(data, layer, rng, t)
			if not scenario.minutes and data.BlockLevel >= requiredLevel(data) and REBIRTH_RULE == "ready" then
				rebirthNow = true
			elseif not scenario.minutes and data.BlockLevel >= requiredLevel(data) then
				local damage = (EconomyRules.TapDamage(data) * (taps + auto) + EconomyRules.TotalBuildingDps(data)) * damageMult(data)
				if streakOn and damage > 0 then
					-- (with the streak, the block that slow at its average multiplier)
					local tapShare = EconomyRules.TapDamage(data) * taps * damageMult(data)
					damage += tapShare * (streakAverage(taps * hp / damage) - 1)
				end
				if hp / damage > REBIRTH_WHEN_BLOCK_OVER then
					rebirthNow = true
				end
			end
		end

		while t < limit and not rebirthNow do
			breathe()
			t += DT
			-- (the AFK profile: from afkFrom seconds, no taps at all; the buildings keep hitting)
			if scenario.afkFrom and t >= scenario.afkFrom and not afk then
				afk = true
				taps = 0
				log.afkLevel, log.afkCrystals, log.afkRescues = data.BlockLevel, data.CrystalsThisRun, log.rescues
			end
			if sledLeft > 0 then
				sledLeft -= DT
			else
				tapCarry += taps * DT
				local count = math.floor(tapCarry)
				tapCarry -= count
				autoCarry += auto * DT
				local autoCount = math.floor(autoCarry)
				autoCarry -= autoCount
				local toolDamage = UpgradeConfig.Tools[EconomyRules.BestToolTier(data)].TapDamage
				local tapDamage = EconomyRules.TapDamage(data)
				local buildingDps = EconomyRules.TotalBuildingDps(data)
				local damage = ((count + autoCount) * tapDamage + buildingDps * DT) * damageMult(data)
				local strikeSum = count -- (the taps' multipliers added up: 1 each without the streak)
				if streakOn and count > 0 then
					strikeSum = 0
					for _ = 1, count do
						strikes += 1
						strikeSum += strikeMultiplier(strikes)
					end
				end
				local iceDamage = ((strikeSum + autoCount) * tapDamage + buildingDps * DT) * damageMult(data)
				-- the share of damage from taps, per layer (at the steady tap rate, not the tap carry)
				local share = log.share[layer.Number] or { tool = 0, taps = 0, total = 0 }
				log.share[layer.Number] = share
				share.tool += toolDamage * taps * DT
				share.taps += tapDamage * taps * DT
				share.total += (tapDamage * taps + buildingDps) * DT
				local crystals = (if EconomyRules.CrystalDamage then EconomyRules.CrystalDamage(data, damage, hp) else damage) * crystalMult(data)
				data.Crystals += crystals
				data.CrystalsThisRun += crystals
				if FINAL_BLOW and hp - iceDamage <= 0 and count + autoCount == 0 then
					-- the buildings brought it to 0 without a tap this tick: it waits on its sliver for the player's own hit
					hp = math.min(hp, HELD_HP)
					log.held += DT
				else
					hp -= iceDamage
					if hp <= 0 then
						rescue()
					end
				end
			end
			-- (--states: the save as it is at the asked times, seconds into this run; onSnap gets the block's HP left too)
			if scenario.snapAt and scenario.snapAt[1] and t >= scenario.snapAt[1] then
				scenario.onSnap(table.remove(scenario.snapAt, 1), data, hp)
			end
			if t >= nextSample then
				nextSample += sampleEvery
				table.insert(log.samples, { t = t, level = data.BlockLevel, crystals = data.Crystals, earned = data.CrystalsThisRun, layer = layer.Number, buildingDps = EconomyRules.TotalBuildingDps(data),
					tapDamage = EconomyRules.TapDamage(data), mult = damageMult(data) * crystalMult(data), income = income(data, taps + auto),
					petBonus = EconomyRules.PetBonus(data), damageMult = damageMult(data), crystalMult = crystalMult(data), rank = data.Rebirths })
			end
			-- shopping: the plan is reviewed every few seconds (income changes with rescues and pets)
			if t >= nextReview then
				nextReview = t + 5
				target = bestBuy(data, taps + auto)
			end
			if not log.firstBuilding then
				-- the tutorial's step 2: "At 15 crystals, build an Ice Pick Post"
				local post = BuildingConfig.Get("IcePickPost")
				target = { kind = "Building", id = post.Id, cost = BuildingConfig.Cost(post, 0), apply = function(d)
					d.Buildings[post.Id] = (d.Buildings[post.Id] or 0) + 1
				end }
			end
			while target and data.Crystals >= target.cost do
				data.Crystals -= target.cost
				target.apply(data)
				if scenario.purchases then
					table.insert(scenario.purchases, math.floor(t + 0.5))
				end
				if target.kind == "Building" and data.Buildings[target.id] == 1 then
					event("NewBuilding", target.id)
				end
				local bought = target.kind == "Upgrade" and UpgradeConfig.Get(target.id)
				if bought and bought.Kind == "Tool" then
					event("Tool", bought.Tier)
				elseif bought then
					event("Upgrade", target.id)
				end
				if target.kind == "Building" and not log.firstBuilding then
					log.firstBuilding = t
				end
				if target.kind == "Building" then
					-- a station milestone reached (1, 10, 25, 50, 100 owned: tiers 1-5; 100 = the dark tower)
					local owned = data.Buildings[target.id]
					for tier, milestone in BuildingConfig.StationMilestones do
						if owned == milestone then
							log.tiers[target.id] = log.tiers[target.id] or {}
							log.tiers[target.id][tier] = t
							if tier >= 2 then
								event("StationTier", `{target.id} T{tier}`)
							end
						end
					end
				end
				local upgrade = target.kind == "Upgrade" and UpgradeConfig.Get(target.id)
				if upgrade and upgrade.Kind == "Tool" then
					log.tools[upgrade.Tier] = { t = t, level = data.BlockLevel }
				elseif upgrade and upgrade.Kind == "FrostTouch" then
					log.touches = log.touches or {}
					table.insert(log.touches, `{upgrade.Name} {mmss(t)} (L{data.BlockLevel})`)
				end
				target = bestBuy(data, taps + auto)
			end
		end
		log.length = t
		log.level = data.BlockLevel
		log.income = income(data, taps + auto)
		log.petBonus = EconomyRules.PetBonus(data)
		log.crystalsThisRun = data.CrystalsThisRun
		log.toolTier = EconomyRules.BestToolTier(data)
		return log
	end

	local function pct(part, whole)
		return if whole > 0 then string.format("%d%%", math.floor(part / whole * 100 + 0.5)) else "-"
	end

	local lines = {}
	local function say(text)
		table.insert(lines, text)
	end

	local function sayFirstRun(log)
		say(`first building {mmss(log.firstBuilding)} (target <= 0:30)  first rescue {mmss(log.firstRescue)} (target <= 1:00)`)
		local layerLine = {}
		for number = 2, 5 do
			table.insert(layerLine, `L{number} {mmss(log.layers[number])}`)
		end
		say("layers reached: " .. table.concat(layerLine, "  "))
		local pace = {}
		for _, range in { { 1, 10 }, { 11, 20 }, { 21, 30 } } do
			local from, to = log.levelAt[range[1] + 1] or (if range[1] == 1 then 0 else nil), log.levelAt[range[2] + 1]
			if from and to then
				table.insert(pace, `levels {range[1]}-{range[2]}: {string.format("%.1f", (to - from) / (range[2] - range[1] + (if range[1] == 1 then 1 else 0)) / 60)} min/rescue`)
			end
		end
		say("rescue pace (target 1-3 min): " .. table.concat(pace, ", "))
		say(`rebirth ready (level {requiredLevel(newSave())}) at {mmss(log.readyAt)}, worth {RebirthConfig.FrostCoresFor(log.crystalsThisRun)} Frost Cores at the rebirth ({mmss(log.length)})`)
	end

	local function sayTools(log)
		local parts, last, gaps = {}, 0, {}
		for tier = 2, #UpgradeConfig.Tools do
			local bought = log.tools[tier]
			if bought then
				table.insert(parts, `T{tier} {mmss(bought.t)} (L{bought.level})`)
				table.insert(gaps, bought.t - last)
				last = bought.t
			end
		end
		say("tools bought: " .. (if #parts > 0 then table.concat(parts, ", ") else "none"))
		say("Frost Touch bought: " .. (if log.touches then table.concat(log.touches, ", ") else "none"))
		if #gaps > 0 then
			local total, longest = 0, 0
			for _, gap in gaps do
				total += gap
				longest = math.max(longest, gap)
			end
			say(`  {#gaps} tools, one every {string.format("%.1f", total / #gaps / 60)} min on average (longest wait {string.format("%.1f", longest / 60)} min)`)
		end
	end

	local function sayShare(log)
		local parts = {}
		for number = 1, #LayerConfig.Layers do
			local share = log.share[number]
			if share and share.total > 0 then
				table.insert(parts, `L{number} {pct(share.taps, share.total)} (tool {pct(share.tool, share.total)})`)
			end
		end
		say("tap share of damage by layer, with Frost Touch (the tool alone): " .. table.concat(parts, ", "))
	end

	local only = sources.SimOnly -- (optional) "first": the first runs only, "tiers": the building tiers only
	local SEEDS = 3
	local function seedRng(seed)
		return Random.new(seed * 101)
	end

	-- --first2h: the first 2 hours of play (run after run, rebirths included) at 4, 6 and 10 taps a second, without and
	-- with Auto Pick (+2 a second, under the server's cap, outside the streak), with the Rhythm Streak on (the game) and
	-- off (to compare), seeds 1-3. Returns JSON: per player, every first (building, station tier, tool, upgrade, layer,
	-- creature, rebirth ready, rebirth), the purchase gaps over 3 minutes, and (streak on) a sample every minute.
	-- tools/economy_charts.py draws it (docs/ECONOMY_FIRST_2_HOURS.md).
	if only == "first2h" then
		local HttpService = game:GetService("HttpService")
		local HORIZON = 2 * 3600
		local players = {}
		for _, streak in { true, false } do
			for _, rate in { 4, 6, 10 } do
				for _, autoRate in { 0, 2 } do
					for seed = 1, SEEDS do
						streakOn = streak
						local data = newSave()
						local rng = seedRng(seed)
						local clock = { uid = 1 }
						local elapsed = 0
						local events, samples, purchases = {}, {}, {}
						while elapsed < HORIZON - 1 do
							local scenario = { taps = rate, auto = autoRate, limitSeconds = HORIZON - elapsed, events = {},
								purchases = {}, sampleEvery = 60 }
							local log = playRun(data, scenario, rng, clock)
							for _, e in scenario.events do
								e.t += elapsed
								table.insert(events, e)
							end
							for _, at in scenario.purchases do
								table.insert(purchases, at + elapsed)
							end
							if streak then
								for _, s in log.samples do
									table.insert(samples, { math.floor(s.t + elapsed), s.level, s.layer, s.crystals, s.earned, s.income, data.Rebirths })
								end
							end
							elapsed += log.length
							if elapsed < HORIZON - 1 and data.BlockLevel >= requiredLevel(data) then
								rebirth(data)
								table.insert(events, { t = math.floor(elapsed + 0.5), kind = "Rebirth", detail = data.Rebirths })
							else
								break
							end
						end
						-- (every stretch over 3 minutes without buying anything)
						local gaps, last = {}, 0
						for _, at in purchases do
							if at - last > 180 then
								table.insert(gaps, { last, at })
							end
							last = at
						end
						if HORIZON - last > 180 then
							table.insert(gaps, { last, HORIZON })
						end
						table.insert(players, { rate = rate, auto = autoRate, streak = streak, seed = seed, events = events,
							samples = samples, gaps = gaps, purchases = #purchases, rescues = clock.rescues or 0,
							rebirths = data.Rebirths, level = data.BlockLevel })
					end
				end
			end
		end
		streakOn = false
		return HttpService:JSONEncode(players)
	end

	-- --odds (tools/odds_proposal.py, tools/rebirth_pacing.py): the normal player (SimTaps, 4 taps/s, and SimAuto Auto Pick
	-- taps, none by default; the free luck) from a fresh save for SimHours hours of
	-- play, run after run, seeds 1-SimSeeds, with the layers' rarity odds replaced by SimOddsTables (JSON { [layer] =
	-- { Rarity = percent } }; none: the config's), the pity counter (SimPity, JSON { Rarity, After }, or {} for none;
	-- absent: LayerConfig.Pity as configured), another
	-- luck per rank (SimRankLuck) and other pet bonuses (SimBonuses, JSON { Rarity = bonus }). The first run's guaranteed
	-- Rare is rolled as the game rolls it. Returns JSON: per seed, every rescue { t, layer, kind, luck, rarity, id }, every
	-- run { start, length, level, rank, cores, petBonus, the second it reached the rebirth level (-1: never), the run's
	-- rebirth level, its crystals, the Frost Cores before it }, and a sample every 30 minutes { t, rank, level, petBonus,
	-- damageMult, crystalMult }.
	if only == "odds" then
		local HttpService = game:GetService("HttpService")
		if sources.SimOddsTables then
			for number, odds in HttpService:JSONDecode(sources.SimOddsTables) do
				LayerConfig.Layers[tonumber(number)].Odds = odds
			end
		end
		if sources.SimRankLuck then
			modules.LuckConfig.PerRank = tonumber(sources.SimRankLuck)
		end
		if sources.SimBonuses then
			for rarity, bonus in HttpService:JSONDecode(sources.SimBonuses) do
				CreatureConfig.GetRarity(rarity).Bonus = bonus
			end
		end
		if sources.SimPity then
			local pity = HttpService:JSONDecode(sources.SimPity)
			LayerConfig.Pity = if type(pity) == "table" and pity.Rarity then pity else nil -- (the scenario's pity, or none: {})
		end
		local HORIZON = (tonumber(sources.SimHours) or 30) * 3600
		local seeds = tonumber(sources.SimSeeds) or 2
		local out = {}
		for seed = 1, seeds do
			oddsMode = { log = {} }
			titleRng = nil
			local data = newSave()
			local rng = seedRng(seed)
			local clock = { uid = 1, elapsed = 0, run = 1 }
			local runs, samples, events = {}, {}, {}
			local nextSample = 0
			while clock.elapsed < HORIZON - 1 do
				local start = clock.elapsed
				local runEvents = {}
				local log = playRun(data, { name = "Normal", taps = tonumber(sources.SimTaps) or 4, auto = tonumber(sources.SimAuto) or 0,
					limitSeconds = HORIZON - clock.elapsed, sampleEvery = 600, events = runEvents }, rng, clock)
				for _, e in runEvents do
					table.insert(events, { math.floor(start + e.t), e.kind, tostring(e.detail), clock.run })
				end
				for _, s in log.samples do
					if start + s.t >= nextSample then
						nextSample += 1800
						table.insert(samples, { math.floor(start + s.t), s.rank, s.level, math.floor(s.petBonus * 1000) / 1000,
							math.floor(s.damageMult * 1000) / 1000, math.floor(s.crystalMult * 1000) / 1000 })
					end
				end
				clock.elapsed += log.length
				table.insert(runs, { math.floor(start), math.floor(log.length), log.level, data.Rebirths, RebirthConfig.FrostCoresFor(log.crystalsThisRun),
					math.floor(log.petBonus * 1000) / 1000, log.readyAt and math.floor(log.readyAt) or -1, requiredLevel(data),
					math.floor(log.crystalsThisRun), data.FrostCores })
				if clock.elapsed < HORIZON - 1 and data.BlockLevel >= requiredLevel(data) then
					rebirth(data)
					clock.run += 1
				else
					break
				end
			end
			table.insert(out, { seed = seed, rescues = oddsMode.log, runs = runs, samples = samples, petBonus = EconomyRules.PetBonus(data),
				rank = data.Rebirths, events = events })
		end
		oddsMode = nil
		return HttpService:JSONEncode(out)
	end

	-- --states: one player's whole save at the asked times (seconds of play from a fresh save, rebirths included), as
	-- --first2h plays it (the streak on): SimStateTimes "60,7200", SimStateTaps (4), SimStateAuto (0), SimStateSeed (1).
	-- Returns JSON { [time] = { Save = the save, HpShare = the block's HP left / its full HP, Run = the run (1 = the
	-- first), RunSeconds = seconds into that run } }: the TikTok before/after loads two of them (VideoService, State).
	if only == "states" then
		local HttpService = game:GetService("HttpService")
		local times = {}
		for text in string.gmatch(sources.SimStateTimes or "60,7200", "[^,]+") do
			table.insert(times, tonumber(text))
		end
		table.sort(times)
		local horizon = times[#times] + 1
		streakOn = true
		local data = newSave()
		local rng = seedRng(tonumber(sources.SimStateSeed) or 1)
		local clock = { uid = 1 }
		local elapsed, out = 0, {}
		while elapsed < horizon - 1 and #times > 0 do
			local snapAt = {}
			for _, at in times do
				table.insert(snapAt, at - elapsed)
			end
			local scenario = { taps = tonumber(sources.SimStateTaps) or 4, auto = tonumber(sources.SimStateAuto) or 0,
				limitSeconds = horizon - elapsed, snapAt = snapAt, onSnap = function(at, save, hp)
					local total = at + elapsed
					table.remove(times, 1)
					out[tostring(math.floor(total + 0.5))] = { Save = deepCopy(save), HpShare = hp / LayerConfig.BlockHp(save.BlockLevel),
						Run = save.Rebirths + 1, RunSeconds = math.floor(at + 0.5) }
				end }
			local log = playRun(data, scenario, rng, clock)
			elapsed += log.length
			if #times > 0 and data.BlockLevel >= requiredLevel(data) then
				rebirth(data)
			else
				break
			end
		end
		streakOn = false
		return HttpService:JSONEncode(out)
	end

	-- 0. Building tiers: when a normal (4 taps/s) and a fast (7 taps/s) player first reach each station tier (1, 10, 25,
	-- 50, 100 owned; 100 = the dark tower), run after run (buildings reset on rebirth), seeds 1-3.
	local TIER_RUNS = tonumber(sources.SimTierRuns) or 6
	local function sayTiers()
		local milestones = BuildingConfig.StationMilestones
		for _, scenario in { { name = "Normal (4 taps/s)", taps = 4 }, { name = "Fast (7 taps/s)", taps = 7 } } do
			if sources.SimTierTaps and tonumber(sources.SimTierTaps) ~= scenario.taps then
				continue
			end
			-- [run][building][tier] = { times over the seeds }, [run].any[tier] = { first time any building reached it }
			local byRun, lengths = {}, {}
			for seed = 1, SEEDS do
				local data = newSave()
				local rng = seedRng(seed)
				local clock = { uid = 1 }
				for runNumber = 1, TIER_RUNS do
					local log = playRun(data, scenario, rng, clock)
					local row = byRun[runNumber] or { any = {}, buildings = {}, frostCores = {} }
					byRun[runNumber] = row
					lengths[runNumber] = (lengths[runNumber] or 0) + log.length / SEEDS
					table.insert(row.frostCores, data.FrostCores)
					for tier = 1, #milestones do
						local first, firstId = nil, nil
						for id, times in log.tiers do
							if times[tier] and (not first or times[tier] < first) then
								first, firstId = times[tier], id
							end
							if times[tier] then
								row.buildings[id] = row.buildings[id] or {}
								row.buildings[id][tier] = row.buildings[id][tier] or {}
								table.insert(row.buildings[id][tier], times[tier])
							end
						end
						row.any[tier] = row.any[tier] or {}
						table.insert(row.any[tier], if first then { t = first, id = firstId } else false)
					end
					if runNumber < TIER_RUNS then
						rebirth(data)
					end
				end
			end
			say(`== Building tiers: {scenario.name}, seeds 1 | 2 | 3, each run (buildings reset on rebirth) ==`)
			say("  first building to reach each tier (owned 1, 10, 25, 50, 100), the minute in the run; T5 = the first dark tower")
			for runNumber = 1, TIER_RUNS do
				local row = byRun[runNumber]
				local parts = {}
				for tier = 2, #milestones do
					local cells = {}
					for _, cell in row.any[tier] do
						table.insert(cells, if cell then `{mmss(cell.t)} {cell.id}` else "never")
					end
					table.insert(parts, `T{tier} {table.concat(cells, " | ")}`)
				end
				say(string.format("run %d (%.0f min, Frost Cores after it %s): %s", runNumber, lengths[runNumber] / 60, table.concat(row.frostCores, "/"), table.concat(parts, ";  ")))
			end
			for _, runNumber in { 1, math.min(3, TIER_RUNS), TIER_RUNS } do
				say(`  run {runNumber}, each building: the average minute it reached tiers 2-5 (seeds that reached it)`)
				for _, building in BuildingConfig.Buildings do
					local cells = {}
					for tier = 2, #milestones do
						local times = byRun[runNumber].buildings[building.Id] and byRun[runNumber].buildings[building.Id][tier]
						if times and #times > 0 then
							local total = 0
							for _, value in times do
								total += value
							end
							table.insert(cells, string.format("T%d %s (%d/%d)", tier, mmss(total / #times), #times, SEEDS))
						else
							table.insert(cells, `T{tier} never`)
						end
					end
					say(string.format("    %-19s %s", building.Id, table.concat(cells, "  ")))
				end
			end
		end
	end
	if only == "tiers" then
		sayTiers()
		return table.concat(lines, "\n")
	end

	-- Luck: the normal player (4 taps/s), seeds 1-3, run after run, with no luck, the free luck (ranks, the Golden
	-- page), Lucky Ice, and Lucky Ice with a Luck Potion every run: each run's length, deepest level and rescues by rarity.
	if only == "luck" then
		local LUCK_RUNS = tonumber(sources.SimRuns) or 8
		local RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
		local names = { none = "No luck", free = "Free luck (ranks, Golden page)", lucky = "Free + Lucky Ice", potion = "Free + Lucky Ice + a Luck Potion every run" }
		for _, mode in { "none", "free", "lucky", "potion" } do
			luckMode = mode
			local rows = {} -- [run] = { length, level, byRarity } averaged over the seeds
			for seed = 1, SEEDS do
				local data = newSave()
				local rng = seedRng(seed)
				local clock = { uid = 1 }
				for runNumber = 1, LUCK_RUNS do
					local log = playRun(data, { name = "Normal", taps = 4 }, rng, clock)
					local row = rows[runNumber] or { length = 0, level = 0, byRarity = {}, lengths = {} }
					rows[runNumber] = row
					row.length += log.length / SEEDS
					row.level += log.level / SEEDS
					table.insert(row.lengths, `{log.length // 60}m L{log.level}`)
					for rarity, count in log.byRarity or {} do
						row.byRarity[rarity] = (row.byRarity[rarity] or 0) + count / SEEDS
					end
					for variant, count in log.variants or {} do
						row.variants = row.variants or {}
						row.variants[variant] = (row.variants[variant] or 0) + count / SEEDS
					end
					if runNumber < LUCK_RUNS then
						rebirth(data)
					end
				end
			end
			say(`== Luck: {names[mode]} (4 taps/s, seeds 1-3; the average run, then each seed) ==`)
			local totalTime = 0
			for runNumber = 1, LUCK_RUNS do
				local row = rows[runNumber]
				totalTime += row.length
				local cells = {}
				for _, rarity in RARITIES do
					table.insert(cells, string.format("%s %.1f", string.sub(rarity, 1, 3), row.byRarity[rarity] or 0))
				end
				local variantCells = {}
				for variant, count in row.variants or {} do
					table.insert(variantCells, string.format("%s %.1f", variant, count))
				end
				table.sort(variantCells)
				say(string.format("run %d: %d min, level %.0f; rescues %s; variants %s  (%s)", runNumber, row.length // 60, row.level, table.concat(cells, " "),
					if #variantCells > 0 then table.concat(variantCells, " ") else "-", table.concat(row.lengths, ", ")))
			end
			say(string.format("  %d runs in %.0f min", LUCK_RUNS, totalTime / 60))
		end
		return table.concat(lines, "\n")
	end

	-- The Rhythm Streak (--streak): a 5 and a 10 taps/s player, seeds 1-3, run after run, without and with the streak:
	-- each run's length, deepest level and rescues, the time between rescues by layer, and the first rebirth.
	if only == "streak" then
		local STREAK_RUNS = tonumber(sources.SimRuns) or 6
		local results = {}
		local rates = if tonumber(sources.SimStreakTaps) then { tonumber(sources.SimStreakTaps) } else { 5, 10 }
		for _, rate in rates do
			for _, on in { false, true } do
				streakOn = on
				local rows, pace, firstRebirth = {}, {}, 0
				for seed = 1, SEEDS do
					local data = newSave()
					local rng = seedRng(seed)
					local clock = { uid = 1 }
					for runNumber = 1, STREAK_RUNS do
						local log = playRun(data, { name = "Streak", taps = rate }, rng, clock)
						local row = rows[runNumber] or { length = 0, level = 0, rescues = 0 }
						rows[runNumber] = row
						row.length += log.length / SEEDS
						row.level += log.level / SEEDS
						row.rescues += log.rescues / SEEDS
						if runNumber == 1 then
							firstRebirth += (log.readyAt or log.length) / SEEDS
						end
						for number, layerPace in log.pace do
							local sum = pace[number] or { time = 0, count = 0 }
							pace[number] = sum
							sum.time += layerPace.time
							sum.count += layerPace.count
						end
						if runNumber < STREAK_RUNS then
							rebirth(data)
						end
					end
				end
				results[`{rate}{on}`] = { rows = rows, pace = pace, firstRebirth = firstRebirth }
			end
			local off, with = results[`{rate}false`], results[`{rate}true`]
			say(`== Rhythm Streak: {rate} taps/s, without -> with (seeds 1-{SEEDS}, the average run) ==`)
			say(`first run: the rebirth ready (level {requiredLevel(newSave())}) at {mmss(off.firstRebirth)} -> {mmss(with.firstRebirth)}`)
			local totalOff, totalWith = 0, 0
			for runNumber = 1, STREAK_RUNS do
				local a, b = off.rows[runNumber], with.rows[runNumber]
				totalOff += a.length
				totalWith += b.length
				say(string.format("run %d: %s, level %.0f, %.0f rescues -> %s, level %.0f, %.0f rescues", runNumber,
					mmss(a.length), a.level, a.rescues, mmss(b.length), b.level, b.rescues))
			end
			say(string.format("  %d runs: %.0f min -> %.0f min", STREAK_RUNS, totalOff / 60, totalWith / 60))
			local parts = {}
			for number = 1, #LayerConfig.Layers do
				local a, b = off.pace[number], with.pace[number]
				if a and b and a.count > 0 and b.count > 0 then
					local before, after = a.time / a.count, b.time / b.count
					table.insert(parts, string.format("L%d %.0f s -> %.0f s (%+.0f%%)", number, before, after, (after / before - 1) * 100))
				end
			end
			say("time between rescues by layer (the sled ride included): " .. table.concat(parts, ", "))
		end
		return table.concat(lines, "\n")
	end

	-- 0b. AFK: the buildings only (no taps, no Auto Pick) after 10 minutes of normal play: the final blow is the player's,
	-- so the depth stops while the crystals keep coming.
	local function sayAfk()
		say(`== AFK: 4 taps/s for 10 minutes, then 20 minutes of buildings only (no taps, no Auto Pick){if FINAL_BLOW then "" else " [old rule: buildings rescue]"} ==`)
		for seed = 1, SEEDS do
			local data = newSave()
			local log = playRun(data, { name = "AFK", taps = 4, afkFrom = 600, minutes = 30 }, seedRng(seed), { uid = 1 })
			say(string.format("seed %d: level %d at 10:00 -> level %d at 30:00 (%d rescues while AFK); crystals while AFK %s (%s/min); held on its sliver %s",
				seed, log.afkLevel or 0, log.level, log.rescues - (log.afkRescues or 0), NumberFormat.Short(log.crystalsThisRun - (log.afkCrystals or 0)),
				NumberFormat.Short((log.crystalsThisRun - (log.afkCrystals or 0)) / 20), mmss(log.held)))
		end
	end
	sayAfk()

	-- 1. Every tap speed's first run, three seeds each (the same seeds as the normal player's runs below).
	-- Auto Pick taps 2 a second on top of the player's own; the server takes at most 10 a second (GameConfig.Taps).
	local speeds = {
		{ name = "Relaxed (2 taps/s)", taps = 2 },
		{ name = "Normal (4 taps/s)", taps = 4 },
		{ name = "Normal with Auto Pick (4 + 2 taps/s)", taps = 6 },
		{ name = "Fast (7 taps/s)", taps = 7 },
		{ name = "Capped (10 taps/s, the server's cap)", taps = 10 },
	}
	local rebirthTimes = {}
	for _, scenario in speeds do
		say(`== {scenario.name}, first run, seeds 1-{SEEDS} ==`)
		local times = {}
		local shares = {}
		for seed = 1, SEEDS do
			local data = newSave()
			local log = playRun(data, scenario, seedRng(seed), { uid = 1 })
			say(`-- seed {seed}`)
			sayFirstRun(log)
			sayTools(log)
			sayShare(log)
			table.insert(times, log.readyAt or math.huge)
			say(`held on its sliver for a tap: {mmss(log.held)} of the run`)
			for number, share in log.share do
				local sum = shares[number] or { tool = 0, taps = 0, total = 0 }
				shares[number] = sum
				sum.tool += share.tool / share.total
				sum.taps += share.taps / share.total
				sum.total += 1
			end
		end
		local total = 0
		for _, t in times do
			total += t
		end
		local parts = {}
		for number = 1, #LayerConfig.Layers do
			local sum = shares[number]
			if sum then
				table.insert(parts, `L{number} {pct(sum.taps, sum.total)} (tool {pct(sum.tool, sum.total)})`)
			end
		end
		table.insert(rebirthTimes, { name = scenario.name, average = total / #times, times = times, share = table.concat(parts, ", ") })
	end

	-- 2. The normal player (4 taps/s), three seeds, run after run.
	local RUNS = if only == "first" then 0 else (tonumber(sources.SimRuns) or 10)
	local summary = {}
	local deepest = {}
	local runLogs = {} -- [seed][run] = { rescues, pace = { [layer] = { time, count } }, length }
	local bookPages = {} -- [seed][page] = { run, t (in that run), total (seconds played) }
	local runSeeds = if RUNS > 0 then SEEDS else 0
	for seed = 1, runSeeds do
		local data = newSave()
		local rng = seedRng(seed)
		local clock = { uid = 1, pages = {}, elapsed = 0, run = 1 }
		bookPages[seed] = clock.pages
		deepest[seed] = {}
		say(`== Normal (4 taps/s), seed {seed}, run after run ==`)
		for runNumber = 1, RUNS do
			clock.run = runNumber
			local log = playRun(data, { name = "Normal", taps = 4 }, rng, clock)
			clock.elapsed += log.length
			local layer = LayerConfig.LayerForLevel(log.level, data.MaxLayerOpened)
			table.insert(deepest[seed], `{log.level} ({log.length // 60}m)`)
			runLogs[seed] = runLogs[seed] or {}
			runLogs[seed][runNumber] = { rescues = log.rescues, pace = log.pace, length = log.length }
			say(`-- run {runNumber}: Frost Cores {data.FrostCores}, pets +{math.floor(log.petBonus * 100)}%, {log.length // 60} min, deepest level {log.level} (L{layer.Number}), tool T{log.toolTier}, income {string.format("%.3g", log.income)}/s`)
			if seed == 1 and (runNumber == 1 or runNumber == RUNS) then
				local parts = {}
				for _, sample in log.samples do
					table.insert(parts, string.format("%dm L%d B%s tap%s x%.1f I%s", sample.t // 60, sample.level, NumberFormat.Short(sample.buildingDps),
						NumberFormat.Short(sample.tapDamage), sample.mult, NumberFormat.Short(sample.income)))
				end
				say("each minute: " .. table.concat(parts, "; "))
			end
			if runNumber > 1 then
				sayTools(log)
				sayShare(log)
			end
			for tier, bought in log.tools do
				local row = summary[tier] or {}
				summary[tier] = row
				if not row[seed] then
					row[seed] = { run = runNumber, t = bought.t, level = bought.level }
				end
			end
			if runNumber < RUNS then
				rebirth(data)
			end
		end
	end

	say(`== Time to the first rebirth (level {requiredLevel(newSave())}), first run, the average of seeds 1-3 ==`)
	for _, row in rebirthTimes do
		local cells = {}
		for _, t in row.times do
			table.insert(cells, mmss(t))
		end
		say(string.format("%-40s %s  (%s)", row.name, mmss(row.average), table.concat(cells, ", ")))
	end
	say("== Tap share of damage by layer, first run, the average of seeds 1-3, with Frost Touch (the tool alone) ==")
	for _, row in rebirthTimes do
		say(string.format("%-40s %s", row.name, row.share))
	end
	if RUNS > 0 then
		say("== Deepest level each run (4 taps/s; the run's length) ==")
		for seed = 1, SEEDS do
			say(`seed {seed}: ` .. table.concat(deepest[seed], ", "))
		end
		say("== Rescues each run (4 taps/s; seeds 1 | 2 | 3, the average, and the average minutes per rescue) ==")
		for runNumber = 1, RUNS do
			local cells, total, minutes = {}, 0, 0
			for seed = 1, SEEDS do
				local entry = runLogs[seed] and runLogs[seed][runNumber]
				table.insert(cells, if entry then tostring(entry.rescues) else "-")
				total += if entry then entry.rescues else 0
				minutes += if entry then entry.length / 60 else 0
			end
			say(string.format("run %-2d %s   average %.1f, one every %.2f min", runNumber, table.concat(cells, " | "), total / SEEDS, minutes / math.max(1, total)))
		end
		say("== Time between rescues by layer (4 taps/s, the sled ride included; the three seeds together) ==")
		for _, span in { { "run 1", 1, 1 }, { "runs 2-3", 2, 3 }, { "runs 4+", 4, RUNS } } do
			local parts = {}
			for number = 1, #LayerConfig.Layers do
				local time, count = 0, 0
				for seed = 1, SEEDS do
					for runNumber = span[2], math.min(span[3], RUNS) do
						local entry = runLogs[seed] and runLogs[seed][runNumber]
						local pace = entry and entry.pace[number]
						if pace then
							time += pace.time
							count += pace.count
						end
					end
				end
				if count > 0 then
					table.insert(parts, string.format("L%d %.0f s (%d)", number, time / count, count))
				end
			end
			say(string.format("%-9s %s", span[1], table.concat(parts, ", ")))
		end
		say("== Book pages completed (4 taps/s, seeds 1 | 2 | 3: the run, the minute in it, the hours played in all) ==")
		for _, page in CreatureConfig.Book do
			if CreatureConfig.GetRarity(page.Page) then
				local cells, total, n = {}, 0, 0
				for seed = 1, SEEDS do
					local cell = bookPages[seed] and bookPages[seed][page.Page]
					table.insert(cells, if cell then string.format("run %d %s (%.1f h)", cell.run, mmss(cell.t), cell.total / 3600) else "not in " .. RUNS .. " runs")
					if cell then
						total += cell.total
						n += 1
					end
				end
				say(string.format("%-10s (%d) %s   average %s", page.Page, page.Count, table.concat(cells, " | "), if n == SEEDS then string.format("%.1f h", total / n / 3600) else "-"))
			end
		end
		say("== The tools: first bought (4 taps/s, seeds 1 | 2 | 3) ==")
		for _, tool in UpgradeConfig.Tools do
			local row = summary[tool.Tier]
			local cells = {}
			for seed = 1, SEEDS do
				local cell = row and row[seed]
				table.insert(cells, if cell then `run {cell.run} {mmss(cell.t)} L{cell.level}` else "-")
			end
			say(string.format("T%-2d %-15s dmg %-9s cost %-9s %s", tool.Tier, tool.Name, NumberFormat.Short(tool.TapDamage), NumberFormat.Short(tool.Cost), table.concat(cells, " | ")))
		end
	end
	if only ~= "first" then
		sayTiers()
	end
	return table.concat(lines, "\n")
end
