--[[
RouletteView (client): draws the roulette reveal over the screen (docs/GAME_DESIGN.md, "The rescue moment"; numbers and
colours in RouletteConfig.Look; RescueReveal drives it frame by frame). Display only.

  local view = RouletteView.new(full, grand?)   full: letterbox bars, the backdrop, the big card; else the quick card;
                                            grand ("Legendary" | "Mythic"): the card a little smaller and lower, room for
                                            the title above "1 in X", every text between the bars
  view:Title(text, style, letterGap)        the grand title ("LEGENDARY!") slammed on letter by letter above "1 in X":
                                            style "Gold" (metallic, a shine sweeping over it) or "Rainbow" (cycling)
  view:TitleFade(share)                     the title and "1 in X" fading (1 = gone)
  view:NameStyle(style)                     the name's colours: "Gold", "Rainbow" or nil (its own colour)
  view:HideCard(share)                      the card and the backdrop fading out (the grand reveal's creature is in the world)
  view:Bars(share)                          0 = gone, 1 = in
  view:Backdrop(share)                      0 = clear, 1 = the dark backdrop behind the creature
  view:Show(creatureId, rim)                that creature's silhouette (solid dark, a thin rim in colour `rim`)
  view:OneIn(text, colour, tag?, tagColour?, clover?, gift?)   "1 in X" over the card (tag: a variant's name above it;
                                      clover: luck raised it; gift: the present badge before the text, for "Guaranteed!")
  view:TitleWord(text?, colour?)            the step's title as a small word between its "1 in X" and the card ("Sleepy",
                                            "Royal"); nil hides it
  view:Bump(strength)                       a little pop of the card (each roulette step)
  view:Word(text?, colour?)                 the big word under the card (a ladder rung), with a pop; nil hides it
  view:Rays(colour?)                        rays turning behind the card (nil: none)
  view:Confetti()  view:Flash(strength, colour?)  view:Burst(colour)   the ladder's celebrations
  view:Reveal(creatureId, variant, golden)  builds the real creature (its variant look) behind the silhouette
  view:Fill(share)                          0 = the silhouette, 1 = the real creature
  view:Name(text, colour, sub?, subColour?) the creature's name big under the card (the word's place), a smaller line
  view:Fade(share)                          the whole overlay fading out (1 = gone)
  view:Step(dt)                             animations (call every frame)
  view:Destroy()
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")

local RouletteConfig = require(ReplicatedStorage.RouletteConfig)
local UIKit = require(ReplicatedStorage.UIKit)
local PetViewport = require(script.Parent.PetViewport)

local RouletteView = {}
RouletteView.__index = RouletteView

local LOOK = RouletteConfig.Look
local WHITE = Color3.new(1, 1, 1)
local player = Players.LocalPlayer

local function screenSize(): Vector2
	return Workspace.CurrentCamera.ViewportSize
end

-- Studio only: the switch StudioRevealArea (a Rect in viewport pixels, set on the CLIENT) lays the card and its texts
-- out inside that rectangle instead of the whole screen (a portrait video's safe area: tools/record_video_shots.py
-- --tiktok); the bars, the backdrop, the flash and the confetti still cover the screen.
local function revealArea(): Rect?
	if not RunService:IsStudio() then
		return nil
	end
	local area = Workspace:GetAttribute("StudioRevealArea")
	if typeof(area) == "Rect" and area.Width > 50 and area.Height > 50 then
		return area
	end
	return nil
end

-- Where the HUD's top centre (the block bar and the chips under it) ends, in this overlay's pixels (it ignores the top
-- bar's inset, the HUD doesn't); nil when there's no HUD or it reaches past the middle of the screen.
local function hudTopClear(): number?
	local root = player.PlayerGui:FindFirstChild("HUD") and player.PlayerGui.HUD:FindFirstChild("Root")
	if not root then
		return nil
	end
	local bottom = nil
	for _, name in { "BlockBar", "Chips" } do
		local item = root:FindFirstChild(name)
		if item and item:IsA("GuiObject") and item.Visible then
			bottom = math.max(bottom or 0, item.AbsolutePosition.Y + item.AbsoluteSize.Y)
		end
	end
	if not bottom then
		return nil
	end
	bottom += GuiService:GetGuiInset().Y
	return if bottom < screenSize().Y * 0.5 then math.floor(bottom) else nil
end

local function textLabel(parent: Instance, name: string, colour: Color3?): TextLabel
	local label = UIKit.Label(parent, name, "", 120, colour or WHITE)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextScaled = true
	label.ZIndex = 8
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize, limit.MaxTextSize = LOOK.MinTextPixels, 120
	limit.Parent = label
	return label
end

local function frame(parent: Instance, name: string, colour: Color3?, transparency: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour or WHITE
	f.BackgroundTransparency = transparency or 1
	f.Parent = parent
	return f
end

-- A creature drawn in one flat colour (its ImageColor3): every visible part white and unlit.
local function flatViewport(parent: GuiObject, creatureId: string, zIndex: number)
	local view = PetViewport.new(parent, creatureId, "Silhouette")
	view.frame.Ambient = WHITE
	view.frame.LightColor = Color3.new(0, 0, 0)
	view.frame.ZIndex = zIndex
	if view.model then
		for _, item in view.model:GetDescendants() do
			if item:IsA("BasePart") then
				if item.Transparency < 1 then
					item.Color, item.Material = WHITE, Enum.Material.SmoothPlastic
					if item:IsA("MeshPart") then
						item.TextureID = ""
					end
				end
			elseif item:IsA("SurfaceAppearance") or item:IsA("Decal") or item:IsA("Texture") or item:IsA("Highlight") then
				item:Destroy()
			end
		end
	end
	return view
end

local GOLD_METAL = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 190)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 205, 70)),
	ColorSequenceKeypoint.new(0.62, Color3.fromRGB(205, 130, 25)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 226, 120)),
})

