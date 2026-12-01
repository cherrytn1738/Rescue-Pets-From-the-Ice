-- The Shatter Now offer (docs/GAME_DESIGN.md, "Monetization" and "Gameplay view"): a button on the right edge while a
-- block stands on your mound and you're in your own plot. Picture-first: an ice block cracking apart with a lightning
-- burst (ShatterBurst) sticking out past its left edge, "SHATTER NOW!" in big chunky white letters (a thick dark outline,
-- a slight tilt) on a hot orange-red button with a gold rim, and the price as a green Robux pill on its corner. Not
-- during the tutorial: a new player's first blocks break in a minute, and the tutorial's spotlight is on them. When a
-- Rare or better creature is inside (the glowing blocks are when it sells), it's bigger and a tag in the rarity's colour
-- hangs under it ("EPIC inside!" with the creature's silhouette). A shine sweeps across it once every 8 seconds; it
-- never wiggles, bounces or pulses. Pressing it asks the server to buy the ShatterNow product
-- (PurchaseRequest); the server checks everything and the receipt breaks the block. Hidden in a live game until the
-- product has a real id.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local IceLooks = require(ReplicatedStorage.IceLooks)
local MapConfig = require(ReplicatedStorage.MapConfig)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local Banners = require(script.Parent.Banners)
local ClientState = require(script.Parent.ClientState)
local Effects = require(script.Parent.Effects)
local PriceCache = require(script.Parent.PriceCache)

local PRODUCT = MonetizationConfig.GetProduct("ShatterNow")
local BIG_FROM = "Rare" -- this rarity and rarer: the big offer with its tag
local BIG_SCALE = 1.25
local GOLD_RIM = Color3.fromRGB(255, 214, 70)
local SHINE_EVERY = 8 -- seconds between shines (calm: no wiggle, no pulse)
local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("PurchaseRequest") :: RemoteFunction

if not PRODUCT or (not RunService:IsStudio() and not MonetizationConfig.IsLive(PRODUCT)) then
	return
end

local rarityRank = {}
for index, rarity in CreatureConfig.Rarities do
	rarityRank[rarity.Id] = index
end

local _, root = UIKit.Screen("ShatterOffer", 6)
local holder = Instance.new("Frame")
holder.Name = "Offer"
holder.BackgroundTransparency = 1
holder.AnchorPoint = Vector2.new(1, 0.5)
holder.Position = UDim2.new(1, -16, 0.6, 0)
holder.Size = UDim2.fromOffset(320, 92)
holder.Visible = false
holder.Parent = root
local scale = Instance.new("UIScale")
scale.Parent = holder

local button = UIKit.Button(holder, "ShatterNowButton", "SHATTER\nNOW!", "Shatter", 40)
button.Size = UDim2.fromScale(1, 1)
local visual = button:FindFirstChild("Visual") :: Frame
UIKit.Rim(visual, 4, GOLD_RIM, 4, 0, 14) -- the gold rim
-- the words: big, white, a thick dark outline, a slight tilt, clear of the picture on the left
local caption = visual:FindFirstChild("Caption") :: TextLabel
caption.Position, caption.Size = UDim2.fromOffset(84, 4), UDim2.new(1, -160, 1, -12) -- (clear of the price pill)
caption.Rotation = -4
caption.Outline.Thickness = 5
-- the picture, sticking out past the left edge
local picture = ShowcaseKit.Picture(button, "Burst", "ShatterBurst")
picture.Position, picture.Size = UDim2.new(0, 14, 0.45, 0), UDim2.fromOffset(150, 150)
picture.ZIndex = 8
-- the price: a green Robux pill on the top-right corner
local pill, setPrice = ShowcaseKit.RobuxBadge(visual)
pill.AnchorPoint = Vector2.new(1, 0.5)
pill.Position = UDim2.new(1, 22, 0, 2)
pill.Rotation = 6
for _, item in pill:GetDescendants() do
	if item:IsA("GuiObject") then
		item.ZIndex = 9
	end
end
pill.ZIndex = 9
-- the shine: a band of light sweeping across the face now and then
local shineClip = Instance.new("Frame")
shineClip.Name = "ShineClip"
shineClip.BackgroundTransparency = 1
shineClip.ClipsDescendants = true
shineClip.Size = UDim2.new(1, 0, 1, -6)
shineClip.ZIndex = 3
shineClip.Parent = visual
local shine = Instance.new("Frame")
shine.Name = "Shine"
shine.BackgroundColor3 = Color3.new(1, 1, 1)
shine.BorderSizePixel = 0
shine.AnchorPoint = Vector2.new(0.5, 0.5)
shine.Size = UDim2.new(0, 46, 2, 0)
shine.Rotation = 22
shine.Position = UDim2.fromScale(-0.3, 0.5)
shine.ZIndex = 3
shine.Parent = shineClip
local shineFade = Instance.new("UIGradient")
shineFade.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.5, 0.45),
	NumberSequenceKeypoint.new(1, 1),
})
shineFade.Parent = shine
-- the rarity tag under it (Rare and better): "EPIC inside!" with the creature's silhouette
local tag = Instance.new("Frame")
tag.Name = "RarityTag"
tag.AnchorPoint = Vector2.new(0.5, 0)
tag.Position = UDim2.new(0.5, 22, 1, 4)
tag.Size = UDim2.fromOffset(210, 44)
tag.BackgroundColor3 = Color3.new(1, 1, 1)
tag.Visible = false
tag.Parent = holder
UIKit.Corner(tag, 22)
UIKit.Stroke(tag, UIKit.Colors.Outline, 4)
local tagFace = UIKit.Gradient(tag, Color3.new(1, 1, 1), Color3.new(1, 1, 1))
local silhouette = ShowcaseKit.Picture(tag, "Creature", nil)
silhouette.Position, silhouette.Size = UDim2.new(0, 26, 0.5, -2), UDim2.fromOffset(52, 52)
silhouette.ImageColor3 = Color3.fromRGB(14, 22, 40)
silhouette.ZIndex = 2
local tagText = UIKit.Label(tag, "Text", "", 28)
tagText.Position, tagText.Size = UDim2.fromOffset(54, 2), UDim2.new(1, -62, 1, -4)
tagText.TextXAlignment = Enum.TextXAlignment.Center
tagText.TextScaled = true
tagText.ZIndex = 2

