-- The Build panel (docs/GAME_DESIGN.md, "Screens" and "How buildings, upgrades and pets look"; its design
-- store-assets/visual-review/ui-redesign/build/SPEC.md, in the panel shell): eight building cards, picture first: a big picture of the building, its name, the number owned big ("x12"), the
-- breaking it does each (the pick icon and "8/s each"), a bar for its share of building income, the detail pips (0-10)
-- and the price on its buy button; buy x1, x10, x100 or Max. A locked building shows only its dark silhouette and its
-- price until the player is close to affording it; the best building the player can afford now glows gold.
-- Prices come from EconomyRules on the server's display copies; the server checks every purchase
-- (BuyBuilding). Each card shows the building's picture at the tier you own (UITheme.Icons "Building_<Id>" for
-- tier 1, "Building_<Id>_T<n>" for the others, rendered from the station models), and once you own one, the next
-- tier as a glowing silhouette with the count it arrives at ("at x25"; a Legendary dark tower glows purple). A pill
-- beside the amount tabs shows your crystals (the HUD counter hides while a window is open); a purchase's answer
-- shows for a few seconds in a pill at the bottom.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local EconomyRules = require(ReplicatedStorage.EconomyRules)
local EffectsRules = require(ReplicatedStorage.EffectsRules)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local ClientState = require(script.Parent.ClientState)

local remote = ReplicatedStorage:WaitForChild("BuyBuilding") :: RemoteFunction
local Colors = UIKit.Colors

