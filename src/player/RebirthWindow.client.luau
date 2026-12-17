-- The Rebirth screen (docs/GAME_DESIGN.md, "Rebirth" and "Screens"; its design
-- store-assets/visual-review/ui-redesign/rebirth/SPEC.md, in the panel shell): pictures more than words. The rebirth
-- picture over the corner; Before -> After gold cards for the crystal bonus from Frost Cores, with the Frost Cores this
-- rebirth gives shown big on the arrow; a navy tile with Before -> After for the rank (badge and name), with the next
-- unlock as an icon and "at Rebirth N" (a rank's free Mythic Block: its picture and "+ Mythic Block" when the next
-- rebirth gives it); a red "Resets" strip and a green "Kept" strip of pictures (ticks on the kept ones); the block level
-- against the rebirth level as a bar; a big green "Rebirth!" button, greyed until the bar is full (pressed twice: Sure?).
-- Every number comes from the player's server-published data (ClientState) and RebirthConfig; the server does the
-- rebirth (RebirthRequest).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local NumberFormat = require(ReplicatedStorage.NumberFormat)
local RebirthConfig = require(ReplicatedStorage.RebirthConfig)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)
local Banners = require(script.Parent.Banners)
local ClientState = require(script.Parent.ClientState)

local remote = ReplicatedStorage:WaitForChild("RebirthRequest") :: RemoteFunction
local Colors = UIKit.Colors
local P = UITheme.Panel
local R = UITheme.RebirthWindow
local CORE_BLUE = Color3.fromRGB(140, 230, 255)
local MIN_GAP = 10 -- the least room between the window's rows
local MIN_CARD, MIN_RANK = 64, 42 -- the Before/After cards' and the rank row's least height on a short window

local sure = false
local parts = {} -- every piece, by name (built below, placed by layout)

local function commas(value: number): string
	if value >= 1e6 then
		return NumberFormat.Short(value)
	end
	local text = tostring(math.floor(value))
	while true do
		local changed
		text, changed = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
		if changed == 0 then
			return text
		end
	end
end

local function rankIconKey(rebirths: number): string
	local rank = RebirthConfig.RankFor(rebirths)
	return if rank then "Rank" .. rank.Rank else "Rank0"
end

-- The first rank at or after `fromRebirth` that gives something (a pet slot, a layer or a free Mythic Block), or nil.
local function nextUnlock(fromRebirth: number)
	for _, rank in RebirthConfig.Ranks do
		if rank.Rank >= fromRebirth and (rank.PetSlot or rank.OpensLayer or rank.MythicBlocks) then
			return rank
		end
	end
	return nil
end

-- A Resets / Kept strip's width at this height: its word, then its pictures.
local function stripTextSize(height: number): number
	return math.floor(math.min(R.Strip.Text * P.FontScale, height * 0.68))
end
local function stripWidth(strip: Frame, count: number, height: number): number
	local label = strip:FindFirstChild("Label") :: TextLabel
	local words = TextService:GetTextSize(label.Text, stripTextSize(height), label.Font, Vector2.new(1e6, 1e6)).X
	local icon = height * R.Strip.Icon
	return R.Strip.Pad + words + R.Strip.Gap + count * icon + (count - 1) * R.Strip.IconGap + R.Strip.Pad * 0.7
end

