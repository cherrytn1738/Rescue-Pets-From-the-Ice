--[[
StreakMeter (client): the Rhythm Streak's meter (store-assets/visual-review/swings/SWING_SPEC.md, section 14; its look
UITheme.Hud.Streak, in the HUD's style: store-assets/visual-review/ui-redesign/UI_STYLE.md). A dark pill hanging just
under the block bar: 8 note pips rising like the scale, lit in turn as the streak climbs (all gold, with a gold outline,
at the top step), and the multiplier in gold ("x1.25": SwingRules.StreakLabel, never more than it is). It follows
SwingStreak: a new step pops its pip and pulses the pill; a break shatters it (the pips tumble and fade, with a burst of
frost shards: none with reduced effects); the final blow's chord flashes it gold as it goes. Hidden at step 0, and moves
only when the streak has news.
 * StreakMeter.new(parent) -> meter   meter.frame: anchored at its top centre (HUD.client places it and sets
                                      meter.scale to the HUD's scale)
 * meter:Wanted() -> boolean           something to show: a step, or the shatter or flash still playing
 * meter:Busy() -> boolean             the shatter or flash is playing (it stays where it was while the bar goes)
 * StreakMeter.Room() -> number        the room it takes under the bar, in design px (its hang, height and lip)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SwingConfig = require(ReplicatedStorage.SwingConfig)
local SwingRules = require(ReplicatedStorage.SwingRules)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)
local Effects = require(script.Parent.Effects)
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
	self.shards = {}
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
function StreakMeter:animate(seconds: number, draw: (number) -> ())
	self.token += 1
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

function StreakMeter:changed(info)
	local kind, step = info.Kind, info.Step
	local before = self.step
	if kind == "Break" then
		self.step = 0
		if before >= 1 and not self.resolved then
			self:shatter()
		end
		self.resolved = false
		return
	end
	if kind == "Resolve" then
		-- (the flash plays out; the meter then waits, hidden, for your rescue to start the next streak from 0)
		self.step, self.resolved = 0, true
		self:resolve(step)
		return
	end
	if kind == "Reset" then
		self.step, self.resolved = 0, false -- (a flash still playing finishes first)
		return
	end
	-- Strike, Step, Correct
	if self.resolved or step == before then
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
		self.pulse.Scale = if step >= self.steps then M.TopPulse else M.Pulse
		tween(self.pulse, M.PulseSeconds, { Scale = 1 })
	end
end

return StreakMeter
