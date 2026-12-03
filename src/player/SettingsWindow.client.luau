-- The Settings screen (docs/GAME_DESIGN.md, "Screens"): music and sound volume, reduced effects for
-- low-end phones (half the particles, no camera shake), auto-equip best pets and the day-night cycle (both on by
-- default; the cycle off keeps your lighting on the pink dusk: DayNight.client), and while the Christmas event is on,
-- Santa hats on the pets you see (on by default; SantaHat). Opened from the gear button; saved on the server
-- (SaveSettings), which sets the volume attributes Audio reads.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require(ReplicatedStorage.Audio)
local EventRules = require(ReplicatedStorage.EventRules)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local ClientState = require(script.Parent.ClientState)

local remote = ReplicatedStorage:WaitForChild("SaveSettings") :: RemoteEvent
local Colors = UIKit.Colors
local player = Players.LocalPlayer

local current = { Music = 1, Sounds = 1, ReducedEffects = false, AutoEquip = true, DayNight = true, SantaHats = true }
local musicLabel, musicSlider, setMusic, soundLabel, soundSlider, setSound, effectsLabel, effectsButton
local autoLabel, autoButton, cycleLabel, cycleButton, hatsLabel, hatsButton

-- The server takes one save every half second, so quick changes wait for a quiet moment and send the latest.
local saveVersion = 0
local function save()
	saveVersion += 1
	local version = saveVersion
	task.delay(0.6, function()
		if version == saveVersion then
			remote:FireServer(table.clone(current))
		end
	end)
end

