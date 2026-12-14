--[[
ShowcaseKit: the big, bright "showcase" pieces of the UI (the shop look), built on UIKit and its
tokens (UITheme: Windows.Showcase, Showcase, CardPalettes, ShopIcons, Sheets). Reuse these instead of
building raw Instances. Client only. Sizes in menu units.

  Window(name, title, options)  UIKit.Window in the showcase look: a deep ice-blue see-through panel
                                with a thick dark border, a very large white outlined title on its top
                                edge, a big picture over its top-left corner (options.cornerIcon, an
                                image id; none while the game has no pictures yet) and a big red close
                                button over its top-right corner. Other options as UIKit.Window.
  Panel(parent, name)           a dark rounded panel with the thick dark outline (pop-ups inside windows).
  SectionHeader(parent, text)   "~ Passes ~": big white outlined text, one line, fitted to its width.
  Card(parent, name, palette)   a colour card: a saturated gradient (a UITheme.CardPalettes key), a
                                faint frosty checker, a thick light border inside a dark outline.
                                Cards never clip, so a picture may poke out of them.
  SetCardPalette(card, palette) recolours a card (its state changed).
  CardPicture(card, image)      the card's big item picture (an image id, or nil: an empty picture
                                the caller can fill later); the caller places it.
  CardTitle(card, text, palette) the card's big outlined title (up to two lines, shrinks to fit).
  CardText(card, text)          a short outlined line of detail under the title.
  BuyButton(parent)             the chunky green buy button: the Robux icon and an outlined price.
                                Returns button, set(kind, text, showRobux).
  InfoButton(parent, kind?)     the "i INFO" pill (the odds of a paid random item; Roblox wants the word).
  Sticker(card, text, kind)     a tilted sticker on a card's top-right corner (OWNED, NO ID YET).
  SheetPicture(parent, group, id) a picture from a sheet (UITheme.Sheets.Groups[group]), or nil if no
                                sheet has a cell for it (all of them, until the game's sheets exist).
                                SetSilhouette(picture, on) tints it dark (an undiscovered item).
  HudButton(parent, name, image, text, palette)  the HUD's big square button: a colour card face, an
                                oversized picture poking out of its top and a big outlined label. With
                                no image (nil or ""), the label grows to fill the button instead.
                                button.Visual.Icon / .Label as UIKit.HudButton's.

Picture-first screens (the Rebirth and Welcome Back screens: big icons and numbers, few words):
  Picture(parent, name, key)    a picture from the icon set (UITheme.Icons[key]), fitted, centred (AnchorPoint 0.5);
                                hidden while the key has no id. SetPicture(picture, key) changes it.
  PopIn(object, delay?, from?)  pops an object in: it grows from `from` (0.3) with a little overshoot after `delay`
                                seconds (a UIScale "PopScale"; give the object AnchorPoint 0.5, 0.5).
  RobuxBadge(parent)            a small green price pill with the Robux icon. Returns the pill and set(price).
  Rainbow(button)               turns a UIKit.Button's face into a slowly shimmering rainbow (a premium offer).
  Tick(parent)                  the small green tick in a corner of a picture (UITheme.Icons.Tick).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)

local ShowcaseKit = {}

local WHITE = Color3.new(1, 1, 1)
local Colors = UITheme.Colors
local Look = UITheme.Showcase
local Hud = UITheme.Hud

-- A HUD text size: its design size x the font scale (UI_STYLE.md: Roblox draws Fredoka One about 15% smaller).
local function hudText(size: number): number
	return math.floor(size * Hud.FontScale + 0.5)
end

local function paletteFor(paletteName: string?)
	return UITheme.CardPalettes[paletteName or ""] or UITheme.CardPalettes.Blue
end

-- options.look = "Panel": the redesigned screens' shell (UIKit.Window's panel option: the Codes window's navy panel,
-- lip, corner picture, title and close button; store-assets/visual-review/ui-redesign/UI_STYLE.md), beside the HUD's
-- menu on touch screens, and every kit button inside made chunky (UIKit.ChunkyAll).
function ShowcaseKit.Window(name: string, title: string, options)
	options = table.clone(options or {})
	if options.look == "Panel" then
		options.panel = true
		if options.besideMenu == nil then
			options.besideMenu = "touch"
		end
		if options.cornerIcon == "" then
			options.cornerIcon = nil
		end
		local window = UIKit.Window(name, title, options)
		UIKit.ChunkyAll(window.content)
		return window
	end
	options.theme = options.theme or "Showcase"
	options.titleSize = options.titleSize or Look.TitleSize
	options.titleRise = options.titleRise or Look.TitleRise
	options.titleOutline = options.titleOutline or Look.TitleOutline
	options.closeSize = options.closeSize or Look.CloseSize
	options.cornerIconSize = options.cornerIconSize or Look.CornerIcon
	if options.cornerIcon == "" then
		options.cornerIcon = nil
	end
	return UIKit.Window(name, title, options)
end

function ShowcaseKit.Panel(parent: Instance, name: string): Frame
	local theme = UITheme.Windows.Showcase
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.BackgroundColor3 = WHITE
	panel.BorderSizePixel = 0
	panel.Parent = parent
	UIKit.Corner(panel, UITheme.Sizes.WindowCorner)
	UIKit.Stroke(panel, nil, 5)
	UIKit.Gradient(panel, theme.top, theme.bottom)
	UIKit.Rim(panel, 8, WHITE, 2, 0.75, 12)
	return panel
end

function ShowcaseKit.SectionHeader(parent: Instance, text: string): TextLabel
	local label = UIKit.Label(parent, "Section", `~ {text} ~`, Look.SectionSize)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextTruncate = Enum.TextTruncate.None
	UIKit.FitOneLine(label, Look.SectionSize, 5)
	return label
