-- The Pets panel (docs/GAME_DESIGN.md, "Pets" and "Screens"; its look: store-assets/visual-review/ui-redesign/pets/
-- SPEC.md): the equipped slots on top (locked slots show what opens them: a rebirth rank's badge or a pass's picture),
-- the summary pills (slots filled, the pets' breaking bonus, the pet count), the inventory grid (best first, each with
-- its 3D picture, rarity and bonus), Equip Best, and for the picked pet: equip/unequip, combine 5 into a Golden one,
-- lock (a locked pet can't be deleted or combined away), delete. With no pet picked, the delete button opens "Delete all
-- below <rarity>" (skips locked, equipped and Golden pets; asks to confirm). Every action is a request (PetRequest); the
-- server checks ownership, slots and counts. The pet count's pill turns amber from CreatureConfig.Pets.WarnAt pets, and
-- red ("Too many pets!") while over the inventory size. A "Golden ready" sticker sits on the first card of any pet with
-- five copies that could combine (PetRules.GoldenReady).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local PetRules = require(ReplicatedStorage.PetRules)
local VariantConfig = require(ReplicatedStorage.VariantConfig)
local VariantRules = require(ReplicatedStorage.VariantRules)
local TitleRules = require(ReplicatedStorage.TitleRules)
local RebirthConfig = require(ReplicatedStorage.RebirthConfig)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)
local ClientState = require(script.Parent.ClientState)
local PetViewport = require(script.Parent.PetViewport)
local PriceCache = require(script.Parent:WaitForChild("PriceCache"))

local remote = ReplicatedStorage:WaitForChild("PetRequest") :: RemoteFunction
local player = Players.LocalPlayer
local Colors = UIKit.Colors
local OUTLINE = UITheme.Panel.Colours.Outline

local LIP = UITheme.Panel.Tile.Lip + 1 -- (each card's cell holds the card and its hard lip under it: ShowcaseKit.CardCell)
local PetCard = UITheme.PetCard -- (each pet's card in its rarity's colour)
-- A PC: the slots in a row with the sort and filter buttons stacked at its right, the summary pills in a row under
-- them, the grid, the actions along the bottom.
local TILE = 150
local CARD_TEXT = 56 -- a card's name (two lines) and bonus under its picture
local SLOT, SLOT_GAP = 92, 10
local SIDE = 150 -- the sort and filter buttons' width
local BUTTON = 60 -- the actions' height
local PILL = 46 -- the summary pills' height
-- A short window (a landscape phone): the slots with the sort and filter buttons beside them on the top row, the
-- summary pills in a row under them, the grid across the whole width (four cards on an 844x390 phone), the actions
-- along the bottom. A card's name takes one line over its picture's foot, so the picture stays big enough to tell the
-- pets apart.
local SHORT = 360
local SHORT_SLOT, SHORT_SLOT_GAP = 56, 6 -- (the most: smaller when the row is narrower)
local SHORT_SORT, SHORT_ROW_GAP = 118, 6 -- the sort and filter buttons' width, side by side
local SHORT_ROW = 34 -- the sort and filter buttons' and the pills' height
local SHORT_BUTTON = 44
local SHORT_TILE = 168 -- (a phone's card at least this wide, so its name and bonus read at 13.5 px or more: the row's
-- cards share the width; four on an 844x390 phone, three on a 667x375 one)
local SHORT_CARD_TEXT = 34 -- a card's bonus under its picture (its one-line name lies over the picture's foot)
-- On a phone, the card's text is never smaller than this, in screen pixels: a UITextSizeConstraint's sizes are the
-- pixels drawn, after the window's UIScale (an 18 here drew 18 px and pushed a name's second word out of its box).
local MIN_TEXT = 13.5
local MESSAGE_SECONDS = 3
local textLimits = {} -- every card's name and bonus UITextSizeConstraint: their minimum follows the layout
local slotSize = SLOT
local shortLayout = false

local CLEANUP_RARITIES = { "Uncommon", "Rare", "Epic", "Legendary", "Mythic" } -- "delete all below" choices

local selected = nil -- a pet uid
local slotsRow, slotLayout, summary, summaryLayout, grid, gridLayout, actions
local equippedPill, setEquipped, bonusPill, setBonusPill, countPill, setCount
local feedback, setFeedback
local equipButton, combineButton, lockButton, deleteButton, bestButton
local cleanup, cleanupTitle, cleanupBin, cleanupButtons, cleanupCancel = nil, nil, nil, {}, nil
-- the variant filter (VariantRules): every pet, only variants, only the protected ones (Crystal and up)
local FILTERS = {
	{ Name = "All", Test = function(_) return true end },
	{ Name = "Variants", Test = function(pet) return VariantRules.IdOf(pet.Variant) ~= "Normal" end },
	{ Name = "Crystal+", Test = function(pet) return VariantRules.Protected(pet.Variant) end },
	{ Name = "Titles+", Test = function(pet) return TitleRules.Protected(pet.Title) end }, -- (a Rare title and up)
}
-- the order: best bonus first, or the rarest title first (then the best bonus)
local sortByTitle = false
local sortButton
local filterIndex = 1
local filterButton
local function matchesFilter(pet): boolean
	return FILTERS[filterIndex].Test(pet)
