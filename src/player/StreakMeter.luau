--[[
StreakMeter (client): the Rhythm Streak's meter (store-assets/visual-review/swings/SWING_SPEC.md, section 14; its look
UITheme.Hud.Streak, in the HUD's style: store-assets/visual-review/ui-redesign/UI_STYLE.md). A dark pill hanging just
under the block bar: 8 note pips rising like the scale, lit in turn as the cycle climbs (all gold, with a gold outline,
at the top note), and the multiplier in gold ("x1.12": SwingRules.StreakLabel, never more than it is). It follows
SwingStreak: a new step pops its pip and pulses the pill; the cycle's Crescendo lights every pip gold at once, bursts
them into sparkles and shows the Crescendo's "x3", then the pips start again from the first; a break shatters it (the
pips tumble and fade, with a burst of frost shards: none with reduced effects); the final blow's chord flashes it gold
as it goes. Shown from the cycle's second note (SwingRules.StreakShown), and moves only when the streak has news.
Juice (SwingConfig.Juice.Meter): each pip hops as it lights and bounces back, and a few sparkles run from it to the next
pip (more up the notes; none with reduced effects). The hit counter (SwingConfig.Juice.Counter): "x24", your hits in a
row, just left of the pill while it shows, popping on each hit and turning from white to the rainbow as it grows; it
goes when the streak breaks.
 * StreakMeter.new(parent) -> meter   meter.frame: anchored at its top centre (HUD.client places it and sets
                                      meter.scale to the HUD's scale)
 * meter:Wanted() -> boolean           something to show: a step, or the shatter or flash still playing
 * meter:Busy() -> boolean             the shatter or flash is playing (it stays where it was while the bar goes)
 * StreakMeter.Room() -> number        the room it takes under the bar, in design px (its hang, height and lip)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local JuiceRules = require(ReplicatedStorage.JuiceRules)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)
local Effects = require(script.Parent.Effects)
local Juice = require(script.Parent.Juice)
local SwingStreak = require(script.Parent.SwingStreak)

local StreakMeter = {}
StreakMeter.__index = StreakMeter

local H = UITheme.Hud
local M = H.Streak
local P = M.Pip

local OFF = ColorSequence.new(M.Off)
local LIT = ColorSequence.new(M.Lit[1], M.Lit[2])
local TOP = ColorSequence.new(M.Top[1], M.Top[2])
local WHITE = ColorSequence.new(Color3.new(1, 1, 1))

function StreakMeter.Room(): number
	return M.Hang + M.Height + M.Lip
end

function StreakMeter.new(parent: Instance)
	local self = setmetatable({}, StreakMeter)
	local steps = SwingConfig.Streak.Steps
	local pipsWidth = steps * P.Width + (steps - 1) * P.Gap
	local width = M.PadLeft + pipsWidth + M.Gap + M.TextBox.X + M.PadRight

	local frame = Instance.new("Frame")
	frame.Name = "StreakMeter"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromOffset(width, M.Height + M.Lip)
	frame.Visible = false
	frame.Parent = parent
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	self.frame, self.scale = frame, scale

	-- the body (scaled by the pulse): the lip under the face
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	body.Position = UDim2.new(0.5, 0, 0, M.Height / 2)
	body.Size = UDim2.fromOffset(width, M.Height)
	body.BackgroundTransparency = 1
	body.Parent = frame
	local pulse = Instance.new("UIScale")
	pulse.Name = "Pulse"
	pulse.Parent = body
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.BorderSizePixel = 0
	lip.BackgroundColor3 = H.Lip
	lip.Position, lip.Size = UDim2.fromOffset(0, M.Lip), UDim2.fromScale(1, 1)
	lip.Parent = body
	UIKit.Corner(lip, M.Height / 2)
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BorderSizePixel = 0
	face.BackgroundColor3 = Color3.new(1, 1, 1)
	face.Size = UDim2.fromScale(1, 1)
	face.Parent = body
	UIKit.Corner(face, M.Height / 2)
	UIKit.Gradient(face, M.Fill[1], M.Fill[2])
	local outline = UIKit.Stroke(face, H.Outline, M.Outline)

	-- the pips, rising like the scale, standing on one line
	local row = Instance.new("Frame")
	row.Name = "Pips"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0, 0.5)
	row.Position = UDim2.new(0, M.PadLeft, 0.5, 0)
	row.Size = UDim2.fromOffset(pipsWidth, P.High)
	row.Parent = face
	local pips = {}
	for i = 1, steps do
		local pip = Instance.new("Frame")
		pip.Name = "Pip" .. i
		pip.BorderSizePixel = 0
		pip.BackgroundColor3 = Color3.new(1, 1, 1)
		pip.AnchorPoint = Vector2.new(0.5, 1)
		local height = P.Low + (P.High - P.Low) * (i - 1) / math.max(steps - 1, 1)
		local home = UDim2.new(0, (i - 1) * (P.Width + P.Gap) + P.Width / 2, 1, 0)
		pip.Position, pip.Size = home, UDim2.fromOffset(P.Width, height)
		pip.Parent = row
		UIKit.Corner(pip, P.Corner)
		local gradient = UIKit.Gradient(pip, M.Off, M.Off)
		local stroke = UIKit.Stroke(pip, H.Outline, P.Outline)
		local pop = Instance.new("UIScale")
		pop.Name = "Pop"
		pop.Parent = pip
		pips[i] = { frame = pip, gradient = gradient, stroke = stroke, pop = pop, home = home }
	end

	local text = UIKit.Label(face, "Multiplier", "x1", math.floor(M.Text * H.FontScale + 0.5), M.TextColour)
	text.AnchorPoint = Vector2.new(1, 0.5)
	text.Position = UDim2.new(1, -M.PadRight, 0.5, 0)
	text.Size = UDim2.fromOffset(M.TextBox.X, M.TextBox.Y)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.TextTruncate = Enum.TextTruncate.None
	text.Outline.Thickness, text.Outline.Color = M.TextOutline, H.Outline

	self.width, self.body, self.pulse, self.lip, self.face, self.outline = width, body, pulse, lip, face, outline
	self.pips, self.text, self.steps = pips, text, steps
	self.step, self.busyUntil, self.token, self.resolved = 0, 0, 0, false
	self.shown = false -- this streak got past its first note (it stays shown through its later cycles)
	self.shards = {}
	self.row, self.trailPool = row, {}

	-- the hit counter (SwingConfig.Juice.Counter): "x24", your hits in a row, just left of the pill
	local hits = UIKit.Label(frame, "Hits", "", math.floor(SwingConfig.Juice.Counter.Text * H.FontScale + 0.5), Color3.new(1, 1, 1))
	hits.AnchorPoint = Vector2.new(1, 0.5)
	hits.Size = UDim2.fromOffset(120, M.Height + 12)
	hits.TextXAlignment = Enum.TextXAlignment.Right
	hits.TextTruncate = Enum.TextTruncate.None
	hits.Outline.Thickness, hits.Outline.Color = M.TextOutline, H.Outline
	hits.Visible = false
	local hitsPop = Instance.new("UIScale")
	hitsPop.Parent = hits
	self.hitsLabel, self.hitsPop, self.hits = hits, hitsPop, 0
	SwingStreak.Changed:Connect(function(info)
		self:changed(info)
	end)
	return self