local window
window = ShowcaseKit.Window("RebirthWindow", "Rebirth", {
	look = "Panel",
	cornerIcon = UIKit.IconImage("Rebirth"),
	width = 800,
	height = 640,
	besideMenu = true, -- (it never covers the menu: the BOOK % stays in view)
	-- gamepad: start on the close button, so mashing A can't rebirth by accident (REBIRTH needs two presses)
	firstSelection = function()
		return window and window.panel:FindFirstChild("Close")
	end,
	onLayout = function(width, height)
		local compact = height < 400
		local p = parts
		local headerHeight = if compact then 0 else 30
		local cardHeight = if compact then 84 else 124
		local rankHeight = if compact then 50 else 74
		local stripHeight = if compact then R.Strip.HeightCompact else R.Strip.Height
		local barHeight = if compact then 40 else 42
		local buttonHeight = if compact then 54 else 72
		-- Resets and Kept side by side when both fit, else one under the other
		local resetWidth = stripWidth(p.ResetRow, 4, stripHeight)
		local keptWidth = stripWidth(p.KeptRow, 5, stripHeight)
		local sideBySide = resetWidth + keptWidth + R.Strip.Apart <= width
		local stripRows = if sideBySide then 1 else 2
		-- spread any spare height between the rows
		local used = headerHeight + cardHeight + rankHeight + stripRows * stripHeight
			+ (if compact then math.max(barHeight, buttonHeight) else barHeight + buttonHeight)
		local rows = stripRows + (if compact then 2 else 3)
		-- too little room for a clear gap between every row (a 667x375 phone: the Kept strip met the level bar): the
		-- Before -> After cards give some height, then the rank row
		local missing = used + rows * MIN_GAP - height
		if missing > 0 then
			local fromCards = math.min(missing, cardHeight - MIN_CARD)
			cardHeight -= fromCards
			local fromRank = math.min(missing - fromCards, rankHeight - MIN_RANK)
			rankHeight -= fromRank
			used -= fromCards + fromRank
		end
		local gap = math.clamp((height - used) / rows, 6, 18)
		local y = 0

		-- Before -> After
		local middle = if compact then 160 else 180
		local cardWidth = (width - middle) / 2
		p.BeforeHeader.Visible, p.AfterHeader.Visible = not compact, not compact
		p.BeforeHeader.Position, p.BeforeHeader.Size = UDim2.fromOffset(0, y), UDim2.fromOffset(cardWidth, headerHeight)
		p.AfterHeader.Position, p.AfterHeader.Size = UDim2.fromOffset(cardWidth + middle, y), UDim2.fromOffset(cardWidth, headerHeight)
		y += headerHeight
		for _, side in { { p.BeforeCard, 0 }, { p.AfterCard, cardWidth + middle } } do
			local card, x = side[1], side[2]
			card.Position, card.Size = UDim2.fromOffset(x + cardWidth / 2, y + cardHeight / 2), UDim2.fromOffset(cardWidth, cardHeight)
			local icon = card.Core
			local iconSize = cardHeight * 0.86
			icon.Position, icon.Size = UDim2.fromOffset(cardHeight * 0.5, cardHeight / 2), UDim2.fromOffset(iconSize, iconSize)
			local textLeft = cardHeight * 0.92
			card.Value.Position, card.Value.Size = UDim2.fromOffset(textLeft, cardHeight * 0.1), UDim2.fromOffset(cardWidth - textLeft - 10, cardHeight * 0.52)
			card.Unit.Position, card.Unit.Size = UDim2.fromOffset(textLeft, cardHeight * 0.6), UDim2.fromOffset(cardWidth - textLeft - 10, cardHeight * 0.3)
		end
		-- the arrow, with the Frost Cores this rebirth gives above it
		local mid = cardWidth + middle / 2
		local arrowSize = if compact then 58 else 70
		p.Arrow.Position, p.Arrow.Size = UDim2.fromOffset(mid, y + cardHeight * 0.68), UDim2.fromOffset(arrowSize, arrowSize)
		p.Gain.Position, p.Gain.Size = UDim2.fromOffset(mid, y + cardHeight * 0.22), UDim2.fromOffset(middle, cardHeight * 0.4)
		y += cardHeight + gap

		-- the rank: badge and name -> the next, then the next unlock
		local rank = p.RankRow
		rank.Position, rank.Size = UDim2.fromOffset(width / 2, y + rankHeight / 2), UDim2.fromOffset(width, rankHeight)
		local badge = rankHeight * 0.84
		local unlockWidth = math.min(250, width * (if compact then 0.36 else 0.32)) -- ("at Rebirth 3" 13 px+ on a phone)
		local pairWidth = (width - unlockWidth - 12) / 2
		local arrow = rankHeight * 0.5
		rank.FromBadge.Position, rank.FromBadge.Size = UDim2.fromOffset(10 + badge / 2, rankHeight / 2), UDim2.fromOffset(badge, badge)
		rank.FromName.Position, rank.FromName.Size = UDim2.fromOffset(14 + badge, 0), UDim2.fromOffset(pairWidth - badge - arrow - 18, rankHeight)
		rank.RankArrow.Position, rank.RankArrow.Size = UDim2.fromOffset(pairWidth - arrow / 2 - 2, rankHeight / 2), UDim2.fromOffset(arrow, arrow)
		rank.ToBadge.Position, rank.ToBadge.Size = UDim2.fromOffset(pairWidth + 6 + badge / 2, rankHeight / 2), UDim2.fromOffset(badge, badge)
		rank.ToName.Position, rank.ToName.Size = UDim2.fromOffset(pairWidth + 10 + badge, 0), UDim2.fromOffset(pairWidth - badge - 14, rankHeight)
		local unlockLeft = width - unlockWidth
		local unlockSize = rankHeight * 0.8
		rank.Divider.Position, rank.Divider.Size = UDim2.fromOffset(unlockLeft - 6, 8), UDim2.fromOffset(3, rankHeight - 16)
		rank.UnlockA.Position, rank.UnlockA.Size = UDim2.fromOffset(unlockLeft + unlockSize / 2 + 2, rankHeight / 2), UDim2.fromOffset(unlockSize, unlockSize)
		rank.UnlockB.Position, rank.UnlockB.Size = UDim2.fromOffset(unlockLeft + unlockSize * 1.5 + 2, rankHeight / 2), UDim2.fromOffset(unlockSize, unlockSize)
		local icons = if rank.UnlockB.Visible then 2 else 1
		rank.UnlockAt.Position = UDim2.fromOffset(unlockLeft + unlockSize * icons + 8, 0)
		rank.UnlockAt.Size = UDim2.fromOffset(unlockWidth - unlockSize * icons - 14, rankHeight)
		y += rankHeight + gap

		-- what resets (a red strip: "Resets", then its pictures) and what's kept (a green one: "Kept", pictures with ticks)
		local function placeStrip(strip, count, x, stripWidthNow)
			strip.Position, strip.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(stripWidthNow, stripHeight)
			strip.UICorner.CornerRadius = UDim.new(0, stripHeight / 2)
			local textSize = stripTextSize(stripHeight)
			local label = strip.Label
			label.TextSize = textSize
			label.Outline.Thickness = math.clamp(textSize / 8, 2, 4)
			local words = TextService:GetTextSize(label.Text, textSize, label.Font, Vector2.new(1e6, 1e6)).X
			label.Position, label.Size = UDim2.fromOffset(R.Strip.Pad, 0), UDim2.fromOffset(words + 2, stripHeight)
			local size = stripHeight * R.Strip.Icon
			local left = R.Strip.Pad + words + R.Strip.Gap
			for index = 1, count do
				local icon = strip:FindFirstChild("Icon" .. index)
				icon.Position = UDim2.fromOffset(left + (size + R.Strip.IconGap) * (index - 1) + size / 2, stripHeight / 2)
				icon.Size = UDim2.fromOffset(size, size)
			end
		end
		if sideBySide then
			local left = (width - resetWidth - keptWidth - R.Strip.Apart) / 2
			placeStrip(p.ResetRow, 4, left, resetWidth)
			placeStrip(p.KeptRow, 5, left + resetWidth + R.Strip.Apart, keptWidth)
			y += stripHeight + gap
		else
			placeStrip(p.ResetRow, 4, (width - resetWidth) / 2, resetWidth)
			y += stripHeight + gap
			placeStrip(p.KeptRow, 5, (width - keptWidth) / 2, keptWidth)
			y += stripHeight + gap
		end

		-- the level bar and REBIRTH: stacked, or side by side when short
		if compact then
			local buttonWidth = math.min(260, width * 0.36)
			local barWidth = width - buttonWidth - 20
			p.Bar.Position, p.Bar.Size = UDim2.fromOffset(0, height - buttonHeight / 2 - barHeight / 2), UDim2.fromOffset(barWidth, barHeight)
			p.Confirm.Position, p.Confirm.Size = UDim2.fromOffset(width - buttonWidth / 2, height - buttonHeight / 2), UDim2.fromOffset(buttonWidth, buttonHeight)
		else
			local barWidth = math.min(620, width)
			p.Bar.Position, p.Bar.Size = UDim2.fromOffset((width - barWidth) / 2, height - buttonHeight - gap - barHeight), UDim2.fromOffset(barWidth, barHeight)
			p.Confirm.Position, p.Confirm.Size = UDim2.fromOffset(width / 2, height - buttonHeight / 2), UDim2.fromOffset(math.min(360, width), buttonHeight)
		end
		-- an answer from the server: a pill over the level bar
		p.Feedback.Position = UDim2.fromOffset(p.Bar.Position.X.Offset + p.Bar.Size.X.Offset / 2, p.Bar.Position.Y.Offset + barHeight / 2)
	end,
})
local content = window.content