local function rainbow(shift: number): ColorSequence
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((shift + i / 6) % 1, 0.6, 1)))
	end
	return ColorSequence.new(keys)
end

function RouletteView.new(full: boolean, grand: string?)
	local self = setmetatable({}, RouletteView)
	self.full = full
	self.grand = grand
	local gui = Instance.new("ScreenGui")
	gui.Name = "RouletteReveal"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 30 -- (over the HUD; the banners wait for it, and a window ends it)
	gui.Parent = player:WaitForChild("PlayerGui")
	self.gui = gui
	local screen = screenSize()
	local size = screen
	-- (the card and its texts go in `layer`: the screen, or the StudioRevealArea rectangle)
	local layer: Instance = gui
	local area = revealArea()
	if area then
		local holder = frame(gui, "Area")
		holder.Position = UDim2.fromOffset(area.Min.X, area.Min.Y)
		holder.Size = UDim2.fromOffset(area.Width, area.Height)
		holder.ZIndex = 4
		layer = holder
		size = Vector2.new(area.Width, area.Height)
	end
	local h = size.Y
	-- the backdrop and the bars (the full version)
	self.backdrop = frame(gui, "Backdrop", LOOK.Backdrop.Colour, 1)
	self.backdrop.Size = UDim2.fromScale(1, 1)
	self.top = frame(gui, "TopBar", LOOK.Bars, 0)
	self.bottom = frame(gui, "BottomBar", LOOK.Bars, 0)
	self.bottom.AnchorPoint = Vector2.new(0, 1)
	self.bottom.Position = UDim2.fromScale(0, 1)
	for _, bar in { self.top, self.bottom } do
		bar.Size = UDim2.new(1, 0, 0, 0)
		bar.ZIndex = 20
	end
	self.barHeight = math.floor(screen.Y * RouletteConfig.Timing.Bars.Share + 0.5)
	-- (where the bars end, in the layer's pixels)
	local originY = if area then area.Min.Y else 0
	local topClear = math.max(0, self.barHeight - originY)
	local bottomClear = math.min(h, screen.Y - self.barHeight - originY)
	-- the card: the creature's square frame, centred (the quick version: just under the HUD's block bar and chips, with
	-- its texts above it, so it never covers the HP or a chip)
	local card = math.floor(h * (if grand then LOOK.GrandCard elseif full then LOOK.Card else LOOK.QuickCard))
	local textBand = math.floor(h * LOOK.OneIn)
	local oneInHeight = math.max(textBand, LOOK.MinTextPixels + 6)
	local tagHeight = math.max(math.floor(textBand * 0.7), LOOK.MinTextPixels + 4)
	local titleWordHeight = math.max(math.floor(textBand * LOOK.TitleWord), LOOK.MinTextPixels + 4)
	local grandTitleHeight = math.max(math.floor(h * LOOK.Title), LOOK.MinTextPixels + 10)
	local centre = math.floor(h * (if grand then LOOK.GrandCentre else 0.5))
	if not full then
		centre = math.floor(h * 0.42)
		local clear = hudTopClear()
		if clear then
			centre = clear + 4 + tagHeight + oneInHeight + titleWordHeight + 2 + math.floor(card / 2)
		end
	else
		-- the texts over the card (the tag or the grand title, "1 in X", the title word) stay below the top bar: on a short
		-- screen (a phone) the card is a little smaller instead (never under 60% of its size)
		local above = 2 + titleWordHeight + oneInHeight + (if grand then grandTitleHeight else tagHeight)
		local cardTop = centre - math.floor(card / 2)
		local minTop = math.max(0, self.barHeight - (if area then area.Min.Y else 0)) + 4 + above
		if cardTop < minTop then
			card = math.max(math.floor(card * 0.6), card - 2 * (minTop - cardTop))
		end
	end
	local centreY = 0 -- (every position below: the card's centre in pixels, from the screen's top)
	self.card = frame(layer, "Card")
	self.card.AnchorPoint = Vector2.new(0.5, 0.5)
	self.card.Position = UDim2.new(0.5, 0, 0, centre)
	self.card.Size = UDim2.fromOffset(card, card)
	self.card.ZIndex = 4
	self.scale = Instance.new("UIScale")
	self.scale.Parent = self.card
	-- rays behind it
	self.rays = frame(self.card, "Rays")
	self.rays.AnchorPoint = Vector2.new(0.5, 0.5)
	self.rays.Position = UDim2.fromScale(0.5, 0.5)
	self.rays.Size = UDim2.fromScale(2.4, 2.4)
	self.rays.Visible = false
	self.rayBars = {}
	for i = 1, math.max(1, math.floor(LOOK.RayCount / 2)) do
		local ray = frame(self.rays, "Ray" .. i, WHITE, 0)
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.fromScale(0.05, 1)
		ray.ZIndex = 2
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.55), NumberSequenceKeypoint.new(0.5, 0.2),
			NumberSequenceKeypoint.new(0.65, 0.55), NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Parent = ray
		self.rayBars[i] = ray
	end
	self.spin = 0
	self.slots = {} -- [creature id] = { frame, rim, shadow }
	-- "1 in X" over the card, a variant's name above it
	-- the step's title, a small word just over the card; "1 in X" above it
	self.titleWord = textLabel(layer, "TitleWord")
	self.titleWord.AnchorPoint = Vector2.new(0.5, 1)
	self.titleWord.Size = UDim2.fromOffset(math.floor(size.X * 0.5), titleWordHeight)
	self.titleWord.Position = UDim2.new(0.5, 0, centreY, centre - math.floor(card / 2) - 2)
	self.titleWord.Visible = false
	local overCard = centre - math.floor(card / 2) - 2 - titleWordHeight
	self.oneIn = textLabel(layer, "OneIn")
	self.oneIn.AnchorPoint = Vector2.new(0.5, 1)
	self.oneIn.Size = UDim2.fromOffset(math.floor(size.X * 0.8), oneInHeight)
	self.oneIn.Position = UDim2.new(0.5, 0, centreY, overCard)
	self.clover = Instance.new("ImageLabel") -- (inside the label, so it shares its frame; moved beside the text in Step)
	self.clover.Name = "Clover"
	self.clover.BackgroundTransparency = 1
	self.clover.Image = UIKit.IconImage("Luck") or ""
	self.clover.ScaleType = Enum.ScaleType.Fit
	self.clover.AnchorPoint = Vector2.new(0, 0.5)
	self.clover.Size = UDim2.fromOffset(textBand, textBand)
	self.clover.Visible = false
	self.clover.ZIndex = 8
	self.clover.Parent = self.oneIn
	-- the gift badge before "Guaranteed!" (the first run's guaranteed Rare: RevealRules.Label); the present picture
	self.gift = self.clover:Clone()
	self.gift.Name = "Gift"
	self.gift.Image = UIKit.IconImage("Gift") or ""
	self.gift.AnchorPoint = Vector2.new(1, 0.5)
	self.gift.Size = UDim2.fromOffset(math.floor(textBand * 1.15), math.floor(textBand * 1.15))
	self.gift.Parent = self.oneIn
	self.tag = textLabel(layer, "Tag")
	self.tag.AnchorPoint = Vector2.new(0.5, 1)
	self.tag.Size = UDim2.fromOffset(math.floor(size.X * 0.6), tagHeight)
	self.tag.Position = UDim2.new(0.5, 0, centreY, overCard - oneInHeight)
	-- the grand title over "1 in X" (and its shine: the same text, white, a bright band sweeping across it)
	if grand then
		local titleHeight = grandTitleHeight
		local titleBottom = overCard - oneInHeight
		self.title = textLabel(layer, "Title")
		self.title.AnchorPoint = Vector2.new(0.5, 1)
		self.title.Size = UDim2.fromOffset(math.floor(size.X * 0.9), titleHeight)
		self.title.Position = UDim2.new(0.5, 0, 0, titleBottom)
		self.title.TextColor3 = WHITE
		self.title.ZIndex = 9
		self.title.Visible = false
		self.titleGradient = Instance.new("UIGradient")
		self.titleGradient.Rotation = 90
		self.titleGradient.Parent = self.title
		self.titleScale = Instance.new("UIScale")
		self.titleScale.Parent = self.title
		self.shine = textLabel(self.title, "Shine")
		self.shine.Size = UDim2.fromScale(1, 1)
		self.shine.ZIndex = 10
		self.shine.TextColor3 = WHITE
		local outline = self.shine:FindFirstChild("Outline")
		if outline then
			outline.Transparency = 1
		end
		self.shineGradient = Instance.new("UIGradient")
		self.shineGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.15),
			NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1),
		})
		self.shineGradient.Rotation = 20
		self.shineGradient.Parent = self.shine
		-- (the title is the lowest it can be under the top bar: on a short screen the card moves down a little)
		local topRoom = topClear + 4
		local titleTop = titleBottom - titleHeight
		if titleTop < topRoom then
			local drop = topRoom - titleTop
			for _, item in { self.title, self.oneIn, self.titleWord, self.tag, self.card } do
				item.Position += UDim2.fromOffset(0, drop)
			end
			centre += drop
		end
	end
	-- the big word under the card (a rung, then the name) and its smaller second line
	local wordBand = math.floor(h * LOOK.Rung)
	self.word = textLabel(layer, "Word")
	self.word.AnchorPoint = Vector2.new(0.5, 0)
	self.word.Size = UDim2.fromOffset(math.floor(size.X * 0.9), math.max(wordBand, LOOK.MinTextPixels + 8))
	self.word.Position = UDim2.new(0.5, 0, centreY, centre + math.floor(card / 2) + 2)
	self.wordScale = Instance.new("UIScale")
	self.wordScale.Parent = self.word
	self.sub = textLabel(layer, "Sub")
	self.sub.AnchorPoint = Vector2.new(0.5, 0)
	self.sub.Size = UDim2.fromOffset(math.floor(size.X * 0.8), math.max(math.floor(h * LOOK.OneIn * 0.75), LOOK.MinTextPixels + 4))
	self.sub.Position = UDim2.new(0.5, 0, centreY, centre + math.floor(card / 2) + 2 + self.word.Size.Y.Offset)
	-- keep the texts between the bars on a short screen, the second line's outline and descenders clear of the bottom
	-- bar (on a 375-high phone they touched it: its outline was 6 px round 14 px letters)
	local subOutline = self.sub:FindFirstChild("Outline")
	if subOutline then
		subOutline.Thickness = math.clamp(math.floor(self.sub.Size.Y.Offset / 6), 2, 5)
	end
	if full then
		local margin = 6 + (if subOutline then subOutline.Thickness else 0)
		local lowest = self.sub.Position.Y.Offset + self.sub.Size.Y.Offset + margin
		local room = bottomClear
		if lowest > room then
			local lift = math.floor(lowest - room)
			for _, label in { self.word, self.sub } do
				label.Position -= UDim2.fromOffset(0, lift)
			end
		end
	end
	-- the flash and the burst ring
	self.flash = frame(gui, "Flash", WHITE, 1)
	self.flash.Size = UDim2.fromScale(1, 1)
	self.flash.ZIndex = 15
	self.flashLevel = 0
	self.ring = frame(layer, "Ring", WHITE, 1)
	self.ring.AnchorPoint = Vector2.new(0.5, 0.5)
	self.ring.Position = self.card.Position
	self.ring.ZIndex = 3
	self.ring.Visible = false
	UIKit.Corner(self.ring, 9999)
	self.ringStroke = Instance.new("UIStroke")
	self.ringStroke.Thickness = math.max(6, math.floor(h * 0.03))
	self.ringStroke.Parent = self.ring
	self.ringAge = nil
	self.confetti = {}
	self.bump = 0
	self.wordAge = nil
	return self
