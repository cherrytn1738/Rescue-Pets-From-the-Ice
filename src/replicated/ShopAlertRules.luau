--[[
ShopAlertRules: when BUILD and UPGRADES wear the red "!" (docs/GAME_DESIGN.md, "UI and controls": "Something new to
buy"), and when REBIRTH nudges. Pure: shared by the HUD and the specs.

What counts is something new the player can afford right now and hasn't bought yet:
  - BUILD: a building they don't own yet ("New:<id>"), or enough copies to reach an owned building's next station tier
    ("Tier:<id>:<count>", BuildingConfig.StationMilestones: the copies still missing, at their real prices);
  - UPGRADES: any upgrade (a tool, a building upgrade, Frost Touch, an ice upgrade) that is unlocked and costs no more
    than the crystals in hand (its id). Every upgrade is bought once, so all of them are new.
The "!" shows while one of these isn't in the seen set; opening the window adds them all to it, so the "!" goes and only
comes back when something else becomes affordable (an item that was seen, became too dear and is affordable again
stays quiet).

  ShopAlertRules.Keys(data, which) -> { [key] = true }   which: "Build" or "Upgrades"
  ShopAlertRules.Fresh(keys, seen) -> boolean            a key not yet seen
  ShopAlertRules.See(keys, seen)                         adds every key to seen

The rebirth nudge (REBIRTH pulses with the gain, a soft chime once): the rebirth is ready and nothing at all is
affordable, in either window (not even another copy of a building).
  ShopAlertRules.AnythingAffordable(data) -> boolean     any building copy or unlocked upgrade the crystals pay for
  ShopAlertRules.Nudge(data, ready) -> boolean           ready and nothing affordable
  ShopAlertRules.RebirthGain(data) -> number?            the crystal bonus a rebirth now would add, as a share
                                                         (0.35 = +35%): the Frost Cores it gives x RebirthConfig's
                                                         bonus per core; nil when it gives none
  ShopAlertRules.GainText(gain) -> string                "+35%", "+1,670%", "+12.5K%" (the tile's top edge)
  ShopAlertRules.StepNudge(state, data, ready, rebirthOpen) -> (show, chime)
      once a frame: state is the caller's own table ({} to start). The nudge shows while Nudge says so, until the
      Rebirth window is opened while it's ready (then not again this run); something affordable pauses it. The chime
      plays once a run: the first frame it shows. A new run (Rebirths changed) starts over.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local RebirthConfig = require(ReplicatedStorage.RebirthConfig)
local UpgradeConfig = require(ReplicatedStorage.UpgradeConfig)

local ShopAlertRules = {}

local function crystalsOf(data): number
	local crystals = tonumber(data.Crystals) or 0
	return if crystals == crystals then crystals else 0
end

function ShopAlertRules.Keys(data, which: string)
	local keys = {}
	if type(data) ~= "table" then
		return keys
	end
	local crystals = crystalsOf(data)
	local buildings = data.Buildings or {}
	if which == "Build" then
		for _, building in BuildingConfig.Buildings do
			local owned = buildings[building.Id] or 0
			if owned == 0 then
				if BuildingConfig.Cost(building, 0) <= crystals then
					keys["New:" .. building.Id] = true
				end
			else
				for _, milestone in BuildingConfig.StationMilestones do
					if milestone > owned then
						if BuildingConfig.CostOfNext(building, owned, milestone - owned) <= crystals then
							keys[`Tier:{building.Id}:{milestone}`] = true
						end
						break
					end
				end
			end
		end
	elseif which == "Upgrades" then
		local upgradesOwned = data.Upgrades or {}
		local probe = { Upgrades = upgradesOwned, Buildings = buildings, BlockLevel = data.BlockLevel }
		for _, upgrade in UpgradeConfig.Upgrades do
			if upgrade.Cost <= crystals and not table.find(upgradesOwned, upgrade.Id) and EconomyRules.UpgradeUnlocked(probe, upgrade.Id) then
				keys[upgrade.Id] = true
			end
		end
	end
	return keys
end

function ShopAlertRules.Fresh(keys, seen): boolean
	for key in keys do
		if not seen[key] then
			return true
		end
	end
	return false
end

function ShopAlertRules.See(keys, seen)
	for key in keys do
		seen[key] = true
	end
end

function ShopAlertRules.AnythingAffordable(data): boolean
	if type(data) ~= "table" then
		return false
	end
	local crystals = crystalsOf(data)
	for _, building in BuildingConfig.Buildings do
		if BuildingConfig.Cost(building, (data.Buildings or {})[building.Id] or 0) <= crystals then
			return true
		end
	end
	return next(ShopAlertRules.Keys(data, "Upgrades")) ~= nil
end

function ShopAlertRules.Nudge(data, ready: boolean): boolean
	return ready == true and not ShopAlertRules.AnythingAffordable(data)
end

function ShopAlertRules.RebirthGain(data): number?
	if type(data) ~= "table" then
		return nil
	end
	local cores = RebirthConfig.FrostCoresFor(tonumber(data.CrystalsThisRun) or 0)
	if type(cores) ~= "number" or cores <= 0 then
		return nil
	end
	return cores * RebirthConfig.FrostCoreBonus
end

local function commas(whole: number): string
	local text = tostring(whole)
	while true do
		local replaced, count = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
		text = replaced
		if count == 0 then
			return text
		end
	end
end

function ShopAlertRules.GainText(gain: number): string
	local percent = math.floor(gain * 100 + 0.5)
	return "+" .. (if percent < 10_000 then commas(percent) else NumberFormat.Short(percent)) .. "%"
end

function ShopAlertRules.StepNudge(state, data, ready: boolean, rebirthOpen: boolean): (boolean, boolean)
	local run = if type(data) == "table" then tonumber(data.Rebirths) or 0 else 0
	if state.run ~= run then
		state.run, state.dismissed, state.chimed = run, false, false
	end
	if rebirthOpen then
		if ready then
			state.dismissed = true
		end
		return false, false
	end
	if state.dismissed or not ShopAlertRules.Nudge(data, ready) then
		return false, false
	end
	local chime = not state.chimed
	state.chimed = true
	return true, chime
end

return ShopAlertRules
