-- The Creature Book (docs/GAME_DESIGN.md, "The Creature Book"; its look: store-assets/visual-review/ui-redesign/book/
-- SPEC.md): a page per rarity plus the Golden page. Each entry shows the creature (a dark silhouette until rescued, with
-- a hint where to look), its first layer, how many were rescued and a "New!" badge until its page is viewed (a new
-- Golden version too); each page shows its permanent reward and whether it's complete; the summary shows the page's
-- count and the book's completion %. A new entry's silhouette fills in with colour the first time its page is shown,
-- and the book opens on the page with something new. Viewing a page clears its New! badges (PetRequest "MarkSeen").
-- The first rescue's moment itself (the card flying into the BOOK button, its %) is BookMoment.client. The rewards are
-- the server's (EconomyRules.BookBonus).
-- The Holiday tab (the Christmas event's creatures, CreatureConfig.HolidayCreatures) stands outside the book's % and
-- pages: all of them rescued gives the candy-cane tool skin. It shows while the event is on, and afterwards for anyone
-- who rescued one; it says how Present Blocks come (EventConfig.Christmas.PresentBlock: their chances).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local TitleRules = require(ReplicatedStorage.TitleRules)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local EventConfig = require(ReplicatedStorage.EventConfig)
local EventRules = require(ReplicatedStorage.EventRules)
local IceLooks = require(ReplicatedStorage.IceLooks)
local LayerConfig = require(ReplicatedStorage.LayerConfig)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UITheme = require(ReplicatedStorage.UITheme)
local UIKit = require(ReplicatedStorage.UIKit)
local ClientState = require(script.Parent.ClientState)
local PetViewport = require(script.Parent.PetViewport)

local remote = ReplicatedStorage:WaitForChild("PetRequest") :: RemoteFunction
local Colors = UIKit.Colors
local P = UITheme.Panel

local LIP = P.Tile.Lip + 1 -- (each card's cell holds the card and its hard lip under it: ShowcaseKit.CardCell)
local TILE = 200 -- a card's width at most; narrower so a page of five fits on one row when the window allows
local MIN_TILE = 150
local PER_ROW = 5 -- (the Rare and Epic pages have five creatures)
local CARD_TEXT = 84 -- under a card's picture: its name (two lines) and the detail line (up to three)
-- A short window (a landscape phone, its content under PHONE units tall): the tabs on top; one row under them with the
-- summary pills and the reward; the cards across the whole width (four on an 844x390 phone). A card's text takes only
-- the lines its page needs (measured at the phone's smallest sizes: a name on one line or two, the detail on one to
-- three), so the picture keeps its size.
local PHONE = 360
local ROW_GAP = 8 -- between the phone row's pills and the reward
local MIN_NAME, MIN_DETAIL = 14, 13 -- (screen pixels: TextScaled's limits are in pixels, not menu units)
local PILL = 46 -- the summary pills' height (a phone's: ROW)
local ROW = 34
local REWARD_TEXT = 19 -- the reward's text (units): 21 px on a PC; on a phone 18, 13.5 px
local PHONE_REWARD_TEXT = 18
local phone = false
local gridWidth, gridHeight = 980, 400
local tileSize = TILE
local TAB_WIDTH, TAB_GAP = 150, 8
-- On the smallest phones the full names don't fit: the tabs shrink and take these short names (the page's cards and
-- reward say which page it is).
local SHORT_NAMES = { Common = "Com", Uncommon = "Unc", Rare = "Rare", Epic = "Epic", Legendary = "Leg", Mythic = "Myth", Golden = "Gold", Holiday = "Xmas" }
local PAGES = {}
for _, page in CreatureConfig.Book do
	table.insert(PAGES, { Id = page.Page, Name = page.Page, Width = TAB_WIDTH })
end
local HOLIDAY = CreatureConfig.HolidayBook.Page
table.insert(PAGES, { Id = HOLIDAY, Name = "Holiday", Width = TAB_WIDTH })

-- The Holiday tab shows while the Christmas event is on, and for anyone who has rescued a holiday creature.
local function holidayShown(data): boolean
	if EventRules.Live("Christmas") then
		return true
	end
	for _, creature in CreatureConfig.HolidayCreatures do
		if data and (data.BookSeen[creature.Id] or 0) > 0 then
			return true
		end
	end
	return false
end
local SHORT_BELOW = 96 -- tabs narrower than this take the short names (full ones would shrink too small)

-- Every tab fits on the row: as wide as TAB_WIDTH, narrower when the window is (then short names).
local function fitTabs(tabsController, width: number)
	local showHoliday = holidayShown(ClientState.Data())
	local count = if showHoliday then #PAGES else #PAGES - 1
	local each = math.clamp(math.floor((width - 8) / count) - TAB_GAP, 56, TAB_WIDTH)
	local short = each < SHORT_BELOW
	for _, tab in PAGES do
		local button = tabsController.buttons[tab.Id]
		if button then
			button.Size = UDim2.new(0, each, 1, -8)
			button.Visible = tab.Id ~= HOLIDAY or showHoliday
			UIKit.SetButton(button, if short then SHORT_NAMES[tab.Id] or string.sub(tab.Name, 1, 4) else tab.Name)
		end
	end
end

local page = "Common"
local tabs, summary, summaryLayout, grid, gridLayout
local foundPill, setFound, bookPill, setBook
local reward, rewardPicture, rewardText, rewardLine
local rewardEarned = false
local entries = {} -- [creature id] = tile, for the current page
local revealed = {} -- [book entry] = true: new entries already filled in with colour this session
local render, placeCardText

-- The cards' size: as many to a row as the page has creatures (up to PER_ROW), so the Holiday page's two cards are
-- wide enough for their odds line; a wide card's picture stays at most TILE tall. On a phone no taller than the grid.
local creaturesOn
local function layoutGrid()
	if not gridLayout then
		return
	end
	local count = math.clamp(if creaturesOn then #creaturesOn(page) else PER_ROW, 1, PER_ROW)
	local widest = if count < PER_ROW then TILE * 2 else TILE
	tileSize = math.clamp(math.floor((gridWidth - 30 - (count - 1) * UITheme.Sizes.Gap) / count), MIN_TILE, widest) -- (the list's padding: 10 + 16)
	local height = math.min(tileSize, TILE) + CARD_TEXT + LIP
	if phone then
		height = math.min(height, gridHeight - 20)
	end
	gridLayout.CellSize = UDim2.fromOffset(tileSize, height)
end

-- The reward: a pill under the summary on a PC (one line, as wide as its text), a box in the right column on a phone
-- (the text wrapped). Green with the tick once the page is complete, else blue.
local rewardArea = { x = 0, y = 0, width = 0, height = 0 }
local function layoutReward()
	if not reward then
		return
	end
	local text = rewardText.Text
	local size = if phone then PHONE_REWARD_TEXT else REWARD_TEXT
	rewardText.TextSize = size
	local pictureRoom = if rewardEarned then (if phone then ROW - 6 else 34) + 10 else 0
	if phone then
		-- the row: the pills (as wide as their text), then the reward pill, centred together; a reward too long for the
		-- row wraps onto two lines and the row grows; the grid under it
		local pillsWidth = 0
		for _, pill in { foundPill, bookPill } do
			local label = pill:FindFirstChild("Text") :: TextLabel
			if pill.Visible and label then
				local words = TextService:GetTextSize(label.Text, label.TextSize, label.Font, Vector2.new(1e4, 1e4)).X
				pillsWidth += (if pillsWidth > 0 then ROW_GAP else 0) + 10 + (ROW - 6) + 10 + words + 24 -- (UIPadding, picture, gap, text)
			end
		end
		local free = rewardArea.width - pillsWidth - (if pillsWidth > 0 then ROW_GAP else 0)
		local wide = TextService:GetTextSize(text, size, rewardText.Font, Vector2.new(1e4, 1e4)).X
		local rewardWidth = math.min(free, 14 + pictureRoom + wide + 22)
		local inner = rewardWidth - 14 - pictureRoom - 12
		local lines = TextService:GetTextSize(text, size, rewardText.Font, Vector2.new(inner, 1e4)).Y
		local rowHeight = math.max(ROW, lines + 10)
		local used = rewardArea.width - free -- (the pills and the gap after them)
		local left = rewardArea.x + math.max(0, math.floor((rewardArea.width - used - rewardWidth) / 2))
		summary.Position, summary.Size = UDim2.fromOffset(left, rewardArea.y + (rowHeight - ROW) / 2), UDim2.fromOffset(pillsWidth, ROW)
		local rewardX = left + used
		reward.Position, reward.Size = UDim2.fromOffset(rewardX, rewardArea.y), UDim2.fromOffset(rewardWidth, rowHeight)
		reward.UICorner.CornerRadius = UDim.new(0, math.min(rowHeight, ROW) / 2)
		rewardPicture.AnchorPoint, rewardPicture.Position = Vector2.new(0, 0.5), UDim2.new(0, 6, 0.5, 0)
		rewardPicture.Size = UDim2.fromOffset(ROW - 6, ROW - 6)
		rewardText.Position, rewardText.Size = UDim2.fromOffset(12 + pictureRoom, 0), UDim2.new(1, -(12 + pictureRoom + 10), 1, 0)
		rewardText.TextXAlignment = Enum.TextXAlignment.Center
		rewardText.TextYAlignment = Enum.TextYAlignment.Center
		local gridTop = rewardArea.y + rowHeight + 8
		gridWidth, gridHeight = rewardArea.width, rewardArea.y + rewardArea.height - gridTop
		grid.Position, grid.Size = UDim2.fromOffset(0, gridTop), UDim2.fromOffset(gridWidth, gridHeight)
		layoutGrid()
	else
		local wide = TextService:GetTextSize(text, size, rewardText.Font, Vector2.new(1e4, 1e4)).X
		local width = math.min(rewardArea.width, 14 + pictureRoom + wide + 26)
		reward.Position = UDim2.fromOffset(rewardArea.x + math.floor((rewardArea.width - width) / 2), rewardArea.y)
		reward.Size = UDim2.fromOffset(width, 42)
		reward.UICorner.CornerRadius = UDim.new(0, 21)
		rewardPicture.AnchorPoint, rewardPicture.Position = Vector2.new(0, 0.5), UDim2.new(0, 8, 0.5, 0)
		rewardPicture.Size = UDim2.fromOffset(34, 34)
		rewardText.Position, rewardText.Size = UDim2.fromOffset(14 + pictureRoom, 0), UDim2.new(1, -(14 + pictureRoom + 12), 1, 0)
		rewardText.TextXAlignment = Enum.TextXAlignment.Center
		rewardText.TextYAlignment = Enum.TextYAlignment.Center
	end
end
local function setReward(text: string, earned: boolean)
	rewardEarned = earned
	local look = if earned then P.Pills.Green else P.Pills.Blue
	reward.BackgroundColor3, rewardLine.Color = look.Fill, look.Outline
	rewardText.TextColor3 = look.Text
	rewardText.Text = text
	rewardPicture.Visible = earned
	layoutReward()
end

local window = ShowcaseKit.Window("BookWindow", "Creature Book", {
	look = "Panel",
	cornerIcon = UIKit.IconImage("Book"),
	width = 980,
	height = 660,
	onLayout = function(width, height)
		local wasPhone = phone
		phone = height < PHONE
		local tabHeight = if phone then 46 else 56
		tabs.frame.Position, tabs.frame.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(width, tabHeight)
		fitTabs(tabs, width)
		local top = tabHeight + 6
		if phone then
			-- one row under the tabs: the pills, then the reward (layoutReward places them and the grid under them)
			summaryLayout.FillDirection = Enum.FillDirection.Horizontal
			summaryLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
			summaryLayout.Padding = UDim.new(0, ROW_GAP)
			for _, pill in { foundPill, bookPill } do
				ShowcaseKit.FitPill(pill, ROW)
			end
			rewardArea = { x = 0, y = top, width = width, height = height - top }
		else
			-- the pills in a row, the reward under them, the cards below
			summaryLayout.FillDirection = Enum.FillDirection.Horizontal
			summaryLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			summaryLayout.Padding = UDim.new(0, 12)
			summary.Position, summary.Size = UDim2.fromOffset(0, top + 2), UDim2.fromOffset(width, PILL)
			for _, pill in { foundPill, bookPill } do
				ShowcaseKit.FitPill(pill, PILL)
			end
			rewardArea = { x = 0, y = top + PILL + 10, width = width, height = 42 }
			local gridTop = top + PILL + 10 + 42 + 10
			gridWidth, gridHeight = width, height - gridTop
			grid.Position, grid.Size = UDim2.fromOffset(0, gridTop), UDim2.fromOffset(width, gridHeight)
		end
		layoutReward()
		layoutGrid()
		if wasPhone ~= phone and render then
			task.defer(render) -- (the cards' text follows the layout)
		end
	end,
})
local content = window.content

tabs = UIKit.Tabs(content, PAGES, function(id)
	page = id
	render()
end)
tabs.Select(page)
-- the summary: the page's count (the tick, "4/4"; green once complete) and the book's % (the Book picture, "38%"); on
-- the Holiday page the count and the Present Blocks' chance (the present, "1 in 10 blocks")
summary = Instance.new("Frame")
summary.Name = "Summary"
summary.BackgroundTransparency = 1
summary.Parent = content
summaryLayout = Instance.new("UIListLayout")
summaryLayout.FillDirection = Enum.FillDirection.Horizontal
summaryLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
summaryLayout.VerticalAlignment = Enum.VerticalAlignment.Top
summaryLayout.SortOrder = Enum.SortOrder.LayoutOrder
summaryLayout.Padding = UDim.new(0, 12)
summaryLayout.Parent = summary
foundPill, setFound = ShowcaseKit.Pill(summary, "Found", 16, "Tick")
foundPill.LayoutOrder = 1
bookPill, setBook = ShowcaseKit.Pill(summary, "Complete", 16, "Book")
bookPill.LayoutOrder = 2
-- the page's reward
reward = Instance.new("Frame")
reward.Name = "Reward"
reward.BackgroundColor3 = P.Pills.Blue.Fill
reward.Parent = content
UIKit.Corner(reward, 21)
rewardLine = UIKit.Stroke(reward, P.Pills.Blue.Outline, 3)
rewardPicture = ShowcaseKit.Picture(reward, "Picture", "Tick")
rewardText = UIKit.Label(reward, "Text", "", REWARD_TEXT)
rewardText.TextWrapped = true
rewardText.TextTruncate = Enum.TextTruncate.None
rewardText.Outline.Color, rewardText.Outline.Thickness = P.Colours.Outline, 3
grid, gridLayout = UIKit.Scroll(content, "Grid", "Grid")
ShowcaseKit.OpenList(grid)
gridLayout.CellSize = UDim2.fromOffset(tileSize, tileSize + CARD_TEXT + LIP)

local rewardTextOf = CreatureConfig.BookRewardText
local completion = EconomyRules.BookCompletion

function creaturesOn(pageId: string)
	if pageId == HOLIDAY then
		return CreatureConfig.HolidayCreatures
	end
	local list = {}
	for _, creature in CreatureConfig.Creatures do
		if pageId == "Golden" or creature.Rarity == pageId then
			table.insert(list, creature)
		end
	end
	return list
end

-- The cards' text under their pictures. A PC: the name on two lines, the detail on up to three (CARD_TEXT). A phone:
-- every card of the page gets the lines its longest name and detail need at the smallest sizes, so a short page keeps
-- big pictures and a long name or odds line is never cut.
local function lineCount(text: string, size: number, font: Enum.Font, width: number): number
	local bounds = TextService:GetTextSize(text, size, font, Vector2.new(width, 1e4))
	return math.max(1, math.floor(bounds.Y / size + 0.5))
end
function placeCardText()
	local nameHeight, detailHeight = 46, 54
	if phone then
		local scale = (window :: any).scale or 1 -- (screen pixels a menu unit)
		local width = (tileSize - 16) * scale - 4
		local nameLines, detailLines = 1, 1
		for _, tile in entries do
			nameLines = math.max(nameLines, lineCount(tile.name.Text, MIN_NAME, tile.name.Font, width))
			detailLines = math.max(detailLines, lineCount(tile.line.Text, MIN_DETAIL, tile.line.Font, width))
		end
		nameHeight = math.ceil(math.min(nameLines, 2) * (MIN_NAME + 2) / scale)
		detailHeight = math.ceil(math.min(detailLines, 3) * (MIN_DETAIL + 2) / scale)
	end
	for _, tile in entries do
		if phone then
			local cardText = nameHeight + detailHeight + 4
			tile.holder.Size = UDim2.new(1, -20, 1, -(cardText + 10)) -- (the text below it)
			tile.name.Position, tile.name.Size = UDim2.new(0, 8, 1, -(cardText + 2)), UDim2.new(1, -16, 0, nameHeight)
			tile.line.Position, tile.line.Size = UDim2.new(0, 8, 1, -(detailHeight + 2)), UDim2.new(1, -16, 0, detailHeight)
		else
			tile.holder.Size = UDim2.new(1, -20, 1, -(CARD_TEXT + 34))
			tile.name.Position, tile.name.Size = UDim2.new(0, 8, 1, -(CARD_TEXT + 22)), UDim2.new(1, -16, 0, nameHeight)
			tile.line.Position, tile.line.Size = UDim2.new(0, 8, 1, -58), UDim2.new(1, -16, 0, detailHeight)
		end
	end
end

function render()
	local data = ClientState.Data()
	if not data or not window.IsOpen() then
		return
	end
	for _, tile in entries do
		tile.cell:Destroy()
	end
	table.clear(entries)
	if page == HOLIDAY and not holidayShown(data) then
		page = "Common"
		tabs.Select(page)
	end
	layoutGrid() -- (the page's own card width)
	local pages = EconomyRules.BookPages(data)
	local current
	for _, bookPage in pages do
		if bookPage.Page == page then
			current = bookPage
		end
	end
	if page == HOLIDAY then
		local found = 0
		for _, creature in CreatureConfig.HolidayCreatures do
			if (data.BookSeen[creature.Id] or 0) > 0 then
				found += 1
			end
		end
		local complete = CreatureConfig.HolidayBookComplete(data.BookSeen)
		local chance = EventConfig.Christmas.PresentBlock.Chance
		setFound(`{found}/{#CreatureConfig.HolidayCreatures}`, if complete then "Green" else "Blue")
		ShowcaseKit.SetPicture(bookPill:FindFirstChild("Picture") :: ImageLabel, "Advent") -- (a present)
		setBook(`1 in {math.floor(1 / chance + 0.5)}` .. (if phone then "" else " blocks"), "Blue")
		setReward((if complete then "Reward earned: " else "Rescue both: ") .. "a candy-cane skin for whatever tool you hold", complete)
	else
		setFound(`{current.Found}/{current.Count}`, if current.Complete then "Green" else "Blue")
		ShowcaseKit.SetPicture(bookPill:FindFirstChild("Picture") :: ImageLabel, "Book")
		setBook(`{math.floor(completion(data) * 100)}%`, "Blue")
		setReward((if current.Complete then "Reward earned: " else "Complete the page: ") .. rewardTextOf(current.Reward), current.Complete)
	end
	-- a holiday creature's share of the Present Blocks (EventRules.PresentChance): from its first layer, and from the
	-- layer where the next one joins
	local function shareAt(layerNumber: number, id: string): number
		for _, entry in EventRules.PresentChance(EventConfig.Christmas, layerNumber, CreatureConfig) do
			if entry.Id == id then
				return entry.Share
			end
		end
		return 0
	end
	local function oddsText(creature): string
		local percent = function(share)
			return math.floor(share * 100 + 0.5)
		end
		local own = shareAt(creature.FirstLayer, creature.Id)
		local joins = nil
		for _, other in CreatureConfig.HolidayCreatures do
			if other.FirstLayer > creature.FirstLayer and (joins == nil or other.FirstLayer < joins) then
				joins = other.FirstLayer
			end
		end
		if joins then
			return `{percent(own)}% of Present Blocks, {percent(shareAt(joins, creature.Id))}% from {LayerConfig.Get(joins).Name}`
		end
		return `{percent(own)}% of Present Blocks, from {LayerConfig.Get(creature.FirstLayer).Name}`
	end

	local viewedNew = {}
	for order, creature in creaturesOn(page) do
		local golden = page == "Golden"
		local found = if golden then data.BookGolden[creature.Id] == true else (data.BookSeen[creature.Id] or 0) > 0
		local cell, card = ShowcaseKit.CardCell(grid, creature.Id, if found then (if golden then "Gold" else "Blue") else "Locked")
		cell.LayoutOrder = order
		local holder = Instance.new("Frame")
		holder.Name = "Picture"
		holder.BackgroundTransparency = 1
		holder.Position = UDim2.fromOffset(10, 6)
		holder.ZIndex = 4
		holder.Parent = card
		local look = if not found then "Silhouette" elseif golden then "Golden" else "Normal"
		local entryId = if golden then "Golden:" .. creature.Id else creature.Id
		local isNew = found and table.find(data.BookNew, entryId) ~= nil
		local revealing = isNew and not revealed[entryId]
		local view = PetViewport.new(holder, creature.Id, if revealing and not golden then "Silhouette" elseif revealing then "Normal" else look)
		-- the creature's rarest title rescued (data.BookTitles), from Rare up: in its name ("Royal Seal Pup") and a sticker
		local bestTitle = if found and not golden then TitleRules.IdOf((data.BookTitles or {})[creature.Id]) else nil
		local titleTier = TitleRules.TierOf(bestTitle)
		if titleTier and titleTier.Tier < 2 then
			bestTitle, titleTier = nil, nil
		end
		local name = UIKit.Label(card, "Name", if found then TitleRules.Name(creature.Name, nil, bestTitle) else "???", 22, nil, true)
		if titleTier then
			local sticker = ShowcaseKit.Sticker(card, string.upper(bestTitle), "Gold")
			sticker.Name = "TitleSticker"
			local gradient = sticker:FindFirstChildOfClass("UIGradient")
			if gradient then
				gradient:Destroy() -- (the tier's own colour)
			end
			sticker.BackgroundColor3 = titleTier.Colour
			sticker.AnchorPoint = Vector2.new(0, 0)
			sticker.Position, sticker.Size = UDim2.fromOffset(6, 6), UDim2.new(0.6, 0, 0, 26)
			sticker.Rotation = -4
		end
		name.TextScaled = true
		local nameLimit = Instance.new("UITextSizeConstraint")
		nameLimit.MaxTextSize, nameLimit.MinTextSize = 22, if phone then MIN_NAME else 1
		nameLimit.Parent = name
		name.TextXAlignment = Enum.TextXAlignment.Center
		name.ZIndex = 6
		local layer = LayerConfig.Get(creature.FirstLayer)
		local detail
		if page == HOLIDAY then
			detail = if found then `Rescued x{data.BookSeen[creature.Id]} · {oddsText(creature)}` else oddsText(creature)
		elseif golden then
			detail = if found then "Golden version made" else "Combine 5 into a Golden one"
		elseif found then
			detail = `Rescued x{data.BookSeen[creature.Id]} · from {layer.Name}`
		else
			detail = `Found in {layer.Name} or deeper`
		end
		local line = UIKit.Label(card, "Detail", detail, 16, if found then IceLooks.RarityColors[creature.Rarity] else Colors.Muted, true)
		line.TextScaled = true
		local lineLimit = Instance.new("UITextSizeConstraint")
		lineLimit.MaxTextSize, lineLimit.MinTextSize = 20, if phone then MIN_DETAIL else 1
		lineLimit.Parent = line
		line.TextXAlignment = Enum.TextXAlignment.Center
		line.ZIndex = 6
		if isNew then
			ShowcaseKit.Sticker(card, "NEW!", if golden then "Gold" else "Locked")
			table.insert(viewedNew, entryId)
		end
		entries[creature.Id] = { cell = cell, card = card, view = view, holder = holder, name = name, line = line }
		if revealing then
			-- a new entry's first showing: the silhouette (or the plain creature, on the Golden page) fills in
			revealed[entryId] = true
			task.delay(0.6, function()
				if view.frame.Parent then
					view:SetLook(look)
					UIKit.PlaySound("BookReveal")
				end
			end)
		end
	end
	placeCardText()
	if #viewedNew > 0 then
		task.spawn(function()
			pcall(function()
				remote:InvokeServer("MarkSeen", viewedNew)
			end)
		end)
	end
end

-- Opening the book: on the page with something new, if there is one (the oldest new entry first).
local function pageWithNew(data): string?
	for _, entryId in data.BookNew do
		if string.sub(entryId, 1, 7) == "Golden:" then
			return "Golden"
		end
		local creature = CreatureConfig.Get(entryId)
		if creature then
			return if creature.Holiday then HOLIDAY else creature.Rarity
		end
	end
	return nil
end

UIKit.MenuButton("Book").Activated:Connect(function()
	if not window.IsOpen() then
		local data = ClientState.Data()
		local newPage = data and pageWithNew(data)
		if newPage then
			page = newPage
			tabs.Select(page)
		end
	end
	window.Toggle()
	render()
end)