end

function RouletteView:Bars(share: number)
	local height = math.floor(self.barHeight * math.clamp(share, 0, 1) + 0.5)
	self.top.Size = UDim2.new(1, 0, 0, height)
	self.bottom.Size = UDim2.new(1, 0, 0, height)
end

function RouletteView:Backdrop(share: number)
	self.backdrop.BackgroundTransparency = 1 - (1 - LOOK.Backdrop.Transparency) * math.clamp(share, 0, 1)
end

function RouletteView:Show(creatureId: string, rim: Color3)
	local slot = self.slots[creatureId]
	if not slot then
		local holder = frame(self.card, "Slot_" .. creatureId)
		holder.Size = UDim2.fromScale(1, 1)
		holder.ZIndex = 4
		local rimHolder = frame(holder, "RimHolder")
		rimHolder.AnchorPoint = Vector2.new(0.5, 0.5)
		rimHolder.Position = UDim2.fromScale(0.5, 0.5)
		rimHolder.Size = UDim2.fromScale(1 + LOOK.Rim * 2, 1 + LOOK.Rim * 2)
		rimHolder.ZIndex = 4
		local rimView = flatViewport(rimHolder, creatureId, 5)
		local shadow = flatViewport(holder, creatureId, 6)
		shadow.frame.ImageColor3 = LOOK.Silhouette
		slot = { frame = holder, rim = rimView, shadow = shadow }
		self.slots[creatureId] = slot
	end
	for id, other in self.slots do
		other.frame.Visible = id == creatureId
	end
	slot.rim.frame.ImageColor3 = rim
	self.shown = slot
