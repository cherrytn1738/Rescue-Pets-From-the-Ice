-- The Creature Book (docs/GAME_DESIGN.md, "The Creature Book"): a page per rarity plus the Golden page.
-- Each entry shows the creature (a dark silhouette until rescued, with a hint where to look), its first
-- layer, how many were rescued and a "New!" badge until its page is viewed (a new Golden version too); each page
-- shows its permanent reward and whether it's complete; the header shows the completion %. A new entry's
-- silhouette fills in with colour the first time its page is shown, and the book opens on the page with something
-- new. Viewing a page clears its New! badges (PetRequest "MarkSeen"). The first rescue's moment itself (the card
-- flying into the BOOK button, its %) is BookMoment.client. The rewards are the server's (EconomyRules.BookBonus).
-- The Holiday tab (the Christmas event's creatures, CreatureConfig.HolidayCreatures) stands outside the book's % and
-- pages: all of them rescued gives the candy-cane tool skin. It shows while the event is on, and afterwards for anyone
-- who rescued one; it says how Present Blocks come (EventConfig.Christmas.PresentBlock: their chances).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

local TILE = 200 -- a card's width at most; narrower so a page of five fits on one row when the window allows
local MIN_TILE = 150
local PER_ROW = 5 -- (the Rare and Epic pages have five creatures)
local CARD_TEXT = 84 -- under a card's picture: its name (two lines) and the detail line (up to three)
local PHONE = 480 -- a window shorter than this (a landscape phone): the cards' text never under its minimums
local MIN_NAME, MIN_DETAIL = 18, 17 -- (13.5 and 12.75 px at a phone's 0.75 window scale)
local phone = false
local gridWidth = 980
local tileSize = TILE
local TAB_WIDTH, TAB_GAP = 150, 8
-- On the smallest phones the full names don't fit: the tabs shrink and take these short names (the
-- header line under them still names the page in full).
local SHORT_NAMES = { Common = "COM", Uncommon = "UNC", Rare = "RARE", Epic = "EPIC", Legendary = "LEG", Mythic = "MYTH", Golden = "GOLD", Holiday = "XMAS" }
local PAGES = {}
for _, page in CreatureConfig.Book do
	table.insert(PAGES, { Id = page.Page, Name = string.upper(page.Page), Width = TAB_WIDTH })
end
local HOLIDAY = CreatureConfig.HolidayBook.Page
table.insert(PAGES, { Id = HOLIDAY, Name = "HOLIDAY", Width = TAB_WIDTH })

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
local SHORT_BELOW = 120 -- tabs narrower than this take the short names (full ones would shrink too small)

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
local tabs, header, rewardLine, grid, gridLayout
local entries = {} -- [creature id] = tile, for the current page
local revealed = {} -- [book entry] = true: new entries already filled in with colour this session

-- The cards' size: as many to a row as the page has creatures (up to PER_ROW), so the Holiday page's two cards are
-- wide enough for their odds line; a wide card's picture stays at most TILE tall.
local creaturesOn
local function layoutGrid()
	if not gridLayout then
		return
	end
	local count = math.clamp(if creaturesOn then #creaturesOn(page) else PER_ROW, 1, PER_ROW)
	local widest = if count < PER_ROW then TILE * 2 else TILE
	tileSize = math.clamp(math.floor((gridWidth - 24 - (count - 1) * UITheme.Sizes.Gap) / count), MIN_TILE, widest)
	gridLayout.CellSize = UDim2.fromOffset(tileSize, math.min(tileSize, TILE) + CARD_TEXT)
end

local window = ShowcaseKit.Window("BookWindow", "Creature Book", {
	width = 980,
	height = 660,
	onLayout = function(width, height)
		tabs.frame.Position, tabs.frame.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(width, 56)
		fitTabs(tabs, width)
		header.Position, header.Size = UDim2.fromOffset(0, 62), UDim2.fromOffset(width, 30)
		rewardLine.Position, rewardLine.Size = UDim2.fromOffset(0, 94), UDim2.fromOffset(width, 28)
		grid.Position, grid.Size = UDim2.fromOffset(0, 128), UDim2.fromOffset(width, height - 128)
		gridWidth, phone = width, height < PHONE
		layoutGrid()
	end,
})
local content = window.content

local render
tabs = UIKit.Tabs(content, PAGES, function(id)
	page = id
	render()
end)
tabs.Select(page)
header = UIKit.Label(content, "Header", "", 26, Colors.Gold)
header.TextXAlignment = Enum.TextXAlignment.Center
rewardLine = UIKit.Label(content, "Reward", "", 22, Colors.Muted)
rewardLine.TextXAlignment = Enum.TextXAlignment.Center
grid, gridLayout = UIKit.Scroll(content, "Grid", "Grid")
gridLayout.CellSize = UDim2.fromOffset(tileSize, tileSize + CARD_TEXT)

local rewardText = CreatureConfig.BookRewardText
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

function render()
	local data = ClientState.Data()
	if not data or not window.IsOpen() then
		return
	end
	for _, tile in entries do
		tile.card:Destroy()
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
		header.Text = `{found}/{#CreatureConfig.HolidayCreatures} found · 🎁 Present Blocks: 1 in {math.floor(1 / chance + 0.5)} new blocks at Christmas`
		rewardLine.Text = (if complete then "✔ Reward earned: " else "Rescue both: ") .. "a candy-cane skin for whatever tool you hold"
		rewardLine.TextColor3 = if complete then Colors.Good else Colors.Muted
	else
		header.Text = `{current.Found}/{current.Count} found on this page · book {math.floor(completion(data) * 100)}% complete`
		rewardLine.Text = (if current.Complete then "✔ Reward earned: " else "Complete the page: ") .. rewardText(current.Reward)
		rewardLine.TextColor3 = if current.Complete then Colors.Good else Colors.Muted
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
		local card = ShowcaseKit.Card(grid, creature.Id, if found then (if golden then "Gold" else "Blue") else "Locked")
		card.LayoutOrder = order
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Position, holder.Size = UDim2.fromOffset(10, 6), UDim2.new(1, -20, 1, -(CARD_TEXT + 34)) -- (the text below it)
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
		name.Position, name.Size = UDim2.new(0, 8, 1, -(CARD_TEXT + 22)), UDim2.new(1, -16, 0, 46)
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
		line.Position, line.Size = UDim2.new(0, 8, 1, -58), UDim2.new(1, -16, 0, 54)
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
		entries[creature.Id] = { card = card, view = view }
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