end

function ShowcaseKit.Card(parent: Instance, name: string, paletteName: string): Frame
	local palette = paletteFor(paletteName)
	local card = Instance.new("Frame")
	card.Name = name
	card.BackgroundColor3 = WHITE
	card.BorderSizePixel = 0
	card.Parent = parent
	UIKit.Corner(card, 14)
	UIKit.Stroke(card, nil, 5) -- the dark outer outline
	UIKit.Gradient(card, palette.top, palette.bottom)
	-- a faint frosty checker over the face
	local frost = UIKit.Checker(card, WHITE, 40, NumberSequence.new(0.86, 0.94))
	frost.Name = "Frost"
	UIKit.Corner(frost, 14)
	-- the thick light border inside the outline
	local border = Instance.new("Frame")
	border.Name = "Border"
	border.BackgroundTransparency = 1
	border.AnchorPoint, border.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	border.Size = UDim2.new(1, -6, 1, -6)
	border.Parent = card
	UIKit.Corner(border, 11)
	UIKit.Stroke(border, palette.rim, 5)
	return card
end

-- The redesigned windows' panel for a card that isn't a window (a server message, the update screen): the navy gradient
-- and checker, corner 26, the 6 px outline inside its edge and the 10 px hard lip under it (UITheme.Panel). Returns the
-- holder (size, place and scale it: the lip is inside it, so a UIScale on it scales both) and the box (put the content
-- in it).
function ShowcaseKit.PanelBox(parent: Instance, name: string): (Frame, Frame)
	local P = UITheme.Panel
	local theme = UITheme.Windows.Panel
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.BorderSizePixel = 0
	lip.BackgroundColor3 = P.Colours.Lip
	lip.Position, lip.Size = UDim2.fromOffset(0, P.Lip), UDim2.new(1, 0, 1, -P.Lip)
	lip.ZIndex = 1
	lip.Parent = holder
	UIKit.Corner(lip, P.Corner)
	local box = Instance.new("Frame")
	box.Name = "Box"
	box.Size = UDim2.new(1, 0, 1, -P.Lip)
	box.BackgroundColor3 = WHITE
	box.BorderSizePixel = 0
	box.ZIndex = 2
	box.Parent = holder
	UIKit.Corner(box, P.Corner)
	local line = UIKit.Stroke(box, P.Colours.Outline, theme.outline or P.Outline)
	pcall(function()
		(line :: any).BorderStrokePosition = (Enum :: any).BorderStrokePosition.Inner
	end)
	UIKit.Gradient(box, theme.top, theme.bottom)
	local checker = UIKit.Checker(box, theme.checker, 30)
	UIKit.Corner(checker, P.Corner)
	return holder, box
end

-- A colour card in the panel look (UI_STYLE "Cards"): corner 18, the panel's Outline, and a hard lip under it: a
-- sibling frame one ZIndex below that follows the card's position, size and visibility (a child would draw over it).
-- For cards placed by hand; a card in a grid layout needs a cell holding both instead.
function ShowcaseKit.ChunkyCard(card: Frame): Frame
	local P = UITheme.Panel
	local corner = P.Tile.Corner
	card.UICorner.CornerRadius = UDim.new(0, corner)
	local frost = card:FindFirstChild("Frost")
	if frost and frost:FindFirstChildOfClass("UICorner") then
		frost:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, corner)
	end
	local border = card:FindFirstChild("Border")
	if border and border:FindFirstChildOfClass("UICorner") then
		border:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, corner - 3)
	end
	card:FindFirstChildOfClass("UIStroke").Color = P.Colours.Outline
	local lip = Instance.new("Frame")
	lip.Name = card.Name .. "Lip"
	lip.BackgroundColor3 = P.Colours.Lip
	lip.BorderSizePixel = 0
	lip.ZIndex = card.ZIndex - 1
	UIKit.Corner(lip, corner)
	local function follow()
		lip.AnchorPoint, lip.Size, lip.Visible = card.AnchorPoint, card.Size, card.Visible
		lip.Position = card.Position + UDim2.fromOffset(0, P.Tile.Lip + 1)
	end
	for _, property in { "Position", "Size", "Visible", "AnchorPoint" } do
		card:GetPropertyChangedSignal(property):Connect(follow)
	end
	-- a pop-in (ShowcaseKit.PopIn's UIScale on the card) grows the lip with it
	local function mirrorScale(child: Instance)
		if child:IsA("UIScale") then
			local own = lip:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
			own.Scale = child.Scale
			own.Parent = lip
			child:GetPropertyChangedSignal("Scale"):Connect(function()
				own.Scale = child.Scale
			end)
		end
	end
	card.ChildAdded:Connect(mirrorScale)
	for _, child in card:GetChildren() do
		mirrorScale(child)
	end
	card.Destroying:Connect(function()
		lip:Destroy()
	end)
	follow()
	lip.Parent = card.Parent
	return lip
end

-- A colour card in the panel look for a grid or list layout: a see-through cell (the layout's item: give it the
-- LayoutOrder and Visible) holding the card (ShowcaseKit.ChunkyCard: corner 18, the Outline) and its hard lip under it,
-- the card the cell's height less the lip. Returns cell, card.
function ShowcaseKit.CardCell(parent: Instance, name: string, paletteName: string): (Frame, Frame)
	local cell = Instance.new("Frame")
	cell.Name = name
	cell.BackgroundTransparency = 1
	cell.Parent = parent
	local card = ShowcaseKit.Card(cell, "Card", paletteName)
	card.Size = UDim2.new(1, 0, 1, -(UITheme.Panel.Tile.Lip + 1))
	ShowcaseKit.ChunkyCard(card)
	return cell, card
end

-- A scroll list (UIKit.Scroll) in the panel look: straight on the panel, no dark well or outline (the cards' hard lips
-- read on the panel, not on a darker well), its scroll bar the input's blue (the Shop's page does the same).
function ShowcaseKit.OpenList(scroll: ScrollingFrame)
	scroll.BackgroundTransparency = 1
	scroll.ScrollBarImageColor3 = UITheme.Panel.Colours.InputOutline
	local line = scroll:FindFirstChildOfClass("UIStroke")
	if line then
		line.Enabled = false
	end
