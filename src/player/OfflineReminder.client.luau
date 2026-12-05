--[[
OfflineReminder: while Roblox's own menu is open (Escape, the Roblox button, a gamepad's menu button; its "Are you sure
you want to leave the game?" step too), two bands across the very top and the very bottom of the screen say "YOU CAN
EARN CRYSTALS WHILE YOU'RE OFFLINE", so leaving feels like a pause, not a loss (docs/GAME_DESIGN.md, "Offline reminder").

Huge, heavy, rounded letters with a thick dark outline, filling the screen's width, coloured by our aurora-leaning
rainbow (red, orange, gold, green, cyan, blue, purple) sliding slowly through the letters. They fade and slide in from
their screen edge; no sound. Only for players who really earn offline (OfflineEarningsRules.ShowsReminder: the
server's OfflinePerSecond attribute above 0, i.e. they own buildings), so the promise is always true.

Roblox draws its menu over every game UI, so the bands sit in the space it leaves free above and below its panel:
OfflineEarningsRules.ReminderBands (a phone's or a console's menu covers more; with no room for two bands only the top
one shows, with none nothing). The text fills the band on one line, or wraps onto two when one line would be under 13 px;
too small even then: that band doesn't show.
Debug "Offline reminder: show it as if Roblox's menu were open" sets the player attribute OfflineReminderPreview (a
server time it shows until), for screenshots (captures may not include Roblox's own menu).
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local OfflineEarningsRules = require(ReplicatedStorage.OfflineEarningsRules)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)

local player = Players.LocalPlayer
local CONFIG = OfflineEarningsRules.Reminder
local rgb = Color3.fromRGB
-- our aurora-leaning rainbow, round and back to red
local RAINBOW = { rgb(255, 70, 85), rgb(255, 150, 45), rgb(255, 220, 60), rgb(80, 235, 120), rgb(60, 225, 255), rgb(70, 125, 255), rgb(175, 95, 255) }
local SLIDE_SECONDS = 9 -- one full trip of the rainbow through the letters
local OUTLINE = rgb(14, 20, 44)

local gui = Instance.new("ScreenGui")
gui.Name = "OfflineReminder"
gui.DisplayOrder = 1000
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local function band(name: string)
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Font = UITheme.Font
	label.Text = CONFIG.Text
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.97, 0.92)
	label.Parent = holder
	local outline = Instance.new("UIStroke")
	outline.Color = OUTLINE
	outline.LineJoinMode = Enum.LineJoinMode.Round
	outline.Parent = label
	local gradient = Instance.new("UIGradient")
	gradient.Parent = label
	return { holder = holder, label = label, outline = outline, gradient = gradient, height = 0 }
end
local top, bottom = band("TopBand"), band("BottomBand")

local function device(): string
	if GuiService:IsTenFootInterface() or UIKit.IsTenFoot() then
		return "Console"
	end
	return if UIKit.IsSmallScreen() then "Phone" else "Desktop"
end

-- Fits a band's text: one line filling the width, or two lines; false when even two would be under MinText.
local function fit(b, width: number, height: number): boolean
	if height <= 0 then
		return false
	end
	local natural = TextService:GetTextSize(CONFIG.Text, 100, UITheme.Font, Vector2.new(1e6, 1e6)).X / 100
	local usable = width * 0.95
	local oneLine = math.min(height * 0.8, usable / natural)
	local size, wrap = oneLine, false
	if oneLine < CONFIG.MinText then
		size, wrap = math.min(height * 0.4, usable / (natural * 0.55)), true
	end
	if size < CONFIG.MinText then
		return false
	end
	b.label.TextWrapped = wrap
	b.label.TextSize = math.floor(size)
	b.outline.Thickness = math.clamp(math.floor(size / 9), 2, 9)
	return true
end

local function layout()
	local screen = gui.AbsoluteSize
	if screen.X < 10 then
		screen = Workspace.CurrentCamera.ViewportSize
	end
	local heights = OfflineEarningsRules.ReminderBands(screen.Y, device())
	top.height = if fit(top, screen.X, heights.Top) then heights.Top else 0
	bottom.height = if fit(bottom, screen.X, heights.Bottom) then heights.Bottom else 0
	top.holder.Size = UDim2.new(1, 0, 0, top.height)
	bottom.holder.Size = UDim2.new(1, 0, 0, bottom.height)
	top.holder.Visible, bottom.holder.Visible = top.height > 0, bottom.height > 0
end

-- The rainbow at x (0-1, round the cycle).
local function colourAt(x: number): Color3
	x = (x % 1) * #RAINBOW
	local index = math.floor(x)
	return RAINBOW[index + 1]:Lerp(RAINBOW[(index + 1) % #RAINBOW + 1], x - index)
end
local function slide(phase: number)
	local points = {}
	for step = 0, 10 do
		local x = step / 10
		table.insert(points, ColorSequenceKeypoint.new(x, colourAt(x * 0.95 - phase))) -- (nearly the whole rainbow across at once)
	end
	local sequence = ColorSequence.new(points)
	top.gradient.Color = sequence
	bottom.gradient.Color = sequence
end

local shown = false
local function show()
	if shown then
		return
	end
	shown = true
	layout()
	gui.Enabled = true
	-- (measured again once drawn: a font still loading measures wrong the first time)
	for _, delay in { 0.15, 0.6 } do
		task.delay(delay, function()
			if shown then
				layout()
			end
		end)
	end
	-- a gentle entrance: each band fades and slides in from its own screen edge
	top.holder.Position = UDim2.new(0, 0, 0, -top.height * 0.6)
	bottom.holder.AnchorPoint = Vector2.new(0, 1)
	bottom.holder.Position = UDim2.new(0, 0, 1, bottom.height * 0.6)
	for _, b in { top, bottom } do
		b.label.TextTransparency = 1
		b.outline.Transparency = 1
		TweenService:Create(b.label, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextTransparency = 0 }):Play()
		TweenService:Create(b.outline, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 0 }):Play()
	end
	TweenService:Create(top.holder, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0, 0, 0, 0) }):Play()
	TweenService:Create(bottom.holder, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0, 0, 1, 0) }):Play()
end
local function hide()
	shown = false
	gui.Enabled = false
end

local menuOpen = false
local function wanted(): boolean
	local preview = player:GetAttribute("OfflineReminderPreview")
	local previewing = type(preview) == "number" and Workspace:GetServerTimeNow() < preview
	return (menuOpen or previewing) and OfflineEarningsRules.ShowsReminder(player:GetAttribute("OfflinePerSecond") or 0)
end

GuiService.MenuOpened:Connect(function()
	menuOpen = true
end)
GuiService.MenuClosed:Connect(function()
	menuOpen = false
end)
UIKit.OnScreenChanged(function()
	if shown then
		layout()
	end
end)

RunService.RenderStepped:Connect(function()
	if wanted() then
		show()
		slide((os.clock() / SLIDE_SECONDS) % 1)
	elseif shown then
		hide()
	end
end)
