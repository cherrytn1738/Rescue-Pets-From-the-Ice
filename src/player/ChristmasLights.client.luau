-- ChristmasLights: the Christmas decorations' lights on this client (docs/GAME_DESIGN.md, "Christmas event"). Every
-- glowing part under Workspace.Christmas (the string lights' bulbs, the tree's bulbs and star: Neon) shows its full
-- colour at dusk and night and a share of it by day (EventConfig.Christmas.Lights, by the look DayNight.client applies:
-- the Lighting attribute Look); the tree's two PointLights go from their NightBrightness to their DayBrightness, and
-- are off with reduced effects. The Jingle Reindeer's fairy lights follow the same rule (PetBuild's glow parts named
-- "Fairy..."). With streaming, a plot's decorations come and go: each part that arrives takes the current look.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local EventConfig = require(ReplicatedStorage.EventConfig)
local Effects = require(script.Parent:WaitForChild("Effects"))

local LIGHTS = EventConfig.Christmas.Lights

local function share(): number
	return LIGHTS[Lighting:GetAttribute("Look") or "PinkDusk"] or 1
end

local function isDay(): boolean
	return (Lighting:GetAttribute("Look") or "PinkDusk") == "Day"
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
end
Lighting:GetAttributeChangedSignal("Look"):Connect(refresh)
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
