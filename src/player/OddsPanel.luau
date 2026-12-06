--[[
OddsPanel: the odds of a paid random item, one tap from its buy button (Roblox's rule for paid random items: the
effect explained in numbers before purchase). Every odds table in the game opens here, so they all look and work alike:
a luck boost's ODDS button (the shop's Luck section, the Luck window's buy items: this layer's rarity, variant and title
odds now and with the item, LuckOdds.Sections) and the Mythic Blocks' INFO (their fixed odds, LuckOdds.FixedSections).

The panel lies over its window's content: a title with the dice picture, a red X, and one scrolling page: a few lines
(what the item does, your luck now and with it), a table per section (name, then a column per luck), and Roblox's
rounding note. A tap beside it, X, or B (UIKit.PushBack) closes it. Gamepad: every table row is selectable, so the D-pad
walks down the page and it scrolls with the selection; selection stays inside the panel while it is open.

  OddsPanel.new(parent) -> panel      parent: a window's content frame (menu units)
    panel.Show(spec, opener?)         spec = { Title, Lines = { string }?, Sections, Note? }; opener: the button that
                                      opened it (selected again when it closes)
    panel.Hide()  panel.IsOpen()  panel.Layout()  (after the window resized)
  OddsPanel.Button(parent, kind?) -> TextButton   the ODDS button: a small dice and "ODDS"
  OddsPanel.Dice(parent, size) -> Frame           the dice picture (drawn from frames: no image to upload)
]]
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local IceLooks = require(ReplicatedStorage.IceLooks)
local LuckOdds = require(ReplicatedStorage.LuckOdds)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)

local Colors = UIKit.Colors
local WHITE = Color3.new(1, 1, 1)
local TEXT_MIN = 18 -- units: 13.5 px on a phone's window scale
local ROW = 22 -- a table row's text
local GOOD = Color3.fromRGB(150, 255, 160)

local OddsPanel = {}

-- The dice: a white rounded square with a dark outline and five pips (the quincunx), tilted.
function OddsPanel.Dice(parent: Instance, size: number): Frame
	local dice = Instance.new("Frame")
	dice.Name = "Dice"
	dice.BackgroundColor3 = WHITE
	dice.Size = UDim2.fromOffset(size, size)
	dice.Rotation = -12
	dice.Parent = parent
	UIKit.Corner(dice, math.floor(size * 0.24))
	UIKit.Stroke(dice, Colors.Outline, math.max(2, math.floor(size / 9)))
	local pip = math.max(3, math.floor(size * 0.2))
	for _, at in { { 0.27, 0.27 }, { 0.73, 0.27 }, { 0.5, 0.5 }, { 0.27, 0.73 }, { 0.73, 0.73 } } do
		local dot = Instance.new("Frame")
		dot.Name = "Pip"
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(at[1], at[2])
		dot.Size = UDim2.fromOffset(pip, pip)
		dot.BackgroundColor3 = Colors.Outline
		dot.BorderSizePixel = 0
		dot.Parent = dice
		UIKit.Corner(dot, math.ceil(pip / 2))
	end
	return dice
end