-- Before -> After -------------------------------------------------------------------------------------
for _, side in { "Before", "After" } do
	local header = UIKit.Label(content, side .. "Header", side, 30)
	header.TextXAlignment = Enum.TextXAlignment.Center
	parts[side .. "Header"] = header
	local card = ShowcaseKit.Card(content, side .. "Card", "Gold")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	ShowcaseKit.ChunkyCard(card)
	local core = ShowcaseKit.Picture(card, "Core", "FrostCore")
	core.ZIndex = 5
	local value = UIKit.Label(card, "Value", "", 54)
	value.TextXAlignment = Enum.TextXAlignment.Center
	value.ZIndex = 6
	UIKit.FitOneLine(value, 54)
	local unit = UIKit.Label(card, "Unit", "Crystals", 26)
	unit.TextXAlignment = Enum.TextXAlignment.Center
	unit.ZIndex = 6
	UIKit.FitOneLine(unit, 26)
	parts[side .. "Card"] = card
end
parts.Arrow = ShowcaseKit.Picture(content, "Arrow", "ArrowRight")
-- +334 (Frost Cores this rebirth gives): a small core and a big cyan number
local gain = Instance.new("Frame")
gain.Name = "Gain"
gain.BackgroundTransparency = 1
gain.AnchorPoint = Vector2.new(0.5, 0.5)
gain.Parent = content
local gainLayout = Instance.new("UIListLayout")
gainLayout.FillDirection = Enum.FillDirection.Horizontal
gainLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
gainLayout.VerticalAlignment = Enum.VerticalAlignment.Center
gainLayout.Padding = UDim.new(0, 2)
gainLayout.SortOrder = Enum.SortOrder.LayoutOrder
gainLayout.Parent = gain
local gainCore = ShowcaseKit.Picture(gain, "Core", "FrostCore")
gainCore.AnchorPoint = Vector2.new(0, 0)
gainCore.Size = UDim2.fromOffset(40, 40)
local gainText = UIKit.Label(gain, "Cores", "", 44, CORE_BLUE)
gainText.AutomaticSize = Enum.AutomaticSize.X
gainText.Size = UDim2.fromOffset(0, 46)
gainText.TextTruncate = Enum.TextTruncate.None
gainText.LayoutOrder = 2
parts.Gain = gain

