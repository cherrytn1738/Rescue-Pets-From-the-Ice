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
  VideoService.Restore(player, data)                puts the copy back (before the final save)
Each returns nil and a reason when it can't.
]]
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local VideoPaths = require(ReplicatedStorage.VideoPaths)
local GamePasses = require(script.Parent.GamePasses)
local IceBlockService = require(script.Parent.IceBlockService)
local PetService = require(script.Parent.PetService)
local PlayerData = require(script.Parent.PlayerData)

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
			-- (for the video only: not a rescue, so the Book doesn't change; taken away again on leaving)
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