end

-- A progress bar (UIKit.ProgressBar) in the panel look: the input's dark fill and blue outline, fully rounded, its fill
-- in a chunky kind's colours (UITheme.Chunky.Kinds: Neutral blue while it climbs, Go green when done...). Returns
-- setKind(kind).
function ShowcaseKit.InputBar(bar: Frame, kind: string?): (string) -> ()
	local P = UITheme.Panel
	bar.BackgroundColor3 = P.Colours.Input
	bar.UICorner.CornerRadius = UDim.new(0.5, 0)
	local line = bar:FindFirstChildOfClass("UIStroke")
	if line then
		line.Color, line.Thickness = P.Colours.InputOutline, 3
	end
	local fill = bar:FindFirstChild("Fill") :: Frame
	fill.UICorner.CornerRadius = UDim.new(0.5, 0)
	local label = bar:FindFirstChild("Label") :: TextLabel
	label.Outline.Color = P.Colours.Outline
	local function setKind(name: string)
		local colours = UITheme.Chunky.Kinds[name] or UITheme.Chunky.Kinds.Neutral
		fill.UIGradient.Color = ColorSequence.new(colours[1], colours[2])
		fill.Bevel.BackgroundColor3 = colours[3]
	end
	setKind(kind or "Neutral")
	return setKind
end

-- Recolours a card (an item unlocked, owned...).
function ShowcaseKit.SetCardPalette(card: Frame, paletteName: string)
	local palette = paletteFor(paletteName)
	local gradient = card:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient.Color = ColorSequence.new(palette.top, palette.bottom)
	end
	local border = card:FindFirstChild("Border")
	local stroke = border and border:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = palette.rim
	end
end

function ShowcaseKit.CardPicture(card: Frame, image: string?): ImageLabel
	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.BackgroundTransparency = 1
	picture.Image = image or ""
	picture.ScaleType = Enum.ScaleType.Fit
	picture.ZIndex = 4
	picture.Parent = card
	return picture
end

function ShowcaseKit.CardTitle(card: Frame, text: string, paletteName: string): TextLabel
	local palette = paletteFor(paletteName)
	local title = UIKit.Label(card, "CardTitle", text, Look.CardTitle, WHITE, true)
	title.TextScaled = true
	title.TextYAlignment = Enum.TextYAlignment.Center
	title.ZIndex = 5
	title.Outline.Thickness = 5
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize, limit.MaxTextSize = 14, Look.CardTitle
	limit.Parent = title
	UIKit.Gradient(title, WHITE, palette.name)
	return title
end

function ShowcaseKit.CardText(card: Frame, text: string): TextLabel
	local label = UIKit.Label(card, "CardText", text, 18, WHITE, true)
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.ZIndex = 5
	label.Outline.Thickness = 3
	return label
end

function ShowcaseKit.BuyButton(parent: Instance): (TextButton, (string, string, boolean?) -> ())
	local button = UIKit.Button(parent, "BuyButton", "", "Go", 32)
	local visual = button.Visual
	local row = Instance.new("Frame")
	row.Name = "Price"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, -12, 1, -6)
	row.Position = UDim2.fromOffset(6, 0)
	row.Parent = visual
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rowLayout.Padding = UDim.new(0, 8)
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Parent = row
	-- the Robux icon: white over a slightly bigger dark copy (its outline)
	local iconHolder = Instance.new("Frame")
	iconHolder.Name = "RobuxIcon"
	iconHolder.BackgroundTransparency = 1
	iconHolder.Size = UDim2.fromOffset(34, 34)
	iconHolder.Parent = row
	local shadow = Instance.new("ImageLabel")
	shadow.Name = "Outline"
	shadow.BackgroundTransparency = 1
	shadow.Image = UITheme.Assets.Robux
	shadow.ImageColor3 = Colors.CaptionOutline
	shadow.ScaleType = Enum.ScaleType.Fit
	shadow.AnchorPoint, shadow.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	shadow.Size = UDim2.new(1, 6, 1, 6)
	shadow.Parent = iconHolder
	local icon = Instance.new("ImageLabel")
	icon.Name = "Robux"
	icon.BackgroundTransparency = 1
	icon.Image = UITheme.Assets.Robux
	icon.ImageColor3 = WHITE
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Size = UDim2.fromScale(1, 1)
	icon.Parent = iconHolder
	local price = UIKit.Label(row, "Amount", "", 32)
	price.AutomaticSize = Enum.AutomaticSize.X
	price.Size = UDim2.fromOffset(0, 40)
	price.LayoutOrder = 2
	price.TextTruncate = Enum.TextTruncate.None
	price.Outline.Color = Colors.CaptionOutline
	price.Outline.Thickness = 4
	-- set(kind, text, showRobux)
	return button, function(kind: string, text: string, showRobux: boolean?)
		UIKit.SetButton(button, "", kind)
		iconHolder.Visible = showRobux == true
		price.Text = text
		price.TextSize = if #text > 7 then 24 else 32 -- (CAN'T GIFT, GIFT 2399)
	end
end

