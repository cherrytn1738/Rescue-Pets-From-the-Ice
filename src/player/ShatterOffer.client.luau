-- The Shatter Now offer (docs/GAME_DESIGN.md, "Monetization" and "Gameplay view"; its look: an offer button,
-- store-assets/visual-review/ui-redesign/hud/SPEC.md, UITheme.Hud.Offer): a button on the right edge while a block stands
-- on your mound and you're in your own plot. Picture-first: an ice block cracking apart with a lightning burst
-- (ShatterBurst) sticking out past its left edge, "Shatter Now!" in big chunky white letters (a heavy dark outline, a
-- slight tilt) on a hot orange-red button with a gold rim and a hard lip, and the price hanging under its bottom edge in
-- green ("ONLY", the Robux icon, the price: ShowcaseKit.OfferPrice). Not during the tutorial: a new player's first
-- blocks break in a minute, and the tutorial's spotlight is on them. When a Rare or better creature is inside (the
-- glowing blocks are when it sells), it's bigger and a sticker in the rarity's colour sits on its top-left corner ("EPIC
-- inside!" with the creature's silhouette). On touch screens it stays under the HUD's right column (DAILY, INVITE). A shine sweeps across it once every 8 seconds; it
-- never wiggles, bounces or pulses. Pressing it asks the server to buy the ShatterNow product
-- (PurchaseRequest); the server checks everything and the receipt breaks the block. Hidden in a live game until the
-- product has a real id.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local GameConfig = require(ReplicatedStorage.GameConfig)
local IceLooks = require(ReplicatedStorage.IceLooks)
local MapConfig = require(ReplicatedStorage.MapConfig)
local MonetizationConfig = require(ReplicatedStorage.MonetizationConfig)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)
local Banners = require(script.Parent.Banners)
local ClientState = require(script.Parent.ClientState)
local Effects = require(script.Parent.Effects)
local PriceCache = require(script.Parent.PriceCache)

local PRODUCT = MonetizationConfig.GetProduct("ShatterNow")
local BIG_FROM = "Rare" -- this rarity and rarer: the big offer with its tag
local LOOK = UITheme.Hud.Offer
local BIG_SCALE = LOOK.BigScale
local GOLD_RIM = LOOK.Rim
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
holder.Position = UDim2.new(1, -16, LOOK.Centre, 0)
holder.Size = UDim2.fromOffset(LOOK.Size.X, LOOK.Size.Y)
holder.Visible = false
holder.Parent = root
local scale = Instance.new("UIScale")
scale.Parent = holder

local button = UIKit.Button(holder, "ShatterNowButton", "Shatter Now!", "Shatter")
button.Size = UDim2.fromScale(1, 1)
local visual = button:FindFirstChild("Visual") :: Frame
visual.ZIndex = 2
visual.Face.Color = ColorSequence.new(LOOK.Fill[1], LOOK.Fill[2])
visual.UICorner.CornerRadius = UDim.new(0, LOOK.Corner)
visual.UIStroke.Thickness, visual.UIStroke.Color = LOOK.Outline, UITheme.Hud.Outline
visual.Studs.UICorner.CornerRadius = UDim.new(0, LOOK.Corner)
visual.Edge:Destroy() -- (the lip below gives the depth)
visual.Rim:Destroy()
UIKit.Rim(visual, 10, GOLD_RIM, 4, 0, LOOK.Corner - 5) -- the gold rim
local lip = Instance.new("Frame") -- the hard lip under it
lip.Name = "Lip"
lip.BorderSizePixel = 0
lip.BackgroundColor3 = LOOK.LipColour
lip.Position, lip.Size = UDim2.fromOffset(0, LOOK.Lip), UDim2.fromScale(1, 1)
lip.ZIndex = 1
lip.Parent = button
UIKit.Corner(lip, LOOK.Corner)
UIKit.Stroke(lip, UITheme.Hud.Outline, LOOK.Outline)
-- the words: big, white, a heavy dark outline, a slight tilt, one line, clear of the picture on the left
local WORDS_LEFT = 104
local caption = visual:FindFirstChild("Caption") :: TextLabel
caption.TextScaled = false
local captionLimit = caption:FindFirstChildWhichIsA("UITextSizeConstraint")
if captionLimit then
	captionLimit:Destroy() -- (it caps the size in screen px even without TextScaled: 28 px on a PC)
