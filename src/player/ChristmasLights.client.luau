-- ChristmasLights: the Christmas decorations' lights on this client (docs/GAME_DESIGN.md, "Christmas event"). Every
-- glowing part under Workspace.Christmas (the string lights' bulbs, the tree's bulbs and star: Neon) shows its full
-- colour at dusk and night and a share of it by day (EventConfig.Christmas.Lights, by the look DayNight.client applies:
-- the Lighting attribute LightingPreset, LightingConfig.Apply); the tree's two PointLights go from their NightBrightness to their DayBrightness, and
-- are off with reduced effects. The Jingle Reindeer's fairy lights (its DayDim palette keys, CreatureConfig) follow the
-- same rule wherever the pet is drawn in the world (Workspace.ClientEffects: followers, the rescue moment). With
-- streaming, a plot's decorations come and go: each part that arrives takes the current look.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local EventConfig = require(ReplicatedStorage.EventConfig)
local Effects = require(script.Parent:WaitForChild("Effects"))

local LIGHTS = EventConfig.Christmas.Lights

local function share(): number
	return LIGHTS[Lighting:GetAttribute("LightingPreset") or "PinkDusk"] or 1
end

local function isDay(): boolean
	return (Lighting:GetAttribute("LightingPreset") or "PinkDusk") == "Day"
end

local function apply(thing: Instance)
	if thing:IsA("BasePart") and thing.Material == Enum.Material.Neon then
		local base = thing:GetAttribute("FullColor")
		if base == nil then
			base = thing.Color
			thing:SetAttribute("FullColor", base) -- (on this client only)
		end
		local k = share()
		thing.Color = Color3.new(base.R * k, base.G * k, base.B * k)
	elseif thing:IsA("PointLight") then
		local night = thing:GetAttribute("NightBrightness")
		local day = thing:GetAttribute("DayBrightness")
		if night then
			thing.Brightness = if isDay() then day or night else night
			thing.Enabled = not Effects.Reduced() and thing.Brightness > 0
		end
	end
end

local function applyAll(root: Instance)
	for _, thing in root:GetDescendants() do
		apply(thing)
	end
end

local watched = nil
local function watch(folder: Instance)
	if watched == folder then
		return
	end
	watched = folder
	applyAll(folder)
	folder.DescendantAdded:Connect(apply)
end

-- A pet's fairy lights: a Neon part named for one of its creature's DayDim keys (the model is named after the creature,
-- or "Pet_<owner>_<creature>" for a follower).
local dimKeys = {}
for _, creature in CreatureConfig.HolidayCreatures do
	if creature.DayDim then
		dimKeys[creature.Id] = creature.DayDim
	end
end
local function petLight(part: Instance): boolean
	if not part:IsA("BasePart") or part.Material ~= Enum.Material.Neon then
		return false
	end
	local model = part:FindFirstAncestorOfClass("Model")
	if not model then
		return false
	end
	for creatureId, keys in dimKeys do
		if keys[part.Name] and (model.Name == creatureId or string.sub(model.Name, -#creatureId - 1) == "_" .. creatureId) then
			return true
		end
	end
	return false
end
local pets = Effects.Folder()
local function applyPets()
	for _, part in pets:GetDescendants() do
		if petLight(part) then
			apply(part)
		end
	end
end
pets.DescendantAdded:Connect(function(part)
	task.defer(function() -- (after PetLooks has coloured it)
		if part.Parent and petLight(part) then
			apply(part)
		end
	end)
end)

Workspace.ChildAdded:Connect(function(child)
	if child.Name == "Christmas" then
		watch(child)
	end
end)
local existing = Workspace:FindFirstChild("Christmas")
if existing then
	watch(existing)
end

local function refresh()
	local folder = Workspace:FindFirstChild("Christmas")
	if folder then
		applyAll(folder)
	end
	applyPets()
end
Lighting:GetAttributeChangedSignal("LightingPreset"):Connect(refresh)
-- (reduced effects switched in Settings: the PointLights follow)
local reduced = Effects.Reduced()
task.spawn(function()
	while true do
		task.wait(1)
		if Effects.Reduced() ~= reduced then
			reduced = Effects.Reduced()
			refresh()
		end
	end
end)