local price = PRODUCT.ExpectedPrice
setPrice(price)
if MonetizationConfig.IsLive(PRODUCT) then
	price = PriceCache.Get(PRODUCT.Id, Enum.InfoType.Product, PRODUCT.ExpectedPrice, function(live)
		price = live
		setPrice(live)
	end)
	setPrice(price)
end

local function inOwnPlot(index: number?): boolean
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if type(index) ~= "number" or not rootPart then
		return false
	end
	local at = MapConfig.PlotCFrame(index):PointToObjectSpace(rootPart.Position)
	local half = MapConfig.PlotSize / 2 + MapConfig.TapMargin
	return math.abs(at.X) <= half and math.abs(at.Z) <= half
end

local busy = false
button.Activated:Connect(function()
	if busy then
		return
	end
	busy = true
	local ok, reply = pcall(function()
		return remote:InvokeServer("Buy", PRODUCT.Key)
	end)
	busy = false
	if not ok or type(reply) ~= "table" then
		Banners.Toast("The server didn't answer. Try again.", Color3.fromRGB(255, 120, 120))
	elseif not reply.ok and reply.message and reply.message ~= "" then
		Banners.Toast(reply.message, Color3.fromRGB(255, 120, 120))
	end
end)

local shownCreature = nil
RunService.RenderStepped:Connect(function()
	local index = player:GetAttribute("PlotIndex")
	local plots = Workspace:FindFirstChild("Plots")
	local plot = if type(index) == "number" and plots then plots:FindFirstChild("Plot" .. index) else nil
	local block = if plot then plot:FindFirstChild("Block") else nil
	-- (typeof: an error "index boolean" was seen twice at join in a streaming test; never index a non-Instance)
	local present = typeof(block) == "Instance" and block:GetAttribute("Present") == true
	local data = ClientState.Data()
	local tutorialDone = data ~= nil and (data.TutorialStep or 5) >= 5
	holder.Visible = present and tutorialDone and inOwnPlot(index) and not UIKit.AnyWindowOpen()
	if not holder.Visible then
		return
	end
	local rarity = block:GetAttribute("Rarity") or ""
	local big = (rarityRank[rarity] or 1) >= rarityRank[BIG_FROM]
	tag.Visible = big
	if big then
		local colour = IceLooks.RarityColors[rarity] or Color3.new(1, 1, 1)
		tagFace.Color = ColorSequence.new(colour:Lerp(Color3.new(1, 1, 1), 0.25), colour:Lerp(Color3.new(0, 0, 0), 0.25))
		tagText.Text = `{string.upper(rarity)} inside!`
		local creatureId = block:GetAttribute("CreatureId")
		if creatureId ~= shownCreature then
			shownCreature = creatureId
			ShowcaseKit.SetPicture(silhouette, if creatureId then "Creature_" .. creatureId else nil)
			silhouette.ImageColor3 = Color3.fromRGB(14, 22, 40)
		end
	end
	-- the shine once every SHINE_EVERY seconds; nothing else moves
	local sweep = (os.clock() % SHINE_EVERY) / 0.8
	shine.Visible = sweep <= 1
	shine.Position = UDim2.fromScale(-0.3 + math.min(sweep, 1) * 1.6, 0.5)
	scale.Scale = UIKit.HudScale() * (if big then BIG_SCALE else 1)
end)