end
caption.Position, caption.Size = UDim2.fromOffset(WORDS_LEFT, 0), UDim2.new(1, -WORDS_LEFT - 12, 1, -6)
caption.TextSize = ShowcaseKit.FitText(caption.Text, ShowcaseKit.HudText(LOOK.Text), LOOK.Size.X - WORDS_LEFT - 12 - LOOK.TextOutline * 2, 30)
caption.Rotation = -3
caption.Outline.Thickness, caption.Outline.Color = LOOK.TextOutline, UITheme.Hud.Outline
-- the picture, sticking out past the left edge
local picture = ShowcaseKit.Picture(button, "Burst", "ShatterBurst")
picture.Position, picture.Size = UDim2.new(0, 22, 0.45, 0), UDim2.fromOffset(LOOK.Picture, LOOK.Picture)
picture.ZIndex = 8
-- the price, hanging under the bottom edge, centred under the words
local pill, setPrice = ShowcaseKit.OfferPrice(button)
pill.Position = UDim2.new(0, WORDS_LEFT + (LOOK.Size.X - WORDS_LEFT - 12) / 2, 1, 4)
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
tag.AnchorPoint = Vector2.new(0, 0.5)
tag.Position = UDim2.fromOffset(-30, -6)
tag.Rotation = -6
tag.Size = UDim2.fromOffset(210, 44)
tag.BackgroundColor3 = Color3.new(1, 1, 1)
tag.Visible = false
tag.ZIndex = 15
tag.Parent = holder
UIKit.Corner(tag, 22)
UIKit.Stroke(tag, UITheme.Hud.Outline, 4)
local tagFace = UIKit.Gradient(tag, Color3.new(1, 1, 1), Color3.new(1, 1, 1))
local silhouette = ShowcaseKit.Picture(tag, "Creature", nil)
silhouette.Position, silhouette.Size = UDim2.new(0, 26, 0.5, -2), UDim2.fromOffset(52, 52)
silhouette.ImageColor3 = Color3.fromRGB(14, 22, 40)
silhouette.ZIndex = 16
local tagText = UIKit.Label(tag, "Text", "", ShowcaseKit.HudText(24))
tagText.Position, tagText.Size = UDim2.fromOffset(54, 2), UDim2.new(1, -62, 1, -4)
tagText.TextXAlignment = Enum.TextXAlignment.Center
tagText.TextTruncate = Enum.TextTruncate.None
tagText.ZIndex = 16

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

-- The bottom of the HUD's right column on a touch screen (its lowest tile showing: DAILY, INVITE), in screen px, or nil.
local function hudColumnBottom(): number?
	local hud = player.PlayerGui:FindFirstChild("HUD")
	local column = hud and hud:FindFirstChild("Root") and hud.Root:FindFirstChild("SideColumn")
	if not (column and column:IsA("GuiObject") and column.Visible) then
		return nil
	end
	local bottom = nil
	for _, child in column:GetChildren() do
		if child:IsA("GuiButton") and child.Visible then
			bottom = math.max(bottom or 0, child.AbsolutePosition.Y + child.AbsoluteSize.Y)
		end
	end
	return bottom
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
		Banners.Toast("The server didn't answer. Try again.", "Red")
	elseif not reply.ok and reply.message and reply.message ~= "" then
		Banners.Toast(reply.message, "Red")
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
	-- (not during the tutorial, nor in the first minutes after it: a new player's blocks still break in seconds)
	local tutorialDone = ClientState.TutorialDone() and ClientState.TutorialDoneFor() >= GameConfig.Tutorial.ShatterOfferAfter
	holder.Visible = data ~= nil and present and tutorialDone and inOwnPlot(index) and not UIKit.AnyWindowOpen()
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
	local px = UIKit.HudPx() * (if big then BIG_SCALE else 1)
	scale.Scale = px
	local screen = UIKit.ScreenSize()
	local y = screen.Y * LOOK.Centre
	local columnBottom = hudColumnBottom()
	if columnBottom then -- (its top, with a rarity sticker over it, stays 10 px under the column's lowest tile and its lip)
		y = math.max(y, columnBottom - root.AbsolutePosition.Y + UITheme.Hud.Tile.Lip * px + 10 * px + (LOOK.Size.Y / 2 + 22) * px)
	end
	y = math.min(y, screen.Y - (LOOK.Size.Y / 2 + LOOK.Lip + 26) * px) -- (the price hanging under it stays on screen)
	holder.Position = UDim2.new(1, -LOOK.Right * px, 0, y)
end)
