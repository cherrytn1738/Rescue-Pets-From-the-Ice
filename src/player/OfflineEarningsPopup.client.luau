-- The Welcome Back screen (docs/GAME_DESIGN.md, "Screens"; its look: store-assets/visual-review/ui-redesign/welcome-back/
-- SPEC.md, the shared panel shell): pictures more than words. The clock over the corner, "Welcome Back!", one short
-- line, the crystal pile on a big reward tile with slowly turning gold rays behind it, the amount in big gold numbers
-- counting up, the time away in a pill; the x2 offer (Double Welcome Back: a rainbow offer button with "ONLY R$19"
-- hanging under it) and a big green Claim!. The server already paid the crystals (OfflineEarnings); this shows the
-- player's OfflineEarnings attribute ({ Amount, Seconds, Capped, Label, At } as JSON). x2 shows while the WelcomeBackOffer attribute
-- ({ Amount, Until }) says the offer is open; buying it goes through the shop's request (PurchaseRequest "Buy"), and
-- the server pays the saved amount once (WelcomeBack). Claim! closes the offer (PurchaseRequest "CloseOffer").
local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local OfflineEarningsRules = require(ReplicatedStorage.OfflineEarningsRules)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local PriceCache = require(script.Parent.PriceCache)

local localPlayer = Players.LocalPlayer
local purchaseRequest = ReplicatedStorage:WaitForChild("PurchaseRequest") :: RemoteFunction
local PRODUCT = MonetizationConfig.GetProduct("DoubleWelcomeBack")
local COUNT_UP_SECONDS = 0.9
local GOLD_RAYS = Color3.fromRGB(255, 214, 90)

local subtitle, burst, tile, pile, amountLabel, awayPill, awayLabel, doubleButton, claimButton, priceRow, setPrice, feedback, setFeedback
local amount, label = 0, "crystals"
local offer = nil -- { Amount, Until } while x2 can be bought
local buying, doubled = false, false
local waiting = false -- Roblox's purchase prompt is open (the server hides the offer meanwhile)
local waitVersion = 0
local spin = nil

