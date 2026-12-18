--[[
DebugActions: everything the debug menu (F2) can do. Server only.

To add an action (every new system adds its own), add ONE entry to ACTIONS:
	{
		Id = "UniqueId", Group = "Menu section", Label = "Button text",
		Params = { ...input specs, see DebugRules... },   -- optional
		NoTarget = true,   -- optional: the action doesn't apply to a player (switches)
		Hidden = true,     -- optional: not in the menu (another Studio tool sends it: the Swing Lab's Save)
		Confirm = true,    -- optional: the menu asks "Sure?" before sending
		Run = function(target, args, caller) ... return "Short result message" end,
	}
Run gets a validated target Player (still in the server) and validated args. Refuse with
fail("message"). Always go through the game's own systems (PlayerData, Receipts, CodeService...)
so debug changes behave and save exactly like real ones.

A choice list built from a config that is still empty (no game passes or products yet) gets one
placeholder choice, so the menu still draws; running the action then says what is missing.
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AdventService = require(script.Parent.AdventService)
local Analytics = require(script.Parent.Analytics)
local EventService = require(script.Parent.EventService)
local PlayerHats = require(script.Parent.PlayerHats)
local RebirthService = require(script.Parent.RebirthService)
local RewardService = require(script.Parent.RewardService)
local SoftShutdown = require(script.Parent.SoftShutdown)
local CodeService = require(script.Parent.CodeService)
local IceCometService = require(script.Parent.IceCometService)
local IceBlockService = require(script.Parent.IceBlockService)
local LightingService = require(script.Parent.LightingService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local PetService = require(script.Parent.PetService)
local PickService = require(script.Parent.PickService)
local PlotService = require(script.Parent.PlotService)
local GamePasses = require(script.Parent.GamePasses)
local Gifting = require(script.Parent.Gifting)
local OfflineEarnings = require(script.Parent.OfflineEarnings)
local PlayerData = require(script.Parent.PlayerData)
local Receipts = require(script.Parent.Receipts)
local RobuxShop = require(script.Parent.RobuxShop)
local RobuxPerks = require(script.Parent.RobuxPerks)
local LuckService = require(script.Parent.LuckService)
local SocialService = require(script.Parent.SocialService)
local DailyService = require(script.Parent.DailyService)
local WorldDressingService = require(script.Parent.WorldDressingService)
local DailyRules = require(ReplicatedStorage.DailyRules)
local GameConfig = require(ReplicatedStorage.GameConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local UpgradeConfig = require(ReplicatedStorage.UpgradeConfig)
local BlockRules = require(ReplicatedStorage.BlockRules)
local RevealRules = require(ReplicatedStorage.RevealRules)
local RouletteConfig = require(ReplicatedStorage.RouletteConfig)
local VariantRules = require(ReplicatedStorage.VariantRules)
local Economy = require(script.Parent.Economy)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local AnalyticsConfig = require(ReplicatedStorage.AnalyticsConfig)
local AnalyticsRules = require(ReplicatedStorage.AnalyticsRules)
local AudioConfig = require(ReplicatedStorage.AudioConfig)
local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local LayerConfig = require(ReplicatedStorage.LayerConfig)
local LightingConfig = require(ReplicatedStorage.LightingConfig)
local RebirthConfig = require(ReplicatedStorage.RebirthConfig)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local VideoPaths = require(ReplicatedStorage.VideoPaths)
local VideoShots = require(ReplicatedStorage.VideoShots)
local VideoService = require(script.Parent.VideoService)

local NONE = "__none" -- the placeholder choice of an empty list
local SHOW_SAVE_CHARACTERS = 400 -- how much of the save the menu shows (Output gets all of it)

local function fail(message: string)
	error(message, 0)
end

-- Choice lists ---------------------------------------------------------------------------------

local onOff = { { Value = "On", Label = "On" }, { Value = "Off", Label = "Off" } }
local modeChoices = { { Value = "Full", Label = "Full roulette" }, { Value = "Quick", Label = "Quick (under 1 s)" } }
local rungChoices = { { Value = "Real", Label = "Real (the creature's own odds)" }, { Value = "0", Label = "0: no rung (1 in 5)" } }
for index, rung in RouletteConfig.Ladder do
	table.insert(rungChoices, { Value = tostring(index), Label = `{index}: {rung.Text}` })
end
local variantChoices = {}
for _, variant in require(ReplicatedStorage.VariantConfig).Variants do
	table.insert(variantChoices, { Value = variant.Id, Label = variant.Name })
end
local titleChoices = { { Value = "None", Label = "No title (an old pet)" }, { Value = "Roll", Label = "Roll it (with luck)" } }
for _, title in require(ReplicatedStorage.TitleConfig).Titles do
	table.insert(titleChoices, { Value = title.Id, Label = `{title.Id} ({title.Tier})` })
end
local TitleRules = require(ReplicatedStorage.TitleRules)
local rarityChoices = {}
for _, rarity in CreatureConfig.Rarities do
	table.insert(rarityChoices, { Value = rarity.Id, Label = rarity.Id })
end

-- A choice list, or one placeholder when the config has nothing in it yet.
local function choicesOr(list, emptyLabel: string)
	if #list == 0 then
		return { { Value = NONE, Label = emptyLabel } }
	end
	return list
end

local passChoices, productChoices = {}, {}
for _, pass in MonetizationConfig.Passes do
	table.insert(passChoices, { Value = pass.Key, Label = pass.Name .. (if MonetizationConfig.IsLive(pass) then "" else " (no id yet)") })
end
for _, product in MonetizationConfig.Products do
	table.insert(productChoices, { Value = product.Key, Label = product.Name .. (if MonetizationConfig.IsLive(product) then "" else " (no id yet)") })
end
-- A pass in a receipt is its gift product: for themselves it arrives as a pass received as a gift (saved).
for _, pass in MonetizationConfig.Passes do
	table.insert(productChoices, { Value = pass.Key, Label = `{pass.Name} pass, as a gift` .. (if MonetizationConfig.IsGiftLive(pass) then "" else " (no gift id yet)") })
end
passChoices = choicesOr(passChoices, "(no game passes in MonetizationConfig yet)")
productChoices = choicesOr(productChoices, "(no products in MonetizationConfig yet)")

local creatureChoices = {}
for _, list in { CreatureConfig.Creatures, CreatureConfig.HolidayCreatures } do
	for _, creature in list do
		table.insert(creatureChoices, { Value = creature.Id, Label = `{creature.Name} ({creature.Rarity}{if creature.Holiday then ", " .. creature.Holiday else ""})` })
	end
end
creatureChoices = choicesOr(creatureChoices, "(no creatures)")

local buildingChoices = {}
for _, building in BuildingConfig.Buildings do
	table.insert(buildingChoices, { Value = building.Id, Label = building.Name })
end
buildingChoices = choicesOr(buildingChoices, "(no buildings)")

-- every sound effect and UI sound, to hear one on its own
local soundChoices = {}
for _, list in { { "Sfx", AudioConfig.Sfx }, { "Ui", AudioConfig.Ui } } do
	for name in list[2] do
		table.insert(soundChoices, { Value = name, Label = `{name} ({list[1]})` })
	end
end
table.sort(soundChoices, function(a, b)
	return a.Label < b.Label
end)
soundChoices = choicesOr(soundChoices, "(no sounds in AudioConfig)")

-- the day-night looks (LightingConfig.Cycle.Order), after "the cycle runs"
local lookChoices = { { Value = "Cycle", Label = "The cycle runs (no look forced)" } }
for _, name in LightingConfig.Cycle.Order do
	table.insert(lookChoices, { Value = name, Label = name })
end

-- the Video section's choices: the looks to force, and the camera moves (VideoPaths) plus Stop
local videoLooks = {}
for _, name in LightingConfig.Cycle.Order do
	table.insert(videoLooks, { Value = name, Label = name })
end
local videoMoves = {}
for _, move in VideoPaths.Moves do
	table.insert(videoMoves, { Value = move.Id, Label = move.Label })
end
table.insert(videoMoves, { Value = "Stop", Label = "Stop: the camera is yours again" })
-- the store video's storyboard shots (VideoShots)
local videoShots = {}
for index, shot in VideoShots.Shots do
	table.insert(videoShots, { Value = tostring(index), Label = shot.Label })
end

local lastSimulated = {} -- [buyer] = { product, gift, purchaseId }: the "duplicate receipt" action replays it

local function amountParam(name: string, label: string, min: number, max: number, default: number?)
	return { Name = name, Label = label, Kind = "number", Min = min, Max = max, Integer = true, Default = default }
end
local function passParam()
	return { Name = "Pass", Label = "Pass", Kind = "choice", Choices = passChoices, Default = passChoices[1].Value }
end
local function productParam(label: string?)
	return { Name = "Product", Label = label or "Product", Kind = "choice", Choices = productChoices, Default = productChoices[1].Value }
end
local function stateParam()
	return { Name = "State", Label = "State", Kind = "choice", Choices = onOff, Default = "On" }
end

-- Helpers -------------------------------------------------------------------------------------------

local function dataOf(target: Player)
	local data = PlayerData.Edit(target)
	if not data then
		fail(`{target.Name}'s data isn't ready`)
	end
	return data
end

local function humanoidOf(target: Player): Humanoid
	local humanoid = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		fail(`{target.Name} has no character`)
	end
	return humanoid
end

local function rootOf(player: Player): BasePart
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		fail(`{player.Name} has no character`)
	end
	return root
end

local function studioOnly()
	if not RunService:IsStudio() then
		fail("Studio only")
	end
end

local function passOf(key: string)
	if key == NONE then
		fail("There are no game passes yet: add them to MonetizationConfig.Passes")
	end
	return MonetizationConfig.GetPass(key)
end

local function productOf(key: string)
	if key == NONE then
		fail("There are no products yet: add them to MonetizationConfig.Products")
	end
	-- (a product, a NoGift one too, or a pass: a pass's receipt is its gift product)
	return MonetizationConfig.GetProduct(key) or MonetizationConfig.GetPass(key)
end

-- "PurchaseGranted: gave ... (PurchaseId Studio-1A2B...)" from a simulated receipt.
local function receiptResult(decision, note: string, purchaseId: string): string
	return `{if decision == Enum.ProductPurchaseDecision.PurchaseGranted then "PurchaseGranted" else "NotProcessedYet"}: {note} (PurchaseId {purchaseId})`
end

-- A Studio-only Workspace attribute switch (read only when RunService:IsStudio(), never saved).
local function studioSwitch(attribute: string, label: string, state: string): string
	studioOnly()
	Workspace:SetAttribute(attribute, if state == "On" then true else nil)
	return `{label} {string.lower(state)}`
end

-- The actions, in menu order -------------------------------------------------------------------

local ACTIONS = {
	-- Save
	{
		Id = "SaveNow", Group = "Save", Label = "Force a save now",
		Run = function(target)
			dataOf(target)
			if not PlayerData.SaveNow(target) then
				fail(`Save failed for {target.Name} (see Output)`)
			end
			return `Saved {target.Name}`
		end,
	},
	{
		Id = "AddCrystals", Group = "Save", Label = "Add crystals (this run and all time too)",
		Params = { amountParam("Amount", "Crystals", 1, 1e15, 1000) },
		Run = function(target, args)
			local data = dataOf(target)
			data.Crystals += args.Amount
			data.CrystalsThisRun += args.Amount
			data.CrystalsAllTime += args.Amount
			PlayerData.Publish(target)
			PlayerData.MarkImportant(target)
			return `{target.Name} now has {data.Crystals} crystals`
		end,
	},
	{
		-- (screenshots: a believable balance on a built-up plot; the run and all-time totals stay)
		Id = "SetCrystals", Group = "Save", Label = "Set crystals to an amount (spendable only)",
		Params = { amountParam("Amount", "Crystals", 0, 1e15, 5_000_000) },
		Run = function(target, args)
			local data = dataOf(target)
			data.Crystals = args.Amount
			PlayerData.Publish(target)
			PlayerData.MarkImportant(target)
			return `{target.Name} now has {data.Crystals} crystals`
		end,
	},
	{
		Id = "SetBlockLevel", Group = "Save", Label = "Set block level (the next block rolls again)",
		Params = { amountParam("Level", "Block level", 1, 1000, 21) },
		Run = function(target, args)
			local data = dataOf(target)
			data.BlockLevel = args.Level
			data.CurrentBlock = nil
			PlayerData.Publish(target)
			PlayerData.MarkImportant(target)
			return `{target.Name} is at block level {args.Level}`
		end,
	},
	{
		-- (the tutorial moves on by itself when the save already allows it: step 1 with 15 crystals is step 2)
		Id = "SetTutorialStep", Group = "Save", Label = "Set the tutorial step (1 tap, 2 build, 3 free, 4 equip, 5 a better tool, 6 done)",
		Params = { amountParam("Step", "Tutorial step", 1, 6, 1) },
		Run = function(target, args)
			local data = dataOf(target)
			data.TutorialStep = args.Step
			PlayerData.Publish(target)
			PlayerData.MarkImportant(target)
			return `{target.Name} is on tutorial step {args.Step}`
		end,
	},
	{
		Id = "SetToolTier", Group = "Save", Label = "Set tool tier (owns exactly the tools up to it: 4 Iron Pick, 7 Gold Hammer, 8 Crystal Axe, 9 Ice Drill, 10 Diamond Sword)",
		Params = { amountParam("Tier", "Tool tier", 1, 18, 18) },
		Run = function(target, args)
			dataOf(target)
			if not PickService.SetTier(target, args.Tier) then
				fail(`Couldn't set {target.Name}'s tool tier`)
			end
			return `{target.Name} holds tool tier {args.Tier}`
		end,
	},
	{
		Id = "SetEquippedTool", Group = "Save", Label = "Hold an owned tool (the Tools tab's Equip: must be owned this run)",
		Params = { amountParam("Tier", "Tool tier", 1, 18, 1) },
		Run = function(target, args)
			dataOf(target)
			local reply = PickService.Equip(target, args.Tier, true)
			if not reply.ok then
				fail(reply.message)
			end
			return `{target.Name} holds tool tier {args.Tier} (owns up to {EconomyRules.BestToolTier(PlayerData.Edit(target))})`
		end,
	},
	{
		Id = "SetBuilding", Group = "Save", Label = "Set one building's count and upgrades (tiers, Masterwork: visual checks)",
		Params = {
			{ Name = "Building", Label = "Building", Kind = "choice", Choices = buildingChoices, Default = buildingChoices[1].Value },
			amountParam("Count", "Owned (tiers at 1, 10, 25, 50, 100)", 0, 1000, 100),
			amountParam("Upgrades", "Its upgrades bought (5 at 100 owned = Masterwork)", 0, 5, 0),
		},
		Run = function(target, args)
			local data = dataOf(target)
			local building = args.Building
			data.Buildings[building] = if args.Count > 0 then args.Count else nil
			local kept = {}
			for _, id in data.Upgrades do
				if string.sub(id, 1, #building + 7) ~= building .. "Upgrade" then
					table.insert(kept, id)
				end
			end
			for index = 1, args.Upgrades do
				table.insert(kept, building .. "Upgrade" .. index)
			end
			data.Upgrades = kept
			PlotService.RefreshBuildings(target, data)
			PlayerData.MarkImportant(target)
			PlayerData.Publish(target)
			return `{target.Name} owns {args.Count} {building} with {args.Upgrades} upgrade(s)`
		end,
	},
	{
		Id = "EvolveBuilding", Group = "Save", Label = "Evolve a building to a tier now, with its moment (tier 5: a dark tower rises)",
		Params = {
			{ Name = "Building", Label = "Building", Kind = "choice", Choices = buildingChoices, Default = "SunMirrorTower" },
			amountParam("Tier", "Tier (1-5: 1, 10, 25, 50, 100 owned)", 1, 5, 5),
		},
		Run = function(target, args)
			local data = dataOf(target)
			local owned = BuildingConfig.StationMilestones[args.Tier]
			data.Buildings[args.Building] = owned
			PlotService.RefreshBuildings(target, data)
			PlayerData.MarkImportant(target)
			PlayerData.Publish(target)
			ReplicatedStorage.GameEvent:FireClient(target, "Built", { BuildingId = args.Building, Count = 1, Owned = owned, First = owned == 1 })
			return `{target.Name}'s {args.Building} evolved to tier {args.Tier} ({owned} owned)`
		end,
	},
	{
		Id = "SetBlockHp", Group = "Ice block", Label = "Set the current block's HP left (crack stages: visual checks)",
		Params = { amountParam("Percent", "HP left (%)", 1, 100, 50) },
		Run = function(target, args)
			local data = dataOf(target)
			if not data.CurrentBlock then
				fail(`{target.Name} has no block on the mound right now (it's on its sled); try again in a moment`)
			end
			data.CurrentBlock.HpLeft = math.max(1, EconomyRules.BlockHp(data) * args.Percent / 100)
			return `{target.Name}'s block has {args.Percent}% of its HP left`
		end,
	},
	-- Ice block and pets
	{
		Id = "ForceRescue", Group = "Ice block", Label = "Force a rescue (break the current block now)",
		Run = function(target)
			dataOf(target)
			local can, why = IceBlockService.CanShatter(target)
			if not can or not IceBlockService.Shatter(target) then
				fail(why or "No block on the mound right now (the sled is still bringing it)")
			end
			return `{target.Name}'s block broke`
		end,
	},
	{
		Id = "PickCreature", Group = "Ice block", Label = "Pick the creature inside (a new block rolls with it now)",
		Params = { { Name = "Creature", Label = "Creature", Kind = "choice", Choices = creatureChoices, Default = creatureChoices[1].Value } },
		Run = function(target, args)
			dataOf(target)
			IceBlockService.ForceNextCreature(target, args.Creature)
			IceBlockService.Reroll(target)
			return `{target.Name}'s block now holds a {args.Creature}`
		end,
	},
	{
		Id = "GivePet", Group = "Ice block", Label = "Give a pet",
		Params = {
			{ Name = "Creature", Label = "Creature", Kind = "choice", Choices = creatureChoices, Default = creatureChoices[1].Value },
			{ Name = "Golden", Label = "Golden", Kind = "choice", Choices = onOff, Default = "Off" },
		},
		Run = function(target, args)
			dataOf(target)
			if not PetService.Give(target, args.Creature, args.Golden == "On") then
				fail("Couldn't give it (too many pets, none that can make room)")
			end
			return `{target.Name} got a {if args.Golden == "On" then "Golden " else ""}{args.Creature}`
		end,
	},
	{
		-- (tests the full-inventory rules: PetRules.Admit; the equipped pets stay)
		Id = "FillPets", Group = "Ice block", Label = "Pets: fill the inventory with Snow Bunnies up to N pets",
		Params = {
			amountParam("Count", "Pets in all", 0, CreatureConfig.Pets.InventorySize + CreatureConfig.Pets.OverLimit, CreatureConfig.Pets.InventorySize),
			{ Name = "Locked", Label = "The added bunnies are locked", Kind = "choice", Choices = onOff, Default = "Off" },
		},
		Run = function(target, args)
			local data = dataOf(target)
			local added = 0
			while #data.Pets < args.Count do
				table.insert(data.Pets, { Uid = HttpService:GenerateGUID(false), CreatureId = "SnowBunny", Golden = false, Locked = if args.Locked == "On" then true else nil })
				added += 1
			end
			PetService.Publish(target, data)
			PlayerData.MarkImportant(target)
			return `{target.Name}: added {added} Snow Bunnies, {#data.Pets} pets now`
		end,
	},
	{
		Id = "SpawnComet", Group = "Ice block", Label = "Ice Comet: spawn a comet now", NoTarget = true,
		Run = function()
			if not IceCometService.SpawnNow() then
				fail("An Ice Comet is already standing in the plaza")
			end
			return "An Ice Comet is on its way"
		end,
	},
	{
		Id = "EndComet", Group = "Ice block", Label = "Ice Comet: make the standing comet fade now", NoTarget = true,
		Run = function()
			if not IceCometService.EndNow() then
				fail("No Ice Comet is standing")
			end
			return "The Ice Comet cracks apart"
		end,
	},
	{
		Id = "AddFrostCores", Group = "Ice block", Label = "Add Frost Cores",
		Params = { amountParam("Amount", "Frost Cores", 1, 1000, 5) },
		Run = function(target, args)
			local data = dataOf(target)
			data.FrostCores += args.Amount
			PlayerData.Publish(target)
			PlayerData.MarkImportant(target)
			return `{target.Name} has {data.FrostCores} Frost Cores`
		end,
	},
	{
		Id = "SetRebirths", Group = "Ice block", Label = "Set rebirths (rank, slots, layers)",
		Params = { amountParam("Rebirths", "Rebirths", 0, 100, 3) },
		Run = function(target, args)
			local data = dataOf(target)
			data.Rebirths = args.Rebirths
			data.MaxLayerOpened = math.max(data.MaxLayerOpened, RebirthConfig.MaxLayerFor(args.Rebirths, LayerConfig.FloorLayer, #LayerConfig.Layers))
			PetService.Publish(target, data)
			PlayerData.MarkImportant(target)
			return `{target.Name} has {args.Rebirths} rebirths`
		end,
	},
	{
		-- (a real rebirth through RebirthService: the Frost Cores, the reset, the new rank's reward and the moment)
		Id = "RebirthNow", Group = "Ice block", Label = "Rebirth now, for real (the level set to this rebirth's level first): the rank's reward and moment",
		Run = function(target)
			local data = dataOf(target)
			data.BlockLevel = math.max(data.BlockLevel, RebirthConfig.RequiredLevelFor(data.Rebirths))
			local reply = RebirthService.Handle(target, "Rebirth")
			if not reply.ok then
				fail(tostring(reply.message))
			end
			local rewards = RebirthConfig.RewardsAt(data.Rebirths)
			return `{target.Name}: rebirth {data.Rebirths}, {reply.message}`
				.. (if rewards and rewards.MythicBlocks then `, +{rewards.MythicBlocks} free Mythic Block ({data.MythicBlocks} still waiting)` else "")
		end,
	},
	{
		-- (the Golden nudge: five copies of a pet put a gold "!" on PETS and a "Golden ready" sticker on its card)
		Id = "GivePetCopies", Group = "Ice block", Label = "Pets: give N copies of a creature (5 = the Golden nudge)",
		Params = {
			{ Name = "Creature", Label = "Creature", Kind = "choice", Choices = creatureChoices, Default = creatureChoices[1].Value },
			amountParam("Count", "Copies", 1, 10, 5),
		},
		Run = function(target, args)
			dataOf(target)
			local given = 0
			for _ = 1, args.Count do
				if not PetService.Give(target, args.Creature, false) then
					break
				end
				given += 1
			end
			if given == 0 then
				fail("Couldn't give any (too many pets, none that can make room)")
			end
			return `{target.Name} got {given} x {args.Creature}`
		end,
	},
	{
		-- (the Pets window's review shots: a card of every rarity, mostly white and pale pets, the hardest on a colour)
		Id = "PetsSample", Group = "Ice block", Label = "Pets: replace the target's pets with one of each rarity (equipped, locked, Golden, Golden ready)",
		Run = function(target)
			local data = dataOf(target)
			local function pet(creatureId: string, extra: { [string]: any }?)
				local entry = { Uid = HttpService:GenerateGUID(false), CreatureId = creatureId, Golden = false }
				for key, value in extra or {} do
					entry[key] = value
				end
				data.BookSeen[creatureId] = math.max(data.BookSeen[creatureId] or 0, 1) -- (no "Added to the Book" card)
				return entry
			end
			local mythic = pet("AuroraFox")
			data.Pets = {
				mythic,
				pet("SnowPhoenix", { Locked = true }),
				pet("MammothCalf"),
				pet("PolarBearCub"),
				pet("ArcticFoxKit", { Golden = true }),
				pet("SealPup"),
				pet("SnowBunny"), pet("SnowBunny"), pet("SnowBunny"), pet("SnowBunny"), pet("SnowBunny"), -- (Golden ready)
			}
			data.Equipped = { mythic.Uid }
			PetService.Publish(target, data)
			PlayerData.MarkImportant(target)
			return `{target.Name}: {#data.Pets} sample pets, one equipped`
		end,
	},
	-- Variants (VariantRules; docs/GAME_DESIGN.md "Variants")
	{
		Id = "GiveVariantPet", Group = "Ice block", Label = "Pets: give a creature with a variant (Golden optional)",
		Params = {
			{ Name = "Creature", Label = "Creature", Kind = "choice", Choices = creatureChoices, Default = creatureChoices[1].Value },
			{ Name = "Variant", Label = "Variant", Kind = "choice", Choices = variantChoices, Default = "Crystal" },
			{ Name = "Golden", Label = "Golden", Kind = "choice", Choices = onOff, Default = "Off" },
			{ Name = "Title", Label = "Title", Kind = "choice", Choices = titleChoices, Default = "None" },
		},
		Run = function(target, args)
			dataOf(target)
			local title = if args.Title == "Roll" then TitleRules.Roll(math.random(), 1, args.Creature) else TitleRules.IdOf(args.Title)
			if not PetService.Give(target, args.Creature, args.Golden == "On", args.Variant, title) then
				fail("No room (too many pets, none that can make room)")
			end
			local name = TitleRules.Name(args.Creature, args.Variant, title)
			return `{target.Name} got a {if args.Golden == "On" then "Golden " else ""}{name}`
		end,
	},
	{
		Id = "ForceNextBlock", Group = "Ice block", Label = "Force the next block's creature, variant and title (it rolls now)",
		Params = {
			{ Name = "Creature", Label = "Creature", Kind = "choice", Choices = creatureChoices, Default = creatureChoices[1].Value },
			{ Name = "Variant", Label = "Variant", Kind = "choice", Choices = variantChoices, Default = "Normal" },
			{ Name = "Title", Label = "Title", Kind = "choice", Choices = titleChoices, Default = "Roll" },
		},
		Run = function(target, args)
			local data = dataOf(target)
			IceBlockService.ForceNextCreature(target, args.Creature)
			IceBlockService.ForceNextVariant(target, args.Variant)
			IceBlockService.ForceNextTitle(target, if args.Title == "Roll" or args.Title == "None" then nil else args.Title)
			IceBlockService.Reroll(target)
			local block = data.CurrentBlock or {}
			return `{target.Name}'s block now holds a {TitleRules.Name(args.Creature, args.Variant, block.Title)} ({if block.ExactOneIn then VariantRules.Format(block.ExactOneIn) else "no odds"})`
		end,
	},
	-- The roulette reveal (RescueReveal; docs/GAME_DESIGN.md "The rescue moment")
	{
		Id = "RevealReplay", Group = "Ice block", Label = "Reveal: replay the roulette reveal on the target's block (a creature, a variant, a ladder rung; nothing is rescued)",
		Params = {
			{ Name = "Creature", Label = "Creature", Kind = "choice", Choices = creatureChoices, Default = creatureChoices[1].Value },
			{ Name = "Variant", Label = "Variant", Kind = "choice", Choices = variantChoices, Default = "Normal" },
			{ Name = "Title", Label = "Title", Kind = "choice", Choices = titleChoices, Default = "Sleepy" },
			{ Name = "Rung", Label = "Ladder rung (Real = the real odds)", Kind = "choice", Choices = rungChoices, Default = "Real" },
			{ Name = "Mode", Label = "Version", Kind = "choice", Choices = modeChoices, Default = "Full" },
			{ Name = "Luck", Label = "With luck (x2.5, the clover)", Kind = "choice", Choices = onOff, Default = "Off" },
			{ Name = "Guaranteed", Label = "As the first run's guaranteed Rare (\"Guaranteed!\", no 1 in X)", Kind = "choice", Choices = onOff, Default = "Off" },
		},
		Run = function(target, args)
			local data = dataOf(target)
			local creature = CreatureConfig.Get(args.Creature)
			if not creature then
				fail("no such creature")
			end
			local layer = LayerConfig.LayerForLevel(data.BlockLevel, data.MaxLayerOpened)
			local layerNumber = math.max(layer.Number, creature.FirstLayer or 1)
			local luck = if args.Luck == "On" then 2.5 else 1
			local title = if args.Title == "Roll" then TitleRules.Roll(math.random(), luck, creature.Id) else TitleRules.IdOf(args.Title)
			local oneIn, exactOneIn
			if args.Rung == "Real" then
				local rollArgs = { Layer = layerNumber, Rarity = creature.Rarity, Luck = luck, CreatureId = creature.Id }
				oneIn = TitleRules.ExcitementOneIn(VariantRules.OneIn(RevealRules.ResultChance("Normal", rollArgs, args.Variant, luck)), title, luck)
				exactOneIn = VariantRules.OneIn(RevealRules.ResultChance("Normal", rollArgs, args.Variant, luck, title))
			else
				-- a number on that rung (1.7 times its threshold; rung 0: 1 in 5)
				local rung = RouletteConfig.Ladder[tonumber(args.Rung) or 0]
				oneIn = VariantRules.OneIn(1 / (if rung then rung.From * 1.7 else 5))
				exactOneIn = if title then VariantRules.OneIn(1 / oneIn * TitleRules.Chance(title, luck, creature.Id)) else oneIn
			end
			local guaranteed = args.Guaranteed == "On"
			if guaranteed then -- (as IceBlockService sends it: the variant's own odds for the rules, nothing shown)
				oneIn = if args.Variant ~= "Normal" then VariantRules.OneIn(VariantRules.Chance(args.Variant, 1)) else nil
				exactOneIn, luck = nil, 1
			end
			ReplicatedStorage.GameEvent:FireClient(target, "RevealReplay", {
				CreatureId = creature.Id,
				Variant = if args.Variant ~= "Normal" then args.Variant else nil,
				Title = title,
				OneIn = oneIn,
				ExactOneIn = exactOneIn,
				OneInLucky = if luck > 1 then true else nil,
				Guaranteed = if guaranteed then true else nil,
				Kind = if guaranteed then "Guarantee" else "Normal",
				Layer = layerNumber,
				Luck = luck,
				Force = args.Mode,
			})
			return `{target.Name}: the {string.lower(args.Mode)} reveal: {TitleRules.Name(creature.Name, args.Variant, title)} ({if exactOneIn then VariantRules.Format(exactOneIn) else "no odds"}; the rules' {if oneIn then VariantRules.Format(oneIn) else "none"})`
		end,
	},
	{
		Id = "LadderClimb", Group = "Ice block", Label = "Reveal: play the ladder climb up to a rung, over a silhouette (no block breaks, nothing is rescued)",
		Params = {
			{ Name = "Rung", Label = "Up to the rung", Kind = "choice", Default = "7", Choices = (function()
				local list = {}
				for index, rung in RouletteConfig.Ladder do
					table.insert(list, { Value = tostring(index), Label = `{index}: {rung.Text}` })
				end
				return list
			end)() },
			{ Name = "Sounds", Label = "Sound set", Kind = "choice", Default = "Chosen", Choices = {
				{ Value = "Chosen", Label = "the chosen set (AudioConfig.Roulette.Climb)" },
				{ Value = "A", Label = "A: icy bells, snowy whoosh" },
				{ Value = "B", Label = "B: warm mallets, reversed swell" },
			} },
			{ Name = "Reduced", Label = "As with reduced effects (the final word and sting only)", Kind = "choice", Choices = onOff, Default = "Off" },
		},
		Run = function(target, args)
			local rung = tonumber(args.Rung) or #RouletteConfig.Ladder
			ReplicatedStorage.GameEvent:FireClient(target, "LadderClimb", {
				Rung = rung,
				Sounds = if args.Sounds == "A" or args.Sounds == "B" then args.Sounds else nil,
				Reduced = args.Reduced == "On",
			})
			return `{target.Name}: the climb to {RouletteConfig.Ladder[rung].Text} ({args.Sounds} sounds{if args.Reduced == "On" then ", reduced effects" else ""})`
		end,
	},
	{
		Id = "RouletteDemo", Group = "Sound", Label = "Roulette: play a key-press roll or a ladder climb in one of the candidate styles",
		Params = { { Name = "Style", Label = "Style", Kind = "choice", Choices = {
			{ Value = "KeyA", Label = "Key press A" }, { Value = "KeyB", Label = "Key press B" }, { Value = "KeyC", Label = "Key press C" },
			{ Value = "LadderA", Label = "Ladder A" }, { Value = "LadderB", Label = "Ladder B" },
		}, Default = "KeyC" } },
		Run = function(target, args)
			local kind, style = string.match(args.Style, "^(%a-)(%u)$")
			ReplicatedStorage.GameEvent:FireClient(target, "RouletteDemo", { [kind] = style })
			return `{target.Name} hears the {kind} style {style}`
		end,
	},
	-- Friends and invites (SocialService; docs/GAME_DESIGN.md "Friend boost and invites")
	{
		Id = "PretendFriends", Group = "Social", Label = "Friends: pretend the target has N friends in this server (-1 = the real count)",
		Params = { amountParam("Friends", "Friends here", -1, 10, 2) },
		Run = function(target, args)
			SocialService.PretendFriends(target, if args.Friends >= 0 then args.Friends else nil)
			return `{target.Name}: {SocialService.FriendsHere(target)} friends here, crystals x{SocialService.FriendMultiplier(target)}`
		end,
	},
	{
		Id = "StudioFriends", Group = "Social", Label = "Friends: every player here counts as everyone's friend (Studio switch, 2-player tests)",
		Params = { stateParam() },
		Run = function(_, args)
			return studioSwitch("StudioFriends", "Everyone counts as friends", args.State)
		end,
	},
	{
		Id = "SimulateReferral", Group = "Social", Label = "Invites: simulate a referral join (the target as the new player, or as the friend who invited)",
		Params = {
			{ Name = "Role", Label = "The target is", Kind = "choice", Default = "Invitee", Choices = {
				{ Value = "Invitee", Label = "the new player who joined from an invite" },
				{ Value = "Inviter", Label = "the friend who sent the invite" },
			} },
			{ Name = "Where", Label = "The other one is", Kind = "choice", Default = "Online", Choices = {
				{ Value = "Online", Label = "here (invitee: another player here invited them; inviter: delivered at once)" },
				{ Value = "Offline", Label = "away (invitee: a pretend offline friend; inviter: waits in the save, arrives on the next save or join)" },
			} },
			{ Name = "Cooldown", Label = "The 10-minute cooldown", Kind = "choice", Choices = onOff, Default = "Off" },
		},
		Run = function(target, args)
			studioOnly()
			local data = dataOf(target)
			local ignoreCooldown = args.Cooldown == "Off"
			if args.Role == "Invitee" then
				local inviterId = -4242 -- (a pretend friend's Studio record)
				if args.Where == "Online" then
					local other
					for _, player in Players:GetPlayers() do
						if player ~= target then
							other = player
							break
						end
					end
					if not other then
						fail("Nobody else is here to be the inviter: start a 2-player test, or choose Offline")
					end
					inviterId = other.UserId
				end
				data.ReferredBy = nil -- (so the test can repeat)
				local _, message = SocialService.ReferralJoin(target, inviterId, { Force = true, IgnoreCooldown = ignoreCooldown, AllowNewRecord = args.Where == "Offline" })
				return `{target.Name} joined from {inviterId}'s invite: {message}`
			end
			local fakeId = -math.random(10000, 99999)
			local ok, reason = SocialService.QueueReferral(target.UserId, { UserId = fakeId, Name = `Test Friend {-fakeId % 100}` }, {
				IgnoreCooldown = ignoreCooldown, NoDeliver = args.Where == "Offline",
			})
			return `{target.Name} invited test player {fakeId}: {if ok then (if args.Where == "Online" then "delivered now" else "waiting in the save (next save or join)") else "refused: " .. reason}`
		end,
	},
	{
		Id = "ResetReferrals", Group = "Social", Label = "Invites: forget the target's referrals (both sides) so the tests can run again",
		Run = function(target)
			studioOnly()
			local data = dataOf(target)
			data.ReferredBy = nil
			data.Referrals.Count, data.Referrals.LastAt = 0, 0
			table.clear(data.Referrals.Ids)
			target:SetAttribute("ReferralCount", 0)
			PlayerData.Publish(target)
			-- (saved now: the next referral's checks read the saved record, SocialService.QueueReferral)
			PlayerData.SaveNow(target)
			return `{target.Name}'s referrals reset (waiting ones still arrive)`
		end,
	},
	-- Luck (LuckService; docs/GAME_DESIGN.md "Luck")
	{
		Id = "LuckPrint", Group = "Luck", Label = "Luck: print the target's luck, its sources and this layer's odds with and without it",
		Run = function(target)
			local data = dataOf(target)
			local luck = LuckService.Multiplier(target)
			local parts = {}
			for _, entry in LuckService.Bonuses(target) do
				table.insert(parts, `{entry.Source} +{math.floor(entry.Bonus * 100 + 0.5)}%`)
			end
			local layer = LayerConfig.LayerForLevel(data.BlockLevel, data.MaxLayerOpened)
			local without, with = BlockRules.Odds(layer), BlockRules.Odds(layer, luck)
			local odds = {}
			for index, entry in without do
				table.insert(odds, string.format("%s %.2f%% -> %.2f%%", entry.Rarity, entry.Percent, with[index].Percent))
			end
			local text = string.format("%s: luck x%.2f [%s]; potion %d s left | %s: %s", target.Name, luck, table.concat(parts, ", "),
				math.floor(data.LuckPotion or 0), layer.Name, table.concat(odds, "; "))
			print("[Luck] " .. text)
			return text
		end,
	},
	-- The rarer tiers and the pity (LayerConfig.Pity, BlockRules; docs/GAME_DESIGN.md "Glacier depth")
	{
		Id = "PitySet", Group = "Luck", Label = "Pity: set the target's count (counted rescues since the last Epic or better; 49 = due, 5 before the first Epic) and roll the block again",
		Params = { amountParam("Count", "Rescues without an Epic or better", 0, 1000, 49) },
		Run = function(target, args)
			local data = dataOf(target)
			data.Pity = args.Count
			IceBlockService.Reroll(target)
			PlayerData.MarkImportant(target)
			local block = data.CurrentBlock
			local creature = block and CreatureConfig.Get(block.CreatureId)
			local text = `{target.Name}'s pity count is {args.Count}; the new block: {if creature then creature.Name .. " (" .. creature.Rarity .. ")" else "none"}`
				.. `{if block and block.Pity then ", the pity's block" else ""}{if block and block.Guaranteed then ", Guaranteed!" else ""}; `
				.. `PityLeft {tostring(target:GetAttribute("PityLeft"))}, limit {tostring(BlockRules.PityLimit(data.BookSeen))}`
			print("[Pity] " .. text)
			return text
		end,
	},
	{
		Id = "PityPrint", Group = "Luck", Label = "Pity and odds: print the target's pity count and this layer's odds per creature, with and without their luck",
		Run = function(target)
			local data = dataOf(target)
			local luck = LuckService.Multiplier(target)
			local layer = LayerConfig.LayerForLevel(data.BlockLevel, data.MaxLayerOpened)
			local parts = {}
			for _, entry in BlockRules.Odds(layer) do
				local args = { Layer = layer.Number, Rarity = entry.Rarity, Luck = luck }
				local plain = RevealRules.Chance("Guarantee", args) -- (the table without luck)
				local lucky = RevealRules.Chance("Normal", args)
				table.insert(parts, `{entry.Rarity} each 1 in {string.format("%.4g", 1 / plain)} (luck: 1 in {string.format("%.4g", 1 / lucky)})`)
			end
			local block = data.CurrentBlock
			local text = `{target.Name}: pity count {data.Pity or 0}, limit {tostring(BlockRules.PityLimit(data.BookSeen))}, PityLeft {tostring(target:GetAttribute("PityLeft"))}`
				.. `{if block and block.Pity then " (this block is the pity's)" else ""} | {layer.Name}, luck x{string.format("%.2f", luck)}: `
				.. table.concat(parts, "; ")
			print("[Pity] " .. text)
			return text
		end,
	},
	{
		Id = "OddsRollTest", Group = "Luck", Label = "Odds: roll N blocks at a layer with the target's luck (nothing saved) and print each rarity's count against the table",
		Params = { amountParam("Layer", "Layer", 1, #LayerConfig.Layers, 6), amountParam("Rolls", "Rolls", 1000, 2000000, 200000) },
		Run = function(target, args)
			local luck = LuckService.Multiplier(target)
			local layer = LayerConfig.Get(args.Layer)
			local counts = {}
			local rng = Random.new()
			for index = 1, args.Rolls do
				local creature = BlockRules.RollCreature(layer.Number, rng:NextNumber(0, 100), rng:NextNumber(), luck)
				counts[creature.Rarity] = (counts[creature.Rarity] or 0) + 1
				if index % 50000 == 0 then
					task.wait()
				end
			end
			local parts = {}
			for _, entry in BlockRules.Odds(layer, luck) do
				local got = counts[entry.Rarity] or 0
				table.insert(parts, string.format("%s %d (expected %.1f)", entry.Rarity, got, entry.Percent / 100 * args.Rolls))
			end
			local text = `{layer.Name}, {args.Rolls} rolls at luck x{string.format("%.2f", luck)}: {table.concat(parts, "; ")}`
			print("[Odds] " .. text)
			return text
		end,
	},
	{
		Id = "LuckPotion", Group = "Luck", Label = "Luck: give the target N minutes of Luck Potion (0 = use it up)",
		Params = { amountParam("Minutes", "Minutes", 0, 240, 15) },
		Run = function(target, args)
			local data = dataOf(target)
			if args.Minutes == 0 then
				data.LuckPotion = 0
				PlayerData.MarkImportant(target)
				LuckService.Refresh(target)
				return `{target.Name}'s Luck Potion is used up`
			end
			LuckService.AddPotion(target, args.Minutes * 60)
			return `{target.Name} has {math.floor(data.LuckPotion / 60 + 0.5)} minutes of Luck Potion (luck x{LuckService.Multiplier(target)})`
		end,
	},
	{
		Id = "ServerLuck", Group = "Luck", Label = "Luck: start Server Luck for N minutes, as if the target bought it (0 = stop it)",
		Params = { amountParam("Minutes", "Minutes", 0, 60, 15) },
		Run = function(target, args)
			if args.Minutes == 0 then
				LuckService.StopServerLuck()
				return "Server Luck stopped"
			end
			LuckService.StartServerLuck(1, args.Minutes * 60, target.DisplayName)
			return `Server Luck for {args.Minutes} minutes, by {target.DisplayName}`
		end,
	},
	{
		Id = "LuckBonus", Group = "Luck", Label = "Luck: an extra luck bonus for the target, this session (percent, 0 = none)",
		Params = { amountParam("Percent", "Extra luck %", 0, 900, 100) },
		Run = function(target, args)
			dataOf(target)
			LuckService.SetDebugBonus(target, args.Percent / 100)
			return `{target.Name}: luck x{LuckService.Multiplier(target)}`
		end,
	},
	{
		Id = "PlaySound", Group = "Sound", Label = "Play a sound (on their client, full volume)",
		Params = { { Name = "Sound", Label = "Sound", Kind = "choice", Choices = soundChoices, Default = soundChoices[1].Value } },
		Run = function(target, args)
			if args.Sound == NONE then
				fail("AudioConfig has no sounds")
			end
			ReplicatedStorage.GameEvent:FireClient(target, "DebugSound", { Name = args.Sound })
			return `{target.Name} hears {args.Sound}`
		end,
	},
	{
		-- the day-night cycle, for the whole server at once (every client applies the look from the Workspace attributes)
		Id = "SetDayLook", Group = "World", Label = "Day-night: set the look for the whole server (or let the cycle run)",
		NoTarget = true,
		Params = { { Name = "Look", Label = "Look", Kind = "choice", Choices = lookChoices, Default = "Cycle" } },
		Run = function(_, args)
			local look = if args.Look == "Cycle" then nil else args.Look
			if not LightingService.SetLook(look) then
				fail("There's no look called " .. tostring(args.Look))
			end
			return if look then `Everyone sees {look} now` else "The day-night cycle runs again"
		end,
	},
	{
		Id = "FastDayCycle", Group = "World", Label = "Day-night: fast cycle (the whole cycle in about 2 minutes)",
		NoTarget = true,
		Params = { stateParam() },
		Run = function(_, args)
			LightingService.SetFast(args.State == "On")
			return if args.State == "On" then "The day-night cycle runs fast" else "The day-night cycle runs at normal speed"
		end,
	},
	{
		Id = "FillDummyPlots", Group = "Testing switches", Label = "Fill every empty plot with a maxed dummy plot (performance tests)",
		NoTarget = true,
		Params = {
			{ Name = "Creature", Label = "Creature in the dummies' blocks", Kind = "choice", Choices = creatureChoices, Default = creatureChoices[1].Value },
			amountParam("Level", "Their blocks' level", 1, 1000, 400),
			amountParam("Layer", "Their blocks' layer (1-6)", 1, 6, 5),
			amountParam("Stage", "Their blocks' crack stage (0-4)", 0, 4, 2),
			amountParam("Owned", "Each building's count (100: dark towers; 50: tier 4 with 4 upgrades)", 1, 100, 100),
			{ Name = "Mix", Label = "Or a mid-game plot (tiers 2-4, the lower ones faded)", Kind = "choice",
				Choices = { { Label = "No: every building at Owned", Value = "Same" }, { Label = "Mid-game mix", Value = "MidGame" } }, Default = "Same" },
		},
		Run = function(_, args)
			studioOnly()
			local creature = CreatureConfig.Get(args.Creature)
			if not creature then
				fail("Pick a creature")
			end
			-- (mid-game: the lower buildings at tier 4 and 3, the Lava Pump on top at tier 3, no Sun Mirror Tower)
			local mid = { IcePickPost = 50, HeatLamp = 50, ChiselMill = 50, IceDrill = 25, WreckingCrane = 25, FlamethrowerTurret = 10, LavaPump = 25 }
			local owned = if args.Mix == "MidGame" then mid else args.Owned
			local filled = PlotService.FillDummies(creature.Rarity, creature.Id, args.Level, args.Layer, args.Stage, owned)
			return `Filled {filled} empty plots with dummies ({if args.Mix == "MidGame" then "mid-game" else `every building at {args.Owned}`})`
		end,
	},
	{
		Id = "CrowdTools", Group = "Testing switches",
		Label = "Stand-in crowd: lend it tools 14-18 (Studio: copies the templates to ReplicatedStorage for StudioCrowd)",
		NoTarget = true,
		Run = function()
			studioOnly()
			local source = game:GetService("ServerStorage"):FindFirstChild("ToolTemplates")
			local old = ReplicatedStorage:FindFirstChild("StudioCrowdTools")
			if old then
				old:Destroy()
			end
			local folder = Instance.new("Folder")
			folder.Name = "StudioCrowdTools"
			local count = 0
			for tier = 14, 18 do
				local template = source and source:FindFirstChild("Tool" .. tier)
				if template then
					template:Clone().Parent = folder
					count += 1
				end
			end
			folder.Parent = ReplicatedStorage
			return `{count} tools lent to the stand-in crowd (set StudioCrowd again to rebuild it)`
		end,
	},
	{
		Id = "ClearDummyPlots", Group = "Testing switches", Label = "Free the dummy plots again",
		NoTarget = true,
		Run = function()
			studioOnly()
			return `Freed {PlotService.ClearDummies()} dummy plots`
		end,
	},
	{
		Id = "SwingReach", Group = "Player", Label = "Swing: print the target's strike distance and how far they stand from the ice",
		Run = function(target)
			local tool = target.Character and target.Character:FindFirstChild("IceTool")
			local family = tool and tool:GetAttribute("Family")
			local tier = tool and tool:GetAttribute("Tier")
			family = if type(family) == "string" then family else nil
			tier = if type(tier) == "number" then tier else nil
			local strike = SwingRules.StrikeDistance(family, tier)
			local distance = PlotService.BlockDistance(target)
			if not distance then
				fail(`{target.Name} has no plot or no character`)
			end
			local action = SwingRules.ReachAction(distance, strike)
			local line = string.format("%s holds %s (tier %s): strike distance %.2f studs; stands %.2f studs from the ice's face: a click would %s; the server takes taps from within %.1f studs",
				target.Name, family or "nothing", tostring(tier or "-"), strike, distance, action, GameConfig.Taps.MaxDistance)
			print("[Swing] " .. line)
			return line
		end,
	},
	-- The Swing Lab (SwingLab.client, Studio only: store-assets/visual-review/swings/SWING_SPEC.md section 12)
	{
		Id = "SwingLab", Group = "Swing", Label = "Swing Lab: open it on the target's screen (F4)",
		Run = function(target)
			studioOnly()
			ReplicatedStorage.GameEvent:FireClient(target, "OpenSwingLab", {})
			return `Opened the Swing Lab for {target.Name}`
		end,
	},
	{
		Id = "SwingLabTool", Group = "Swing", Label = "Swing Lab: hold tool tier N (19, 20: the exclusive tools, given for the test)",
		Params = { amountParam("Tier", "Tool tier", 1, 20, 1) },
		Run = function(target, args)
			studioOnly()
			local data = dataOf(target)
			if args.Tier <= #UpgradeConfig.Tools then
				if not PickService.SetTier(target, args.Tier) then
					fail(`Couldn't set {target.Name}'s tool tier`)
				end
				return `{target.Name} holds tool tier {args.Tier}`
			end
			local exclusive
			for _, tool in UpgradeConfig.ExclusiveTools do
				if tool.Tier == args.Tier then
					exclusive = tool
				end
			end
			if not exclusive then
				fail(`No tool has tier {args.Tier}`)
			end
			data.ExclusiveTools[exclusive.Id] = true
			local reply = PickService.Equip(target, exclusive.Id, true)
			if not reply.ok then
				fail(reply.message)
			end
			return `{target.Name} holds the {exclusive.Name}`
		end,
	},
	{
		Id = "SwingLabFinalBlow", Group = "Swing", Label = "Swing Lab: hold the target's block for their final blow",
		Run = function(target)
			studioOnly()
			dataOf(target)
			if not IceBlockService.HoldForFinalBlow(target) then
				fail(`{target.Name} has no block on the mound right now; try again in a moment`)
			end
			return `{target.Name}'s block waits for their final blow`
		end,
	},
	{
		-- the Lab's Save: its tuning ({ [path] = number }, JSON), kept in the Workspace attribute SwingLabTuning (a Studio
		-- switch: never saved) for tools/swing_lab_save.py to write into SwingTuning.luau
		Id = "SwingLabSave", Group = "Swing", Label = "Swing Lab: keep its tuning for tools/swing_lab_save.py", Hidden = true, NoTarget = true,
		Params = { { Name = "Tuning", Label = "Tuning (JSON)", Kind = "text", MaxLength = 20000, Pattern = "^[%w%p ]*$" } },
		Run = function(_, args)
			studioOnly()
			local ok, values = pcall(HttpService.JSONDecode, HttpService, args.Tuning)
			if not ok or type(values) ~= "table" then
				fail("The tuning isn't readable")
			end
			local clean, count = {}, 0
			for path, value in values do
				local number = type(path) == "string" and SwingConfig.Clean(path, value)
				if not number then
					fail(`SwingConfig doesn't tune {tostring(path)}, or its value isn't a number`)
				end
				clean[path] = number
				count += 1
			end
			Workspace:SetAttribute("SwingLabTuning", HttpService:JSONEncode(clean))
			print(`[Swing] Lab tuning kept: {count} number(s) differ from SwingConfig's; run python tools/swing_lab_save.py`)
			return `Kept {count} tuned number(s): run python tools/swing_lab_save.py`
		end,
	},
	{
		-- the Lab's Rhythm Streak numbers the server uses (SwingConfig.Tunables with Server = true: the server counts the
		-- streak and applies its damage), set on this test server's SwingConfig ({ [path] = number }, JSON; Studio only)
		Id = "SwingLabStreak", Group = "Swing", Label = "Swing Lab: the streak's server numbers", Hidden = true, NoTarget = true,
		Params = { { Name = "Tuning", Label = "Tuning (JSON)", Kind = "text", MaxLength = 2000, Pattern = "^[%w%p ]*$" } },
		Run = function(_, args)
			studioOnly()
			local ok, values = pcall(HttpService.JSONDecode, HttpService, args.Tuning)
			if not ok or type(values) ~= "table" then
				fail("The numbers aren't readable")
			end
			local clean = {}
			for path, value in values do
				local entry = type(path) == "string" and SwingConfig.TunableByPath[path]
				local number = entry and entry.Server and SwingConfig.Clean(path, value)
				if not number then
					fail(`{tostring(path)} isn't a streak number the server uses`)
				end
				clean[path] = number
			end
			SwingConfig.Apply(clean)
			local streak = SwingConfig.Streak
			return `Streak on the server: a note every {streak.HitsPerStep} strikes ({streak.HitsPerStep * streak.Steps} a cycle), breaks after {streak.BreakGap} s, +{streak.BonusPerStep * 100}% a note, the Crescendo x{streak.Crescendo}`
		end,
	},
	{
		Id = "SendHome", Group = "Player", Label = "Send to their plot",
		Run = function(target)
			if not PlotService.SendHome(target) then
				fail(`{target.Name} has no plot or no character`)
			end
			return `{target.Name} is home`
		end,
	},
	{
		Id = "ShowSave", Group = "Save", Label = "Show the save (all of it goes to Output)",
		Run = function(target)
			dataOf(target)
			local json = HttpService:JSONEncode(PlayerData.Get(target))
			print(`[Debug] {target.Name}'s save: {json}`)
			if #json > SHOW_SAVE_CHARACTERS then
				return string.sub(json, 1, SHOW_SAVE_CHARACTERS) .. "... (the rest is in Output)"
			end
			return json
		end,
	},
	{
		-- Receipts and gifts survive the reset (they stop a purchase paying twice).
		Id = "ResetSave", Group = "Save", Label = "Reset to a fresh save (keeps Robux receipts)",
		Confirm = true,
		Run = function(target)
			dataOf(target)
			if not PlayerData.ResetToNew(target) then
				fail(`Couldn't reset {target.Name}`)
			end
			-- what the world shows follows the fresh save at once: the stations, a new block, the pets
			local data = PlayerData.Edit(target)
			PlotService.RefreshBuildings(target, data)
			IceBlockService.Reroll(target)
			PetService.Publish(target, data)
			return `Reset {target.Name} to a fresh save`
		end,
	},

	-- Progress
	{
		-- The real payout (OfflineEarnings.Pay) as if the target had just come back after N seconds.
		Id = "OfflineEarningsNow", Group = "Progress", Label = "Offline earnings now (as if away N seconds)",
		Params = { amountParam("Seconds", "Seconds away", 1, 30 * 86400, 600) },
		Run = function(target, args)
			dataOf(target)
			local paid = OfflineEarnings.Pay(target, args.Seconds)
			return `{target.Name} earned {tostring(paid or 0)} for {args.Seconds} s away`
		end,
	},
	{
		Id = "OfflineReminderPreview", Group = "Progress", Label = "Offline reminder: show it as if Roblox's menu were open (N seconds; for screenshots)",
		Params = { amountParam("Seconds", "Seconds", 0, 600, 30) },
		Run = function(target, args)
			target:SetAttribute("OfflineReminderPreview", if args.Seconds > 0 then Workspace:GetServerTimeNow() + args.Seconds else nil)
			local perSecond = target:GetAttribute("OfflinePerSecond") or 0
			return `{target.Name}: the offline reminder shows for {args.Seconds} s` .. (if perSecond > 0 then "" else " (it won't: they earn nothing offline, no buildings)")
		end,
	},
	{
		Id = "AnalyticsProgress", Group = "Progress", Label = "Analytics funnels: how far they are logged",
		Run = function(target)
			local funnels = dataOf(target).Funnels or {}
			local waiting = if type(funnels.Waiting) == "table" and #funnels.Waiting > 0 then ` (waiting: {table.concat(funnels.Waiting, ", ")})` else ""
			return `{target.Name}: onboarding {tostring(funnels.Onboarding)} of {#AnalyticsConfig.Onboarding}{waiting}; layers funnel {tostring(funnels.Layers)}, ranks funnel {tostring(funnels.Ranks)}`
		end,
	},
	-- The daily calendar (DailyService; docs/GAME_DESIGN.md "Daily rewards")
	{
		Id = "DailyPretendDay", Group = "Daily", Label = "Daily: pretend today is UTC day N, for everyone here (Studio; 0 = the real day; today is shown)", NoTarget = true,
		Params = { amountParam("Day", "UTC day number (0 = real)", 0, 1_000_000, 0) },
		Run = function(_, args)
			studioOnly()
			Workspace:SetAttribute("StudioDailyDay", if args.Day > 0 then args.Day else nil)
			return `Daily: today is UTC day {DailyService.Today()} (the real day is {DailyRules.Today(os.time())})`
		end,
	},
	{
		Id = "DailySetDay", Group = "Daily", Label = "Daily: set the target's streak (the next day to claim, weeks done) and make today's ready",
		Params = { amountParam("Day", "Next day to claim (1-7)", 1, 7, 7), amountParam("Weeks", "Weeks completed", 0, 100, 0) },
		Run = function(target, args)
			local data = dataOf(target)
			data.Daily.Day, data.Daily.Weeks = args.Day, args.Weeks
			data.Daily.LastClaim = DailyService.Today() - 1
			PlayerData.MarkImportant(target)
			PlayerData.Publish(target)
			return `{target.Name}: day {args.Day} is ready (weeks done {args.Weeks})`
		end,
	},
	{
		Id = "DailyClaimNow", Group = "Daily", Label = "Daily: claim the target's next day now (even if today's is claimed)",
		Run = function(target)
			local result = DailyService.Claim(target, true)
			return `{target.Name}: {result.message}`
		end,
	},
	{
		Id = "DailyOpen", Group = "Daily", Label = "Daily: open the target's Daily window (as the plaza chest does)",
		Run = function(target)
			ReplicatedStorage.GameEvent:FireClient(target, "OpenDaily", {})
			return `{target.Name}'s Daily window opens`
		end,
	},
	{
		Id = "DailyReset", Group = "Daily", Label = "Daily: reset the target's calendar (day 1 ready; optionally forget the exclusive tools)",
		Params = { { Name = "Tools", Label = "Also forget the exclusive tools", Kind = "choice", Choices = onOff, Default = "Off" } },
		Run = function(target, args)
			local data = dataOf(target)
			data.Daily.Day, data.Daily.LastClaim, data.Daily.Weeks = 1, 0, 0
			if args.Tools == "On" then
				table.clear(data.ExclusiveTools)
				data.EquippedExclusive = nil
			end
			PlayerData.MarkImportant(target)
			PlayerData.Publish(target)
			PickService.Refresh(target)
			return `{target.Name}'s calendar is reset{if args.Tools == "On" then ", exclusive tools forgotten" else ""}`
		end,
	},
	{
		Id = "DataStoreRequests", Group = "Progress", Label = "Server: DataStore requests so far (per minute, and the budget left)", NoTarget = true,
		Run = function()
			local minutes = math.max(1 / 60, Workspace.DistributedGameTime / 60)
			local updates, sets, sorted = PlayerData.RequestCount(), LeaderboardService.Requests.SetAsync, LeaderboardService.Requests.GetSortedAsync
			local budget = {}
			for _, kind in { "UpdateAsync", "SetIncrementSortedAsync", "GetSortedAsync" } do
				local ok, left = pcall(function()
					return game:GetService("DataStoreService"):GetRequestBudgetForRequestType(Enum.DataStoreRequestType[kind])
				end)
				table.insert(budget, `{kind} {if ok then left else "?"}`)
			end
			return string.format("In %.1f min with %d players: UpdateAsync %d (%.1f/min), leaderboard SetAsync %d (%.1f/min), GetSortedAsync %d (%.1f/min). Budget left now: %s",
				minutes, #Players:GetPlayers(), updates, updates / minutes, sets, sets / minutes, sorted, sorted / minutes, table.concat(budget, ", "))
		end,
	},
	{
		Id = "PreviewUpdateScreen", Group = "Progress", Label = "Soft shutdown: show everyone the update screen for 10 s",
		Run = function()
			SoftShutdown.PreviewScreen(10)
			return "Update screen shown to everyone for 10 s (nobody is moved)"
		end,
	},
	{
		Id = "PreviewRestartWarning", Group = "Progress", Label = "Soft shutdown: the 'update coming' warning (as if in 5 min)",
		Run = function()
			SoftShutdown.PreviewScheduled(300)
			return "Warning shown to everyone (as if a restart were 5 minutes away; nothing restarts, and no one-minute warning follows)"
		end,
	},
	{
		Id = "AnalyticsFlush", Group = "Progress", Label = "Analytics: send the target's batched crystal events now",
		Run = function(target)
			dataOf(target)
			local sent = Analytics.FlushEconomy(target)
			return `{target.Name}: {sent} crystal events sent ([Analytics] lines in Output in Studio)`
		end,
	},
	{
		Id = "AnalyticsRestart", Group = "Progress", Label = "Analytics funnels: start again (log every step afresh)",
		Run = function(target)
			local data = dataOf(target)
			data.Funnels = AnalyticsRules.New()
			PlayerData.MarkImportant(target)
			return `{target.Name}'s funnels start again (the first step logs on their next join)`
		end,
	},

	-- Codes
	{
		Id = "ResetCodes", Group = "Codes", Label = "Reset redeemed codes (every code works again)",
		Run = function(target)
			local count = CodeService.ResetRedeemed(target)
			return `Forgot {count} redeemed code{if count == 1 then "" else "s"} for {target.Name}`
		end,
	},

	-- Robux (Studio only: passes and receipts here never touch Roblox or a live save)
	{
		Id = "GivePass", Group = "Robux", Label = "Give a game pass (Studio, this session)",
		Params = { passParam() },
		Run = function(target, args)
			studioOnly()
			local pass = passOf(args.Pass)
			GamePasses.SetStudioOverride(target, args.Pass, true)
			return `{target.Name} owns {pass.Name} (this session)`
		end,
	},
	{
		Id = "RemovePass", Group = "Robux", Label = "Remove a game pass (Studio, this session)",
		Params = { passParam() },
		Run = function(target, args)
			studioOnly()
			local pass = passOf(args.Pass)
			GamePasses.SetStudioOverride(target, args.Pass, false)
			return `{target.Name} doesn't own {pass.Name} (this session)`
		end,
	},
	{
		Id = "SimulateReceipt", Group = "Robux", Label = "Simulate a receipt (the target is the buyer)",
		Params = {
			productParam(),
			{ Name = "GiftTo", Label = "Gift to user id (0 = for themselves; Studio test players are -1, -2...)", Kind = "number", Min = -1e12, Max = 1e12, Integer = true, Default = 0 },
		},
		Run = function(target, args)
			studioOnly()
			local product = productOf(args.Product)
			local gift = args.GiftTo ~= 0
			if gift then
				-- As the shop does: the recipient is saved in the buyer's record before the "prompt".
				local ok, problem = Gifting.Prepare(target, product, Players:GetPlayerByUserId(args.GiftTo))
				if not ok then
					fail(problem or "The gift couldn't be started")
				end
				Gifting.PromptFinished(target, product, true)
			end
			local decision, note, purchaseId = Receipts.Simulate(target, product, { gift = gift })
			lastSimulated[target] = { product = product, gift = gift, purchaseId = purchaseId }
			return receiptResult(decision, note, purchaseId)
		end,
	},
	{
		-- The shop's whole purchase (its checks, the prompt's hooks, then the receipt), simulated even for an item with a
		-- real id: Studio's own test prompt can't be clicked from a script. Double Welcome Back needs this (its receipt
		-- only pays an offer that was prompted); "Simulate a receipt" alone is a receipt with no prompt.
		Id = "SimulatePurchase", Group = "Robux", Label = "Simulate a purchase from the shop (prompt, then receipt)",
		Params = { productParam() },
		Run = function(target, args)
			studioOnly()
			local product = productOf(args.Product)
			local result = RobuxShop.SimulatePurchase(target, product.Key)
			if result.purchaseId then
				lastSimulated[target] = { product = product, gift = false, purchaseId = result.purchaseId }
			end
			return `{target.Name} {product.Name}: {if result.ok then "bought" else "refused"} ({result.message})`
		end,
	},
	{
		Id = "RobuxPerks", Group = "Robux", Label = "Show the target's Robux perks and every damage and crystal multiplier",
		Run = function(target)
			local data = dataOf(target)
			local owned = {}
			for _, pass in MonetizationConfig.Passes do
				if GamePasses.Owns(target, pass.Key) then
					table.insert(owned, pass.Key .. (if data.GiftedPasses[pass.Key] then " (gift)" else ""))
				end
			end
			local saveCrystals = EconomyRules.CrystalMultiplier(data, 1)
			local crystals = Economy.CrystalMultiplier(target, data)
			local pets = EconomyRules.DamageMultiplier(data, 1)
			local damage = Economy.DamageMultiplier(target, data)
			local friends, referrals = SocialService.FriendMultiplier(target), SocialService.ReferralMultiplier(target)
			return string.format(
				"%s: passes [%s]; Mythic Blocks waiting %d; Auto Pick %d taps/s; luck x%.2f | damage: pets %.3f x Comet Power %.2f = %.3f | crystals per damage: save %.3f x passes %.2f x server rush %.2f x friends here %.2f (%d) x referrals %.2f (%d) x other extras (group) %.3f = %.3f",
				target.Name, table.concat(owned, ", "), data.MythicBlocks, RobuxPerks.AutoTapsPerSecond(target), LuckService.Multiplier(target),
				pets, damage / pets, damage,
				saveCrystals, RobuxPerks.PassMultiplier(target), RobuxPerks.ServerRushMultiplier(),
				friends, SocialService.FriendsHere(target), referrals, data.Referrals.Count,
				crystals / saveCrystals / (RobuxPerks.PassMultiplier(target) * RobuxPerks.ServerRushMultiplier() * friends * referrals),
				crystals)
		end,
	},
	{
		Id = "DuplicateReceipt", Group = "Robux", Label = "Simulate a duplicate receipt (the same PurchaseId again)",
		Params = {
			{ Name = "PurchaseId", Label = "PurchaseId (blank = the target's last simulated one)", Kind = "text", MaxLength = 64, Pattern = "^[%w%-]*$", Optional = true },
			productParam("Product (only used with a typed PurchaseId)"),
			{ Name = "Gift", Label = "A gift receipt? (only used with a typed PurchaseId)", Kind = "choice", Choices = onOff, Default = "Off" },
		},
		Run = function(target, args)
			studioOnly()
			local replay = lastSimulated[target]
			if args.PurchaseId ~= "" then
				replay = { product = productOf(args.Product), gift = args.Gift == "On", purchaseId = args.PurchaseId }
			end
			if not replay then
				fail(`{target.Name} has no simulated receipt yet; simulate one first (or type its PurchaseId)`)
			end
			local decision, note, purchaseId = Receipts.Simulate(target, replay.product, { gift = replay.gift, purchaseId = replay.purchaseId })
			return receiptResult(decision, note, purchaseId)
		end,
	},

	-- Testing switches (Studio only: Workspace attributes, never saved). Set during Play they last until
	-- Stop; set them in Edit (Workspace > Attributes) to have them from the start of a Play.
	{
		Id = "FreshSave", Group = "Testing switches", Label = "Fresh save: the next join plays as a brand-new player (throwaway record)",
		NoTarget = true,
		Params = { stateParam() },
		Run = function(_, args)
			return studioSwitch("StudioFreshSave", "Fresh save on the next join", args.State)
		end,
	},
	{
		-- (Fresh Player mode hides this menu from the next join: switch it off again in Edit, Workspace > Attributes)
		Id = "FreshPlayer", Group = "Testing switches",
		Label = "Fresh Player mode on the next join: a fresh save, owned passes ignored, no debug or admin window",
		NoTarget = true,
		Params = { stateParam() },
		Run = function(_, args)
			return studioSwitch("StudioFreshPlayer", "Fresh Player mode on the next join", args.State)
		end,
	},
	{
		Id = "DaysSinceJoin", Group = "Testing switches", Label = "Pretend every player joined N days ago (-1 = off)",
		NoTarget = true,
		Params = { amountParam("Days", "Days since joining", -1, 3650, 1) },
		Run = function(_, args)
			studioOnly()
			Workspace:SetAttribute("StudioDaysSinceJoin", if args.Days >= 0 then args.Days else nil)
			return if args.Days >= 0 then `Every player counts as joined {args.Days} days ago` else "Days since joining: real"
		end,
	},
	{
		Id = "UseLiveSaves", Group = "Testing switches", Label = "Use LIVE saves on the next join (only on purpose!)",
		NoTarget = true, Confirm = true,
		Params = { { Name = "State", Label = "State", Kind = "choice", Choices = onOff, Default = "Off" } },
		Run = function(_, args)
			return studioSwitch("StudioUseLiveSaves", "Live saves on the next join", args.State)
		end,
	},
	{
		-- Studio: the next join of a save that has a leave time counts as away this long (0 = off).
		Id = "FakeTimeAway", Group = "Testing switches", Label = "Fake time away on the next join (seconds, 0 = off)",
		NoTarget = true,
		Params = { amountParam("Seconds", "Seconds away", 0, 30 * 86400, 3600) },
		Run = function(_, args)
			studioOnly()
			Workspace:SetAttribute("StudioTimeAway", if args.Seconds > 0 then args.Seconds else nil)
			return if args.Seconds > 0 then `The next join counts as {args.Seconds} s away` else "Fake time away off"
		end,
	},
	{
		-- Everyone counts as living where paid random items are restricted (PaidRandomPolicy).
		Id = "PaidRandomRestricted", Group = "Testing switches", Label = "Paid random items restricted (region)",
		NoTarget = true,
		Params = { stateParam() },
		Run = function(_, args)
			return studioSwitch("StudioPaidRandomRestricted", "Paid random items restricted", args.State)
		end,
	},
	{
		-- The passes Roblox says this account owns are ignored (the developer owns every pass), at once.
		Id = "IgnoreOwnedPasses", Group = "Testing switches", Label = "Ignore owned passes: play as a player without passes",
		NoTarget = true,
		Params = { stateParam() },
		Run = function(_, args)
			return studioSwitch("StudioIgnoreOwnedPasses", "Owned passes ignored", args.State)
		end,
	},

	-- Building attacks (BuildingAttacks: every building attacking the ice; Studio only)
	{
		Id = "AttacksShowAll", Group = "Building attacks", Label = "Building attacks: show all (all eight buildings at a tier, none faded)",
		Params = {
			amountParam("Tier", "Tier (1-5: 1, 10, 25, 50, 100 owned; 5 = the dark towers)", 1, 5, 5),
			amountParam("Upgrades", "Each building's upgrades bought (5 = its signature; with tier 5, Masterwork)", 0, 5, 0),
			amountParam("Level", "Block level (high, so the block lasts while you watch)", 1, 1000, 400),
			{ Name = "Unfaded", Label = "Every station unfaded (Off: the lower ones fade, as owned)", Kind = "choice", Choices = onOff, Default = "On" },
		},
		Run = function(target, args)
			studioOnly()
			local data = dataOf(target)
			local owned = BuildingConfig.StationMilestones[args.Tier]
			local isBuildingUpgrade = {}
			for _, building in BuildingConfig.Buildings do
				data.Buildings[building.Id] = owned
				for index = 1, 5 do
					isBuildingUpgrade[building.Id .. "Upgrade" .. index] = true
				end
			end
			local kept = {}
			for _, id in data.Upgrades do
				if not isBuildingUpgrade[id] then
					table.insert(kept, id)
				end
			end
			for _, building in BuildingConfig.Buildings do
				for index = 1, args.Upgrades do
					table.insert(kept, building.Id .. "Upgrade" .. index)
				end
			end
			data.Upgrades = kept
			data.BlockLevel = args.Level
			data.CurrentBlock = nil -- (the block rolls again at this level)
			PlotService.SetShowAll(target, args.Unfaded == "On")
			PlotService.RefreshBuildings(target, data)
			PlayerData.MarkImportant(target)
			PlayerData.Publish(target)
			return `{target.Name}: all eight buildings at tier {args.Tier} ({owned} owned), {args.Upgrades} upgrade(s) each, block level {args.Level}, {if args.Unfaded == "On" then "none faded" else "faded as owned"}`
		end,
	},
	{
		Id = "AttacksPilot", Group = "Building attacks",
		Label = "Building attacks: the pilot (only the Wrecking Crane and the Flamethrower Turret, at a tier, unfaded)",
		Params = {
			amountParam("Tier", "Tier (1-5: 1, 10, 25, 50, 100 owned; 5 = the dark towers)", 1, 5, 3),
			amountParam("Upgrades", "Each one's upgrades bought (5 = its signature; with tier 5, Masterwork)", 0, 5, 5),
			amountParam("Level", "Block level (high, so the block lasts while you watch)", 1, 1000, 400),
		},
		Run = function(target, args)
			studioOnly()
			local data = dataOf(target)
			local pilot = { WreckingCrane = true, FlamethrowerTurret = true }
			local owned = BuildingConfig.StationMilestones[args.Tier]
			local isBuildingUpgrade = {}
			for _, building in BuildingConfig.Buildings do
				data.Buildings[building.Id] = if pilot[building.Id] then owned else nil
				for index = 1, 5 do
					isBuildingUpgrade[building.Id .. "Upgrade" .. index] = true
				end
			end
			local kept = {}
			for _, id in data.Upgrades do
				if not isBuildingUpgrade[id] then
					table.insert(kept, id)
				end
			end
			for id in pilot do
				for index = 1, args.Upgrades do
					table.insert(kept, id .. "Upgrade" .. index)
				end
			end
			data.Upgrades = kept
			data.BlockLevel = args.Level
			data.CurrentBlock = nil -- (the block rolls again at this level)
			PlotService.SetShowAll(target, true)
			PlotService.RefreshBuildings(target, data)
			PlayerData.MarkImportant(target)
			PlayerData.Publish(target)
			return `{target.Name}: the Wrecking Crane and the Flamethrower Turret at tier {args.Tier} ({owned} owned), {args.Upgrades} upgrade(s) each, nothing else built, block level {args.Level}`
		end,
	},
	{
		Id = "AttacksOff", Group = "Building attacks", Label = "Building attacks: off (the old hit bursts at the station only, to compare)",
		NoTarget = true,
		Params = { stateParam() },
		Run = function(_, args)
			studioSwitch("StudioNoBuildingAttacks", "Building attacks off", args.State)
			return if args.State == "On" then "Building attacks off: the old hit bursts at the stations" else "Building attacks on"
		end,
	},

	-- Player
	{
		Id = "TeleportToPlayer", Group = "Player", Label = "Teleport the target next to another player",
		Params = { { Name = "To", Label = "The other player's user id (Studio test players are -1, -2...)", Kind = "number", Min = -1e12, Max = 1e12, Integer = true, Default = -1 } },
		Run = function(target, args)
			local other = Players:GetPlayerByUserId(args.To)
			if not other or other == target then
				fail("Pick another player who is in this server")
			end
			local destination = rootOf(other).CFrame * CFrame.new(0, 0, -4)
			rootOf(target)
			target.Character:PivotTo(destination)
			return `Teleported {target.Name} to {other.Name}`
		end,
	},
	{
		Id = "SetWalkSpeed", Group = "Player", Label = "Set walk speed (until respawn)",
		Params = { amountParam("Speed", "Speed", 1, 200, 16) },
		Run = function(target, args)
			humanoidOf(target).WalkSpeed = args.Speed
			return `{target.Name}'s walk speed is {args.Speed}`
		end,
	},
	{
		Id = "Respawn", Group = "Player", Label = "Respawn",
		Run = function(target)
			humanoidOf(target)
			target:LoadCharacter()
			return `Respawned {target.Name}`
		end,
	},
	-- Video: helpers for recording the game page's video (Studio only; VideoService, VideoTools.client). Everything
	-- they change resets when the player leaves Play.
	{
		Id = "VideoHud", Group = "Video", Label = "Hide or show the whole HUD (F2 still opens this menu)",
		Params = { { Name = "Hud", Label = "HUD", Kind = "choice", Choices = { { Value = "Hide", Label = "Hide" }, { Value = "Show", Label = "Show" } }, Default = "Hide" } },
		Run = function(target, args)
			studioOnly()
			VideoService.Hud(target, args.Hud == "Show")
			return if args.Hud == "Show" then `{target.Name}'s HUD is back` else `{target.Name}'s HUD is hidden (F2 > Video to bring it back)`
		end,
	},
	{
		Id = "VideoComet", Group = "Video", Label = "Spawn an Ice Comet now", NoTarget = true,
		Run = function()
			studioOnly()
			if not IceCometService.SpawnNow() then
				fail("An Ice Comet is already standing in the plaza")
			end
			return "An Ice Comet is on its way"
		end,
	},
	{
		Id = "VideoBlock", Group = "Video", Label = "Put a Legendary or Mythic block on the plot (one of its creatures at random)",
		Params = { { Name = "Rarity", Label = "Rarity", Kind = "choice", Choices = { { Value = "Legendary", Label = "Legendary" }, { Value = "Mythic", Label = "Mythic" } }, Default = "Mythic" } },
		Run = function(target, args)
			studioOnly()
			local message, problem = VideoService.PutBlock(target, args.Rarity)
			if not message then
				fail(problem)
			end
			return message
		end,
	},
	{
		Id = "VideoGiants", Group = "Video", Label = "Equip all four giants (Wyrm, Phoenix, Kitsune, Titan)",
		Run = function(target)
			studioOnly()
			local message, problem = VideoService.EquipGiants(target)
			if not message then
				fail(problem)
			end
			return message
		end,
	},
	{
		Id = "VideoRescue", Group = "Video", Label = "Start a rescue at the plot's block (breaks it now)",
		Run = function(target)
			studioOnly()
			VideoService.Snapshot(target)
			if not IceBlockService.Shatter(target) then
				fail("No block on the mound right now (the sled is still bringing it)")
			end
			return `{target.Name}'s block breaks`
		end,
	},
	{
		Id = "VideoLook", Group = "Video", Label = "Day-night look for everyone: pink dusk, day or night",
		NoTarget = true,
		Params = { { Name = "Look", Label = "Look", Kind = "choice", Choices = videoLooks, Default = "PinkDusk" } },
		Run = function(_, args)
			studioOnly()
			if not LightingService.SetLook(args.Look) then
				fail("There's no look called " .. tostring(args.Look))
			end
			return `Everyone sees {args.Look} now`
		end,
	},
	{
		Id = "VideoCamera", Group = "Video", Label = "A smooth camera move (orbit the plot, push in on the ice, fly over the plaza); it holds its last frame until Stop",
		Params = {
			{ Name = "Move", Label = "Move", Kind = "choice", Choices = videoMoves, Default = videoMoves[1].Value },
			amountParam("Seconds", "Seconds (0 = the move's own)", 0, 120, 0),
		},
		Run = function(target, args)
			studioOnly()
			local message, problem = VideoService.Camera(target, args.Move, if args.Seconds > 0 then args.Seconds else nil)
			if not message then
				fail(problem)
			end
			return message
		end,
	},
	{
		Id = "VideoShot", Group = "Video", Label = "Video: storyboard shot N (the store video: sets the world, block, pets, look, HUD and camera up, then starts in 3 s)",
		Params = { { Name = "Shot", Label = "Shot", Kind = "choice", Choices = videoShots, Default = "1" } },
		Run = function(target, args)
			studioOnly()
			local message, problem = VideoService.Shot(target, tonumber(args.Shot) or 1)
			if not message then
				fail(problem)
			end
			return message
		end,
	},
	-- Christmas (EventService, AdventService): the event for this test server, Present Blocks, the advent calendar.
	{
		Id = "ChristmasSwitch", Group = "Christmas", Label = "Christmas event: on or off, this test server",
		NoTarget = true,
		Params = { { Name = "State", Label = "State", Kind = "choice", Choices = {
			{ Value = "On", Label = "On" }, { Value = "Off", Label = "Off" },
		}, Default = "Off" } },
		Run = function(_, args)
			studioOnly()
			EventService.SetHere("Christmas", args.State)
			return `Christmas is {if EventService.IsOn("Christmas") then "ON" else "off"} ({string.lower(args.State)})`
		end,
	},
	{
		Id = "ChristmasPresentBlock", Group = "Christmas", Label = "Make the next block a Present Block (it rolls now; the event must be on)",
		Run = function(target)
			dataOf(target)
			if not EventService.IsOn("Christmas") then
				fail("The Christmas event is off: turn it on first")
			end
			IceBlockService.ForceNextPresent(target)
			IceBlockService.Reroll(target)
			return `{target.Name}'s block is a Present Block`
		end,
	},
	{
		Id = "SantaHatCheck", Group = "Christmas", Label = "Santa hat: put the target's on again and print how it fits",
		Run = function(target)
			local character = target.Character
			if not character then
				fail(`{target.Name} has no character`)
			end
			local on = EventService.IsOn("Christmas")
			PlayerHats.Dress(character, false)
			PlayerHats.Dress(character, on)
			local fit = PlayerHats.Fit(character)
			if not fit then
				fail(`{target.Name}'s character has no head`)
			end
			local accessories = 0
			for _, child in character:GetChildren() do
				if child:IsA("Accessory") and child:GetAttribute("SantaHat") ~= true then
					accessories += 1
				end
			end
			if fit.Skip then
				return string.format("%s: no Santa hat (%s); %d own accessories, untouched (event %s)",
					target.Name, fit.Skip, accessories, if on then "on" else "off")
			end
			return string.format("%s: head %.2f wide, rim %.2f wide, lifted %.2f onto hair; %d own accessories, untouched (event %s)",
				target.Name, fit.HeadWidth, fit.Width, fit.Lift, accessories, if on then "on" else "off")
		end,
	},
	{
		Id = "AdventPretendDay", Group = "Christmas", Label = "Advent: pretend today is day N of December (0 = the real date)",
		NoTarget = true,
		Params = { { Name = "Day", Label = "Day", Kind = "number", Min = 0, Max = 25, Integer = true, Default = 0 } },
		Run = function(_, args)
			studioOnly()
			Workspace:SetAttribute("StudioAdventDay", if args.Day > 0 then args.Day else nil)
			return if args.Day > 0 then `The advent calendar thinks today is {args.Day} December` else "The advent calendar follows the real date"
		end,
	},
	{
		Id = "AdventReset", Group = "Christmas", Label = "Advent: close every door again",
		Run = function(target)
			dataOf(target)
			return `Closed {AdventService.Reset(target)} door(s) for {target.Name}`
		end,
	},

	-- World (WorldDressingService): the world's dressing.
	{
		Id = "WorldSeasonal", Group = "World", Label = "World: the seasonal set on or off, this test server (Config = follow the config)",
		NoTarget = true,
		Params = { { Name = "State", Label = "State", Kind = "choice", Choices = {
			{ Value = "On", Label = "On" }, { Value = "Off", Label = "Off" }, { Value = "Config", Label = "Config" },
		}, Default = "Off" } },
		Run = function(_, args)
			studioOnly()
			WorldDressingService.SetSeasonal(if args.State == "Config" then nil elseif args.State == "On" then true else false)
			local shown = WorldDressingService.SeasonalShown()
			return `The seasonal set is {if shown then "SHOWN" else "hidden"} ({string.lower(args.State)}; Christmas {if EventService.IsOn("Christmas") then "on" else "off"})`
		end,
	},
	{
		Id = "WorldBuilt", Group = "World", Label = "World: print what the dressing built",
		NoTarget = true,
		Run = function()
			local lines = WorldDressingService.Built()
			for _, line in lines do
				print("[World]", line)
			end
			return `{#lines} builder model(s) (the list in Output)`
		end,
	},
	{
		Id = "WorldHallOfFame", Group = "World", Label = "World: refresh the Hall of Fame and print who stands on it",
		NoTarget = true,
		Run = function()
			local fame = WorldDressingService.Builder("HallOfFame")
			if not fame then
				fail("The Hall of Fame isn't built")
			end
			fame.Refresh()
			return table.concat(fame.Shown(), "; ")
		end,
	},
	{
		Id = "WorldWanderers", Group = "World", Label = "World: print the pets wandering in the target's plot",
		Run = function(target)
			local index = PlotService.IndexOf(target)
			local pets = WorldDressingService.Builder("PlotPets")
			if not (index and pets) then
				fail(`{target.Name} has no plot (or the wandering pets aren't running)`)
			end
			local names = {}
			for _, pet in pets.ListFor(index) do
				table.insert(names, (if pet.Golden then "Golden " else "") .. (if pet.Variant then pet.Variant .. " " else "") .. pet.CreatureId)
			end
			return `Plot {index}: {if #names > 0 then table.concat(names, ", ") else "nobody wandering"}`
		end,
	},
}

-- Lookup by id, and the catalogue the menu draws from (everything but Run).
local byId, catalog = {}, {}
for _, action in ACTIONS do
	assert(byId[action.Id] == nil, "duplicate debug action " .. action.Id)
	byId[action.Id] = action
	if action.Hidden then
		continue
	end
	table.insert(catalog, {
		Id = action.Id,
		Group = action.Group,
		Label = action.Label,
		Params = action.Params or {},
		NoTarget = action.NoTarget == true,
		Confirm = action.Confirm == true,
	})
end

return {
	ById = byId,
	Catalog = catalog,
}
