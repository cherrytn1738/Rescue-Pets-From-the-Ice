-- ContentVersion spec: the ids a save can hold (creatures, holiday creatures, buildings, upgrades and tools, exclusive
-- tools, variants, titles) are pinned to GameConfig.SaveContentVersion. A save records the version that wrote it, and a
-- server with a lower one refuses to load it (PlayerData), so an old server still running after an update can't drop a
-- player's new pets. When an id is added this spec fails until the version is bumped and its line added to KNOWN.
-- Run: python tools/run_specs.py ContentVersion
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
	for _, name in { "GameConfig", "BuildingConfig", "CreatureConfig", "LayerConfig", "UpgradeConfig", "VariantConfig", "TitleConfig" } do
		loadPure(name)
	end

	-- Every saved id, sorted, as one text; and its FNV-1a hash.
	local ids = {}
	local function add(kind, list)
		for _, entry in list do
			table.insert(ids, kind .. ":" .. tostring(entry.Id))
		end
	end
	add("Creature", modules.CreatureConfig.Creatures)
	add("Creature", modules.CreatureConfig.HolidayCreatures)
	add("Building", modules.BuildingConfig.Buildings)
	add("Upgrade", modules.UpgradeConfig.Upgrades)
	add("Exclusive", modules.UpgradeConfig.ExclusiveTools)
	add("Variant", modules.VariantConfig.Variants)
	add("Title", modules.TitleConfig.Titles)
	table.sort(ids)
	local text = table.concat(ids, "\n")
	local hash = 2166136261
	for i = 1, #text do
		hash = bit32.bxor(hash, string.byte(text, i))
		hash = (hash * 16777619) % 4294967296
	end

	-- The ids each content version knew: { count, hash }. Add a line when you bump GameConfig.SaveContentVersion.
	local KNOWN = {
		[1] = { Count = 162, Hash = 3220222056 }, -- (2026-12-11: 24 creatures, 8 buildings, the upgrades and tools, 2 exclusive tools, 8 variants, 53 titles)
	}
	local version = modules.GameConfig.SaveContentVersion
	check(type(version) == "number" and version % 1 == 0 and version >= 1, "GameConfig.SaveContentVersion is a whole number from 1")
	local known = KNOWN[version]
	check(known ~= nil, `content version {version} has no line in KNOWN: add [{version}] = \{ Count = {#ids}, Hash = {hash} \}`)
	check(known.Count == #ids and known.Hash == hash,
		`the saved ids changed ({#ids} ids, hash {hash}, against {known.Count} and {known.Hash}): bump GameConfig.SaveContentVersion `
			.. `to {version + 1} and add [{version + 1}] = \{ Count = {#ids}, Hash = {hash} \} to KNOWN (an old server must not load the new saves)`)
	for older in KNOWN do
		check(older <= version, `KNOWN has a line for version {older}, past GameConfig.SaveContentVersion ({version})`)
	end
	return passed
end
