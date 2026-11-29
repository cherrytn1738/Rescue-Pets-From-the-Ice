--[[
BlockBar (client): your ice block's bar at the top centre of the HUD (docs/GAME_DESIGN.md, "UI and controls"; HUD.client
places it and feeds it every frame). Sizes and colours: UITheme.BlockBar.
 - A round badge on its left end with the layer's icon and the block level; the bar shows the HP left (in short form,
   inside it) with notches at the four crack stages (20/40/60/80% damage); on its right end a small picture of the
   creature inside, a dark silhouette, framed in its rarity colour once the rarity shows (40% cracked).
 - On each of your taps the end of the fill chips: a small chunk of it breaks off the edge where it meets the empty part
   and tumbles down with a few tiny flakes, and the edge turns jagged and cracked for a moment and glints white, then
   settles (no shake on a normal tap). The badge stays still. The fill's empty end is the badge's right edge (the track
   tucks under the badge), so the edge is always in view. Chunks and flakes come from small pools (CHUNKS and FLAKES at
   most on screen), so fast tapping stays cheap; reduced effects keeps the jagged edge and the glint and drops the
   chunk and the flakes.
 - During Comet Power it turns gold: it grows, a shine sweeps across it, it shakes a little on every hit and jolts at
   each crack stage, sparks and embers fly off its edges, its gold outline pulses, the fill flashes on each hit, and a
   "x2" badge with flames and the seconds left sits on its end. When the boost runs out: a burst of light and it shrinks
   back. Reduced effects: a gentler shake and no sparks. The shake is a few pixels, so the numbers stay readable.

BlockBar.new(parent) -> bar: bar.frame (place it), bar:SetScale(n), bar:Hit(reduced) (one of your taps), bar:Update(dt,
info) with info = { visible, level, layer, hp, hpMax, stage, rarity, creatureId, powerLeft (seconds, 0 = none),
multiplier, reduced }.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local IceLooks = require(ReplicatedStorage.IceLooks)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)
local ScreenSparks = require(script.Parent.ScreenSparks)

local LOOK = UITheme.BlockBar
local Colors = UITheme.Colors
local FLAME = IceLooks.Textures.Flame
local SILHOUETTE = Color3.fromRGB(16, 30, 56)
local FLAKES = 10 -- the pool: at most this many ice flakes on screen at once
local FLAKES_PER_HIT = 3
local FLAKE_LIFE = 0.35 -- seconds a flake falls and fades
local FLAKE_COLOUR = Color3.fromRGB(225, 246, 255)
local CHUNKS = 3 -- the pool of chunks breaking off the fill's end
local CHUNK_LIFE = 0.42
local JAG_TIME = 0.22 -- seconds the fill's end looks jagged and cracked after a hit
local GRAVITY = 420 -- px/s², the chunk and the flakes falling

local BlockBar = {}
BlockBar.__index = BlockBar

local function gradient(parent: Instance, colours): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(colours[1], colours[2])
	g.Parent = parent
	return g
end

