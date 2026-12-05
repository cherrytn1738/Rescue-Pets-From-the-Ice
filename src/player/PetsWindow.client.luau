-- The Pets panel (docs/GAME_DESIGN.md, "Pets" and "Screens"): the equipped slots on top (locked
-- slots say what opens them: a rebirth rank or a pass), the inventory grid (best first, each with its
-- 3D picture, rarity and bonus), Equip Best, and for the picked pet: equip/unequip, combine 5 into a
-- Golden one, lock (a locked pet can't be deleted or combined away), delete. With no pet picked, the
-- delete button opens "Delete all below <rarity>" (skips locked, equipped and Golden pets; asks to
-- confirm). Every action is a request (PetRequest); the server checks ownership, slots and counts. The pet count turns
-- amber from CreatureConfig.Pets.WarnAt pets, and red with "Too many pets" while over the inventory size. A "Golden ready"
-- sticker sits on the first card of any pet with five copies that could combine (PetRules.GoldenReady).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local IceLooks = require(ReplicatedStorage.IceLooks)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local PetRules = require(ReplicatedStorage.PetRules)
local VariantConfig = require(ReplicatedStorage.VariantConfig)
local VariantRules = require(ReplicatedStorage.VariantRules)
local TitleRules = require(ReplicatedStorage.TitleRules)
local RebirthConfig = require(ReplicatedStorage.RebirthConfig)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local ClientState = require(script.Parent.ClientState)
local PetViewport = require(script.Parent.PetViewport)

local remote = ReplicatedStorage:WaitForChild("PetRequest") :: RemoteFunction
local player = Players.LocalPlayer
local Colors = UIKit.Colors

local TILE = 150
local SLOT = 92
-- A short window (a landscape phone): smaller slots (the summary beside them, not under), cards and buttons, and the
-- feedback line takes the summary's place while it shows, so at least one full row of pet cards is in view.
local SHORT = 480
local SHORT_TILE, SHORT_SLOT, SHORT_BUTTON = 176, 64, 50 -- (SHORT_TILE: a phone's card at least this wide, so its name and
-- bonus read at 13.5 px or more: the row's cards share the width)
local CARD_TEXT = 56 -- a card's name (two lines) and bonus under its picture
local MIN_TEXT = 18 -- on a phone, the card's text never smaller (13.5 px at its 0.75 window scale)
local textLimits = {} -- every card's name and bonus UITextSizeConstraint: their minimum follows the layout
local slotSize = SLOT
local shortLayout = false

local CLEANUP_RARITIES = { "Uncommon", "Rare", "Epic", "Legendary", "Mythic" } -- "delete all below" choices

local selected = nil -- a pet uid
local slotsRow, slotLayout, summary, grid, gridLayout, actions, feedback
local equipButton, combineButton, lockButton, deleteButton, bestButton
local cleanup, cleanupTitle, cleanupButtons, cleanupCancel = nil, nil, {}, nil
-- the variant filter (VariantRules): every pet, only variants, only the protected ones (Crystal and up)
local FILTERS = {
	{ Name = "ALL", Test = function(_) return true end },
	{ Name = "VARIANTS", Test = function(pet) return VariantRules.IdOf(pet.Variant) ~= "Normal" end },
	{ Name = "CRYSTAL+", Test = function(pet) return VariantRules.Protected(pet.Variant) end },
	{ Name = "TITLES+", Test = function(pet) return TitleRules.Protected(pet.Title) end }, -- (a Rare title and up)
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
local tiles = {} -- [uid] = { card, viewport }
local slotFrames = {} -- [index] = the slot's card (kept; only its "Shows" frame is rebuilt)
local slotKeys = {} -- [index] = what the slot shows now ("pet:<uid>:<look>", "lock:<text>", "empty")
local refresh -- (below; a layout change between the phone and the PC layouts redraws the window)

local window = ShowcaseKit.Window("PetsWindow", "Pets", {
	width = 960,
	height = 660,
	onLayout = function(width, height)
		local short = height < SHORT
		if short ~= shortLayout and refresh then
			task.defer(refresh) -- (the locked slots' captions follow the layout)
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
		slotSize = if short then SHORT_SLOT else SLOT
		local tile = TILE
		local buttonHeight = if short then SHORT_BUTTON else 60
		for _, frame in slotFrames do
			frame.Size = UDim2.fromOffset(slotSize, slotSize)
		end
		local gridTop
		if short then
			-- the slots at the left, the summary beside them
			local slotsWidth = CreatureConfig.Pets.MaxEquipSlots * (slotSize + 8) - 8
			slotLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
			slotLayout.Padding = UDim.new(0, 8)
			slotsRow.Position, slotsRow.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(slotsWidth, slotSize + 4)
			summary.Position, summary.Size = UDim2.fromOffset(slotsWidth + 8, math.floor((slotSize - 30) / 2)), UDim2.fromOffset(width - slotsWidth - 8, 30)
			gridTop = slotSize + 8
		else
			slotLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			slotLayout.Padding = UDim.new(0, 10)
			slotsRow.Position, slotsRow.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(width, slotSize + 6)
			summary.Position, summary.Size = UDim2.fromOffset(0, slotSize + 8), UDim2.fromOffset(width, 30)
			gridTop = slotSize + 42
		end
		actions.Position, actions.Size = UDim2.fromOffset(0, height - buttonHeight - 6), UDim2.fromOffset(width, buttonHeight + 4)
		-- the variant filter: at the summary line's right end
		local filterWidth = if short then 112 else 150
		filterButton.Size = UDim2.fromOffset(filterWidth, if short then 30 else 34)
		filterButton.Position = UDim2.fromOffset(width - filterWidth, if short then math.floor((slotSize - 30) / 2) else slotSize + 6)
		sortButton.Size = filterButton.Size
		sortButton.Position = filterButton.Position - UDim2.fromOffset(filterWidth + 6, 0)
		if short then
			summary.Size = UDim2.new(0, summary.Size.X.Offset - 2 * (filterWidth + 6), 0, 30)
		end
		if short then
			-- as many cards of at least SHORT_TILE as fit the row, sharing its width, and no taller than the grid shows
			local pad = gridLayout.CellPadding.X.Offset
			local usable = width - 34 -- (the list's padding, 10 + 16, and its scroll bar)
			local columns = math.max(1, math.floor((usable + pad) / (SHORT_TILE + pad)))
			tile = math.floor((usable - pad * (columns - 1)) / columns)
			local gridHeight = height - gridTop - buttonHeight - 10
			gridLayout.CellSize = UDim2.fromOffset(tile, math.max(120, math.min(tile + CARD_TEXT, gridHeight - 22)))
		else
			gridLayout.CellSize = UDim2.fromOffset(tile, tile + CARD_TEXT)
		end
		if short then
			-- (the feedback line sits where the summary is, over it, while it shows)
			feedback.Position, feedback.Size = summary.Position, summary.Size
			grid.Position, grid.Size = UDim2.fromOffset(0, gridTop), UDim2.fromOffset(width, height - gridTop - buttonHeight - 10)
		else
			feedback.Position, feedback.Size = UDim2.fromOffset(0, height - 100), UDim2.fromOffset(width, 28)
			grid.Position, grid.Size = UDim2.fromOffset(0, gridTop + 8), UDim2.fromOffset(width, height - gridTop - 114)
		end
		feedback.ZIndex = if short then 8 else 1
		feedback.BackgroundTransparency = if short then 0 else 1
		feedback.BackgroundColor3 = Colors.Well
		local buttonWidth = (width - 40) / 5
		for i, button in { bestButton, equipButton, combineButton, lockButton, deleteButton } do
			button.Position = UDim2.fromOffset((i - 1) * (buttonWidth + 10), 0)
			button.Size = UDim2.fromOffset(buttonWidth, buttonHeight)
		end
		cleanup.Position, cleanup.Size = grid.Position, grid.Size
		cleanupTitle.Position, cleanupTitle.Size = UDim2.fromOffset(10, 12), UDim2.new(1, -20, 0, 34)
		local count = #CLEANUP_RARITIES
		local each = math.min(170, (width - 40 - 10 * (count - 1)) / count)
		local rowLeft = (width - (each * count + 10 * (count - 1))) / 2
		for i, button in cleanupButtons do
			button.Position = UDim2.fromOffset(rowLeft + (i - 1) * (each + 10), 58)
			button.Size = UDim2.fromOffset(each, 84)
		end
		cleanupCancel.Position, cleanupCancel.Size = UDim2.new(0.5, -110, 0, 158), UDim2.fromOffset(220, 56)
	end,
})
local content = window.content

slotsRow = Instance.new("Frame")
slotsRow.Name = "Slots"
slotsRow.BackgroundTransparency = 1
slotsRow.Parent = content
slotLayout = Instance.new("UIListLayout")
slotLayout.FillDirection = Enum.FillDirection.Horizontal
slotLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
slotLayout.Padding = UDim.new(0, 10)
slotLayout.Parent = slotsRow
-- the summary line: how many are equipped, the pick icon and their breaking bonus, how many pets
summary = Instance.new("Frame")
summary.Name = "Summary"
summary.BackgroundTransparency = 1
summary.Parent = content
do
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = summary
	for order, part in { "Equipped", "Bonus", "Count" } do
		if part == "Bonus" then
			local row = ShowcaseKit.BreakingBonus(summary, "Bonus", 24, Colors.Gold)
			row.AutomaticSize = Enum.AutomaticSize.X
			row.Size = UDim2.fromOffset(0, 28)
			row.LayoutOrder = order
		else
			local label = UIKit.Label(summary, part, "", 22, Colors.Muted)
			label.AutomaticSize = Enum.AutomaticSize.X
			label.Size = UDim2.fromOffset(0, 28)
			label.TextTruncate = Enum.TextTruncate.None
			label.LayoutOrder = order
		end
	end
end
local AMBER = Color3.fromRGB(255, 190, 70)
-- the pet count's colour: amber from CreatureConfig.Pets.WarnAt pets, red over the inventory size (a new pet that
-- found nothing to make room joined anyway: PetRules.Admit), else the summary's muted grey
local function countColor(count: number): Color3
	if count > CreatureConfig.Pets.InventorySize then
		return Colors.Error
	elseif count >= CreatureConfig.Pets.WarnAt then
		return AMBER
	end
	return Colors.Muted
end
local function setSummary(equipped: string, bonus: number, count: string, color: Color3)
	(summary:FindFirstChild("Equipped") :: TextLabel).Text = equipped
	local text = summary.Bonus:FindFirstChild("Text") :: TextLabel
	text.Text = `+{math.floor(bonus * 100 + 0.5)}% breaking`;
	local countLabel = summary:FindFirstChild("Count") :: TextLabel
	countLabel.Text, countLabel.TextColor3 = count, color
end
grid, gridLayout = UIKit.Scroll(content, "Grid", "Grid")
gridLayout.CellSize = UDim2.fromOffset(TILE, TILE + CARD_TEXT)
actions = Instance.new("Frame")
actions.Name = "Actions"
actions.BackgroundTransparency = 1
actions.Parent = content
bestButton = UIKit.Button(actions, "EquipBest", "EQUIP BEST", "Go", 26)
equipButton = UIKit.Button(actions, "Equip", "EQUIP", "Neutral", 26)
combineButton = UIKit.Button(actions, "Combine", "GOLDEN (5)", "Gold", 24)
lockButton = UIKit.Button(actions, "Lock", "LOCK", "Neutral", 26)
deleteButton = UIKit.Button(actions, "Delete", "DELETE", "Locked", 26)
feedback = UIKit.Label(content, "Feedback", "", 22, Colors.Gold)
-- the variant filter: all pets, only variants, or only the protected ones (Crystal and up)
filterButton = UIKit.Button(content, "VariantFilter", FILTERS[1].Name, "Neutral", 20)
filterButton.Activated:Connect(function()
	filterIndex = filterIndex % #FILTERS + 1
	refresh()
end)
sortButton = UIKit.Button(content, "TitleSort", "SORT: BEST", "Neutral", 20)
sortButton.Activated:Connect(function()
	sortByTitle = not sortByTitle
	refresh()
end)
feedback.TextXAlignment = Enum.TextXAlignment.Center
-- (shown only while it has something to say; on a short window it covers the summary, so it clears after a moment)
local feedbackVersion = 0
feedback:GetPropertyChangedSignal("Text"):Connect(function()
	feedback.Visible = feedback.Text ~= ""
	feedbackVersion += 1
	local version = feedbackVersion
	if feedback.Text ~= "" and feedback.BackgroundTransparency < 1 then
		task.delay(4, function()
			if feedbackVersion == version then
				feedback.Text = ""
			end
		end)
	end
end)
feedback.Visible = false

-- "Delete all below <rarity>": a panel over the grid
cleanup = UIKit.Card(content, "Cleanup")
cleanup.Visible = false
cleanup.ZIndex = 20
cleanupTitle = UIKit.Label(cleanup, "Title", "Delete every pet below:", 28)
cleanupTitle.TextXAlignment = Enum.TextXAlignment.Center
cleanupTitle.ZIndex = 21
for i, rarityId in CLEANUP_RARITIES do
	local button = UIKit.Button(cleanup, rarityId .. "Below", string.upper(rarityId), "Done", 22)
	button.ZIndex = 21
	cleanupButtons[i] = button
end
cleanupCancel = UIKit.Button(cleanup, "Cancel", "CANCEL", "Neutral", 26)
cleanupCancel.ZIndex = 21

-- What opens each slot past the first: the rebirth ranks, then the passes.
local function slotUnlocks()
	local list = {}
	for _, rank in RebirthConfig.Ranks do
		if rank.PetSlot then
			table.insert(list, `Rebirth {rank.Rank}`)
		end
	end
	for _, pass in MonetizationConfig.Passes do
		for _ = 1, pass.PetSlots or 0 do
			table.insert(list, `{pass.Name} R${pass.ExpectedPrice}`)
		end
	end
	return list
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
		feedback.Text, feedback.TextColor3 = "The server didn't answer. Try again.", Colors.Error
		return nil
	end
	if reply.message and reply.message ~= "" then
		feedback.Text = reply.message
		feedback.TextColor3 = if reply.ok then Colors.Good else Colors.Error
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
		local card = slotFrames[index]
		if not card then
			card = UIKit.Card(slotsRow, "Slot" .. index)
			card.Size = UDim2.fromOffset(slotSize, slotSize)
			card.LayoutOrder = index
			slotFrames[index] = card
		end
		local uid = data.Equipped[index]
		local pet = index <= slots and uid and byUid[uid]
		local look = pet and (if pet.Golden then "Golden" else "Normal")
		-- (a lock's caption depends on the layout: the key changes with it, so a phone layout rebuilds the slot)
		local key = if pet then `pet:{pet.Uid}:{look}` elseif index > slots then "lock:" .. (if shortLayout then "short:" else "") .. (unlocks[index - 1] or "") else "empty"
		if slotKeys[index] ~= key then
			slotKeys[index] = key
			local old = card:FindFirstChild("Shows")
			if old then
				old:Destroy()
			end
			local shows = Instance.new("Frame")
			shows.Name = "Shows"
			shows.BackgroundTransparency = 1
			shows.Size = UDim2.fromScale(1, 1)
			shows.ZIndex = 4
			shows.Parent = card
			if pet then
				local view = PetViewport.new(shows, pet.CreatureId, look)
				view.frame.ZIndex = 5
			elseif index > slots then
				-- (on a phone the slot is small: the lock and the price only, which reads at 13.5 px; the pass name was 12)
				local caption = unlocks[index - 1] or ""
				if shortLayout then
					caption = string.match(caption, "R%$[%d,]+") or caption
				end
				local lock = UIKit.Label(shows, "Lock", "🔒\n" .. caption, 16, Colors.Muted, true)
				lock.Size = UDim2.fromScale(1, 1)
				lock.TextXAlignment = Enum.TextXAlignment.Center
				lock.TextScaled = true
				lock.ZIndex = 5
			end
		end
	end
	local size = CreatureConfig.Pets.InventorySize
	local over = #data.Pets > size
	if shortLayout then
		setSummary(`{#data.Equipped}/{slots} ·`, EconomyRules.PetBonus(data), `· {#data.Pets}/{size}` .. (if over then " Too many!" else ""), countColor(#data.Pets))
	else
		setSummary(`{#data.Equipped}/{slots} equipped ·`, EconomyRules.PetBonus(data), `· {#data.Pets}/{size} pets` .. (if over then " · Too many pets!" else ""), countColor(#data.Pets))
	end

	-- the inventory grid, best first (a variant multiplies the bonus, so variants rise), through the variant filter
	UIKit.SetButton(filterButton, FILTERS[filterIndex].Name, if filterIndex == 1 then "Neutral" else "Go", true)
	UIKit.SetButton(sortButton, if sortByTitle then "SORT: TITLE" else "SORT: BEST", if sortByTitle then "Go" else "Neutral", true)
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
			local card = ShowcaseKit.Card(grid, pet.Uid, if pet.Golden then "Gold" else "Slate")
			local holder = Instance.new("Frame")
			holder.BackgroundTransparency = 1
			holder.Position, holder.Size = UDim2.fromOffset(8, 6), UDim2.new(1, -16, 1, -78)
			holder.ZIndex = 4
			holder.Parent = card
			local view = PetViewport.new(holder, pet.CreatureId, if pet.Golden then "Golden" else "Normal", pet.Variant)
			-- "Royal Frosted Seal Pup" (title, variant, creature)
			local name = UIKit.Label(card, "Name", (if pet.Golden then "Golden " else "") .. TitleRules.Name(creature.Name, pet.Variant, pet.Title), 20, nil, true)
			-- a Rare title and up: a small sticker in its tier's colour, at the picture's foot
			local titleTier = TitleRules.TierOf(pet.Title)
			if titleTier and titleTier.Tier >= 2 then
				local sticker = Instance.new("Frame")
				sticker.Name = "TitleSticker"
				sticker.AnchorPoint = Vector2.new(0.5, 1)
				sticker.Position, sticker.Size = UDim2.new(0.5, 0, 1, -76), UDim2.new(0.66, 0, 0, 22)
				sticker.BackgroundColor3 = titleTier.Colour
				sticker.ZIndex = 7
				sticker.Parent = card
				UIKit.Corner(sticker, 11)
				UIKit.Stroke(sticker, nil, 2)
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
				UIKit.Stroke(badge, nil, 2)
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
			name.Position, name.Size = UDim2.new(0, 6, 1, -74), UDim2.new(1, -12, 0, 46)
			name.TextScaled = true
			local nameLimit = Instance.new("UITextSizeConstraint")
			nameLimit.MaxTextSize, nameLimit.MinTextSize = 20, if shortLayout then MIN_TEXT else 1
			nameLimit.Parent = name
			table.insert(textLimits, nameLimit)
			name.TextXAlignment = Enum.TextXAlignment.Center
			name.ZIndex = 6
			-- (the card's bonus: the pick and "+X%", big; the summary line above spells out "breaking")
			local bonus, setBonus = ShowcaseKit.BreakingBonus(card, "Bonus", 24, IceLooks.RarityColors[creature.Rarity], true, true)
			bonus.Position, bonus.Size = UDim2.new(0, 4, 1, -28), UDim2.new(1, -8, 0, 24)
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
			local tick = UIKit.Label(card, "Equipped", "✔", 30, Colors.Good)
			tick.Position, tick.Size = UDim2.fromOffset(8, 4), UDim2.fromOffset(34, 34)
			tick.ZIndex = 7
			local lockMark = UIKit.Label(card, "LockMark", "🔒", 24)
			lockMark.AnchorPoint = Vector2.new(1, 0)
			lockMark.Position, lockMark.Size = UDim2.new(1, -6, 0, 4), UDim2.fromOffset(30, 30)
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
				cleanup.Visible, grid.Visible, cleanupPick = false, true, nil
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
			tile = { card = card, view = view, tick = tick, lockMark = lockMark, golden = pet.Golden, ready = ready }
			tiles[pet.Uid] = tile
		end
		tile.card.LayoutOrder = order
		tile.card.Visible = matchesFilter(pet)
		tile.tick.Visible = table.find(data.Equipped, pet.Uid) ~= nil
		tile.lockMark.Visible = pet.Locked == true
		tile.ready.Visible = goldenReady[PetRules.KindOf(pet)] == pet.Uid
		local stroke = tile.card:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if selected == pet.Uid then Color3.fromRGB(255, 230, 90) else Colors.Outline
			stroke.Thickness = if selected == pet.Uid then 7 else 5
		end
	end
	for uid, tile in tiles do
		if not seen[uid] then
			tile.card:Destroy()
			tiles[uid] = nil
		end
	end

	-- the actions for the picked pet
	local pet = selected and byUid[selected]
	local equipped = pet and table.find(data.Equipped, pet.Uid) ~= nil
	UIKit.SetButton(equipButton, if equipped then "UNEQUIP" else "EQUIP", if pet then "Neutral" else "Done", pet ~= nil)
	local canCombine = pet and PetRules.CombineGroup(data.Pets, pet.Uid, data.Equipped) ~= nil
	UIKit.SetButton(combineButton, "GOLDEN (5)", if canCombine then "Gold" else "Done", canCombine == true)
	UIKit.SetButton(lockButton, if pet and pet.Locked then "UNLOCK" else "LOCK", if pet then "Neutral" else "Done", pet ~= nil)
	if pet then
		UIKit.SetButton(deleteButton, if pet.Locked then "LOCKED" elseif confirmDelete then "SURE?" else "DELETE",
			if pet.Locked then "Done" else "Locked", not pet.Locked)
	else
		-- nothing picked: the button opens "Delete all below"
		UIKit.SetButton(deleteButton, "DELETE BELOW…", if #data.Pets > 0 then "Locked" else "Done", #data.Pets > 0)
	end
	UIKit.SetButton(bestButton, "EQUIP BEST", if #data.Pets > 0 then "Go" else "Done", #data.Pets > 0)

	-- the cleanup panel's counts
	if cleanup.Visible then
		for i, rarityId in CLEANUP_RARITIES do
			local count = #PetRules.BelowRarity(data.Pets, rarityId, data.Equipped)
			local caption = if cleanupPick == rarityId then `DELETE {count}?` else `{string.upper(rarityId)}\n({count} pet{if count == 1 then "" else "s"})`
			UIKit.SetButton(cleanupButtons[i], caption, if cleanupPick == rarityId then "Locked" elseif count > 0 then "Neutral" else "Done", count > 0)
		end
	end
end

local function showCleanup(show: boolean)
	cleanup.Visible = show
	grid.Visible = not show
	cleanupPick = nil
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
	feedback.Text = ""
	confirmDelete = false
	cleanup.Visible, grid.Visible, cleanupPick = false, true, nil
	refresh()
end)