end
local cleanupPick = nil -- the rarity picked once in the cleanup panel (a second press deletes)
local tiles = {} -- [uid] = { cell, card, view, name, holder, ... }
local slotCells = {} -- [index] = the slot's cell (kept; only its card's "Shows" frame is rebuilt)
local slotCards = {} -- [index] = the slot's card
local slotKeys = {} -- [index] = what the slot shows now ("pet:<uid>:<look>", "lock:<key>", "empty")
local refresh -- (below; a layout change between the phone and the PC layouts redraws the window)

-- The window's scale on screen: every UIScale above a GUI object (screen pixels per window unit).
local function scaleOf(item: Instance): number
	local scale, node = 1, item
	while node and not node:IsA("ScreenGui") do
		local uiScale = node:FindFirstChildWhichIsA("UIScale")
		if uiScale then
			scale *= uiScale.Scale
		end
		node = node.Parent
	end
	return scale
end

-- A card's picture, name, bonus and title sticker: on a PC the name (two lines) and the bonus under the picture; on a
-- phone the name on one line over the picture's foot and the bonus under it.
local function placeCard(tile)
	local text = if shortLayout then SHORT_CARD_TEXT else CARD_TEXT + 22 -- (the room under the picture)
	tile.holder.Size = UDim2.new(1, -16, 1, -text)
	local nameTop = -74
	if shortLayout then
		-- one line, or two when the name doesn't fit the card at the phone's smallest size (three cards a row on a
		-- 667x375 phone: "Woolly Mammoth Calf")
		-- (measured in screen pixels: the name's room in window units times the window's scale)
		local room = (gridLayout.CellSize.X.Offset - 24) * scaleOf(tile.card)
		local wide = TextService:GetTextSize(tile.name.Text, MIN_TEXT, tile.name.Font, Vector2.new(1e4, 1e4)).X
		local nameHeight = if wide > room then 42 else 24
		nameTop = -26 - nameHeight
		tile.name.Position, tile.name.Size = UDim2.new(0, 6, 1, nameTop), UDim2.new(1, -12, 0, nameHeight)
		tile.bonus.Position, tile.bonus.Size = UDim2.new(0, 4, 1, -26), UDim2.new(1, -8, 0, 22)
	else
		tile.name.Position, tile.name.Size = UDim2.new(0, 6, 1, -74), UDim2.new(1, -12, 0, 46)
		tile.bonus.Position, tile.bonus.Size = UDim2.new(0, 4, 1, -28), UDim2.new(1, -8, 0, 24)
	end
	if tile.sticker then
		tile.sticker.Position = UDim2.new(0.5, 0, 1, nameTop - 2)
	end
end