function BlockBar.new(parent: Instance)
	local self = setmetatable({}, BlockBar)
	local width, height, badgeSize, iconSize = LOOK.Width, LOOK.Height, LOOK.Badge, LOOK.Icon

	local frame = Instance.new("Frame")
	frame.Name = "BlockBar"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Size = UDim2.fromOffset(width, badgeSize)
	frame.Visible = false
	frame.Parent = parent
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	self.frame, self.scale = frame, scale

	-- everything shakes together inside this holder (the frame keeps its place)
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 1)
	body.Parent = frame
	self.body = body

	-- the bar
	local left, right = badgeSize * 0.5, iconSize * 0.5
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.BackgroundColor3 = LOOK.Track
	track.Position = UDim2.fromOffset(left, (badgeSize - height) / 2)
	track.Size = UDim2.fromOffset(width - left - right, height)
	self.trackOrigin = Vector2.new(left, (badgeSize - height) / 2) -- (sparks fly from its edges, in the body: the track clips)
	self.trackSize = Vector2.new(width - left - right, height)
	-- the track's left end tucks under the badge: the fill's empty end is the badge's right edge, so its end (where it
	-- chips) is always in view
	local hidden = badgeSize - left + 2
	self.hidden, self.span = hidden, self.trackSize.X - hidden
	track.ClipsDescendants = true
	track.Parent = body
	UIKit.Corner(track, height / 2)
	self.outline = UIKit.Stroke(track, Colors.Outline, 5)
	self.track = track
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = track
	UIKit.Corner(fill, height / 2)
	self.fillGradient = gradient(fill, LOOK.Fill)
	self.fill = fill
	local flash = Instance.new("Frame") -- the fill flashing brighter on a hit (Comet Power)
	flash.Name = "Flash"
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.Size = UDim2.fromScale(1, 1)
	flash.Parent = fill
	UIKit.Corner(flash, height / 2)
	self.flash = flash
	local shine = Instance.new("Frame") -- a band of light sweeping across (Comet Power)
	shine.Name = "Shine"
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BorderSizePixel = 0
	shine.AnchorPoint = Vector2.new(0.5, 0.5)
	shine.Size = UDim2.new(0, 70, 2, 0)
	shine.Position = UDim2.fromScale(-0.2, 0.5)
	shine.Rotation = 20
	shine.Visible = false
	shine.ZIndex = 3
	shine.Parent = track
	local shineFade = Instance.new("UIGradient")
	shineFade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	shineFade.Parent = shine
	self.shine = shine
	-- the crack stages: a notch where 20, 40, 60 and 80% of the HP is gone
	for _, at in { 0.8, 0.6, 0.4, 0.2 } do
		local notch = Instance.new("Frame")
		notch.Name = "Notch"
		notch.BackgroundColor3 = Colors.Outline
		notch.BackgroundTransparency = 0.15
		notch.BorderSizePixel = 0
		notch.AnchorPoint = Vector2.new(0.5, 0)
		notch.Position = UDim2.fromOffset(self.hidden + at * self.span, 0)
		notch.Size = UDim2.new(0, 5, 1, 0)
		notch.ZIndex = 4
		notch.Parent = track
		local tick = Instance.new("Frame")
		tick.Name = "Tick"
		tick.BackgroundColor3 = Color3.fromRGB(235, 248, 255)
		tick.BackgroundTransparency = 0.25
		tick.BorderSizePixel = 0
		tick.AnchorPoint = Vector2.new(0.5, 0)
		tick.Position = UDim2.fromScale(0.5, 0)
		tick.Size = UDim2.new(0, 2, 1, 0)
		tick.Parent = notch
	end
	local hpLabel = UIKit.Label(track, "Hp", "", 30)
	hpLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	hpLabel.Position = UDim2.fromScale(0.5, 0.5)
	hpLabel.Size = UDim2.new(1, -24, 1, -8)
	hpLabel.TextXAlignment = Enum.TextXAlignment.Center
	hpLabel.TextScaled = true
	hpLabel.ZIndex = 5
	local hpLimit = Instance.new("UITextSizeConstraint")
	hpLimit.MaxTextSize = 32
	hpLimit.Parent = hpLabel
	self.hpLabel = hpLabel

	-- the level badge on the left end: the layer's icon and the level number
	local badge = Instance.new("Frame")
	badge.Name = "LevelBadge"
	badge.BackgroundColor3 = LOOK.LayerColours[1]
	badge.Size = UDim2.fromOffset(badgeSize, badgeSize)
	badge.ZIndex = 6
	badge.Parent = body
	UIKit.Corner(badge, badgeSize / 2)
	UIKit.Stroke(badge, Colors.Outline, 5)
	gradient(badge, { Color3.new(1, 1, 1), Color3.fromRGB(150, 165, 190) })
	local layerIcon = ShowcaseKit.Picture(badge, "LayerIcon", "Layer1")
	layerIcon.Position = UDim2.fromScale(0.5, 0.4)
	layerIcon.Size = UDim2.fromScale(0.78, 0.78)
	layerIcon.ZIndex = 7
	local level = UIKit.Label(badge, "Level", "1", 34)
	level.AnchorPoint = Vector2.new(0.5, 1)
	level.Position = UDim2.new(0.5, 0, 1, 4)
	level.Size = UDim2.new(1, 10, 0, 38)
	level.TextXAlignment = Enum.TextXAlignment.Center
	level.TextScaled = true
	level.ZIndex = 8
	local levelLimit = Instance.new("UITextSizeConstraint")
	levelLimit.MaxTextSize = 36
	levelLimit.Parent = level
	self.badge, self.layerIcon, self.level = badge, layerIcon, level

	-- the creature inside on the right end: its silhouette, framed in its rarity colour once revealed
	local holder = Instance.new("Frame")
	holder.Name = "Creature"
	holder.AnchorPoint = Vector2.new(1, 0.5)
	holder.BackgroundColor3 = Color3.fromRGB(190, 225, 250)
	holder.Position = UDim2.new(1, 0, 0.5, 0)
	holder.Size = UDim2.fromOffset(iconSize, iconSize)
	holder.ZIndex = 6
	holder.Parent = body
	UIKit.Corner(holder, iconSize / 2)
	self.creatureRim = UIKit.Stroke(holder, Colors.Outline, 5)
	gradient(holder, { Color3.fromRGB(235, 248, 255), Color3.fromRGB(150, 195, 235) })
	local creature = ShowcaseKit.Picture(holder, "Picture", nil)
	creature.Position = UDim2.fromScale(0.5, 0.52)
	creature.Size = UDim2.fromScale(0.86, 0.86)
	creature.ImageColor3 = SILHOUETTE
	creature.ZIndex = 7
	self.creatureHolder, self.creature = holder, creature

	-- Comet Power's x2 badge on the right end: flames behind a gold pill, "x2" and the seconds left
	local power = Instance.new("Frame")
	power.Name = "PowerBadge"
	power.AnchorPoint = Vector2.new(0, 0.5)
	power.BackgroundTransparency = 1
	power.Position = UDim2.new(1, -6, 0.5, 0)
	power.Size = UDim2.fromOffset(96, 66)
	power.Visible = false
	power.ZIndex = 9
	power.Parent = body
	-- a crown of three flames licking up round the pill
	local flames = {}
	for index, spec in { { 0.18, -24, Color3.fromRGB(255, 120, 30) }, { 0.5, 0, Color3.fromRGB(255, 190, 50) }, { 0.82, 24, Color3.fromRGB(255, 120, 30) } } do
		local flame = Instance.new("ImageLabel")
		flame.Name = "Flame" .. index
		flame.BackgroundTransparency = 1
		flame.Image = FLAME or ""
		flame.ImageColor3 = spec[3]
		flame.AnchorPoint = Vector2.new(0.5, 1)
		flame.Position = UDim2.new(spec[1], 0, 0.55, 0)
		flame.Rotation = spec[2]
		flame.Size = UDim2.fromOffset(64, 84)
		flame.ZIndex = 9
		flame.Parent = power
		table.insert(flames, flame)
	end
	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.BackgroundColor3 = Color3.new(1, 1, 1)
	pill.Size = UDim2.fromScale(1, 1)
	pill.ZIndex = 10
	pill.Parent = power
	UIKit.Corner(pill, 22)
	UIKit.Stroke(pill, Colors.Outline, 4)
	gradient(pill, LOOK.Gold.Fill)
	local times = UIKit.Label(pill, "Times", "x2", 36)
	times.Position, times.Size = UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 40)
	times.TextXAlignment = Enum.TextXAlignment.Center
	times.ZIndex = 11
	local seconds = UIKit.Label(pill, "Seconds", "60s", 22, Color3.fromRGB(255, 250, 225))
	seconds.Position, seconds.Size = UDim2.fromOffset(0, 38), UDim2.new(1, 0, 0, 24)
	seconds.TextXAlignment = Enum.TextXAlignment.Center
	seconds.ZIndex = 11
	self.power, self.flames, self.powerTimes, self.powerSeconds = power, flames, times, seconds

	self.shownHp = nil
	self.lastHp, self.lastStage, self.lastLevel = nil, nil, nil
	self.shake = 0 -- px, decaying
	self.gold = false
	self.baseScale = 1
	self.powerScale = 1
	self.sparkCarry = 0
	-- the chipping: a glint at the fill's edge, and a pool of tiny flakes (in the body: the track clips)
	local glint = Instance.new("Frame")
	glint.Name = "Glint"
	glint.BackgroundColor3 = Color3.new(1, 1, 1)
	glint.BackgroundTransparency = 1
	glint.BorderSizePixel = 0
	glint.AnchorPoint = Vector2.new(1, 0)
	glint.Size = UDim2.new(0, 14, 1, 0)
	glint.ZIndex = 4
	glint.Parent = track
	local glintFade = Instance.new("UIGradient")
	glintFade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 0.3) })
	glintFade.Parent = glint
	self.glint = glint
	-- the jagged, cracked end: bites of the empty track's colour cut into the fill's end, and hairline cracks running back
	-- into it (moved to the edge and re-cut on every hit)
	local jag = Instance.new("Frame")
	jag.Name = "Jag"
	jag.BackgroundTransparency = 1
	jag.AnchorPoint = Vector2.new(0.5, 0)
	jag.Size = UDim2.new(0, 40, 1, 0)
	jag.Visible = false
	jag.ZIndex = 4
	jag.Parent = track
	self.jag, self.bites, self.cracks, self.jagLeft = jag, {}, {}, 0
	for index = 1, 3 do
		local bite = Instance.new("Frame")
		bite.Name = "Bite" .. index
		bite.BackgroundColor3 = LOOK.Track
		bite.BorderSizePixel = 0
		bite.AnchorPoint = Vector2.new(0.5, 0.5)
		bite.Rotation = 45
		bite.ZIndex = 4
		bite.Parent = jag
		table.insert(self.bites, bite)
	end
	for index = 1, 2 do
		local crack = Instance.new("Frame")
		crack.Name = "Crack" .. index
		crack.BackgroundColor3 = Colors.Outline
		crack.BorderSizePixel = 0
		crack.AnchorPoint = Vector2.new(1, 0.5)
		crack.ZIndex = 4
		crack.Parent = jag
		table.insert(self.cracks, crack)
	end
	-- the chunks that break off the end (in the body: the track clips)
	self.chunks = {}
	for index = 1, CHUNKS do
		local chunk = Instance.new("Frame")
		chunk.Name = "Chunk" .. index
		chunk.BackgroundColor3 = Color3.new(1, 1, 1)
		chunk.BorderSizePixel = 0
		chunk.AnchorPoint = Vector2.new(0.5, 0.5)
		chunk.Visible = false
		chunk.ZIndex = 7
		chunk.Parent = body
		UIKit.Corner(chunk, 2)
		local rim = Instance.new("UIStroke")
		rim.Color, rim.Thickness = Colors.Outline, 2
		rim.Parent = chunk
		local face = gradient(chunk, LOOK.Fill)
		table.insert(self.chunks, { frame = chunk, rim = rim, face = face, life = 0, velocity = Vector2.zero, spin = 0, at = Vector2.zero })
	end
	self.share = 1
	self.flakes = {}
	for index = 1, FLAKES do
		local flake = Instance.new("Frame")
		flake.Name = "Flake" .. index
		flake.BackgroundColor3 = FLAKE_COLOUR
		flake.BorderSizePixel = 0
		flake.AnchorPoint = Vector2.new(0.5, 0.5)
		flake.Visible = false
		flake.ZIndex = 7
		flake.Parent = body
		table.insert(self.flakes, { frame = flake, life = 0, velocity = Vector2.zero, spin = 0 })
	end
	self.shineAt = 0
	return self
