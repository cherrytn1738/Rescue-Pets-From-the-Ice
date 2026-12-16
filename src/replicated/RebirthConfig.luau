--[[
RebirthConfig: rebirths, Frost Cores and rebirth ranks (docs/GAME_DESIGN.md, "Rebirth" and "Pets").
Starting values for the economy simulation.

 * A rebirth needs block level RequiredLevel (Layer 4, Crystal Ice). It resets the run and grants
   Frost Cores = floor(cube root(crystals earned this run / CrystalsPerCoreUnit)); each Frost Core adds
   FrostCoreBonus (+5%) crystals forever.
 * Ranks[n]: Rank (the rebirth count that reaches it), Title, Colour (name tag and plot border),
   PetSlot (the equip slot it opens), OpensLayer (the LayerConfig layer it opens; Layer 7 comes in an
   update and isn't in LayerConfig yet), MythicBlocks (free Mythic Blocks: they wait in the save's MythicBlocks
   and roll like a bought one). Every rank from 1 to 10 has an entry. A player keeps the highest rank reached.
 * ResetOnRebirth / KeptOnRebirth: which saved fields (PlayerData) a rebirth resets and keeps.
 * Checked against the design doc by tests/RebirthConfig.spec.luau.
]]
local RebirthConfig = {}

RebirthConfig.RequiredLevel = 31
RebirthConfig.FrostCoreBonus = 0.05
RebirthConfig.CrystalsPerCoreUnit = 1_000_000

RebirthConfig.Ranks = {
	{ Rank = 1, Title = "Ice Breaker", Colour = "Light blue" },
	{ Rank = 2, Title = "Frost Finder", Colour = "Teal" },
	{ Rank = 3, Title = "Glacier Diver", Colour = "Purple", PetSlot = 2, OpensLayer = 6 },
	{ Rank = 4, Title = "Crystal Carver", Colour = "Mint", MythicBlocks = 1 },
	{ Rank = 5, Title = "Aurora Seeker", Colour = "Rose", MythicBlocks = 1 },
	{ Rank = 6, Title = "Core Keeper", Colour = "Gold", PetSlot = 3 },
	{ Rank = 7, Title = "Blizzard Warden", Colour = "Cobalt", MythicBlocks = 1 },
	{ Rank = 8, Title = "Avalanche Hero", Colour = "Crimson", MythicBlocks = 1 },
	{ Rank = 9, Title = "Polar Champion", Colour = "Platinum", MythicBlocks = 1 },
	{ Rank = 10, Title = "Glacier Legend", Colour = "Rainbow", PetSlot = 4, OpensLayer = 7 },
}

-- The rank colours as Color3 (name tag and plot border). "Rainbow" cycles on the client.
RebirthConfig.ColourValues = {
	["Light blue"] = Color3.fromRGB(150, 215, 255),
	Teal = Color3.fromRGB(60, 210, 190),
	Purple = Color3.fromRGB(175, 110, 255),
	Mint = Color3.fromRGB(120, 240, 170),
	Rose = Color3.fromRGB(255, 130, 170),
	Gold = Color3.fromRGB(255, 205, 60),
	Cobalt = Color3.fromRGB(80, 120, 255),
	Crimson = Color3.fromRGB(235, 60, 80),
	Platinum = Color3.fromRGB(205, 248, 255), -- (icy: white with a cyan glow, above Gold)
	Rainbow = Color3.fromRGB(255, 120, 200),
}

-- Saved fields (PlayerData) a rebirth resets, and the ones it keeps.
RebirthConfig.ResetOnRebirth = { "Crystals", "CrystalsThisRun", "BlockLevel", "CurrentBlock", "Buildings", "Upgrades" }
RebirthConfig.KeptOnRebirth = { "CrystalsAllTime", "Pets", "Equipped", "BookSeen", "FrostCores", "Rebirths", "MaxLayerOpened", "CreaturesRescued", "Pity", "LuckPotion", "VariantsSeen", "BookTitles",
	"ExclusiveTools", "EquippedExclusive", "Daily", "Referrals", "ReferredBy" }

-- Frost Cores earned for a run: floor(cube root(crystalsThisRun / 1,000,000)), exact for whole cubes.
function RebirthConfig.FrostCoresFor(crystalsThisRun: number): number
	if type(crystalsThisRun) ~= "number" or crystalsThisRun ~= crystalsThisRun then
		return 0
	end
	local units = math.max(0, crystalsThisRun) / RebirthConfig.CrystalsPerCoreUnit
	local cores = math.floor(units ^ (1 / 3))
	-- Past 2^50 cores, adding 1 no longer changes a double: the exact-cube nudges below would never end (a frozen
	-- server at about 1e51 crystals in a run). That far, the cube root is as exact as a number can be anyway.
	if cores >= 2 ^ 50 or cores ~= cores then
		return if cores ~= cores then 0 else cores
	end
	while (cores + 1) ^ 3 <= units do
		cores += 1
	end
	while cores > 0 and cores ^ 3 > units do
		cores -= 1
	end
	return cores
end

-- The rebirth goal (docs/GAME_DESIGN.md, "Rebirth"; the HUD's "!" bubble on REBIRTH when Ready): nil for a level
-- that isn't a number; otherwise { Ready, LevelsLeft, Cores } (the Frost Cores a rebirth would give now).
function RebirthConfig.Goal(level: number, crystalsThisRun: number)
	if type(level) ~= "number" then
		return nil
	end
	return {
		Ready = level >= RebirthConfig.RequiredLevel,
		LevelsLeft = math.max(0, RebirthConfig.RequiredLevel - level),
		Cores = RebirthConfig.FrostCoresFor(crystalsThisRun or 0),
	}
end

-- The rank reached at exactly this many rebirths (nil when that count isn't a rank).
function RebirthConfig.RankAt(rebirths: number)
	for _, rank in RebirthConfig.Ranks do
		if rank.Rank == rebirths then
			return rank
		end
	end
	return nil
end

-- What reaching this many rebirths gives (its rank's rewards), or nil. A rank is reached once: a rebirth adds 1.
function RebirthConfig.RewardsAt(rebirths: number)
	local rank = RebirthConfig.RankAt(rebirths)
	if not rank or not (rank.PetSlot or rank.OpensLayer or rank.MythicBlocks) then
		return nil
	end
	return { PetSlot = rank.PetSlot, OpensLayer = rank.OpensLayer, MythicBlocks = rank.MythicBlocks }
end

-- The highest rank reached with this many rebirths, or nil before the first.
function RebirthConfig.RankFor(rebirths: number)
	local reached = nil
	for _, rank in RebirthConfig.Ranks do
		if rebirths >= rank.Rank then
			reached = rank
		end
	end
	return reached
end

-- Equip slots earned from rebirth ranks (passes add more on top).
function RebirthConfig.PetSlotsFor(rebirths: number, baseSlots: number): number
	local slots = baseSlots
	for _, rank in RebirthConfig.Ranks do
		if rebirths >= rank.Rank and rank.PetSlot then
			slots = math.max(slots, rank.PetSlot)
		end
	end
	return slots
end

-- The deepest layer opened with this many rebirths (floorLayer without any), limited to the layers
-- that exist (layerCount).
function RebirthConfig.MaxLayerFor(rebirths: number, floorLayer: number, layerCount: number): number
	local deepest = floorLayer
	for _, rank in RebirthConfig.Ranks do
		if rebirths >= rank.Rank and rank.OpensLayer and rank.OpensLayer <= layerCount then
			deepest = math.max(deepest, rank.OpensLayer)
		end
	end
	return deepest
end

return RebirthConfig
