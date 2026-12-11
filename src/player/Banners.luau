--[[
Banners (client): the big moments on screen, in the house style (UIKit labels).
  Banners.Big(title, subtitle, color, seconds?, decorate?, options?)   a big centre banner (rarity reveal, new layer, new
                                                  tool), one at a time; decorate(frame) adds something to it while it
                                                  shows (the new tool turning) and returns its clean-up. options:
                                                  Small (about 3/4 the size), Image (a picture at its left: the rescued
                                                  creature), WaitForWindows (never over an open window: it waits, and
                                                  after WINDOW_WAIT seconds becomes a toast instead, ToastText)
  Banners.Toast(text, look?, parts?)              a short line at the top (announcements, notices) in a pill, just under
                                                  the HUD's block bar and chips. look: a pill kind ("Green", "Red",
                                                  "Amber", "Blue": UITheme.Panel.Pills; the default Blue) or a Color3 (a
                                                  navy pill outlined and written in it: a rarity's colour). parts
                                                  (optional): the line drawn as words and pictures in a row instead, e.g.
                                                  { "Made room:", { Image = id }, "Snow Bunny →", { Image = id }, "Frost Wyrm" }
                                                  (text stays its key: the same text never shows twice at once)
  Banners.Hold() / Banners.Release()              another big moment is on screen (the Book card): banners and
                                                  toasts wait until it's released
  Banners.HoldToasts() / Banners.ReleaseToasts()  only the toasts wait (the Book card waiting for the rescue
                                                  banner to finish: the order is banner, card, toasts)
  Banners.Busy()                                  a big banner is showing or waiting
  Banners.Free()                                  nothing big on screen: no banner showing or waiting, nothing held
                                                  (the Ice Comet's announcement waits for it, then holds the rest)
One thing at a time, so each is readable: a toast that arrives while a big banner (or a held moment) is on screen
waits for it to finish (a Legendary rescue's banner and the server's "X freed a Legendary" toast used to overlap).
Toasts never draw over an open window: they wait until it closes (and give up after TOAST_EXPIRES seconds, so nothing
stale shows). The same line is never shown twice at once: a toast whose text is already on screen or waiting is
dropped (the same server message three times used to stack over the Welcome Back screen).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)

local Banners = {}

local _, root = UIKit.Screen("Banners", 30)
local queue = {}
local showing = false
local holds = 0
local toastHolds = 0
local waitingToasts = {} -- toasts that arrived while something big (or a window) was on screen: { text, color, at }
local onScreen = {} -- [text] = true while that toast shows
local TOAST_EXPIRES = 30 -- seconds a waiting toast is kept
local WINDOW_WAIT = 4 -- seconds a WaitForWindows banner waits for a window to close before it becomes a toast
local SMALL = 0.74 -- a Small banner's size
local showToast

local bigFrame = Instance.new("Frame")
bigFrame.Name = "Big"
bigFrame.BackgroundTransparency = 1
bigFrame.AnchorPoint = Vector2.new(0.5, 0.5)
bigFrame.Position = UDim2.fromScale(0.5, 0.34)
bigFrame.Size = UDim2.fromOffset(900, 190)
bigFrame.Visible = false
bigFrame.Parent = root
local bigScale = Instance.new("UIScale")
bigScale.Parent = bigFrame
local title = UIKit.Label(bigFrame, "Title", "", 84)
title.Size = UDim2.new(1, 0, 0, 100)
title.TextXAlignment = Enum.TextXAlignment.Center
title.TextScaled = true
local picture = Instance.new("ImageLabel") -- (an Image banner's picture, at its left)
picture.Name = "Picture"
picture.BackgroundTransparency = 1
picture.ScaleType = Enum.ScaleType.Fit
picture.AnchorPoint = Vector2.new(0, 0.5)
picture.Position, picture.Size = UDim2.new(0, 0, 0.5, 0), UDim2.fromOffset(180, 180)
picture.Visible = false
picture.Parent = bigFrame
local subtitle = UIKit.Label(bigFrame, "Subtitle", "", 40)
subtitle.Position = UDim2.fromOffset(0, 104)
subtitle.Size = UDim2.new(1, 0, 0, 56)
subtitle.TextXAlignment = Enum.TextXAlignment.Center
subtitle.TextScaled = true

local function flushToasts()
	if showing or holds > 0 or toastHolds > 0 or UIKit.AnyWindowOpen() then
		return
	end
	local now = os.clock()
	for _, toast in waitingToasts do
		if now - toast.at <= TOAST_EXPIRES and not onScreen[toast.text] then
			showToast(toast.text, toast.color, toast.parts)
		end
	end
	table.clear(waitingToasts)
end

local function nextBig()
	if holds > 0 then
		showing = false
		return -- (Release picks the queue up again)
	end
	local item = table.remove(queue, 1)
	if not item then
		showing = false
		flushToasts()
		return
	end
	showing = true
	local options = item.options or {}
	if options.WaitForWindows and UIKit.AnyWindowOpen() then
		-- never over an open window: wait for it to close, or say it in a toast if it stays open
		task.spawn(function()
			local waitedUntil = os.clock() + WINDOW_WAIT
			while UIKit.AnyWindowOpen() and os.clock() < waitedUntil do
				task.wait(0.2)
			end
			if UIKit.AnyWindowOpen() then
				showing = false
				table.insert(waitingToasts, { text = options.ToastText or item.title, color = item.color, at = os.clock() })
				nextBig()
			else
				item.options = table.clone(options)
				item.options.WaitForWindows = false
				table.insert(queue, 1, item)
				nextBig()
			end
		end)
		return
	end
	title.Text, subtitle.Text = item.title, item.subtitle or ""
	title.TextColor3 = item.color or Color3.new(1, 1, 1)
	-- an Image banner: the picture at the left, the words beside it
	picture.Visible = options.Image ~= nil
	picture.Image = options.Image or ""
	local textLeft = if options.Image then 190 else 0
	title.Position, title.Size = UDim2.fromOffset(textLeft, 0), UDim2.new(1, -textLeft, 0, 100)
	subtitle.Position, subtitle.Size = UDim2.fromOffset(textLeft, 104), UDim2.new(1, -textLeft, 0, if options.Small then 46 else 56)
	bigFrame.Visible = true
	local cleanUp = nil
	if item.decorate then
		local ok, result = pcall(item.decorate, bigFrame)
		cleanUp = if ok and type(result) == "function" then result else nil
	end
	-- (never wider than the screen, and on a narrow screen never over the HUD's menu column: it moves into the
	-- space beside it and shrinks to fit there)
	local screen = UIKit.ScreenSize()
	local full = bigFrame.Size.X.Offset
	local menu = math.min(UIKit.MenuScale() * (if options.Small then SMALL else 1), (screen.X - 24) / full)
	local left = 12
	local hud = Players.LocalPlayer.PlayerGui:FindFirstChild("HUD")
	local column = hud and hud:FindFirstChild("Menu", true)
	if column and column:IsA("GuiObject") and column.AbsoluteSize.X > 0 and column.AbsolutePosition.X < screen.X * 0.3 then
		left = column.AbsolutePosition.X + column.AbsoluteSize.X + 8 - root.AbsolutePosition.X
	end
	if (screen.X - full * menu) / 2 < left then
		local width = math.max(200, screen.X - left - 12)
		menu = math.min(menu, width / full)
		bigFrame.Position = UDim2.new(0, left + width / 2, 0.34, 0)
	else
		bigFrame.Position = UDim2.fromScale(0.5, 0.34)
	end
	bigScale.Scale = 0.2
	TweenService:Create(bigScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = menu }):Play()
	task.delay(item.seconds or 2.6, function()
		local out = TweenService:Create(bigScale, TweenInfo.new(0.2), { Scale = 0 })
		out:Play()
		out.Completed:Wait()
		bigFrame.Visible = false
		if cleanUp then
			pcall(cleanUp)
		end
		nextBig()
	end)
end

function Banners.Big(titleText: string, subtitleText: string?, color: Color3?, seconds: number?, decorate: ((Frame) -> (() -> ())?)?, options)
	table.insert(queue, { title = titleText, subtitle = subtitleText, color = color, seconds = seconds, decorate = decorate, options = options })
	if not showing then
		nextBig()
	end
end

function Banners.Busy(): boolean
	return showing or #queue > 0
end

function Banners.Free(): boolean
	return not showing and #queue == 0 and holds == 0
end

function Banners.Hold()
	holds += 1
end

function Banners.Release()
	holds = math.max(0, holds - 1)
	if holds == 0 and not showing then
		nextBig() -- (the queued banners, then the waiting toasts)
	end
end

local toastList = Instance.new("Frame")
toastList.Name = "Toasts"
toastList.BackgroundTransparency = 1
toastList.AnchorPoint = Vector2.new(0.5, 0)
toastList.Position = UDim2.new(0.5, 0, 0, 120)
toastList.Size = UDim2.fromOffset(800, 200)
toastList.Parent = root
local toastLayout = Instance.new("UIListLayout")
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
toastLayout.Padding = UDim.new(0, 6)
toastLayout.Parent = toastList
local toastScale = Instance.new("UIScale")
toastScale.Parent = toastList
local toastOrder = 0

-- A toast's colours: a pill kind's, or a Color3's (a navy pill outlined and written in it).
local PILLS = UITheme.Panel.Pills
local function lookOf(look): { Fill: Color3, Outline: Color3, Text: Color3 }
	if typeof(look) == "Color3" then
		return { Fill = PILLS.Blue.Fill, Outline = look, Text = look }
	end
	return PILLS[look or "Blue"] or PILLS.Blue
end

-- Where the toasts start: just under the HUD's top centre (the block bar, the "Too many pets!" pill and the chips),
-- else near the top.
local function toastTop(): number
	local hud = Players.LocalPlayer.PlayerGui:FindFirstChild("HUD")
	local hudRoot = hud and hud:FindFirstChild("Root")
	local bottom = nil
	if hudRoot then
		for _, name in { "BlockBar", "PetsWarning", "Chips" } do
			local item = hudRoot:FindFirstChild(name)
			if item and item:IsA("GuiObject") and item.Visible and item.AbsoluteSize.Y > 0 then
				bottom = math.max(bottom or 0, item.AbsolutePosition.Y + item.AbsoluteSize.Y - root.AbsolutePosition.Y)
			end
		end
	end
	if bottom and bottom < UIKit.ScreenSize().Y * 0.45 then
		return math.floor(bottom + 8)
	end
	return 120
end

-- A toast: a pill (UI_STYLE.md, "Pills") with its words and pictures in a row, shrunk to fit a narrow screen.
local function toastPill(text: string, look, parts, width: number, scale: number): Frame
	local colours = lookOf(look)
	-- (30 px on a 1080p PC; the words grow as the HUD shrinks, so a phone's still read about 17 px; the pictures a little
	-- taller than the words)
	local textSize = math.clamp(30 / math.max(scale, 0.01) * 0.62, 30, 36)
	local height = math.floor(textSize * 1.6) + 10
	local line = Instance.new("Frame")
	line.Name = "Toast"
	line.BackgroundTransparency = 1
	line.Size = UDim2.new(1, 0, 0, height + 6)
	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Size = UDim2.fromOffset(0, height)
	pill.BackgroundColor3 = colours.Fill
	pill.Parent = line
	UIKit.Corner(pill, height / 2)
	UIKit.Stroke(pill, colours.Outline, 3)
	local list = parts or { text }
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, if type(list[1]) == "table" then 8 else 24)
	padding.PaddingRight = UDim.new(0, if type(list[#list]) == "table" then 8 else 24)
	padding.Parent = pill
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = pill
	local fit = Instance.new("UIScale")
	fit.Parent = pill
	for order, part in list do
		if type(part) == "table" then
			local picture = Instance.new("ImageLabel")
			picture.Name = "Picture"
			picture.BackgroundTransparency = 1
			picture.ScaleType = Enum.ScaleType.Fit
			picture.Image = part.Image or ""
			picture.Size = UDim2.fromOffset(height - 8, height - 8)
			picture.LayoutOrder = order
			picture.Parent = pill
		else
			local label = UIKit.Label(pill, "Words", tostring(part), textSize, colours.Text)
			label.AutomaticSize = Enum.AutomaticSize.X
			label.Size = UDim2.fromOffset(0, textSize + 8)
			label.TextTruncate = Enum.TextTruncate.None
			label.Outline.Color, label.Outline.Thickness = UITheme.Panel.Colours.Outline, 3
			label.LayoutOrder = order
		end
	end
	-- Shrunk once, from its parts' own widths in the toast list's units. (It used to measure its AbsoluteSize on every
	-- change, but an auto-sized frame doesn't scale in step with its own UIScale, so each fit changed the size it was
	-- measured from: "Maximum event re-entrancy depth exceeded" in Output after a rescue banner.)
	local natural = padding.PaddingLeft.Offset + padding.PaddingRight.Offset
	local count = 0
	for _, child in pill:GetChildren() do
		if child:IsA("TextLabel") then
			natural += TextService:GetTextSize(child.ContentText, child.TextSize, child.Font, Vector2.new(1e5, 1e5)).X
			count += 1
		elseif child:IsA("GuiObject") then
			natural += child.Size.X.Offset
			count += 1
		end
	end
	natural += layout.Padding.Offset * math.max(count - 1, 0)
	fit.Scale = if natural > width then width / natural else 1
	return line
end

function showToast(text: string, look, parts)
	local scale = UIKit.HudPx() -- (the redesigned HUD's px: 1 on a 1080p PC)
	toastScale.Scale = scale
	local width = math.min(800, (UIKit.Viewport().X - 24) / scale) -- (fits a small phone)
	toastList.Size = UDim2.fromOffset(width, 300)
	toastList.Position = UDim2.new(0.5, 0, 0, toastTop())
	onScreen[text] = true
	toastOrder += 1
	local item = toastPill(text, look, parts, width, scale)
	item.LayoutOrder = toastOrder
	item.Parent = toastList
	task.delay(if parts then 5 else 4, function()
		-- (the outline fades with the text: alone it left a dark, unreadable ghost of the line)
		local fadeInfo = TweenInfo.new(0.5)
		for _, piece in item:GetDescendants() do
			if piece:IsA("TextLabel") then
				TweenService:Create(piece, fadeInfo, { TextTransparency = 1 }):Play()
			elseif piece:IsA("ImageLabel") then
				TweenService:Create(piece, fadeInfo, { ImageTransparency = 1 }):Play()
			elseif piece:IsA("UIStroke") then
				TweenService:Create(piece, fadeInfo, { Transparency = 1 }):Play()
			elseif piece:IsA("Frame") and piece.BackgroundTransparency < 1 then
				TweenService:Create(piece, fadeInfo, { BackgroundTransparency = 1 }):Play()
			end
		end
		task.wait(0.5)
		item:Destroy()
		onScreen[text] = nil
	end)
end

function Banners.HoldToasts()
	toastHolds += 1
end

function Banners.ReleaseToasts()
	toastHolds = math.max(0, toastHolds - 1)
	flushToasts()
end

function Banners.Toast(text: string, color: (Color3 | string)?, parts: { any }?)
	if onScreen[text] then
		return -- (already on screen)
	end
	for _, toast in waitingToasts do
		if toast.text == text then
			return -- (already waiting)
		end
	end
	if showing or holds > 0 or toastHolds > 0 or UIKit.AnyWindowOpen() then
		table.insert(waitingToasts, { text = text, color = color, parts = parts, at = os.clock() })
	else
		showToast(text, color, parts)
	end
end

-- (waiting toasts show once the window that held them closes)
local lastCheck = 0
RunService.Heartbeat:Connect(function()
	if #waitingToasts > 0 and os.clock() - lastCheck > 0.25 then
		lastCheck = os.clock()
		flushToasts()
	end
end)

return Banners
