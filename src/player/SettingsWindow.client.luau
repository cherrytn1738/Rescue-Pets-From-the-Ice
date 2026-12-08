-- The Settings screen (docs/GAME_DESIGN.md, "Screens"): music and sound volume, reduced effects for
-- low-end phones (half the particles, no camera shake), auto-equip best pets and the day-night cycle (both on by
-- default; the cycle off keeps your lighting on the pink dusk: DayNight.client), and while the Christmas event is on,
-- Santa hats on the pets you see (on by default; SantaHat). Opened from the gear button; saved on the server
-- (SaveSettings), which sets the volume attributes Audio reads. The look (store-assets/visual-review/ui-redesign/
-- settings/SPEC.md; sizes in UITheme.SettingsWindow): the shared panel shell, two volume rows (an icon and a slider) and
-- the switches as tiles (an icon, a short name, a green ON or red OFF toggle).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Audio = require(ReplicatedStorage.Audio)
local EventRules = require(ReplicatedStorage.EventRules)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local ClientState = require(script.Parent.ClientState)

local remote = ReplicatedStorage:WaitForChild("SaveSettings") :: RemoteEvent
local UITheme = UIKit.Theme
local P = UITheme.Panel
local S = UITheme.SettingsWindow
local player = Players.LocalPlayer

local current = { Music = 1, Sounds = 1, ReducedEffects = false, AutoEquip = true, DayNight = true, SantaHats = true }
local rows = {} -- the volume rows: { icon, slider }
local switches = {} -- [key] = { holder, face, icon, name, button }
local ORDER = { "ReducedEffects", "AutoEquip", "DayNight", "SantaHats" }
local setMusic, setSound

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

local function fs(size: number): number
	return math.floor(size * P.FontScale + 0.5)
end

