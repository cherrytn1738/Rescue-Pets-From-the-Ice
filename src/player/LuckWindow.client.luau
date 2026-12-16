-- The Luck panel (docs/GAME_DESIGN.md, "Luck"), opened by the HUD's clover readout: your luck, where it comes from
-- (pictures and numbers), this layer's odds without and with your luck, live with every source (LuckOdds: tabs
-- RARITIES (rarities get its square root, LuckRules.RarityLuck), VARIANTS and TITLES (the full multiplier)), with Roblox's
-- note that rounded odds may not add up to 100%, and buttons for the Luck Potion and Server Luck, each with its honest
-- label and an ODDS button (the dice: this layer's odds now and with it, in the odds panel, OddsPanel: luck boosts are
-- paid random items; none where they're restricted). Display only: the server works luck out (LuckService: the player's Luck and LuckSources attributes) and
-- rolls the blocks; the odds here are BlockRules.Odds with the same multiplier, the shop's buttons only ask
-- (PurchaseRequest "Buy").
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BlockRules = require(ReplicatedStorage.BlockRules)
local IceLooks = require(ReplicatedStorage.IceLooks)
local LayerConfig = require(ReplicatedStorage.LayerConfig)
local LuckConfig = require(ReplicatedStorage.LuckConfig)
local LuckOdds = require(ReplicatedStorage.LuckOdds)
local LuckRules = require(ReplicatedStorage.LuckRules)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local PriceCache = require(script.Parent:WaitForChild("PriceCache"))
local OddsPanel = require(script.Parent:WaitForChild("OddsPanel"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("PurchaseRequest") :: RemoteFunction
local Colors = UIKit.Colors
local IS_STUDIO = RunService:IsStudio()
local TEXT_MIN = 18 -- units (13.5 px on a phone's window scale)
-- A scaled text's smallest, in screen pixels: a UITextSizeConstraint's sizes are pixels, not menu units (TEXT_MIN
-- units on a phone), so a MinTextSize of 18 drew 18 px on a phone and spilled out of its box.
local MIN_PX = 13 -- (a whole number: Roblox rounds MinTextSize down)

local big, bigLabel, sourcesBox, oddsBox, buyRow, feedback
local sourceRows, oddsRows = {}, {}
local refresh
local oddsMode = "Rarities" -- the odds box's tab (LuckOdds.Modes)
local shownKey = nil
local oddsPanel

local function multiplierText(luck: number): string
	return "x" .. string.gsub(string.format("%.2f", luck), "%.?0+$", "")
end

local function percentText(percent: number): string
	if percent <= 0 then
		return "–"
	elseif percent < 1 then
		return string.format("%.2f%%", percent)
	elseif percent < 10 then
		return (string.gsub(string.format("%.1f%%", percent), "%.0%%", "%%"))
	end
	return string.format("%d%%", math.floor(percent + 0.5))
end

local function clock(seconds: number): string
	return `{math.floor(seconds // 60)}:{string.format("%02d", math.floor(seconds % 60))}`
end

local function limitText(label: TextLabel, max: number)
	label.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize, limit.MaxTextSize = MIN_PX, max
	limit.Parent = label
end

local layoutWidth, layoutHeight = 760, 420
-- A short window (a landscape phone: about 750 x 270 units): the odds box takes the whole height on the right, and the
-- buy items stack under the sources on the left, so the odds rows (eight variants) still read at 13 px. The wide
-- layout's odds box sits above the buy row: it is used only while every tab's rows get ROW_MIN units each.
local SHORT = 330
local WIDE_BUY = 100 -- the wide layout's buy row
local WIDE_TOP = 74 -- the odds box's tabs and header, above its rows
local WIDE_NOTE = 50 -- the odds box's rounding note, below its rows
local ROW_MIN = 22 -- an odds row's least height in the wide layout (its text 13 px or more, and the gap)
local MOST_ROWS = 1 -- the most rows a tab shows (the variants, 8)
for _, mode in LuckOdds.Modes do
	for _, layer in LayerConfig.Layers do
		MOST_ROWS = math.max(MOST_ROWS, #LuckOdds.Rows(mode, layer, 1))
	end
end
local shortLayout = false
local window = ShowcaseKit.Window("LuckWindow", "Luck", {
	cornerIcon = UIKit.Theme.Icons.Luck,
	width = 780,
	height = 580, -- (as tall as the screen allows: the wide layout's eight variant rows need it)
	onLayout = function(width, height)
		layoutWidth, layoutHeight = width, height
		local wideRows = (height - WIDE_BUY - 12 - WIDE_TOP - WIDE_NOTE - 4) / MOST_ROWS
		shortLayout = height < SHORT or wideRows < ROW_MIN
		if shortLayout then
			local left = math.floor(width * 0.44)
			local buyHeight = 158 -- (two items: each its name and two-line honest label, then ODDS and the price)
			big.Position, big.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(left, 40)
			bigLabel.Position, bigLabel.Size = UDim2.fromOffset(110, 0), UDim2.new(1, -110, 1, 0)
			sourcesBox.Position, sourcesBox.Size = UDim2.fromOffset(0, 42), UDim2.fromOffset(left, height - 42 - buyHeight - 4)
			oddsBox.Position, oddsBox.Size = UDim2.fromOffset(left + 10, 0), UDim2.fromOffset(width - left - 10, height)
			buyRow.Position, buyRow.Size = UDim2.fromOffset(0, height - buyHeight), UDim2.fromOffset(left, buyHeight)
			feedback.Position, feedback.Size = UDim2.fromOffset(0, height - buyHeight - 26), UDim2.fromOffset(left, 24)
			if refresh then
				refresh()
			end
			if oddsPanel then
				oddsPanel.Layout()
			end
			return
		end
		local left = math.floor(width * 0.42)
		local buyHeight = WIDE_BUY
		big.Position, big.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(left, 64)
		bigLabel.Position, bigLabel.Size = UDim2.fromOffset(110, 2), UDim2.new(1, -110, 0, 60)
		sourcesBox.Position, sourcesBox.Size = UDim2.fromOffset(0, 70), UDim2.fromOffset(left, height - 70 - buyHeight - 24)
		oddsBox.Position, oddsBox.Size = UDim2.fromOffset(left + 14, 0), UDim2.fromOffset(width - left - 14, height - buyHeight - 12)
		buyRow.Position, buyRow.Size = UDim2.fromOffset(0, height - buyHeight), UDim2.fromOffset(width, buyHeight)
		feedback.Position, feedback.Size = UDim2.fromOffset(0, height - buyHeight - 30), UDim2.fromOffset(width, 26)
		if refresh then
			refresh()
		end
		if oddsPanel then
			oddsPanel.Layout()
		end
	end,
	onOpen = function()
		feedback.Text = ""
		refresh()
	end,
	onClose = function()
		shownKey = nil
		oddsPanel.Hide()
	end,
})
local content = window.content

-- your luck, big: the clover and the multiplier
big = Instance.new("Frame")
big.Name = "Total"
big.BackgroundTransparency = 1
big.Parent = content
-- (the window's corner picture is the clover: the multiplier starts clear of it)
bigLabel = UIKit.Label(big, "Multiplier", "x1", 52, Color3.fromRGB(150, 255, 160))
bigLabel.TextXAlignment = Enum.TextXAlignment.Right
bigLabel.Position, bigLabel.Size = UDim2.fromOffset(110, 2), UDim2.new(1, -110, 0, 60)
limitText(bigLabel, 52)

-- where it comes from: one row per source (its picture, its name, +X%)
sourcesBox = Instance.new("Frame")
sourcesBox.Name = "Sources"
sourcesBox.BackgroundTransparency = 1
sourcesBox.Parent = content

-- this layer's odds: a header, then a row per rarity (name, without -> with)
oddsBox = Instance.new("Frame")
oddsBox.Name = "Odds"
oddsBox.BackgroundColor3 = Color3.fromRGB(10, 24, 48)
oddsBox.BackgroundTransparency = 0.35
oddsBox.Parent = content
UIKit.Corner(oddsBox, 14)

buyRow = Instance.new("Frame")
buyRow.Name = "Buy"
buyRow.BackgroundTransparency = 1
buyRow.Parent = content
feedback = UIKit.Label(content, "Feedback", "", 22, Colors.Gold)
feedback.TextXAlignment = Enum.TextXAlignment.Center
-- a luck boost's odds now and with it (its ODDS button), over the whole window: the same panel as the shop's
oddsPanel = OddsPanel.new(window.panel)

local function clear(parent: Instance)
	for _, child in parent:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function sources()
	local ok, list = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("LuckSources") or "[]")
	return if ok and type(list) == "table" then list else {}
end

local function sourceInfo(id: string)
	for _, source in LuckConfig.Sources do
		if source.Id == id then
			return source
		end
	end
	return { Id = id, Name = id, Icon = "Luck" }
end

-- the buy buttons: the item's picture, its name and honest label, ODDS (this layer's odds now and with it, in the
-- odds panel: a luck boost is a paid random item) and a price button (Roblox's live price). None where paid random
-- items are restricted (the server refuses them there too).
local busy = false
local function buy(key: string)
	if busy then
		return
	end
	busy = true
	feedback.Text = "..."
	local ok, reply = pcall(function()
		return remote:InvokeServer("Buy", key)
	end)
	busy = false
	if not ok or type(reply) ~= "table" then
		feedback.Text, feedback.TextColor3 = "The shop didn't answer. Try again.", Colors.Error
	else
		feedback.Text = tostring(reply.message or "")
		feedback.TextColor3 = if reply.ok then Colors.Good else Colors.Error
	end
end

local function paidRandomRestricted(): boolean
	return player:GetAttribute("PaidRandomItems") ~= "Allowed"
end

local BUY_KEYS = { "LuckPotion", "ServerLuck" }

local function currentLayer()
	local data = ClientState.Data()
	local level = player:GetAttribute("BlockLevel") or 1
	return LayerConfig.LayerForLevel(level, if data then data.MaxLayerOpened or LayerConfig.FloorLayer else LayerConfig.FloorLayer)
end

-- A luck boost's odds before purchase: this layer's rarity, variant and title odds now and with it (the odds panel).
local function showOdds(key: string, opener: GuiObject?)
	local product = MonetizationConfig.GetProduct(key)
	local source, bonus = LuckRules.ItemSource(product)
	if not product or not source or paidRandomRestricted() then
		return
	end
	local list = sources()
	local now = LuckRules.Multiplier(list)
	local luck = player:GetAttribute("Luck")
	now = if type(luck) == "number" then luck else now
	local with = LuckRules.WithItem(list, source, bonus)
	local layer = currentLayer()
	local yours = `Your luck: {LuckRules.MultiplierText(now)} now, {LuckRules.MultiplierText(with)} with it.`
	if with <= now + 1e-9 then
		yours ..= " (You already have this boost: another one adds time, not more luck.)"
	end
	local lines = { LuckRules.ItemLabel(bonus) }
	if product.Description then
		table.insert(lines, product.Description)
	end
	table.insert(lines, yours)
	table.insert(lines, `{layer.Name}: the odds of every normal block (not Mythic or Present Blocks).`)
	local pityNote = LuckOdds.PityNote() -- (the pity's promise: an Epic or better at least every 50 rescues)
	if pityNote then
		table.insert(lines, pityNote)
	end
	oddsPanel.Show({ Title = `{product.Name} odds`, Lines = lines, Sections = LuckOdds.Sections(layer, now, with), Note = LuckOdds.NOTE }, opener)
end

local function buildBuyRow()
	clear(buyRow)
	if paidRandomRestricted() then
		local none = UIKit.Label(buyRow, "Restricted", "Luck boosts aren't sold in your region (paid random items).", 22, Colors.Muted, true)
		none.TextXAlignment = Enum.TextXAlignment.Center
		none.Size = UDim2.fromScale(1, 1)
		return
	end
	local gap = 14
	local each = math.floor((layoutWidth - gap) / 2)
	local height = buyRow.Size.Y.Offset
	for index, key in BUY_KEYS do
		local product = MonetizationConfig.GetProduct(key)
		if product and shortLayout and (MonetizationConfig.IsLive(product) or IS_STUDIO) then
			-- (a phone: the items stacked, each its name and honest label on one row, ODDS and the price below)
			local _, bonus = LuckRules.ItemSource(product)
			local itemHeight = math.floor((height - 6) / 2)
			local y = (index - 1) * (itemHeight + 6)
			local width = buyRow.Size.X.Offset
			local rowA = itemHeight - 32 -- (the label's two lines at 18 units; the buttons 30 tall below)
			local name = UIKit.Label(buyRow, key .. "Name", product.Name, 22)
			name.Position, name.Size = UDim2.fromOffset(0, y), UDim2.fromOffset(math.floor(width * 0.38), rowA)
			limitText(name, 22)
			local label = UIKit.Label(buyRow, key .. "Label", LuckRules.ItemLabel(bonus), TEXT_MIN, Color3.fromRGB(150, 255, 160), true)
			label.TextSize = TEXT_MIN
			label.Position, label.Size = UDim2.fromOffset(math.floor(width * 0.41), y - 2), UDim2.fromOffset(width - math.floor(width * 0.41), rowA + 2)
			label.TextYAlignment = Enum.TextYAlignment.Top
			local odds = OddsPanel.Button(buyRow, "Frost")
			odds.Name = key .. "Odds"
			odds.Position, odds.Size = UDim2.fromOffset(0, y + rowA + 2), UDim2.fromOffset(math.floor(width * 0.5) - 3, itemHeight - rowA - 2)
			odds.Activated:Connect(function()
				showOdds(key, odds)
			end)
			local button, setPrice = ShowcaseKit.BuyButton(buyRow)
			button.Name = key .. "Buy"
			button.Position = UDim2.fromOffset(math.floor(width * 0.5) + 3, y + rowA + 2)
			button.Size = UDim2.fromOffset(width - math.floor(width * 0.5) - 3, itemHeight - rowA - 2)
			PriceCache.Watch(product, "Product", function(price: number?)
				if button.Parent then
					setPrice("Buy", PriceCache.Text(price), true)
				end
			end)
			button.Activated:Connect(function()
				buy(key)
			end)
		elseif product and (MonetizationConfig.IsLive(product) or IS_STUDIO) then
			local x = (index - 1) * (each + gap)
			local _, bonus = LuckRules.ItemSource(product)
			-- (three rows: the picture and name; the honest label across the whole width; ODDS and the price)
			local top = math.floor(height * 0.32)
			local picture = ShowcaseKit.Picture(buyRow, key .. "Picture", key)
			picture.Position, picture.Size = UDim2.fromOffset(x, 0), UDim2.fromOffset(top, top)
			picture.ClipsDescendants = true
			local textX = x
			local textWidth = each
			local name = UIKit.Label(buyRow, key .. "Name", product.Name, 24)
			name.Position, name.Size = UDim2.fromOffset(x + top + 6, 0), UDim2.fromOffset(each - top - 6, top)
			limitText(name, 24)
			local label = UIKit.Label(buyRow, key .. "Label", LuckRules.ItemLabel(bonus), TEXT_MIN, Color3.fromRGB(150, 255, 160))
			label.Position, label.Size = UDim2.fromOffset(x, top), UDim2.fromOffset(each, math.floor(height * 0.24))
			limitText(label, 20)
			local rowY = math.floor(height * 0.56)
			local odds = OddsPanel.Button(buyRow, "Frost")
			odds.Name = key .. "Odds"
			odds.Position, odds.Size = UDim2.fromOffset(textX, rowY), UDim2.fromOffset(math.floor(textWidth * 0.46), height - rowY)
			odds.Activated:Connect(function()
				showOdds(key, odds)
			end)
			local button, setPrice = ShowcaseKit.BuyButton(buyRow)
			button.Name = key .. "Buy"
			button.Position = UDim2.fromOffset(textX + math.floor(textWidth * 0.46) + 6, rowY)
			button.Size = UDim2.fromOffset(textWidth - math.floor(textWidth * 0.46) - 6, height - rowY)
			PriceCache.Watch(product, "Product", function(price: number?)
				if button.Parent then
					setPrice("Buy", PriceCache.Text(price), true)
				end
			end)
			button.Activated:Connect(function()
				buy(key)
			end)
		end
	end
end

function refresh()
	if not window.IsOpen() then
		return
	end
	local luck = player:GetAttribute("Luck")
	luck = if type(luck) == "number" then luck else 1
	bigLabel.Text = `LUCK {multiplierText(luck)}`
	local list = sources()
	local data = ClientState.Data()
	local level = player:GetAttribute("BlockLevel") or 1
	local layer = LayerConfig.LayerForLevel(level, if data then data.MaxLayerOpened or LayerConfig.FloorLayer else LayerConfig.FloorLayer)
	local restricted = player:GetAttribute("LuckRestricted") == true
	-- (rebuilt only when what it shows changes: the timers tick in place)
	local pityText = LuckOdds.PityText(player:GetAttribute("PityLeft"), player:GetAttribute("PityBlock") == true)
	local key = `{layoutWidth}x{layoutHeight}|{luck}|{HttpService:JSONEncode(list)}|{layer.Number}|{oddsMode}|{restricted}|{paidRandomRestricted()}|{pityText}`
	if key ~= shownKey then
		shownKey = key
		clear(sourcesBox)
		table.clear(sourceRows)
		local slots = #list + (if restricted then 1 else 0)
		local rowHeight = math.clamp(math.floor(sourcesBox.Size.Y.Offset / math.max(slots, 1)), if shortLayout then 22 else 36, 54)
		if #list == 0 then
			local none = UIKit.Label(sourcesBox, "None", "No luck yet: rebirth, or try a potion!", 22, Colors.Muted, true)
			none.Size = UDim2.new(1, 0, 0, 60)
		end
		for index, entry in list do
			local info = sourceInfo(entry.Source)
			local y = (index - 1) * rowHeight
			local iconKey = if info.Icon == "Rank" then `Rank{LuckRules.RankOf(data and data.Rebirths or 0)}` else info.Icon
			local picture = ShowcaseKit.Picture(sourcesBox, entry.Source .. "Icon", iconKey)
			picture.Position, picture.Size = UDim2.fromOffset(8, y + 2), UDim2.fromOffset(rowHeight - 8, rowHeight - 8)
			local bonus = UIKit.Label(sourcesBox, entry.Source .. "Bonus", `+{math.floor(entry.Bonus * 100 + 0.5)}%`, 30, Color3.fromRGB(150, 255, 160))
			bonus.Position, bonus.Size = UDim2.fromOffset(rowHeight + 2, y), UDim2.fromOffset(92, rowHeight - 4)
			limitText(bonus, 30)
			local name = UIKit.Label(sourcesBox, entry.Source .. "Name", info.Name, 22)
			name.Position, name.Size = UDim2.fromOffset(rowHeight + 98, y), UDim2.new(1, -(rowHeight + 98), 0, rowHeight - 4)
			limitText(name, 22)
			sourceRows[entry.Source] = name
		end
		if restricted then
			-- (luck boosts bought with Robux are paid random items: Lucky Ice and Server Luck don't apply here)
			local note = UIKit.Label(sourcesBox, "Restricted", "Lucky Ice and Server Luck don't apply in your region.", 18, Colors.Muted, true)
			note.TextSize = TEXT_MIN
			note.Position, note.Size = UDim2.fromOffset(8, #list * rowHeight), UDim2.new(1, -8, 0, rowHeight)
		end
		-- the odds: this layer's rarities, the variants or the titles (the tabs at the top), every row from LuckOdds
		clear(oddsBox)
		local width = oddsBox.Size.X.Offset
		local tabWidth = math.floor((width - 16 - 6 * (#LuckOdds.Modes - 1)) / #LuckOdds.Modes)
		local tabHeight = if shortLayout then 32 else 38
		for index, mode in LuckOdds.Modes do
			local tab = UIKit.Button(oddsBox, mode .. "Tab", string.upper(mode), if mode == oddsMode then "Go" else "Frost", 20)
			tab.Position, tab.Size = UDim2.fromOffset(8 + (index - 1) * (tabWidth + 6), 4), UDim2.fromOffset(tabWidth, tabHeight)
			tab.Activated:Connect(function()
				oddsMode = mode
				shownKey = nil
				refresh()
			end)
		end
		local luckA, luckB = 1, luck
		local headerText = if oddsMode == "Titles" then "Each title: no luck -> your luck" else `{layer.Name}: no luck -> your luck`
		local header = UIKit.Label(oddsBox, "Header", headerText, 20, Colors.Muted)
		header.Position, header.Size = UDim2.fromOffset(12, tabHeight + 6), UDim2.fromOffset(width - 24, if shortLayout then 22 else 28)
		limitText(header, 20)
		local top = if shortLayout then tabHeight + 30 else WIDE_TOP
		local noteHeight = if shortLayout then 42 else WIDE_NOTE
		local rowsA = LuckOdds.Rows(oddsMode, layer, luckA)
		local rowsB = LuckOdds.Rows(oddsMode, layer, luckB)
		-- (the RARITIES tab ends with the pity's promise on two rows' height: "EPIC OR BETTER" over "within 37 rescues
		-- from Ancient Ice", the server's PityLeft and PityBlock; six rarities and these two are the variants' eight rows)
		local pityRow = oddsMode == "Rarities" and pityText ~= nil
		local rowCount = #rowsA + (if pityRow then 2 else 0)
		local rowH = math.min(math.floor((oddsBox.Size.Y.Offset - top - noteHeight - 4) / math.max(rowCount, 1)), 44)
		local gapH = if shortLayout then 1 else 4 -- (each row's label is its height less this)
		for index, row in rowsA do
			local y = top + (index - 1) * rowH
			local colour = IceLooks.RarityColors[row.Id] or LuckOdds.VariantColours[row.Id] or (row.Colour) or Colors.Text
			-- (a title tier: "RARE x6", each title's odds)
			local label = string.upper((string.gsub(row.Name, " titles$", ""))) -- (a title tier: its name, each title's odds)
			-- (the name column the widest: "ABSOLUTE ZERO" at 13 px on a phone; the odds are short, "1 in 10T")
			local name = UIKit.Label(oddsBox, row.Id, label, 22, colour)
			name.Position, name.Size = UDim2.fromOffset(12, y), UDim2.fromOffset(math.floor(width * 0.36), rowH - gapH)
			limitText(name, 22)
			local a = row.Each or row.Chance
			local after = rowsB[index]
			local b = after and (after.Each or after.Chance) or a
			local before = UIKit.Label(oddsBox, row.Id .. "Without", LuckOdds.Compact(a), 22, Colors.Muted)
			before.TextXAlignment = Enum.TextXAlignment.Right
			before.Position, before.Size = UDim2.fromOffset(math.floor(width * 0.37), y), UDim2.fromOffset(math.floor(width * 0.26), rowH - gapH)
			limitText(before, 22)
			local better = b > a * (1 + 1e-9)
			local worse = b < a * (1 - 1e-9)
			local now = UIKit.Label(oddsBox, row.Id .. "With", (if better or worse then "→ " else "  ") .. LuckOdds.Compact(b), 24,
				if better then Color3.fromRGB(150, 255, 160) else Colors.Text)
			now.TextXAlignment = Enum.TextXAlignment.Right
			now.Position, now.Size = UDim2.fromOffset(math.floor(width * 0.63), y), UDim2.fromOffset(math.floor(width * 0.37) - 10, rowH - gapH)
			limitText(now, 24)
		end
		if pityRow then
			local y = top + #rowsA * rowH
			local pityColour = IceLooks.RarityColors[LayerConfig.Pity.Rarity] or Colors.Text
			local name = UIKit.Label(oddsBox, "PityName", LuckOdds.PityName(), 22, pityColour)
			name.Position, name.Size = UDim2.fromOffset(12, y), UDim2.fromOffset(width - 22, rowH - gapH)
			limitText(name, 22)
			local value = UIKit.Label(oddsBox, "PityLeft", pityText, 24, Color3.fromRGB(150, 255, 160))
			value.TextXAlignment = Enum.TextXAlignment.Right
			value.Position, value.Size = UDim2.fromOffset(12, y + rowH), UDim2.fromOffset(width - 22, rowH - gapH)
			limitText(value, 24)
		end
		local note = UIKit.Label(oddsBox, "Note", LuckOdds.NOTE, TEXT_MIN, Colors.Muted, true)
		note.TextSize = TEXT_MIN
		note.Position, note.Size = UDim2.new(0, 10, 1, -noteHeight - 6), UDim2.new(1, -20, 0, noteHeight)
		buildBuyRow()
	end
	-- the timers, in place: the potion's time left, Server Luck's
	local now = Workspace:GetServerTimeNow()
	local potionLabel = sourceRows.Potion
	if potionLabel then
		local endsAt = player:GetAttribute("LuckPotionEndsAt") or 0
		potionLabel.Text = `Luck Potion {clock(math.max(0, endsAt - now))}`
	end
	local serverLabel = sourceRows.ServerLuck
	if serverLabel then
		local endsAt = Workspace:GetAttribute("ServerLuckEndsAt") or 0
		serverLabel.Text = `Server Luck {clock(math.max(0, endsAt - now))}`
	end
end

-- Opens the window on a tab (LuckOdds.Modes) and, given a luck boost's key, its odds panel (now -> with it): the
-- BindableEvent LuckPreview under this script (the review shots).
local previewEvent = Instance.new("BindableEvent")
previewEvent.Name = "LuckPreview"
previewEvent.Parent = script
previewEvent.Event:Connect(function(itemKey, mode)
	if table.find(LuckOdds.Modes, mode) then
		oddsMode = mode
	end
	shownKey = nil
	if not window.IsOpen() then
		window.Open()
	end
	refresh()
	if type(itemKey) == "string" and MonetizationConfig.GetProduct(itemKey) then
		task.defer(showOdds, itemKey, buyRow:FindFirstChild(itemKey .. "Odds"))
	else
		oddsPanel.Hide()
	end
end)

-- the HUD's clover readout opens it
task.spawn(function()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD")
	local button = hud:WaitForChild("Root"):WaitForChild("LuckHolder"):WaitForChild("LuckButton") :: TextButton
	button.Activated:Connect(window.Toggle)
end)

local last = 0
RunService.Heartbeat:Connect(function()
	local t = os.clock()
	if t - last > 0.5 then
		last = t
		refresh()
	end
end)
for _, attribute in { "Luck", "LuckRestricted", "PaidRandomItems", "PityLeft", "PityBlock" } do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		refresh()
	end)
end
