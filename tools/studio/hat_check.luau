--[[
hat_check.luau (run in a Play session's CLIENT, from MCP: Edit mode's require keeps old module copies): every pet in a
row wearing its Santa hat (src/player/SantaHat.luau), to check each hat sits on the head at a good size. Builds
Workspace.HatCheck on this client (pets on a line along +X at y = 200, facing +Z) and prints each pet's spot; take
screenshots, then run it again with CLEAN = true (or end Play). Tune a pet's hat in SantaHat's HAT_FIT (Top, Width,
Tilt, Lean in the head bone's space).
]]
local CLEAN = CLEAN_OVERRIDE or false
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local old = workspace:FindFirstChild("HatCheck")
if old then
	old:Destroy()
end
local borrowed = ReplicatedStorage:FindFirstChild("PetTemplates")
if borrowed and borrowed:GetAttribute("HatCheck") then
	borrowed:Destroy()
end
if CLEAN then
	return "cleaned"
end

-- the big pets' templates, where PetLooks looks for them (PetService copies them in a running game)
if not ReplicatedStorage:FindFirstChild("PetTemplates") and ServerStorage:FindFirstChild("PetTemplates") then
	local copy = ServerStorage.PetTemplates:Clone()
	copy:SetAttribute("HatCheck", true)
	copy.Parent = ReplicatedStorage
end
local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local PetLooks = require(ReplicatedStorage.Pets.PetLooks)
local SantaHat = require(game:GetService("Players").LocalPlayer.PlayerScripts:WaitForChild("SantaHat"))

local folder = Instance.new("Folder")
folder.Name = "HatCheck"
folder.Parent = workspace
local x = 0
local out = {}
local list = {}
for _, group in { CreatureConfig.Creatures, CreatureConfig.HolidayCreatures } do
	for _, creature in group do
		table.insert(list, creature)
	end
end
for _, creature in list do
	local size = CreatureConfig.PetSize(creature.Id)
	x += size * 0.7 + 2
	local model = PetLooks.Build(creature.Id, CFrame.new(x, 200, 0) * CFrame.Angles(0, math.pi, 0), "Normal", { Strip = true })
	if model then
		model.Name = creature.Id
		model.Parent = folder
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
			end
		end
		local hat = SantaHat.Wear(model, creature.Id)
		table.insert(out, string.format("%s x=%.1f size=%.1f hat=%s", creature.Id, x, size, tostring(hat ~= nil)))
	else
		table.insert(out, creature.Id .. ": no model")
	end
	x += size * 0.7 + 2
end
return table.concat(out, "\n")