function ShowcaseKit.InfoButton(parent: Instance, kind: string?): TextButton
	local button = UIKit.Button(parent, "InfoButton", "INFO", kind or "Neutral", 24)
	button.Size = UDim2.fromOffset(108, 46)
	local visual = button.Visual
	local circle = Instance.new("Frame")
	circle.Name = "Circle"
	circle.AnchorPoint = Vector2.new(0, 0.5)
	circle.Position = UDim2.new(0, 9, 0.5, -2)
	circle.Size = UDim2.fromOffset(28, 28)
	circle.BackgroundColor3 = WHITE
	circle.Parent = visual
	UIKit.Corner(circle, 14)
	UIKit.Stroke(circle, nil, 3)
	local i = Instance.new("TextLabel")
	i.Name = "I"
	i.BackgroundTransparency = 1
	i.Size = UDim2.fromScale(1, 1)
	i.Text = "i"
	i.Font = UIKit.Font
	i.TextSize = 24
	i.TextColor3 = Colors.Outline
	i.Parent = circle
	local word = visual.Caption
	word.Position, word.Size = UDim2.fromOffset(40, 0), UDim2.new(1, -46, 1, -6)
	return button
end

function ShowcaseKit.Sticker(card: Frame, text: string, kind: string): Frame
	local colors = UITheme.Buttons[kind] or UITheme.Buttons.Done
	local tag = Instance.new("Frame")
	tag.Name = "Sticker"
	tag.AnchorPoint = Vector2.new(1, 0)
	tag.Position = UDim2.new(1, 8, 0, -10)
	tag.Size = UDim2.fromOffset(124, 32)
	tag.Rotation = 8
	tag.BackgroundColor3 = WHITE
	tag.ZIndex = 8
	tag.Parent = card
	UIKit.Corner(tag, 8)
	UIKit.Stroke(tag, nil, 3)
	UIKit.Gradient(tag, colors[1], colors[2])
	local label = UIKit.Label(tag, "Text", text, 19)
	label.Size, label.ZIndex, label.TextXAlignment = UDim2.fromScale(1, 1), 9, Enum.TextXAlignment.Center
	return tag
end

-- Pictures from the sheets -----------------------------------------------------------------------

local sheetCells = {} -- [group] = { [id] = { image, offset } }
for group, sheets in UITheme.Sheets.Groups do
	local cells = {}
	local size, perRow = UITheme.Sheets.Cell, UITheme.Sheets.PerRow
	for _, sheet in sheets do
		for index, id in sheet.Cells do
			local row, column = (index - 1) // perRow, (index - 1) % perRow
			cells[id] = { image = sheet.Image, offset = Vector2.new(column * size, row * size) }
		end
	end
	sheetCells[group] = cells
end

function ShowcaseKit.SheetPicture(parent: Instance, group: string, id: string): ImageLabel?
	local cell = sheetCells[group] and sheetCells[group][id]
	if not cell then
		return nil
	end
	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.BackgroundTransparency = 1
	picture.Image = cell.image
	picture.ImageRectOffset = cell.offset
	picture.ImageRectSize = Vector2.new(UITheme.Sheets.Cell, UITheme.Sheets.Cell)
	picture.ScaleType = Enum.ScaleType.Fit
	picture.ZIndex = 4
	picture.Parent = parent
	return picture
end

-- An undiscovered item: the same picture, dark and a little see-through.
function ShowcaseKit.SetSilhouette(picture: ImageLabel, on: boolean, tint: Color3?)
	picture.ImageColor3 = if on then Colors.Silhouette else (tint or WHITE)
	picture.ImageTransparency = if on then 0.15 else 0
end

-- Picture-first screens ----------------------------------------------------------------------------

function ShowcaseKit.SetPicture(picture: ImageLabel, key: string?)
	local image = if key then UIKit.IconImage(key) else nil
	picture.Image = image or ""
	picture.Visible = image ~= nil
end

function ShowcaseKit.Picture(parent: Instance, name: string, key: string?): ImageLabel
	local picture = Instance.new("ImageLabel")
	picture.Name = name
	picture.BackgroundTransparency = 1
	picture.ScaleType = Enum.ScaleType.Fit
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Parent = parent
	ShowcaseKit.SetPicture(picture, key)
	return picture
end

function ShowcaseKit.PopIn(object: GuiObject, delay: number?, from: number?)
	local scale = object:FindFirstChild("PopScale") :: UIScale?
	if not scale then
		scale = Instance.new("UIScale")
		scale.Name = "PopScale"
		scale.Parent = object
	end
	local pop = scale :: UIScale
	pop.Scale = from or 0.3
	task.delay(delay or 0, function()
		TweenService:Create(pop, TweenInfo.new(0.34, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end)
end

function ShowcaseKit.RobuxBadge(parent: Instance): (Frame, (number) -> ())
	local pill = Instance.new("Frame")
	pill.Name = "RobuxBadge"
	pill.BackgroundColor3 = WHITE
	pill.Size = UDim2.fromOffset(92, 40)
	pill.Parent = parent
	UIKit.Corner(pill, 20)
	UIKit.Stroke(pill, nil, 4)
	UIKit.Gradient(pill, UITheme.Buttons.Buy[1], UITheme.Buttons.Buy[2])
	local icon = Instance.new("ImageLabel")
	icon.Name = "Robux"
	icon.BackgroundTransparency = 1
	icon.Image = UITheme.Assets.Robux
	icon.ScaleType = Enum.ScaleType.Fit
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position, icon.Size = UDim2.new(0, 7, 0.5, 0), UDim2.fromOffset(26, 26)
	icon.Parent = pill
	local price = UIKit.Label(pill, "Price", "", 26)
	price.AnchorPoint = Vector2.new(0, 0.5)
	price.Position, price.Size = UDim2.new(0, 36, 0.5, -1), UDim2.new(1, -40, 1, 0)
	price.TextXAlignment = Enum.TextXAlignment.Center
	price.TextTruncate = Enum.TextTruncate.None
	price.Outline.Color = Colors.CaptionOutline
	price.Outline.Thickness = 3
	return pill, function(robux: number)
		price.Text = tostring(robux)
	end
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 110)),
	ColorSequenceKeypoint.new(0.18, Color3.fromRGB(255, 160, 50)),
	ColorSequenceKeypoint.new(0.36, Color3.fromRGB(255, 225, 60)),
	ColorSequenceKeypoint.new(0.54, Color3.fromRGB(90, 225, 110)),
	ColorSequenceKeypoint.new(0.72, Color3.fromRGB(60, 190, 255)),
	ColorSequenceKeypoint.new(0.88, Color3.fromRGB(120, 110, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(215, 90, 255)),
})

