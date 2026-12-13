--[[
BlockBar (client): your ice block's bar at the top centre of the HUD (docs/GAME_DESIGN.md, "UI and controls"; HUD.client
places it and feeds it every frame). Sizes and colours: UITheme.BlockBar.
 - A round badge on its left end with the layer's icon and the block level; the bar shows the HP left (in short form,
   inside it) with notches at the four crack stages (20/40/60/80% damage); on its right end a small picture of the
   creature inside, a dark silhouette, framed in its rarity colour once the rarity shows (40% cracked).
 - The fill is a slab of ice: a frosty gradient, a pale band along its top and a few light diagonal streaks fixed to the
   bar (they stay put as the fill shrinks). Crack lines spread across it as the block loses HP, more and longer at each
   crack stage, the same stages as the block's; a new block starts clean.
 - On each of your taps the fill's end chips: a small chunk breaks off its moving edge and drops below the bar with a
   few tiny flakes, the edge turns jagged for a moment and glints, then settles. The bar gives a small shake (Juice:
   SwingConfig.Juice.Bar.Shake, bigger up the Rhythm Streak; none with reduced effects), and a white chunk marks the HP
   just lost: it hangs a moment after the last hit, then drains to the fill (JuiceRules.BarTrail).
 - The two ends (the badge and the creature icon) never react to a tap. The track runs under both of them, so the fill
   only spans the part between them (Span): the full bar ends at the creature icon's left edge, the empty bar at the
   badge's right edge. Everything that moves (the fill, the cracks, the chips, Comet Power's shake and sparks) lives in
   `Bar`, drawn beneath the ends, and chips never leave the span.
 - Chunks and flakes come from small pools (CHUNKS, FLAKES), so fast tapping stays cheap; reduced effects keeps the
   cracks, the jagged edge and the glint and drops the chunk and the flakes.
 - During Comet Power it turns gold: it grows, a shine sweeps across it, the bar shakes a little on every hit and jolts
   at each crack stage, sparks and embers fly off it, its gold outline pulses, the fill flashes on each hit, the chips are
   gold, and a "x2" badge with flames and the seconds left sits on its end. When the boost runs out: a burst of light and
   it shrinks back. Reduced effects: a gentler shake and no sparks.

Studio (proof shots): the client's Workspace attribute StudioBarFreeze = true stops the bar's own clock; each
StudioBarStep = seconds then moves it on by that much once (BlockBar reads and clears it).

BlockBar.new(parent) -> bar: bar.frame (place it), bar:SetScale(n), bar:Hit(reduced, heat?) (one of your taps; heat: the
streak's, Juice.Heat(), nil with the juice off), bar:Update(dt, info) with info = { visible, level, layer, hp, hpMax,
stage, rarity, creatureId, powerLeft (seconds, 0 = none), multiplier, reduced, juice (the white chunk on) }.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local IceLooks = require(ReplicatedStorage.IceLooks)
local JuiceRules = require(ReplicatedStorage.JuiceRules)
local NumberFormat = require(ReplicatedStorage.NumberFormat)
local ShowcaseKit = require(ReplicatedStorage.ShowcaseKit)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)
local ScreenSparks = require(script.Parent.ScreenSparks)

local LOOK = UITheme.BlockBar
local POWER_WIDTH, POWER_TUCK = 96, 6 -- Comet Power's x2 badge: its width, and how far it tucks under the bar's end
local ICE = LOOK.Ice
local Colors = UITheme.Colors
local FLAME = IceLooks.Textures.Flame
local SILHOUETTE = Color3.fromRGB(16, 30, 56)
local IS_STUDIO = RunService:IsStudio()

local FLAKES = 10 -- the pool: at most this many ice flakes on screen at once
local FLAKES_PER_HIT = 3
local FLAKE_LIFE = 0.4 -- seconds a flake falls and fades
local CHUNKS = 3 -- the pool of chunks breaking off the fill's end
local CHUNK_LIFE = 0.45
local JAG_TIME = 0.22 -- seconds the fill's end looks jagged after a hit
local GRAVITY = 1100 -- px/s², the chunk and the flakes dropping below the bar
local CRACK_GROW = 0.18 -- seconds a new crack takes to spread
-- cracks added at each crack stage (1-4): how many, how many segments each, how long a segment (px), how thick
local CRACK_STAGES = {
	{ Count = 2, Segments = 3, Length = 14, Thickness = 2 },
	{ Count = 3, Segments = 4, Length = 16, Thickness = 3 },
	{ Count = 3, Segments = 5, Length = 19, Thickness = 3 },
	{ Count = 4, Segments = 6, Length = 22, Thickness = 4 },
}