end

function StreakMeter:Busy(): boolean
	return os.clock() < self.busyUntil
end

function StreakMeter:Wanted(): boolean
	return self.step >= 1 or self:Busy()
end

-- The pips lit up to `step` (all gold at the top), the outline and the multiplier.
function StreakMeter:paint(step: number)
	local top = step >= self.steps
	for i, pip in self.pips do
		pip.gradient.Color = if i > step then OFF elseif top then TOP else LIT
	end
	self.outline.Color = if top then M.TopOutline else H.Outline
	if step >= 1 then
		self.text.Text = SwingRules.StreakLabel(SwingRules.StreakMultiplier(step, SwingConfig.Streak))
	end
end

local function tween(object: Instance, seconds: number, goal, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local playing = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Back, direction or Enum.EasingDirection.Out), goal)
	playing:Play()
	return playing
end

-- Everything back in place, fully drawn (after a shatter or flash, or one cut short).
function StreakMeter:restore()
	self.busyUntil = 0
	self:fade(0)
	self.pulse.Scale = 1
	for _, pip in self.pips do
		pip.frame.Position, pip.frame.Rotation, pip.pop.Scale = pip.home, 0, 1
	end
	for _, shard in self.shards do
		shard:Destroy()
	end
	table.clear(self.shards)
end

