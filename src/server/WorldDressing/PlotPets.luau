--[[
PlotPets (server, WorldDressingService): which pets wander in each plot (WorldDressingConfig.PlotPets). Every
PublishSeconds it publishes on each owned plot the attribute WanderPets: a JSON list of { CreatureId, Golden?, Variant? },
the owner's best pets that aren't following them (WorldDressingRules.WanderPets), as many as WanderCount allows with
this many plots owned (the per-server cap). Written only when it changes; "[]" for a plot nobody owns. Every client
draws them (PlotPets.client). A debug dummy plot (FillDummyPlots, owned by nobody here) shows its block's creature, as
many times as a player's plot would, so a busy-server measure counts them.
]]
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapConfig = require(ReplicatedStorage.MapConfig)
local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local WorldDressingRules = require(ReplicatedStorage.WorldDressingRules)
local PlayerData = require(script.Parent.Parent.PlayerData)
local PlotService = require(script.Parent.Parent.PlotService)

local PlotPets = {}

local SETTINGS = WorldDressingConfig.PlotPets

local function listFor(plot: Model, count: number)
	local owner = plot:GetAttribute("Owner") or 0
	if owner == 0 then
		return {}
	end
	local player = Players:GetPlayerByUserId(owner)
	if player then
		if not PlayerData.IsReady(player) then
			return nil -- (not loaded yet: leave what's there)
		end
		local data = PlayerData.Get(player)
		return WorldDressingRules.WanderPets(data and data.Pets, data and data.Equipped, count)
	end
	-- a dummy plot (the debug menu's FillDummyPlots): its block's creature
	local block = plot:FindFirstChild("Block")
	local creatureId = block and block:GetAttribute("CreatureId")
	local list = {}
	if type(creatureId) == "string" then
		for _ = 1, count do
			table.insert(list, { CreatureId = creatureId })
		end
	end
	return list
end

-- The list a plot shows now (the debug menu prints it).
function PlotPets.ListFor(index: number)
	local plot = PlotService.Plot(index)
	return plot and HttpService:JSONDecode(plot:GetAttribute("WanderPets") or "[]") or {}
end

function PlotPets.Publish()
	local owned = 0
	for index = 1, MapConfig.PlotCount do
		local plot = PlotService.Plot(index)
		if plot and (plot:GetAttribute("Owner") or 0) ~= 0 then
			owned += 1
		end
	end
	local count = WorldDressingRules.WanderCount(owned)
	for index = 1, MapConfig.PlotCount do
		local plot = PlotService.Plot(index)
		if plot then
			local list = listFor(plot, count)
			if list then
				local text = HttpService:JSONEncode(list)
				if plot:GetAttribute("WanderPets") ~= text then
					plot:SetAttribute("WanderPets", text)
				end
			end
		end
	end
end

function PlotPets.Start()
	task.spawn(function()
		while true do
			local ok, err = pcall(PlotPets.Publish)
			if not ok then
				warn("[World] wandering pets: " .. tostring(err))
			end
			task.wait(SETTINGS.PublishSeconds)
		end
	end)
end

return PlotPets