end

function BlockBar:SetScale(scale: number)
	self.baseScale = scale
	self.scale.Scale = scale * self.powerScale
end

function BlockBar:Kick(px: number)
	self.shake = math.max(self.shake, px)
end

-- One of your taps landed (TapFeedback.Tapped): the fill's edge glints and a few flakes chip off it (pooled; none with
-- reduced effects); during Comet Power also a little shake, the fill flashes, a few sparks.
function BlockBar:Hit(reduced: boolean)
	if not self.frame.Visible then
		return
	end
	self.glint.BackgroundTransparency = 0.15
	self:Jag()
	if not reduced then
		local edgeX = self.trackOrigin.X + self:EdgeOffset()
		local height = self.trackSize.Y
		-- one chunk off the end of the fill: up and out, then down
		for _, chunk in self.chunks do
			if chunk.life <= 0 then
				local size = 11 + math.random() * 5
				chunk.frame.Size = UDim2.fromOffset(size, size * (0.75 + math.random() * 0.3))
				chunk.at = Vector2.new(edgeX - size * 0.4, self.trackOrigin.Y + height * (0.3 + math.random() * 0.4))
				chunk.velocity = Vector2.new(55 + math.random() * 55, -95 - math.random() * 45)
				chunk.spin = (math.random() - 0.3) * 600
				chunk.frame.Rotation = math.random(-20, 20)
				local colours = if self.gold then LOOK.Gold.Fill else LOOK.Fill
				chunk.face.Color = ColorSequence.new(colours[1], colours[2])
				chunk.life = CHUNK_LIFE
				chunk.frame.Position = UDim2.fromOffset(chunk.at.X, chunk.at.Y)
				chunk.frame.BackgroundTransparency, chunk.rim.Transparency = 0, 0
				chunk.frame.Visible = true
				break
			end
		end
		-- and a few tiny flakes from the same spot
		local spawned = 0
		for _, flake in self.flakes do
			if flake.life <= 0 then
				local size = 3 + math.random() * 3
				flake.frame.Size = UDim2.fromOffset(size, size)
				flake.at = Vector2.new(edgeX - 2, self.trackOrigin.Y + height * (0.25 + math.random() * 0.5))
				flake.velocity = Vector2.new(15 + math.random() * 60, -40 - math.random() * 60)
				flake.spin = (math.random() - 0.5) * 900
				flake.frame.Rotation = math.random(0, 90)
				flake.life = FLAKE_LIFE
				flake.frame.Position = UDim2.fromOffset(flake.at.X, flake.at.Y)
				flake.frame.BackgroundTransparency = 0
				flake.frame.Visible = true
				spawned += 1
				if spawned >= FLAKES_PER_HIT then
					break
				end
			end
		end
	end
	if not self.gold then
		return -- (no shake on a normal tap)
	end
	self:Kick(LOOK.HitShake * (if reduced then LOOK.ReducedShake else 1))
	self.flash.BackgroundTransparency = 0.45
	if not reduced then
		ScreenSparks.Edge(self.body, self.trackSize, 3, { Origin = self.trackOrigin, Distance = 50, Size = 14 })
	end