function StreakMeter:fade(amount: number)
	self.face.BackgroundTransparency = amount
	self.lip.BackgroundTransparency = amount
	self.outline.Transparency = amount
	self.text.TextTransparency = amount
	self.text.Outline.Transparency = amount
	for _, pip in self.pips do
		pip.frame.BackgroundTransparency = amount
		pip.stroke.Transparency = amount
	end
end

-- Plays an animation driven by one number from 0 to 1 over `seconds`; draw(a) each step, restore at the end (unless
-- something newer took over).
function StreakMeter:animate(seconds: number, draw: (number) -> (), kind: string?)
	self.token += 1
	self.busyKind = kind
	local token = self.token
	self.busyUntil = os.clock() + seconds
	local value = Instance.new("NumberValue")
	value.Changed:Connect(function(a)
		if self.token == token then
			draw(a)
		end
	end)
	local playing = TweenService:Create(value, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Value = 1 })
	playing.Completed:Connect(function()
		value:Destroy()
		if self.token == token then
			self:restore()
			self:paint(self.step)
		end
	end)
	playing:Play()
end

-- The break: the pips tumble down and fade, the pill fades, frost shards burst out of it.
function StreakMeter:shatter()
	local flights = {}
	for i in self.pips do
		flights[i] = { x = (math.random() * 2 - 1) * 34, y = -10 - math.random() * 22, spin = (math.random() * 2 - 1) * 140 }
	end
	if not Effects.Reduced() then
		for i = 1, M.Shards do
			local shard = Instance.new("Frame")
			shard.Name = "Shard"
			shard.BorderSizePixel = 0
			shard.BackgroundColor3 = M.ShardColour
			shard.AnchorPoint = Vector2.new(0.5, 0.5)
			shard.Size = UDim2.fromOffset(M.ShardSize, M.ShardSize * (0.5 + math.random() * 0.6))
			shard.ZIndex = 4
			shard:SetAttribute("X", M.PadLeft + math.random() * (self.width - M.PadLeft - M.PadRight))
			shard:SetAttribute("Angle", (i - 1) / M.Shards * math.pi * 2 + math.random() * 0.6)
			shard:SetAttribute("Spin", (math.random() * 2 - 1) * 220)
			UIKit.Stroke(shard, H.Outline, 2)
			shard.Parent = self.frame
			table.insert(self.shards, shard)
		end
	end
	local reach = M.Height * 1.1
	self:animate(M.ShatterSeconds, function(a)
		local eased = 1 - (1 - a) ^ 2
		self:fade(math.clamp(a * 1.8, 0, 1))
		for i, pip in self.pips do
			local flight = flights[i]
			pip.frame.Position = pip.home + UDim2.fromOffset(flight.x * eased, flight.y * eased + 120 * a * a)
			pip.frame.Rotation = flight.spin * eased
			pip.frame.BackgroundTransparency = a ^ 1.5
			pip.stroke.Transparency = a ^ 1.5
		end
		for _, shard in self.shards do
			local angle = shard:GetAttribute("Angle")
			shard.Position = UDim2.fromOffset(shard:GetAttribute("X") + math.cos(angle) * reach * eased,
				M.Height / 2 + math.sin(angle) * reach * 0.6 * eased + 40 * a * a)
			shard.Rotation = 45 + shard:GetAttribute("Spin") * eased
			shard.BackgroundTransparency = a
			shard.UIStroke.Transparency = a
		end
	end)
end

-- The final blow during a streak: the pips flash white then gold, the pill swells and fades.
function StreakMeter:resolve(step: number)
	self:restore()
	self:paint(step)
	self.outline.Color = M.TopOutline
	for _, pip in self.pips do
		pip.gradient.Color = WHITE
	end
	self:animate(M.ResolveSeconds, function(a)
		if a > 0.18 then
			for _, pip in self.pips do
				pip.gradient.Color = TOP
			end
		end
		self.pulse.Scale = 1 + (M.TopPulse - 1) * math.sin(math.min(a * 2, 1) * math.pi / 2)
		self:fade(math.clamp((a - 0.35) / 0.65, 0, 1))
	end)
end

