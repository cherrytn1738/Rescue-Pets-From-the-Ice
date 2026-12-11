--[[
Crescendo (client): the Rhythm Streak's Crescendo on your own block (store-assets/visual-review/swings/SWING_SPEC.md,
section 14; settings EffectsConfig.Crescendo): at the cycle's 32nd strike TapFeedback calls
 * Crescendo.Play(block, big)   a gold ring ripples out over the ground from the block and your tool flashes gold; the
                                big one (every BigEvery-th in a row) rings wider, twice. With reduced effects: the ring
                                only. The hit's number is TapFeedback's: big and gold, with the true "x3" beside it.
The meter's pips light up together and burst (StreakMeter); the chord is SwingSounds'.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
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

function Crescendo.Play(block: BasePart?, big: boolean?)
	if block then
		ring(block, if big then SETTINGS.BigReach else SETTINGS.Reach, 0)
		if big then
			ring(block, SETTINGS.BigReach * 1.25, SETTINGS.Echo)
		end
	end
	if not Effects.Reduced() then
		flashTool()
	end
end

return Crescendo