function ShowcaseKit.Rainbow(button: TextButton)
	local face = button.Visual:FindFirstChild("Face") :: UIGradient
	face.Rotation = 0
	face.Color = RAINBOW
	face.Offset = Vector2.new(-0.15, 0)
	TweenService:Create(face, TweenInfo.new(2.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Offset = Vector2.new(0.15, 0) }):Play()
end

function ShowcaseKit.Tick(parent: Instance): ImageLabel
	local tick = ShowcaseKit.Picture(parent, "Tick", "Tick")
	tick.AnchorPoint = Vector2.new(1, 1)
	tick.Position, tick.Size = UDim2.new(1, 6, 1, 4), UDim2.fromScale(0.55, 0.55)
	tick.ZIndex = 8
	return tick
end

-- A pet's breaking bonus (docs/GAME_DESIGN.md, "Pets": pets make every hit stronger): the pick icon and "+X% breaking",
-- centred in a row `height` tall. fit = true: the words shrink to fit the row's width (a small card). Returns the row and
-- set(bonus) (a share: 0.2 = +20%).
-- (short: just "+X%" beside the pick, for a narrow card on a phone; the pick says "breaking")
function ShowcaseKit.BreakingBonus(parent: Instance, name: string, height: number, color: Color3?, fit: boolean?, short: boolean?): (Frame, (number) -> ())
	local row = Instance.new("Frame")
	row.Name = name
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, height)
	row.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 3)
	layout.Parent = row
	local icon = ShowcaseKit.Picture(row, "Pick", "Breaking")
	icon.AnchorPoint = Vector2.zero
	icon.Size = UDim2.fromOffset(math.floor(height * 1.25), math.floor(height * 1.25))
	icon.LayoutOrder = 1
	local label = UIKit.Label(row, "Text", "", math.floor(height * 0.85), color)
	label.TextTruncate = Enum.TextTruncate.None
	label.LayoutOrder = 2
	if fit then
		label.Size = UDim2.new(1, -(math.floor(height * 1.25) + 3), 0, height)
		label.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = math.floor(height * 0.85)
		limit.Parent = label
	else
		label.AutomaticSize = Enum.AutomaticSize.X
		label.Size = UDim2.fromOffset(0, height)
	end
	return row, function(bonus: number)
		label.Text = `+{math.floor(bonus * 100 + 0.5)}%` .. (if short then "" else " breaking")
	end
end

-- A small chip on the HUD (the Ice Comet's time left, a boost running): a dark rounded pill with a picture and a short
-- line, sized to its text. Returns the chip and set(text). (It's a TextButton, so a tap on it can do something.)
-- A status chip (the HUD's row under the block bar): a dark pill with a coloured outline, an icon and a short line.
function ShowcaseKit.Chip(parent: Instance, name: string, iconKey: string?, text: string, color: Color3?): (TextButton, (string) -> ())
	local C = Hud.Chip
	local chip = Instance.new("TextButton")
	chip.Name = name
	chip.Text = ""
	chip.AutoButtonColor = false
	chip.BackgroundColor3 = C.Fill
	chip.BackgroundTransparency = C.FillTransparency
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.Size = UDim2.fromOffset(0, C.Height)
	chip.Parent = parent
	UIKit.Corner(chip, C.Height / 2)
	UIKit.Stroke(chip, color or Hud.Outline, C.Outline)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 5), UDim.new(0, 18)
	padding.Parent = chip
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = chip
	if iconKey then
		local icon = ShowcaseKit.Picture(chip, "Icon", iconKey)
		icon.AnchorPoint = Vector2.zero
		icon.Size = UDim2.fromOffset(C.Icon, C.Icon)
		icon.LayoutOrder = 1
	end
	local label = UIKit.Label(chip, "Text", text, hudText(C.Text), color)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, C.Height - 8)
	label.TextTruncate = Enum.TextTruncate.None
	label.Outline.Color, label.Outline.Thickness = Hud.Outline, C.Outline
	label.LayoutOrder = 2
	return chip, function(value: string)
		label.Text = value
	end
end

-- The HUD's buttons (store-assets/visual-review/ui-redesign/hud/SPEC.md) ----------------------------------------

-- A hard lip under a button's face: a dark copy of its shape, `drop` px lower, behind the Visual (so a press, which
-- scales only the Visual, never moves it).
local function lipUnder(button: GuiObject, visual: GuiObject, colour: Color3, drop: number, radius: UDim): Frame
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.BorderSizePixel = 0
	lip.BackgroundColor3 = colour
	lip.Position, lip.Size = UDim2.fromOffset(0, drop), UDim2.fromScale(1, 1)
	lip.ZIndex = visual.ZIndex - 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = lip
	lip.Parent = button
	return lip
