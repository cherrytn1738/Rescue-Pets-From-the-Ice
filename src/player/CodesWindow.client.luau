--[[
The Codes window, opened from the HUD's CODES button or the codes kiosk in the plaza: type a promo code, press
REDEEM. Its design: store-assets/visual-review/codes-redesign/figma/ (SPEC.md); every colour and size is in
UITheme.CodesWindow, in pixels at 1920x1080, laid out under one UIScale (1 at 1080p), so it shrinks by the same
factor on every screen.

The window only sends what was typed (RedeemCode); the server checks the code, gives the reward and answers
{ ok, result, message, rewards } (CodeService). The result picks the look:
 * Empty        the blue outline, no result
 * Success      green outline, a card with the tick, "Redeemed!" and one tile per reward the code really gave
                (CodeTiles): ReadyChime, then the tiles pop in one after another, a Click as each lands
 * NotFound, Expired   red outline and pill
 * AlreadyUsed  amber outline and pill
 * Refused      any other refusal (typing too fast, data loading, no answer): amber, "Try again in a moment"
 An error plays Nope and shakes the window. Typing again goes back to Empty.

Gamepad: the input box is selected when the window opens; A on it types (empty) or redeems (a code typed); the
on-screen keyboard's confirm redeems too; B closes (UIKit).
]]
local GuiService = game:GetService("GuiService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local CodeTiles = require(ReplicatedStorage.CodeTiles)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)

local remote = ReplicatedStorage:WaitForChild("RedeemCode") :: RemoteFunction
local T = UITheme.CodesWindow
local C = T.Colours
local WHITE = Color3.new(1, 1, 1)

-- A text size from the design: Roblox draws Fredoka One about 15% smaller than Figma at the same size, so every
-- size is multiplied by FontScale to read as the design does (outlines stay at the design's pixels).
local function fs(size: number): number
	return math.floor(size * T.FontScale + 0.5)
end

-- Heights of the window's parts (the panel's rows), for the window's height in each state. One reward shows one big
-- tile (T.BigTile), two or more the row of normal tiles (T.Tile).
local function cardHeight(rewards: number): number
	local tile = if rewards == 1 then T.BigTile else T.Tile
	return T.Card.PadY * 2 + math.max(tile.Size + tile.Lip, T.Card.TickSize + T.Card.TickGap + math.ceil(T.Card.Redeemed * 1.2))
end
local PILL_HEIGHT = T.Pill.PadY * 2 + T.Pill.Dot + T.Pill.DotOutline * 2
local BASE_HEIGHT = T.TopSpace + T.Panel.PadY * 2 + T.Panel.Lip + T.Title.Height + T.Subtitle.Height + T.Row.Height + T.Footnote.Height + T.Panel.Gap * 3

local function heightFor(state: string, rewards: number?): number
	if state == "Success" then
		return BASE_HEIGHT + T.Panel.Gap + cardHeight(rewards or 1)
	elseif state == "Empty" then
		return BASE_HEIGHT
	end
	return BASE_HEIGHT + T.Panel.Gap + PILL_HEIGHT
end
local TALLEST = math.max(heightFor("Success", 1), heightFor("Success", 2))

-- The window's scale (UITheme.CodesWindow.Scale): the screen's height over 1080, fitted to the screen.
local function windowScale(): number
	local rule = T.Scale
	local viewport, screen = UIKit.Viewport(), UIKit.ScreenSize()
	-- (on a phone, 390 / 1080 would be far too small: it never goes under the menus' floor, then fits the screen)
	local wanted = math.max(UITheme.Scale.MenuFloor, viewport.Y / rule.Height * (if UIKit.IsTenFoot() then UITheme.Scale.TenFoot else 1))
	local fitHeight = (screen.Y - rule.Margin * 2) / (TALLEST - rule.VisualTop)
	local fitWidth = (screen.X - rule.Margin * 2) / (T.Width + T.Ticket.Size * 0.5)
	return math.max(rule.MinScale, math.min(wanted, fitHeight, fitWidth))
end

-- An outline drawn inside the object's edge where Roblox can (the design's inside outlines), else outside.
local function stroke(parent: Instance, colour: Color3, thickness: number, inside: boolean?): UIStroke
	local line = UIKit.Stroke(parent, colour, thickness)
	if inside then
		pcall(function()
			(line :: any).BorderStrokePosition = (Enum :: any).BorderStrokePosition.Inner
		end)
	end
	return line
end

-- A hard shadow under a rounded box: a copy of its shape `drop` px lower, behind it.
local function lip(parent: Instance, behind: GuiObject, colour: Color3, drop: number, radius: number): Frame
	local shadow = Instance.new("Frame")
	shadow.Name = behind.Name .. "Lip"
	shadow.BorderSizePixel = 0
	shadow.BackgroundColor3 = colour
	shadow.AnchorPoint = behind.AnchorPoint
	shadow.Position = behind.Position + UDim2.fromOffset(0, drop)
	shadow.Size = behind.Size
	shadow.ZIndex = behind.ZIndex - 1
	UIKit.Corner(shadow, radius)
	shadow.Parent = parent
	behind:GetPropertyChangedSignal("Position"):Connect(function()
		shadow.Position = behind.Position + UDim2.fromOffset(0, drop)
	end)
	behind:GetPropertyChangedSignal("Size"):Connect(function()
		shadow.Size = behind.Size
	end)
	return shadow
end

-- A plain label in the house font: no outline unless the design gives one.
local function text(parent: Instance, name: string, value: string, size: number, colour: Color3, outline: number?): TextLabel
	local label = UIKit.Label(parent, name, value, size, colour)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextTruncate = Enum.TextTruncate.None
	local line = label:FindFirstChild("Outline") :: UIStroke
	if outline then
		line.Color, line.Thickness = C.Outline, outline
	else
		line.Enabled = false
	end
	return label
end

local function textWidth(value: string, size: number): number
	return TextService:GetTextSize(value, size, UITheme.Font, Vector2.new(1e6, 1e6)).X
end

local box: TextBox, redeem: TextButton, body: Frame
local state = "Empty"
local showEmpty: () -> ()

local window
local options = {
	theme = "Codes",
	width = T.Width,
	height = heightFor("Empty"),
	titleSize = fs(T.Title.Size),
	titleRise = T.TopSpace,
	titleOutline = T.Title.Outline,
	closeSize = T.Close.Size,
	cornerIcon = UIKit.IconImage("Codes"),
	cornerIconSize = T.Ticket.Size,
	scale = windowScale,
	firstSelection = function()
		return box
	end,
	onLayout = function(width)
		-- the kit's title, ticket and close button, moved to the design's places
		local panel = window.panel
		local titleY = T.TopSpace + T.Panel.PadY + T.Title.Height / 2
		window.title.Position = UDim2.fromOffset(width / 2, titleY)
		-- (taller than its row: the kit fits the title to 95% of its box's height)
		window.title.Size = UDim2.fromOffset(width - 2 * (T.Close.Size + T.Panel.PadX), math.ceil(fs(T.Title.Size) * 1.12))
		local shadow = panel:FindFirstChild("TitleShadow") :: TextLabel
		shadow.Position, shadow.Size = window.title.Position + UDim2.fromOffset(0, 5), window.title.Size
		local ticket = panel:FindFirstChild("CornerIcon") :: ImageLabel?
		if ticket then
			ticket.Position, ticket.Rotation = UDim2.fromOffset(T.Ticket.Centre.X, T.Ticket.Centre.Y), T.Ticket.Rotation
		end
		local close = panel:FindFirstChild("Close") :: TextButton
		close.Position = UDim2.new(1, T.Close.Centre.X - T.Width, 0, T.Close.Centre.Y)
		-- the panel above its lip; centred on what shows (from the ticket's top, above the window, down to the lip)
		window.box.Size = UDim2.new(1, 0, 1, -T.TopSpace - T.Panel.Lip)
		panel.Position = UDim2.new(0.5, 0, 0.5, -T.Scale.VisualTop / 2 * window.scale)
		-- the smallest text stays readable on a small phone (the only one that would drop under 13 px)
		local footnote = body:FindFirstChild("Footnote") :: TextLabel?
		if footnote then
			footnote.TextSize = math.max(fs(T.Footnote.Size), math.ceil(T.Footnote.MinPx / window.scale))
		end
	end,
	onOpen = function()
		box.Text = ""
		showEmpty()
	end,
}
window = UIKit.Window("CodesWindow", "Codes", options)

-- The panel: the kit's box in the design's look ----------------------------------------------------
local panel, panelBox = window.panel, window.box
for _, child in panelBox:GetChildren() do
	if child:IsA("UICorner") then
		child.CornerRadius = UDim.new(0, T.Panel.Corner)
	elseif child:IsA("UIStroke") then
		child.Color, child.Thickness = C.Outline, T.Panel.Outline
		pcall(function()
			(child :: any).BorderStrokePosition = (Enum :: any).BorderStrokePosition.Inner
		end)
	elseif child.Name == "Rim" then
		child:Destroy()
	elseif child.Name == "Checker" then
		(child:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(0, T.Panel.Corner)
	end
end
panelBox.ZIndex = 2
lip(panel, panelBox, C.Lip, T.Panel.Lip, T.Panel.Corner)
window.title.TextColor3 = WHITE
do -- (the kit fits the title's outline to its size: the design's is 8 px)
	local titleLine = window.title:FindFirstChild("Outline") :: UIStroke
	local function keep()
		if titleLine.Thickness ~= T.Title.Outline then
			titleLine.Thickness = T.Title.Outline
		end
	end
	titleLine:GetPropertyChangedSignal("Thickness"):Connect(keep)
	keep()
end

-- The close button: the kit's, in the design's size, colours and lip.
local close = panel:FindFirstChild("Close") :: TextButton
do
	local visual = close:FindFirstChild("Visual") :: Frame
	visual:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, T.Close.Corner)
	local line = visual:FindFirstChildOfClass("UIStroke") :: UIStroke
	line.Color, line.Thickness = C.Outline, T.Close.Outline
	visual:FindFirstChildOfClass("UIGradient").Color = ColorSequence.new(C.Close[1], C.Close[2])
	local rim = visual:FindFirstChild("Rim")
	if rim then
		rim:Destroy()
	end
	local x = visual:FindFirstChild("X") :: TextLabel
	x.TextSize = fs(T.Close.X)
	x:GetPropertyChangedSignal("TextSize"):Connect(function()
		if x.TextSize ~= fs(T.Close.X) then
			x.TextSize = fs(T.Close.X)
		end
	end)
	x.Outline.Color, x.Outline.Thickness = C.Outline, T.Close.XOutline
	local shadow = Instance.new("Frame")
	shadow.Name = "Lip"
	shadow.BorderSizePixel = 0
	shadow.BackgroundColor3 = C.Close[3]
	shadow.Position, shadow.Size = UDim2.fromOffset(0, T.Close.Lip), UDim2.fromScale(1, 1)
	shadow.ZIndex = visual.ZIndex - 1
	UIKit.Corner(shadow, T.Close.Corner)
	shadow.Parent = close
end

-- The body: everything below the title, in a column -----------------------------------------------
body = Instance.new("Frame")
body.Name = "Body"
body.BackgroundTransparency = 1
body.Position = UDim2.fromOffset(T.Panel.PadX, T.Panel.PadY)
body.Size = UDim2.new(1, -T.Panel.PadX * 2, 1, -T.Panel.PadY * 2)
body.ZIndex = 3
body.Parent = panelBox
local column = Instance.new("UIListLayout")
column.SortOrder = Enum.SortOrder.LayoutOrder
column.HorizontalAlignment = Enum.HorizontalAlignment.Center
column.Padding = UDim.new(0, T.Panel.Gap)
column.Parent = body
local innerWidth = T.Width - T.Panel.PadX * 2

local titleSpace = Instance.new("Frame") -- (the kit's title sits over it, in the panel)
titleSpace.Name = "TitleSpace"
titleSpace.BackgroundTransparency = 1
titleSpace.Size = UDim2.new(1, 0, 0, T.Title.Height)
titleSpace.LayoutOrder = 1
titleSpace.Parent = body

local subtitle = text(body, "Subtitle", "Enter a code for free rewards!", fs(T.Subtitle.Size), C.Subtitle)
subtitle.Size = UDim2.new(1, 0, 0, T.Subtitle.Height)
subtitle.LayoutOrder = 2

-- The input row: the box and REDEEM.
local row = Instance.new("Frame")
row.Name = "InputRow"
row.BackgroundTransparency = 1
row.Size = UDim2.new(1, 0, 0, T.Row.Height)
row.LayoutOrder = 3
row.Parent = body

box = UIKit.TextBox(row, "CodeBox", "Type a code here")
box.Size = UDim2.fromOffset(innerWidth - T.Row.Gap - T.Redeem.Width, T.Row.Height)
box.BackgroundColor3 = C.Input
box.TextColor3 = C.Typed
box.PlaceholderColor3 = C.Placeholder
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextSize = fs(T.Input.Placeholder)
box:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, T.Input.Corner)
local boxLine = box:FindFirstChildOfClass("UIStroke") :: UIStroke
boxLine.Color, boxLine.Thickness = C.Field.Empty, T.Input.Outline
pcall(function()
	(boxLine :: any).BorderStrokePosition = (Enum :: any).BorderStrokePosition.Inner
end)
local boxPad = box:FindFirstChildOfClass("UIPadding") :: UIPadding
boxPad.PaddingLeft, boxPad.PaddingRight = UDim.new(0, T.Input.Pad), UDim.new(0, T.Input.Pad)
UIKit.MarkSelectable(box)

redeem = UIKit.Button(row, "RedeemButton", "REDEEM", "Go", fs(T.Redeem.Text))
redeem.AnchorPoint = Vector2.new(1, 0)
redeem.Position = UDim2.fromScale(1, 0)
redeem.Size = UDim2.fromOffset(T.Redeem.Width, T.Row.Height)
do
	local visual = redeem:FindFirstChild("Visual") :: Frame
	visual.Face.Color = ColorSequence.new(C.Redeem[1], C.Redeem[2])
	for _, child in visual:GetDescendants() do
		if child:IsA("UICorner") then
			child.CornerRadius = UDim.new(0, T.Redeem.Corner)
		end
	end
	local line = visual:FindFirstChildOfClass("UIStroke") :: UIStroke
	line.Color, line.Thickness = C.Outline, T.Redeem.Outline
	for _, name in { "Rim", "Edge" } do
		local part = visual:FindFirstChild(name)
		if part then
			part:Destroy()
		end
	end
	-- (a fixed size in the window's units: the kit's TextScaled caption caps its size in screen pixels, so under the
	-- window's UIScale it would fill the button on a phone)
	local caption = visual:FindFirstChild("Caption") :: TextLabel
	caption.TextScaled = false
	caption.TextSize = fs(T.Redeem.Text)
	caption.Outline.Color, caption.Outline.Thickness = C.Outline, T.Redeem.TextOutline
	local shadow = Instance.new("Frame")
	shadow.Name = "Lip"
	shadow.BorderSizePixel = 0
	shadow.BackgroundColor3 = C.Redeem[3]
	shadow.Position, shadow.Size = UDim2.fromOffset(0, T.Redeem.Lip), UDim2.fromScale(1, 1)
	shadow.ZIndex = visual.ZIndex - 1
	UIKit.Corner(shadow, T.Redeem.Corner)
	shadow.Parent = redeem
end

-- The result: the success card or an error pill (rebuilt for each answer).
local result = Instance.new("Frame")
result.Name = "Result"
result.BackgroundTransparency = 1
result.Size = UDim2.new(1, 0, 0, 0)
result.LayoutOrder = 4
result.Visible = false
result.Parent = body

local footnote = text(body, "Footnote", "Not case-sensitive  ·  Each code works once", fs(T.Footnote.Size), C.Footnote)
footnote.Size = UDim2.new(1, 0, 0, T.Footnote.Height)
footnote.LayoutOrder = 5

-- States -------------------------------------------------------------------------------------------

local version = 0 -- (a newer state cancels the tiles still popping in from an older one)

-- The window's height follows the state (the kit reads options.height on every layout).
local function setHeight(newState: string, rewards: number?)
	state = newState
	options.height = heightFor(newState, rewards)
	window.Layout()
end

local function list(parent: Instance, direction: Enum.FillDirection, gap: number): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = direction
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, gap)
	layout.Parent = parent
	return layout
end

local function icon(parent: Instance, name: string, image: string?, size: number): ImageLabel
	local picture = Instance.new("ImageLabel")
	picture.Name = name
	picture.BackgroundTransparency = 1
	picture.Image = image or ""
	picture.ScaleType = Enum.ScaleType.Fit
	picture.Size = UDim2.fromOffset(size, size)
	picture.Parent = parent
	return picture
end

-- One reward tile (gold outline, lip) with the reward's icon above its amount: sizes T.Tile, or T.BigTile for a
-- code's only reward.
local function tile(parent: Instance, order: number, reward, sizes): Frame
	local look = CodeTiles.For(reward)
	local holder = Instance.new("Frame")
	holder.Name = "Tile" .. order
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(sizes.Size, sizes.Size + sizes.Lip)
	holder.LayoutOrder = order
	holder.Parent = parent
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BackgroundColor3 = WHITE
	face.BorderSizePixel = 0
	face.Size = UDim2.fromOffset(sizes.Size, sizes.Size)
	face.ZIndex = 5
	UIKit.Corner(face, sizes.Corner)
	UIKit.Gradient(face, C.Tile.Top, C.Tile.Bottom)
	stroke(face, C.Tile.Outline, sizes.Outline, true)
	face.Parent = holder
	lip(holder, face, C.Lip, sizes.Lip, sizes.Corner)
	local picture = icon(face, "Icon", look.Icon, sizes.Icon)
	picture.AnchorPoint, picture.Position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, sizes.IconTop)
	picture.ZIndex = 6
	local amount = text(face, "Amount", look.Text, fs(sizes.Amount), C.Amount, sizes.AmountOutline)
	amount.AnchorPoint, amount.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -sizes.AmountBottom)
	amount.Size = UDim2.fromOffset(sizes.Size - 12, math.ceil(fs(sizes.Amount) * 1.1))
	amount.ZIndex = 7
	UIKit.FitOneLine(amount, fs(sizes.Amount), sizes.AmountOutline)
	return holder
end

local function showSuccess(rewards)
	result:ClearAllChildren()
	result.Size = UDim2.new(1, 0, 0, cardHeight(#rewards))
	local card = Instance.new("Frame")
	card.Name = "SuccessCard"
	card.BackgroundColor3 = C.SuccessCard.Fill
	card.BorderSizePixel = 0
	card.Size = UDim2.fromScale(1, 1)
	card.ZIndex = 4
	UIKit.Corner(card, T.Card.Corner)
	stroke(card, C.SuccessCard.Outline, T.Card.Outline, true)
	card.Parent = result
	list(card, Enum.FillDirection.Horizontal, T.Card.Gap)

	local done = Instance.new("Frame")
	done.Name = "Redeemed"
	done.BackgroundTransparency = 1
	done.LayoutOrder = 1
	local doneWidth = textWidth("Redeemed!", fs(T.Card.Redeemed)) + T.Card.RedeemedOutline * 2
	done.Size = UDim2.fromOffset(doneWidth, T.Card.TickSize + T.Card.TickGap + math.ceil(T.Card.Redeemed * 1.2))
	done.Parent = card
	list(done, Enum.FillDirection.Vertical, T.Card.TickGap)
	icon(done, "Tick", UIKit.IconImage("Tick"), T.Card.TickSize).LayoutOrder = 1
	local word = text(done, "Word", "Redeemed!", fs(T.Card.Redeemed), C.Redeemed, T.Card.RedeemedOutline)
	word.Size = UDim2.fromOffset(doneWidth, math.ceil(T.Card.Redeemed * 1.2))
	word.LayoutOrder = 2

	local tiles = Instance.new("Frame")
	tiles.Name = "Tiles"
	tiles.BackgroundTransparency = 1
	tiles.LayoutOrder = 2
	local count = math.max(1, #rewards)
	local sizes = if count == 1 then T.BigTile else T.Tile
	local rowWidth = count * sizes.Size + (count - 1) * T.Tile.Gap
	tiles.Size = UDim2.fromOffset(rowWidth, sizes.Size + sizes.Lip)
	tiles.Parent = card
	list(tiles, Enum.FillDirection.Horizontal, T.Tile.Gap)
	-- (more tiles than the card holds: the row shrinks to fit)
	local room = innerWidth - T.Card.PadX * 2 - T.Card.Gap - doneWidth
	if rowWidth > room then
		local shrink = Instance.new("UIScale")
		shrink.Scale = room / rowWidth
		shrink.Parent = tiles
	end

	UIKit.PlaySound("ReadyChime")
	local myVersion = version
	for index, reward in rewards do
		local holder = tile(tiles, index, reward, sizes)
		local pop = Instance.new("UIScale")
		pop.Name = "PopScale"
		pop.Scale = T.Motion.TileFrom
		pop.Parent = holder
		holder.Visible = false
		task.delay(T.Motion.TileStart + (index - 1) * T.Motion.TileTime, function()
			if version ~= myVersion or not holder.Parent then
				return
			end
			holder.Visible = true
			TweenService:Create(pop, TweenInfo.new(T.Motion.TileTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			task.delay(T.Motion.TileTime, function()
				if version == myVersion then
					UIKit.PlaySound("Click")
				end
			end)
		end)
	end
end

local function showError(style: string, message: string)
	result:ClearAllChildren()
	result.Size = UDim2.new(1, 0, 0, PILL_HEIGHT)
	local colours = C.Pills[style]
	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.AnchorPoint, pill.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	pill.BackgroundColor3 = colours.Fill
	pill.BorderSizePixel = 0
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Size = UDim2.fromOffset(0, PILL_HEIGHT)
	pill.ZIndex = 4
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = pill
	stroke(pill, colours.Outline, T.Pill.Outline, true)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, T.Pill.PadLeft), UDim.new(0, T.Pill.PadRight)
	pad.Parent = pill
	list(pill, Enum.FillDirection.Horizontal, T.Pill.Gap)
	pill.Parent = result

	local dotBox = Instance.new("Frame") -- (the dot's outline is outside it: room for it in the row)
	dotBox.Name = "Alert"
	dotBox.BackgroundTransparency = 1
	dotBox.Size = UDim2.fromOffset(T.Pill.Dot + T.Pill.DotOutline * 2, T.Pill.Dot + T.Pill.DotOutline * 2)
	dotBox.LayoutOrder = 1
	dotBox.Parent = pill
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint, dot.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromOffset(T.Pill.Dot, T.Pill.Dot)
	dot.BackgroundColor3 = colours.Outline
	dot.BorderSizePixel = 0
	dot.ZIndex = 5
	local dotRound = Instance.new("UICorner")
	dotRound.CornerRadius = UDim.new(0.5, 0)
	dotRound.Parent = dot
	stroke(dot, C.Outline, T.Pill.DotOutline)
	dot.Parent = dotBox
	local bang = text(dot, "Bang", "!", fs(T.Pill.Bang), WHITE)
	bang.Size = UDim2.fromScale(1, 1)
	bang.ZIndex = 6

	-- the message: one line, or two for a long refusal
	local most = innerWidth - T.Pill.PadLeft - T.Pill.PadRight - T.Pill.Gap - dotBox.Size.X.Offset - 8
	local words = text(pill, "Message", message, fs(T.Pill.Text), colours.Text)
	words.LayoutOrder = 2
	words.ZIndex = 5
	local width = math.min(most, math.ceil(textWidth(message, fs(T.Pill.Text))) + 2)
	words.Size = UDim2.fromOffset(width, PILL_HEIGHT - T.Pill.PadY * 2)
	if textWidth(message, fs(T.Pill.Text)) > most then
		UIKit.FitOneLine(words, fs(T.Pill.Text)) -- (a long refusal from a reward kind: smaller, on one line)
	end
end

local function setOutline(look: string)
	boxLine.Color = if look == "Empty" then C.Field.Empty elseif look == "Success" then C.Field.Success else C.Field[look]
	boxLine.Thickness = if look == "Empty" then T.Input.Outline else T.Input.StateOutline
end

function showEmpty()
	version += 1
	result:ClearAllChildren()
	result.Visible = false
	setOutline("Empty")
	setHeight("Empty")
end

local function shake()
	local home = panel.Position
	local step = T.Motion.ShakeStep
	local px = T.Motion.ShakePx * window.scale
	task.spawn(function()
		for _, x in { -px, px, -px, px, 0 } do
			TweenService:Create(panel, TweenInfo.new(step, Enum.EasingStyle.Sine), { Position = home + UDim2.fromOffset(x, 0) }):Play()
			task.wait(step)
		end
		panel.Position = home
	end)
end

-- Shows the server's answer (or a local refusal) as the window's state.
local function show(reply)
	version += 1
	local kind = reply.result
	if reply.ok then
		kind = "Success"
	elseif T.Styles[kind] == nil then
		kind = "Refused"
	end
	local look = T.Styles[kind]
	-- (a refusal never fails silently: anything but the four known results reads "Try again in a moment", except the
	-- window's own "Type a code first")
	local message = if kind == "Refused" and not reply.local_ then T.RefusedText else tostring(reply.message or "")
	result.Visible = true
	setOutline(look)
	if kind == "Success" then
		showSuccess(if type(reply.rewards) == "table" then reply.rewards else {})
	else
		showError(look, message)
		UIKit.PlaySound("Invalid")
		shake()
	end
	setHeight(kind, if kind == "Success" and type(reply.rewards) == "table" then #reply.rewards else nil)
end

-- Redeeming ---------------------------------------------------------------------------------------

local busy = false
local function send()
	if busy then
		return
	end
	if string.match(box.Text, "^%s*$") then
		show({ ok = false, result = "Refused", message = "Type a code first", local_ = true })
		return
	end
	busy = true
	UIKit.SetButton(redeem, "...", nil, false)
	local ok, reply = pcall(function()
		return remote:InvokeServer(box.Text)
	end)
	busy = false
	UIKit.SetButton(redeem, "REDEEM", nil, true)
	if not ok or type(reply) ~= "table" then
		reply = { ok = false, result = "Refused", message = "The server didn't answer. Try again" }
	end
	if window.IsOpen() then
		show(reply)
	end
end

redeem.Activated:Connect(send)
box.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		send()
	elseif UIKit.UsingGamepad() and window.IsOpen() and box.Text ~= "" then
		GuiService.SelectedObject = redeem -- (the on-screen keyboard closed: A now redeems)
	end
end)
-- Gamepad: A on the box with a code in it redeems (Roblox would open the keyboard again).
UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.ButtonA and window.IsOpen() and GuiService.SelectedObject == box
		and not string.match(box.Text, "^%s*$") then
		task.defer(function()
			box:ReleaseFocus()
			send()
		end)
	end
end)
-- Typing again goes back to the empty look; the typed code is a little bigger than the placeholder.
box:GetPropertyChangedSignal("Text"):Connect(function()
	box.TextSize = if box.Text == "" then fs(T.Input.Placeholder) else fs(T.Input.Typed)
	if state ~= "Empty" and not busy then
		showEmpty()
	end
end)

UIKit.MenuButton("Codes").Activated:Connect(window.Toggle)

-- The codes kiosk in the plaza opens it too.
ProximityPromptService.PromptTriggered:Connect(function(prompt)
	if prompt.Name == "CodesPrompt" and not window.IsOpen() then
		window.Open()
	end
end)