local BlockBar = {}
BlockBar.__index = BlockBar

local function gradient(parent: Instance, colours): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(colours[1], colours[2])
	g.Parent = parent
	return g
end

-- The fill's ice gradient: light at the top, the main colour, deeper at the bottom.
local function iceSequence(colours): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, colours[1]:Lerp(Color3.new(1, 1, 1), 0.35)),
		ColorSequenceKeypoint.new(0.45, colours[1]:Lerp(colours[2], 0.35)),
		ColorSequenceKeypoint.new(1, colours[2]),
	})
end

local function line(parent: Instance, name: string, colour: Color3, zIndex: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = colour
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.ZIndex = zIndex
	f.Parent = parent
	return f
end

-- Puts a line frame from a to b (px in its parent).
local function placeLine(f: Frame, a: Vector2, b: Vector2, thickness: number)
	local d = b - a
	f.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
	f.Size = UDim2.fromOffset(d.Magnitude + 1, thickness)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
end

-- A hard lip under one of the bar's ends (the level badge, the creature): a dark copy of its shape LOOK.Lip px lower,
-- just behind it (the ends never move, so neither do their lips).
local function endLip(parent: Instance, over: GuiObject, corner: number): Frame
	local lip = Instance.new("Frame")
	lip.Name = over.Name .. "Lip"
	lip.BackgroundColor3 = UITheme.Hud.Lip
	lip.BorderSizePixel = 0
	lip.AnchorPoint = over.AnchorPoint
	lip.Position = over.Position + UDim2.fromOffset(0, LOOK.Lip)
	lip.Size = over.Size
	lip.ZIndex = over.ZIndex - 1
	lip.Parent = parent
	UIKit.Corner(lip, corner)
	UIKit.Stroke(lip, Colors.Outline, LOOK.Outline)
	return lip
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

	-- Bar: the track and everything that moves (it shakes during Comet Power); drawn beneath the two ends
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.BackgroundTransparency = 1
	bar.Size = UDim2.fromScale(1, 1)
	bar.ZIndex = 1
	bar.Parent = frame
	self.body = bar

	-- the track runs under both ends; the fill spans the visible part between them
	local left, right = badgeSize * 0.5, iconSize * 0.5
	local trackOrigin = Vector2.new(left, (badgeSize - height) / 2)
	local trackSize = Vector2.new(width - left - right, height)
	self.trackOrigin, self.trackSize = trackOrigin, trackSize
	self.spanFrom = badgeSize - left + 2 -- (in the track: the badge's right edge)
	self.spanTo = trackSize.X - iconSize * 0.5 - 2 -- (the creature icon's left edge)
	self.span = self.spanTo - self.spanFrom
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.BackgroundColor3 = LOOK.Track
	track.Position = UDim2.fromOffset(trackOrigin.X, trackOrigin.Y)
	track.Size = UDim2.fromOffset(trackSize.X, trackSize.Y)
	track.ClipsDescendants = true
	track.Parent = bar
	UIKit.Corner(track, height / 2)
	self.outline = UIKit.Stroke(track, Colors.Outline, LOOK.Outline)
	self.track = track
	-- (a hard lip under the track, in the bar so it shakes with it)
	local trackLip = Instance.new("Frame")
	trackLip.Name = "TrackLip"
	trackLip.BackgroundColor3 = UITheme.Hud.Lip
	trackLip.BorderSizePixel = 0
	trackLip.Position = UDim2.fromOffset(trackOrigin.X, trackOrigin.Y + LOOK.Lip)
	trackLip.Size = UDim2.fromOffset(trackSize.X, trackSize.Y)
	trackLip.ZIndex = 0
	trackLip.Parent = bar
	UIKit.Corner(trackLip, height / 2)
	UIKit.Stroke(trackLip, Colors.Outline, LOOK.Outline)

	-- the white chunk (Juice): the HP just lost, from under the fill's end to where the HP was; beneath the fill
	local trail = Instance.new("Frame")
	trail.Name = "Trail"
	trail.BackgroundColor3 = Color3.new(1, 1, 1)
	trail.BorderSizePixel = 0
	trail.Visible = false
	trail.ZIndex = 0
	trail.Parent = track
	UIKit.Corner(trail, height / 2)
	self.trail, self.trailShare, self.trailHangUntil = trail, nil, 0

	-- the fill: a slab of ice (it clips its slab, so the streaks and cracks end where the fill ends)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.Size = UDim2.new(0, self.spanTo, 1, 0)
	fill.ClipsDescendants = true
	fill.Parent = track
	UIKit.Corner(fill, height / 2)
	local fillGradient = Instance.new("UIGradient")
	fillGradient.Rotation = 90
	fillGradient.Color = iceSequence(LOOK.Fill)
	fillGradient.Parent = fill
	self.fillGradient, self.fill = fillGradient, fill
	local slab = Instance.new("Frame")
	slab.Name = "Slab"
	slab.BackgroundTransparency = 1
	slab.Size = UDim2.fromOffset(self.spanTo, height)
	slab.ZIndex = 2
	slab.Parent = fill
	self.slab = slab
	-- the frosty band along the top
	local band = line(slab, "Frost", Color3.new(1, 1, 1), 2)
	band.AnchorPoint = Vector2.zero
	band.Position, band.Size = UDim2.fromOffset(0, 3), UDim2.new(1, 0, 0.32, 0)
	band.BackgroundTransparency = ICE.BandTransparency
	local bandFade = Instance.new("UIGradient")
	bandFade.Rotation = 90
	bandFade.Transparency = NumberSequence.new(0, 1)
	bandFade.Parent = band
	-- light streaks, fixed along the bar
	for index, at in ICE.Streaks do
		local streak = line(slab, "Streak" .. index, Color3.new(1, 1, 1), 2)
		streak.Position = UDim2.fromOffset(self.spanFrom + at[1] * self.span, height / 2)
		streak.Size = UDim2.fromOffset(at[2], height * 1.8)
		streak.Rotation = 28
		streak.BackgroundTransparency = at[3]
	end
	-- the cracks: a pool of line segments, laid out again for each block
	self.cracks = {} -- { frame, showAt }
	self.crackPool = {}
	self.crackStage = 0
	self.blockKey = nil
	self.clock = 0 -- the bar's own clock (Studio can freeze it)

	local flash = Instance.new("Frame") -- the fill flashing brighter on a hit (Comet Power)
	flash.Name = "Flash"
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.Size = UDim2.fromScale(1, 1)
	flash.ZIndex = 3
	flash.Parent = fill
	self.flash = flash
	local shine = Instance.new("Frame") -- a band of light sweeping across (Comet Power)
	shine.Name = "Shine"
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BorderSizePixel = 0
	shine.AnchorPoint = Vector2.new(0.5, 0.5)
	shine.Size = UDim2.new(0, 70, 2, 0)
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
		local notch = line(track, "Notch", Colors.Outline, 4)
		notch.AnchorPoint = Vector2.new(0.5, 0)
		notch.BackgroundTransparency = 0.15
		notch.Position = UDim2.fromOffset(self.spanFrom + at * self.span, 0)
		notch.Size = UDim2.new(0, 5, 1, 0)
		local tick = line(notch, "Tick", Color3.fromRGB(235, 248, 255), 4)
		tick.AnchorPoint = Vector2.new(0.5, 0)
		tick.BackgroundTransparency = 0.25
		tick.Position = UDim2.fromScale(0.5, 0)
		tick.Size = UDim2.new(0, 2, 1, 0)
	end
	-- the edge: a glint, and the jagged look (bites of the empty track's colour cut into the fill's end)
	local glint = line(track, "Glint", Color3.new(1, 1, 1), 4)
	glint.AnchorPoint = Vector2.new(1, 0)
	glint.BackgroundTransparency = 1
	glint.Size = UDim2.new(0, 14, 1, 0)
	local glintFade = Instance.new("UIGradient")
	glintFade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 0.3) })
	glintFade.Parent = glint
	self.glint = glint
	local jag = Instance.new("Frame")
	jag.Name = "Jag"
	jag.BackgroundTransparency = 1
	jag.AnchorPoint = Vector2.new(0.5, 0)
	jag.Size = UDim2.new(0, 40, 1, 0)
	jag.Visible = false
	jag.ZIndex = 4
	jag.Parent = track
	self.jag, self.bites, self.jagLeft = jag, {}, 0
	for index = 1, 3 do
		local bite = line(jag, "Bite" .. index, LOOK.Track, 4)
		bite.Rotation = 45
		table.insert(self.bites, bite)
	end
	local hpLabel = UIKit.Label(track, "Hp", "", ShowcaseKit.HudText(LOOK.HpText))
	hpLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	hpLabel.Position = UDim2.fromOffset(self.spanFrom + self.span / 2, height / 2)
	hpLabel.Size = UDim2.fromOffset(self.span - 16, height - 4)
	hpLabel.TextXAlignment = Enum.TextXAlignment.Center
	hpLabel.TextTruncate = Enum.TextTruncate.None
	hpLabel.Outline.Thickness = LOOK.HpOutline
	hpLabel.ZIndex = 5
	self.hpLabel = hpLabel
	self.hpColour = hpLabel.TextColor3
	-- (the final blow: "TAP!" over the HP, bouncing)
	local hpBounce = Instance.new("UIScale")
	hpBounce.Parent = hpLabel
	self.hpBounce = hpBounce

	-- the chips: chunks and flakes (in the bar, not the track: the track clips; above the track, beneath the ends)
	local chips = Instance.new("Frame")
	chips.Name = "Chips"
	chips.BackgroundTransparency = 1
	chips.Size = UDim2.fromScale(1, 1)
	chips.ZIndex = 2
	chips.Parent = bar
	self.chipLayer = chips
	self.chunks = {}
	for index = 1, CHUNKS do
		local chunk = line(chips, "Chunk" .. index, Color3.new(1, 1, 1), 2)
		chunk.Visible = false
		UIKit.Corner(chunk, 2)
		local rim = Instance.new("UIStroke")
		rim.Color, rim.Thickness = Colors.Outline, 2
		rim.Parent = chunk
		local face = gradient(chunk, LOOK.Fill)
		table.insert(self.chunks, { frame = chunk, rim = rim, face = face, life = 0, velocity = Vector2.zero, spin = 0, at = Vector2.zero })
	end
	self.flakes = {}
	for index = 1, FLAKES do
		local flake = line(chips, "Flake" .. index, ICE.Flake, 2)
		flake.Visible = false
		table.insert(self.flakes, { frame = flake, life = 0, velocity = Vector2.zero, spin = 0, at = Vector2.zero })
	end

	-- the level badge on the left end: the layer's icon and the level number (never moves)
	local badge = Instance.new("Frame")
	badge.Name = "LevelBadge"
	badge.BackgroundColor3 = LOOK.LayerColours[1]
	badge.Size = UDim2.fromOffset(badgeSize, badgeSize)
	badge.ZIndex = 6
	badge.Parent = frame
	UIKit.Corner(badge, LOOK.BadgeCorner)
	UIKit.Stroke(badge, Colors.Outline, LOOK.Outline)
	gradient(badge, { Color3.new(1, 1, 1), Color3.fromRGB(150, 165, 190) })
	endLip(frame, badge, LOOK.BadgeCorner)
	local layerIcon = ShowcaseKit.Picture(badge, "LayerIcon", "Layer1")
	layerIcon.Position = UDim2.fromScale(0.5, 0.42)
	layerIcon.Size = UDim2.fromOffset(LOOK.BadgeIcon, LOOK.BadgeIcon)
	layerIcon.ZIndex = 7
	local level = UIKit.Label(badge, "Level", "1", ShowcaseKit.HudText(LOOK.LevelText))
	level.AnchorPoint = Vector2.new(0.5, 0.5)
	level.Position = UDim2.new(0.5, 0, 1, -8)
	level.Size = UDim2.new(1, 24, 0, 44)
	level.TextXAlignment = Enum.TextXAlignment.Center
	level.TextTruncate = Enum.TextTruncate.None
	level.Outline.Thickness = LOOK.LevelOutline
	level.ZIndex = 8
	self.badge, self.layerIcon, self.level = badge, layerIcon, level

	-- the creature inside on the right end: its silhouette, framed in its rarity colour once revealed (never moves)
	local holder = Instance.new("Frame")
	holder.Name = "Creature"
	holder.AnchorPoint = Vector2.new(1, 0.5)
	holder.BackgroundColor3 = Color3.fromRGB(190, 225, 250)
	holder.Position = UDim2.new(1, 0, 0.5, 0)
	holder.Size = UDim2.fromOffset(iconSize, iconSize)
	holder.ZIndex = 6
	holder.Parent = frame
	UIKit.Corner(holder, LOOK.IconCorner)
	self.creatureRim = UIKit.Stroke(holder, Colors.Outline, LOOK.Outline)
	endLip(frame, holder, LOOK.IconCorner)
	gradient(holder, { Color3.fromRGB(235, 248, 255), Color3.fromRGB(150, 195, 235) })
	local creature = ShowcaseKit.Picture(holder, "Picture", nil)
	creature.Position = UDim2.fromScale(0.5, 0.52)
	creature.Size = UDim2.fromScale(0.86, 0.86)
	creature.ImageColor3 = SILHOUETTE
	creature.ZIndex = 7
	self.creatureHolder, self.creature = holder, creature

	-- Comet Power's x2 badge past the right end: flames behind a gold pill, "x2" and the seconds left
	local power = Instance.new("Frame")
	power.Name = "PowerBadge"
	power.AnchorPoint = Vector2.new(0, 0.5)
	power.BackgroundTransparency = 1
	power.Position = UDim2.new(1, -POWER_TUCK, 0.5, 0)
	power.Size = UDim2.fromOffset(POWER_WIDTH, 66)
	power.Visible = false
	power.ZIndex = 9
	power.Parent = frame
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
	self.lastStage, self.lastLevel = nil, nil
	self.shake = 0 -- px, decaying
	self.gold = false
	self.baseScale = 1
	self.powerScale = 1
	self.sparkCarry = 0
	self.share = 1
	return self