local ROW_HEIGHT = 128
local NARROW = 700 -- a card narrower than this (a small phone, the window beside the menu): the narrow layout below
local NARROW_HEIGHT = 156
local LIP = 6 -- (each card's cell holds the card and its hard lip under it: ShowcaseKit.CardCell)
local ICON = 120 -- the building's picture at the card's left (poking a little over its top)
local NEXT = 76 -- the next tier's silhouette, left of the buy button
local NEXT_GLOW = Color3.fromRGB(200, 245, 255) -- the light behind it (a Legendary's: the dark towers' purple)
local NEXT_GLOW_DARK = Color3.fromRGB(205, 120, 255)
local NEXT_SHADE = Color3.fromRGB(14, 18, 34)
local MESSAGE_SECONDS = 3
local REVEAL_SHARE = 0.25 -- a locked building shows once the player has this share of its price
local AMOUNTS = { { Id = "1", Name = "x1" }, { Id = "10", Name = "x10" }, { Id = "100", Name = "x100" }, { Id = "Max", Name = "Max" } }

local amount: any = 1
local tabs, list, feedback, setFeedback, crystals, setCrystals
local rows = {}
local messageToken = 0 -- (a purchase's answer shows for MESSAGE_SECONDS, unless a newer one replaced it)

-- The room the crystals pill takes beside the tabs (sized for the longest amount, "888.8Qa").
local function crystalsRoom(): number
	local size = crystals.Text.TextSize
	return TextService:GetTextSize("888.8Qa", size, crystals.Text.Font, Vector2.new(1e6, 1e6)).X + crystals.Size.Y.Offset + 48
end

local window = ShowcaseKit.Window("BuildWindow", "Build", {
	look = "Panel",
	cornerIcon = UIKit.IconImage("Build"),
	width = 940,
	height = 640,
	onLayout = function(width, height)
		-- the amount tabs share the row with the crystals pill on its right
		local room = crystalsRoom()
		tabs.frame.Position, tabs.frame.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(width - room, 56)
		local tabWidth = math.min(130, math.floor((width - room - 8 - 8 * (#AMOUNTS - 1)) / #AMOUNTS))
		for _, button in tabs.buttons do
			button.Size = UDim2.new(0, tabWidth, 1, -8)
		end
		crystals.Position = UDim2.fromOffset(width - 2, 28)
		list.Position, list.Size = UDim2.fromOffset(0, 64), UDim2.fromOffset(width, height - 68)
		feedback.Position = UDim2.fromOffset(width / 2, height - feedback.Size.Y.Offset / 2 - 10)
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
-- your crystals: a blue pill with the crystal beside the tabs; a purchase's answer: a pill at the bottom for a moment
crystals, setCrystals = ShowcaseKit.Pill(content, "Crystals", 20, "Crystal")
crystals.AnchorPoint = Vector2.new(1, 0.5)
feedback, setFeedback = ShowcaseKit.Pill(content, "Feedback", 20)
feedback.AnchorPoint = Vector2.new(0.5, 0.5)
feedback.ZIndex = 15
list = UIKit.Scroll(content, "List", "List")
ShowcaseKit.OpenList(list)

local function pips(level: number): string
	return string.rep("★", level) .. string.rep("☆", BuildingConfig.MaxDetailLevel - level)
end

-- the building's picture at a station tier (1-5), or its tier-1 picture if that tier has none
local function tierImage(building, tier: number): string?
	return (if tier > 1 then UIKit.IconImage(`Building_{building.Id}_T{tier}`) else nil) or UIKit.IconImage("Building_" .. building.Id)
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
	local cell, card = ShowcaseKit.CardCell(list, building.Id, "Blue")
	cell.LayoutOrder = order
	cell.Size = UDim2.new(1, -6, 0, ROW_HEIGHT + LIP)
	local title = UIKit.Label(card, "Name", building.Name, 30)
	local ownedLabel = UIKit.Label(card, "Owned", "", 44, Colors.Gold)
	ownedLabel.Outline.Thickness = 5
	local detail = ShowcaseKit.BreakingBonus(card, "Detail", 24, Colors.Muted)
	local detailText = detail:FindFirstChild("Text") :: TextLabel
	local pipLabel = UIKit.Label(card, "Pips", "", 18, Colors.Gold)
	local bar, setBar = UIKit.ProgressBar(card, "Share")
	ShowcaseKit.InputBar(bar)
	local buy = UIKit.Button(card, "BuyButton", "", "Buy", 26)
	local image = tierImage(building, 1)
	local icon = nil
	if image then
		icon = Instance.new("ImageLabel")
		icon.Name = "Icon"
		icon.BackgroundTransparency = 1
		icon.Image = image
		icon.ScaleType = Enum.ScaleType.Fit
		icon.Parent = card
	end
	-- the next tier: its dark silhouette lit from behind (the Sunburst rays, pulsing) and the count it arrives at
	local nextTier = Instance.new("Frame")
	nextTier.Name = "NextTier"
	nextTier.BackgroundTransparency = 1
	nextTier.Visible = false
	nextTier.Parent = card
	local nextGlow = Instance.new("ImageLabel")
	nextGlow.Name = "Glow"
	nextGlow.BackgroundTransparency = 1
	nextGlow.Image = UIKit.IconImage("Sunburst") or ""
	nextGlow.ScaleType = Enum.ScaleType.Fit
	nextGlow.AnchorPoint = Vector2.new(0.5, 0.5)
	nextGlow.Position = UDim2.fromScale(0.5, 0.45)
	nextGlow.Size = UDim2.fromScale(1.3, 1.3)
	nextGlow.ImageTransparency = 0.1
	nextGlow.ZIndex = 4
	nextGlow.Parent = nextTier
	TweenService:Create(nextGlow, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { ImageTransparency = 0.5 }):Play()
	local nextShape = Instance.new("ImageLabel")
	nextShape.Name = "Shape"
	nextShape.BackgroundTransparency = 1
	nextShape.ScaleType = Enum.ScaleType.Fit
	nextShape.Size = UDim2.fromScale(1, 1)
	nextShape.ImageColor3 = NEXT_SHADE
	nextShape.ZIndex = 6
	nextShape.Parent = nextTier
	local nextLabel = UIKit.Label(nextTier, "At", "", 20, Colors.Gold)
	nextLabel.TextXAlignment = Enum.TextXAlignment.Center
	nextLabel.Position, nextLabel.Size = UDim2.new(0, -12, 1, -22), UDim2.new(1, 24, 0, 24)
	nextLabel.ZIndex = 7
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
	local narrow = false -- a very narrow card: a taller row, each line on its own (layoutNarrow)
	-- The narrow card: the name on its own line, the count and the breaking (the next tier's silhouette at its right),
	-- the pips, then the share bar; a narrower buy button.
	local function layoutNarrow(width: number)
		local right, iconSize = 150, 96
		local left = if icon then iconSize + 16 else 18
		local text = width - right - left - 12
		cell.Size = UDim2.new(1, -6, 0, NARROW_HEIGHT + LIP)
		if icon then
			icon.Position, icon.Size = UDim2.fromOffset(4, (NARROW_HEIGHT - iconSize) / 2 - 6), UDim2.fromOffset(iconSize, iconSize)
		end
		local nextSize = 64
		nextTier.Position, nextTier.Size = UDim2.fromOffset(left + text - nextSize, 36), UDim2.fromOffset(nextSize, nextSize)
		title.Position, title.Size = UDim2.fromOffset(left, 6), UDim2.fromOffset(text, 34)
		ownedLabel.Position, ownedLabel.Size = UDim2.fromOffset(left, 40), UDim2.fromOffset(110, 44)
		detail.Position, detail.Size = UDim2.fromOffset(left + 114, 48), UDim2.fromOffset(math.max(60, text - 114 - nextSize - 8), 30)
		pipLabel.Position, pipLabel.Size = UDim2.fromOffset(left, 94), UDim2.fromOffset(text - nextSize - 8, 24)
		bar.Position, bar.Size = UDim2.fromOffset(left, 122), UDim2.fromOffset(text, 24)
		buy.Position, buy.Size = UDim2.fromOffset(width - right + 6, 18), UDim2.fromOffset(right - 16, NARROW_HEIGHT - 36)
	end
	function row.layout(width: number)
		local right = 210
		local left = if icon then ICON + 22 else 18
		compact = width - right - left - 22 < 520
		narrow = width < NARROW
		if narrow then
			layoutNarrow(width)
			return
		end
		cell.Size = UDim2.new(1, -6, 0, ROW_HEIGHT + LIP)
		if icon then
			icon.Position, icon.Size = UDim2.fromOffset(4, (ROW_HEIGHT - ICON) / 2 - 8), UDim2.fromOffset(ICON, ICON)
		end
		-- the next tier's silhouette sits over the title and detail lines' right end, above the share bar
		local nextRoom = NEXT + 14
		nextTier.Position, nextTier.Size = UDim2.fromOffset(width - right - NEXT - 6, 8), UDim2.fromOffset(NEXT, NEXT)
		title.Position, title.Size = UDim2.fromOffset(left, 8), UDim2.fromOffset(width - right - left - 22 - nextRoom, 36)
		ownedLabel.Position, ownedLabel.Size = UDim2.fromOffset(left, 42), UDim2.fromOffset(120, 44)
		detail.Position, detail.Size = UDim2.fromOffset(left + 124, 50), UDim2.fromOffset(math.max(120, width - right - left - 150 - nextRoom), 30)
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
		local tier = math.max(1, EffectsRules.TierFor(owned))
		if icon then
			icon.Image = tierImage(building, tier) or icon.Image
			icon.ImageColor3 = if show then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
			icon.ImageTransparency = if show then 0 else 0.35
		end
		-- the next tier, once you own one (none past the Legendary)
		local milestones = BuildingConfig.StationMilestones
		local nextImage = if show and owned > 0 and tier < #milestones then UIKit.IconImage(`Building_{building.Id}_T{tier + 1}`) else nil
		nextTier.Visible = nextImage ~= nil
		if nextImage then
			nextShape.Image = nextImage
			local legendary = tier + 1 == #milestones and BuildingConfig.DarkTowers[building.Id]
			nextGlow.ImageColor3 = if legendary then NEXT_GLOW_DARK else NEXT_GLOW
			nextLabel.Text = `at x{milestones[tier + 1]}`
		end
		ownedLabel.Text = if show then `x{owned}` else ""
		detail.Visible = show
		detailText.Text = `{NumberFormat.Rate(each)}/s` .. (if narrow then "" else " each") -- (the pick icon: the breaking it does)
		local toGo = BuildingConfig.MaxDetailLevel - level
		pipLabel.Text = if not show then ""
			elseif toGo <= 0 then pips(level) .. "  Masterwork"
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
		messageToken += 1
		local token = messageToken
		task.delay(MESSAGE_SECONDS, function()
			if messageToken == token then
				setFeedback(nil)
			end
		end)
		if ok and type(reply) == "table" then
			setFeedback(tostring(reply.message or ""), if reply.ok then "Green" else "Red")
			UIKit.PlaySound(if reply.ok then "BuyBuilding" else "Invalid")
			if reply.ok then
				-- the card flashes
				ShowcaseKit.SetCardPalette(card, "Ice")
			end
		else
			setFeedback("The server didn't answer. Try again.", "Red")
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
	setCrystals(NumberFormat.Short(data.Crystals), "Blue")
end

ClientState.Changed(refreshAll)
UIKit.MenuButton("Build").Activated:Connect(function()
	window.Toggle()
	messageToken += 1
	setFeedback(nil)
	local data = ClientState.Data()
	if data then
		refreshAll(data)
	end
end)