-- The rank row: a navy tile (the tile gradient, the Outline, a hard lip) -------------------------------------
local rankRow = Instance.new("Frame")
rankRow.Name = "RankRow"
rankRow.BackgroundColor3 = Color3.new(1, 1, 1)
rankRow.BorderSizePixel = 0
rankRow.AnchorPoint = Vector2.new(0.5, 0.5)
rankRow.Parent = content
UIKit.Corner(rankRow, P.Tile.Corner)
UIKit.Stroke(rankRow, P.Colours.Outline, P.Tile.Outline)
UIKit.Gradient(rankRow, P.Colours.Tile.Top, P.Colours.Tile.Bottom)
ShowcaseKit.ChunkyCard(rankRow)
parts.RankRow = rankRow
for _, name in { "FromBadge", "ToBadge", "UnlockA", "UnlockB" } do
	ShowcaseKit.Picture(rankRow, name, nil).ZIndex = 3
end
ShowcaseKit.Picture(rankRow, "RankArrow", "ArrowRight").ZIndex = 3
-- A rank's title: one line while it fits at NAME_MIN or more, else two lines (a long title, "Blizzard Warden", in the
-- phone's narrow rank row would shrink under 13 px on one line).
local NAME_MAX, NAME_MIN = 30, 22
local function fitName(label: TextLabel)
	local function widthOf(text: string): number
		return TextService:GetTextSize(text, 100, label.Font, Vector2.new(1e6, 1e6)).X / 100
	end
	local function fit()
		local width, height = label.Size.X.Offset, label.Size.Y.Offset
		if width <= 0 or label.Text == "" then
			return
		end
		local oneLine = math.min(NAME_MAX, height * 0.95, math.floor(width * 0.9 / math.max(widthOf(label.Text), 0.01)))
		if oneLine >= NAME_MIN or not string.find(label.Text, " ", 1, true) then
			label.TextWrapped = false
			label.TextSize = math.max(10, oneLine)
		else
			local longest = 0.01
			for word in string.gmatch(label.Text, "%S+") do
				longest = math.max(longest, widthOf(word))
			end
			label.TextWrapped = true
			label.TextSize = math.max(10, math.min(NAME_MAX, height * 0.95 / 2.2, math.floor(width * 0.9 / longest)))
		end
		local outline = label:FindFirstChild("Outline")
		if outline then
			outline.Thickness = math.clamp(label.TextSize / 9, 2, 6)
		end
	end
	label:GetPropertyChangedSignal("Text"):Connect(fit)
	label:GetPropertyChangedSignal("Size"):Connect(fit)
	fit()