end

function BlockBar:SetScale(scale: number)
	self.baseScale = scale
	self.scale.Scale = scale * self.powerScale
end

-- How far the bar can reach left and right of its centre, in its own units at scale 1, at its biggest (grown for
-- Comet Power, the x2 badge past its right end): the HUD shrinks it on a narrow screen to keep it off the menu.
function BlockBar.Reach(): (number, number)
	local grow = LOOK.PowerScale
	return (LOOK.Width / 2 + LOOK.Outline) * grow, (LOOK.Width / 2 + POWER_WIDTH - POWER_TUCK) * grow
end

function BlockBar:Kick(px: number)
	self.shake = math.max(self.shake, px)
end

-- Where the fill ends, px from the track's left: from the badge's edge (empty) to the creature icon's edge (full).
function BlockBar:EdgeOffset(): number
	return self.spanFrom + self.share * self.span
end

-- A point kept inside the visible span (px in the bar), `margin` px clear of both ends.
function BlockBar:InSpan(x: number, margin: number): number
	local from = self.trackOrigin.X + self.spanFrom + margin
	local to = self.trackOrigin.X + self.spanTo - margin
	return math.clamp(x, from, math.max(from, to))
end

-- The cracks across the fill for this block: CRACK_STAGES[1..stage] laid out from a seed (the same block always cracks
-- the same way), each new crack spreading over CRACK_GROW seconds.
function BlockBar:LayCracks(stage: number, seed: number)
	local height = self.trackSize.Y
	local colour = if self.gold then ICE.GoldCrack else ICE.Crack
	while self.crackStage < stage do
		self.crackStage += 1
		local spec = CRACK_STAGES[self.crackStage]
		local random = Random.new(seed * 7 + self.crackStage)
		local startAt = self.clock
		for _ = 1, spec.Count do
			-- on the ice still there when the stage arrives (stage k: at most 1 - 0.2k of the bar is left), from the top or
			-- bottom edge or the middle, wandering across
			local reach = math.max(0.14, 1 - 0.2 * self.crackStage)
			local x = self.spanFrom + (0.04 + random:NextNumber() * (reach - 0.1)) * self.span
			local from = random:NextInteger(1, 3)
			local y = if from == 1 then 0 elseif from == 2 then height else height * (0.3 + random:NextNumber() * 0.4)
			local heading = if from == 1 then math.rad(90) elseif from == 2 then math.rad(-90) else math.rad(random:NextNumber() * 360)
			local point = Vector2.new(x, y)
			for s = 1, spec.Segments do
				heading += math.rad(random:NextNumber(-55, 55))
				local length = spec.Length * (0.7 + random:NextNumber() * 0.6)
				local nextPoint = point + Vector2.new(math.cos(heading), math.sin(heading)) * length
				nextPoint = Vector2.new(nextPoint.X, math.clamp(nextPoint.Y, 1, height - 1))
				local showAt = startAt + CRACK_GROW * (s - 1) / spec.Segments
				-- a thin white edge just below the dark line (light catching the crack), then the line
				local shimmer = table.remove(self.crackPool) or line(self.slab, "Crack", colour, 2)
				shimmer.BackgroundColor3 = Color3.new(1, 1, 1)
				shimmer.BackgroundTransparency = ICE.CrackShimmer
				shimmer.ZIndex = 2
				placeLine(shimmer, point + Vector2.new(1, 1.5), nextPoint + Vector2.new(1, 1.5), math.max(1, spec.Thickness - 1))
				shimmer.Visible = false
				table.insert(self.cracks, { frame = shimmer, showAt = showAt, light = true })
				local segment = table.remove(self.crackPool) or line(self.slab, "Crack", colour, 2)
				segment.BackgroundColor3 = colour
				segment.BackgroundTransparency = ICE.CrackTransparency
				segment.ZIndex = 2
				placeLine(segment, point, nextPoint, spec.Thickness)
				segment.Visible = false
				table.insert(self.cracks, { frame = segment, showAt = showAt })
				point = nextPoint
			end
		end
	end