end

-- The largest TextSize, from `size` down to `floor`, at which `text` fits `width` (design px: measured without the
-- UIScale, so it holds at every scale).
local function fitText(text: string, size: number, width: number, floor: number): number
	local at = size
	while at > floor and TextService:GetTextSize(text, at, UITheme.Font, Vector2.new(4096, 1024)).X > width do
		at -= 1
	end
	return at
end
ShowcaseKit.FitText = fitText
ShowcaseKit.HudText = hudText

-- The HUD's big square menu tile (UITheme.Hud.Tile, always built at Tile.Size: the caller scales it): a bright card
-- palette with a faint frosty checker, a thick dark outline, a hard lip in a dark shade of its colour, a big icon
-- filling most of it and its Title Case label on the bottom edge (a long word shrunk to fit). With no image (nil or ""),
-- the label grows to fill the tile instead. button.Visual.Icon / .Label.
function ShowcaseKit.HudButton(parent: Instance, name: string, image: string?, text: string, paletteName: string): TextButton
	local palette = paletteFor(paletteName)
	local T = Hud.Tile
	local hasImage = type(image) == "string" and image ~= ""
	local button = UIKit.Button(parent, name, "", "Go")
	button.Size = UDim2.fromOffset(T.Size, T.Size)
	local visual = button.Visual
	visual.ZIndex = 2
	visual.Face.Color = ColorSequence.new(palette.top, palette.bottom)
	visual.UICorner.CornerRadius = UDim.new(0, T.Corner)
	visual.UIStroke.Thickness, visual.UIStroke.Color = T.Outline, Hud.Outline
	local studs = visual.Studs
	studs.ImageColor3 = WHITE
	studs.TileSize = UDim2.fromOffset(T.Checker, T.Checker)
	studs.UIGradient.Transparency = NumberSequence.new(T.CheckerFade[1], T.CheckerFade[2])
	studs.UICorner.CornerRadius = UDim.new(0, T.Corner)
	visual.Edge:Destroy() -- (the lip below gives the depth)
	local rim = visual.Rim
	rim.Size = UDim2.new(1, -8, 1, -8)
	rim.UICorner.CornerRadius = UDim.new(0, T.Corner - 4)
	rim.UIStroke.Color, rim.UIStroke.Thickness, rim.UIStroke.Transparency = palette.rim, 3, 0.25
	lipUnder(button, visual, palette.bottom:Lerp(Color3.new(0, 0, 0), 1 - T.LipShade), T.Lip, UDim.new(0, T.Corner))
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Image = if hasImage then image :: string else ""
	icon.Visible = hasImage
	icon.ScaleType = Enum.ScaleType.Fit
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, T.IconCentre)
	icon.Size = UDim2.fromOffset(T.Icon, T.Icon)
	icon.ZIndex = visual.ZIndex + 3
	icon.Parent = visual
	local size = hudText(if hasImage then T.Label else T.Label * 1.3)
	local label = UIKit.Label(visual, "Label", text, size)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextTruncate = Enum.TextTruncate.None
	if hasImage then
		label.AnchorPoint, label.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -T.LabelBottom)
		label.Size = UDim2.fromOffset(T.LabelBox.X, T.LabelBox.Y)
	else
		label.AnchorPoint, label.Position, label.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.new(1, -8, 0, T.LabelBox.Y * 1.3)
	end
	label.TextSize = fitText(text, size, T.LabelBox.X - T.LabelOutline * 2, 26)
	label.Outline.Thickness, label.Outline.Color = T.LabelOutline, Hud.Outline
	label.ZIndex = visual.ZIndex + 4
	return button
end

-- The alert over a HUD button's top-right corner: a rounded square with a white "!" (UITheme.Hud.Alert), hidden until
-- shown. colour: "Red" (ready, go; the default), "Amber" (a warning) or "Gold" (a Golden combine ready).
function ShowcaseKit.Alert(button: GuiObject, name: string?, colour: string?): Frame
	local A = Hud.Alert
	local alert = Instance.new("Frame")
	alert.Name = name or "Alert"
	alert.AnchorPoint = Vector2.new(0.5, 0.5)
	alert.BackgroundColor3 = WHITE
	alert.Size = UDim2.fromOffset(A.Size, A.Size)
	alert.Position = UDim2.new(1, -A.Inset, 0, A.Inset)
	alert.ZIndex = 20
	alert.Visible = false
	alert.Parent = button
	UIKit.Corner(alert, A.Corner)
	UIKit.Stroke(alert, Hud.Outline, A.Outline)
	UIKit.Gradient(alert, WHITE, WHITE).Name = "Face"
	local mark = UIKit.Label(alert, "Mark", "!", hudText(A.Bang))
	mark.Size = UDim2.fromScale(1, 1)
	mark.Position = UDim2.fromOffset(0, -1)
	mark.TextXAlignment = Enum.TextXAlignment.Center
	mark.TextTruncate = Enum.TextTruncate.None
	mark.Outline.Thickness, mark.Outline.Color = A.BangOutline, Hud.Outline
	mark.ZIndex = 21
	ShowcaseKit.SetAlert(alert, colour or "Red")
	return alert
end

function ShowcaseKit.SetAlert(alert: Frame, colour: string)
	local colours = Hud.Alert.Colours[colour] or Hud.Alert.Colours.Red
	local face = alert:FindFirstChild("Face") :: UIGradient?
	if face then
		face.Color = ColorSequence.new(colours[1], colours[2])
	end
end