end

-- Where the fill ends, in px from the track's left (never under the badge).
function BlockBar:EdgeOffset(): number
	return self.hidden + self.share * self.span
end

-- The fill's end turns jagged and cracked for JAG_TIME: new bites and cracks each hit.
function BlockBar:Jag()
	local height = self.trackSize.Y
	for index, bite in self.bites do
		local size = 9 + math.random() * 6
		bite.Size = UDim2.fromOffset(size, size)
		bite.Position = UDim2.new(0.5, math.random(-1, 3), 0, height * (index - 0.5) / #self.bites + math.random(-5, 5))
	end
	for index, crack in self.cracks do
		local length = 12 + math.random() * 10
		crack.Size = UDim2.fromOffset(length, 2)
		crack.Position = UDim2.new(0.5, -2, 0, height * (if index == 1 then 0.35 else 0.68) + math.random(-4, 4))
		crack.Rotation = (if index == 1 then -1 else 1) * (15 + math.random() * 20)
	end
	self.jagLeft = JAG_TIME
	self.jag.Visible = true
end

-- Gold on or off (Comet Power): grow and turn gold, or burst with light and shrink back.
function BlockBar:SetGold(on: boolean, reduced: boolean)
	if on == self.gold then
		return
	end
	self.gold = on
	local gold = LOOK.Gold
	self.fillGradient.Color = if on then ColorSequence.new(gold.Fill[1], gold.Fill[2]) else ColorSequence.new(LOOK.Fill[1], LOOK.Fill[2])
	self.outline.Color = if on then gold.Outline else Colors.Outline
	self.outline.Thickness = 5
	self.outline.Transparency = 0
	self.shine.Visible = on
	self.power.Visible = on
	local target = if on then LOOK.PowerScale else 1
	local start, from = os.clock(), self.powerScale
	self.growFrom, self.growTo, self.growAt = from, target, start
	if not on then
		-- the burst of light as it ends
		local burst = Instance.new("ImageLabel")
		burst.Name = "EndBurst"
		burst.BackgroundTransparency = 1
		burst.Image = IceLooks.Textures.Glow or ""
		burst.ImageColor3 = gold.Glow
		burst.AnchorPoint = Vector2.new(0.5, 0.5)
		burst.Position = UDim2.fromScale(0.5, 0.5)
		burst.Size = UDim2.fromScale(0.6, 1.2)
		burst.ZIndex = 20
		burst.Parent = self.frame
		local tween = TweenService:Create(burst, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(1.6, 3.4),
			ImageTransparency = 1,
		})
		tween:Play()
		tween.Completed:Once(function()
			burst:Destroy()
		end)
		if not reduced then
			ScreenSparks.Burst(self.body, Vector2.new(LOOK.Width / 2, LOOK.Badge / 2), 16, { Distance = 140, Size = 18 })
		end
	end
