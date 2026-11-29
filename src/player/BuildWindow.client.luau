-- The Build panel (docs/GAME_DESIGN.md, "Screens" and "How buildings, upgrades and pets look"):
-- eight building cards, picture first: a big picture of the building, its name, the number owned big ("x12"), the
-- breaking it does each (the pick icon and "8/s each"), a bar for its share of building income, the detail pips (0-10)
-- and the price on its buy button; buy x1, x10, x100 or Max. A locked building shows only its dark silhouette and its
-- price until the player is close to affording it; the best building the player can afford now glows gold.
-- Prices come from EconomyRules on the server's display copies; the server checks every purchase
-- (BuyBuilding). Each card shows the building's icon (UITheme.Icons "Building_<Id>", rendered from its
-- tier-1 model). The bottom line shows your crystals (the HUD counter hides while a window is open),
-- or for a few seconds the answer to a purchase.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local ClientState = require(script.Parent.ClientState)

local remote = ReplicatedStorage:WaitForChild("BuyBuilding") :: RemoteFunction
local Colors = UIKit.Colors

local ROW_HEIGHT = 128
local ICON = 120 -- the building's picture at the card's left (poking a little over its top)
local MESSAGE_SECONDS = 3
local REVEAL_SHARE = 0.25 -- a locked building shows once the player has this share of its price
local AMOUNTS = { { Id = "1", Name = "x1" }, { Id = "10", Name = "x10" }, { Id = "100", Name = "x100" }, { Id = "Max", Name = "MAX" } }

local amount: any = 1
local tabs, list, feedback
local rows = {}
local messageUntil = 0 -- the feedback line shows a purchase's answer until then, then your crystals

local window = ShowcaseKit.Window("BuildWindow", "Build", {
	width = 940,
	height = 640,
	onLayout = function(width, height)
		tabs.frame.Position, tabs.frame.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(width, 56)
		feedback.Position, feedback.Size = UDim2.fromOffset(0, height - 30), UDim2.fromOffset(width, 28)
		list.Position, list.Size = UDim2.fromOffset(0, 64), UDim2.fromOffset(width, height - 100)
		for _, row in rows do
			row.layout(width - 30)
		end
	end,
})
local content = window.content

tabs = UIKit.Tabs(content, AMOUNTS, function(id)
	amount = if id == "Max" then "Max" else tonumber(id)
	local data = ClientState.Data()
	if data then
		for _, row in rows do
			row.refresh(data)
		end
	end
end, 120)
tabs.Select("1")
feedback = UIKit.Label(content, "Feedback", "", 22, Colors.Gold)
feedback.TextXAlignment = Enum.TextXAlignment.Center
list = UIKit.Scroll(content, "List", "List")

local function pips(level: number): string
	return string.rep("★", level) .. string.rep("☆", BuildingConfig.MaxDetailLevel - level)
end

local function revealed(data, order: number, building): boolean
	if (data.Buildings[building.Id] or 0) > 0 or order == 1 then
		return true
	end
	local previous = BuildingConfig.Buildings[order - 1]
	return (data.Buildings[previous.Id] or 0) > 0 or data.Crystals >= building.BaseCost * REVEAL_SHARE
end