local window
window = ShowcaseKit.Window("OfflineEarningsWindow", "Welcome Back!", {
	look = "Panel",
	cornerIcon = UIKit.IconImage("WelcomeClock"),
	width = 720,
	height = 640,
	-- gamepad: start on Claim!, never on the purchase
	firstSelection = function()
		return claimButton
	end,
	onLayout = function(width, height)
		-- a short window (a phone): the reward tile beside the amount and the time away, not above them
		local compact = height < 380
		local lineHeight = if compact then 28 else 34
		local amountHeight = if compact then 56 else 76
		local awayHeight = if compact then 36 else 42
		local buttonHeight = if compact then 64 else 80
		local showDouble = doubleButton.Visible
		local priceRoom = if showDouble then 26 else 0 -- (x2's price hangs under it)
		subtitle.Position, subtitle.Size = UDim2.fromOffset(0, 0), UDim2.fromOffset(width, lineHeight)
		local buttonsTop = height - priceRoom - buttonHeight
		local zoneTop = lineHeight + (if compact then 6 else 10)
		local size, tileX, tileY, columnX, columnWidth, amountTop
		if compact then
			local zone = math.max(60, buttonsTop - 10 - zoneTop)
			size = math.min(zone, 130)
			columnWidth = math.min(width - size - 20, 440)
			tileX = (width - (size + 20 + columnWidth)) / 2
			tileY = zoneTop + (zone - size) / 2
			columnX = tileX + size + 20 + columnWidth / 2
			amountTop = zoneTop + (zone - (amountHeight + 6 + awayHeight)) / 2
		else
			amountTop = buttonsTop - 18 - awayHeight - amountHeight
			local zone = math.max(70, amountTop - zoneTop - 10)
			size = math.min(zone, 230)
			tileX, tileY = width / 2 - size / 2, zoneTop + (zone - size) / 2
			columnX, columnWidth = width / 2, width
		end
		local awayY = amountTop + amountHeight + (if compact then 6 else 0) + awayHeight / 2
		amountLabel.Position, amountLabel.Size = UDim2.fromOffset(columnX, amountTop + amountHeight / 2), UDim2.fromOffset(columnWidth, amountHeight)
		awayPill.Position, awayPill.Size = UDim2.fromOffset(columnX, awayY), UDim2.fromOffset(0, awayHeight)
		feedback.Position = UDim2.fromOffset(columnX, awayY)
		-- the reward tile, the pile on it, the rays turning behind it
		tile.Position, tile.Size = UDim2.fromOffset(tileX, tileY), UDim2.fromOffset(size, size)
		pile.Size = UDim2.fromOffset(size * 0.86, size * 0.86)
		burst.Position = UDim2.fromOffset(tileX + size / 2, tileY + size / 2)
		burst.Size = UDim2.fromOffset(size * 2.2, size * 2.2)
		-- the buttons: x2 and Claim! side by side (Claim! alone, centred, without an offer)
		local claimWidth = math.min(if showDouble then 240 else 300, width * 0.4)
		local doubleWidth = math.min(330, width * 0.52)
		local gap = 28
		if showDouble then
			local total = doubleWidth + gap + claimWidth
			local left = (width - total) / 2
			doubleButton.Position, doubleButton.Size = UDim2.fromOffset(left + doubleWidth / 2, buttonsTop + buttonHeight / 2), UDim2.fromOffset(doubleWidth, buttonHeight)
			claimButton.Position = UDim2.fromOffset(left + doubleWidth + gap + claimWidth / 2, buttonsTop + buttonHeight / 2)
		else
			claimButton.Position = UDim2.fromOffset(width / 2, buttonsTop + buttonHeight / 2)
		end
		claimButton.Size = UDim2.fromOffset(claimWidth, buttonHeight)
	end,
	onClose = function()
		if spin then
			spin:Cancel()
			spin = nil
		end
		-- closing without buying (Claim!, X or B) closes the offer on the server
		if offer and not doubled and not buying then
			task.spawn(function()
				pcall(function()
					purchaseRequest:InvokeServer("CloseOffer", PRODUCT.Key)
				end)
			end)
		end
		offer = nil
	end,
})
local content = window.content

local P = UIKit.Theme.Panel
local function fs(size: number): number
	return math.floor(size * P.FontScale + 0.5)
end

subtitle = UIKit.Label(content, "Subtitle", "Your buildings kept breaking ice!", fs(26), P.Colours.Subtitle)
subtitle.TextXAlignment = Enum.TextXAlignment.Center
subtitle.Outline.Color, subtitle.Outline.Thickness = P.Colours.Outline, 3
UIKit.FitOneLine(subtitle, fs(26), 3)

-- the reward: the gold rays turning behind a big tile, the crystal pile on it
burst = ShowcaseKit.Picture(content, "Rays", "Sunburst")
burst.ImageColor3 = GOLD_RAYS
burst.ImageTransparency = 0.25
burst.ZIndex = 1
local tileFace
tile, tileFace = ShowcaseKit.Tile(content, "RewardTile")
tileFace:FindFirstChildOfClass("UIStroke").Thickness = 5
pile = ShowcaseKit.Picture(tileFace, "CrystalPile", "CrystalPile")
pile.Position = UDim2.fromScale(0.5, 0.5)
pile.ZIndex = 3

amountLabel = UIKit.Label(content, "Amount", "", fs(64), P.Colours.Amount)
amountLabel.AnchorPoint = Vector2.new(0.5, 0.5)
amountLabel.TextXAlignment = Enum.TextXAlignment.Center
amountLabel.ZIndex = 4
amountLabel.Outline.Color = P.Colours.Outline
UIKit.FitOneLine(amountLabel, fs(64), 7)

-- the time away: a dark pill with the clock
awayPill = Instance.new("Frame")
awayPill.Name = "AwayPill"
awayPill.AnchorPoint = Vector2.new(0.5, 0.5)
awayPill.AutomaticSize = Enum.AutomaticSize.X
awayPill.BackgroundColor3 = P.Colours.Input
awayPill.Parent = content
UIKit.Corner(awayPill, 21)
UIKit.Stroke(awayPill, P.Colours.InputOutline, 3)
do
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 8), UDim.new(0, 20)
	padding.Parent = awayPill
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = awayPill
	local clock = ShowcaseKit.Picture(awayPill, "Clock", "WelcomeClock")
	clock.AnchorPoint = Vector2.zero
	clock.Size = UDim2.fromOffset(34, 34)
	clock.LayoutOrder = 1
