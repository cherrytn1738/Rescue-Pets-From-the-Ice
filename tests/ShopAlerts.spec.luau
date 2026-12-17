-- ShopAlerts spec: ShopAlertRules, when BUILD and UPGRADES wear the "!" (something new and affordable, cleared by
-- opening the window, back only for something newer) and when REBIRTH nudges (ready, nothing affordable).
-- Run: python tools/run_specs.py ShopAlerts
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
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
	for _, name in { "BuildingConfig", "CreatureConfig", "LayerConfig", "RebirthConfig", "UpgradeConfig", "NumberFormat", "VariantConfig", "VariantRules",
		"EconomyRules", "ShopAlertRules" } do
		loadPure(name)
	end
	local S, BuildingConfig, UpgradeConfig, RebirthConfig = modules.ShopAlertRules, modules.BuildingConfig, modules.UpgradeConfig, modules.RebirthConfig
	local post, lamp = BuildingConfig.Get("IcePickPost"), BuildingConfig.Get("HeatLamp")

	local function save(crystals, buildings, upgrades, level)
		return { Crystals = crystals, Buildings = buildings or {}, Upgrades = upgrades or {}, BlockLevel = level or 1, CrystalsThisRun = 0 }
	end
	local function count(keys)
		local n = 0
		for _ in keys do
			n += 1
		end
		return n
	end

	-- BUILD: a building not owned yet, once its first copy is affordable
	check(count(S.Keys(save(0), "Build")) == 0, "no crystals: nothing to build")
	local fresh = save(post.BaseCost)
	local keys = S.Keys(fresh, "Build")
	check(keys["New:IcePickPost"] and count(keys) == 1, "the Ice Pick Post's price in hand: BUILD has something new")
	check(not S.Keys(save(post.BaseCost - 0.01), "Build")["New:IcePickPost"], "...not a crystal short of it")
	-- owned buildings: only the next station tier, at the real prices of the copies still missing
	local owned = save(1e9, { IcePickPost = 3 })
	local missing = BuildingConfig.CostOfNext(post, 3, 7)
	check(S.Keys(save(missing, { IcePickPost = 3 }), "Build")["Tier:IcePickPost:10"], "enough for the copies up to 10: the next station tier is new")
	check(not S.Keys(save(missing - 1, { IcePickPost = 3 }), "Build")["Tier:IcePickPost:10"], "...one crystal short: not yet")
	check(not S.Keys(owned, "Build")["Tier:IcePickPost:25"], "only the NEXT tier counts")
	check(not S.Keys(save(post.BaseCost * 5, { IcePickPost = 1 }), "Build")["New:IcePickPost"], "another copy of an owned building isn't new")
	check(S.Keys(save(lamp.BaseCost, { IcePickPost = 1 }), "Build")["New:HeatLamp"], "the next building up is")

	-- UPGRADES: an unlocked upgrade the crystals pay for
	local hammer = UpgradeConfig.Get("Tool2")
	check(S.Keys(save(hammer.Cost), "Upgrades").Tool2, "the Stone Hammer's price in hand: UPGRADES has something new")
	check(not S.Keys(save(hammer.Cost, nil, { "Tool2" }), "Upgrades").Tool2, "...not once it's owned")
	check(not S.Keys(save(hammer.Cost - 0.01), "Upgrades").Tool2, "...nor a crystal short")
	local locked = nil
	for _, tool in UpgradeConfig.Tools do
		if tool.UnlockLevel and tool.UnlockLevel > 1 then
			locked = locked or tool
		end
	end
	if locked then
		local before = {}
		for tier = 2, locked.Tier - 1 do
			table.insert(before, "Tool" .. tier)
		end
		local rich = save(1e15, nil, before, locked.UnlockLevel - 1)
		check(not S.Keys(rich, "Upgrades")["Tool" .. locked.Tier], `a tool waiting for level {locked.UnlockLevel} doesn't light UPGRADES, whatever the crystals`)
		rich.BlockLevel = locked.UnlockLevel
		check(S.Keys(rich, "Upgrades")["Tool" .. locked.Tier], "...it does at that level")
	end

	-- the seen set: opening the window clears the "!", only something newer brings it back
	local seen = {}
	keys = S.Keys(save(post.BaseCost), "Build")
	check(S.Fresh(keys, seen), "something new: the '!' shows")
	S.See(keys, seen)
	check(not S.Fresh(keys, seen), "opened: the '!' goes")
	check(not S.Fresh(S.Keys(save(post.BaseCost * 1.5), "Build"), seen), "more crystals but nothing newer: it stays away")
	check(not S.Fresh(S.Keys(save(0), "Build"), seen) and not S.Fresh(S.Keys(save(post.BaseCost), "Build"), seen),
		"spent, then affordable again: still seen, still quiet")
	check(S.Fresh(S.Keys(save(lamp.BaseCost), "Build"), seen), "the Heat Lamp becomes affordable: the '!' is back")
	check(not S.Fresh({}, seen) and count(S.Keys(nil, "Build")) == 0, "no data, no '!'")

	-- the rebirth nudge: ready, and no "!" on BUILD or UPGRADES (more copies of a building don't hold it back)
	check(S.Nudge(true, false) and not S.Nudge(false, false), "ready with nothing new waiting: the nudge; not ready: none")
	check(not S.Nudge(true, true), "a new building or upgrade waiting behind its '!': no nudge yet")
	local rich = save(1)
	rich.CrystalsThisRun = 8 * RebirthConfig.CrystalsPerCoreUnit -- (2 Frost Cores from the cube root)
	check(math.abs(S.RebirthGain(rich) - (RebirthConfig.CoresPerRebirth + 2) * RebirthConfig.FrostCoreBonus) < 1e-9,
		"the gain: the cores a rebirth gives (the flat ones and the cube root's) x the bonus per core")
	check(math.abs(S.RebirthGain(save(1)) - RebirthConfig.CoresPerRebirth * RebirthConfig.FrostCoreBonus) < 1e-9,
		"no crystals yet: the flat cores' gain (+30%)")
	check(S.RebirthGain(nil) == nil, "no data: no gain to show")
	check(S.GainText(0.35) == "+35%" and S.GainText(16.7) == "+1,670%" and S.GainText(125) == "+12.5K%",
		"the gain's text: whole percents, commas, short past 9,999%")

	-- the nudge over time: one chime a run, stopped by opening Rebirth, paused by a new "!" on BUILD or UPGRADES
	local state = {}
	local broke = save(post.BaseCost * 10, { IcePickPost = 1 }) -- (copies to buy don't matter)
	broke.Rebirths = 0
	local show, chime = S.StepNudge(state, broke, true, false, false)
	check(show and chime, "ready with nothing new waiting, though a copy is affordable: the tile pulses and the chime plays")
	show, chime = S.StepNudge(state, broke, true, false)
	check(show and not chime, "...the next frame: still pulsing, no second chime")
	show = S.StepNudge(state, broke, true, false, true)
	check(not show, "a new '!' on BUILD or UPGRADES: the pulse stops")
	show, chime = S.StepNudge(state, broke, true, false, false)
	check(show and not chime, "...the '!' seen: it pulses again, still no chime")
	show = S.StepNudge(state, broke, true, true)
	check(not show, "the Rebirth window open: no pulse")
	show = S.StepNudge(state, broke, true, false)
	check(not show, "...and not again this run once it was opened while ready")
	check(not S.StepNudge({}, broke, false, false), "not ready: no nudge")
	local nextRun = save(1)
	nextRun.Rebirths = 1
	show, chime = S.StepNudge(state, nextRun, true, false)
	check(show and chime, "the next run: the nudge and its chime once more")
	local early = {}
	S.StepNudge(early, broke, false, true)
	show = S.StepNudge(early, broke, true, false)
	check(show, "opening Rebirth before it was ready doesn't dismiss the nudge")

	return passed
end