-- The alert's gentle bob while it shows (call every frame; phase sets several apart).
function ShowcaseKit.BobAlert(alert: Frame, phase: number?)
	local A = Hud.Alert
	local t = os.clock() * A.Speed + (phase or 0)
	alert.Position = UDim2.new(1, -A.Inset, 0, A.Inset - math.abs(math.sin(t)) * A.Bob)
	alert.Rotation = math.sin(t) * A.Tilt
end

-- A HUD button's progress ("50%") along its top edge, just inside it (the grid's gap is too tight for it to hang over:
-- it would cover the label of the tile above); nil or "" hides it.
function ShowcaseKit.SetHudProgress(button: GuiObject, text: string?)
	local P = Hud.Progress
	local label = button:FindFirstChild("Progress") :: TextLabel?
	if not label then
		local made = UIKit.Label(button, "Progress", "", hudText(P.Size))
		made.AnchorPoint = Vector2.new(0.5, 0)
		made.Position = UDim2.new(0.5, 0, 0, P.Top)
		made.Size = UDim2.new(1, 8, 0, P.Height)
		made.TextXAlignment = Enum.TextXAlignment.Center
		made.TextTruncate = Enum.TextTruncate.None
		made.Outline.Thickness, made.Outline.Color = P.Outline, Hud.Outline
		made.ZIndex = 19
		label = made
	end
	local shown = label :: TextLabel
	shown.Text = text or ""
	shown.Visible = text ~= nil and text ~= ""
end

-- A small round dark corner button with an icon (UITheme.Hud.Round: settings, the luck readout), built at Round.Size.
-- button.Visual.Icon.
function ShowcaseKit.RoundButton(parent: Instance, name: string, iconKey: string, iconSize: number?): TextButton
	local R = Hud.Round
	local button = UIKit.Button(parent, name, "", "Neutral")
	button.Size = UDim2.fromOffset(R.Size, R.Size)
	local visual = button.Visual
	visual.ZIndex = 2
	visual.Face.Color = ColorSequence.new(R.Fill[1], R.Fill[2])
	visual.UICorner.CornerRadius = UDim.new(0.5, 0)
	visual.UIStroke.Thickness, visual.UIStroke.Color = R.Outline, Hud.Outline
	visual.Studs:Destroy()
	visual.Edge:Destroy()
	local rim = visual.Rim
	rim.Size = UDim2.new(1, -8, 1, -8)
	rim.UICorner.CornerRadius = UDim.new(0.5, 0)
	rim.UIStroke.Color, rim.UIStroke.Thickness, rim.UIStroke.Transparency = Color3.fromRGB(120, 160, 215), 2, 0.45
	lipUnder(button, visual, Hud.Lip, R.Lip, UDim.new(0.5, 0))
	local icon = ShowcaseKit.Picture(visual, "Icon", iconKey)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromOffset(iconSize or R.Icon, iconSize or R.Icon)
	icon.ZIndex = visual.ZIndex + 3
	return button
end

-- The redesigned windows' pieces (UI_STYLE.md, UITheme.Panel) ---------------------------------------------------

-- A tile (a reward, an item): a holder (transparent, the size you give it) with the hard lip under it and the face:
-- the tile gradient, a gold outline (or `outline`), radius 18. Returns holder, face (put the icon and amount on face).
function ShowcaseKit.Tile(parent: Instance, name: string, outline: Color3?): (Frame, Frame)
	local P = UITheme.Panel
	local holder = Instance.new("Frame")
	holder.Name = name
	holder.BackgroundTransparency = 1
	holder.Parent = parent
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.BorderSizePixel = 0
	lip.BackgroundColor3 = P.Colours.Lip
	lip.Position, lip.Size = UDim2.fromOffset(0, P.Tile.Lip), UDim2.fromScale(1, 1)
	lip.ZIndex = 1
	UIKit.Corner(lip, P.Tile.Corner)
	lip.Parent = holder
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BackgroundColor3 = WHITE
	face.Size = UDim2.fromScale(1, 1)
	face.ZIndex = 2
	face.Parent = holder
	UIKit.Corner(face, P.Tile.Corner)
	UIKit.Stroke(face, outline or P.Colours.Tile.Outline, P.Tile.Outline)
	UIKit.Gradient(face, P.Colours.Tile.Top, P.Colours.Tile.Bottom)
	return holder, face
end

-- A result pill (UI_STYLE "Pills"): fully rounded, the kind's fill and outline (UITheme.Panel.Pills: Green, Red,
-- Amber, Blue), a round dot with "!" in the outline colour (Red and Amber), then the message. Sized to its text;
-- hidden while the text is empty. Returns the pill and set(text, kind?). textSize: design size (x FontScale).
-- picture: a UITheme.Icons key shown in place of the dot, whatever the kind (a status pill: the Advent present).
function ShowcaseKit.Pill(parent: Instance, name: string, textSize: number?, picture: string?): (Frame, (string?, string?) -> ())
	local P = UITheme.Panel
	local size = math.floor((textSize or 26) * P.FontScale + 0.5)
	local height = size + 28
	local pill = Instance.new("Frame")
	pill.Name = name
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Size = UDim2.fromOffset(0, height)
	pill.Visible = false
	pill.Parent = parent
	UIKit.Corner(pill, height / 2)
	local line = UIKit.Stroke(pill, P.Pills.Red.Outline, 3)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 10), UDim.new(0, 24)
	padding.Parent = pill
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 10)
	layout.Parent = pill
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.Size = UDim2.fromOffset(height - 16, height - 16)
	dot.LayoutOrder = 1
	dot.Parent = pill
	UIKit.Corner(dot, (height - 16) / 2)
	local icon = nil
	if picture then
		icon = ShowcaseKit.Picture(pill, "Picture", picture)
		icon.AnchorPoint = Vector2.zero
		icon.Size = UDim2.fromOffset(height - 6, height - 6)
		icon.LayoutOrder = 1
	end
	local bang = UIKit.Label(dot, "Bang", "!", size)
	bang.Size = UDim2.fromScale(1, 1)
	bang.TextXAlignment = Enum.TextXAlignment.Center
	bang.Outline.Color, bang.Outline.Thickness = P.Colours.Outline, 3
	local label = UIKit.Label(pill, "Text", "", size)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, height - 6)
	label.TextTruncate = Enum.TextTruncate.None
	label.Outline.Color, label.Outline.Thickness = P.Colours.Outline, 3
	label.LayoutOrder = 2
	return pill, function(text: string?, kind: string?)
		local look = P.Pills[kind or "Red"] or P.Pills.Red
		pill.BackgroundColor3, line.Color = look.Fill, look.Outline
		dot.BackgroundColor3 = look.Outline
		dot.Visible = icon == nil and kind ~= "Green" and kind ~= "Blue"
		label.TextColor3 = look.Text
		label.Text = text or ""
		pill.Visible = text ~= nil and text ~= ""
	end
