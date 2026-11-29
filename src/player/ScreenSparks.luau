--[[
ScreenSparks (client): little sparks, embers and sparkles flying off something on the screen (the golden block bar during
Comet Power, the Ice Comet announcement). Each is an ImageLabel that flies outward, turns and fades, then is removed.
Callers skip them with reduced effects.

  ScreenSparks.Burst(parent, at, count, options?)   count sparks from `at` (offset px inside parent) in every direction
  ScreenSparks.Edge(parent, size, count, options?)  count sparks from random points on the edges of a box `size` px
options: Colours = { Color3 }, Texture = "Sparkle" | "Ember" | "Star" (EffectsConfig.Textures), Distance = px,
Size = px, Seconds, ZIndex, Origin (Edge: the box's top-left corner inside parent, px; default 0, 0).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)

local ScreenSparks = {}

local GOLD = { Color3.fromRGB(255, 225, 110), Color3.fromRGB(255, 170, 50), Color3.fromRGB(255, 250, 220) }

local function one(parent: GuiObject, from: Vector2, direction: Vector2, options)
	local colours = options.Colours or GOLD
	local size = (options.Size or 14) * (0.6 + math.random() * 0.8)
	local spark = Instance.new("ImageLabel")
	spark.Name = "Spark"
	spark.BackgroundTransparency = 1
	spark.Image = EffectsConfig.Textures[options.Texture or "Sparkle"] or EffectsConfig.Placeholder
	spark.ImageColor3 = colours[math.random(1, #colours)]
	spark.AnchorPoint = Vector2.new(0.5, 0.5)
	spark.Size = UDim2.fromOffset(size, size)
	spark.Position = UDim2.fromOffset(from.X, from.Y)
	spark.Rotation = math.random(0, 360)
	spark.ZIndex = options.ZIndex or 20
	spark.Parent = parent
	local distance = (options.Distance or 60) * (0.5 + math.random() * 0.7)
	local to = from + direction.Unit * distance
	local seconds = (options.Seconds or 0.6) * (0.7 + math.random() * 0.6)
	local tween = TweenService:Create(spark, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(to.X, to.Y),
		ImageTransparency = 1,
		Rotation = spark.Rotation + math.random(-180, 180),
		Size = UDim2.fromOffset(size * 0.3, size * 0.3),
	})
	tween:Play()
	tween.Completed:Once(function()
		spark:Destroy()
	end)
end

function ScreenSparks.Burst(parent: GuiObject, at: Vector2, count: number, options)
	options = options or {}
	for _ = 1, count do
		local angle = math.random() * math.pi * 2
		one(parent, at, Vector2.new(math.cos(angle), math.sin(angle)), options)
	end
end

function ScreenSparks.Edge(parent: GuiObject, size: Vector2, count: number, options)
	options = options or {}
	local origin = options.Origin or Vector2.zero
	for _ = 1, count do
		local side = math.random(1, 4)
		local from, direction
		if side == 1 then
			from, direction = Vector2.new(math.random() * size.X, 0), Vector2.new(math.random() - 0.5, -1)
		elseif side == 2 then
			from, direction = Vector2.new(math.random() * size.X, size.Y), Vector2.new(math.random() - 0.5, 1)
		elseif side == 3 then
			from, direction = Vector2.new(0, math.random() * size.Y), Vector2.new(-1, math.random() - 0.5)
		else
			from, direction = Vector2.new(size.X, math.random() * size.Y), Vector2.new(1, math.random() - 0.5)
		end
		one(parent, origin + from, direction, options)
	end
end

return ScreenSparks
