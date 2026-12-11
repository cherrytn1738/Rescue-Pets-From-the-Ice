--[[
Crescendo (client): the Rhythm Streak's Crescendo on your own block (store-assets/visual-review/swings/SWING_SPEC.md,
section 14; settings EffectsConfig.Crescendo): at the cycle's 32nd strike TapFeedback calls
 * Crescendo.Play(block, screenAt, label, big, gui)   a gold ring ripples out over the ground from the block, your tool
                                          flashes gold, and the true multiplier (label: "x3") pops out over the hit; the
                                          big one (every BigEvery-th in a row) rings wider, twice. With reduced effects:
                                          the ring and the number only.
The meter's pips light up together and burst (StreakMeter); the chord is SwingSounds'.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local UIKit = require(ReplicatedStorage.UIKit)
local UITheme = require(ReplicatedStorage.UITheme)
local Effects = require(script.Parent.Effects)
local ToolAura = require(script.Parent.ToolAura)

local Crescendo = {}

local SETTINGS = EffectsConfig.Crescendo

local function tween(object: Instance, seconds: number, goal, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local playing = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	playing:Play()
	return playing
end

-- A gold ring on the ground round the block, rippling out and fading.
local function ring(block: BasePart, reach: number, delay: number)
	local half = math.max(block.Size.X, block.Size.Z) / 2
	local adornment = Instance.new("CylinderHandleAdornment")
	adornment.Name = "CrescendoRing"
	adornment.Adornee = block
	-- (a cylinder adornment's axis is its Z: turned upright, its base just above the ground under the block)
	adornment.CFrame = CFrame.new(0, -block.Size.Y / 2 + SETTINGS.Lift, 0) * CFrame.Angles(math.rad(90), 0, 0)
	adornment.Height = 0.05
	adornment.Radius = half + SETTINGS.Width
	adornment.InnerRadius = half
	adornment.Color3 = SETTINGS.Colour
	adornment.Transparency = SETTINGS.RingTransparency
	adornment.AlwaysOnTop = false
	adornment.ZIndex = 1
	adornment.Parent = block
	local function go()
		local outer = half * reach
		local seconds = SETTINGS.RingSeconds
		tween(adornment, seconds, { Radius = outer + SETTINGS.Width * 0.4, InnerRadius = outer, Transparency = 1 })
		task.delay(seconds + 0.05, adornment.Destroy, adornment)
	end
	if delay > 0 then
		adornment.Transparency = 1
		task.delay(delay, function()
			adornment.Transparency = SETTINGS.RingTransparency
			go()
		end)
	else
		go()
	end
end

-- Your tool flashes gold: a quick Highlight, and its aura's big flare (tiers with an aura).
local function flashTool()
	local tool = ToolAura.Own()
	if not tool then
		return
	end
	ToolAura.Flare(tool, "NewTool")
	local glow = Instance.new("Highlight")
	glow.Name = "CrescendoFlash"
	glow.FillColor = SETTINGS.Colour
	glow.OutlineColor = SETTINGS.Colour
	glow.FillTransparency = SETTINGS.FlashTransparency
	glow.OutlineTransparency = SETTINGS.FlashTransparency
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Adornee = tool
	glow.Parent = tool
	tween(glow, SETTINGS.FlashSeconds, { FillTransparency = 1, OutlineTransparency = 1 })
	task.delay(SETTINGS.FlashSeconds + 0.05, glow.Destroy, glow)
end

-- The gold multiplier popping out over the hit, rising and fading.
local function number(gui: Instance, screenAt: Vector2, label: string, big: boolean)
	local size = math.floor(SETTINGS.Text * UIKit.HudScale() * (if big then SETTINGS.BigText else 1))
	local text = UIKit.Label(gui, "CrescendoNumber", label, size, SETTINGS.TextColour)
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Size = UDim2.fromOffset(size * 4, size + 12)
	text.Position = UDim2.fromOffset(screenAt.X, screenAt.Y)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.TextTruncate = Enum.TextTruncate.None
	text.ZIndex = 3
	if text:FindFirstChild("Outline") then
		text.Outline.Color = UITheme.Hud.Outline
	end
	local scale = Instance.new("UIScale")
	scale.Scale = 0.4
	scale.Parent = text
	tween(scale, 0.12, { Scale = SETTINGS.TextPop }, Enum.EasingStyle.Back)
	task.delay(0.12, function()
		tween(scale, 0.18, { Scale = 1.15 })
	end)
	local rise = SETTINGS.TextRise * UIKit.HudScale()
	tween(text, SETTINGS.TextSeconds, { Position = UDim2.fromOffset(screenAt.X, screenAt.Y - rise) })
	task.delay(SETTINGS.TextSeconds * 0.5, function()
		tween(text, SETTINGS.TextSeconds * 0.5, { TextTransparency = 1 })
		if text:FindFirstChild("Outline") then
			tween(text.Outline, SETTINGS.TextSeconds * 0.5, { Transparency = 1 })
		end
	end)
	task.delay(SETTINGS.TextSeconds + 0.05, text.Destroy, text)
end

function Crescendo.Play(block: BasePart?, screenAt: Vector2?, label: string, big: boolean?, gui: Instance?)
	if block then
		ring(block, if big then SETTINGS.BigReach else SETTINGS.Reach, 0)
		if big then
			ring(block, SETTINGS.BigReach * 1.25, SETTINGS.Echo)
		end
	end
	if not Effects.Reduced() then
		flashTool()
	end
	if screenAt and gui then
		number(gui, screenAt, label, big == true)
	end
end

return Crescendo