local busy = false
for order, building in BuildingConfig.Buildings do
	local card = ShowcaseKit.Card(list, building.Id, "Blue")
	card.LayoutOrder = order
	card.Size = UDim2.new(1, -6, 0, ROW_HEIGHT)
	local title = UIKit.Label(card, "Name", building.Name, 30)
	local ownedLabel = UIKit.Label(card, "Owned", "", 44, Colors.Gold)
	ownedLabel.Outline.Thickness = 5
	local detail = ShowcaseKit.BreakingBonus(card, "Detail", 24, Colors.Muted)
	local detailText = detail:FindFirstChild("Text") :: TextLabel
	local pipLabel = UIKit.Label(card, "Pips", "", 18, Colors.Gold)
	local bar, setBar = UIKit.ProgressBar(card, "Share")
	local buy = UIKit.Button(card, "BuyButton", "", "Buy", 26)
	local image = UIKit.IconImage("Building_" .. building.Id)
	local icon = nil
	if image then
		icon = Instance.new("ImageLabel")
		icon.Name = "Icon"
		icon.BackgroundTransparency = 1
		icon.Image = image
		icon.ScaleType = Enum.ScaleType.Fit
		icon.Parent = card
	end
	for _, item in { title, ownedLabel, pipLabel, bar, buy, icon } do
		item.ZIndex = 5
	end
	for _, item in detail:GetChildren() do
		if item:IsA("GuiObject") then
			item.ZIndex = 5
		end
	end

	local row = {}
	local compact = false -- a narrow card (phones): shorter captions on the pips and the share bar
	function row.layout(width: number)
		local right = 210
		local left = if icon then ICON + 22 else 18
		compact = width - right - left - 22 < 520
		if icon then
			icon.Position, icon.Size = UDim2.fromOffset(4, (ROW_HEIGHT - ICON) / 2 - 8), UDim2.fromOffset(ICON, ICON)
		end
		title.Position, title.Size = UDim2.fromOffset(left, 8), UDim2.fromOffset(width - right - left - 22, 36)
		ownedLabel.Position, ownedLabel.Size = UDim2.fromOffset(left, 42), UDim2.fromOffset(120, 44)
		detail.Position, detail.Size = UDim2.fromOffset(left + 124, 50), UDim2.fromOffset(math.max(120, width - right - left - 150), 30)
		pipLabel.Position, pipLabel.Size = UDim2.fromOffset(left, 90), UDim2.fromOffset(width * 0.5 - left + 8, 26)
		bar.Position, bar.Size = UDim2.fromOffset(width * 0.5, 86), UDim2.fromOffset(math.max(80, width * 0.5 - right - 10), 26)
		buy.Position, buy.Size = UDim2.fromOffset(width - right + 6, 18), UDim2.fromOffset(right - 16, ROW_HEIGHT - 36)
	end
	function row.refresh(data, best: string?, totalDps: number?)
		local owned = data.Buildings[building.Id] or 0
		local show = revealed(data, order, building)
		local count, cost = EconomyRules.BuildingPurchase(data, building.Id, amount)
		local dps = EconomyRules.BuildingDps(data, building.Id)
		local each = building.DamagePerSecond * (2 ^ EconomyRules.BuildingUpgradeCount(data, building.Id))
		local level = EconomyRules.DetailLevel(data, building.Id)
		-- a locked building: only its dark silhouette and its price
		title.Text = if show then building.Name else ""
		if icon then
			icon.ImageColor3 = if show then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
			icon.ImageTransparency = if show then 0 else 0.35
		end
		ownedLabel.Text = if show then `x{owned}` else ""
		detail.Visible = show
		detailText.Text = `{NumberFormat.Rate(each)}/s each` -- (the pick icon: the breaking it does)
		local toGo = BuildingConfig.MaxDetailLevel - level
		pipLabel.Text = if not show then ""
			elseif toGo <= 0 then pips(level) .. "  MASTERWORK"
			elseif level > 0 then pips(level) .. (if compact then `  {toGo} more` else `  {toGo} more to Masterwork`)
			else pips(level)
		bar.Visible = show and owned > 0
		local share = if totalDps and totalDps > 0 then dps / totalDps else 0
		setBar(share, `{math.floor(share * 100 + 0.5)}%` .. (if compact then " of income" else " of building income"))
		local affordable = data.Crystals >= cost
		UIKit.SetButton(buy, (if count > 1 then `x{count}\n` else "") .. "💎 " .. NumberFormat.Short(cost),
			if affordable and show then "Buy" else "Done", affordable and show)
		ShowcaseKit.SetCardPalette(card, if not show then "Locked" elseif best == building.Id then "Gold" elseif owned > 0 then "Blue" else "Slate")
	end
	rows[building.Id] = row

	buy.Activated:Connect(function()
		if busy or not buy.Active then
			return
		end
		busy = true
		local ok, reply = pcall(function()
			return remote:InvokeServer(building.Id, amount)
		end)
		busy = false
		messageUntil = os.clock() + MESSAGE_SECONDS
		if ok and type(reply) == "table" then
			feedback.Text = tostring(reply.message or "")
			feedback.TextColor3 = if reply.ok then Colors.Good else Colors.Error
			UIKit.PlaySound(if reply.ok then "BuyBuilding" else "Invalid")
			if reply.ok then
				-- the card flashes
				ShowcaseKit.SetCardPalette(card, "Ice")
			end
		else
			feedback.Text = "The server didn't answer. Try again."
			feedback.TextColor3 = Colors.Error
		end
	end)
end

local function refreshAll(data)
	if not window.IsOpen() then
		return
	end
	-- the "next affordable" building: the most expensive one the player can buy right now
	local best = nil
	for _, building in BuildingConfig.Buildings do
		if data.Crystals >= BuildingConfig.Cost(building, data.Buildings[building.Id] or 0) then
			best = building.Id
		end
	end
	local total = EconomyRules.TotalBuildingDps(data)
	for _, row in rows do
		row.refresh(data, best, total)
	end
	if os.clock() >= messageUntil then
		feedback.Text = `You have 💎 {NumberFormat.Short(data.Crystals)} crystals`
		feedback.TextColor3 = Colors.Gold
	end
end

ClientState.Changed(refreshAll)
UIKit.MenuButton("Build").Activated:Connect(function()
	window.Toggle()
	messageUntil = 0
	local data = ClientState.Data()
	if data then
		refreshAll(data)
	end
end)
