--[[
VideoService (server, Studio only): the debug menu's Video section (DebugActions, group "Video"), for recording the
game page's video. Everything resets when the player leaves or Play stops: the first Video action that changes the
save (the giants, a block, a rescue) takes a copy of its gameplay, and that copy goes back just before the final save
(PlayerData.BeforeClose), Robux bookkeeping excepted (KEEP); the rest (the HUD, the camera, the day look, the session
pet-slot passes) never outlives the Play anyway.

  VideoService.Snapshot(player)                    keep a copy of the save's gameplay (once per Play)
  VideoService.EquipGiants(player) -> message      the four Legendary and Mythic pets (added if missing, without a Book
                                                   moment), equipped; two session pet-slot passes if slots are short
  VideoService.PutBlock(player, rarity) -> message a block of that rarity (one of its creatures at random) on their plot
  VideoService.Hud(player, show)                   hide or show their whole HUD (VideoTools.client)
  VideoService.Camera(player, move, seconds)        a smooth camera move on their client (VideoPaths)
  VideoService.Shot(player, n) -> message          the store video's storyboard shot n (VideoShots): the world, block,
                                                   buildings, pets and look set up, then it starts on your screen in
                                                   VideoShots.Countdown seconds (its server side, the cracks, the
                                                   evolutions and the held block, runs on the same clock)
  VideoService.Restore(player, data)                puts the copy back (before the final save)
Each returns nil and a reason when it can't.
]]
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local LayerConfig = require(ReplicatedStorage.LayerConfig)
local BlockRules = require(ReplicatedStorage.BlockRules)
local VideoPaths = require(ReplicatedStorage.VideoPaths)
local VideoShots = require(ReplicatedStorage.VideoShots)
local GamePasses = require(script.Parent.GamePasses)
local IceBlockService = require(script.Parent.IceBlockService)
local LightingService = require(script.Parent.LightingService)
local LuckService = require(script.Parent.LuckService)
local PetService = require(script.Parent.PetService)
local PickService = require(script.Parent.PickService)
local PlayerData = require(script.Parent.PlayerData)
local PlotService = require(script.Parent.PlotService)
local PlotPets = require(script.Parent.WorldDressing.PlotPets)
local RankService = require(script.Parent.RankService)
local VideoStates = require(script.Parent.VideoStates)

local VideoService = {}

VideoService.Giants = { "FrostDragonHatchling", "SnowPhoenix", "AuroraFox", "SpiritWhale" }
local SLOT_PASSES = { "ExtraPetSlot", "PetSquad" }

-- What a restore leaves alone: Robux and gift bookkeeping, codes and analytics (never undone).
local KEEP = {
	Receipts = true, PendingGifts = true, ReceivedGifts = true, GiftedPasses = true, MythicBlocks = true,
	WelcomeBack = true, Codes = true, Funnels = true,
}

local snapshots = {} -- [player] = a copy of the save's gameplay, from the first Video action this Play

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

function VideoService.Snapshot(player: Player): boolean
	if snapshots[player] then
		return true
	end
	local data = PlayerData.Edit(player)
	if not data then
		return false
	end
	local copy = {}
	for key, value in data do
		if not KEEP[key] then
			copy[key] = deepCopy(value)
		end
	end
	snapshots[player] = copy
	return true
end