-- The ODDS button: picture first, the dice on the left and the word beside it (like the INFO button's "i").
function OddsPanel.Button(parent: Instance, kind: string?): TextButton
	local button = UIKit.Button(parent, "OddsButton", "ODDS", kind or "Neutral", 24)
	button.Size = UDim2.fromOffset(116, 48)
	local visual = button.Visual
	local dice = OddsPanel.Dice(visual, 28)
	dice.AnchorPoint = Vector2.new(0, 0.5)
	dice.Position = UDim2.new(0, 9, 0.5, -2)
	local word = visual.Caption
	word.Position, word.Size = UDim2.fromOffset(42, 0), UDim2.new(1, -48, 1, -6)
	return button
end

local function textWidth(text: string, size: number): number
	return TextService:GetTextSize(text, size, UIKit.Theme.Font, Vector2.new(1e6, 1e6)).X
end

-- (measured a little narrower than the box, with a line's slack: the drawn wrap can break a word earlier)
local function textHeight(text: string, size: number, width: number): number
	return TextService:GetTextSize(text, size, UIKit.Theme.Font, Vector2.new(width * 0.93, 1e6)).Y + math.ceil(size * 0.25)
end

-- A value that doesn't fit its column is written short ("1 in 10M": LuckOdds.Compact), then smaller (never under 18).
local function fitValue(label: TextLabel, chance: number, width: number)
	local size = ROW
	if textWidth(label.Text, size) > width then
		label.Text = LuckOdds.Compact(chance)
	end
	while size > TEXT_MIN and textWidth(label.Text, size) > width do
		size -= 1
	end
	label.TextSize = size
	label.Outline.Thickness = math.clamp(size / 9, 2, 4)
end

function OddsPanel.new(parent: GuiObject)
	local self = {}
	local spec, opener, popBack = nil, nil, nil

	local holder = Instance.new("Frame")
	holder.Name = "OddsPanel"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ZIndex = 40
	holder.Visible = false
	holder.Parent = parent
	-- (a tap beside the panel closes it, and nothing behind it can be pressed)
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BackgroundColor3 = Color3.fromRGB(4, 10, 24)
	backdrop.BackgroundTransparency = 0.45
	backdrop.Size = UDim2.new(1, 24, 1, 24)
	backdrop.Position = UDim2.fromOffset(-12, -12)
	backdrop.Selectable = false
	backdrop:SetAttribute("NoHover", true)
	backdrop.Parent = holder
	UIKit.Corner(backdrop, 18)

	local card = ShowcaseKit.Panel(holder, "Card")
	card.SelectionGroup = true
	card.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	card.SelectionBehaviorRight = Enum.SelectionBehavior.Stop

	local dice = OddsPanel.Dice(card, 40)
	dice.Position = UDim2.fromOffset(16, 10)
	local title = UIKit.Label(card, "Title", "", 30)
	title.TextTruncate = Enum.TextTruncate.None
	UIKit.FitOneLine(title, 30, 4)
	local close = UIKit.CloseButton(card)
	close.Name = "CloseOdds"
	close.Size = UDim2.fromOffset(50, 50)
	close.Visual.X.TextSize = 36

	local page = Instance.new("ScrollingFrame")
	page.Name = "Page"
	page.BackgroundColor3 = Color3.fromRGB(10, 24, 48)
	page.BackgroundTransparency = 0.35
	page.BorderSizePixel = 0
	page.ScrollBarThickness = 10
	page.ScrollBarImageColor3 = Colors.Muted
	page.ScrollingDirection = Enum.ScrollingDirection.Y
	page.AutomaticCanvasSize = Enum.AutomaticSize.None
	page.Selectable = false -- (its rows are: the D-pad walks them and the page follows)
	page.Parent = card
	UIKit.Corner(page, 14)

	local function clearPage()
		for _, child in page:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	local function build()
		clearPage()
		if not spec then
			return
		end
		local width = math.max(300, page.Size.X.Offset)
		local inner = width - 34 -- (padding and the scroll bar)
		local x, y = 12, 10
		local firstRow = nil
		for index, line in spec.Lines or {} do
			local height = textHeight(line, 20, inner) + 6
			local label = UIKit.Label(page, `Line{index}`, line, 20, if index == 1 then GOOD else Colors.Text, true)
			label.Position, label.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(inner, height)
			y += height + 2
		end
		if spec.Lines and #spec.Lines > 0 then
			y += 8
		end
		for sectionIndex, section in spec.Sections or {} do
			local columns = section.Columns or {}
			local valueWidth = math.floor(inner * (if #columns > 1 then 0.29 else 0.4))
			local nameWidth = inner - valueWidth * #columns - 8
			local heading = UIKit.Label(page, `Heading{sectionIndex}`, string.upper(section.Heading), 24, Colors.Gold)
			heading.Position, heading.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(nameWidth, 32)
			for column, caption in columns do
				local head = UIKit.Label(page, `Column{sectionIndex}_{column}`, caption, TEXT_MIN, Colors.Muted)
				head.TextXAlignment = Enum.TextXAlignment.Right
				head.Position = UDim2.fromOffset(x + nameWidth + 8 + (column - 1) * valueWidth, y + 6)
				head.Size = UDim2.fromOffset(valueWidth - 6, 26)
			end
			y += 36
			for rowIndex, row in section.Rows do
				local detailHeight = if row.Detail then textHeight(row.Detail, TEXT_MIN, inner - 24) + 4 else 0
				local rowFrame = Instance.new("Frame")
				rowFrame.Name = `{section.Mode}_{row.Id}`
				rowFrame.BackgroundColor3 = WHITE
				rowFrame.BackgroundTransparency = if rowIndex % 2 == 0 then 0.94 else 1
				rowFrame.BorderSizePixel = 0
				rowFrame.Position, rowFrame.Size = UDim2.fromOffset(x - 6, y), UDim2.fromOffset(inner + 6, 34 + detailHeight)
				rowFrame.Parent = page
				UIKit.Corner(rowFrame, 8)
				UIKit.MarkSelectable(rowFrame)
				firstRow = firstRow or rowFrame
				local colour = row.Colour or IceLooks.RarityColors[row.Id] or Colors.Text
				local nameText = string.upper((string.gsub(row.Name, " titles$", "")))
				if row.Each then
					nameText ..= " (each)"
				end
				local name = UIKit.Label(rowFrame, "Name", nameText, ROW, colour)
				name.Position, name.Size = UDim2.fromOffset(6, 2), UDim2.fromOffset(nameWidth, 30)
				name.TextScaled = true
				local limit = Instance.new("UITextSizeConstraint")
				limit.MinTextSize, limit.MaxTextSize = TEXT_MIN, ROW
				limit.Parent = name
				local values = row.Values or {}
				for column = 1, #columns do
					local chance = row.Chances and row.Chances[column] or 0
					local better = column > 1 and chance > (row.Chances[1] or 0) * (1 + 1e-9)
					local value = UIKit.Label(rowFrame, `Value{column}`, values[column] or "", ROW,
						if better then GOOD elseif column == 1 and #columns > 1 then Colors.Muted else Colors.Text)
					value.TextXAlignment = Enum.TextXAlignment.Right
					value.TextTruncate = Enum.TextTruncate.None
					value.Position = UDim2.fromOffset(6 + nameWidth + 8 + (column - 1) * valueWidth, 2)
					value.Size = UDim2.fromOffset(valueWidth - 6, 30)
					fitValue(value, chance, valueWidth - 8)
				end
				if row.Detail then
					local detail = UIKit.Label(rowFrame, "Detail", row.Detail, TEXT_MIN, Colors.Muted, true)
					detail.Position, detail.Size = UDim2.fromOffset(24, 32), UDim2.fromOffset(inner - 24, detailHeight)
				end
				y += 36 + detailHeight
			end
			y += 12
		end
		local noteText = spec.Note or LuckOdds.NOTE
		local noteHeight = textHeight(noteText, TEXT_MIN, inner) + 6
		local note = UIKit.Label(page, "Note", noteText, TEXT_MIN, Colors.Muted, true)
		note.Position, note.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(inner, noteHeight)
		y += noteHeight + 12
		page.CanvasSize = UDim2.fromOffset(0, y)
		return firstRow
	end

	function self.Layout()
		local size = parent.AbsoluteSize
		local scale = 1
		local node = parent
		while node do
			local uiScale = node:FindFirstChildOfClass("UIScale")
			if uiScale then
				scale *= uiScale.Scale
			end
			node = node.Parent
			if node and node:IsA("LayerCollector") then
				break
			end
		end
		local width, height = math.floor(size.X / scale), math.floor(size.Y / scale)
		if width < 50 then
			return
		end
		local short = height < 330
		local inset = if short then 0 else 10
		card.Position, card.Size = UDim2.fromOffset(inset, inset), UDim2.fromOffset(width - inset * 2, height - inset * 2)
		local top = if short then 50 else 60
		dice.Size = UDim2.fromOffset(top - 18, top - 18)
		dice.Position = UDim2.fromOffset(14, 8)
		title.Position, title.Size = UDim2.fromOffset(top + 4, 4), UDim2.fromOffset(width - inset * 2 - top - 80, top - 8)
		close.Position = UDim2.new(1, -32, 0, top / 2)
		page.Position, page.Size = UDim2.fromOffset(10, top), UDim2.fromOffset(width - inset * 2 - 20, height - inset * 2 - top - 10)
	end

	function self.IsOpen(): boolean
		return holder.Visible
	end

	function self.Hide()
		if not holder.Visible then
			return
		end
		holder.Visible = false
		spec = nil
		if popBack then
			popBack()
			popBack = nil
		end
		local back = opener
		opener = nil
		local selected = GuiService.SelectedObject
		if (not selected or selected:IsDescendantOf(holder)) and UIKit.UsingGamepad() then
			local function reselect()
				if back and back.Parent and back.Visible and not holder.Visible then
					GuiService.SelectedObject = back
				end
			end
			reselect()
			task.defer(reselect) -- (B clears the selection after this runs)
		end
	end

	function self.Show(newSpec, openedBy: GuiObject?)
		spec, opener = newSpec, openedBy
		title.Text = string.upper(newSpec.Title or "ODDS")
		holder.Visible = true
		if not popBack then
			popBack = UIKit.PushBack(self.Hide)
		end
		self.Layout()
		local firstRow = build()
		page.CanvasPosition = Vector2.zero
		if UIKit.UsingGamepad() then
			GuiService.SelectedObject = firstRow or close
		end
	end

	close.Activated:Connect(self.Hide)
	backdrop.Activated:Connect(self.Hide)
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if holder.Visible then
			task.defer(function()
				self.Layout()
				build()
			end)
		end
	end)
	return self
end

return OddsPanel
