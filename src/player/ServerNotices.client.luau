--[[
ServerNotices (client): what the server tells everyone.
  * The update screen: while Workspace's "SoftShutdown" attribute holds a message (SoftShutdown on the
    server: the server is closing for an update, or this is the holding server on the way back), the screen
    darkens and a panel says so: the alarm clock swinging over its corner, the message, and a green "Your progress
    is saved." pill. It sits above everything else (its look: store-assets/visual-review/ui-redesign/update-screen/
    SPEC.md).
  * Server messages: a panel card just under the HUD's block bar and chips (beside the menu on a touch screen) with
    a picture over its corner, a title and a line of text for a few seconds (GameEvent "ServerMessage": admin
    announcements, "update coming" warnings, a player's rare find). One at a time, queued.
Built from the UI kit (ShowcaseKit.PanelBox, UIKit labels); its look: store-assets/visual-review/ui-redesign/
server-messages/SPEC.md.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local ATTRIBUTE = "SoftShutdown"

-- The update screen ------------------------------------------------------------------------------

local _, updateRoot = UIKit.Screen("UpdateScreen", 1000)
updateRoot.Parent.IgnoreGuiInset = true
local shade = Instance.new("Frame")
shade.Name = "Shade"
shade.BackgroundColor3 = UITheme.Panel.Colours.Lip -- (the panels' darkest navy)
shade.BackgroundTransparency = 0.25
shade.BorderSizePixel = 0
shade.Size = UDim2.fromScale(1, 1)
shade.Visible = false
shade.Active = true -- (taps don't reach the game behind it)
shade.Parent = updateRoot
local UPDATE_WIDTH = 640
local UPDATE_TITLE = 46
local updatePanel, updateBox = ShowcaseKit.PanelBox(shade, "Panel")
updatePanel.AnchorPoint = Vector2.new(0.5, 0.5)
updatePanel.Position = UDim2.fromScale(0.5, 0.5)
updatePanel.Size = UDim2.fromOffset(UPDATE_WIDTH, 280)
local updateScale = Instance.new("UIScale")
updateScale.Parent = updatePanel
local updatePicture = ShowcaseKit.Picture(updatePanel, "Picture", "WelcomeClock")
updatePicture.Size = UDim2.fromOffset(130, 130)
updatePicture.Position = UDim2.fromOffset(40, 6) -- (its centre: over the top-left corner, as a window's)
updatePicture.Rotation = UITheme.Panel.Picture.Rotation
updatePicture.ZIndex = 5
local updateTitle = UIKit.Label(updateBox, "Title", "", UPDATE_TITLE, Color3.new(1, 1, 1), true)
updateTitle.TextXAlignment = Enum.TextXAlignment.Center
updateTitle.TextYAlignment = Enum.TextYAlignment.Top
updateTitle.TextTruncate = Enum.TextTruncate.None
updateTitle.Outline.Color, updateTitle.Outline.Thickness = UITheme.Panel.Colours.Outline, 6
local updateSaved, setUpdateSaved = ShowcaseKit.Pill(updateBox, "Saved", 26, "Tick")
updateSaved.AnchorPoint = Vector2.new(0.5, 0)
setUpdateSaved("Your progress is saved.", "Green")

-- The panel's height follows the message (wrapped); it fits the screen whatever its size.
local function fitPanels()
	local titleWidth = UPDATE_WIDTH - 80
	local needed = TextService:GetTextSize(updateTitle.Text, UPDATE_TITLE, updateTitle.Font, Vector2.new(titleWidth, 1e4)).Y
	local titleTop = 70
	updateTitle.Position, updateTitle.Size = UDim2.fromOffset(40, titleTop), UDim2.fromOffset(titleWidth, needed + 4)
	local pillTop = titleTop + needed + 22
	updateSaved.Position = UDim2.new(0.5, 0, 0, pillTop)
	local height = pillTop + updateSaved.Size.Y.Offset + 32 + UITheme.Panel.Lip
	updatePanel.Size = UDim2.fromOffset(UPDATE_WIDTH, height)
	local viewport = UIKit.Viewport()
	-- (the picture hangs over the corner: room for it too)
	updateScale.Scale = math.min(UIKit.MenuScale(), (viewport.X - 24) / (UPDATE_WIDTH + 60), (viewport.Y - 24) / (height + 80))
end

local swing
local function showUpdate()
	local message = Workspace:GetAttribute(ATTRIBUTE)
	local on = type(message) == "string" and message ~= ""
	shade.Visible = on
	if swing then
		swing:Cancel()
		swing = nil
	end
	if on then
		updateTitle.Text = message
		fitPanels()
		-- the alarm clock swings gently while you wait
		updatePicture.Rotation = UITheme.Panel.Picture.Rotation - 8
		swing = TweenService:Create(updatePicture, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = UITheme.Panel.Picture.Rotation + 8 })
		swing:Play()
	end
end
Workspace:GetAttributeChangedSignal(ATTRIBUTE):Connect(showUpdate)
showUpdate()

-- Server messages --------------------------------------------------------------------------------

local P = UITheme.Panel
local MESSAGE_WIDTH = 720 -- (the card's units: px at 1080p, UIKit.HudPx)
local MESSAGE_PAD = 40
local MESSAGE_TITLE, MESSAGE_TEXT = 50, 30
local MESSAGE_PICTURE = 120
-- the picture over the card's corner, by the message: the alarm clock for an update on its way, the Pets picture for a
-- player's find (sent with WaitForWindows), the megaphone for an admin's announcement (AdminCommands' "ANNOUNCEMENT")
local function messagePictureFor(item): string?
	if item.Title == "UPDATE COMING" then
		return "WelcomeClock"
	elseif item.WaitForWindows then
		return "Pets"
	elseif item.Title == "ANNOUNCEMENT" then
		return "Megaphone"
	end
	return nil
end

local _, messageRoot = UIKit.Screen("ServerMessage", 40)
local messagePanel, messageBox = ShowcaseKit.PanelBox(messageRoot, "Panel")
messagePanel.AnchorPoint = Vector2.new(0.5, 0)
messagePanel.Position = UDim2.new(0.5, 0, 0.18, 0)
messagePanel.Size = UDim2.fromOffset(MESSAGE_WIDTH, 220)
messagePanel.Visible = false
local messageScale = Instance.new("UIScale")
messageScale.Parent = messagePanel
local messagePicture = ShowcaseKit.Picture(messagePanel, "Picture", nil)
messagePicture.Size = UDim2.fromOffset(MESSAGE_PICTURE, MESSAGE_PICTURE)
messagePicture.Position = UDim2.fromOffset(38, 4) -- (its centre: hanging over the top-left corner, as a window's)
messagePicture.Rotation = P.Picture.Rotation
messagePicture.ZIndex = 5
local messageTitle = UIKit.Label(messageBox, "Title", "", MESSAGE_TITLE, P.Colours.Amount)
messageTitle.TextXAlignment = Enum.TextXAlignment.Center
messageTitle.Outline.Color, messageTitle.Outline.Thickness = P.Colours.Outline, 6
messageTitle.Size = UDim2.fromOffset(MESSAGE_WIDTH - 2 * MESSAGE_PAD, 58)
UIKit.FitOneLine(messageTitle, MESSAGE_TITLE, 6) -- (one line, fitted whenever its text or size changes)
local messageText = UIKit.Label(messageBox, "Text", "", MESSAGE_TEXT, P.Colours.Subtitle, true)
messageText.TextXAlignment = Enum.TextXAlignment.Center
messageText.TextYAlignment = Enum.TextYAlignment.Top
messageText.TextTruncate = Enum.TextTruncate.None
messageText.Outline.Color, messageText.Outline.Thickness = P.Colours.Outline, 3

-- The card's height follows its text; it sits under the HUD's top centre (the block bar, the "Too many pets!" pill and
-- the chips) and beside the menu on a touch screen, never over it. Returns its scale.
local function layoutMessage(): number
	local textWidth = MESSAGE_WIDTH - 2 * MESSAGE_PAD
	local titleTop, titleHeight = 22, 58
	local needed = TextService:GetTextSize(messageText.Text, MESSAGE_TEXT, messageText.Font, Vector2.new(textWidth, 1e4)).Y
	local textTop = titleTop + titleHeight + 4
	messagePanel.Size = UDim2.fromOffset(MESSAGE_WIDTH, textTop + needed + 30 + P.Lip)
	-- (with a picture over the corner the title keeps clear of it)
	local titleSide = if messagePicture.Visible then MESSAGE_PICTURE - 10 else MESSAGE_PAD
	messageTitle.Position, messageTitle.Size = UDim2.fromOffset(titleSide, titleTop), UDim2.fromOffset(MESSAGE_WIDTH - 2 * titleSide, titleHeight)
	messageText.Position, messageText.Size = UDim2.fromOffset(MESSAGE_PAD, textTop), UDim2.fromOffset(textWidth, needed + 4)

	local screen = messageRoot.AbsoluteSize
	local scale = math.min(UIKit.HudPx(), (screen.X - 24) / MESSAGE_WIDTH)
	local overhang = if messagePicture.Visible then MESSAGE_PICTURE / 2 - 38 else 0
	local left = 12
	local hudRoot = Players.LocalPlayer.PlayerGui:FindFirstChild("HUD")
	hudRoot = hudRoot and hudRoot:FindFirstChild("Root")
	local menu = hudRoot and hudRoot:FindFirstChild("Menu", true)
	if UIKit.TouchLayout() and menu and menu:IsA("GuiObject") and menu.AbsoluteSize.X > 0 then
		left = menu.AbsolutePosition.X + menu.AbsoluteSize.X + 8 - messageRoot.AbsolutePosition.X
	end
	local centreX = screen.X / 2
	if centreX - (MESSAGE_WIDTH / 2 + overhang) * scale < left then
		local room = screen.X - 12 - left
		scale = math.min(scale, room / (MESSAGE_WIDTH + overhang))
		centreX = left + overhang * scale + MESSAGE_WIDTH * scale / 2
	end
	local top = screen.Y * 0.18
	if hudRoot then
		local bottom = nil
		for _, name in { "BlockBar", "PetsWarning", "Chips" } do
			local item = hudRoot:FindFirstChild(name)
			if item and item:IsA("GuiObject") and item.Visible and item.AbsoluteSize.Y > 0 then
				bottom = math.max(bottom or 0, item.AbsolutePosition.Y + item.AbsoluteSize.Y - messageRoot.AbsolutePosition.Y)
			end
		end
		if bottom and bottom < screen.Y * 0.45 then
			-- (the picture pokes above the card: keep it under the bar too)
			top = bottom + 10 + (if messagePicture.Visible then (MESSAGE_PICTURE / 2 - 4) * scale else 0)
		end
	end
	messagePanel.Position = UDim2.fromOffset(centreX, top)
	return scale
end

local queue, showing = {}, false
local function nextMessage()
	local item = table.remove(queue, 1)
	if not item then
		showing = false
		messagePanel.Visible = false
		return
	end
	showing = true
	if item.WaitForWindows then
		-- (a player's find: never over an open window; it waits, and is dropped after 30 s like a toast)
		while UIKit.AnyWindowOpen() and os.clock() - item.At < 30 do
			task.wait(0.5)
		end
		if UIKit.AnyWindowOpen() then
			nextMessage()
			return
		end
	end
	messageTitle.Text, messageText.Text = UIKit.TitleCase(item.Title), item.Text
	ShowcaseKit.SetPicture(messagePicture, messagePictureFor(item))
	local target = layoutMessage()
	messageScale.Scale = 0.2
	messagePanel.Visible = true
	TweenService:Create(messageScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target }):Play()
	task.delay(item.Seconds, function()
		local out = TweenService:Create(messageScale, TweenInfo.new(0.2), { Scale = 0 })
		out:Play()
		out.Completed:Wait()
		nextMessage()
	end)
end

ClientState.Event("ServerMessage", function(payload)
	if type(payload) ~= "table" or type(payload.Text) ~= "string" then
		return
	end
	table.insert(queue, {
		Title = tostring(payload.Title or "ANNOUNCEMENT"),
		Text = payload.Text,
		Seconds = if type(payload.Seconds) == "number" then math.clamp(payload.Seconds, 3, 30) else 8,
		WaitForWindows = payload.WaitForWindows == true,
		At = os.clock(),
	})
	if not showing then
		nextMessage()
	end
end)

UIKit.OnScreenChanged(fitPanels)
-- (a message on screen when the screen changes, a phone turned or Studio's pretend size: placed again for the new one)
UIKit.OnScreenChanged(function()
	task.defer(function()
		if showing and messagePanel.Visible then
			messageScale.Scale = layoutMessage()
		end
	end)
end)
