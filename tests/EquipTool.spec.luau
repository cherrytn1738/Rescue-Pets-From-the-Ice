-- EquipTool spec: choosing which owned tool you hold (EconomyRules.ToolTier / OwnsTool / CanEquipTool / ToolBought,
-- PickService.Equip, the Tools tab). The held tool is the tool for everything, tap damage included; a choice you don't
-- own falls back to your best (a rebirth resets the tools); buying a tool puts it in your hand.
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
	for _, name in { "BuildingConfig", "CreatureConfig", "LayerConfig", "RebirthConfig", "UpgradeConfig", "GameConfig", "NumberFormat", "LuckConfig", "VariantConfig", "VariantRules", "TitleConfig", "TitleRules", "EconomyRules" } do
		loadPure(name)
	end
	local R, UpgradeConfig, RebirthConfig = modules.EconomyRules, modules.UpgradeConfig, modules.RebirthConfig

	local function save(upTo, equipped)
		local upgrades = {}
		for tier = 2, upTo do
			table.insert(upgrades, "Tool" .. tier)
		end
		return { Crystals = 0, Upgrades = upgrades, Buildings = {}, EquippedTool = equipped, Pets = {}, Equipped = {}, BookSeen = {},
			BookGolden = {}, FrostCores = 0, Rebirths = 0 }
	end

	-- Owned: the Wooden Pick always, the others once bought this run; nothing but a whole tier counts
	local data = save(12)
	check(R.OwnsTool(data, 1) and R.OwnsTool(data, 7) and R.OwnsTool(data, 12), "the tools bought this run (and the Wooden Pick) are owned")
	check(not R.OwnsTool(data, 13) and not R.OwnsTool(data, 18), "later tools aren't")
	for _, bad in { 0, 19, -3, 2.5, "5", true, 0 / 0, math.huge } do
		check(not R.OwnsTool(data, bad) and not R.CanEquipTool(data, bad), "a tier that isn't a whole tool tier is refused: " .. tostring(bad))
	end
	check(R.CanEquipTool(data, 3) == true, "an owned tool can be equipped")
	local ok, reason = R.CanEquipTool(data, 14)
	check(not ok and type(reason) == "string", "a tool not owned can't, with a reason")

	-- The held tool: the choice while owned, else the best; the best ignores the choice
	check(R.ToolTier(save(12)) == 12 and R.BestToolTier(save(12)) == 12, "no choice: the best owned is held")
	check(R.ToolTier(save(12, 5)) == 5 and R.BestToolTier(save(12, 5)) == 12, "a choice: that tool is held, the best is still the best")
	check(R.ToolTier(save(12, 1)) == 1, "the Wooden Pick can be held")

	-- Damage follows the held tool (taps and Auto Pick both use TapDamage); Frost Touch still adds on top
	check(R.TapDamage(save(12, 5)) == UpgradeConfig.Tools[5].TapDamage, "tap damage is the held tool's, not the best one's")
	check(R.TapDamage(save(12)) == UpgradeConfig.Tools[12].TapDamage, "...and the best one's when it's held")
	local touched = save(12, 5)
	table.insert(touched.Upgrades, "FrostTouch1")
	touched.Buildings = { IcePickPost = 50, WreckingCrane = 1 }
	check(R.TapDamage(touched) > UpgradeConfig.Tools[5].TapDamage
		and math.abs(R.TapDamage(touched) - (UpgradeConfig.Tools[5].TapDamage + R.FrostTouchShare(touched) * R.TotalBuildingDps(touched))) < 1e-6,
		"Frost Touch adds its share of building damage on top of the held tool's")

	-- A rebirth resets the tools: a choice from the last run falls back to the best owned (the Wooden Pick)
	check(table.find(RebirthConfig.ResetOnRebirth, "Upgrades") ~= nil, "a rebirth resets the upgrades (the tools)")
	local reborn = save(12, 9)
	reborn.Upgrades = {}
	check(R.ToolTier(reborn) == 1, "after a rebirth the old choice isn't owned: the Wooden Pick is held")
	table.insert(reborn.Upgrades, "Tool2")
	check(R.ToolTier(reborn) == 2, "...and the best owned as the run goes on")

	-- Buying a tool equips it: the choice clears, so the new best is held
	local buying = save(12, 4)
	table.insert(buying.Upgrades, "Tool13")
	R.ToolBought(buying)
	check(buying.EquippedTool == nil and R.ToolTier(buying) == 13, "buying a tool puts it in your hand")

	-- The server and the window use these rules
	local shop, pick, window = sources.ShopService, sources.PickService, sources.UpgradesWindow
	check(shop ~= nil and string.find(shop, "EconomyRules.ToolBought(data)", 1, true) ~= nil, "ShopService equips a tool when it's bought")
	check(pick ~= nil and string.find(pick, "EconomyRules.CanEquipTool(data, tier)", 1, true) ~= nil
		and string.find(pick, "EQUIP_COOLDOWN", 1, true) ~= nil, "PickService checks the tier is owned and rate-limits the swap")
	check(string.find(pick, "EconomyRules.ToolTier(data)", 1, true) ~= nil, "the tool in the hand is the held tier")
	check(window ~= nil and string.find(window, "EquipTool", 1, true) ~= nil and string.find(window, "\"Equipped\"", 1, true) ~= nil,
		"the Tools tab has Equip buttons and shows the one held")

	return passed
end