local window = ShowcaseKit.Window("SettingsWindow", "Settings", {
	look = "Panel",
	cornerIcon = UIKit.IconImage("Settings"),
	width = 680,
	height = 560,
	onLayout = function(width, height)
		local compact = height < 380
		-- the volume rows: the icon, then the slider filling the row
		local row = if compact then S.RowCompact else S.Row
		local rowGap = if compact then 8 else S.RowGap
		for index, line in rows do
			local top = (index - 1) * (row + rowGap)
			line.icon.Position, line.icon.Size = UDim2.fromOffset(row / 2, top + row / 2), UDim2.fromOffset(row, row)
			local left = row + 24
			line.slider.Position = UDim2.fromOffset(left, top + row / 2 - S.Slider.Height / 2)
			line.slider.Size = UDim2.fromOffset(width - left - S.Slider.Knob / 2 - 4, S.Slider.Height)
		end
		-- the switch tiles side by side: three, and a fourth (Santa hats) while the Christmas event is on
		local shown = {}
		local hats = EventRules.Live("Christmas")
		for _, key in ORDER do
			local switch = switches[key]
			switch.holder.Visible = key ~= "SantaHats" or hats
			if switch.holder.Visible then
				table.insert(shown, switch)
			end
		end
		local tilesTop = 2 * row + rowGap + (if compact then 12 else 26)
		local tilesHeight = height - tilesTop - P.Tile.Lip
		local gap = S.Switch.Gap
		local tileWidth = (width - gap * (#shown - 1)) / #shown
		local toggleHeight = if compact then S.Switch.ToggleCompact else S.Switch.ToggleHeight
		-- (the name keeps room for two lines at its smallest size; the icon takes what's left)
		local iconSize = math.clamp(tilesHeight - toggleHeight - 18 - S.Switch.NameRoom - 8, S.Switch.IconCompact, S.Switch.Icon)
		for column, switch in shown do
			switch.holder.Position = UDim2.fromOffset((column - 1) * (tileWidth + gap), tilesTop)
			switch.holder.Size = UDim2.fromOffset(tileWidth, tilesHeight)
			switch.icon.Position, switch.icon.Size = UDim2.new(0.5, 0, 0, 6 + iconSize / 2), UDim2.fromOffset(iconSize, iconSize)
			local nameTop = 6 + iconSize + 2
			local nameBottom = tilesHeight - toggleHeight - 12 - 6
			switch.name.Position, switch.name.Size = UDim2.fromOffset(6, nameTop), UDim2.fromOffset(tileWidth - 12, math.max(24, nameBottom - nameTop))
			switch.button.Position = UDim2.new(0.5, 0, 1, -12 - toggleHeight / 2)
			switch.button.Size = UDim2.fromOffset(math.min(tileWidth - 24, 150), toggleHeight)
		end
	end,
})
local content = window.content

-- A volume row: its picture, then a slider in the panel's input look (a green bar, a white knob with the Outline).
local function volumeRow(name: string, icon: string, onChange: (number) -> (), onRelease: (number) -> ()): (number) -> ()
	local picture = ShowcaseKit.Picture(content, name .. "Icon", icon)
	local slider, set = UIKit.Slider(content, name, onChange, onRelease)
	slider.BackgroundColor3 = P.Colours.Input
	slider.UICorner.CornerRadius = UDim.new(0, S.Slider.Height / 2)
	local track = slider:FindFirstChildOfClass("UIStroke")
	track.Color, track.Thickness = P.Colours.InputOutline, S.Slider.Track
	local fill = slider.Fill
	fill.UICorner.CornerRadius = UDim.new(0, S.Slider.Height / 2)
	local go = UITheme.Chunky.Kinds.Go
	fill.UIGradient.Color = ColorSequence.new(go[1], go[2])
	fill.Bevel.BackgroundColor3 = go[3]
	local knob = slider.Knob
	knob.Size = UDim2.fromOffset(S.Slider.Knob, S.Slider.Knob)
	knob.UICorner.CornerRadius = UDim.new(0, S.Slider.Knob / 2)
	local edge = knob:FindFirstChildOfClass("UIStroke")
	edge.Color, edge.Thickness = P.Colours.Outline, S.Slider.KnobOutline
	knob.UIGradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 225, 245))
	table.insert(rows, { icon = picture, slider = slider })
	return set
end

-- A switch tile: the tile, its picture, its short name and the ON / OFF toggle.
local function switchTile(key: string, icon: string, name: string)
	local holder, face = ShowcaseKit.Tile(content, key .. "Tile", P.Colours.Outline)
	local picture = ShowcaseKit.Picture(face, "Icon", icon)
	picture.ZIndex = 3
	local label = UIKit.Label(face, "Name", name, fs(S.Switch.Name), nil, true)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextScaled = true
	label.TextTruncate = Enum.TextTruncate.None
	label.ZIndex = 3
	label.Outline.Color, label.Outline.Thickness = P.Colours.Outline, 3
	-- (wrapping onto a second line rather than shrinking: never under 18, 13.5 px on a phone)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize, limit.MinTextSize = fs(S.Switch.Name), S.Switch.NameMin
	limit.Parent = label
	local button = UIKit.Button(face, key, "ON", "Go", fs(S.Switch.Toggle))
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.ZIndex = 4
	button.Activated:Connect(function()
		current[key] = not current[key]
		UIKit.SetButton(button, if current[key] then "ON" else "OFF", if current[key] then "Go" else "Locked")
		save()
	end)
	switches[key] = { holder = holder, face = face, icon = picture, name = label, button = button }
end

setMusic = volumeRow("Music", "Music", function(value)
	current.Music = value
	Audio.Preview("MusicVolume", value)
end, function(value)
	current.Music = value
	save()
end)
setSound = volumeRow("Sounds", "Sound", function(value)
	current.Sounds = value
	Audio.Preview("SfxVolume", value)
end, function(value)
	current.Sounds = value
	save()
end)
switchTile("ReducedEffects", "Effects", "Fewer effects")
switchTile("AutoEquip", "AutoEquip", "Auto-equip")
switchTile("DayNight", "DayNight", "Day & night")
switchTile("SantaHats", "SantaHat", "Santa hats")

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
	for key, switch in switches do
		UIKit.SetButton(switch.button, if current[key] then "ON" else "OFF", if current[key] then "Go" else "Locked")
	end
end

-- the Santa hats switch comes and goes with the Christmas event (an open window lays itself out again)
game:GetService("Workspace"):GetAttributeChangedSignal(EventRules.LiveAttribute("Christmas")):Connect(function()
	switches.SantaHats.holder.Visible = EventRules.Live("Christmas")
	if window.IsOpen() then
		window.Close()
		window.Open()
	end
end)
switches.SantaHats.holder.Visible = EventRules.Live("Christmas")

local gear = player:WaitForChild("PlayerGui"):WaitForChild("HUD"):WaitForChild("Root"):WaitForChild("SettingsButton")
gear.Activated:Connect(function()
	load()
	window.Toggle()
end)