end

function BlockBar:Update(dt: number, info)
	local frame = self.frame
	frame.Visible = info.visible
	if not info.visible then
		self.shownHp, self.lastHp, self.lastStage = nil, nil, nil
		self:SetGold(false, true)
		return
	end
	local reduced = info.reduced
	local hp, hpMax = info.hp, info.hpMax
	-- a hit, a crack stage, a new block
	if self.lastLevel ~= info.level then
		self.shownHp = hp
	end
	if self.lastStage and info.stage > self.lastStage and self.lastLevel == info.level and self.gold then
		self:Kick(LOOK.StageShake * (if reduced then LOOK.ReducedShake else 1))
		if not reduced then
			ScreenSparks.Edge(self.body, self.trackSize, 12, { Origin = self.trackOrigin, Distance = 90, Size = 20, Texture = "Ember", Colours = { Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 230, 120) } })
		end
	end
	self.lastHp, self.lastStage, self.lastLevel = hp, info.stage, info.level

	-- the numbers
	self.shownHp = if self.shownHp and self.shownHp <= hpMax then self.shownHp + (hp - self.shownHp) * math.min(1, dt * 10) else hp
	local share = if hpMax > 0 then math.clamp(self.shownHp / hpMax, 0, 1) else 0
	self.share = share
	local edge = self:EdgeOffset()
	self.fill.Size = UDim2.new(0, edge, 1, 0)
	self.glint.Position = UDim2.fromOffset(edge, 0)
	if self.glint.BackgroundTransparency < 1 then
		self.glint.BackgroundTransparency = math.min(1, self.glint.BackgroundTransparency + dt * 6)
	end
	-- the jagged end: at the edge, fading back to a clean end
	if self.jagLeft > 0 then
		self.jagLeft -= dt
		local fade = 1 - math.max(0, self.jagLeft / JAG_TIME)
		self.jag.Position = UDim2.fromOffset(edge, 0)
		for _, bite in self.bites do
			bite.BackgroundTransparency = fade
		end
		for _, crack in self.cracks do
			crack.BackgroundTransparency = 0.25 + fade * 0.75
		end
		if self.jagLeft <= 0 then
			self.jag.Visible = false
		end
	end
	for _, chunk in self.chunks do
		if chunk.life > 0 then
			chunk.life -= dt
			chunk.velocity += Vector2.new(0, GRAVITY * dt)
			chunk.at += chunk.velocity * dt
			chunk.frame.Position = UDim2.fromOffset(chunk.at.X, chunk.at.Y)
			chunk.frame.Rotation += chunk.spin * dt
			local fade = math.clamp(1 - chunk.life / (CHUNK_LIFE * 0.5), 0, 1) -- (solid for the first half)
			chunk.frame.BackgroundTransparency, chunk.rim.Transparency = fade, fade
			if chunk.life <= 0 then
				chunk.frame.Visible = false
			end
		end
	end
	for _, flake in self.flakes do
		if flake.life > 0 then
			flake.life -= dt
			flake.velocity += Vector2.new(0, GRAVITY * dt) -- (they fall away)
			flake.at += flake.velocity * dt
			flake.frame.Position = UDim2.fromOffset(flake.at.X, flake.at.Y)
			flake.frame.Rotation += flake.spin * dt
			flake.frame.BackgroundTransparency = 1 - math.max(0, flake.life / FLAKE_LIFE)
			if flake.life <= 0 then
				flake.frame.Visible = false
			end
		end
	end
	self.fill.Visible = true
	self.hpLabel.Text = `{NumberFormat.Short(math.max(0, self.shownHp))} / {NumberFormat.Short(hpMax)}`
	self.level.Text = tostring(info.level)
	local layer = math.clamp(info.layer or 1, 1, #LOOK.LayerColours)
	self.badge.BackgroundColor3 = LOOK.LayerColours[layer]
	ShowcaseKit.SetPicture(self.layerIcon, "Layer" .. layer)
	ShowcaseKit.SetPicture(self.creature, if info.creatureId then "Creature_" .. info.creatureId else nil)
	local revealed = info.stage >= 2 and type(info.rarity) == "string"
	local rarityColour = revealed and IceLooks.RarityColors[info.rarity] or nil
	self.creatureRim.Color = rarityColour or Colors.Outline
	self.creatureRim.Thickness = if rarityColour then 6 else 5

	-- Comet Power
	local powered = (info.powerLeft or 0) > 0
	self:SetGold(powered, reduced)
	local now = os.clock()
	if self.growAt then
		local t = math.clamp((now - self.growAt) / 0.35, 0, 1)
		local ease = if self.growTo > self.growFrom then 1 - (1 - t) ^ 3 else t * t
		self.powerScale = self.growFrom + (self.growTo - self.growFrom) * ease
		self.scale.Scale = self.baseScale * self.powerScale
		if t >= 1 then
			self.growAt = nil
		end
	end
	if powered then
		self.powerTimes.Text = `x{info.multiplier or 2}`
		self.powerSeconds.Text = `{math.ceil(info.powerLeft)}s`
		-- the outline pulses, the shine sweeps, the flames flicker, sparks fly off the edges
		local pulse = 0.5 + 0.5 * math.sin(now * 6)
		self.outline.Thickness = 5 + pulse * 3
		self.outline.Color = LOOK.Gold.Outline:Lerp(LOOK.Gold.Glow, pulse)
		local sweep = (now % LOOK.ShineSeconds) / LOOK.ShineSeconds
		self.shine.Position = UDim2.fromScale(-0.2 + sweep * 1.4, 0.5)
		for index, flame in self.flames do
			local flicker = math.sin(now * (13 + index * 4) + index)
			flame.Size = UDim2.fromOffset(60 + flicker * 6, 80 + flicker * 12 + (if index == 2 then 14 else 0))
			flame.ImageTransparency = 0.05 + 0.12 * (0.5 + 0.5 * math.sin(now * 21 + index * 2))
		end
		if not reduced then
			self.sparkCarry += dt * LOOK.SparksPerSecond
			local count = math.floor(self.sparkCarry)
			if count > 0 then
				self.sparkCarry -= count
				ScreenSparks.Edge(self.body, self.trackSize, count, {
					Origin = self.trackOrigin, Distance = 60, Size = 13, Texture = if math.random() < 0.5 then "Ember" else "Sparkle",
					Colours = { Color3.fromRGB(255, 200, 70), Color3.fromRGB(255, 240, 170), Color3.fromRGB(255, 140, 40) },
				})
			end
		end
	end
	if self.flash.BackgroundTransparency < 1 then
		self.flash.BackgroundTransparency = math.min(1, self.flash.BackgroundTransparency + dt * 4)
	end

	-- the shake: a few pixels, fading fast
	if self.shake > 0.05 then
		self.body.Position = UDim2.fromOffset((math.random() - 0.5) * 2 * self.shake, (math.random() - 0.5) * 2 * self.shake)
		self.shake *= math.exp(-dt * 14)
	else
		self.shake = 0
		self.body.Position = UDim2.fromOffset(0, 0)
	end
end

return BlockBar
