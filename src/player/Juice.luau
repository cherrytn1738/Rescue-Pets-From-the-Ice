--[[
Juice (client): extra on-screen effects while you tap (docs/GAME_DESIGN.md "Juice"; every number SwingConfig.Juice,
tuned in the Swing Lab's "Juice:" groups; rules JuiceRules; spec tests/Juice.spec.luau). Everything grows with the
Rhythm Streak (SwingStreak): its heat (JuiceRules.Heat) makes each effect bigger, more and warmer, Cold blue at the
first note to Warm gold at the top, peaking at the Crescendo.
 * Juice.Ripple(screenPosition?)   the tap ripple: a frosty ring and a few sparkles where you clicked or touched, the
                                   moment you click (TapInput; a gamepad: the block's middle). Reduced effects: the ring.
 * Juice.Heat() -> number          the streak's heat now (0..1)
 * Juice.Enabled() -> boolean      false while Studio's StudioNoJuice is set (the "before" of the cost measure)
 * Juice.Spend(startedAt)          adds the time since os.clock() startedAt to the juice's cost (the pieces in other
                                   scripts time themselves with it)
All of it is drawn on the "Juice" screen, beneath the HUD (5) and the damage numbers (TapFeedback, 3), so it never
covers the bar, a number, the streak meter or a button; it hides while a window is open or the HUD is hidden (a full
reveal). Everything comes from small pools with caps, moved by one per-frame update.
Studio: the client's Workspace attribute StudioNoJuice = true turns all of it off (the cost measure's "before");
StudioJuiceCost = true makes it publish its script time, ms per frame averaged over a second, as the Workspace
attribute StudioJuiceMs (tools/studio/juice_perf.luau).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local JuiceRules = require(ReplicatedStorage.JuiceRules)
local SwingConfig = require(ReplicatedStorage.SwingConfig)
local UIKit = require(ReplicatedStorage.UIKit)
local Effects = require(script.Parent.Effects)
local IceBlocks = require(script.Parent.IceBlocks)
local SwingStreak = require(script.Parent.SwingStreak)

local Juice = {}

local player = Players.LocalPlayer
local J = SwingConfig.Juice -- (read through J each time: the Lab changes its numbers live)
local IS_STUDIO = RunService:IsStudio()
local SPARKLE = EffectsConfig.Texture("Sparkle")

local gui, root = UIKit.Screen("Juice", 2)
gui.Name = "Juice"

-- The cost ----------------------------------------------------------------------------------------------------------

local spent, frames, costFrom = 0, 0, os.clock()
function Juice.Spend(startedAt: number)
	spent += os.clock() - startedAt
end
local function publishCost()
	frames += 1
	local now = os.clock()
	if now - costFrom >= 1 then
		if IS_STUDIO and Workspace:GetAttribute("StudioJuiceCost") == true then
			Workspace:SetAttribute("StudioJuiceMs", spent / math.max(frames, 1) * 1000)
		end
		spent, frames, costFrom = 0, 0, now
	end
end

function Juice.Enabled(): boolean
	return not (IS_STUDIO and Workspace:GetAttribute("StudioNoJuice") == true)
end

-- The streak's heat -------------------------------------------------------------------------------------------------

local heat = 0
SwingStreak.Changed:Connect(function(info)
	heat = JuiceRules.Heat(info.Step, SwingConfig.Streak.Steps)
end)

function Juice.Heat(): number
	return heat
end

-- Pools -------------------------------------------------------------------------------------------------------------

-- Little pictures that fly, spin and fade (sparkles): { obj, born, life, at, velocity, gravity, size, endSize, spin,
-- turn, fadeFrom }; born = nil when free.
local SPRITES_MAX = 48
local sprites = {}
local function sprite()
	local oldest = nil
	for _, entry in sprites do
		if not entry.born then
			return entry
		end
		if not oldest or entry.born < oldest.born then
			oldest = entry
		end
	end
	if #sprites < SPRITES_MAX then
		local image = Instance.new("ImageLabel")
		image.Name = "Sprite"
		image.BackgroundTransparency = 1
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Visible = false
		image.Parent = root
		local entry = { obj = image }
		table.insert(sprites, entry)
		return entry
	end
	return oldest -- (the cap: the oldest one is reused)
end

local function fly(at: Vector2, velocity: Vector2, options)
	local entry = sprite()
	local image = entry.obj
	image.Image = options.Image or SPARKLE
	image.ImageColor3 = options.Colour or Color3.new(1, 1, 1)
	image.ImageTransparency = 0
	image.ZIndex = options.ZIndex or 2
	image.Rotation = math.random(0, 360)
	image.Visible = true
	entry.born, entry.life = os.clock(), options.Life or 0.4
	entry.at, entry.velocity, entry.gravity = at, velocity, options.Gravity or 0
	entry.size, entry.endSize = options.Size, options.EndSize or options.Size * 0.3
	entry.spin, entry.turn = image.Rotation, options.Spin or (math.random() - 0.5) * 360
	entry.fadeFrom = options.FadeFrom or 0.4
	return entry
end

local function stepSprites(now: number)
	for _, entry in sprites do
		local born = entry.born
		if born then
			local age = now - born
			local t = age / entry.life
			local image = entry.obj
			if t >= 1 then
				entry.born = nil
				image.Visible = false
			else
				local at = entry.at + entry.velocity * age + Vector2.new(0, 0.5 * entry.gravity * age * age)
				image.Position = UDim2.fromOffset(at.X, at.Y)
				local size = entry.size + (entry.endSize - entry.size) * t
				image.Size = UDim2.fromOffset(size, size)
				image.Rotation = entry.spin + entry.turn * age
				image.ImageTransparency = if t > entry.fadeFrom then (t - entry.fadeFrom) / (1 - entry.fadeFrom) else 0
			end
		end
	end
end

-- Rings that grow and fade (the ripple): { obj, stroke, born, life, at, from, to, thickness, transparency }.
local rings = {}
local function ring(max: number)
	local oldest = nil
	for _, entry in rings do
		if not entry.born then
			return entry
		end
		if not oldest or entry.born < oldest.born then
			oldest = entry
		end
	end
	if #rings < max then
		local frame = Instance.new("Frame")
		frame.Name = "Ring"
		frame.BackgroundTransparency = 1
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Visible = false
		frame.Parent = root
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = frame
		local entry = { obj = frame, stroke = stroke }
		table.insert(rings, entry)
		return entry
	end
	return oldest
end

local function stepRings(now: number)
	for _, entry in rings do
		local born = entry.born
		if born then
			local t = (now - born) / entry.life
			if t >= 1 then
				entry.born = nil
				entry.obj.Visible = false
			else
				local ease = 1 - (1 - t) ^ 3
				local size = entry.from + (entry.to - entry.from) * ease
				entry.obj.Size = UDim2.fromOffset(size, size)
				entry.stroke.Thickness = math.max(1, entry.thickness * (1 - 0.6 * t))
				entry.stroke.Transparency = entry.transparency + (1 - entry.transparency) * t
			end
		end
	end
end

-- 1. The tap ripple ------------------------------------------------------------------------------------------------

-- Your block's middle on screen (a gamepad tap has no point).
local function blockOnScreen(): Vector2?
	local index = player:GetAttribute("PlotIndex")
	local view = type(index) == "number" and IceBlocks.View(index) or nil
	if not view or not view.block then
		return nil
	end
	local point, visible = Workspace.CurrentCamera:WorldToScreenPoint(view.block.Position)
	return if visible then Vector2.new(point.X, point.Y) else nil
end

function Juice.Ripple(screenPosition: Vector2?)
	if not Juice.Enabled() or not gui.Enabled then
		return
	end
	local started = os.clock()
	local at = screenPosition or blockOnScreen()
	if not at then
		return
	end
	local R, px = J.Ripple, UIKit.HudPx()
	local colour = JuiceRules.Colour(heat, J)
	local entry = ring(R.Max)
	entry.born, entry.life = started, R.Seconds
	entry.from, entry.to = R.Start * px, JuiceRules.Scale(R.Size, heat, J) * px
	entry.thickness, entry.transparency = JuiceRules.Scale(R.Thickness, heat, J) * px, R.Transparency
	entry.stroke.Color = colour
	entry.obj.Position = UDim2.fromOffset(at.X, at.Y)
	entry.obj.Size = UDim2.fromOffset(entry.from, entry.from)
	entry.obj.Visible = true
	local count = JuiceRules.Count(R.Sparkles, heat, J, Effects.Reduced(), 0)
	local turn = math.random() * math.pi * 2
	for i = 1, count do
		local angle = turn + (i - 1) / count * math.pi * 2 + (math.random() - 0.5) * 0.6
		local reach = R.SparkleReach * px * (0.7 + math.random() * 0.5)
		fly(at, Vector2.new(math.cos(angle), math.sin(angle)) * reach / R.Seconds, {
			Colour = colour:Lerp(Color3.new(1, 1, 1), 0.35),
			Size = R.SparkleSize * px * (0.7 + math.random() * 0.5),
			Life = R.Seconds * (0.9 + math.random() * 0.4),
		})
	end
	Juice.Spend(started)
end

-- The frame ---------------------------------------------------------------------------------------------------------

local function hudShown(): boolean
	local hud = player.PlayerGui:FindFirstChild("HUD")
	return hud == nil or (hud:IsA("ScreenGui") and hud.Enabled)
end

RunService.RenderStepped:Connect(function()
	local started = os.clock()
	gui.Enabled = Juice.Enabled() and not UIKit.AnyWindowOpen() and hudShown()
	stepSprites(started)
	stepRings(started)
	Juice.Spend(started)
	publishCost()
end)

return Juice
