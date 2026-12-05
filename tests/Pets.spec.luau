-- Pets spec: PetRules (slots, Equip Best, Golden combine), the Creature Book pages (EconomyRules), the
-- ice looks, and PetService's requests against a fake save. Run: python tools/run_specs.py Pets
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
	for _, name in { "BuildingConfig", "CreatureConfig", "LayerConfig", "RebirthConfig", "UpgradeConfig", "MonetizationConfig", "NumberFormat", "LuckConfig", "VariantConfig", "VariantRules", "TitleConfig", "TitleRules", "EconomyRules", "PetRules", "IceLooks" } do
		loadPure(name)
	end
	local PetRules, R, CreatureConfig, IceLooks = modules.PetRules, modules.EconomyRules, modules.CreatureConfig, modules.IceLooks

	-- Slots: 1, +1 at rebirth 3, 6 and 10, plus passes, at most 7
	check(PetRules.Slots(0, 0) == 1, "one slot at the start")
	check(PetRules.Slots(2, 0) == 1 and PetRules.Slots(3, 0) == 2, "the 2nd slot at rebirth 3")
	check(PetRules.Slots(6, 0) == 3 and PetRules.Slots(10, 0) == 4, "the 3rd at rebirth 6, the 4th at rebirth 10")
	check(PetRules.Slots(0, 3) == 4 and PetRules.Slots(10, 3) == 7, "both passes add 3; the maximum is 7")
	check(PetRules.Slots(50, 9) == CreatureConfig.Pets.MaxEquipSlots, "never more than the maximum")

	local function pet(uid, id, golden)
		return { Uid = uid, CreatureId = id, Golden = golden == true }
	end
	local pets = { pet("a", "SnowBunny"), pet("b", "MiniYeti"), pet("c", "SealPup"), pet("d", "SnowBunny", true), pet("e", "AuroraFox") }
	local best = PetRules.Best(pets, 3)
	check(#best == 3 and best[1] == "e" and best[2] == "b" and best[3] == "c", "Equip Best: the three biggest bonuses (Mythic, Epic, Uncommon)")
	check(PetRules.Sorted(pets)[5].Uid == "a", "the inventory sorts best first")

	-- Golden combine: 5 of the same creature, not Golden; unequipped copies first
	local five = { pet("1", "SealPup"), pet("2", "SealPup"), pet("3", "SealPup"), pet("4", "SealPup"), pet("5", "SealPup"), pet("6", "SealPup"), pet("g", "SealPup", true) }
	local group = PetRules.CombineGroup(five, "1", { "2" })
	check(group and #group == 5 and group[1] == "1", "five Seal Pups combine")
	check(group and not table.find(group, "2") and not table.find(group, "g"), "...leaving the equipped one and never using a Golden")
	check(PetRules.CombineGroup(five, "g", {}) == nil, "a Golden pet can't be combined again")
	check(PetRules.CombineGroup({ pet("1", "SealPup"), pet("2", "SealPup") }, "1", {}) == nil, "two copies aren't enough")
	local withLocked = table.clone(five)
	withLocked[3] = { Uid = "3", CreatureId = "SealPup", Golden = false, Locked = true }
	local lockedGroup = PetRules.CombineGroup(withLocked, "1", {})
	check(lockedGroup and not table.find(lockedGroup, "3"), "a combine never uses a locked copy")
	check(PetRules.CombineGroup(withLocked, "3", {}) == nil, "...and a locked pet can't be combined")

	-- The Golden nudge (the "!" on PETS, the "Golden ready" sticker): five unlocked, non-Golden copies of one creature
	local function copies(id, count, extra)
		local list = {}
		for i = 1, count do
			table.insert(list, pet(id .. i, id))
		end
		for _, p in extra or {} do
			table.insert(list, p)
		end
		return list
	end
	check(next(PetRules.GoldenReady({})) == nil and next(PetRules.GoldenReady(copies("SealPup", 4))) == nil, "four copies: not ready")
	local ready = PetRules.GoldenReady(copies("SealPup", 5))
	check(ready["SealPup:Normal"] ~= nil and string.match(ready["SealPup:Normal"], "^SealPup%d$") ~= nil, "five copies: ready, on one of them")
	local four = copies("SealPup", 4, { pet("g", "SealPup", true) })
	check(next(PetRules.GoldenReady(four)) == nil, "a Golden copy doesn't count")
	local lockedOne = copies("SealPup", 5)
	lockedOne[5].Locked = true
	check(next(PetRules.GoldenReady(lockedOne)) == nil, "a locked copy doesn't count (locking one is how to keep the five)")
	local twoKinds = copies("SealPup", 5, copies("SnowBunny", 6))
	local both = PetRules.GoldenReady(twoKinds)
	check(both["SealPup:Normal"] and both["SnowBunny:Normal"], "every creature with five is ready")
	-- the rule is the combine's own: ready exactly when some copy's CombineGroup exists (equipped copies included)
	for _, case in { { copies("SealPup", 5), { "SealPup1", "SealPup2" } }, { four, {} }, { lockedOne, { "SealPup3" } }, { twoKinds, {} } } do
		local list, equipped = case[1], case[2]
		local readyNow = PetRules.GoldenReady(list)
		for _, p in list do
			local canCombine = PetRules.CombineGroup(list, p.Uid, equipped) ~= nil
			check(canCombine == (readyNow[PetRules.KindOf(p)] ~= nil and not p.Golden and not p.Locked),
				`{p.Uid}: ready only when its combine would work`)
		end
	end
	-- ...and the sticker goes on the first copy in display order
	local firstShown
	for _, p in PetRules.Sorted(twoKinds) do
		if p.CreatureId == "SnowBunny" then
			firstShown = firstShown or p.Uid
		end
	end
	check(both["SnowBunny:Normal"] == firstShown, "the sticker is on the first copy the window shows")
	-- variants: five of the same creature AND variant
	local mixedVariants = copies("SealPup", 4)
	table.insert(mixedVariants, { Uid = "fx", CreatureId = "SealPup", Golden = false, Variant = "Frosted" })
	check(next(PetRules.GoldenReady(mixedVariants)) == nil and PetRules.CombineGroup(mixedVariants, "fx", {}) == nil,
		"four Normal and one Frosted Seal Pup: no combine (the variant must match)")
	local frosted = copies("SealPup", 5)
	for _, p in frosted do
		p.Variant = "Frosted"
	end
	check(PetRules.GoldenReady(frosted)["SealPup:Frosted"] ~= nil and PetRules.CombineGroup(frosted, frosted[1].Uid, {}) ~= nil,
		"five Frosted Seal Pups combine")
	-- protected variants (Crystal and up): never deleted below a rarity or removed for room; Frosted is like Normal
	local kept = { { Uid = "cr", CreatureId = "SnowBunny", Golden = false, Variant = "Crystal" }, { Uid = "fr", CreatureId = "SnowBunny", Golden = false, Variant = "Frosted" } }
	local below = PetRules.BelowRarity(kept, "Rare", {})
	check(#below == 1 and below[1] == "fr", "Delete all below keeps a Crystal pet, takes a Frosted one")
	-- the variant multiplies the bonus, Golden doubles on top (a Frosted Seal Pup: 12% x 1.5 = 18%)
	local base = R.PetBonusOf({ CreatureId = "SealPup" })
	check(math.abs(R.PetBonusOf({ CreatureId = "SealPup", Variant = "Frosted" }) - base * 1.5) < 1e-9, "a Frosted pet: x1.5 bonus")
	check(math.abs(R.PetBonusOf({ CreatureId = "SealPup", Variant = "Celestial", Golden = true }) - base * 10 * 2) < 1e-9, "Celestial x10, Golden doubles on top")
	check(R.PetBonusOf({ CreatureId = "SealPup", Variant = "Nope" }) == base, "an unknown variant counts as Normal")

	-- Delete all below a rarity: skips locked, equipped and Golden pets
	local mixed = {
		pet("c1", "SnowBunny"), pet("c2", "SnowBunny"), { Uid = "c3", CreatureId = "SnowBunny", Golden = false, Locked = true },
		pet("c4", "SnowBunny", true), pet("c5", "SnowBunny"), pet("u1", "SealPup"), pet("e1", "MiniYeti"), pet("m1", "AuroraFox"),
	}
	local belowUncommon = PetRules.BelowRarity(mixed, "Uncommon", { "c5" })
	check(#belowUncommon == 2 and table.find(belowUncommon, "c1") and table.find(belowUncommon, "c2"),
		"below Uncommon: the Commons, but not the locked, Golden or equipped one")
	local belowMythic = PetRules.BelowRarity(mixed, "Mythic", {})
	check(#belowMythic == 5 and not table.find(belowMythic, "m1") and not table.find(belowMythic, "c3") and not table.find(belowMythic, "c4"),
		"below Mythic: everything else that isn't locked or Golden")
	check(#PetRules.BelowRarity(mixed, "Common", {}) == 0 and #PetRules.BelowRarity(mixed, "Nonsense", {}) == 0, "nothing is below Common, or an unknown rarity")
	check(PetRules.SameSet({ "a", "b" }, { "b", "a" }) and not PetRules.SameSet({ "a" }, { "a", "b" }) and not PetRules.SameSet({ "a", "c" }, { "a", "b" }),
		"SameSet compares uid lists as sets")

	-- Creature Book pages and rewards
	local data = { Pets = {}, Equipped = {}, BookSeen = {}, BookGolden = {}, Upgrades = {}, Buildings = {}, FrostCores = 0 }
	check(R.BookCompletion(data) == 0, "an empty book is 0% complete")
	local pages = R.BookPages(data)
	check(#pages == 7 and pages[7].Page == "Golden" and pages[7].Count == 22, "seven pages: six rarities and Golden (all 22)")
	for _, creature in CreatureConfig.Creatures do
		if creature.Rarity == "Rare" then
			data.BookSeen[creature.Id] = 1
		end
	end
	check(math.abs(R.BookBonus(data) - 0.10) < 1e-9, "a complete Rare page gives +10%")
	check(math.abs(R.BookCompletion(data) - 5 / 44) < 1e-9, "the book's completion counts every entry on every page (5 of 44)")
	check(CreatureConfig.BookRewardText(pages[3].Reward) == "+10% breaking", "a page's reward in words: +10% breaking")
	check(CreatureConfig.BookRewardText(pages[4].Reward) == "+12% breaking and a frosty name-tag border", "...and a border as well (the Epic page)")
	for _, creature in CreatureConfig.Creatures do
		data.BookGolden[creature.Id] = true
	end
	check(R.BookPages(data)[7].Complete, "every Golden version completes the Golden page")
	check(math.abs(R.BookCompletion(data) - 27 / 44) < 1e-9, "...and the Golden entries count towards the book's %")
	check(R.BookPages(data)[7].Reward.Title == "Ice Keeper", "...whose reward is the Ice Keeper title")

	-- Ice looks: every layer and every glowing rarity has a look
	for layer = 1, #modules.LayerConfig.Layers do
		local look = IceLooks.Layers[layer]
		check(look and look.Color and look.Material and look.Clear >= look.Transparency - 0.2, `layer {layer} has an ice look`)
	end
	for _, rarity in CreatureConfig.Rarities do
		check((rarity.Glow == "None") == (IceLooks.Glow[rarity.Id] == nil), `{rarity.Id}: a glow exactly when the doc gives one`)
		check(IceLooks.RarityColors[rarity.Id] ~= nil, `{rarity.Id} has a banner colour`)
	end
	check(IceLooks.Glow.Legendary.Mode == "Pulse" and IceLooks.Glow.Mythic.Mode == "Rainbow", "Legendary pulses, Mythic shifts through the rainbow")
	check(IceLooks.SilhouetteShare == 0.6, "the creature inside is 60% of the block's height")

	-- PetService against a fake save ------------------------------------------------------------------
	local save = {
		Pets = { pet("p1", "SnowBunny"), pet("p2", "SnowBunny"), pet("p3", "SnowBunny"), pet("p4", "SnowBunny"), pet("p5", "SnowBunny"), pet("p6", "MiniYeti") },
		Equipped = { "p1" }, BookSeen = { SnowBunny = 5, MiniYeti = 1 }, BookGolden = {}, BookNew = { "MiniYeti" },
		Rebirths = 0, CreaturesRescued = 6, TutorialStep = 5, Settings = { AutoEquip = false },
	}
	local attributes = {}
	local owned = {}
	local notices = {}
	local fakePlayer = { Name = "Tester", UserId = 7, Parent = true, SetAttribute = function(_, k, v)
		attributes[k] = v
	end }
	modules.GameEvent = { FireClient = function(_, _, kind, payload)
		table.insert(notices, { kind, payload })
	end }
	local server = {
		GamePasses = { Owns = function(_, key)
			return owned[key] == true
		end, OnChanged = function() end },
		PlayerData = { Edit = function()
			return save
		end, Publish = function() end, MarkImportant = function() end, OnLoaded = function() end },
	}
	local clock = 0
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
		os = { clock = function()
			clock += 1
			return clock
		end },
		task = { spawn = function() end, delay = function(_, fn)
			fn()
		end },
	}, { __index = getfenv(1) }))
	local PetService = chunk()
	local function ask(action, argument)
		return PetService.Handle(fakePlayer, action, argument)
	end
	check(not ask("Equip", "p6").ok, "one slot: a second pet can't be equipped")
	owned.PetSquad = true
	check(PetService.Slots(fakePlayer, save) == 3, "Pet Squad adds two slots")
	check(ask("Equip", "p6").ok and #save.Equipped == 2, "...so now it can")
	check(not ask("Equip", "nope").ok, "an unknown pet can't be equipped")
	check(not ask("Explode", "p1").ok, "an unknown request is refused")
	local reply = ask("CombineGolden", "p2")
	check(reply.ok and #save.Pets == 2 and save.BookGolden.SnowBunny == true, "five Snow Bunnies become one Golden (the Golden page counts it)")
	check(table.find(save.BookNew, "Golden:SnowBunny") ~= nil, "the first Golden version gets a New! badge on the Golden page")
	local goldenUid = reply.uid
	check(table.find(save.Equipped, goldenUid) ~= nil, "the Golden one takes the equipped bunny's slot")
	check(ask("EquipBest").ok and save.Equipped[1] == goldenUid or save.Equipped[1] == "p6", "Equip Best")
	-- abusive lists (a repeated uid used to delete an unpicked pet and leave a broken save)
	local petsBefore, equippedBefore = #save.Pets, #save.Equipped
	check(not ask("Delete", { "p6", "p6" }).ok and #save.Pets == petsBefore and #save.Equipped == equippedBefore, "a repeated uid in Delete is refused, nothing deleted")
	check(not ask("Delete", { "p6", extra = "p6" }).ok and #save.Pets == petsBefore, "a list with extra keys is refused")
	check(not ask("Delete", "p6").ok and not ask("Delete", {}).ok and not ask("Delete", { 5 }).ok, "Delete needs a list of uid strings")
	check(not ask("MarkSeen", { a = "MiniYeti" }).ok, "MarkSeen needs a plain list")
		check(ask("Delete", { "p6" }).ok and #save.Pets == 1 and not table.find(save.Equipped, "p6"), "deleting an equipped pet unequips it")
	check(not ask("Delete", { "p6" }).ok, "a deleted pet can't be deleted again")
	check(ask("MarkSeen", { "MiniYeti", "Golden:SnowBunny" }).ok and #save.BookNew == 0, "viewing the book clears the New! badges (the Golden page's too)")
	owned.PetSquad = false
	PetService.Publish(fakePlayer, save)
	check(#save.Equipped <= 1 and attributes.PetSlots == 1, "losing a slot pass unequips the extras")
	local first = PetService.Rescue(fakePlayer, save, "SpiritWhale")
	check(first and save.BookSeen.SpiritWhale == 1 and table.find(save.BookNew, "SpiritWhale") and save.CreaturesRescued == 7, "a rescue: the pet, the book count, a New! badge, the rescue count")
	for i = 1, CreatureConfig.Pets.InventorySize + CreatureConfig.Pets.OverLimit do
		table.insert(save.Pets, { Uid = "fill" .. i, CreatureId = "SealPup", Golden = false, Locked = true })
	end
	check(PetService.Rescue(fakePlayer, save, "SealPup") == nil and save.BookSeen.SealPup == 1,
		"past the over-limit allowance with nothing to make room the book still counts it (IceBlockService holds the block first)")

	-- Lock, Delete below, auto-equip
	table.clear(save.Pets)
	table.clear(save.Equipped)
	for _, entry in { { "k1", "SnowBunny" }, { "k2", "SnowBunny" }, { "k3", "SealPup" }, { "k4", "MiniYeti" } } do
		table.insert(save.Pets, pet(entry[1], entry[2]))
	end
	table.insert(save.Equipped, "k3")
	check(ask("Lock", "k1").ok and save.Pets[1].Locked == true, "a pet can be locked")
	check(not ask("Delete", { "k1" }).ok and #save.Pets == 4, "a locked pet can't be deleted")
	check(not ask("Lock", "nope").ok and not ask("Lock", { "k1" }).ok, "Lock needs one of your pets")
	check(not ask("DeleteBelow", "Common").ok and not ask("DeleteBelow", "Nonsense").ok and not ask("DeleteBelow", 3).ok,
		"Delete below needs a real rarity above Common")
	check(ask("DeleteBelow", "Epic").ok and #save.Pets == 3 and save.Pets[1].Uid == "k1",
		"Delete below Epic: the unlocked Common goes; the locked one, the equipped Uncommon and the Epic stay")
	check(not ask("DeleteBelow", "Uncommon").ok and #save.Pets == 3, "...and a second time there's nothing left to delete")
	check(ask("Lock", "k1").ok and save.Pets[1].Locked == nil, "unlocking clears the lock")
	-- auto-equip: off here (Settings.AutoEquip = false), so a better pet waits
	local whale = PetService.Rescue(fakePlayer, save, "SpiritWhale")
	check(whale and not table.find(save.Equipped, whale.Uid), "auto-equip off: a new Mythic isn't equipped")
	save.Settings.AutoEquip = true
	save.TutorialStep = 4
	local rescuedSoFar = save.CreaturesRescued
	save.CreaturesRescued = 0 -- (as if this were the player's first rescue)
	local fox = PetService.Rescue(fakePlayer, save, "AuroraFox")
	check(fox and not table.find(save.Equipped, fox.Uid), "auto-equip waits for the tutorial (its Equip step teaches it)")
	save.CreaturesRescued = 1
	table.remove(save.Pets) -- (the next rescue adds it again)
	local fox2 = PetService.Rescue(fakePlayer, save, "AuroraFox")
	check(fox2 and save.CreaturesRescued == 2 and not table.find(save.Equipped, fox2.Uid), "...on the 2nd rescue too")
	table.remove(save.Pets)
	local fox3 = PetService.Rescue(fakePlayer, save, "AuroraFox")
	check(fox3 and save.CreaturesRescued == CreatureConfig.Pets.AutoEquipAfterRescues and #save.Equipped == 1
		and (save.Equipped[1] == fox3.Uid or save.Equipped[1] == whale.Uid),
		"from the 3rd rescue, auto-equip works even with the tutorial unfinished (nobody plays with no pet): a Mythic is equipped")
	fox = fox3
	save.Settings.AutoEquip = false
	table.remove(save.Pets)
	check(PetService.Rescue(fakePlayer, save, "AuroraFox") and not PetService.AutoEquip(fakePlayer, save), "...unless auto-equip is off in Settings")
	save.Settings.AutoEquip = true
	table.remove(save.Pets)
	table.insert(save.Pets, fox3)
	save.Equipped = { whale.Uid }
	save.CreaturesRescued = rescuedSoFar
	save.TutorialStep = 5
	table.clear(notices)
	local bunny = PetService.Rescue(fakePlayer, save, "SnowBunny")
	check(bunny and #save.Equipped == 1 and (save.Equipped[1] == whale.Uid or save.Equipped[1] == fox.Uid),
		"auto-equip on: the best pet is equipped after a rescue (a Mythic, not the new Common)")
	check(#notices == 0, "...with no notice when the new pet isn't the one equipped")
	table.remove(save.Pets, #save.Pets) -- (room for one more)
	owned.PetSquad = true
	local yeti = PetService.Rescue(fakePlayer, save, "MiniYeti")
	check(yeti and #save.Equipped == 3 and table.find(save.Equipped, whale.Uid) and table.find(save.Equipped, fox.Uid) and table.find(save.Equipped, yeti.Uid),
		"with three slots, the three best (two Mythics and the new Epic) are equipped")
	check(#notices == 1 and notices[1][1] == "Notice", "...and the player is told about the new one")

	return passed
end