end

-- A pill's height changed after it was made (a phone's column takes the summary pills smaller): its corner, picture and
-- text follow.
function ShowcaseKit.FitPill(pill: Frame, height: number)
	pill.Size = UDim2.fromOffset(0, height)
	local corner = pill:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = UDim.new(0, height / 2)
	end
	local picture = pill:FindFirstChild("Picture") :: ImageLabel?
	if picture then
		picture.Size = UDim2.fromOffset(height - 6, height - 6)
	end
	local text = pill:FindFirstChild("Text") :: TextLabel?
	if text then
		text.Size = UDim2.fromOffset(0, height - 6)
	end
end

-- A small green square button with a big white "+" (UITheme.Hud.Friends.Plus: the friend boost's invite), built at
-- Plus px: the Green palette, a dark outline and a hard lip, like the menu tiles.
function ShowcaseKit.PlusButton(parent: Instance, name: string): TextButton
	local F = Hud.Friends
	local T = Hud.Tile
	local palette = paletteFor("Green")
	local button = UIKit.Button(parent, name, "", "Go")
	button.Size = UDim2.fromOffset(F.Plus, F.Plus)
	local visual = button.Visual
	visual.ZIndex = 2
	visual.Face.Color = ColorSequence.new(palette.top, palette.bottom)
	visual.UICorner.CornerRadius = UDim.new(0, 14)
	visual.UIStroke.Thickness, visual.UIStroke.Color = T.Outline, Hud.Outline
	visual.Studs:Destroy()
	visual.Edge:Destroy()
	local rim = visual.Rim
	rim.Size = UDim2.new(1, -8, 1, -8)
	rim.UICorner.CornerRadius = UDim.new(0, 10)
	rim.UIStroke.Color, rim.UIStroke.Thickness, rim.UIStroke.Transparency = palette.rim, 2, 0.25
	lipUnder(button, visual, palette.bottom:Lerp(Color3.new(0, 0, 0), 1 - T.LipShade), 5, UDim.new(0, 14))
	local mark = UIKit.Label(visual, "Mark", "+", hudText(F.PlusText))
	mark.Size = UDim2.fromScale(1, 1)
	mark.Position = UDim2.fromOffset(0, -2)
	mark.TextXAlignment = Enum.TextXAlignment.Center
	mark.TextTruncate = Enum.TextTruncate.None
	mark.Outline.Thickness, mark.Outline.Color = 5, Hud.Outline
	mark.ZIndex = visual.ZIndex + 4
	return button
end

-- An offer's price hanging under its bottom edge (UITheme.Hud.Offer): "ONLY", the Robux icon in a dark round badge and the
-- price, in green with a heavy outline. Returns the row (AnchorPoint 0.5, 0.5: put its centre on the edge) and
-- set(price): the player's own price from PriceCache.Watch (nil while it loads: "...").
function ShowcaseKit.OfferPrice(parent: Instance): (Frame, (number?) -> ())
	local O = Hud.Offer
	local row = Instance.new("Frame")
	row.Name = "Price"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.AutomaticSize = Enum.AutomaticSize.X
	row.Size = UDim2.fromOffset(0, 44)
	row.ZIndex = 12
	row.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 5)
	layout.Parent = row
	local function word(name: string, text: string, order: number): TextLabel
		local label = UIKit.Label(row, name, text, hudText(O.Price), O.PriceColour)
		label.AutomaticSize = Enum.AutomaticSize.X
		label.Size = UDim2.fromOffset(0, 40)
		label.TextTruncate = Enum.TextTruncate.None
		label.Outline.Thickness, label.Outline.Color = O.PriceOutline, Hud.Outline
		label.LayoutOrder = order
		label.ZIndex = 13
		return label
	end
	word("Only", "ONLY", 1)
	local badge = Instance.new("Frame")
	badge.Name = "Robux"
	badge.BackgroundColor3 = Hud.Outline
	badge.Size = UDim2.fromOffset(O.RobuxIcon + 8, O.RobuxIcon + 8)
	badge.LayoutOrder = 2
	badge.ZIndex = 13
	badge.Parent = row
	UIKit.Corner(badge, (O.RobuxIcon + 8) / 2)
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Image = UITheme.Assets.Robux
	icon.ImageColor3 = O.PriceColour
	icon.ScaleType = Enum.ScaleType.Fit
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromOffset(O.RobuxIcon - 4, O.RobuxIcon - 4)
	icon.ZIndex = 14
	icon.Parent = badge
	local price = word("Amount", "", 3)
	return row, function(robux: number?)
		price.Text = if type(robux) == "number" then tostring(robux) else "..."
	end
end

return ShowcaseKit
