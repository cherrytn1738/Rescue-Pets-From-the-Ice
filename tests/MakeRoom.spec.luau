-- MakeRoom spec: a full pet inventory never loses a new pet (PetRules.Admit / MakeRoom, PetService.Rescue and Give).
-- Run: python tools/run_specs.py MakeRoom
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
	for _, name in { "BuildingConfig", "CreatureConfig", "LayerConfig", "RebirthConfig", "UpgradeConfig", "MonetizationConfig", "NumberFormat", "LuckConfig", "VariantConfig", "VariantRules", "TitleConfig", "TitleRules", "EconomyRules", "PetRules" } do
		loadPure(name)
	end
	local PetRules, CreatureConfig = modules.PetRules, modules.CreatureConfig
	local SIZE, OVER = CreatureConfig.Pets.InventorySize, CreatureConfig.Pets.OverLimit

	check(SIZE == 50 and OVER == 5 and PetRules.MaxPets() == 55, "50 pets, 5 more allowed when nothing can make room (55)")
	check(CreatureConfig.Pets.WarnAt == 45, "the warning starts at 45 pets")

	local function pet(uid, id, extra)
		local entry = { Uid = uid, CreatureId = id, Golden = false }
		for key, value in extra or {} do
			entry[key] = value
		end
		return entry
	end
	-- n pets: fill(n, creature, extra) -> a list with uids f1..fn
	local function fill(count, id, extra)
		local list = {}
		for index = 1, count do
			table.insert(list, pet("f" .. index, id, extra))
		end
		return list
	end

	-- Room left: just add.
	check(PetRules.Admit(fill(SIZE - 1, "SnowBunny"), {}, "SnowBunny") == "Add", "49 pets: the new one simply joins")

	-- A Common replaced by a Mythic: the weakest goes, lowest rarity first.
	local full = fill(SIZE - 2, "SealPup") -- Uncommon
	table.insert(full, pet("bunny", "SnowBunny")) -- Common
	table.insert(full, pet("yeti", "MiniYeti")) -- Epic
	local verdict, uid = PetRules.Admit(full, {}, "AuroraFox")
	check(verdict == "Replace" and uid == "bunny", "a full inventory and a Mythic: the Common makes room (lowest rarity first)")
	check(PetRules.MakeRoom(full, {}, "AuroraFox") == "bunny", "MakeRoom names the same pet")

	-- A locked or equipped pet is never removed.
	full[SIZE - 1].Locked = true -- the bunny
	verdict, uid = PetRules.Admit(full, {}, "AuroraFox")
	check(verdict == "Replace" and uid ~= "bunny" and string.sub(uid, 1, 1) == "f", "a locked Common is skipped: an Uncommon makes room instead")
	local onlyBunnies = fill(SIZE, "SnowBunny", { Locked = true })
	onlyBunnies[7].Locked = nil
	check(PetRules.MakeRoom(onlyBunnies, { "f7" }, "AuroraFox") == nil, "an equipped pet is never removed")
	check(PetRules.MakeRoom(onlyBunnies, {}, "AuroraFox") == "f7", "...but once unequipped it can make room")

	-- A Golden pet is never removed.
	local golden = fill(SIZE, "SnowBunny", { Golden = true })
	check(PetRules.MakeRoom(golden, {}, "AuroraFox") == nil, "a Golden pet is never removed")

	-- A rarer pet is never removed for a commoner one.
	local rares = fill(SIZE, "PolarBearCub") -- Rare
	check(PetRules.MakeRoom(rares, {}, "SnowBunny") == nil, "a Common never pushes out a Rare")
	check(PetRules.MakeRoom(rares, {}, "SealPup") == nil, "...nor does an Uncommon")
	check(PetRules.MakeRoom(rares, {}, "PolarBearCub") ~= nil, "the same rarity can make room")
	check(PetRules.MakeRoom(rares, {}, "Nonsense") == nil, "an unknown creature makes no room")
	local mixedRarities = fill(SIZE - 1, "PolarBearCub")
	table.insert(mixedRarities, pet("epic", "MiniYeti"))
	check(PetRules.MakeRoom(mixedRarities, {}, "IceWolfPup") ~= "epic", "an Epic makes room among Rares by removing a Rare, not the Epic")

	-- The 5-over allowance: nothing removable, the new pet still joins, up to 55.
	local locked = fill(SIZE, "SnowBunny", { Locked = true })
	for count = SIZE, SIZE + OVER - 1 do
		check(PetRules.Admit(locked, {}, "SnowBunny") == "Add", `{count} pets, all locked: the new one joins anyway`)
		table.insert(locked, pet("over" .. count, "SnowBunny", { Locked = true }))
	end
	check(#locked == PetRules.MaxPets() and PetRules.Admit(locked, {}, "AuroraFox") == "Full", "55 pets, none removable: Full (the block waits, the door stays closed)")
	locked[1].Locked = nil
	verdict, uid = PetRules.Admit(locked, {}, "AuroraFox")
	check(verdict == "Replace" and uid == "f1", "at 55 a pet that can make room still does")

	-- PetService against a fake save ------------------------------------------------------------------
	local save
	local events = {}
	modules.GameEvent = { FireClient = function(_, _, kind, payload)
		table.insert(events, { kind = kind, payload = payload })
	end }
	local fakePlayer = { Name = "Tester", UserId = 7, Parent = true, SetAttribute = function() end }
	local server = {
		GamePasses = { Owns = function()
			return false
		end, OnChanged = function() end },
		PlayerData = { Edit = function()
			return save
		end, Publish = function() end, MarkImportant = function() end, OnLoaded = function() end },
	}
	local guid = 0
	local chunk = assert(loadstring(sources.PetService, "PetService"))
	setfenv(chunk, setmetatable({
		game = { GetService = function(_, name)
			if name == "ReplicatedStorage" then
				return modules
			elseif name == "HttpService" then
				return {
					GenerateGUID = function()
						guid += 1
						return "guid-" .. guid
					end,
					JSONEncode = function(_, value)
						return game:GetService("HttpService"):JSONEncode(value)
					end,
				}
			end
			return { PlayerRemoving = { Connect = function() end } }
		end },
		script = { Parent = server },
		require = function(module)
			return module
		end,
		print = function() end,
		task = { spawn = function() end, delay = function() end },
	}, { __index = getfenv(1) }))
	local PetService = chunk()
	local function freshSave(pets, equipped)
		save = {
			Pets = pets, Equipped = equipped or {}, BookSeen = {}, BookGolden = {}, BookNew = {},
			Rebirths = 0, CreaturesRescued = 0, TutorialStep = 5, Settings = { AutoEquip = false },
		}
		table.clear(events)
		return save
	end
	local function owns(id)
		for _, entry in save.Pets do
			if entry.CreatureId == id then
				return entry
			end
		end
		return nil
	end

	-- A rescue into a full inventory: a Common makes room for a Mythic, the toast is sent.
	local pets = fill(SIZE - 1, "PolarBearCub")
	table.insert(pets, pet("bunny", "SnowBunny"))
	freshSave(pets, { "f1" })
	local whale = PetService.Rescue(fakePlayer, save, "SpiritWhale")
	check(whale and #save.Pets == SIZE and owns("SpiritWhale") and not owns("SnowBunny"), "rescue: the Mythic joins and the Common is gone, still 50 pets")
	check(save.BookSeen.SpiritWhale == 1 and save.CreaturesRescued == 1, "...the Book and the rescue count as always")
	check(#events == 1 and events[1].kind == "MadeRoom" and events[1].payload.Removed == "SnowBunny" and events[1].payload.Added == "SpiritWhale",
		"...and the client hears MadeRoom (Snow Bunny -> Glacier Titan) for the toast")
	check(save.Equipped[1] == "f1", "...the equipped pet is untouched")

	-- The bought Mythic Block case: its Mythic is never lost, whatever the inventory holds.
	local guarded = fill(SIZE - 1, "SnowBunny", { Locked = true })
	table.insert(guarded, pet("gold", "SealPup", { Golden = true }))
	freshSave(guarded)
	local bought = PetService.Rescue(fakePlayer, save, "AuroraFox")
	check(bought and #save.Pets == SIZE + 1 and owns("AuroraFox") and #events == 0,
		"a bought Mythic Block with everything locked or Golden: the Mythic joins over the limit (51), nothing removed")
	check(PetService.HasRoom(save, "AuroraFox"), "...and there's room for more, up to 55")
	check(PetRules.MakeRoom(save.Pets, {}, "SpiritWhale") == owns("AuroraFox").Uid, "(an unlocked Mythic can make room for another Mythic: same rarity)")
	owns("AuroraFox").Locked = true
	for index = #save.Pets + 1, PetRules.MaxPets() do
		table.insert(save.Pets, pet("extra" .. index, "SnowBunny", { Locked = true }))
	end
	check(not PetService.HasRoom(save, "SpiritWhale"), "at 55 with nothing removable there's no room: IceBlockService holds the block, nothing is lost")
	check(PetService.Rescue(fakePlayer, save, "SpiritWhale") == nil and #save.Pets == PetRules.MaxPets(), "...a rescue past that adds nothing (the save never holds 56)")
	save.Pets[1].Locked = nil
	check(PetService.HasRoom(save, "SpiritWhale"), "unlocking one pet makes room again")

	-- Give (the advent calendar's pet door): the same rules, a Golden pet too.
	freshSave(fill(SIZE, "SnowBunny"))
	check(PetService.Give(fakePlayer, "GingerbreadPenguin", true) and #save.Pets == SIZE and owns("GingerbreadPenguin").Golden == true,
		"an advent pet into a full inventory: a Snow Bunny makes room for the Golden Gingerbread Penguin")
	check(events[1] and events[1].kind == "MadeRoom" and events[1].payload.Golden == true, "...the toast names it Golden")
	freshSave(fill(SIZE, "PolarBearCub"))
	check(PetService.Give(fakePlayer, "SnowBunny", false) and #save.Pets == SIZE + 1 and #events == 0,
		"a Common given to a full inventory of Rares joins over the limit (no Rare removed)")
	freshSave(fill(PetRules.MaxPets(), "SnowBunny", { Locked = true }))
	check(not PetService.Give(fakePlayer, "SnowBunny", false) and #save.Pets == PetRules.MaxPets() and save.BookSeen.SnowBunny == nil,
		"past the allowance Give refuses and changes nothing (the advent door stays closed)")


	-- The Pets window's requests as an exploiter would send them (PetService.Handle: the PetRequest remote) -------------
	freshSave(fill(10, "SnowBunny"), { "f1" })
	local Http = game:GetService("HttpService")
	local function ask(action, argument)
		task.wait(0.16) -- (past the request gap)
		return PetService.Handle(fakePlayer, action, argument)
	end
	local untouched = Http:JSONEncode(save)
	for _, action in { 123, false, {}, "Handle", "Publish", "__index", "Rescue", "Give" } do
		check(ask(action).message == "Unknown request.", "an unknown request (" .. tostring(action) .. ") is refused")
	end
	check(not ask("Equip", "someone-elses-uid").ok and not ask("Equip", { "f2" }).ok and not ask("Equip", 5).ok,
		"equipping a pet you don't own, or not by its uid, is refused")
	check(not ask("Unequip", "f2").ok and not ask("Lock", "someone-elses-uid").ok and not ask("Lock", {}).ok,
		"unequipping a pet that isn't equipped, or locking another player's pet, is refused")
	local tooMany = {}
	for index = 1, 61 do
		tooMany[index] = "f" .. index
	end
	check(not ask("Delete", tooMany).ok and not ask("Delete", { "f2", "f2" }).ok and not ask("Delete", { a = "f2" }).ok
		and not ask("Delete", { string.rep("x", 65) }).ok and not ask("Delete", "f2").ok,
		"Delete: more than 60, a repeat, a dictionary, an over-long uid or a bare string: refused")
	check(not ask("Delete", { "f2", "someone-elses-uid" }).ok and #save.Pets == 10, "a list with one pet you don't own deletes nothing at all")
	check(not ask("DeleteBelow", "Nope").ok and not ask("DeleteBelow", 3).ok and not ask("DeleteBelow", "Common").ok,
		"DeleteBelow: an unknown rarity, a number, or Common (nothing is below it): refused")
	check(not ask("CombineGolden", {}).ok and not ask("CombineGolden", "someone-elses-uid").ok, "CombineGolden with junk is refused")
	check(not ask("MarkSeen", { a = "SnowBunny" }).ok and not ask("MarkSeen", tooMany).ok and not ask("MarkSeen", "SnowBunny").ok,
		"MarkSeen: a dictionary, over 60 ids or a string: refused")
	check(Http:JSONEncode(save) == untouched, "none of those requests changed the save")
	local slow = 0
	for _ = 1, 10 do
		if PetService.Handle(fakePlayer, "Lock", "f3").message == "Slow down a little." then
			slow += 1
		end
	end
	check(slow >= 9, "a burst of requests: all but the first are refused (" .. slow .. " of 10)")

	return passed
end