end
awayLabel = UIKit.Label(awayPill, "Away", "", fs(24))
awayLabel.AutomaticSize = Enum.AutomaticSize.X
awayLabel.Size = UDim2.new(0, 0, 1, 0)
awayLabel.TextTruncate = Enum.TextTruncate.None
awayLabel.Outline.Color, awayLabel.Outline.Thickness = P.Colours.Outline, 3
awayLabel.LayoutOrder = 2

-- a refused purchase: a red pill over the time away (never silent)
feedback, setFeedback = ShowcaseKit.Pill(content, "Feedback", 22)
feedback.AnchorPoint = Vector2.new(0.5, 0.5)
feedback.ZIndex = 8

-- x2: the offer button (rainbow, a lip, the price hanging under it); Claim!: the primary green button
doubleButton = UIKit.Button(content, "DoubleButton", "", "Gold", fs(34))
doubleButton.AnchorPoint = Vector2.new(0.5, 0.5)
UIKit.Chunky(doubleButton)
ShowcaseKit.Rainbow(doubleButton)
priceRow, setPrice = ShowcaseKit.OfferPrice(doubleButton)
priceRow.Position = UDim2.new(0.5, 0, 1, 4)
claimButton = UIKit.Button(content, "ClaimButton", "Claim!", "Buy", fs(36))
claimButton.AnchorPoint = Vector2.new(0.5, 0.5)

local function amountText(value: number): string
	return "+" .. NumberFormat.Short(value) .. (if label ~= "" then " " .. string.upper(label) else "")
end

-- Counts the amount up from `from` to `to` (ease-out), then a small pop.
local countVersion = 0
local function countUp(from: number, to: number)
	countVersion += 1
	local version = countVersion
	local started = os.clock()
	task.spawn(function()
		while version == countVersion do
			local t = math.min(1, (os.clock() - started) / COUNT_UP_SECONDS)
			local eased = 1 - (1 - t) ^ 3
			amountLabel.Text = amountText(from + (to - from) * eased)
			if t >= 1 then
				break
			end
			task.wait()
		end
		if version == countVersion then
			ShowcaseKit.PopIn(amountLabel, 0, 1.25)
		end
	end)
end

local function offerOpen(): boolean
	return offer ~= nil and not doubled and Workspace:GetServerTimeNow() < offer.Until
end

local function refreshOffer()
	local show = PRODUCT ~= nil and not doubled and (waiting or offerOpen())
	if doubleButton.Visible ~= show then
		doubleButton.Visible = show
		if window.IsOpen() then
			window.Layout() -- (Claim! moves to the centre, or back beside x2)
		end
	end
	if show then
		local busy = buying or waiting or offer == nil
		UIKit.SetButton(doubleButton, if busy then "..." else "x2  +" .. NumberFormat.Short(offer.Amount * 2), nil, not busy)
	end
end

local function readOffer()
	local raw = localPlayer:GetAttribute("WelcomeBackOffer")
	offer = nil
	if type(raw) == "string" then
		local ok, view = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and type(view) == "table" and type(view.Amount) == "number" and type(view.Until) == "number" then
			offer = view
		end
	end
end

if PRODUCT then
	setPrice(PRODUCT.ExpectedPrice)
	if MonetizationConfig.IsLive(PRODUCT) then
		setPrice(PriceCache.Get(PRODUCT.Id, Enum.InfoType.Product, PRODUCT.ExpectedPrice, setPrice))
	end
end

