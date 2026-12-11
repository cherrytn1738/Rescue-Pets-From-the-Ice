--[[
WorldAmbience.client: the world's small motions (WorldDressingConfig.Ambient). Client only.
 - Snowfall: gentle flakes falling round the camera (an emitter on an invisible part that follows it). A phone gets
   fewer (RatePhone); reduced effects: half on a PC, none on a phone.
 - Wind: every few seconds a gust blows powder off a snow drift near you (the plots' drifts, MapConfig.PlotGround, and
   the dressing's own drifts). None with reduced effects.
 - Twinkling: the fairy lights' bulbs (parts with the attribute Twinkle) dim and brighten at random.
 - The lanterns (parts with the attribute DressingBulb) show a share of their glow by day (Lanterns.Day), all of it at
   dusk and night (the Lighting attribute LightingPreset: DayNight.client's look).
(The chimneys' smoke and the cocoa's steam are emitters on their props; the aurora at night is DayNight.client's.)
]]
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)
local UIKit = require(ReplicatedStorage.UIKit)
local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)
local Effects = require(script.Parent:WaitForChild("Effects"))

local SETTINGS = WorldDressingConfig.Ambient
local random = Random.new()

local function phone(): boolean
	return UIKit.TouchLayout()
end

-- ------------------------------------------------------------ snowfall
local sky = Instance.new("Part")
sky.Name = "Snowfall"
sky.Anchored, sky.CanCollide, sky.CanQuery, sky.CanTouch = true, false, false, false
sky.Transparency = 1
sky.Size = Vector3.new(SETTINGS.Snowfall.Area, 1, SETTINGS.Snowfall.Area)
sky.Parent = Effects.Folder()
local flakes = Instance.new("ParticleEmitter")
flakes.Name = "Flakes"
flakes.Texture = EffectsConfig.Textures.Snowflake or EffectsConfig.Placeholder
flakes.Color = ColorSequence.new(Color3.new(1, 1, 1))
flakes.LightEmission = 0.2
flakes.Lifetime = NumberRange.new(SETTINGS.Snowfall.Life * 0.7, SETTINGS.Snowfall.Life)
flakes.Speed = NumberRange.new(SETTINGS.Snowfall.Speed[1], SETTINGS.Snowfall.Speed[2])
flakes.Size = NumberSequence.new(SETTINGS.Snowfall.Size[1], SETTINGS.Snowfall.Size[2])
flakes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.15), NumberSequenceKeypoint.new(0.85, 0.2), NumberSequenceKeypoint.new(1, 1) })
flakes.EmissionDirection = Enum.NormalId.Bottom
flakes.SpreadAngle = Vector2.new(14, 14)
flakes.Acceleration = Vector3.new(0.6, 0, 0.3)
flakes.Rotation = NumberRange.new(0, 360)
flakes.RotSpeed = NumberRange.new(-60, 60)
flakes.Parent = sky

local function snowRate(): number
	local settings = SETTINGS.Snowfall
	local small = phone()
	local rate = if small then settings.RatePhone else settings.Rate
	if Effects.Reduced() then
		rate = if small then 0 else rate / 2
	end
	return rate
end

-- ------------------------------------------------------------ wind off the drifts
local gustPart = Instance.new("Part")
gustPart.Name = "WindGust"
gustPart.Anchored, gustPart.CanCollide, gustPart.CanQuery, gustPart.CanTouch = true, false, false, false
gustPart.Transparency = 1
gustPart.Size = Vector3.new(4, 0.5, 4)
gustPart.Parent = Effects.Folder()
local powder = Instance.new("ParticleEmitter")
powder.Name = "Powder"
powder.Enabled = false
powder.Texture = EffectsConfig.Textures.SmokePuff or EffectsConfig.Placeholder
powder.Color = ColorSequence.new(Color3.fromRGB(245, 250, 255))
powder.Lifetime = NumberRange.new(1.4, 2.4)
powder.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2.4) })
powder.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
powder.SpreadAngle = Vector2.new(18, 10)
powder.Rotation = NumberRange.new(0, 360)
powder.RotSpeed = NumberRange.new(-40, 40)
powder.Drag = 1.2
powder.Parent = gustPart
local wind = Vector3.new(1, 0, 0.35).Unit -- the wind's way (the same for every gust)

