-- The Luck panel (docs/GAME_DESIGN.md, "Luck"), opened by the HUD's clover readout: your luck, where it comes from
-- (pictures and numbers), this layer's odds per rarity without and with your luck (rarities get its square root,
-- LuckRules.RarityLuck) or, by the odds' switch, every variant's "1 in X" (the full multiplier), and buttons for the Luck Potion and
-- Server Luck. Display only: the server works luck out (LuckService: the player's Luck and LuckSources attributes) and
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
local LuckRules = require(ReplicatedStorage.LuckRules)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local VariantConfig = require(ReplicatedStorage.VariantConfig)
local VariantRules = require(ReplicatedStorage.VariantRules)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local PriceCache = require(script.Parent:WaitForChild("PriceCache"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("PurchaseRequest") :: RemoteFunction
local Colors = UIKit.Colors
local IS_STUDIO = RunService:IsStudio()
local TEXT_MIN = 18 -- units (13.5 px on a phone's window scale)

local big, bigLabel, sourcesBox, oddsBox, buyRow, feedback
local sourceRows, oddsRows = {}, {}
local refresh
local oddsMode = "Rarities" -- or "Variants": the odds box's switch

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
	limit.MinTextSize, limit.MaxTextSize = TEXT_MIN, max
	limit.Parent = label
end

local layoutWidth, layoutHeight = 760, 420
local window = ShowcaseKit.Window("LuckWindow", "Luck", {
	cornerIcon = UIKit.Theme.Icons.Luck,
	width = 780,
	height = 470,
	onLayout = function(width, height)
		layoutWidth, layoutHeight = width, height
		local left = math.floor(width * 0.42)
		local buyHeight = if height < 300 then 58 else 72
		big.Position, big.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(left, 64)
		sourcesBox.Position, sourcesBox.Size = UDim2.fromOffset(0, 70), UDim2.fromOffset(left, height - 70 - buyHeight - 24)
		oddsBox.Position, oddsBox.Size = UDim2.fromOffset(left + 14, 0), UDim2.fromOffset(width - left - 14, height - buyHeight - 12)
		buyRow.Position, buyRow.Size = UDim2.fromOffset(0, height - buyHeight), UDim2.fromOffset(width, buyHeight)
		feedback.Position, feedback.Size = UDim2.fromOffset(0, height - buyHeight - 30), UDim2.fromOffset(width, 26)
		if refresh then
			refresh()
		end
	end,
	onOpen = function()
		feedback.Text = ""
		refresh()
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

-- the buy buttons: the item's picture, its name and a price button (Roblox's live price)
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

local function buildBuyRow()
	clear(buyRow)
	local keys = { "LuckPotion", "ServerLuck" }
	local gap = 14
	local each = math.floor((layoutWidth - gap) / 2)
	local height = buyRow.Size.Y.Offset
	for index, key in keys do
		local product = MonetizationConfig.GetProduct(key)
		if product and (MonetizationConfig.IsLive(product) or IS_STUDIO) then
			local x = (index - 1) * (each + gap)
			local picture = ShowcaseKit.Picture(buyRow, key .. "Picture", key)
			picture.Position, picture.Size = UDim2.fromOffset(x + 4, 4), UDim2.fromOffset(height - 8, height - 8)
			picture.ClipsDescendants = true
			local name = UIKit.Label(buyRow, key .. "Name", product.Name, 26)
			name.Position, name.Size = UDim2.fromOffset(x + height + 6, 0), UDim2.fromOffset(each - height - 6, math.floor(height * 0.42))
			limitText(name, 26)
			local button, setPrice = ShowcaseKit.BuyButton(buyRow)
			button.Name = key .. "Buy"
			button.Position = UDim2.fromOffset(x + height + 6, math.floor(height * 0.44))
			button.Size = UDim2.fromOffset(each - height - 6, height - math.floor(height * 0.44))
			local function showPrice(price: number)
				if button.Parent then
					setPrice("Buy", tostring(price), true)
				end
			end
			showPrice(if MonetizationConfig.IsLive(product)
				then PriceCache.Get(product.Id, Enum.InfoType.Product, product.ExpectedPrice, showPrice)
				else product.ExpectedPrice)
			button.Activated:Connect(function()
				buy(key)
			end)
		end
	end
end

local shownKey = nil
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
	-- (rebuilt only when what it shows changes: the timers tick in place)
	local key = `{layoutWidth}x{layoutHeight}|{luck}|{HttpService:JSONEncode(list)}|{layer.Number}`
	if key ~= shownKey then
		shownKey = key
		clear(sourcesBox)
		table.clear(sourceRows)
		local rowHeight = math.clamp(math.floor(sourcesBox.Size.Y.Offset / math.max(#list, 1)), 36, 54)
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
		-- the odds: this layer's rarities, or the variants (the button at the top right switches)
		clear(oddsBox)
		local width = oddsBox.Size.X.Offset
		local switchWidth = math.min(170, math.floor(width * 0.42))
		local header = UIKit.Label(oddsBox, "Header", if oddsMode == "Variants" then "Variants" else layer.Name, 24, Colors.Muted)
		header.Position, header.Size = UDim2.fromOffset(12, 6), UDim2.fromOffset(width - switchWidth - 30, 34)
		limitText(header, 24)
		local switch = UIKit.Button(oddsBox, "OddsSwitch", if oddsMode == "Variants" then "RARITIES" else "VARIANTS", "Frost", 22)
		switch.Position, switch.Size = UDim2.fromOffset(width - switchWidth - 8, 4), UDim2.fromOffset(switchWidth, 40)
		switch.Activated:Connect(function()
			oddsMode = if oddsMode == "Variants" then "Rarities" else "Variants"
			shownKey = nil
			refresh()
		end)
		local top = 48
		local without, with = BlockRules.Odds(layer), BlockRules.Odds(layer, luck)
		if oddsMode == "Variants" then
			without = {} -- (no rarity rows)
			-- every variant's "1 in X": without luck, then with it (the full multiplier)
			local base, lucky = VariantRules.Odds(1), VariantRules.Odds(luck)
			local rows = {}
			for index, entry in base do
				if entry.Id ~= "Normal" then
					table.insert(rows, { Id = entry.Id, Before = entry.Chance, After = lucky[index].Chance })
				end
			end
			local rowH = math.min(math.floor((oddsBox.Size.Y.Offset - top - 6) / #rows), 46)
			local function short(chance: number): string
				local x = VariantRules.OneIn(chance)
				return if x then (string.gsub(VariantRules.Format(x), "^1 in ", "")) else "–"
			end
			for index, row in rows do
				local y = top + (index - 1) * rowH
				local variant = VariantRules.Get(row.Id)
				local name = UIKit.Label(oddsBox, row.Id, string.upper(variant.Name), 24, VariantConfig.BadgeColours[row.Id] or Colors.Text)
				name.Position, name.Size = UDim2.fromOffset(12, y), UDim2.fromOffset(math.floor(width * 0.38), rowH - 4)
				limitText(name, 24)
				local before = UIKit.Label(oddsBox, row.Id .. "Without", short(row.Before), 24, Colors.Muted)
				before.TextXAlignment = Enum.TextXAlignment.Right
				before.Position, before.Size = UDim2.fromOffset(math.floor(width * 0.38), y), UDim2.fromOffset(math.floor(width * 0.28), rowH - 4)
				limitText(before, 24)
				local better = row.After > row.Before * (1 + 1e-9)
				local now = UIKit.Label(oddsBox, row.Id .. "With", (if better then "→ " else "  ") .. short(row.After), 26,
					if better then Color3.fromRGB(150, 255, 160) else Colors.Text)
				now.TextXAlignment = Enum.TextXAlignment.Right
				now.Position, now.Size = UDim2.fromOffset(math.floor(width * 0.66), y), UDim2.fromOffset(math.floor(width * 0.34) - 12, rowH - 4)
				limitText(now, 26)
			end
		end
		local rowH = math.min(math.floor((oddsBox.Size.Y.Offset - top - 6) / math.max(#without, 1)), 50)
		for index, entry in without do
			local y = top + (index - 1) * rowH
			local colour = IceLooks.RarityColors[entry.Rarity] or Colors.Text
			local rarity = UIKit.Label(oddsBox, entry.Rarity, string.upper(entry.Rarity), 24, colour)
			rarity.Position, rarity.Size = UDim2.fromOffset(12, y), UDim2.fromOffset(math.floor(width * 0.42), rowH - 4)
			limitText(rarity, 24)
			local before = UIKit.Label(oddsBox, entry.Rarity .. "Without", percentText(entry.Percent), 24, Colors.Muted)
			before.TextXAlignment = Enum.TextXAlignment.Right
			before.Position, before.Size = UDim2.fromOffset(math.floor(width * 0.42), y), UDim2.fromOffset(math.floor(width * 0.22), rowH - 4)
			limitText(before, 24)
			local after = with[index].Percent
			local better = after > entry.Percent + 1e-9
			local now = UIKit.Label(oddsBox, entry.Rarity .. "With", (if better then "→ " else "  ") .. percentText(after), 28,
				if better then Color3.fromRGB(150, 255, 160) else Colors.Text)
			now.TextXAlignment = Enum.TextXAlignment.Right
			now.Position, now.Size = UDim2.fromOffset(math.floor(width * 0.64), y), UDim2.fromOffset(math.floor(width * 0.34) - 12, rowH - 4)
			limitText(now, 28)
		end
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
player:GetAttributeChangedSignal("Luck"):Connect(function()
	refresh()
end)