-- The Crescendo: every pip gold at once, sparkles bursting out of them, the pill pulsing, the Crescendo's "x3"; then
-- (the next strike) the pips start again from the first. fadeOut: the final blow was the Crescendo (the meter goes).
function StreakMeter:crescendo(big: boolean, label: string, fadeOut: boolean)
	self:restore()
	for _, pip in self.pips do
		pip.gradient.Color = TOP
		pip.pop.Scale = M.Pop
		tween(pip.pop, M.PulseSeconds, { Scale = 1 })
	end
	self.outline.Color = M.TopOutline
	self.text.Text = label
	local flights = {}
	if not Effects.Reduced() then
		local count = if big then M.BigSparkles else M.Sparkles
		for i = 1, count do
			local pip = self.pips[(i - 1) % #self.pips + 1]
			local spark = Instance.new("Frame")
			spark.Name = "Sparkle"
			spark.BorderSizePixel = 0
			spark.BackgroundColor3 = M.SparkleColours[(i - 1) % #M.SparkleColours + 1]
			spark.AnchorPoint = Vector2.new(0.5, 0.5)
			local size = M.SparkleSize * (0.6 + math.random() * 0.7)
			spark.Size = UDim2.fromOffset(size, size)
			spark.Rotation = 45
			spark.ZIndex = 4
			UIKit.Corner(spark, 2)
			spark.Parent = self.frame
			table.insert(self.shards, spark)
			local x = M.PadLeft + pip.home.X.Offset
			local angle = -math.pi / 2 + (math.random() * 2 - 1) * 1.3
			local speed = M.Height * (0.9 + math.random() * (if big then 1.4 else 0.9))
			flights[spark] = { x = x, y = M.Height / 2, dx = math.cos(angle) * speed, dy = math.sin(angle) * speed, spin = (math.random() * 2 - 1) * 300 }
		end
	end
	local pulse = if big then M.BigPulse else M.CrescendoPulse
	self:animate(M.CrescendoSeconds, function(a)
		self.pulse.Scale = 1 + (pulse - 1) * math.sin(math.min(a * 2.2, 1) * math.pi)
		for spark, flight in flights do
			spark.Position = UDim2.fromOffset(flight.x + flight.dx * a, flight.y + flight.dy * a + 60 * a * a)
			spark.Rotation = 45 + flight.spin * a
			spark.BackgroundTransparency = a ^ 1.4
		end
		if fadeOut then
			self:fade(math.clamp((a - 0.45) / 0.55, 0, 1))
		end
	end, "Crescendo")
end

-- Juice: the pip at `step` hops up and bounces back down as it lights; sparkles run from it to the next pip.
function StreakMeter:hop(step: number)
	if not Juice.Enabled() then
		return
	end
	local juice = SwingConfig.Juice
	local settings = juice.Meter
	local pip = self.pips[step]
	if not pip or settings.Bounce <= 0 then
		return
	end
	local up = pip.home - UDim2.fromOffset(0, settings.Bounce)
	local rise = TweenService:Create(pip.frame, TweenInfo.new(settings.Seconds * 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = up })
	rise.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			TweenService:Create(pip.frame, TweenInfo.new(settings.Seconds * 0.8, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { Position = pip.home }):Play()
		end
	end)
	rise:Play()
	local nextPip = self.pips[step + 1]
	if not nextPip or Effects.Reduced() then
		return
	end
	local heat = JuiceRules.Heat(step, self.steps)
	local count = JuiceRules.Count(settings.Trail, heat, juice)
	local function topOf(entry)
		return Vector2.new(entry.home.X.Offset, P.High - entry.frame.Size.Y.Offset)
	end
	local from, to = topOf(pip), topOf(nextPip)
	local colour = JuiceRules.Colour(heat, juice)
	for i = 1, count do
		local spark = nil
		for _, candidate in self.trailPool do
			if not candidate.Visible then
				spark = candidate
				break
			end
		end
		if not spark then
			if #self.trailPool >= 8 then
				return
			end
			spark = Instance.new("Frame")
			spark.Name = "TrailSparkle"
			spark.BorderSizePixel = 0
			spark.AnchorPoint = Vector2.new(0.5, 0.5)
			spark.Rotation = 45
			spark.ZIndex = 4
			UIKit.Corner(spark, 2)
			spark.Parent = self.row
			table.insert(self.trailPool, spark)
		end
		local size = settings.TrailSize * (0.7 + math.random() * 0.5)
		spark.Size = UDim2.fromOffset(size, size)
		spark.BackgroundColor3 = colour:Lerp(Color3.new(1, 1, 1), 0.3)
		spark.BackgroundTransparency = 0
		spark.Position = UDim2.fromOffset(from.X, from.Y - 2)
		spark.Visible = true
		local lift = -6 - math.random() * 6
		local delay = (i - 1) * settings.TrailSeconds * 0.18
		local seconds = settings.TrailSeconds
		local hopUp = TweenService:Create(spark, TweenInfo.new(seconds * 0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 0, false, delay),
			{ Position = UDim2.fromOffset((from.X + to.X) / 2, math.min(from.Y, to.Y) + lift), Rotation = 135 })
		hopUp.Completed:Once(function()
			local down = TweenService:Create(spark, TweenInfo.new(seconds * 0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.In),
				{ Position = UDim2.fromOffset(to.X, to.Y - 2), Rotation = 225, BackgroundTransparency = 1 })
			down.Completed:Once(function()
				spark.Visible = false
			end)
			down:Play()
		end)
		hopUp:Play()
	end
end

-- The hit counter: your hits in a row (the streak's strikes, not just this cycle's), from Counter.From, popping on each
-- hit and turning from white to the rainbow as it grows; gone when the streak breaks or ends.
function StreakMeter:countHits(info)
	local kind, label = info.Kind, self.hitsLabel
	local strikes = if type(info.Strikes) == "number" then info.Strikes else 0
	if kind == "Break" or kind == "Reset" or kind == "Resolve" or not Juice.Enabled() then
		self.hits = 0
		label.Visible = false
		return
	end
	local C = SwingConfig.Juice.Counter
	local more = strikes > self.hits and kind ~= "Correct"
	self.hits = strikes
	label.Visible = strikes >= C.From
	if not label.Visible then
		return
	end
	label.Text = "x" .. strikes
	label.TextColor3 = JuiceRules.CounterColour(strikes, SwingConfig.Juice)
	label.TextSize = math.floor(C.Text * H.FontScale + 0.5)
	label.Position = UDim2.new(0, -C.Gap, 0, M.Height / 2)
	if more then
		self.hitsPop.Scale = C.Pop
		tween(self.hitsPop, C.PopSeconds, { Scale = 1 })
	end
end

function StreakMeter:changed(info)
	self:countHits(info)
	local kind, step = info.Kind, info.Step
	local before = self.step
	if kind == "Break" then
		local wasShown = self.shown
		self.step, self.shown = 0, false
		if wasShown and not self.resolved then
			self:shatter()
		end
		self.resolved = false
		return
	end
	if kind == "Resolve" then
		-- (the flash plays out; the meter then waits, hidden, for your rescue to start the next streak from 0). On a
		-- Crescendo the final blow is that same hit: its burst plays and fades out instead of a second flash.
		local onCrescendo = self.lastCrescendoAt and os.clock() - self.lastCrescendoAt < 0.05
		self.step, self.shown, self.resolved = 0, false, true
		if onCrescendo then
			self:crescendo(self.lastBig == true, self.text.Text, true)
		else
			self:resolve(step)
		end
		return
	end
	if kind == "Reset" then
		self.step, self.shown, self.resolved = 0, false, false -- (a flash still playing finishes first)
		return
	end
	if self.resolved then
		return
	end
	if kind == "Crescendo" then
		self.shown = true
		self.step = step
		self.lastCrescendoAt, self.lastBig = os.clock(), info.Big
		self:crescendo(info.Big == true, SwingRules.StreakLabel(info.Multiplier or SwingConfig.Streak.Crescendo), false)
		return
	end
	-- Strike, Step, Correct
	self.shown = self.shown or SwingRules.StreakShown(info.Strikes or 0, SwingConfig.Streak)
	if not self.shown then
		self.step = 0
		return
	end
	if step == before then
		return
	end
	if self:Busy() and self.busyKind == "Crescendo" then
		self.step = step -- (the Crescendo's burst plays out; the pips then show where the new cycle is)
		return
	end
	if self:Busy() then
		self.token += 1
		self:restore()
	end
	self.step = step
	self:paint(step)
	if kind == "Step" and step > before and step >= 1 then
		local pip = self.pips[math.min(step, self.steps)]
		pip.pop.Scale = M.Pop
		tween(pip.pop, M.PulseSeconds, { Scale = 1 })
		self:hop(math.min(step, self.steps))
		self.pulse.Scale = if step >= self.steps then M.TopPulse else M.Pulse
		tween(self.pulse, M.PulseSeconds, { Scale = 1 })
	end
end

return StreakMeter