end
for _, name in { "FromName", "ToName" } do
	local label = UIKit.Label(rankRow, name, "", NAME_MAX)
	label.ZIndex = 3
	fitName(label)
end
local divider = Instance.new("Frame")
divider.Name = "Divider"
divider.BackgroundColor3 = P.Colours.InputOutline
divider.BackgroundTransparency = 0
divider.BorderSizePixel = 0
divider.Parent = rankRow
local unlockAt = UIKit.Label(rankRow, "UnlockAt", "", 26, Colors.Gold)
unlockAt.ZIndex = 3
UIKit.FitOneLine(unlockAt, 26)

-- What resets, what's kept: a strip in a pill's colours (UITheme.Panel.Pills), its word, then its pictures ------------
local function strip(name: string, text: string, look, keys: { string }, ticks: boolean): Frame
	local row = Instance.new("Frame")
	row.Name = name
	row.BackgroundColor3 = look.Fill
	row.BorderSizePixel = 0
	row.Parent = content
	UIKit.Corner(row, R.Strip.HeightCompact / 2)
	UIKit.Stroke(row, look.Outline, 3)
	local label = UIKit.Label(row, "Label", text, R.Strip.Text, look.Text)
	label.TextTruncate = Enum.TextTruncate.None
	label.Outline.Color = P.Colours.Outline
	for index, key in keys do
		local icon = ShowcaseKit.Picture(row, "Icon" .. index, key)
		icon.ZIndex = 3
		if ticks then
			ShowcaseKit.Tick(icon)
		end
	end
	return row
end
parts.ResetRow = strip("ResetRow", "Resets", P.Pills.Red, { "CrystalPile", "Build", "Upgrades", "IceBlock" }, false)
parts.KeptRow = strip("KeptRow", "Kept", P.Pills.Green, { "Pets", "Book", "FrostCore", "Rank0", "RobuxItems" }, true)

-- The level bar, REBIRTH -------------------------------------------------------------------------------
-- the level bar in the input look (UI_STYLE "Input box"), fully rounded; its fill blue, green once the level is reached
local bar, setBar = UIKit.ProgressBar(content, "LevelBar")
local setBarKind = ShowcaseKit.InputBar(bar)
bar.Label.TextSize = math.floor(R.Bar.Text * P.FontScale)
bar.Label.Outline.Thickness = 4
parts.Bar = bar
local feedback, say = ShowcaseKit.Pill(content, "Feedback", 20)
feedback.AnchorPoint = Vector2.new(0.5, 0.5)
feedback.ZIndex = 15
parts.Feedback = feedback
local confirm = UIKit.Button(content, "Confirm", "Rebirth!", "Buy", 40)
confirm.AnchorPoint = Vector2.new(0.5, 0.5)
parts.Confirm = confirm

local function refresh()
	local data = ClientState.Data()
	if not data or not window.IsOpen() then
		return
	end
	local cores = RebirthConfig.FrostCoresFor(data.CrystalsThisRun)
	local required = RebirthConfig.RequiredLevelFor(data.Rebirths)
	local ready = data.BlockLevel >= required
	local percent = RebirthConfig.FrostCoreBonus * 100
	parts.BeforeCard.Value.Text = `+{commas(data.FrostCores * percent)}%`
	parts.AfterCard.Value.Text = `+{commas((data.FrostCores + cores) * percent)}%`
	gainText.Text = `+{commas(cores)}`
	-- the rank now -> after this rebirth, and the next thing a rank opens
	local after = data.Rebirths + 1
	local now, next = RebirthConfig.RankFor(data.Rebirths), RebirthConfig.RankFor(after)
	ShowcaseKit.SetPicture(rankRow.FromBadge, rankIconKey(data.Rebirths))
	ShowcaseKit.SetPicture(rankRow.ToBadge, rankIconKey(after))
	rankRow.FromName.Text = if now then now.Title else "No rank"
	rankRow.ToName.Text = if next then next.Title else "No rank"
	rankRow.FromName.TextColor3 = if now then RebirthConfig.ColourValues[now.Colour] or Colors.Text else Colors.Muted
	rankRow.ToName.TextColor3 = if next then RebirthConfig.ColourValues[next.Colour] or Colors.Text else Colors.Muted
	local unlock = nextUnlock(after)
	local keys = {}
	if unlock and unlock.PetSlot then
		table.insert(keys, "UnlockPetSlot")
	end
	if unlock and unlock.OpensLayer then
		table.insert(keys, "UnlockLayer")
	end
	if unlock and unlock.MythicBlocks then
		table.insert(keys, "UnlockMythicBlock")
	end
	ShowcaseKit.SetPicture(rankRow.UnlockA, keys[1])
	ShowcaseKit.SetPicture(rankRow.UnlockB, keys[2])
	unlockAt.Text = if not unlock then ""
		elseif unlock.MythicBlocks and unlock.Rank == after then "+ Mythic Block"
		else `at Rebirth {unlock.Rank}`
	divider.Visible = unlock ~= nil
	ShowcaseKit.SetPicture(parts.KeptRow.Icon4, rankIconKey(after))
	-- the level bar fills up to the rebirth level
	local level = math.min(data.BlockLevel, required)
	setBar(level / required, `Level {level} / {required}`)
	setBarKind(if ready then "Go" else "Neutral")
	if not ready then
		UIKit.SetButton(confirm, "Rebirth!", "Done", false)
	else
		UIKit.SetButton(confirm, if sure then (if cores == 0 then "0 Cores. Sure?" else "Sure?") else "Rebirth!", "Buy", true)
	end
	window.Layout()