-- the drifts a gust can blow from: the plots' terrain drifts, and the dressing's Drift parts near you
local function driftNear(eye: Vector3): Vector3?
	local choices = {}
	local distance = SETTINGS.Wind.Distance
	for index = 1, MapConfig.PlotCount do
		if (MapConfig.PlotCFrame(index).Position - eye).Magnitude < distance + MapConfig.PlotSize then
			for _, drift in MapConfig.PlotGround.Drifts do
				local top = MapConfig.PlotPoint(index, drift.X, drift.Z, drift.Height * 0.8)
				if (top - eye).Magnitude < distance then
					table.insert(choices, top)
				end
			end
		end
	end
	local dressing = Workspace:FindFirstChild("WorldDressing")
	if dressing then
		for _, part in dressing:GetDescendants() do
			if part.Name == "Drift" and part:IsA("BasePart") and (part.Position - eye).Magnitude < distance then
				table.insert(choices, part.Position + Vector3.new(0, part.Size.Y * 0.4, 0))
			end
		end
	end
	return if #choices > 0 then choices[random:NextInteger(1, #choices)] else nil
end

local nextGust = os.clock() + 4
local function gust(eye: Vector3)
	if Effects.Reduced() then
		return
	end
	local at = driftNear(eye)
	if not at then
		return
	end
	local settings = SETTINGS.Wind
	gustPart.CFrame = CFrame.lookAt(at, at + wind) -- (the emitter blows along its front)
	powder.EmissionDirection = Enum.NormalId.Front
	powder.Speed = NumberRange.new(settings.Speed[1], settings.Speed[2])
	powder.Acceleration = wind * 2 + Vector3.new(0, 0.8, 0)
	local count = math.floor(settings.Rate * settings.Gust * (if phone() then 0.5 else 1))
	-- a gust is a few puffs over its length
	task.spawn(function()
		local puffs = 5
		for _ = 1, puffs do
			powder:Emit(math.max(1, math.floor(count / puffs)))
			task.wait(settings.Gust / puffs)
		end
	end)
end

-- ------------------------------------------------------------ bulbs: twinkling, and dimmed by day
local twinkles = {} -- [part] = its full colour
local lanterns = {} -- [part] = its full colour
local function watchPart(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	if part:GetAttribute("Twinkle") then
		twinkles[part] = part:GetAttribute("BulbColor") or part.Color
	end
	if part:GetAttribute("DressingBulb") then
		lanterns[part] = part:GetAttribute("BulbColor") or part.Color
	end
end
local function forget(part: Instance)
	twinkles[part] = nil
	lanterns[part] = nil
end
local function watchFolder(folder: Instance)
	for _, d in folder:GetDescendants() do
		watchPart(d)
	end
	folder.DescendantAdded:Connect(watchPart)
	folder.DescendantRemoving:Connect(forget)
end
task.spawn(function()
	watchFolder(Workspace:WaitForChild("WorldDressing"))
end)
watchFolder(Effects.Folder())

local function dayShare(): number
	return if (Lighting:GetAttribute("LightingPreset") or "PinkDusk") == "Day" then SETTINGS.Lanterns.Day else 1
end

local lastTwinkle = 0
local lastDay = -1
RunService.RenderStepped:Connect(function()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local now = os.clock()
	-- the snow falls round the camera
	sky.CFrame = CFrame.new(eye + Vector3.new(0, SETTINGS.Snowfall.Above, 0))
	local rate = snowRate()
	if flakes.Rate ~= rate then
		flakes.Rate = rate
	end
	if now >= nextGust then
		nextGust = now + random:NextNumber(SETTINGS.Wind.Every[1], SETTINGS.Wind.Every[2])
		gust(eye)
	end
	-- lanterns follow the look; the fairy lights twinkle
	local share = dayShare()
	local changed = share ~= lastDay
	lastDay = share
	if now - lastTwinkle > SETTINGS.Twinkle.Every then
		lastTwinkle = now
		for part, full in twinkles do
			full = part:GetAttribute("BulbColor") or full -- (the server may recolour them: the cocoa stand's seasonal lights)
			local dimmed = part:GetAttribute("Dimmed") == true
			if random:NextNumber() < SETTINGS.Twinkle.Share then
				dimmed = not dimmed
				part:SetAttribute("Dimmed", dimmed)
			end
			local k = (if dimmed then SETTINGS.Twinkle.Dim else 1) * share
			part.Color = Color3.new(full.R * k, full.G * k, full.B * k)
		end
	end
	if changed then
		for part, full in lanterns do
			if not twinkles[part] then
				part.Color = Color3.new(full.R * share, full.G * share, full.B * share)
			end
		end
	end
end)

-- a lantern that streams in (or is built) takes the look now
local function applyLantern(part: Instance)
	local full = lanterns[part :: any]
	if full and not twinkles[part :: any] then
		local share = dayShare()
		local p = part :: BasePart
		p.Color = Color3.new(full.R * share, full.G * share, full.B * share)
	end
end
Effects.Folder().DescendantAdded:Connect(function(part)
	task.defer(applyLantern, part)
end)
task.spawn(function()
	Workspace:WaitForChild("WorldDressing").DescendantAdded:Connect(function(part)
		task.defer(applyLantern, part)
	end)
end)