local window = ShowcaseKit.Window("SettingsWindow", "Settings", {
	width = 640,
	height = 420,
	onLayout = function(width, height)
		-- (the rows need 300 units; on a short screen, where the window gets less, they close up to fit)
		local k = math.clamp((height or 300) / 300, 0.6, 1)
		local function y(value: number): number
			return math.floor(value * k)
		end
		musicLabel.Position, musicLabel.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(width, y(32))
		musicSlider.Position, musicSlider.Size = UDim2.fromOffset(20, y(40)), UDim2.fromOffset(width - 40, 34)
		soundLabel.Position, soundLabel.Size = UDim2.fromOffset(0, y(96)), UDim2.fromOffset(width, y(32))
		soundSlider.Position, soundSlider.Size = UDim2.fromOffset(20, y(136)), UDim2.fromOffset(width - 40, 34)
		-- the switches side by side (a fourth row didn't fit the small phone screens): three, and a fourth (Santa hats)
		-- while the Christmas event is on
		local switches = { { effectsLabel, effectsButton }, { autoLabel, autoButton }, { cycleLabel, cycleButton } }
		local hats = EventRules.Live("Christmas")
		hatsLabel.Visible, hatsButton.Visible = hats, hats
		if hats then
			table.insert(switches, { hatsLabel, hatsButton })
		end
		local third = width / #switches
		local button = math.min(180, third - 16)
		for column, pair in switches do
			local left = third * (column - 1)
			-- (two lines: "Auto-equip best pets" on one line in a quarter of a phone's window was 11 px)
			pair[1].Position, pair[1].Size = UDim2.fromOffset(left + 4, y(176)), UDim2.fromOffset(third - 8, y(58))
			pair[2].Position, pair[2].Size = UDim2.fromOffset(left + third / 2 - button / 2, y(236)), UDim2.fromOffset(button, y(64))
		end
	end,
})
local content = window.content
musicLabel = UIKit.Label(content, "MusicLabel", "Music", 28)
musicLabel.TextXAlignment = Enum.TextXAlignment.Center
musicSlider, setMusic = UIKit.Slider(content, "Music", function(value)
	current.Music = value
	Audio.Preview("MusicVolume", value)
end, function(value)
	current.Music = value
	save()
end)
soundLabel = UIKit.Label(content, "SoundLabel", "Sound effects", 28)
soundLabel.TextXAlignment = Enum.TextXAlignment.Center
soundSlider, setSound = UIKit.Slider(content, "Sounds", function(value)
	current.Sounds = value
	Audio.Preview("SfxVolume", value)
end, function(value)
	current.Sounds = value
	save()
end)
effectsLabel = UIKit.Label(content, "EffectsLabel", "Reduced effects", 24, Colors.Muted)
effectsLabel.TextXAlignment = Enum.TextXAlignment.Center
effectsLabel.TextScaled = true
autoLabel = UIKit.Label(content, "AutoEquipLabel", "Auto-equip best pets", 24, Colors.Muted)
autoLabel.TextXAlignment = Enum.TextXAlignment.Center
autoLabel.TextScaled = true
cycleLabel = UIKit.Label(content, "DayNightLabel", "Day/night cycle", 24, Colors.Muted)
cycleLabel.TextXAlignment = Enum.TextXAlignment.Center
cycleLabel.TextScaled = true
hatsLabel = UIKit.Label(content, "SantaHatsLabel", "Santa hats", 24, Colors.Muted)
hatsLabel.TextXAlignment = Enum.TextXAlignment.Center
hatsLabel.TextScaled = true
for _, label in { effectsLabel, autoLabel, cycleLabel, hatsLabel } do
	-- (wrapping onto a second line rather than shrinking: never under 18, 13.5 px on a phone)
	label.TextWrapped = true
	label.TextTruncate = Enum.TextTruncate.None
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 24
	limit.MinTextSize = 18
	limit.Parent = label
end
autoButton = UIKit.Button(content, "AutoEquip", "ON", "Go", 30)
autoButton.Activated:Connect(function()
	current.AutoEquip = not current.AutoEquip
	UIKit.SetButton(autoButton, if current.AutoEquip then "ON" else "OFF", if current.AutoEquip then "Go" else "Done")
	save()
end)
cycleButton = UIKit.Button(content, "DayNight", "ON", "Go", 30)
cycleButton.Activated:Connect(function()
	current.DayNight = not current.DayNight
	UIKit.SetButton(cycleButton, if current.DayNight then "ON" else "OFF", if current.DayNight then "Go" else "Done")
	save()
end)
hatsButton = UIKit.Button(content, "SantaHats", "ON", "Go", 30)
hatsButton.Activated:Connect(function()
	current.SantaHats = not current.SantaHats
	UIKit.SetButton(hatsButton, if current.SantaHats then "ON" else "OFF", if current.SantaHats then "Go" else "Done")
	save()
end)
effectsButton = UIKit.Button(content, "ReducedEffects", "OFF", "Done", 30)
effectsButton.Activated:Connect(function()
	current.ReducedEffects = not current.ReducedEffects
	UIKit.SetButton(effectsButton, if current.ReducedEffects then "ON" else "OFF", if current.ReducedEffects then "Go" else "Done")
	save()
end)

local function load()
	local data = ClientState.Data()
	if data and data.Settings then
		current.Music = data.Settings.Music or 1
		current.Sounds = data.Settings.Sounds or 1
		current.ReducedEffects = data.Settings.ReducedEffects == true
		current.AutoEquip = data.Settings.AutoEquip ~= false
		current.DayNight = data.Settings.DayNight ~= false
		current.SantaHats = data.Settings.SantaHats ~= false
	end
	setMusic(current.Music)
	setSound(current.Sounds)
	UIKit.SetButton(effectsButton, if current.ReducedEffects then "ON" else "OFF", if current.ReducedEffects then "Go" else "Done")
	UIKit.SetButton(autoButton, if current.AutoEquip then "ON" else "OFF", if current.AutoEquip then "Go" else "Done")
	UIKit.SetButton(cycleButton, if current.DayNight then "ON" else "OFF", if current.DayNight then "Go" else "Done")
	UIKit.SetButton(hatsButton, if current.SantaHats then "ON" else "OFF", if current.SantaHats then "Go" else "Done")
end

-- the Santa hats switch comes and goes with the Christmas event (an open window lays itself out again)
game:GetService("Workspace"):GetAttributeChangedSignal(EventRules.LiveAttribute("Christmas")):Connect(function()
	local live = EventRules.Live("Christmas")
	hatsLabel.Visible, hatsButton.Visible = live, live
	if window.IsOpen() then
		window.Close()
		window.Open()
	end
end)
hatsLabel.Visible, hatsButton.Visible = EventRules.Live("Christmas"), EventRules.Live("Christmas")

local gear = player:WaitForChild("PlayerGui"):WaitForChild("HUD"):WaitForChild("Root"):WaitForChild("SettingsButton")
gear.Activated:Connect(function()
	load()
	window.Toggle()
end)