end

confirm.Activated:Connect(function()
	if not confirm.Active then
		return
	end
	if not sure then
		sure = true
		refresh()
		return
	end
	sure = false
	local ok, reply = pcall(function()
		return remote:InvokeServer("Rebirth")
	end)
	if ok and type(reply) == "table" then
		say(tostring(reply.message), if reply.ok then "Green" else "Red")
		if reply.ok then
			window.Close()
		end
	end
	refresh()
end)

-- The rebirth moment: the screen frosts over and clears, then the new rank's banner.
local _, frostRoot = UIKit.Screen("RebirthFrost", 40)
local frost = Instance.new("Frame")
frost.BackgroundColor3 = Color3.fromRGB(225, 245, 255)
frost.BackgroundTransparency = 1
frost.Size = UDim2.fromScale(1, 1)
frost.Parent = frostRoot
ClientState.Event("Rebirth", function(payload)
	UIKit.PlaySound("Rebirth")
	TweenService:Create(frost, TweenInfo.new(0.6), { BackgroundTransparency = 0.05 }):Play()
	task.wait(0.9)
	TweenService:Create(frost, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
	Banners.Big(`Rebirth {payload.Rebirths}!`, `{payload.Title or ""} · +{payload.Cores} Frost Cores`, Color3.fromRGB(190, 150, 255), 3)
	-- the new rank's free Mythic Block: its picture, after the rank's banner (it's already the block on the mound)
	if type(payload.MythicBlocks) == "number" and payload.MythicBlocks > 0 then
		Banners.Big("Free Mythic Block!", `Rank reward · Rebirth {payload.Rebirths}`, Color3.fromRGB(255, 150, 230), 3, nil,
			{ Image = UIKit.IconImage("UnlockMythicBlock"), Small = true })
	end
end)

local function popIn()
	local corner = window.panel:FindFirstChild("CornerIcon")
	if corner then
		ShowcaseKit.PopIn(corner, 0.05, 0.2)
	end
	ShowcaseKit.PopIn(parts.BeforeCard, 0.08)
	ShowcaseKit.PopIn(parts.AfterCard, 0.16)
	ShowcaseKit.PopIn(parts.Gain, 0.26)
	ShowcaseKit.PopIn(parts.Arrow, 0.22)
	ShowcaseKit.PopIn(rankRow, 0.3, 0.6)
	ShowcaseKit.PopIn(confirm, 0.42)
end

-- The HUD button lights up (gold) once a rebirth is possible.
local button = UIKit.MenuButton("Rebirth")
ClientState.Changed(function(data)
	refresh()
	local ready = data.BlockLevel >= RebirthConfig.RequiredLevelFor(data.Rebirths)
	local visual = button:FindFirstChild("Visual")
	local gradient = visual and visual:FindFirstChildOfClass("UIGradient")
	if gradient then
		gradient.Enabled = true
	end
	button:SetAttribute("Ready", ready)
	if visual then
		visual.BackgroundColor3 = if ready then Color3.fromRGB(255, 220, 90) else Color3.new(1, 1, 1)
	end
end)
button.Activated:Connect(function()
	sure = false
	say(nil)
	window.Toggle()
	if window.IsOpen() then
		popIn()
	end
	refresh()
end)