local window = ShowcaseKit.Window("PetsWindow", "Pets", {
	look = "Panel",
	cornerIcon = UIKit.IconImage("Pets"),
	width = 960,
	height = 660,
	onLayout = function(width, height)
		local short = height < SHORT
		if short ~= shortLayout and refresh then
			task.defer(refresh) -- (the locked slots' captions and the summary follow the layout)
		end
		shortLayout = short
		for index = #textLimits, 1, -1 do
			local limit = textLimits[index]
			if limit.Parent then
				limit.MinTextSize = if short then MIN_TEXT else 1
			else
				table.remove(textLimits, index) -- (its card is gone)
			end
		end
		local buttonHeight = if short then SHORT_BUTTON else BUTTON
		local actionsTop = height - buttonHeight - 4
		actions.Position, actions.Size = UDim2.fromOffset(0, actionsTop), UDim2.fromOffset(width, buttonHeight + 4)
		local buttonWidth = (width - 40) / 5
		for i, button in { bestButton, equipButton, combineButton, lockButton, deleteButton } do
			button.Position = UDim2.fromOffset((i - 1) * (buttonWidth + 10), 0)
			button.Size = UDim2.fromOffset(buttonWidth, buttonHeight)
		end

		local gap, left, rowWidth
		if short then
			-- the top row: the slots (as big as fit, at most SHORT_SLOT), then sort and filter side by side
			rowWidth = width - 2 * SHORT_SORT - SHORT_ROW_GAP - 12
			gap = SHORT_SLOT_GAP
			slotSize = math.min(SHORT_SLOT, math.floor((rowWidth + gap) / CreatureConfig.Pets.MaxEquipSlots) - gap)
		else
			gap = SLOT_GAP
			slotSize = SLOT
		end
		local slotsWidth = CreatureConfig.Pets.MaxEquipSlots * (slotSize + gap) - gap
		local rowHeight = slotSize + LIP
		slotLayout.Padding = UDim.new(0, gap)
		for _, cell in slotCells do
			cell.Size = UDim2.fromOffset(slotSize, rowHeight)
		end
		local gridTop
		if short then
			-- the slots, sort and filter centred together on the top row
			local groupWidth = slotsWidth + 12 + 2 * SHORT_SORT + SHORT_ROW_GAP
			left = math.max(0, math.floor((width - groupWidth) / 2))
			slotsRow.Position, slotsRow.Size = UDim2.fromOffset(left, 0), UDim2.fromOffset(slotsWidth, rowHeight)
			local buttonsX = left + slotsWidth + 12
			local buttonsY = math.floor((rowHeight - LIP - SHORT_ROW) / 2)
			sortButton.Position, sortButton.Size = UDim2.fromOffset(buttonsX, buttonsY), UDim2.fromOffset(SHORT_SORT, SHORT_ROW)
			filterButton.Position, filterButton.Size = UDim2.fromOffset(buttonsX + SHORT_SORT + SHORT_ROW_GAP, buttonsY), sortButton.Size
			-- the summary pills in a row under it
			summaryLayout.FillDirection = Enum.FillDirection.Horizontal
			summaryLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			summaryLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			summaryLayout.Padding = UDim.new(0, 10)
			local pillsTop = rowHeight + 4
			summary.Position, summary.Size = UDim2.fromOffset(0, pillsTop), UDim2.fromOffset(width, SHORT_ROW)
			for _, pill in { equippedPill, bonusPill, countPill } do
				ShowcaseKit.FitPill(pill, SHORT_ROW)
			end
			-- the grid across the whole width
			gridTop = pillsTop + SHORT_ROW + 6
			grid.Position, grid.Size = UDim2.fromOffset(0, gridTop), UDim2.fromOffset(width, actionsTop - 6 - gridTop)
			-- as many cards of at least SHORT_TILE as fit the row, sharing its width, and no taller than the grid shows
			local pad = gridLayout.CellPadding.X.Offset
			local usable = width - 34 -- (the list's padding, 10 + 16, and its scroll bar)
			local columns = math.max(1, math.floor((usable + pad) / (SHORT_TILE + pad)))
			local tile = math.floor((usable - pad * (columns - 1)) / columns)
			local gridHeight = actionsTop - 6 - gridTop
			gridLayout.CellSize = UDim2.fromOffset(tile, math.max(104, math.min(tile + SHORT_CARD_TEXT + LIP, gridHeight - 22)))
		else
			-- the slots and the stacked sort and filter buttons, centred together; the pills in a row under them
			local groupWidth = slotsWidth + 14 + SIDE
			left = math.max(0, math.floor((width - groupWidth) / 2))
			slotsRow.Position, slotsRow.Size = UDim2.fromOffset(left, 0), UDim2.fromOffset(slotsWidth, rowHeight)
			local half = math.floor((rowHeight - 6) / 2)
			sortButton.Position, sortButton.Size = UDim2.fromOffset(left + slotsWidth + 14, 0), UDim2.fromOffset(SIDE, half)
			filterButton.Position, filterButton.Size = UDim2.fromOffset(left + slotsWidth + 14, half + 6), sortButton.Size
			summaryLayout.FillDirection = Enum.FillDirection.Horizontal
			summaryLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			summaryLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			summaryLayout.Padding = UDim.new(0, 12)
			summary.Position, summary.Size = UDim2.fromOffset(0, rowHeight + 10), UDim2.fromOffset(width, PILL)
			for _, pill in { equippedPill, bonusPill, countPill } do
				ShowcaseKit.FitPill(pill, PILL)
			end
			gridTop = rowHeight + 10 + PILL + 8
			grid.Position, grid.Size = UDim2.fromOffset(0, gridTop), UDim2.fromOffset(width, actionsTop - 8 - gridTop)
			gridLayout.CellSize = UDim2.fromOffset(TILE, TILE + CARD_TEXT + LIP)
		end
		for _, tile in tiles do
			placeCard(tile) -- (after the cards' width: a phone card's name takes two lines when it needs them)
		end
		-- an answer: a pill over the grid's foot, above the actions
		feedback.Position = UDim2.fromOffset(math.floor(width / 2), actionsTop - 10)

		-- "Delete all below": a panel over everything but the actions
		local panelHeight = actionsTop - 8
		cleanup.Position, cleanup.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(width, panelHeight - LIP)
		-- (the rarities in one row on a PC; on a phone in two, 3 and 2, so each name stays big enough to read)
		local count = #CLEANUP_RARITIES
		local perRow = if short then 3 else count
		local rows = math.ceil(count / perRow)
		local titleHeight = if short then 30 else 36
		local rarityHeight = if short then 48 else 84
		local cancelHeight = if short then 40 else 56
		local raritiesHeight = rows * rarityHeight + (rows - 1) * 8
		local blockHeight = titleHeight + 10 + raritiesHeight + 12 + cancelHeight
		local top = math.max(4, math.floor((panelHeight - LIP - blockHeight) / 2))
		-- the bin and the title centred together
		local binSize = math.floor(titleHeight * 1.5)
		local words = TextService:GetTextSize(cleanupTitle.Text, cleanupTitle.TextSize, cleanupTitle.Font, Vector2.new(1e4, 1e4)).X
		local titleLeft = math.floor((width - (binSize + 8 + words)) / 2)
		cleanupBin.Position, cleanupBin.Size = UDim2.fromOffset(titleLeft + binSize / 2, top + titleHeight / 2 - 2), UDim2.fromOffset(binSize, binSize)
		cleanupTitle.TextXAlignment = Enum.TextXAlignment.Left
		cleanupTitle.Position, cleanupTitle.Size = UDim2.fromOffset(titleLeft + binSize + 8, top), UDim2.fromOffset(words + 4, titleHeight)
		local each = math.min(170, (width - 40 - 10 * (perRow - 1)) / perRow)
		for i, button in cleanupButtons do
			local row, column = (i - 1) // perRow, (i - 1) % perRow
			local inRow = math.min(perRow, count - row * perRow)
			local rowLeft = (width - (each * inRow + 10 * (inRow - 1))) / 2
			button.Position = UDim2.fromOffset(rowLeft + column * (each + 10), top + titleHeight + 10 + row * (rarityHeight + 8))
			button.Size = UDim2.fromOffset(each, rarityHeight)
		end
		local cancelWidth = if short then 180 else 220
		cleanupCancel.Position = UDim2.new(0.5, -cancelWidth / 2, 0, top + titleHeight + 10 + raritiesHeight + 12)
		cleanupCancel.Size = UDim2.fromOffset(cancelWidth, cancelHeight)
	end,
})
local content = window.content

slotsRow = Instance.new("Frame")
slotsRow.Name = "Slots"
slotsRow.BackgroundTransparency = 1
slotsRow.Parent = content
slotLayout = Instance.new("UIListLayout")
slotLayout.FillDirection = Enum.FillDirection.Horizontal
slotLayout.SortOrder = Enum.SortOrder.LayoutOrder
slotLayout.Padding = UDim.new(0, SLOT_GAP)
slotLayout.Parent = slotsRow
-- the summary: three pills (the slots filled, the pick and the pets' breaking bonus, the pet count)
summary = Instance.new("Frame")
summary.Name = "Summary"
summary.BackgroundTransparency = 1
summary.Parent = content
summaryLayout = Instance.new("UIListLayout")
summaryLayout.FillDirection = Enum.FillDirection.Horizontal
summaryLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
summaryLayout.VerticalAlignment = Enum.VerticalAlignment.Center
summaryLayout.SortOrder = Enum.SortOrder.LayoutOrder
summaryLayout.Padding = UDim.new(0, 12)
summaryLayout.Parent = summary
equippedPill, setEquipped = ShowcaseKit.Pill(summary, "Equipped", 16, "Tick")
equippedPill.LayoutOrder = 1
bonusPill, setBonusPill = ShowcaseKit.Pill(summary, "Bonus", 16, "Breaking")
bonusPill.LayoutOrder = 2
countPill, setCount = ShowcaseKit.Pill(summary, "Count", 16, "Pets")
countPill.LayoutOrder = 3
-- the pet count's pill: amber from CreatureConfig.Pets.WarnAt pets, red over the inventory size (a new pet that found
-- nothing to make room joined anyway: PetRules.Admit), else blue
local function countKind(count: number): string
	if count > CreatureConfig.Pets.InventorySize then
		return "Red"
	elseif count >= CreatureConfig.Pets.WarnAt then
		return "Amber"
	end
	return "Blue"
end
grid, gridLayout = UIKit.Scroll(content, "Grid", "Grid")
ShowcaseKit.OpenList(grid)
gridLayout.CellSize = UDim2.fromOffset(TILE, TILE + CARD_TEXT + LIP)
actions = Instance.new("Frame")
actions.Name = "Actions"
actions.BackgroundTransparency = 1
actions.Parent = content
bestButton = UIKit.Button(actions, "EquipBest", "Equip Best", "Go", 26)
equipButton = UIKit.Button(actions, "Equip", "Equip", "Neutral", 26)
combineButton = UIKit.Button(actions, "Combine", "Golden (5)", "Gold", 24)
lockButton = UIKit.Button(actions, "Lock", "Lock", "Neutral", 26)
deleteButton = UIKit.Button(actions, "Delete", "Delete", "Locked", 26)
-- an answer from the server: a pill for a moment, green or red
feedback, setFeedback = ShowcaseKit.Pill(content, "Feedback", 20)
feedback.AnchorPoint = Vector2.new(0.5, 1)
feedback.ZIndex = 15
-- the variant filter: all pets, only variants, or only the protected ones (Crystal and up)
filterButton = UIKit.Button(content, "VariantFilter", FILTERS[1].Name, "Neutral", 20)
filterButton.Activated:Connect(function()
	filterIndex = filterIndex % #FILTERS + 1
	refresh()
end)
sortButton = UIKit.Button(content, "TitleSort", "Sort: Best", "Neutral", 20)
sortButton.Activated:Connect(function()
	sortByTitle = not sortByTitle
	refresh()
end)
local messageToken = 0
local function say(text: string, kind: string)
	messageToken += 1
	local token = messageToken
	setFeedback(text, kind)
	task.delay(MESSAGE_SECONDS, function()
		if messageToken == token then
			setFeedback(nil)
		end
	end)
end

-- "Delete all below <rarity>": a panel over the slots, the summary and the grid
cleanup = ShowcaseKit.Card(content, "Cleanup", "Slate")
cleanup.ZIndex = 20
cleanup.Active = true -- (a click on it never reaches what it covers)
ShowcaseKit.ChunkyCard(cleanup)
cleanup.Visible = false
cleanupTitle = UIKit.Label(cleanup, "Title", "Delete every pet below:", 28)
cleanupTitle.TextXAlignment = Enum.TextXAlignment.Center
cleanupTitle.TextTruncate = Enum.TextTruncate.None
cleanupTitle.ZIndex = 21
-- the panel's picture: the bin, just before its title
cleanupBin = ShowcaseKit.Picture(cleanup, "Bin", "Bin")
cleanupBin.ZIndex = 21
for i, rarityId in CLEANUP_RARITIES do
	local button = UIKit.Button(cleanup, rarityId .. "Below", rarityId, "Done", 22)
	button.ZIndex = 21
	cleanupButtons[i] = button
end
cleanupCancel = UIKit.Button(cleanup, "Cancel", "Cancel", "Neutral", 26)
cleanupCancel.ZIndex = 21
-- the cleanup panel shown in place of the slots, the summary, the sort and filter buttons and the grid
local function setCleanup(show: boolean)
	cleanup.Visible = show
	for _, part in { grid, slotsRow, summary, sortButton, filterButton } do
		part.Visible = not show
	end
	cleanupPick = nil
end

-- What opens each locked slot, in order: the rebirth ranks not reached yet (the rank's badge, the Rebirth arrows and the
-- rank), then the passes not owned (the pass's picture, the Robux sign and its price). (Only what's still missing: a
-- player who owns a pass but hasn't reached the ranks has their locked slots opened by the ranks.)
local function slotUnlocks()
	local list = {}
	local rebirths = player:GetAttribute("Rebirths") or 0
	for _, rank in RebirthConfig.Ranks do
		if rank.PetSlot and rebirths < rank.Rank then
			table.insert(list, {
				Key = "Rank" .. rank.Rank,
				Picture = UITheme.Icons["Rank" .. rank.Rank],
				Sign = UITheme.Icons.Rebirth,
				Caption = tostring(rank.Rank),
			})
		end
	end
	for _, pass in MonetizationConfig.Passes do
		for _ = 1, if player:GetAttribute("Owns_" .. pass.Key) == true then 0 else pass.PetSlots or 0 do
			table.insert(list, {
				Key = pass.Key,
				Picture = UITheme.ShopIcons[pass.Key],
				Sign = UITheme.Assets.Robux,
				Pass = pass, -- (its caption: this player's price from Roblox, PriceCache)
				Square = true, -- (a pass's picture is a square with its own background)
			})
		end
	end
	return list
end

-- A locked slot's face: the unlock's picture and, under it, its sign and number ("Rebirth arrows 6", "R$ 399").
local function showUnlock(shows: Frame, unlock)
	local pictureSize = if shortLayout then math.floor(slotSize * 0.56) else 54
	local captionHeight = if shortLayout then 18 else 22
	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.BackgroundTransparency = 1
	picture.Image = unlock.Picture or ""
	picture.ImageColor3 = Color3.fromRGB(205, 212, 226) -- (a little muted: the slot isn't open yet)
	picture.ScaleType = Enum.ScaleType.Fit
	picture.AnchorPoint = Vector2.new(0.5, 0)
	picture.Position, picture.Size = UDim2.new(0.5, 0, 0, if shortLayout then 3 else 6), UDim2.fromOffset(pictureSize, pictureSize)
	picture.ZIndex = 5
	picture.Parent = shows
	if unlock.Square then
		UIKit.Corner(picture, 8)
	end
	local caption = Instance.new("Frame")
	caption.Name = "Caption"
	caption.BackgroundTransparency = 1
	caption.AnchorPoint = Vector2.new(0.5, 1)
	caption.Position, caption.Size = UDim2.new(0.5, 0, 1, -3), UDim2.new(1, -4, 0, captionHeight)
	caption.ZIndex = 5
	caption.Parent = shows
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 2)
	layout.Parent = caption
	local sign = Instance.new("ImageLabel")
	sign.Name = "Sign"
	sign.BackgroundTransparency = 1
	sign.Image = unlock.Sign or ""
	sign.ScaleType = Enum.ScaleType.Fit
	sign.Size = UDim2.fromOffset(captionHeight, captionHeight)
	sign.ZIndex = 5
	sign.Parent = caption
	local label = UIKit.Label(caption, "Text", unlock.Caption or "", 18)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, captionHeight)
	label.TextTruncate = Enum.TextTruncate.None
	label.LayoutOrder = 2
	label.ZIndex = 5
	label.Outline.Color = OUTLINE
	if unlock.Pass then
		PriceCache.Watch(unlock.Pass, "Pass", function(price: number?)
			if label.Parent then
				label.Text = PriceCache.Text(price)
			end
		end)
	end
end

local busy = false
local function request(action, argument)
	if busy then
		return nil
	end
	busy = true
	local ok, reply = pcall(function()
		return remote:InvokeServer(action, argument)
	end)
	busy = false
	if not ok or type(reply) ~= "table" then
		say("The server didn't answer. Try again.", "Red")
		return nil
	end
	if reply.message and reply.message ~= "" then
		say(reply.message, if reply.ok then "Green" else "Red")
	end
	UIKit.PlaySound(if reply.ok then "Equip" else "Invalid")
	return reply
end

local confirmDelete = false
function refresh()
	local data = ClientState.Data()
	if not data or not window.IsOpen() then
		return
	end
	local slots = player:GetAttribute("PetSlots") or 1
	local byUid = {}
	for _, pet in data.Pets do
		byUid[pet.Uid] = pet
	end
	if selected and not byUid[selected] then
		selected = nil
	end

	-- the slots row: each slot is rebuilt only when what it shows changes (refresh runs on every crystal tick, and a
	-- new ViewportFrame draws nothing until its model is ready: rebuilding them every tick left the slots blinking
	-- empty, the big mesh pets most of all)
	local unlocks = slotUnlocks()
	for index = 1, CreatureConfig.Pets.MaxEquipSlots do
		local card = slotCards[index]
		if not card then
			local cell
			cell, card = ShowcaseKit.CardCell(slotsRow, "Slot" .. index, "Blue")
			cell.Size = UDim2.fromOffset(slotSize, slotSize + LIP)
			cell.LayoutOrder = index
			slotCells[index], slotCards[index] = cell, card
		end
		local uid = data.Equipped[index]
		local pet = index <= slots and uid and byUid[uid]
		local look = pet and (if pet.Golden then "Golden" else "Normal")
		local unlock = index > slots and unlocks[index - slots] or nil
		-- (a lock's caption depends on the layout: the key changes with it, so a phone layout rebuilds the slot)
		local key = if pet then `pet:{pet.Uid}:{look}` elseif index > slots then "lock:" .. (if shortLayout then "short:" else "") .. (if unlock then unlock.Key else "") else "empty"
		if slotKeys[index] ~= key then
			slotKeys[index] = key
			local old = card:FindFirstChild("Shows")
			if old then
				old:Destroy()
			end
			ShowcaseKit.SetCardPalette(card, if pet and pet.Golden then "Gold" elseif index > slots then "Locked" else "Blue")
			local shows = Instance.new("Frame")
			shows.Name = "Shows"
			shows.BackgroundTransparency = 1
			shows.Size = UDim2.fromScale(1, 1)
			shows.ZIndex = 4
			shows.Parent = card
			if pet then
				local view = PetViewport.new(shows, pet.CreatureId, look)
				view.frame.ZIndex = 5
			elseif unlock then
				showUnlock(shows, unlock)
			end
		end
	end
	local size = CreatureConfig.Pets.InventorySize
	local over = #data.Pets > size
	setEquipped(`{#data.Equipped}/{slots}`, "Blue")
	setBonusPill(`+{math.floor(EconomyRules.PetBonus(data) * 100 + 0.5)}%` .. (if shortLayout then "" else " breaking"), "Blue")
	local bonusText = bonusPill:FindFirstChild("Text") :: TextLabel
	bonusText.TextColor3 = Colors.Gold
	setCount(`{#data.Pets}/{size}` .. (if over and not shortLayout then "  Too many pets!" else ""), countKind(#data.Pets))

	-- the inventory grid, best first (a variant multiplies the bonus, so variants rise), through the variant filter
	UIKit.SetButton(filterButton, FILTERS[filterIndex].Name, if filterIndex == 1 then "Neutral" else "Go", true)
	UIKit.SetButton(sortButton, if sortByTitle then "Sort: Title" else "Sort: Best", if sortByTitle then "Go" else "Neutral", true)
	local goldenReady = PetRules.GoldenReady(data.Pets)
	local seen = {}
	local ordered = PetRules.Sorted(data.Pets)
	if sortByTitle then
		local rank = {}
		for index, pet in ordered do
			rank[pet.Uid] = index
		end
		table.sort(ordered, function(a, b)
			local ta, tb = TitleRules.Tier(a.Title), TitleRules.Tier(b.Title)
			if ta ~= tb then
				return ta > tb
			end
			return rank[a.Uid] < rank[b.Uid]
		end)
	end
	for order, pet in ordered do
		seen[pet.Uid] = true
		local tile = tiles[pet.Uid]
		if not tile then
			local creature = CreatureConfig.Get(pet.CreatureId)
			-- the card in its rarity's colour (UITheme.PetCard), the HUD tiles' checker; a Golden pet's in a gold rim
			local cell, card = ShowcaseKit.CardCell(grid, pet.Uid, "Rarity" .. creature.Rarity)
			local frost = card:FindFirstChild("Frost") :: ImageLabel?
			if frost then
				frost.TileSize = UDim2.fromOffset(PetCard.Checker, PetCard.Checker)
				frost:FindFirstChildOfClass("UIGradient").Transparency = NumberSequence.new(PetCard.CheckerFade[1], PetCard.CheckerFade[2])
			end
			if pet.Golden then
				local rim = card:FindFirstChild("Border") and card.Border:FindFirstChildOfClass("UIStroke")
				if rim then
					rim.Color = PetCard.GoldenRim
				end
			end
			local holder = Instance.new("Frame")
			holder.Name = "Picture"
			holder.BackgroundTransparency = 1
			holder.Position = UDim2.fromOffset(8, 6)
			holder.ZIndex = 4
			holder.Parent = card
			local view = PetViewport.new(holder, pet.CreatureId, if pet.Golden then "Golden" else "Normal", pet.Variant)
			-- "Royal Frosted Seal Pup" (title, variant, creature)
			local name = UIKit.Label(card, "Name", (if pet.Golden then "Golden " else "") .. TitleRules.Name(creature.Name, pet.Variant, pet.Title), 20, PetCard.Name, true)
			name.Outline.Thickness = PetCard.TextOutline
			-- a Rare title and up: a small sticker in its tier's colour, at the picture's foot
			local sticker = nil
			local titleTier = TitleRules.TierOf(pet.Title)
			if titleTier and titleTier.Tier >= 2 then
				sticker = Instance.new("Frame")
				sticker.Name = "TitleSticker"
				sticker.AnchorPoint = Vector2.new(0.5, 1)
				sticker.Size = UDim2.new(0.66, 0, 0, 22)
				sticker.BackgroundColor3 = titleTier.Colour
				sticker.ZIndex = 7
				sticker.Parent = card
				UIKit.Corner(sticker, 11)
				UIKit.Stroke(sticker, OUTLINE, 2)
				local stickerText = UIKit.Label(sticker, "Text", string.upper(pet.Title), 18)
				stickerText.Size = UDim2.fromScale(1, 1)
				stickerText.TextXAlignment = Enum.TextXAlignment.Center
				stickerText.TextScaled = true
				stickerText.ZIndex = 8
				local stickerLimit = Instance.new("UITextSizeConstraint")
				stickerLimit.MaxTextSize, stickerLimit.MinTextSize = 18, if shortLayout then MIN_TEXT else 1
				stickerLimit.Parent = stickerText
				table.insert(textLimits, stickerLimit)
			end
			-- its variant's badge (VariantConfig.BadgeColours), over the picture
			if pet.Variant and pet.Variant ~= "Normal" then
				local badge = Instance.new("Frame")
				badge.Name = "VariantBadge"
				badge.AnchorPoint = Vector2.new(0.5, 0)
				badge.Position, badge.Size = UDim2.new(0.5, 0, 0, 6), UDim2.new(0.72, 0, 0, 24)
				badge.BackgroundColor3 = VariantConfig.BadgeColours[pet.Variant] or Colors.Gold
				badge.ZIndex = 7
				badge.Parent = card
				UIKit.Corner(badge, 12)
				UIKit.Stroke(badge, OUTLINE, 2)
				local badgeText = UIKit.Label(badge, "Text", string.upper(VariantRules.Get(pet.Variant).Name), 18)
				badgeText.Size = UDim2.fromScale(1, 1)
				badgeText.TextXAlignment = Enum.TextXAlignment.Center
				badgeText.TextScaled = true
				badgeText.ZIndex = 8
				local badgeLimit = Instance.new("UITextSizeConstraint")
				badgeLimit.MaxTextSize, badgeLimit.MinTextSize = 18, if shortLayout then MIN_TEXT else 1
				badgeLimit.Parent = badgeText
				table.insert(textLimits, badgeLimit)
			end
			name.TextScaled = true
			local nameLimit = Instance.new("UITextSizeConstraint")
			nameLimit.MaxTextSize, nameLimit.MinTextSize = 20, if shortLayout then MIN_TEXT else 1
			nameLimit.Parent = name
			table.insert(textLimits, nameLimit)
			name.TextXAlignment = Enum.TextXAlignment.Center
			name.ZIndex = 6
			-- (the card's bonus: the pick and "+X%", big; the summary's pill above spells out "breaking")
			local bonus, setBonus = ShowcaseKit.BreakingBonus(card, "Bonus", 24, PetCard.Bonus, true, true)
			bonus.Text.Outline.Thickness = PetCard.TextOutline
			local bonusLimit = bonus.Text:FindFirstChildWhichIsA("UITextSizeConstraint")
			if bonusLimit then
				bonusLimit.MinTextSize = if shortLayout then MIN_TEXT else 1
				table.insert(textLimits, bonusLimit)
			end
			setBonus(EconomyRules.PetBonusOf(pet))
			for _, child in bonus:GetChildren() do
				if child:IsA("GuiObject") then
					child.ZIndex = 6
				end
			end
			-- equipped: the green tick at the top left; locked: the lock at the top right
			local tick = ShowcaseKit.Picture(card, "Equipped", "Tick")
			tick.AnchorPoint = Vector2.zero
			tick.Position, tick.Size = UDim2.fromOffset(6, 4), UDim2.fromOffset(34, 34)
			tick.ZIndex = 7
			local lockMark = ShowcaseKit.Picture(card, "LockMark", "Padlock")
			lockMark.AnchorPoint = Vector2.new(1, 0)
			lockMark.Position, lockMark.Size = UDim2.new(1, -6, 0, 4), UDim2.fromOffset(34, 34)
			lockMark.ZIndex = 7
			local button = Instance.new("TextButton")
			button.Name = "Pick"
			button.BackgroundTransparency = 1
			button.Text = ""
			button.Size = UDim2.fromScale(1, 1)
			button.ZIndex = 8
			button.Parent = card
			UIKit.MarkSelectable(button)
			button.Activated:Connect(function()
				selected = if selected == pet.Uid then nil else pet.Uid
				confirmDelete = false
				setCleanup(false)
				refresh()
			end)
			-- "Golden ready": five copies of this pet could combine (PetRules.GoldenReady; on the first copy shown)
			local ready = ShowcaseKit.Sticker(card, "Golden ready", "Gold")
			ready.Name = "GoldenReady"
			ready.Position, ready.Size = UDim2.new(1, -4, 0, 6), UDim2.new(0.8, 0, 0, 30) -- (inside the card: the list clips above it)
			ready.Visible = false
			local readyText = ready:FindFirstChild("Text") :: TextLabel
			readyText.TextScaled, readyText.TextWrapped = true, false
			local readyLimit = Instance.new("UITextSizeConstraint")
			readyLimit.MaxTextSize, readyLimit.MinTextSize = 19, if shortLayout then MIN_TEXT else 1
			readyLimit.Parent = readyText
			table.insert(textLimits, readyLimit)
			tile = {
				cell = cell, card = card, view = view, tick = tick, lockMark = lockMark, golden = pet.Golden, ready = ready,
				name = name, holder = holder, sticker = sticker, bonus = bonus,
			}
			placeCard(tile)
			tiles[pet.Uid] = tile
		end
		tile.cell.LayoutOrder = order
		tile.cell.Visible = matchesFilter(pet)
		tile.tick.Visible = table.find(data.Equipped, pet.Uid) ~= nil
		tile.lockMark.Visible = pet.Locked == true
		tile.ready.Visible = goldenReady[PetRules.KindOf(pet)] == pet.Uid
		-- picked: a thick white outline and a little bigger (reads on every rarity's colour); its lip follows
		local picked = selected == pet.Uid
		local stroke = tile.card:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if picked then PetCard.Selected.Outline else OUTLINE
			stroke.Thickness = if picked then PetCard.Selected.Thickness else 5
		end
		local grow = if picked then PetCard.Selected.Grow else 0
		tile.card.Position = UDim2.fromScale(-grow, -grow)
		tile.card.Size = UDim2.new(1 + 2 * grow, 0, 1 + 2 * grow, -LIP)
		tile.cell.ZIndex = if picked then 2 else 1
	end
	for uid, tile in tiles do
		if not seen[uid] then
			tile.cell:Destroy()
			tiles[uid] = nil
		end
	end

	-- the actions for the picked pet
	local pet = selected and byUid[selected]
	local equipped = pet and table.find(data.Equipped, pet.Uid) ~= nil
	UIKit.SetButton(equipButton, if equipped then "Unequip" else "Equip", if pet then "Neutral" else "Done", pet ~= nil)
	local canCombine = pet and PetRules.CombineGroup(data.Pets, pet.Uid, data.Equipped) ~= nil
	UIKit.SetButton(combineButton, "Golden (5)", if canCombine then "Gold" else "Done", canCombine == true)
	UIKit.SetButton(lockButton, if pet and pet.Locked then "Unlock" else "Lock", if pet then "Neutral" else "Done", pet ~= nil)
	if pet then
		UIKit.SetButton(deleteButton, if pet.Locked then "Locked" elseif confirmDelete then "Sure?" else "Delete",
			if pet.Locked then "Done" else "Locked", not pet.Locked)
	else
		-- nothing picked: the button opens "Delete all below"
		UIKit.SetButton(deleteButton, "Delete Below…", if #data.Pets > 0 then "Locked" else "Done", #data.Pets > 0)
	end
	UIKit.SetButton(bestButton, "Equip Best", if #data.Pets > 0 then "Go" else "Done", #data.Pets > 0)

	-- the cleanup panel's counts
	if cleanup.Visible then
		for i, rarityId in CLEANUP_RARITIES do
			local count = #PetRules.BelowRarity(data.Pets, rarityId, data.Equipped)
			local caption = if cleanupPick == rarityId then `Delete {count}?` else `{rarityId}\n{count} pet{if count == 1 then "" else "s"}`
			UIKit.SetButton(cleanupButtons[i], caption, if cleanupPick == rarityId then "Locked" elseif count > 0 then "Neutral" else "Done", count > 0)
		end
	end
end

local function showCleanup(show: boolean)
	setCleanup(show)
	refresh()
end

for i, rarityId in CLEANUP_RARITIES do
	cleanupButtons[i].Activated:Connect(function()
		if not cleanupButtons[i].Active then
			return
		end
		if cleanupPick ~= rarityId then
			cleanupPick = rarityId -- first press: ask to confirm
			refresh()
			return
		end
		cleanupPick = nil
		local reply = request("DeleteBelow", rarityId)
		if reply and reply.ok then
			showCleanup(false)
		else
			refresh()
		end
	end)
end
cleanupCancel.Activated:Connect(function()
	showCleanup(false)
end)
lockButton.Activated:Connect(function()
	if lockButton.Active and selected then
		request("Lock", selected)
	end
end)

bestButton.Activated:Connect(function()
	if bestButton.Active then
		request("EquipBest")
	end
end)
equipButton.Activated:Connect(function()
	local data = ClientState.Data()
	if not equipButton.Active or not selected or not data then
		return
	end
	request(if table.find(data.Equipped, selected) then "Unequip" else "Equip", selected)
end)
combineButton.Activated:Connect(function()
	if combineButton.Active and selected then
		local reply = request("CombineGolden", selected)
		if reply and reply.ok then
			UIKit.PlaySound("GoldenSparkle")
			selected = reply.uid
		end
	end
end)
deleteButton.Activated:Connect(function()
	if not deleteButton.Active then
		return
	end
	if not selected then
		showCleanup(not cleanup.Visible)
		return
	end
	if not confirmDelete then
		confirmDelete = true
		refresh()
		return
	end
	confirmDelete = false
	request("Delete", { selected })
end)

ClientState.Changed(function()
	refresh()
end)
player:GetAttributeChangedSignal("PetSlots"):Connect(refresh)
UIKit.MenuButton("Pets").Activated:Connect(function()
	window.Toggle()
	messageToken += 1
	setFeedback(nil)
	confirmDelete = false
	setCleanup(false)
	refresh()
end)