function VideoService.EquipGiants(player: Player): (string?, string?)
	local data = PlayerData.Edit(player)
	if not data then
		return nil, `{player.Name}'s data isn't ready`
	end
	VideoService.Snapshot(player)
	local uids = {}
	for _, id in VideoService.Giants do
		local found
		for _, pet in data.Pets do
			if pet.CreatureId == id and not table.find(uids, pet.Uid) then
				found = pet
				break
			end
		end
		if not found then
			-- (for the video only: not a rescue, so the Book doesn't change; taken away again on leaving). A full
			-- inventory sets one small pet aside for the session first: the save never holds more than its cap.
			local cap = CreatureConfig.Pets.InventorySize + CreatureConfig.Pets.OverLimit
			for index = #data.Pets, 1, -1 do
				if #data.Pets < cap then
					break
				end
				local pet = data.Pets[index]
				if not table.find(VideoService.Giants, pet.CreatureId) and not table.find(data.Equipped, pet.Uid) then
					table.remove(data.Pets, index)
				end
			end
			found = { Uid = HttpService:GenerateGUID(false), CreatureId = id, Golden = false }
			table.insert(data.Pets, found)
		end
		table.insert(uids, found.Uid)
	end
	if PetService.Slots(player, data) < #uids then
		for _, key in SLOT_PASSES do
			if MonetizationConfig.GetPass(key) then
				GamePasses.SetStudioOverride(player, key, true) -- (this session only)
			end
		end
	end
	local slots = PetService.Slots(player, data)
	table.clear(data.Equipped)
	for index = 1, math.min(slots, #uids) do
		table.insert(data.Equipped, uids[index])
	end
	PetService.Publish(player, data)
	PlayerData.MarkImportant(player)
	return `{player.Name} has the {#data.Equipped} giants out (put back when you leave Play)`
end

function VideoService.PutBlock(player: Player, rarity: string): (string?, string?)
	local data = PlayerData.Edit(player)
	if not data then
		return nil, `{player.Name}'s data isn't ready`
	end
	local pool = {}
	for _, creature in CreatureConfig.Creatures do
		if creature.Rarity == rarity then
			table.insert(pool, creature.Id)
		end
	end
	if #pool == 0 then
		return nil, `No {rarity} creatures`
	end
	VideoService.Snapshot(player)
	local creatureId = pool[math.random(#pool)]
	IceBlockService.ForceNextCreature(player, creatureId)
	IceBlockService.Reroll(player)
	return `{player.Name}'s plot has a {rarity} block ({creatureId}) (put back when you leave Play)`
end

function VideoService.Hud(player: Player, show: boolean)
	ReplicatedStorage.GameEvent:FireClient(player, "VideoHud", { Show = show })
end

function VideoService.Camera(player: Player, move: string, seconds: number?): (string?, string?)
	if move ~= "Stop" and not VideoPaths.Get(move) then
		return nil, "No camera move called " .. tostring(move)
	end
	ReplicatedStorage.GameEvent:FireClient(player, "VideoCamera", { Move = move, Seconds = seconds })
	return if move == "Stop" then "The camera is yours again" else `Camera: {VideoPaths.Get(move).Label}`
end

-- ---------------------------------------------------------------- the storyboard (VideoShots)

local SHOT_LEVEL = 400 -- (the Frozen Core, a block far too big for the buildings to break: the shots decide when it goes)
local HUD_PETS = 30 -- (a HUD shot's inventory: well under CreatureConfig.Pets.WarnAt)
local shotRuns = {} -- [player] = the running shot's token (a new shot cancels the old one's timeline)

-- a list or map put back in place from the snapshot (other systems hold these tables)
local function restoreInPlace(target, from)
	table.clear(target)
	for key, value in from or {} do
		target[key] = deepCopy(value)
	end
end

local function onMound(player: Player): boolean
	local can, why = IceBlockService.CanShatter(player)
	return can or why ~= nil
end

local function waitForMound(player: Player, seconds: number): boolean
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		if onMound(player) then
			return true
		end
		task.wait(0.1)
	end
	return onMound(player)
end

-- the block waits for the player's final tap (the buildings' hit can't finish it: IceBlockService.Damage)
local function holdForTap(player: Player)
	local data = PlayerData.Edit(player)
	if not data or not data.CurrentBlock then
		return
	end
	data.CurrentBlock.HpLeft = math.min(data.CurrentBlock.HpLeft, 5)
	IceBlockService.Damage(player, data, 5, "Buildings")
	IceBlockService.Refresh(player)
end

local function setHpShare(player: Player, share: number)
	local data = PlayerData.Edit(player)
	if data and data.CurrentBlock then
		data.CurrentBlock.HpLeft = math.max(10, EconomyRules.BlockHp(data) * share)
		IceBlockService.Refresh(player)
	end
end

local function setBuilding(player: Player, buildingId: string, owned: number, moment: boolean)
	local data = PlayerData.Edit(player)
	if not data then
		return
	end
	local before = data.Buildings[buildingId] or 0
	data.Buildings[buildingId] = if owned > 0 then owned else nil
	PlotService.RefreshBuildings(player, data)
	PlayerData.Publish(player)
	if moment then
		ReplicatedStorage.GameEvent:FireClient(player, "Built", {
			BuildingId = buildingId, Count = math.max(1, owned - before), Owned = owned, First = before == 0 and owned == 1,
		})
	end
end

-- Two small pets out (and room for one more), so the rescued one joins the group (auto-equip).
-- A shot's State (VideoStates: the economy sim's player at that many seconds of play): its whole save's gameplay put in
-- place for the session (the snapshot puts the save's own back on leaving), and its block's HP share.
local STATE_KEYS = { "BlockLevel", "MaxLayerOpened", "Rebirths", "FrostCores", "Crystals", "CrystalsThisRun", "CreaturesRescued" }
local STATE_TABLES = { "Buildings", "Upgrades", "Pets", "Equipped", "BookSeen", "BookGolden" }

local function loadState(player: Player, data, name: string): number?
	local state = VideoStates[name]
	if not state then
		return nil
	end
	local save = state.Save
	for _, key in STATE_KEYS do
		if save[key] ~= nil then
			data[key] = save[key]
		end
	end
	for _, key in STATE_TABLES do
		if type(data[key]) ~= "table" then
			data[key] = {}
		end
		restoreInPlace(data[key], save[key])
	end
	data.EquippedTool = nil -- (the best tool it owns in hand)
	data.EquippedExclusive = nil
	data.CurrentBlock = nil
	PlotService.RefreshBuildings(player, data)
	PetService.Publish(player, data)
	PickService.Refresh(player)
	RankService.Refresh(player)
	LuckService.Refresh(player)
	PlotPets.Publish()
	return state.HpShare
end

local function smallPets(player: Player, data, count: number)
	local kept = {}
	for _, pet in data.Pets do
		local creature = CreatureConfig.Get(pet.CreatureId)
		if #kept < count and creature and (creature.Rarity == "Common" or creature.Rarity == "Uncommon") and pet.CreatureId ~= "SnowBunny" and not pet.Golden then
			table.insert(kept, pet)
		end
	end
	for _, id in { "PenguinChick", "SealPup" } do
		if #kept < count then
			table.insert(kept, { Uid = HttpService:GenerateGUID(false), CreatureId = id, Golden = false })
		end
	end
	table.clear(data.Pets)
	table.clear(data.Equipped)
	for _, pet in kept do
		table.insert(data.Pets, pet)
		table.insert(data.Equipped, pet.Uid)
	end
	data.Settings.AutoEquip = true
	data.BookSeen.SnowBunny = math.max(1, data.BookSeen.SnowBunny or 0) -- (not new: no Book card)
	PetService.Publish(player, data)
end

function VideoService.Shot(player: Player, n: number): (string?, string?)
	local shot = VideoShots.Get(n)
	if not shot then
		return nil, "No storyboard shot " .. tostring(n)
	end
	local data = PlayerData.Edit(player)
	if not data or not player.Character then
		return nil, `{player.Name}'s data or character isn't ready`
	end
	VideoService.Snapshot(player)
	local copy = snapshots[player]
	local token = {}
	shotRuns[player] = token
	LightingService.SetLook(shot.Look)
	-- (Auto Pick's hits count as yours: they would break a held block before the shot's own tap. Off this session.)
	if MonetizationConfig.GetPass("AutoPick") then
		GamePasses.SetStudioOverride(player, "AutoPick", false)
	end
	if not shot.Dummies then
		PlotService.ClearDummies()
	end
	-- (no paid boost's timer in the video: the Luck Potion is used up for the session; put back on leaving)
	if (data.LuckPotion or 0) > 0 then
		data.LuckPotion = 0
		LuckService.Refresh(player)
	end

	-- the plot's buildings: the save's own, except where the shot builds
	restoreInPlace(data.Buildings, copy.Buildings)
	restoreInPlace(data.Upgrades, copy.Upgrades)
	if shot.Building == "IcePickPost" then
		table.clear(data.Buildings) -- (an empty plot: the post rises alone)
	elseif shot.Building == "SunMirrorTower" then
		for _, building in BuildingConfig.Buildings do
			data.Buildings[building.Id] = shot.Others
		end
	end
	PlotService.RefreshBuildings(player, data)
	if shot.Tool then
		PickService.SetTier(player, shot.Tool)
	end

	-- the pets: the save's own, the four giants, or two small ones
	restoreInPlace(data.Pets, copy.Pets)
	restoreInPlace(data.Equipped, copy.Equipped)
	if shot.Giants then
		VideoService.EquipGiants(player)
	elseif shot.SmallPets then
		smallPets(player, data, shot.SmallPets)
	else
		if shot.Hud == "Game" then
			-- (the HUD in the picture: a test save's crowded inventory would show "Too many pets!", which a new player
			-- never sees; the pets not equipped past HUD_PETS are set aside for the session, put back on leaving)
			for index = #data.Pets, 1, -1 do
				if #data.Pets <= HUD_PETS then
					break
				end
				if not table.find(data.Equipped, data.Pets[index].Uid) then
					table.remove(data.Pets, index)
				end
			end
		end
		PetService.Publish(player, data)
	end
	local stateHp = nil
	if shot.State then
		stateHp = loadState(player, data, shot.State)
		if not stateHp then
			return nil, "No video state " .. tostring(shot.State) .. " (python tools/economy_sim.py --states=...)"
		end
	end
	if shot.Wanderers == false then
		-- (no pets wandering the plot: the save's best ones are giants that would stand in front of the tower or the
		-- reveal; the pets not equipped are set aside for the session, put back on leaving)
		for index = #data.Pets, 1, -1 do
			if not table.find(data.Equipped, data.Pets[index].Uid) then
				table.remove(data.Pets, index)
			end
		end
		PetService.Publish(player, data)
		PlotPets.Publish()
	end

	-- the block: the Frozen Core, the shot's creature (a State's own level and a creature of its layer)
	if not shot.State then
		data.BlockLevel = SHOT_LEVEL
		data.MaxLayerOpened = math.max(data.MaxLayerOpened or 1, #LayerConfig.Layers)
	end
	if shot.Creature then
		IceBlockService.ForceNextCreature(player, shot.Creature)
		IceBlockService.ForceNextVariant(player, shot.Variant or "Normal")
		IceBlockService.ForceNextTitle(player, nil)
	elseif shot.State then
		-- (the economy sim plays no Christmas event, so its save has no holiday creature in the Book and every block
		-- would come wrapped as the player's first Present Block, hiding the layer's ice: a normal roll of its layer)
		local layer = LayerConfig.LayerForLevel(data.BlockLevel, data.MaxLayerOpened)
		local rolled = BlockRules.RollCreature(layer.Number, Random.new():NextNumber(0, 100), Random.new():NextNumber())
		IceBlockService.ForceNextCreature(player, rolled.Id)
	end
	IceBlockService.Reroll(player)
	PlayerData.Publish(player)
	if shot.Dummies then
		PlotService.FillDummies("Mythic", "SpiritWhale", SHOT_LEVEL, #LayerConfig.Layers, 2, 100)
	end
	if shot.Character ~= "Walk" then
		PlotService.SendHome(player)
	end
	if (shot.Creature or shot.State) and not waitForMound(player, 10) then
		return nil, "The block didn't reach the mound (the sled is still bringing it); try again"
	end
	if shot.HpShare or stateHp then
		setHpShare(player, shot.HpShare or stateHp)
	end
	if shot.Await then
		holdForTap(player)
	end

	-- the shot's own timeline, on the shared clock
	local startsAt = Workspace:GetServerTimeNow() + VideoShots.Countdown
	local function at(t: number, callback)
		task.delay(math.max(0, startsAt + t - Workspace:GetServerTimeNow()), function()
			if shotRuns[player] == token and player.Parent then
				callback()
			end
		end)
	end
	for _, crack in shot.Cracks or {} do
		at(crack[1], function()
			setHpShare(player, crack[2])
		end)
	end
	if shot.AwaitAt then
		at(shot.AwaitAt, function()
			holdForTap(player)
		end)
	end
	for _, step in shot.Steps or {} do
		at(step[1], function()
			setBuilding(player, shot.Building, step[2], true)
		end)
	end
	if shot.Dummies then
		at(shot.Seconds + VideoShots.Tail + 0.5, function()
			PlotService.ClearDummies()
		end)
	end
	ReplicatedStorage.GameEvent:FireClient(player, "VideoShot", { Shot = n, StartsAt = startsAt })
	print(`[Video] storyboard shot {n} ({shot.Id}) starts in {VideoShots.Countdown} s`)
	return `Shot {n} ({shot.Id}) starts in {VideoShots.Countdown} s`
end

-- The save's gameplay as it was before the first Video action, put back (no yields: it runs right before the final
-- save). Fields that weren't there before are cleared too.
function VideoService.Restore(player: Player, data)
	local copy = snapshots[player]
	snapshots[player] = nil
	if not copy or not data then
		return
	end
	for key in table.clone(data) do
		if not KEEP[key] and copy[key] == nil then
			data[key] = nil
		end
	end
	for key, value in copy do
		data[key] = value
	end
end

PlayerData.BeforeClose(function(player, data)
	VideoService.Restore(player, data)
end)

return VideoService