end

function RouletteView:OneIn(text: string, colour: Color3, tag: string?, tagColour: Color3?, clover: boolean?, gift: boolean?)
	self.oneIn.Text = text
	self.oneIn.TextColor3 = colour
	self.tag.Text = tag or ""
	self.tag.TextColor3 = tagColour or WHITE
	self.tag.Visible = tag ~= nil
	self.clover.Visible = clover == true -- (placed beside the text's drawn end in Step, once it is laid out)
	self.gift.Visible = gift == true -- (before the text's drawn start, likewise)
end

function RouletteView:TitleWord(text: string?, colour: Color3?)
	self.titleWord.Visible = text ~= nil
	self.titleWord.Text = text or ""
	self.titleWord.TextColor3 = colour or WHITE
end

function RouletteView:Bump(strength: number)
	self.bump = math.max(self.bump, strength)
end

function RouletteView:Word(text: string?, colour: Color3?)
	self.word.Visible = text ~= nil
	if text then
		self.word.Text = text
		self.word.TextColor3 = colour or WHITE
		self.wordAge = 0
	end
end

function RouletteView:Rays(colour: Color3?)
	self.rays.Visible = colour ~= nil
	if colour then
		for _, ray in self.rayBars do
			ray.BackgroundColor3 = colour
		end
	end
end

function RouletteView:Confetti()
	local size = screenSize()
	for i = 1, LOOK.ConfettiCount do
		local piece = frame(self.gui, "Confetti", LOOK.Confetti[(i % #LOOK.Confetti) + 1], 0)
		local w = math.max(6, math.floor(size.Y * 0.014))
		piece.Size = UDim2.fromOffset(w, math.floor(w * 0.6))
		piece.ZIndex = 12
		local x = math.random() * size.X
		table.insert(self.confetti, {
			part = piece,
			position = Vector2.new(x, -20 - math.random() * size.Y * 0.3),
			velocity = Vector2.new((math.random() - 0.5) * size.Y * 0.3, size.Y * (0.25 + math.random() * 0.35)),
			spin = (math.random() - 0.5) * 720,
			age = 0,
		})
	end
end

function RouletteView:Flash(strength: number, colour: Color3?)
	self.flashLevel = math.max(self.flashLevel, strength)
	self.flash.BackgroundColor3 = colour or WHITE
end

function RouletteView:Title(text: string, style: string, letterGap: number)
	if not self.title then
		return
	end
	self.title.Text, self.shine.Text = text, text
	self.title.Visible = true
	self.titleStyle = style
	self.titleGap = letterGap
	self.titleAge = 0
	self.titleShown = 0
	self.title.MaxVisibleGraphemes, self.shine.MaxVisibleGraphemes = 0, 0
	self.titleGradient.Color = if style == "Rainbow" then rainbow(0) else GOLD_METAL
end

function RouletteView:TitleFade(share: number)
	share = math.clamp(share, 0, 1)
	for _, label in { self.title, self.shine, self.oneIn, self.titleWord, self.tag } do
		if label then
			label.TextTransparency = share
			local outline = label:FindFirstChild("Outline")
			if outline and label ~= self.shine then
				outline.Transparency = share
			end
		end
	end
	self.clover.ImageTransparency = share
	self.gift.ImageTransparency = share
end

function RouletteView:NameStyle(style: string?)
	local gradient = self.word:FindFirstChild("NameGradient")
	if not style then
		if gradient then
			gradient:Destroy()
		end
		self.nameStyle = nil
		return
	end
	if not gradient then
		gradient = Instance.new("UIGradient")
		gradient.Name = "NameGradient"
		gradient.Rotation = 90
		gradient.Parent = self.word
	end
	gradient.Color = if style == "Rainbow" then rainbow(0) else GOLD_METAL
	self.nameStyle = style
	self.word.TextColor3 = WHITE
end

function RouletteView:HideCard(share: number)
	share = math.clamp(share, 0, 1)
	for _, slot in self.slots do
		for _, key in { "shadow", "rim", "main" } do
			if slot[key] then
				slot[key].frame.ImageTransparency = math.max(slot[key].frame.ImageTransparency, share)
			end
		end
	end
	for _, ray in self.rayBars do
		ray.BackgroundTransparency = math.max(ray.BackgroundTransparency, share)
	end
	if share > 0 then
		self:Backdrop(1 - share)
	end
end

function RouletteView:Burst(colour: Color3)
	self.ring.Visible = true
	self.ringStroke.Color = colour
	self.ringAge = 0
end

function RouletteView:Reveal(creatureId: string, variant: string?, golden: boolean?)
	local slot = self.slots[creatureId]
	if not slot or slot.main then
		return
	end
	slot.main = PetViewport.new(slot.frame, creatureId, if golden then "Golden" else "Normal", variant)
	slot.main.frame.ZIndex = 7
	slot.main.frame.ImageTransparency = 1
end

function RouletteView:Fill(share: number)
	local slot = self.shown
	if not slot then
		return
	end
	share = math.clamp(share, 0, 1)
	slot.shadow.frame.ImageTransparency = share
	slot.rim.frame.ImageTransparency = share * 0.6
	if slot.main then
		slot.main.frame.ImageTransparency = 1 - share
	end
end

function RouletteView:Name(text: string, colour: Color3, sub: string?, subColour: Color3?)
	self:Word(text, colour)
	self.sub.Text = sub or ""
	self.sub.TextColor3 = subColour or WHITE
	self.sub.Visible = sub ~= nil
end

function RouletteView:Fade(share: number)
	share = math.clamp(share, 0, 1)
	for _, label in { self.oneIn, self.titleWord, self.tag, self.word, self.sub } do
		label.TextTransparency = share
		local outline = label:FindFirstChild("Outline")
		if outline then
			outline.Transparency = share
		end
	end
	self.clover.ImageTransparency = share
	self.gift.ImageTransparency = share
	for _, slot in self.slots do
		for _, key in { "shadow", "rim", "main" } do
			if slot[key] then
				slot[key].frame.ImageTransparency = math.max(slot[key].frame.ImageTransparency, share)
			end
		end
	end
	for _, ray in self.rayBars do
		ray.BackgroundTransparency = share
	end
end

function RouletteView:Step(dt: number)
	-- the card's pop: a quick overshoot that settles
	self.bump = math.max(0, self.bump - dt * 6)
	self.scale.Scale = 1 + self.bump * 0.12
	if self.wordAge then
		self.wordAge += dt
		local t = self.wordAge
		self.wordScale.Scale = if t < 0.12 then 0.4 + 0.9 * (t / 0.12) else 1 + 0.3 * math.exp(-(t - 0.12) * 10) * math.cos((t - 0.12) * 26)
	end
	if self.rays.Visible then
		self.spin = (self.spin + dt * 22) % 360
		for i, ray in self.rayBars do
			ray.Rotation = self.spin + (i - 1) * 180 / #self.rayBars
		end
	end
	-- the flash fades
	if self.flashLevel > 0 then
		self.flashLevel = math.max(0, self.flashLevel - dt * 2.5)
	end
	self.flash.BackgroundTransparency = 1 - self.flashLevel * 0.85
	-- the burst ring grows past the screen's edges
	if self.ringAge then
		self.ringAge += dt
		local share = math.clamp(self.ringAge / 0.9, 0, 1)
		local size = screenSize()
		local d = math.floor(self.card.AbsoluteSize.X * (0.6 + 3 * share) + math.max(size.X, size.Y) * share)
		self.ring.Size = UDim2.fromOffset(d, d)
		self.ringStroke.Transparency = share
		if share >= 1 then
			self.ringAge = nil
			self.ring.Visible = false
		end
	end
	-- confetti falls
	local size = screenSize()
	for i = #self.confetti, 1, -1 do
		local piece = self.confetti[i]
		piece.age += dt
		piece.velocity += Vector2.new(0, size.Y * 0.4 * dt)
		piece.position += piece.velocity * dt
		piece.part.Position = UDim2.fromOffset(piece.position.X, piece.position.Y)
		piece.part.Rotation = piece.age * piece.spin
		if piece.position.Y > size.Y + 20 or piece.age > 3 then
			piece.part:Destroy()
			table.remove(self.confetti, i)
		end
	end
	if self.clover.Visible then
		local width = math.min(self.oneIn.TextBounds.X, self.oneIn.AbsoluteSize.X)
		self.clover.Position = UDim2.new(0.5, math.floor(width / 2) + 6, 0.5, 0)
	end
	if self.gift.Visible then
		local width = math.min(self.oneIn.TextBounds.X, self.oneIn.AbsoluteSize.X)
		self.gift.Position = UDim2.new(0.5, -math.floor(width / 2) - 6, 0.5, 0)
	end
	-- the grand title: a letter at a time, each slammed on (a pop), then the shine sweeping over it (or the rainbow cycling)
	if self.titleAge then
		self.titleAge += dt
		local letters = math.min(utf8.len(self.title.Text) or #self.title.Text, math.floor(self.titleAge / math.max(self.titleGap, 0.01)) + 1)
		if letters ~= self.titleShown then
			self.titleShown = letters
			self.title.MaxVisibleGraphemes, self.shine.MaxVisibleGraphemes = letters, letters
			self.titleBump = 1
		end
		self.titleBump = math.max(0, (self.titleBump or 0) - dt * 7)
		self.titleScale.Scale = 1 + 0.22 * self.titleBump
		local now = os.clock()
		self.shineGradient.Offset = Vector2.new(-1.1 + ((now * 0.7) % 1) * 2.2, 0)
		if self.titleStyle == "Rainbow" then
			self.titleGradient.Color = rainbow(now * 0.25)
		end
	end
	if self.nameStyle == "Rainbow" then
		local gradient = self.word:FindFirstChild("NameGradient")
		if gradient then
			gradient.Color = rainbow(os.clock() * 0.25)
		end
	end
	-- the real creature's changing colours (Aurora, Prismatic)
	local slot = self.shown
	if slot and slot.main and slot.main.variant then
		slot.main.variant.Step(os.clock())
	end
end

function RouletteView:Destroy()
	self.gui:Destroy()
end

return RouletteView
