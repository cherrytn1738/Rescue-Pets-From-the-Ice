--[[
IceBlockService: each player's ice block (docs/GAME_DESIGN.md, "The ice block", "Glacier depth" and
"Technical design"). Server only.

 - A block has a level (the save's BlockLevel), HP (LayerConfig.BlockHp) and a creature inside,
   rolled when the block arrives (BlockRules, from the layer's odds with the player's luck: LuckService,
   SetLuck; a Mythic Block bought and waiting (data.MythicBlocks) rolls from that product's own odds
   instead) and saved as CurrentBlock, so a rejoin finds the same block with the same HP left. The roll
   is final. On the first run (0 rebirths), the block for rescue CreatureConfig.FirstRunGuarantee.ByRescue
   holds at least a Rare if none has been rescued yet. Luck never touches a Mythic Block, a Present Block or that
   guaranteed Rare (LuckRules.ForBlock).
 - The pity (LayerConfig.Pity, BlockRules.NextFloor): every rescue from Ancient Ice (level 21) down without an Epic or
   better counts one (the save's Pity, BlockRules.PityAfter; blocks above don't count, any Epic or better resets it);
   once the limit less one have been counted (BlockRules.PityLimit: 6 until the book has an Epic or better, the first
   run's guaranteed Epic, then 50), the next block from the ice there rolls as usual, with luck, and a lower result is
   raised to Epic (kind "Pity", CurrentBlock.Pity; its reveal says "Guaranteed!" when raised, RevealRules.IsGuaranteed).
   It goes before a waiting Mythic Block and is never wrapped as a Present, so the player attributes PityLeft (within
   how many counted rescues, BlockRules.PityLeft) and PityBlock (the block in progress, or the next, is the pity's) are
   always true.
 - Damage(player, data, amount): taps and buildings hit the block for `amount` times the damage multiplier
   (Economy.DamageMultiplier: the pets' breaking bonus, Comet Power); every point of damage dealt pays one crystal
   times the crystal multiplier (Economy.CrystalMultiplier). Nothing is hit while the next block is on its sled.
 - The final blow is the player's own (docs/GAME_DESIGN.md, "The rescue"): only a hit of theirs (PLAYER_HITS: a tap
   through TapService's checks, or the Auto Pick pass's taps) breaks the block. A hit from anything else (the buildings)
   that would reach 0 HP holds it on its last sliver (HELD_HP) instead, crystals still paid for every point, until their
   next hit rescues it (state.awaitingTap; the plot attribute AwaitTap: the clients' "TAP!" prompt and ready cue).
   Shatter Now (Shatter) rescues at once. So buildings never break blocks faster than the reveals play.
 - At 0 HP the creature is rescued (PetService.Rescue), a crystal fountain worth BurstSeconds of
   income is paid, the level goes up, and the next block arrives after the sled ride
   (EconomyRules.SledSeconds). A creature that can't join the pets (PetService.HasRoom: the inventory over its
   limit with nothing to make room) is never lost: the block holds on its last sliver (HELD_HP), crystals still
   drop, and the owner is told to delete a pet; Shatter Now waits too.
 - The block's state is copied to the plot's Block folder as attributes (every client draws it):
   Present, Level, CreatureId, Rarity, Layer, Hp, HpMax, Stage (0-4 crack stages), ArriveAt, AwaitTap (held on its
   sliver for the owner's final blow; false while a full inventory holds it: that notice comes first), MythicBlock (a Mythic
   Block bought with Robux: CurrentBlock.Mythic), PresentBlock (a Present Block, CurrentBlock.Present: while the
   Christmas event is on, EventConfig.Christmas.PresentBlock.Chance of new blocks arrive wrapped, with a holiday
   creature inside (EventRules.PresentCreature); never a bought Mythic Block or the first run's guaranteed Rare. A
   player's first one comes early (EventRules.FirstPresentDue: the block after their first rescue).
   When the event ends, a Present Block still on the mound is unwrapped: a normal creature from its layer, the
   same HP left), RescuedPresent (the block just broken was a Present Block: the clients' festive burst),
   GrandRarity and GrandAt (a Legendary or Mythic was just rescued: RouletteConfig.Grand; the server time it was, so
   every other client shows the grand beam and sparks over the plot for a few seconds: RareWatch.client).
   Player attributes BlockLevel, BlockHp, BlockHpMax for the HUD.
 - Events to the owner on GameEvent: "Rescue", "NewLayer"; to everyone else: "Announce" (a Legendary or
   Mythic block arrived, with its PlotIndex, so others can come and watch: RareWatch.client; and again
   with Freed = true when it breaks). The owner isn't told to follow the beam to their own block.
]]
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local BlockRules = require(ReplicatedStorage.BlockRules)
local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local EventConfig = require(ReplicatedStorage.EventConfig)
local EventRules = require(ReplicatedStorage.EventRules)
local LayerConfig = require(ReplicatedStorage.LayerConfig)
local LuckRules = require(ReplicatedStorage.LuckRules)
local RevealRules = require(ReplicatedStorage.RevealRules)
local RouletteConfig = require(ReplicatedStorage.RouletteConfig)
local RouletteRules = require(ReplicatedStorage.RouletteRules)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)
local VariantRules = require(ReplicatedStorage.VariantRules)
local TitleRules = require(ReplicatedStorage.TitleRules)
local MapConfig = require(ReplicatedStorage.MapConfig)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local Announcements = require(script.Parent.Announcements)
local Economy = require(script.Parent.Economy)
local EventService = require(script.Parent.EventService)
local PetService = require(script.Parent.PetService)
local PlayerData = require(script.Parent.PlayerData)
local PlotService = require(script.Parent.PlotService)

local IceBlockService = {}

local gameEvent = ReplicatedStorage:WaitForChild("GameEvent") :: RemoteEvent
local random = Random.new()
local states = {} -- [player] = { arriveAt = os.clock() time or nil, layer = number }
local rollOverride = {} -- [player] = creature id (debug: "pick the creature inside")
local presentOverride = {} -- [player] = true (debug: the next block is a Present Block)
local CHRISTMAS = EventConfig.Christmas
local luckOf = function(_: Player): number -- the player's luck multiplier (LuckService, through SetLuck)
	return 1
end
local rescueListeners = {}
local HELD_HP = LayerConfig.Block.HeldHp -- a block that waits for the player's hit (or for room) keeps this much HP
local HELD_NOTICE_SECONDS = 20 -- at most one "delete a pet" notice this often
local FULL_TEXT = "Too many pets! Delete a pet to free this creature."
-- The player's own hits: only these deal the final blow (TapService: "Taps" through its range and rate checks, and the
-- Auto Pick pass's taps). Anything else ("Buildings") holds the block on its last sliver for them.
local PLAYER_HITS = { Taps = true, AutoPick = true }

-- A GameEvent to every player but `owner` (the "come and watch" announcements are for the others).
local function fireOthers(owner: Player, name: string, payload)
	for _, other in Players:GetPlayers() do
		if other ~= owner then
			gameEvent:FireClient(other, name, payload)
		end
	end
end

local function layerFor(data)
	return LayerConfig.LayerForLevel(data.BlockLevel, data.MaxLayerOpened)
end

-- The luck a block of this kind rolls with (LuckRules.ForBlock: a "Normal" block and the pity's have luck; a Mythic
-- Block, a Present Block and the first run's guaranteed Rare roll without it).
local function luckFor(player: Player, kind: string): number
	if not LuckRules.TakesLuck(kind) then
		return 1
	end
	local ok, luck = pcall(luckOf, player)
	return LuckRules.ForBlock(kind, if ok then luck else 1)
end

-- luck(player) -> the player's luck multiplier (LuckService.Multiplier).
function IceBlockService.SetLuck(callback)
	luckOf = callback
end

-- callback(player, data, creatureId, pet, first) after every rescue.
function IceBlockService.OnRescue(callback)
	table.insert(rescueListeners, callback)
end

-- Copies the block's state to the plot (for every client) and to the player's HUD attributes.
local function publish(player: Player, data)
	local plot = PlotService.PlotOf(player)
	local state = states[player]
	if not plot or not state then
		return
	end
	local folder = plot.Block
	local block = data.CurrentBlock
	local present = block ~= nil and state.arriveAt == nil
	local hpMax = EconomyRules.BlockHp(data)
	folder:SetAttribute("Present", present)
	folder:SetAttribute("Level", data.BlockLevel)
	folder:SetAttribute("Layer", layerFor(data).Number)
	folder:SetAttribute("HpMax", hpMax)
	if block then
		local creature = CreatureConfig.Get(block.CreatureId)
		folder:SetAttribute("CreatureId", block.CreatureId)
		folder:SetAttribute("Rarity", creature.Rarity)
		folder:SetAttribute("Hp", block.HpLeft)
		folder:SetAttribute("Stage", BlockRules.CrackStage(block.HpLeft, hpMax))
		folder:SetAttribute("MythicBlock", block.Mythic == true)
		folder:SetAttribute("PresentBlock", block.Present == true)
	end
	-- held for the owner's final blow (not while a full inventory holds it: that notice comes first)
	local awaiting = state.awaitingTap == true and present and block ~= nil and PetService.HasRoom(data, block.CreatureId)
	folder:SetAttribute("AwaitTap", awaiting)
	folder:SetAttribute("BuildingsOn", state.buildingsOn == true and present)
	folder:SetAttribute("ArriveAt", if state.arriveAt then Workspace:GetServerTimeNow() + (state.arriveAt - os.clock()) else 0)
	player:SetAttribute("BlockLevel", data.BlockLevel)
	-- the head start (RebirthConfig.HeadStart): the level it runs to while the player is below it, for the HUD's chip;
	-- the plot's HeadStart for the block's look on every screen
	local headStart = EconomyRules.InHeadStart(data)
	player:SetAttribute("HeadStartTo", if headStart then EconomyRules.HeadStartTo(data) else nil)
	folder:SetAttribute("HeadStart", headStart)
	-- the pity's promise (the Luck window): the most rescues until an Epic or better, this block included (between
	-- blocks, the next block is the pity's when it is due)
	local pityBlock = if block then block.Pity == true else BlockRules.PityDue(data.Pity, layerFor(data).Number, data.BookSeen) ~= nil
	player:SetAttribute("PityLeft", BlockRules.PityLeft(data.Pity, pityBlock, data.BookSeen))
	player:SetAttribute("PityBlock", if pityBlock then true else nil)
	player:SetAttribute("BlockHp", if block then block.HpLeft else hpMax)
	player:SetAttribute("BlockHpMax", hpMax)
end

-- The reveal's "1 in X" for a creature from a roll of this kind (RevealRules), and whether luck raised it.
-- The luck a block's variant rolls with: the player's full luck on a normal block and the pity's (the rarity gets only
-- its square root: BlockRules.Odds); none on a Mythic Block (published odds), a Present Block or the first run's
-- guaranteed Rare.
local function variantLuck(kind: string, luck: number): number
	return if LuckRules.TakesLuck(kind) then luck else 1
end

-- -> the creature x variant "1 in X" (what the reveal's rules use), whether luck helped, and the exact result's
-- (creature x variant x title: what every player sees) when a title is given
local function oneInFor(kind: string, creature, layerNumber: number, luck: number, variant: string?, title: string?): (number?, boolean, number?)
	local args = { Layer = layerNumber, Rarity = creature.Rarity, Luck = luck, CreatureId = creature.Id }
	if kind == "MythicBlock" then
		local product = MonetizationConfig.GetProduct("MythicBlock")
		args.Odds = product and product.Odds
	elseif kind == "Present" then
		for _, entry in EventRules.PresentChance(CHRISTMAS, layerNumber, CreatureConfig) do
			if entry.Id == creature.Id then
				args.Chance = entry.Chance
			end
		end
	end
	-- the real odds of the result: the creature's (with luck) x the variant's (with luck)
	local id = VariantRules.IdOf(variant)
	local chance = RevealRules.ResultChance(kind, args, id, variantLuck(kind, luck))
	local oneIn = VariantRules.OneIn(chance)
	local helped = RevealRules.Lucky(RevealRules.LuckHelped(kind, creature.Rarity, luck), id, title, variantLuck(kind, luck))
	local exact = if title then VariantRules.OneIn(RevealRules.ResultChance(kind, args, id, variantLuck(kind, luck), title)) else nil
	return oneIn, oneIn ~= nil and helped, exact
end

-- Celestial and up: every server hears it (MessagingService through Announcements.Broadcast: never published from Studio),
-- the finder's name filtered for broadcast first (a name that can't be filtered isn't sent at all).
local function announceEverywhere(player: Player, variantName: string, creatureName: string, oneIn: number?)
	local ok, filtered = pcall(function()
		local result = TextService:FilterStringAsync(player.DisplayName, player.UserId)
		return result:GetNonChatStringForBroadcastAsync()
	end)
	if not ok or type(filtered) ~= "string" or filtered == "" then
		return
	end
	local odds = if oneIn then " " .. VariantRules.Format(oneIn) .. "!" else ""
	local article = if string.match(variantName, "^[AEIOUaeiou]") then "an" else "a"
	Announcements.Broadcast(string.upper(variantName) .. "!", `{filtered} found {article} {string.upper(variantName)} {creatureName}!{odds}`,
		{ WaitForWindows = true })
end

-- [player] = variant id (debug: "force the next block's creature and variant")
local variantOverride = {}
function IceBlockService.ForceNextVariant(player: Player, variant: string)
	variantOverride[player] = VariantRules.IdOf(variant)
end

-- [player] = title id (debug: "force the next block's ... title")
local titleOverride = {}
function IceBlockService.ForceNextTitle(player: Player, title: string?)
	titleOverride[player] = TitleRules.IdOf(title)
end

-- Rolls the creature for a new block at the player's current level. quiet: no "Your Mythic Block arrived" notice
-- (a rank's free Mythic Block, rolled straight after the rebirth: its "Free Mythic Block!" banner already says it).
local function rollBlock(player: Player, data, quiet: boolean?)
	local layer = layerFor(data)
	local creature
	local forced = rollOverride[player]
	local mythicBlock = MonetizationConfig.GetProduct("MythicBlock")
	local fromMythicBlock = false
	local wrapped = false
	local kind, rolledLuck = "Normal", 1 -- (how it was rolled, for the reveal's "1 in X")
	local guaranteed = false -- (the first run's guaranteed Rare or a pity-raised Epic: "Guaranteed!" in place of a "1 in X")
	local pityBlock = false
	states[player].awaitingTap = nil -- (a new block: nothing waits for a final blow)
	-- what the next block from the ice must be at least: the pity (with luck) or the first run's guarantee (without)
	local atLeast, floorKind = BlockRules.NextFloor(data.Rebirths, data.CreaturesRescued, data.BookSeen, data.Pity, layer.Number)
	if presentOverride[player] and EventService.IsOn(CHRISTMAS.Id) then
		presentOverride[player] = nil
		creature = CreatureConfig.Get(EventRules.PresentCreature(CHRISTMAS, layer.Number, random:NextNumber(), CreatureConfig) or "")
		wrapped = creature ~= nil
	end
	if creature then
		-- (the debug menu's Present Block)
	elseif forced and CreatureConfig.Get(forced) then
		creature = CreatureConfig.Get(forced)
		rollOverride[player] = nil
		wrapped = creature.Holiday ~= nil and EventService.IsOn(CHRISTMAS.Id) -- (a holiday creature only comes wrapped)
		rolledLuck = luckFor(player, "Normal") -- (the debug menu's pick: shown as if the layer had rolled it)
	elseif floorKind ~= "Pity" and (data.MythicBlocks or 0) > 0 and mythicBlock and mythicBlock.Odds then
		-- (a waiting Mythic Block; the pity's block goes first, so its promise holds: the Mythic Block comes next)
		creature = BlockRules.RollMythicBlock(mythicBlock.Odds, random:NextNumber(), random:NextNumber())
		data.MythicBlocks -= 1
		fromMythicBlock = true -- (the block looks the part: IceBlockLook's glowing corner crystals)
		kind = "MythicBlock"
		PlayerData.MarkImportant(player)
		PlayerData.Publish(player)
		if not quiet then
			gameEvent:FireClient(player, "Notice", { Text = `Your Mythic Block arrived: a {creature.Rarity} creature is inside!` })
		end
	else
		-- (a player's first Present Block comes early: EventRules.FirstPresentDue; neither the guarantee's block nor the
		-- pity's is ever wrapped)
		local firstPresent = atLeast == nil and EventRules.FirstPresentDue(CHRISTMAS, data.CreaturesRescued or 0, data.BookSeen)
		if EventService.IsOn(CHRISTMAS.Id) and (firstPresent or EventRules.WrapsBlock(CHRISTMAS, random:NextNumber(), false, atLeast ~= nil)) then
			creature = CreatureConfig.Get(EventRules.PresentCreature(CHRISTMAS, layer.Number, random:NextNumber(), CreatureConfig) or "")
			wrapped = creature ~= nil
		end
		if not creature then
			kind = floorKind
			rolledLuck = luckFor(player, kind)
			creature = BlockRules.RollCreature(layer.Number, random:NextNumber(0, 100), random:NextNumber(), rolledLuck, atLeast)
			guaranteed = RevealRules.IsGuaranteed(kind, atLeast, creature.Rarity)
			pityBlock = kind == "Pity"
		end
	end
	if wrapped then
		kind = "Present"
	end
	-- then the variant: one roll, luck on every non-Normal variant (VariantRules), on every kind of block
	local variant = variantOverride[player]
	variantOverride[player] = nil
	variant = variant or VariantRules.Roll(VariantRules.Precise(random:NextNumber(), random:NextNumber()), variantLuck(kind, rolledLuck))
	-- then the title: one roll, luck on the Rare, Epic and Mythic titles like the variants (TitleRules), every kind of block
	local title = titleOverride[player]
	titleOverride[player] = nil
	title = title or TitleRules.Roll(VariantRules.Precise(random:NextNumber(), random:NextNumber()), variantLuck(kind, rolledLuck), creature.Id)
	local oneIn, oneInLucky, exactOneIn = oneInFor(kind, creature, layer.Number, rolledLuck, variant, title)
	data.CurrentBlock = {
		Variant = if variant ~= "Normal" then variant else nil,
		Title = title,
		ExactOneIn = exactOneIn,
		CreatureId = creature.Id,
		HpLeft = EconomyRules.BlockHp(data),
		Mythic = if fromMythicBlock then true else nil,
		Present = if wrapped then true else nil,
		Guaranteed = if guaranteed then true else nil,
		Pity = if pityBlock then true else nil,
		OneIn = oneIn,
		OneInLucky = if oneInLucky then true else nil,
	}
	local rarity = CreatureConfig.GetRarity(creature.Rarity)
	if rarity.Announce then
		fireOthers(player, "Announce", {
			Text = `{player.DisplayName}'s ice holds a {creature.Rarity} creature! Follow the beam to watch it break.`,
			Rarity = creature.Rarity,
			PlotIndex = PlotService.IndexOf(player),
		})
	end
	local state = states[player]
	if state.layer and layer.Number ~= state.layer then
		gameEvent:FireClient(player, "NewLayer", { Layer = layer.Number, Name = layer.Name })
	end
	state.layer = layer.Number
end

-- A Present Block once the event is over: the same block (its HP left), a normal creature of its layer, unwrapped.
local function unwrap(player: Player, data): boolean
	local block = data.CurrentBlock
	if not block or not block.Present then
		return false
	end
	local layerNumber = layerFor(data).Number
	local atLeast, kind = BlockRules.NextFloor(data.Rebirths, data.CreaturesRescued, data.BookSeen, data.Pity, layerNumber)
	local luck = luckFor(player, kind)
	local creature = BlockRules.RollCreature(layerNumber, random:NextNumber(0, 100), random:NextNumber(), luck, atLeast)
	-- (the variant and title stay: they were rolled; but a title that repeats a word of the new creature's name, which
	-- the holiday creature's roll couldn't rule out, is rolled again for it)
	local title = block.Title
	if title and TitleRules.Chance(title, variantLuck(kind, luck), creature.Id) <= 0 then
		title = TitleRules.Roll(VariantRules.Precise(random:NextNumber(), random:NextNumber()), variantLuck(kind, luck), creature.Id)
	end
	local oneIn, oneInLucky, exactOneIn = oneInFor(kind, creature, layerNumber, luck, block.Variant, title)
	data.CurrentBlock = { CreatureId = creature.Id, HpLeft = block.HpLeft, OneIn = oneIn, OneInLucky = if oneInLucky then true else nil,
		Variant = block.Variant, Title = title, ExactOneIn = exactOneIn, Pity = if kind == "Pity" then true else nil,
		Guaranteed = if RevealRules.IsGuaranteed(kind, atLeast, creature.Rarity) then true else nil }
	PlayerData.MarkImportant(player)
	return true
end

-- The block in progress: restored from the save, or rolled.
local function setUp(player: Player, data)
	states[player] = { arriveAt = nil, layer = layerFor(data).Number }
	local block = data.CurrentBlock
	local hpMax = EconomyRules.BlockHp(data)
	if block and block.HpLeft > hpMax and block.HpLeft <= LayerConfig.BlockHp(data.BlockLevel) then
		block.HpLeft = hpMax -- (a block saved at its level's full HP that is now a head start's: the same creature, less ice)
	end
	if block and block.HpLeft > 0 and block.HpLeft <= hpMax then
		-- the saved block comes back (a Present Block unwrapped if the event has ended since)
		if not EventService.IsOn(CHRISTMAS.Id) then
			unwrap(player, data)
		end
	else
		rollBlock(player, data)
	end
	publish(player, data)
end

local function rescue(player: Player, data)
	local block = data.CurrentBlock
	local creature = CreatureConfig.Get(block.CreatureId)
	local wasPresent = block.Present == true
	-- the fountain: BurstSeconds of income (crystals/s as the HUD shows it), paid before the level rises
	local burst = EconomyRules.BurstSeconds(data) * Economy.CrystalsPerSecond(player, data)
	local first = (data.BookSeen[creature.Id] or 0) == 0
	-- the reveal's "1 in X": from the roll; a block saved without it (a bought Mythic Block kept through a rebirth) is
	-- worked out from its kind, without luck
	local oneIn, oneInLucky, exactOneIn = block.OneIn, block.OneInLucky == true, block.ExactOneIn
	local title = TitleRules.IdOf(block.Title)
	if not oneIn or (title and not exactOneIn) then
		oneIn, oneInLucky, exactOneIn = oneInFor(if block.Mythic then "MythicBlock" elseif block.Present then "Present" else "Guarantee", creature,
			layerFor(data).Number, 1, block.Variant, title)
	end
	local variant = VariantRules.IdOf(block.Variant)
	local firstVariant = variant ~= "Normal" and not (data.VariantsSeen and data.VariantsSeen[variant])
	-- (the roulette reveal's candidates: the roll's kind, layer and luck, so the client shows real odds)
	local rollKind = if block.Mythic then "MythicBlock" elseif block.Present then "Present" elseif block.Pity then "Pity" else "Normal"
	local rollLayer = layerFor(data).Number
	local rollLuck = luckFor(player, rollKind)
	-- what the reveal's excitement follows: the creature x variant odds (a common rescue with a rare title stays quick),
	-- except a Mythic title, which climbs the ladder by its own odds
	local excitement = TitleRules.ExcitementOneIn(oneIn, title, variantLuck(rollKind, rollLuck))
	-- the first run's guaranteed Rare and a pity-raised Epic: no "1 in X" anywhere (the rarity was certain): the reveal
	-- says "Guaranteed!", its rules follow the variant's own odds alone (a Normal one: none; the pity's variant rolled
	-- with luck), the roulette spins through the guaranteed rarity and rarer
	local guaranteed = block.Guaranteed == true
	if guaranteed then
		rollKind = if block.Pity then "Pity" else "Guarantee"
		local luckOfVariant = variantLuck(rollKind, luckFor(player, rollKind))
		exactOneIn, oneInLucky = nil, false
		oneIn = if variant ~= "Normal" then VariantRules.OneIn(VariantRules.Chance(variant, luckOfVariant)) else nil
		excitement = TitleRules.ExcitementOneIn(oneIn, title, luckOfVariant)
		rollLuck = luckFor(player, rollKind)
	end
	local pet = PetService.Rescue(player, data, creature.Id, variant, title)
	-- (an Epic or better resets the pity's count; another rescue counts one from Ancient Ice down: its block's layer)
	data.Pity = BlockRules.PityAfter(data.Pity, creature.Rarity, rollLayer)
	Economy.Grant(player, data, burst, "Rescue")
	local headStart = EconomyRules.InHeadStart(data) -- (this block was a head start's: its reveal stays quick)
	data.BlockLevel += 1
	-- back on new ground: the head start ends at the level the last rebirth needed (the HUD's "New ground!")
	local newGround = headStart and not EconomyRules.InHeadStart(data)
	data.CurrentBlock = nil
	local state = states[player]
	state.awaitingTap = nil
	-- the reveal's full or quick version, decided here so the next block can wait for it: a full reveal keeps the next
	-- block on its sled until the creature has shown (RouletteRules.HoldSeconds), so a quick head-start block can't
	-- break before then and cut the reveal off. The client plays what the server decided (the payload's Full).
	local now = os.clock()
	local revealArgs = {
		Rarity = creature.Rarity,
		Reduced = data.Settings ~= nil and data.Settings.ReducedEffects == true,
		First = first,
		FirstVariant = firstVariant,
		OneIn = excitement,
		SinceLast = if state.lastFullAt then now - state.lastFullAt else nil,
		HeadStart = headStart,
		Present = wasPresent,
	}
	local full = RouletteRules.IsFull(revealArgs)
	local hold = RouletteRules.HoldSeconds(revealArgs)
	if full or RouletteRules.QuickRung(revealArgs) > 0 then
		state.lastFullAt = now -- (the 20 s rule, as the client counts it: a reduced-effects climb stands for a full one)
	end
	state.arriveAt = now + math.max(EconomyRules.SledSeconds(data), hold)
	PlayerData.MarkImportant(player)
	PlayerData.Publish(player)
	gameEvent:FireClient(player, "Rescue", {
		CreatureId = creature.Id,
		Rarity = creature.Rarity,
		Burst = burst,
		First = first,
		Uid = pet and pet.Uid,
		InventoryFull = pet == nil,
		OverLimit = #data.Pets > CreatureConfig.Pets.InventorySize, -- (no room could be made: the window's red count)
		Level = data.BlockLevel - 1,
		Present = wasPresent,
		OneIn = excitement, -- (the reveal's rules: the full/quick version, the ladder, the bloom; creature x variant odds)
		ExactOneIn = if guaranteed then nil else (exactOneIn or oneIn), -- (the "1 in X" shown: the exact result, creature x variant x title)
		OneInLucky = oneInLucky or nil, -- (luck raised it: a small clover)
		Guaranteed = guaranteed or nil, -- (the first run's guaranteed Rare: "Guaranteed!", never a "1 in X")
		Variant = if variant ~= "Normal" then variant else nil,
		Title = title,
		FirstVariant = firstVariant or nil, -- (a variant new to the player: the full reveal)
		Kind = rollKind,
		Layer = rollLayer,
		Luck = rollLuck,
		HeadStart = headStart or nil,
		Full = full, -- (the server's full/quick decision: the next block waits for a full reveal)
		NewGround = if newGround then data.BlockLevel else nil,
	})
	-- a rare variant: the whole server hears it (Aurora and up), every server from Celestial up; and analytics
	local reach = VariantRules.Announce(variant)
	local shownOneIn = if guaranteed then nil else (exactOneIn or oneIn) -- (a guaranteed Rare's announcement has no odds)
	if reach or TitleRules.Announced(title) then
		-- (the whole server: an Aurora variant and up, or a Mythic title; the real odds of the exact result, as the
		-- finder's reveal shows)
		local name = TitleRules.Name(creature.Name, variant, title)
		local odds = if shownOneIn then " " .. VariantRules.Format(shownOneIn) .. "!" else ""
		local text = `{player.DisplayName} found {if string.match(name, "^[AEIOU]") then "an" else "a"} {name}!{odds}`
		fireOthers(player, "Announce", { Text = text, Rarity = creature.Rarity, Variant = variant, Title = title, PlotIndex = PlotService.IndexOf(player), Freed = true })
	end
	if reach == "Global" then
		task.spawn(announceEverywhere, player, VariantRules.Get(variant).Name, TitleRules.Name(creature.Name, nil, title), shownOneIn)
	end
	if reach then
		require(script.Parent.Analytics).Custom(player, "VariantRolled", VariantRules.Tier(variant)) -- (required here: no load cycle)
	end
	if TitleRules.Analytics(title) then
		require(script.Parent.Analytics).Custom(player, "TitleRolled", TitleRules.Tier(title))
	end
	for _, callback in rescueListeners do
		task.spawn(callback, player, data, creature.Id, pet, first)
	end
	-- a rare rescue: the whole server hears it was freed (and their beacons over this plot go out)
	if CreatureConfig.GetRarity(creature.Rarity).Announce then
		fireOthers(player, "Announce", {
			Text = `{player.DisplayName} freed a {creature.Rarity} {creature.Name}!`,
			Rarity = creature.Rarity,
			PlotIndex = PlotService.IndexOf(player),
			Freed = true,
		})
	end
	-- every client plays the shatter for this plot (the owner also gets the reveal from "Rescue")
	local plot = PlotService.PlotOf(player)
	if plot then
		plot.Block:SetAttribute("RescuedPresent", wasPresent)
		plot.Block:SetAttribute("Rescued", creature.Id)
		if RouletteConfig.Grand[creature.Rarity] then
			-- (everyone else sees the grand reveal's beam over this plot: RareWatch.client)
			plot.Block:SetAttribute("GrandRarity", creature.Rarity)
			plot.Block:SetAttribute("GrandAt", Workspace:GetServerTimeNow())
		end
		plot.Block:SetAttribute("RescueCount", (plot.Block:GetAttribute("RescueCount") or 0) + 1)
	end
	publish(player, data)
end

-- Hits the player's block for `amount` damage (before the damage multiplier) and pays the crystals. Returns the
-- damage dealt (0 when there's no block on the mound). source: who hit it, for analytics ("Taps", "AutoPick",
-- "Buildings"); only the player's own hits (PLAYER_HITS) deal the final blow.
function IceBlockService.Damage(player: Player, data, amount: number, source: string?, iceExtra: number?): number
	local state = states[player]
	local block = data.CurrentBlock
	if not state or not block or state.arriveAt or type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return 0
	end
	amount *= Economy.DamageMultiplier(player, data)
	if amount ~= amount or amount == math.huge then
		return 0
	end
	source = source or "Taps"
	-- (a head start's block pays as much as a full one: the damage it takes, up to its HP, over its share)
	Economy.Grant(player, data, EconomyRules.CrystalDamage(data, amount, block.HpLeft) * Economy.CrystalMultiplier(player, data), source)
	-- iceExtra (the Rhythm Streak: TapService) hits the ice harder after the crystals are paid: crystals never change
	if type(iceExtra) == "number" and iceExtra == iceExtra and iceExtra > 1 then
		amount *= math.min(iceExtra, SwingRules.StreakCap(SwingConfig.Streak))
	end
	local playerHit = PLAYER_HITS[source] == true
	if playerHit and state.awaitingTap then
		amount = math.max(amount, block.HpLeft) -- (the block waits for this hit: it breaks whatever the hit's size)
	end
	if block.HpLeft - amount <= 0 and not PetService.HasRoom(data, block.CreatureId) then
		-- nowhere for the creature to go: the block waits on its last sliver until a pet is deleted
		block.HpLeft = math.min(block.HpLeft, HELD_HP)
		state.awaitingTap = true -- (once a pet is deleted it waits for the player's hit; AwaitTap shows only with room)
		if not state.heldNoticeAt or os.clock() - state.heldNoticeAt > HELD_NOTICE_SECONDS then
			state.heldNoticeAt = os.clock()
			gameEvent:FireClient(player, "Notice", { Text = FULL_TEXT, Error = true, Kind = "PetsFull" })
		end
		return amount
	end
	if block.HpLeft - amount <= 0 and not playerHit then
		-- the final blow is the player's: the block waits on its last sliver for their next hit
		block.HpLeft = math.min(block.HpLeft, HELD_HP)
		state.awaitingTap = true
		return amount
	end
	block.HpLeft = math.max(0, block.HpLeft - amount)
	if block.HpLeft <= 0 then
		require(script.Parent.Analytics).Count(player, "Finisher", source) -- (a player's hit: "Taps" or "AutoPick")
		rescue(player, data)
	end
	return amount
end

-- Debug (the Swing Lab's Final blow): the block on the mound waits on its last sliver for the player's next hit, as a
-- building's hit would leave it. False: no block on the mound.
function IceBlockService.HoldForFinalBlow(player: Player): boolean
	local state = states[player]
	local data = PlayerData.Edit(player)
	local block = data and data.CurrentBlock
	if not state or not block or state.arriveAt then
		return false
	end
	block.HpLeft = math.min(block.HpLeft, HELD_HP)
	state.awaitingTap = true
	publish(player, data)
	return true
end

-- Debug: the next block to roll holds this creature.
function IceBlockService.ForceNextCreature(player: Player, creatureId: string)
	rollOverride[player] = creatureId
end

-- Debug: the next block to roll is a Present Block (while the Christmas event is on).
function IceBlockService.ForceNextPresent(player: Player)
	presentOverride[player] = true
end

-- Whether there is a block on the mound to shatter now (not on its sled), and room for its creature. False, why.
function IceBlockService.CanShatter(player: Player): (boolean, string?)
	local data = PlayerData.Get(player)
	local state = states[player]
	if not (data ~= nil and state ~= nil and data.CurrentBlock ~= nil and state.arriveAt == nil) then
		return false, nil
	end
	if not PetService.HasRoom(data, data.CurrentBlock.CreatureId) then
		return false, FULL_TEXT
	end
	return true, nil
end

-- Debug and Shatter Now: breaks the current block at once (the normal rescue).
function IceBlockService.Shatter(player: Player): boolean
	local data = PlayerData.Edit(player)
	local state = states[player]
	if not data or not state or not data.CurrentBlock or state.arriveAt or not PetService.HasRoom(data, data.CurrentBlock.CreatureId) then
		return false
	end
	data.CurrentBlock.HpLeft = 0
	rescue(player, data)
	return true
end

-- After something outside the block changed it (debug level set, rebirth): roll a new block now.
-- quiet: a waiting Mythic Block rolled now arrives without its notice (a rebirth rank's free one).
function IceBlockService.Reroll(player: Player, quiet: boolean?)
	local data = PlayerData.Edit(player)
	if not data or not states[player] then
		return
	end
	states[player].arriveAt = nil
	rollBlock(player, data, quiet)
	publish(player, data)
end

-- Shows the block the save holds now (after a change to it outside a rescue, e.g. a rebirth that kept a Mythic Block).
-- Publishes the block's state now, not at the next tick (TapService: a tap batch's HP lands before its TapSeq).
function IceBlockService.Publish(player: Player)
	local data = PlayerData.Edit(player)
	if data and states[player] then
		publish(player, data)
	end
end

function IceBlockService.Refresh(player: Player)
	local data = PlayerData.Edit(player)
	if not data or not states[player] then
		return
	end
	states[player].arriveAt = nil
	if not data.CurrentBlock then
		rollBlock(player, data)
	end
	publish(player, data)
end

function IceBlockService.Rarity(player: Player): string?
	local data = PlayerData.Get(player)
	local block = data and data.CurrentBlock
	local creature = block and CreatureConfig.Get(block.CreatureId)
	return creature and creature.Rarity
end

-- The ring round the ice (MapConfig.BlockRing, built by each client in IceBlocks) stops characters but lets flying
-- pieces through: two collision groups that don't collide (registered here, they replicate to every client).
local function registerRingGroups()
	local ring = MapConfig.BlockRing
	for _, name in { ring.Group, ring.DebrisGroup } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(ring.Group, ring.DebrisGroup, false)
end

function IceBlockService.Start()
	registerRingGroups()
	-- the ice block's looks (ServerStorage.IceTemplates, tools/studio/build_templates.luau ONLY = "Ice") go where
	-- every client can clone them: the clients draw the blocks (IceBlocks, IceBlockLook)
	local templates = ServerStorage:FindFirstChild("IceTemplates")
	if templates and not ReplicatedStorage:FindFirstChild("IceTemplates") then
		templates:Clone().Parent = ReplicatedStorage
	end
	PlayerData.OnLoaded(function(player, data)
		if not PlotService.IndexOf(player) then
			PlotService.Assign(player)
		end
		setUp(player, data)
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		rollOverride[player] = nil
		presentOverride[player] = nil
	end)
	-- the event over: every Present Block still on a mound is unwrapped
	EventService.OnChanged(function(eventId, on)
		if eventId ~= CHRISTMAS.Id or on then
			return
		end
		for _, player in Players:GetPlayers() do
			local data = PlayerData.IsReady(player) and PlayerData.Edit(player)
			if data and states[player] and unwrap(player, data) then
				publish(player, data)
			end
		end
	end)
	Economy.OnTick(function(player, data, dt)
		local state = states[player]
		if not state then
			return
		end
		if state.arriveAt and os.clock() >= state.arriveAt then
			state.arriveAt = nil
		end
		-- the sled has arrived, or something else cleared the block (the debug menu, a rebirth)
		if not state.arriveAt and not data.CurrentBlock then
			rollBlock(player, data)
		end
		-- (BuildingsOn: the buildings dealt damage this tick, so every client shows their attacks: BuildingAttacks)
		state.buildingsOn = IceBlockService.Damage(player, data, EconomyRules.TotalBuildingDps(data) * dt, "Buildings") > 0
		publish(player, data)
	end)
end

return IceBlockService
