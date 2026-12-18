--[[
place_content_check.luau - Edit mode. Checks the place-only content the scripts expect (nothing is changed):

- ServerStorage.ToolTemplates.Tool1-Tool20: a Tool with a Handle, the Tip/TrailA/TrailB attachments and a SwingTrail.
- ServerStorage.BuildingTemplates: every building's T1-T5 (a Model whose PrimaryPart is Root, Upgrades U1, U2, U3 and U5: U4 is the hit burst, an effect with no parts) and T5Far;
  the Wrecking Crane's rig attachments on every tier and its long boom (about 45 studs).
- ServerStorage.PetTemplates: every creature with a ModelId (the giants), with Normal, Gold and Far sets.
- ServerStorage.PlazaTemplates, PlotTemplates, ChristmasTemplates: every name in MapConfig's lists (and IceCometCrater).
- ServerStorage.IceTemplates.Kit.
- Every MeshPart under ServerStorage has a MeshId; the Workspace's SpawnLocation, Scenery and terrain; no Workspace
  attributes (the Studio test switches).

    python tools/run_studio_script.py tools/studio/place_content_check.luau

Returns PASS or FAIL with one line per problem.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)

local problems, notes = {}, {}
local function problem(text) table.insert(problems, text) end
local function note(text) table.insert(notes, text) end

local function folder(name)
	local found = ServerStorage:FindFirstChild(name)
	if not found then problem("ServerStorage." .. name .. " is missing") end
	return found
end

local function attachments(model)
	local set = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Attachment") then set[d.Name] = true end
	end
	return set
end

-- tools
local tools = folder("ToolTemplates")
if tools then
	for tier = 1, 20 do
		local tool = tools:FindFirstChild("Tool" .. tier)
		if not tool or not tool:IsA("Tool") then
			problem("ToolTemplates.Tool" .. tier .. " is missing or not a Tool")
		else
			if not tool:FindFirstChild("Handle") then problem("Tool" .. tier .. " has no Handle") end
			local att = attachments(tool)
			for _, name in { "Tip", "TrailA", "TrailB" } do
				if not att[name] then problem("Tool" .. tier .. " has no " .. name .. " attachment") end
			end
			if not tool:FindFirstChild("SwingTrail", true) then problem("Tool" .. tier .. " has no SwingTrail") end
		end
	end
	note("tools: Tool1-Tool20 checked")
end

-- buildings
local buildings = folder("BuildingTemplates")
local CRANE_RIG = { "SlewAxis", "BoomHeel", "Pivot", "Ball", "ChainEnd" }
if buildings then
	for _, building in BuildingConfig.Buildings do
		local set = buildings:FindFirstChild(building.Id)
		if not set then
			problem("BuildingTemplates." .. building.Id .. " is missing")
			continue
		end
		for _, tierName in { "T1", "T2", "T3", "T4", "T5", "T5Far" } do
			local model = set:FindFirstChild(tierName)
			if not model or not model:IsA("Model") then
				problem(building.Id .. "." .. tierName .. " is missing")
				continue
			end
			if tierName ~= "T5Far" then
				if not model.PrimaryPart or model.PrimaryPart.Name ~= "Root" then
					problem(building.Id .. "." .. tierName .. " has no Root PrimaryPart")
				end
				local upgrades = model:FindFirstChild("Upgrades")
				for _, index in { 1, 2, 3, 5 } do -- (upgrade 4 is the hit burst: an effect, no parts)
					if not (upgrades and upgrades:FindFirstChild("U" .. index)) then
						problem(building.Id .. "." .. tierName .. " has no Upgrades.U" .. index)
					end
				end
				if building.Id == "WreckingCrane" then
					local att = attachments(model)
					for _, name in CRANE_RIG do
						if not att[name] then problem("WreckingCrane." .. tierName .. " has no " .. name) end
					end
					local _, size = model:GetBoundingBox()
					local reach = math.max(size.X, size.Z)
					if reach < 40 then problem(("WreckingCrane.%s's boom is short: %.1f studs"):format(tierName, reach)) end
					note(("crane %s: %.1f studs long"):format(tierName, reach))
				end
			end
		end
	end
	note("buildings: " .. #BuildingConfig.Buildings .. " x T1-T5 + T5Far checked")
end

-- pets (the creatures with a mesh model: the giants)
local pets = folder("PetTemplates")
if pets then
	local count = 0
	for _, creature in CreatureConfig.Creatures do
		if creature.ModelId then
			count += 1
			local model = pets:FindFirstChild(creature.Id)
			if not model then
				problem("PetTemplates." .. creature.Id .. " is missing")
			else
				local sets = {}
				for _, d in model:GetDescendants() do
					local s = d:GetAttribute("Set")
					if s then sets[s] = true end
				end
				for _, s in { "Normal", "Gold", "Far" } do
					if not sets[s] then problem("PetTemplates." .. creature.Id .. " has no " .. s .. " set") end
				end
			end
		end
	end
	note("pets: " .. count .. " mesh creatures checked")
end

local function named(folderName, list)
	local found = folder(folderName)
	if not found then return end
	for _, name in list do
		if not found:FindFirstChild(name) then problem(folderName .. "." .. name .. " is missing") end
	end
	note(folderName .. ": " .. #list .. " checked")
end
local function keys(map)
	local list = {}
	for key in map do table.insert(list, key) end
	table.sort(list)
	return list
end
local plaza = keys(MapConfig.PlazaModels)
table.insert(plaza, "IceCometCrater")
named("PlazaTemplates", plaza)
named("PlotTemplates", keys(MapConfig.PlotModels))
named("ChristmasTemplates", keys(MapConfig.ChristmasModels))
named("IceTemplates", { "Kit" })

-- meshes
local meshes, empty = 0, 0
for _, d in ServerStorage:GetDescendants() do
	if d:IsA("MeshPart") then
		meshes += 1
		if d.MeshId == "" then
			empty += 1
			if empty <= 10 then problem("no MeshId: " .. d:GetFullName()) end
		end
	end
end
note(("ServerStorage: %d MeshParts, %d without a MeshId"):format(meshes, empty))

-- the world
if not workspace:FindFirstChildOfClass("SpawnLocation") then problem("no SpawnLocation") end
local scenery = workspace:FindFirstChild("Scenery")
if not scenery or #scenery:GetChildren() == 0 then problem("Workspace.Scenery is missing or empty") end
local terrainRegion = workspace.Terrain:CountCells()
if terrainRegion == 0 then problem("the terrain is empty") end
note("terrain cells: " .. terrainRegion)
for name, value in workspace:GetAttributes() do
	problem("Workspace attribute set: " .. name .. " = " .. tostring(value))
end

table.insert(notes, 1, if #problems == 0 then "PASS" else "FAIL: " .. #problems .. " problem(s)")
for _, p in problems do table.insert(notes, 2, "PROBLEM " .. p) end
return table.concat(notes, "\n")