doubleButton.Activated:Connect(function()
	if buying or not offerOpen() or not doubleButton.Active then
		return
	end
	buying = true
	setFeedback(nil)
	refreshOffer()
	local ok, reply = pcall(function()
		return purchaseRequest:InvokeServer("Buy", PRODUCT.Key)
	end)
	buying = false
	if not ok or type(reply) ~= "table" or not reply.ok then
		setFeedback(if ok and type(reply) == "table" then tostring(reply.message) else "Try again in a moment.", "Red")
	elseif not doubled then
		-- the prompt is open: "..." until it's bought (PurchaseNotice) or closed (the offer comes back), at most 60 s
		waiting = true
		waitVersion += 1
		local version = waitVersion
		task.delay(60, function()
			if version == waitVersion and waiting then
				waiting = false
				refreshOffer()
			end
		end)
	end
	refreshOffer()
end)
claimButton.Activated:Connect(function()
	window.Close()
end)

-- The x2 arrived (the receipt was granted): count up to double, then close.
ReplicatedStorage:WaitForChild("PurchaseNotice").OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" or payload.Kind ~= "Purchased" or not PRODUCT or payload.Item ~= PRODUCT.Name then
		return
	end
	doubled = true
	doubleButton.Visible = false
	if window.IsOpen() then
		UIKit.PlaySound("Reward")
		countUp(amount, amount * 2)
		ShowcaseKit.PopIn(pile, 0, 0.6)
		UIKit.SetButton(claimButton, "Claim!", "Buy", true)
		task.delay(2.2, function()
			if window.IsOpen() then
				window.Close()
			end
		end)
	end
end)
localPlayer:GetAttributeChangedSignal("WelcomeBackOffer"):Connect(function()
	readOffer()
	if offer then
		waiting = false -- (the prompt closed without buying: x2 is back)
	end
	refreshOffer()
end)

local lastShown = nil
local function show()
	local raw = localPlayer:GetAttribute("OfflineEarnings")
	if type(raw) ~= "string" or raw == lastShown then
		return
	end
	local ok, info = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(info) ~= "table" or type(info.Amount) ~= "number" or info.Amount <= 0 then
		return
	end
	lastShown = raw
	local seconds = tonumber(info.Seconds) or 0
	amount = info.Amount
	label = if type(info.Label) == "string" then info.Label else ""
	doubled, buying, waiting = false, false, false
	setFeedback(nil)
	awayLabel.Text = `Away for {OfflineEarningsRules.Describe(seconds)}` .. (if info.Capped then ` (earns up to {OfflineEarningsRules.Describe(OfflineEarningsRules.Settings.CapSeconds / OfflineEarningsRules.Settings.Rate)})` else "")
	amountLabel.Text = "+0"
	-- let the join settle (the HUD appears first) while the screen's pictures load (at most a few seconds)
	local corner = window.panel:FindFirstChild("CornerIcon")
	local loaded = false
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ pile, burst, corner, doubleButton, claimButton, awayPill })
		end)
		loaded = true
	end)
	local waited = os.clock()
	task.wait(1)
	while not loaded and os.clock() - waited < 3 do
		task.wait(0.1)
	end
	readOffer()
	refreshOffer()
	window.Open()
	UIKit.PlaySound("Reward")
	-- the pop-in: the clock, the pile and its rays, the number, the buttons
	if corner then
		ShowcaseKit.PopIn(corner, 0.05, 0.2)
	end
	ShowcaseKit.PopIn(pile, 0.1)
	ShowcaseKit.PopIn(tileFace, 0.05, 0.6)
	ShowcaseKit.PopIn(burst, 0.1, 0.5)
	ShowcaseKit.PopIn(doubleButton, 0.35)
	ShowcaseKit.PopIn(claimButton, 0.45)
	burst.Rotation = 0
	spin = TweenService:Create(burst, TweenInfo.new(24, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 })
	spin:Play()
	countUp(0, amount)
	-- the offer ends while the screen is open: x2 goes
	task.spawn(function()
		while window.IsOpen() do
			refreshOffer()
			task.wait(1)
		end
	end)
end

localPlayer:GetAttributeChangedSignal("OfflineEarnings"):Connect(show)
task.spawn(show)