end

-- A new block: the cracks go.
function BlockBar:ClearCracks()
	for _, crack in self.cracks do
		crack.frame.Visible = false
		table.insert(self.crackPool, crack.frame)
	end
	table.clear(self.cracks)
	self.crackStage = 0
end

-- The fill's end turns jagged for JAG_TIME: new bites each hit.
function BlockBar:Jag()
	local height = self.trackSize.Y
	for index, bite in self.bites do
		local size = 9 + math.random() * 6
		bite.Size = UDim2.fromOffset(size, size)
		bite.Position = UDim2.new(0.5, math.random(-1, 3), 0, height * (index - 0.5) / #self.bites + math.random(-5, 5))
		bite.BackgroundTransparency = 0
	end
	self.jagLeft = JAG_TIME
	self.jag.Visible = true
	self.jag.Position = UDim2.fromOffset(self:EdgeOffset(), 0)
end

-- One of your taps landed (TapFeedback.Tapped): the fill's end glints and turns jagged, and a chunk and a few flakes
-- break off it (none with reduced effects); during Comet Power also a little shake of the bar, a flash, a few sparks.
function BlockBar:Hit(reduced: boolean, heat: number?)
	if not self.frame.Visible then
		return
	end
	if heat then
		local juice = SwingConfig.Juice
		self.trailHangUntil = self.clock + juice.Bar.Hang -- (the white chunk waits while the hits keep coming)
		if not reduced then
			self:Kick(JuiceRules.Scale(juice.Bar.Shake, heat, juice))
		end
	end
	self.glint.BackgroundTransparency = 0.1
	self:Jag()
	if not reduced then
		local height = self.trackSize.Y
		local edgeX = self:InSpan(self.trackOrigin.X + self:EdgeOffset() - 5, 7) -- (just inside the fill's end)
		local colours = if self.gold then LOOK.Gold.Fill else LOOK.Fill
		for _, chunk in self.chunks do
			if chunk.life <= 0 then
				local size = 11 + math.random() * 4
				chunk.frame.Size = UDim2.fromOffset(size, size * (0.75 + math.random() * 0.3))
				chunk.at = Vector2.new(edgeX, self.trackOrigin.Y + height * (0.35 + math.random() * 0.3))
				chunk.velocity = Vector2.new(math.random(-15, 15), -25 + math.random() * 35) -- (a tiny pop, then it drops)
				chunk.spin = (math.random() - 0.5) * 500
				chunk.frame.Rotation = math.random(-20, 20)
				chunk.face.Color = ColorSequence.new(colours[1], colours[2])
				chunk.life = CHUNK_LIFE
				chunk.frame.Position = UDim2.fromOffset(chunk.at.X, chunk.at.Y)
				chunk.frame.BackgroundTransparency, chunk.rim.Transparency = 0, 0
				chunk.frame.Visible = true
				break
			end
		end
		local spawned = 0
		for _, flake in self.flakes do
			if flake.life <= 0 then
				local size = 3 + math.random() * 3
				flake.frame.Size = UDim2.fromOffset(size, size)
				flake.frame.BackgroundColor3 = if self.gold then LOOK.Gold.Glow else ICE.Flake
				flake.at = Vector2.new(edgeX + math.random(-3, 3), self.trackOrigin.Y + height * (0.3 + math.random() * 0.5))
				flake.velocity = Vector2.new(math.random(-35, 35), -40 + math.random() * 60)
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
		self:EdgeSparks(3, { Distance = 50, Size = 14 })
	end
end

-- Comet Power's sparks off the bar: from the visible span only, beneath the ends.
function BlockBar:EdgeSparks(count: number, options)
	options.Origin = Vector2.new(self.trackOrigin.X + self.spanFrom, self.trackOrigin.Y)
	options.ZIndex = 2
	ScreenSparks.Edge(self.chipLayer, Vector2.new(self.span, self.trackSize.Y), count, options)
end

-- Gold on or off (Comet Power): grow and turn gold, or burst with light and shrink back.
function BlockBar:SetGold(on: boolean, reduced: boolean)
	if on == self.gold then
		return
	end
	self.gold = on
	local gold = LOOK.Gold
	self.fillGradient.Color = iceSequence(if on then gold.Fill else LOOK.Fill)
	self.outline.Color = if on then gold.Outline else Colors.Outline
	self.outline.Thickness = LOOK.Outline
	self.outline.Transparency = 0
	self.shine.Visible = on
	self.power.Visible = on
	for _, crack in self.cracks do
		if not crack.light then
			crack.frame.BackgroundColor3 = if on then ICE.GoldCrack else ICE.Crack
		end
	end
	local target = if on then LOOK.PowerScale else 1
	self.growFrom, self.growTo, self.growAt = self.powerScale, target, os.clock()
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
			ScreenSparks.Burst(self.chipLayer, Vector2.new(LOOK.Width / 2, LOOK.Badge / 2), 16, { Distance = 140, Size = 18, ZIndex = 2 })
		end
	end
end

-- Moves a chip (chunk or flake) on: it falls, spins and fades, and never leaves the span.
function BlockBar:MoveChip(chip, dt: number, life: number, fadeFrom: number)
	chip.life -= dt
	chip.velocity += Vector2.new(0, GRAVITY * dt)
	chip.at += chip.velocity * dt
	chip.at = Vector2.new(self:InSpan(chip.at.X, 5), chip.at.Y)
	chip.frame.Position = UDim2.fromOffset(chip.at.X, chip.at.Y)
	chip.frame.Rotation += chip.spin * dt
	local fade = math.clamp(1 - chip.life / (life * fadeFrom), 0, 1)
	chip.frame.BackgroundTransparency = fade
	if chip.rim then
		chip.rim.Transparency = fade
	end
	if chip.life <= 0 then
		chip.frame.Visible = false
	end
end

function BlockBar:Update(dt: number, info)
	-- Studio proof shots: the bar's clock frozen, moved on in steps
	if IS_STUDIO and Workspace:GetAttribute("StudioBarFreeze") == true then
		local step = Workspace:GetAttribute("StudioBarStep")
		dt = if type(step) == "number" and step > 0 then step else 0
		if dt > 0 then
			Workspace:SetAttribute("StudioBarStep", 0)
		end
	end
	self.clock += dt
	local frame = self.frame
	frame.Visible = info.visible
	if not info.visible then
		self.shownHp, self.lastStage = nil, nil
		self:SetGold(false, true)
		return
	end
	local reduced = info.reduced
	local hp, hpMax = info.hp, info.hpMax

	-- a new block (a level, a new creature or a bigger HP): the numbers jump, the cracks go
	local key = `{info.level}:{hpMax}:{info.creatureId}`
	if key ~= self.blockKey then
		self.blockKey = key
		self.shownHp = hp
		self:ClearCracks()
		self.crackSeed = (info.level or 1) * 131 + math.floor(hpMax % 997)
	end
	if self.lastStage and info.stage > self.lastStage and self.gold then
		self:Kick(LOOK.StageShake * (if reduced then LOOK.ReducedShake else 1))
		if not reduced then
			self:EdgeSparks(12, { Distance = 90, Size = 20, Texture = "Ember", Colours = { Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 230, 120) } })
		end
	end
	self.lastStage = info.stage
	self:LayCracks(math.clamp(info.stage or 0, 0, #CRACK_STAGES), self.crackSeed or 1)
	for _, crack in self.cracks do
		if not crack.frame.Visible and self.clock >= crack.showAt then
			crack.frame.Visible = true
		end
	end

	-- the fill and its edge
	self.shownHp = if self.shownHp and self.shownHp <= hpMax then self.shownHp + (hp - self.shownHp) * math.min(1, dt * 10) else hp
	local share = if hpMax > 0 then math.clamp(self.shownHp / hpMax, 0, 1) else 0
	self.share = share
	local edge = self:EdgeOffset()
	self.fill.Size = UDim2.new(0, edge, 1, 0)
	-- the white chunk: where the HP was, hanging a moment after the last hit, then draining to the fill
	local juice = SwingConfig.Juice.Bar
	if info.juice then
		self.trailShare = JuiceRules.BarTrail(if key == self.trailKey then self.trailShare else nil, share, self.clock < self.trailHangUntil, dt, juice)
	else
		self.trailShare = nil
	end
	self.trailKey = key
	local lag = (self.trailShare or share) - share
	self.trail.Visible = lag > 0.002
	if self.trail.Visible then
		local height = self.trackSize.Y
		self.trail.Position = UDim2.fromOffset(edge - height / 2, 0)
		self.trail.Size = UDim2.new(0, lag * self.span + height / 2, 1, 0)
		self.trail.BackgroundTransparency = juice.Transparency
	end
	self.glint.Position = UDim2.fromOffset(edge, 0)
	if self.glint.BackgroundTransparency < 1 then
		self.glint.BackgroundTransparency = math.min(1, self.glint.BackgroundTransparency + dt * 6)
	end
	if self.jagLeft > 0 then
		self.jagLeft -= dt
		local fade = 1 - math.max(0, self.jagLeft / JAG_TIME)
		self.jag.Position = UDim2.fromOffset(edge, 0)
		for _, bite in self.bites do
			bite.BackgroundTransparency = fade
		end
		if self.jagLeft <= 0 then
			self.jag.Visible = false
		end
	end
	for _, chunk in self.chunks do
		if chunk.life > 0 then
			self:MoveChip(chunk, dt, CHUNK_LIFE, 0.5)
		end
	end
	for _, flake in self.flakes do
		if flake.life > 0 then
			self:MoveChip(flake, dt, FLAKE_LIFE, 0.7)
		end
	end

	if info.awaitTap then
		-- the block waits for your own hit: the word, bouncing, in place of the HP
		self.hpLabel.Text = info.tapWord or "TAP!"
		self.hpLabel.TextColor3 = LOOK.TapWord
		self.hpBounce.Scale = 1 + 0.16 * math.abs(math.sin(self.clock * 5))
	else
		self.hpLabel.Text = `{NumberFormat.Short(math.max(0, self.shownHp))} / {NumberFormat.Short(hpMax)}`
		self.hpLabel.TextColor3 = self.hpColour
		self.hpBounce.Scale = 1
	end
	self.level.Text = tostring(info.level)
	local layer = math.clamp(info.layer or 1, 1, #LOOK.LayerColours)
	self.badge.BackgroundColor3 = LOOK.LayerColours[layer]
	ShowcaseKit.SetPicture(self.layerIcon, "Layer" .. layer)
	ShowcaseKit.SetPicture(self.creature, if info.creatureId then "Creature_" .. info.creatureId else nil)
	local revealed = info.stage >= 2 and type(info.rarity) == "string"
	local rarityColour = revealed and IceLooks.RarityColors[info.rarity] or nil
	self.creatureRim.Color = rarityColour or Colors.Outline
	self.creatureRim.Thickness = if rarityColour then LOOK.Outline + 1 else LOOK.Outline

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
		local pulse = 0.5 + 0.5 * math.sin(now * 6)
		self.outline.Thickness = LOOK.Outline + pulse * 3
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
				self:EdgeSparks(count, {
					Distance = 60, Size = 13, Texture = if math.random() < 0.5 then "Ember" else "Sparkle",
					Colours = { Color3.fromRGB(255, 200, 70), Color3.fromRGB(255, 240, 170), Color3.fromRGB(255, 140, 40) },
				})
			end
		end
	end
	if self.flash.BackgroundTransparency < 1 then
		self.flash.BackgroundTransparency = math.min(1, self.flash.BackgroundTransparency + dt * 4)
	end

	-- the shake: the bar only (the ends stay still), a few pixels, fading fast
	if self.shake > 0.05 then
		self.body.Position = UDim2.fromOffset((math.random() - 0.5) * 2 * self.shake, (math.random() - 0.5) * 2 * self.shake)
		self.shake *= math.exp(-dt * 14)
	else
		self.shake = 0
		self.body.Position = UDim2.fromOffset(0, 0)
	end
end

return BlockBar
