-- The Robux shop, opened from the SHOP button, in the showcase look (ShowcaseKit): one scrolling page
-- of sections (MonetizationConfig.Shop.Tabs: "~ Passes ~", then the products' tabs), each a set of
-- colour cards, picture first: the item's own icon (UITheme.ShopIcons), its name, a big badge saying what it
-- does (MonetizationConfig.Shop.Badges: "x2", "+1 slot", "24 h"), an INFO button with its sentence (or ODDS: below)
-- and a big green buy button with Roblox's live price. The buttons along the top jump to a section (and light up as the page
-- scrolls past it). The GIFT toggle picks another player in the server, and every item (passes too,
-- through each pass's gift product) is then bought for them. With nothing in MonetizationConfig the page
-- says so.
-- Every card's "i INFO" button shows its description. A paid random item's odds open in the odds panel (OddsPanel),
-- one tap from its buy button, as Roblox requires: a luck boost's ODDS button (the dice) shows this layer's rarity,
-- variant and title odds now and with it (LuckOdds.Sections), and its badge is its honest label (LuckRules.ItemBadge:
-- "x2 VARIANTS & TITLES / x1.41 RARITIES"); a Mythic Block's INFO shows its fixed odds (LuckOdds.FixedSections). Where
-- paid random items are restricted none of them is shown. No crossed-out prices.
--
-- The window only asks: a buy button sends an intent on PurchaseRequest (the item's key, and who it
-- is for). The server checks it, opens Roblox's purchase prompt, and the receipt grants it. Prices
-- on the buttons are Roblox's live prices (PriceCache). Items without a real id are never shown in a
-- live game; in Studio they show a NO ID YET sticker and buying one runs a simulated purchase.
-- The server's PurchaseNotice RemoteEvent (bought, gift sent, gift received, pass owned) shows in the
-- window's feedback pill, or as a short banner when the window is closed.
-- The look (store-assets/visual-review/ui-redesign/shop/SPEC.md): the shared panel shell, chunky Title Case tabs and
-- buttons, cards with a hard lip (ShowcaseKit.ChunkyCard); INFO and ODDS keep their own look exactly (NotChunky).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local visitRemote = ReplicatedStorage:WaitForChild("ShopVisit") :: RemoteEvent
local noticeRemote = ReplicatedStorage:WaitForChild("PurchaseNotice") :: RemoteEvent

local PriceCache = require(script.Parent:WaitForChild("PriceCache"))
local OddsPanel = require(script.Parent:WaitForChild("OddsPanel"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local HttpService = game:GetService("HttpService")
local LayerConfig = require(ReplicatedStorage.LayerConfig)
local LuckOdds = require(ReplicatedStorage.LuckOdds)
local LuckRules = require(ReplicatedStorage.LuckRules)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)

local localPlayer = Players.LocalPlayer
local Colors = UIKit.Colors
local remote = ReplicatedStorage:WaitForChild("PurchaseRequest") :: RemoteFunction

local IS_STUDIO = RunService:IsStudio()
local CARD_HEIGHT = 174
local COMPACT_CARD_HEIGHT = 136 -- short windows (a landscape phone): no line of detail
local CARD_GAP = 14 -- between cards in a row
local ROW_GAP = 30 -- between rows (the pictures poke over the cards' top edges)
local HEADER_HEIGHT = 60
local NOTICE_SECONDS = 4

-- Card colours (UITheme.CardPalettes keys; a missing key falls back to Blue).
local PASS_PALETTE = "Purple"
local PRODUCT_PALETTE = "Blue"

local giftMode = false
local giftTarget: Player? = nil
local busy = false

-- Paid random items are hidden for players whose region restricts them. The server says so
-- (PaidRandomPolicy); until it has, they count as restricted.
local function paidRandomRestricted(): boolean
	return localPlayer:GetAttribute("PaidRandomItems") ~= "Allowed"
end

-- Shown: items with a real id; in Studio, every item. Never a paid random item the player can't buy.
local function shown(entry): boolean
	if MonetizationConfig.IsPaidRandom(entry) and paidRandomRestricted() then
		return false
	end
	return MonetizationConfig.IsLive(entry) or IS_STUDIO
end

-- The items of a section that this player is shown.
local function sectionItems(sectionId: string): { { entry: any, isPass: boolean } }
	local items = {}
	-- (a pass goes in "Passes" unless it names its own section: Lucky Ice in "Luck", first, before the products)
	for _, pass in MonetizationConfig.Passes do
		if (pass.Tab or "Passes") == sectionId and shown(pass) then
			table.insert(items, { entry = pass, isPass = true })
		end
	end
	for _, product in MonetizationConfig.Products do
		if product.Tab == sectionId and shown(product) then
			table.insert(items, { entry = product, isPass = false })
		end
	end
	return items
end

local refresh, say, window, oddsPanel
local tabs, giftToggle, giftRow, list, feedback, setFeedback, infoPanel, infoText
local listWidth = 0
local compact = false -- a short window: smaller cards and headers
local sectionTop = {} -- [section id] = its header's y in the page

local function layout(width: number, height: number)
	tabs.frame.Position, tabs.frame.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(width - 160, 54)
	-- (the jump tabs share the strip on a narrow window: a phone beside the menu)
	local tabCount = #MonetizationConfig.Shop.Tabs
	local tabWidth = math.min(140, math.floor((width - 160 - 8 - 8 * (tabCount - 1)) / tabCount))
	for _, button in tabs.buttons do
		button.Size = UDim2.new(0, tabWidth, 1, -8)
	end
	giftToggle.Position, giftToggle.Size = UDim2.fromOffset(width - 150, 3), UDim2.fromOffset(150, 48)
	giftRow.Position, giftRow.Size = UDim2.fromOffset(0, 60), UDim2.fromOffset(width, 48)
	local top = if giftMode then 112 else 60
	list.Position, list.Size = UDim2.fromOffset(0, top), UDim2.fromOffset(width, math.max(100, height - top - 8))
	infoPanel.Position, infoPanel.Size = UDim2.fromOffset(20, top + 10), UDim2.fromOffset(math.max(200, width - 40), math.max(100, height - top - 52))
	if oddsPanel then
		oddsPanel.Layout()
	end
	feedback.Position = UDim2.fromOffset(width / 2, height - feedback.Size.Y.Offset / 2)
	-- The cards are laid out for the page's size: a new width (or a short window) rebuilds them.
	local short = height < 420
	if width ~= listWidth or short ~= compact then
		listWidth, compact = width, short
		if window and window.IsOpen() then
			task.defer(refresh)
		end
	end
end

window = ShowcaseKit.Window("ShopWindow", "Shop", {
	look = "Panel",
	cornerIcon = UIKit.IconImage("Shop"),
	width = 900,
	height = 620,
	onLayout = layout,
	onOpen = function()
		say("")
		refresh()
		visitRemote:FireServer("Open", "Robux") -- (analytics only: the shop funnel's visits)
	end,
	onClose = function()
		infoPanel.Visible = false
		oddsPanel.Hide()
		visitRemote:FireServer("Close", "Robux")
	end,
})
local content = window.content

-- The page's CanvasPosition is in screen pixels; everything else here is in menu units.
local function pageScale(): number
	local scale = window.panel:FindFirstChildOfClass("UIScale")
	return if scale and scale.Scale > 0 then scale.Scale else 1
end
local function scrollTo(unitsY: number)
	list.CanvasPosition = Vector2.new(0, math.max(0, unitsY) * pageScale())
end

-- The jump buttons: each scrolls the page to its section.
tabs = UIKit.Tabs(content, MonetizationConfig.Shop.Tabs, function(id)
	if sectionTop[id] then
		scrollTo(sectionTop[id])
	end
end, 140)
for _, tab in MonetizationConfig.Shop.Tabs do
	UIKit.SetButton(tabs.buttons[tab.Id], UIKit.TitleCase(tab.Name))
end

giftToggle = UIKit.Button(content, "GiftToggle", "Gift: Off", "Done", 24)

-- The gift row: who the products are for (players in this server).
giftRow = Instance.new("ScrollingFrame")
giftRow.Name = "GiftRow"
giftRow.BackgroundTransparency = 1
giftRow.BorderSizePixel = 0
giftRow.ScrollBarThickness = 4
giftRow.ScrollingDirection = Enum.ScrollingDirection.X
giftRow.Selectable = false -- (a gamepad selects the players' buttons, not the row)
giftRow.AutomaticCanvasSize = Enum.AutomaticSize.X
giftRow.CanvasSize = UDim2.new()
giftRow.Visible = false
giftRow.Parent = content
local giftLayout = Instance.new("UIListLayout")
giftLayout.FillDirection = Enum.FillDirection.Horizontal
giftLayout.Padding = UDim.new(0, 8)
giftLayout.SortOrder = Enum.SortOrder.LayoutOrder
giftLayout.VerticalAlignment = Enum.VerticalAlignment.Center
giftLayout.Parent = giftRow

-- The page: sections and cards placed by hand (no layout object), straight on the dark window.
list = UIKit.Scroll(content, "List")
list.BackgroundTransparency = 1
list.ScrollBarThickness = 10
list.AutomaticCanvasSize = Enum.AutomaticSize.None
local listLayout = list:FindFirstChildOfClass("UIListLayout")
if listLayout then
	listLayout:Destroy()
end
local listStroke = list:FindFirstChildOfClass("UIStroke")
if listStroke then
	listStroke.Enabled = false
end

-- The INFO panel of a paid random item: its description and every chance, over the page.
infoPanel = ShowcaseKit.Panel(content, "InfoPanel")
infoPanel.Visible = false
infoPanel.ZIndex = 20
-- (in a scroll: a paid random item's chances and a luck boost's odds run long)
local infoScroll = UIKit.Scroll(infoPanel, "TextScroll")
infoScroll.BackgroundTransparency = 1
infoScroll.Selectable = true -- (nothing to press in it: a gamepad selects it to scroll)
infoScroll.Position, infoScroll.Size = UDim2.new(0, 14, 0, 12), UDim2.new(1, -28, 1, -80)
infoScroll.ZIndex = 21
local infoStroke = infoScroll:FindFirstChildOfClass("UIStroke")
if infoStroke then
	infoStroke.Enabled = false
end
infoScroll.AutomaticCanvasSize = Enum.AutomaticSize.None
infoText = UIKit.Label(infoScroll, "Text", "", 22, nil, true)
infoText.Size = UDim2.new(1, -16, 0, 100)
infoText.TextYAlignment = Enum.TextYAlignment.Top
infoText.ZIndex = 21
-- (sized from its measured text: an AutomaticSize label in the scroll stayed one screen tall, so the odds below were cut)
local TextService = game:GetService("TextService")
local function fitInfo()
	local width = math.max(100, infoText.AbsoluteSize.X / pageScale())
	local params = Instance.new("GetTextBoundsParams")
	params.Text, params.Font, params.Size, params.Width = infoText.Text, infoText.FontFace, infoText.TextSize, width
	local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
	local height = if ok then bounds.Y + 24 else 2000
	infoText.Size = UDim2.new(1, -16, 0, height)
	infoScroll.CanvasSize = UDim2.fromOffset(0, height + 20)
end
local infoClose = UIKit.Button(infoPanel, "CloseInfo", "CLOSE", "Done", 22)
infoClose.Position, infoClose.Size = UDim2.new(1, -150, 1, -60), UDim2.fromOffset(130, 46)
infoClose.ZIndex = 21
infoClose.Activated:Connect(function()
	infoPanel.Visible = false
end)

-- The odds panel (OddsPanel): a luck boost's ODDS and a Mythic Block's INFO, over the whole window (its own title and X).
oddsPanel = OddsPanel.new(window.panel)

-- the feedback: a pill at the bottom (green: done; red: refused; blue: anything else), over the page
feedback, setFeedback = ShowcaseKit.Pill(content, "Feedback", 20)
feedback.AnchorPoint = Vector2.new(0.5, 0.5)
feedback.ZIndex = 15

function say(text: string, color: Color3?)
	setFeedback(text, if color == Colors.Good then "Green" elseif color == Colors.Error then "Red" else "Blue")
end

-- The jump button of the section the page is scrolled to lights up.
local function updateJump()
	local current, best = nil, -math.huge
	for id, y in sectionTop do
		if y <= list.CanvasPosition.Y / pageScale() + 40 and y > best then
			current, best = id, y
		end
	end
	if current and tabs.selected ~= current then
		tabs.Select(current)
	end
end
list:GetPropertyChangedSignal("CanvasPosition"):Connect(updateJump)

-- Cards ------------------------------------------------------------------------------------------

-- This player's luck now and with a luck boost (the LuckSources attribute, LuckService), on their current layer.
local function luckNowAndWith(entry)
	local ok, list = pcall(HttpService.JSONDecode, HttpService, localPlayer:GetAttribute("LuckSources") or "[]")
	list = if ok and type(list) == "table" then list else {}
	local source, bonus = LuckRules.ItemSource(entry)
	local now = LuckRules.Multiplier(list)
	return now, if source then LuckRules.WithItem(list, source, bonus) else now
end

local function currentLayer()
	local data = ClientState.Data()
	local level = localPlayer:GetAttribute("BlockLevel") or 1
	return LayerConfig.LayerForLevel(level, if data then data.MaxLayerOpened or LayerConfig.FloorLayer else LayerConfig.FloorLayer)
end

-- A paid random item's odds, in the odds panel (OddsPanel): a luck boost's this layer's odds now and with it, a Mythic
-- Block's fixed odds. Everything else's INFO is its sentence (the info panel).
local function showOdds(entry, opener)
	infoPanel.Visible = false
	local lines = {}
	local sections
	if MonetizationConfig.IsLuckBoost(entry) then
		-- a luck boost: its effect in numbers before purchase, on this layer
		local _, bonus = LuckRules.ItemSource(entry)
		local now, with = luckNowAndWith(entry)
		local layer = currentLayer()
		table.insert(lines, LuckRules.ItemLabel(bonus))
		if entry.Description then
			table.insert(lines, entry.Description)
		end
		local yours = `Your luck: {LuckRules.MultiplierText(now)} now, {LuckRules.MultiplierText(with)} with it.`
		if with <= now + 1e-9 then
			local owned = localPlayer:GetAttribute("Owns_" .. entry.Key) == true
			yours ..= if owned then " (You own it: its luck is already in your odds.)"
				else " (You already have this boost: another one adds time, not more luck.)"
		end
		table.insert(lines, yours)
		table.insert(lines, `{layer.Name}: the odds of every normal block (not Mythic or Present Blocks).`)
		local pityNote = LuckOdds.PityNote() -- (the pity's promise: an Epic or better at least every 50 rescues)
		if pityNote then
			table.insert(lines, pityNote)
		end
		sections = LuckOdds.Sections(layer, now, with)
	else
		if entry.Description then
			table.insert(lines, entry.Description)
		end
		table.insert(lines, "Every block rolls its rarity, then a variant and a cosmetic title on top (no luck).")
		sections = LuckOdds.FixedSections(entry.Odds)
	end
	oddsPanel.Show({ Title = `{entry.Name} odds`, Lines = lines, Sections = sections, Note = LuckOdds.NOTE }, opener)
	visitRemote:FireServer("Info", "Robux", entry.Key)
end

local function showInfo(entry)
	local lines = { entry.Name, "" }
	if entry.Description then
		table.insert(lines, entry.Description)
	end
	infoText.Text = table.concat(lines, "\n")
	infoScroll.CanvasPosition = Vector2.zero
	infoPanel.Visible = true
	task.spawn(fitInfo)
	visitRemote:FireServer("Info", "Robux", entry.Key)
end

local function clearPage()
	table.clear(sectionTop)
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function send(action: string, key: string, recipient: number?)
	if busy then
		return
	end
	busy = true
	say("...")
	local ok, reply = pcall(function()
		return remote:InvokeServer(action, key, recipient)
	end)
	busy = false
	if not ok or type(reply) ~= "table" then
		say("The shop didn't answer. Try again.", Colors.Error)
	elseif reply.ok then
		say(reply.message or "", Colors.Good)
	else
		say(reply.message or "You can't buy that right now.", Colors.Error)
		UIKit.PlaySound("Invalid")
	end
end

-- One colour card at (x, y) in the page, picture first: the item's icon (poking over the top), its name, a big badge
-- saying what it does, INFO (its sentence, and the chances of a paid random item), and the buy button.
local function card(entry, isPass: boolean, x: number, y: number, width: number, height: number)
	local paletteName = if isPass then PASS_PALETTE else PRODUCT_PALETTE
	local box = ShowcaseKit.Card(list, entry.Key, paletteName)
	box.Position, box.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(width, height)
	ShowcaseKit.ChunkyCard(box)

	local textX = 16
	local image = UIKit.Theme.ShopIcons[entry.Key] or entry.Icon
	if type(image) == "string" and image ~= "" then
		local pictureSize = math.floor(math.min(height + 30, width * 0.4))
		local picture = ShowcaseKit.CardPicture(box, image)
		picture.Position, picture.Size = UDim2.fromOffset(-8, -24), UDim2.fromOffset(pictureSize, pictureSize)
		picture.Rotation = -6
		UIKit.Corner(picture, math.floor(pictureSize * 0.18))
		textX = pictureSize - 2
	end
	local textWidth = width - textX - 14
	local title = ShowcaseKit.CardTitle(box, entry.Name, paletteName)
	local badgeText = MonetizationConfig.Shop.Badges[entry.Key]
	if MonetizationConfig.IsLuckBoost(entry) then
		-- (never just "x2 luck": the rarities get its square root)
		local _, bonus = LuckRules.ItemSource(entry)
		badgeText = LuckRules.ItemBadge(bonus) -- (its time is in its INFO: two lines stay readable on a phone)
	end
	local badge = UIKit.Label(box, "Badge", badgeText or "", 60, UIKit.Colors.Gold)
	badge.TextXAlignment = Enum.TextXAlignment.Left
	badge.TextScaled = true
	badge.Rotation = -3
	badge.ZIndex = 6
	badge.Outline.Thickness = 5
	local badgeLimit = Instance.new("UITextSizeConstraint")
	badgeLimit.MinTextSize, badgeLimit.MaxTextSize = 14, 60
	badgeLimit.Parent = badge
	badge.Visible = badgeText ~= nil
	if compact then
		-- a short card: the name and the badge share the top line
		-- (a luck boost, one card a row: its name a narrower share, its two-line badge a wider one)
		local nameShare = if MonetizationConfig.IsLuckBoost(entry) then 0.4 else 0.52
		title.Position, title.Size = UDim2.fromOffset(textX, 6), UDim2.fromOffset(math.floor(textWidth * nameShare), 46)
		badge.Position = UDim2.fromOffset(textX + math.floor(textWidth * (nameShare + 0.03)), 2)
		badge.Size = UDim2.fromOffset(math.floor(textWidth * (0.97 - nameShare)), 52)
	else
		title.Position, title.Size = UDim2.fromOffset(textX, 8), UDim2.fromOffset(textWidth, 34)
		badge.Position, badge.Size = UDim2.fromOffset(textX + 2, 42), UDim2.fromOffset(textWidth - 4, height - 42 - 74)
	end

	-- the bottom row: [ODDS or INFO] [ price ]: a luck boost's ODDS (the dice: its odds now and with it), a Mythic Block's
	-- INFO (its odds), both in the odds panel one tap from the buy button; anything else's INFO is its sentence
	local rowY = height - 12 - 54
	local info
	if MonetizationConfig.IsLuckBoost(entry) then
		info = OddsPanel.Button(box)
		info.Position, info.Size = UDim2.fromOffset(textX, rowY + 4), UDim2.fromOffset(116, 48)
	else
		info = ShowcaseKit.InfoButton(box)
		info.Position, info.Size = UDim2.fromOffset(textX, rowY + 4), UDim2.fromOffset(108, 48)
	end
	info.ZIndex = 6
	info:SetAttribute("NotChunky", true) -- (INFO and ODDS keep their own look exactly)
	info.Activated:Connect(function()
		if MonetizationConfig.IsPaidRandom(entry) then
			showOdds(entry, info)
		else
			showInfo(entry)
		end
	end)
	local buyX = textX + info.Size.X.Offset + 10
	local button, setPrice = ShowcaseKit.BuyButton(box)
	button.Position, button.Size = UDim2.fromOffset(buyX, rowY), UDim2.fromOffset(width - buyX - 14, 56)
	button.ZIndex = 6

	local gifting = giftMode
	-- a pass: owned by you, or (gifting) by the player it would go to (player attributes replicate to all)
	local owner = if gifting then giftTarget else localPlayer
	local owned = isPass and owner ~= nil and owner:GetAttribute("Owns_" .. entry.Key) == true
	local live = if gifting then MonetizationConfig.IsGiftLive(entry) else MonetizationConfig.IsLive(entry)
	if owned then
		-- (a short card: its buy button says OWNED, and the sticker would cover the badge's honest label)
		if not compact then
			ShowcaseKit.Sticker(box, if gifting then "THEY OWN IT" else "OWNED", "Gold")
		end
	elseif not live then
		ShowcaseKit.Sticker(box, "NO ID YET", "Locked") -- (Studio only: live games never show these)
	end

	local function showPrice(price: number?)
		if button.Parent then
			local text = PriceCache.Text(price)
			setPrice("Buy", if gifting and giftTarget then `GIFT {text}` else text, true)
		end
	end
	if owned then
		setPrice("Gold", "OWNED")
	elseif gifting and not live and not IS_STUDIO then
		setPrice("Done", "NO GIFTING")
	else
		-- this player's own price from Roblox (a gift is always a developer product, a pass's own purchase a game pass)
		PriceCache.Watch(entry, if gifting then "Gift" elseif isPass then "Pass" else "Product", showPrice)
	end

	button.Activated:Connect(function()
		if owned then
			say(if gifting and owner then `{owner.DisplayName} already has {entry.Name}.` else `You already own {entry.Name}.`)
		elseif isPass and not giftMode then
			send("BuyPass", entry.Key)
		elseif giftMode then
			if not giftTarget or giftTarget.Parent ~= Players then
				say("Pick who the gift is for first.", Colors.Error)
			else
				send("Gift", entry.Key, giftTarget.UserId)
			end
		else
			send("Buy", entry.Key)
		end
	end)
end

-- The gift row ---------------------------------------------------------------------------------

local function refreshGiftRow()
	for _, child in giftRow:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	if giftTarget and giftTarget.Parent ~= Players then
		giftTarget = nil
	end
	local label = UIKit.Label(giftRow, "GiftTo", "Gift to:", 22)
	label.LayoutOrder = 0
	label.Size = UDim2.fromOffset(100, 40)
	local others = 0
	for order, player in Players:GetPlayers() do
		if player ~= localPlayer then
			others += 1
			local button = UIKit.Button(giftRow, "Player_" .. player.UserId, player.DisplayName, if player == giftTarget then "Gift" else "Done", 22)
			button.LayoutOrder = order
			button.Size = UDim2.fromOffset(160, 42)
			button.Activated:Connect(function()
				giftTarget = player
				refresh()
			end)
		end
	end
	if others == 0 then
		local none = UIKit.Label(giftRow, "Nobody", "No one else is in this server yet", 20, Colors.Muted)
		none.LayoutOrder = 1
		none.Size = UDim2.fromOffset(360, 40)
	end
end

-- Drawing ------------------------------------------------------------------------------------------

function refresh()
	UIKit.SetButton(giftToggle, if giftMode then "Gift: On" else "Gift: Off", if giftMode then "Gift" else "Done")
	giftRow.Visible = giftMode
	if giftMode then
		refreshGiftRow()
	end
	window.Layout()
	local keepScroll = list.CanvasPosition

	clearPage()
	-- Wide pages get two cards a row; phones one.
	local inner = listWidth - 26 -- the page's padding and scroll bar
	local columns = if inner >= 680 then 2 else 1
	local cardWidth = math.floor((inner - (columns - 1) * CARD_GAP) / columns)
	local cardHeight = if compact then COMPACT_CARD_HEIGHT else CARD_HEIGHT
	local headerHeight = if compact then 46 else HEADER_HEIGHT
	local y, any = 0, false
	for _, tab in MonetizationConfig.Shop.Tabs do
		local items = sectionItems(tab.Id)
		local jump = tabs.buttons[tab.Id]
		if jump then
			jump.Visible = #items > 0
		end
		if #items > 0 then
			any = true
			sectionTop[tab.Id] = y
			local header = ShowcaseKit.SectionHeader(list, UIKit.TitleCase(tab.Name))
			header.Position, header.Size = UDim2.fromOffset(0, y), UDim2.fromOffset(inner, headerHeight - 8)
			y += headerHeight + 18 -- (room for the first row's pictures)
			-- (a short window: luck boosts one a row, so their two-line honest badge reads at 13.5 px)
			local luckSection = false
			for _, item in items do
				luckSection = luckSection or MonetizationConfig.IsLuckBoost(item.entry)
			end
			local sectionColumns = if compact and luckSection then 1 else columns
			local sectionWidth = math.floor((inner - (sectionColumns - 1) * CARD_GAP) / sectionColumns)
			for index, item in items do
				local column = (index - 1) % sectionColumns
				local row = (index - 1) // sectionColumns
				card(item.entry, item.isPass, column * (sectionWidth + CARD_GAP), y + row * (cardHeight + ROW_GAP), sectionWidth, cardHeight)
			end
			y += math.ceil(#items / sectionColumns) * (cardHeight + ROW_GAP) + 4
		end
	end
	giftToggle.Visible = any
	if not any then
		local empty = UIKit.Label(list, "Empty", "Nothing for sale yet.", 30, Colors.Muted)
		empty.TextXAlignment = Enum.TextXAlignment.Center
		empty.Position, empty.Size = UDim2.fromOffset(0, 40), UDim2.fromOffset(inner, 60)
		y = 120
	end
	list.CanvasSize = UDim2.fromOffset(0, y + 10)
	list.CanvasPosition = keepScroll
	updateJump()
end

giftToggle.Activated:Connect(function()
	giftMode = not giftMode
	say(if giftMode then "Gifts: pick a player, then a product." else "")
	refresh()
end)
for _, pass in MonetizationConfig.Passes do
	localPlayer:GetAttributeChangedSignal("Owns_" .. pass.Key):Connect(function()
		if window.IsOpen() then
			refresh()
		end
	end)
end
local function playersChanged()
	if window.IsOpen() and giftMode then
		refresh()
	end
end
Players.PlayerAdded:Connect(playersChanged)
Players.PlayerRemoving:Connect(function(player)
	if player == giftTarget then
		giftTarget = nil
	end
	task.defer(playersChanged)
end)
localPlayer:GetAttributeChangedSignal("PaidRandomItems"):Connect(function()
	if window.IsOpen() then
		refresh()
	end
end)

-- Purchase notices -----------------------------------------------------------------------------

local _, noticeRoot = UIKit.Screen("PurchaseNotices", 40)
-- a green pill with the tick (a gift: the present) in the lower middle, just above the HUD's PLOT button: clear of the
-- counter, any window's title and tabs, and a phone's thumbstick and jump button; shrunk to fit a small screen
local noticeHolder = Instance.new("Frame")
noticeHolder.Name = "NoticeHolder"
noticeHolder.BackgroundTransparency = 1
noticeHolder.AnchorPoint = Vector2.new(0.5, 1)
noticeHolder.Size = UDim2.fromOffset(0, 0)
noticeHolder.Parent = noticeRoot
local noticeScale = Instance.new("UIScale")
noticeScale.Parent = noticeHolder
local banner, setBanner = ShowcaseKit.Pill(noticeHolder, "Notice", 26, "Tick")
banner.AnchorPoint = Vector2.new(0.5, 1)
banner.Position = UDim2.fromScale(0.5, 1)
local function placeNotice()
	local bottom = noticeRoot.AbsoluteSize.Y * 0.8
	local hud = localPlayer.PlayerGui:FindFirstChild("HUD")
	local plot = hud and hud:FindFirstChild("PlotHolder", true)
	if plot and plot:IsA("GuiObject") and plot.Visible and plot.AbsoluteSize.Y > 0 then
		bottom = math.min(bottom, plot.AbsolutePosition.Y - noticeRoot.AbsolutePosition.Y - 8)
	end
	noticeHolder.Position = UDim2.fromOffset(noticeRoot.AbsoluteSize.X / 2, bottom)
	local scale = UIKit.HudPx()
	noticeScale.Scale = scale
	local natural = banner.AbsoluteSize.X / math.max(scale, 0.01)
	if natural * scale > noticeRoot.AbsoluteSize.X - 24 then
		noticeScale.Scale = (noticeRoot.AbsoluteSize.X - 24) / natural
	end
end
local noticeCount = 0
local NOTICE_PICTURE = { Purchased = "Tick", GiftSent = "Advent", GiftReceived = "Advent", PassOwned = "Tick" } -- (Advent: a present)
local NOTICE_TEXT = {
	Purchased = function(item, other)
		return `Thanks! You got {other or item}.`
	end,
	GiftSent = function(item, other)
		return `Your {item} gift is on its way to {other}.`
	end,
	GiftReceived = function(item, other)
		return `{other} sent you {item}!`
	end,
	PassOwned = function(item)
		return `You own {item} now!`
	end,
}

noticeRemote.OnClientEvent:Connect(function(payload)
	local format = type(payload) == "table" and NOTICE_TEXT[payload.Kind]
	if not format then
		return
	end
	local text = format(tostring(payload.Item or ""), if payload.Other ~= nil then tostring(payload.Other) else nil)
	if window.IsOpen() then
		say(text, Colors.Good)
		return
	end
	noticeCount += 1
	local mine = noticeCount
	ShowcaseKit.SetPicture(banner:FindFirstChild("Picture") :: ImageLabel, NOTICE_PICTURE[payload.Kind] or "Tick")
	setBanner(text, "Green")
	placeNotice()
	task.defer(placeNotice) -- (the pill's width once its text is laid out)
	task.delay(NOTICE_SECONDS, function()
		if noticeCount == mine then
			setBanner(nil)
		end
	end)
end)

UIKit.MenuButton("Shop").Activated:Connect(window.Toggle)
