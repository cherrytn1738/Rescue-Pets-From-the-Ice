-- The building moments (docs/GAME_DESIGN.md, "How buildings, upgrades and pets look" and "Detail levels"), on
-- your own plot, from the server's GameEvent notices:
--  - "Built" with First: the station rises out of the snow with a puff, and the camera nudges;
--  - "Built" that reaches a new station milestone (10, 25, 50, 100 owned): the evolution moment: a white
--    glow, a puff, a shake and "Your Ice Drill evolved!";
--  - "Built" that makes a dark tower (BuildingConfig.DarkTowers) Legendary: the sky darkens over your plot, a dark
--    cloud gathers over the pad, lightning strikes it, and the tower erupts out of the ground with rubble and
--    "The Eclipse Tower rises!" (EffectsConfig.DarkTower.Rise; reduced effects: a short purple flash and the banner);
--  - "Upgraded" (a building upgrade, a new detail point): the station flashes white with a puff and a nudge.
-- Display only: the server already changed the station (PlotService); this moves your copy of it for a
-- moment. Reduced effects: fewer puffs, no shake (Effects).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BuildingConfig = require(ReplicatedStorage.BuildingConfig)
local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local UpgradeConfig = require(ReplicatedStorage.UpgradeConfig)
local Banners = require(script.Parent.Banners)
local ClientState = require(script.Parent.ClientState)
local Effects = require(script.Parent.Effects)

local player = Players.LocalPlayer
local RISE_SECONDS = 0.75

local function tierFor(owned: number): number
	local tier = 0
	for index, milestone in BuildingConfig.StationMilestones do
		if owned >= milestone then
			tier = index
		end
	end
	return tier
end

-- Your plot's station for a building, once the server's new copy is here (it is rebuilt on a new look).
local function stationOf(buildingId: string): Instance?
	local index = player:GetAttribute("PlotIndex")
	local plots = Workspace:FindFirstChild("Plots")
	local plot = type(index) == "number" and plots and plots:FindFirstChild("Plot" .. index)
	local folder = plot and plot:FindFirstChild("Buildings")
	return folder and folder:WaitForChild(buildingId, 2)
end

-- The station of a tier (its Look starts with the tier), waiting up to 2 s for the server's new copy.
local function stationOfTier(buildingId: string, tier: number): Instance?
	local stop = os.clock() + 2
	repeat
		local station = stationOf(buildingId)
		local look = station and station:GetAttribute("Look")
		if station and station.Parent and typeof(look) == "string" and string.match(look, "^(%d+):") == tostring(tier) then
			return station
		end
		task.wait(0.05)
	until os.clock() > stop
	return nil
end

local function bounds(station: Instance): (CFrame, Vector3)
	if station:IsA("Model") then
		return station:GetBoundingBox()
	end
	return (station :: BasePart).CFrame, (station :: BasePart).Size
end

local function puff(at: Vector3, radius: number, count: number)
	for _ = 1, Effects.Count(count) do
		Effects.Debris({
			Size = Vector3.one * (0.8 + math.random() * 0.8),
			CFrame = CFrame.new(at + Vector3.new((math.random() - 0.5) * radius * 2, math.random() * 1.5, (math.random() - 0.5) * radius * 2)),
			Color = Color3.fromRGB(240, 248, 255),
			Material = Enum.Material.Snow,
			Transparency = 0.15,
			Velocity = Vector3.new((math.random() - 0.5) * 14, 8 + math.random() * 8, (math.random() - 0.5) * 14),
			Life = 1.1,
		})
	end
end

-- A white glow over the station that fades out.
local function flash(station: Instance, seconds: number, colour: Color3?)
	local glow = Instance.new("Highlight")
	glow.Name = "BuildFlash"
	glow.FillColor = colour or Color3.new(1, 1, 1)
	glow.OutlineColor = colour or Color3.new(1, 1, 1)
	glow.FillTransparency = 0.15
	glow.OutlineTransparency = 0
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Adornee = station
	glow.Parent = station
	TweenService:Create(glow, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
	task.delay(seconds + 0.05, function()
		glow:Destroy()
	end)
end

-- The station rises out of the snow (your copy only: a server change to it ends the rise at once). It waits under
-- the ground for `delay` seconds first (the dark tower's lightning strikes the empty pad).
local function rise(station: Instance, seconds: number?, delay: number?)
	if not station:IsA("Model") then
		return
	end
	local model = station :: Model
	local final = model:GetPivot()
	local _, size = model:GetBoundingBox()
	local depth = size.Y + 1
	local started = os.clock() + (delay or 0)
	local duration = seconds or RISE_SECONDS
	model:PivotTo(final * CFrame.new(0, -depth, 0))
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - started) / duration, 0, 1)
		if not model.Parent or model:GetAttribute("Look") == nil then
			connection:Disconnect()
			return
		end
		local eased = 1 - (1 - t) ^ 3
		model:PivotTo(final * CFrame.new(0, -depth * (1 - eased), 0))
		if t >= 1 then
			connection:Disconnect()
		end
	end)
end

-- The dark tower's moment ------------------------------------------------------------------------------------------

local RISE = EffectsConfig.DarkTower.Rise

local function tweenTo(instance: Instance, seconds: number, goal)
	local tween = TweenService:Create(instance, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	tween:Play()
	return tween
end

-- A jagged bolt of Neon parts from the cloud to the ground, shown for a flash, then once more after a gap.
local function strike(from: Vector3, to: Vector3, colour: Color3)
	local spec = RISE.Bolt
	local folder = Instance.new("Folder")
	folder.Name = "TowerBolt"
	local points = { from }
	local count = 8
	local length = (to - from).Magnitude
	for index = 1, count - 1 do
		local wobble = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * length * 0.12
		table.insert(points, from:Lerp(to, index / count) + wobble)
	end
	table.insert(points, to)
	local function segment(a: Vector3, b: Vector3, width: number)
		local part = Instance.new("Part")
		part.Name = "Bolt"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = colour
		part.Size = Vector3.new(width, width, (b - a).Magnitude + width)
		part.CFrame = CFrame.lookAt((a + b) / 2, b)
		part.Parent = folder
	end
	for index = 1, #points - 1 do
		segment(points[index], points[index + 1], spec.Width)
	end
	-- a short fork off the upper half
	local fork = points[3]
	segment(fork, fork + Vector3.new((math.random() - 0.5) * 8, -length * 0.18, (math.random() - 0.5) * 8), spec.Width * 0.6)
	local anchor = Instance.new("Attachment")
	anchor.Name = "TowerStrikeLight"
	anchor.WorldPosition = to + Vector3.new(0, 3, 0)
	anchor.Parent = Workspace.Terrain
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range, light.Shadows = colour, 8, 45, false
	light.Parent = anchor
	folder.Parent = Effects.Folder()
	-- the whole screen flashes with it
	local flashCC = Instance.new("ColorCorrectionEffect")
	flashCC.Name = "TowerStrikeFlash"
	flashCC.Brightness = spec.Flash
	flashCC.TintColor = Color3.fromRGB(235, 215, 255)
	flashCC.Parent = Lighting
	tweenTo(flashCC, 0.25, { Brightness = 0, TintColor = Color3.new(1, 1, 1) })
	task.delay(spec.Show, function()
		folder.Parent = nil
		light.Enabled = false
		task.wait(spec.Gap)
		folder.Parent = Effects.Folder()
		light.Enabled = true
		task.wait(spec.Again)
		folder:Destroy()
		anchor:Destroy()
		task.wait(0.3)
		flashCC:Destroy()
	end)
end

-- Rocks flung up from the pad as the tower breaks out.
local function rubble(at: Vector3, radius: number)
	local spec = RISE.Rubble
	for _ = 1, Effects.Count(spec.Count) do
		local a = math.random() * math.pi * 2
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		Effects.Debris({
			Size = Vector3.new(0.8 + math.random() * 1.4, 0.6 + math.random() * 1.1, 0.8 + math.random() * 1.4),
			CFrame = CFrame.new(at + out * radius * math.random()) * CFrame.Angles(math.random() * 6, math.random() * 6, 0),
			Color = spec.Colour,
			Material = Enum.Material.Slate,
			Velocity = out * (8 + math.random() * 12) + Vector3.new(0, 22 + math.random() * 18, 0),
			Life = 1.8,
		})
	end
end

local function darkTowerRises(station: Model, building, owned: number)
	local form = building.LegendaryForm or building.Name
	local hot = EffectsConfig.DarkAccent(building.Id).Light -- (the lightning, the flash and the banner in the tower's accent)
	local function banner()
		Banners.Big(`The {form} rises!`, `Your {building.Name} evolved · {owned} owned`, hot, RISE.Banner.Seconds)
	end
	if Effects.Reduced() then
		flash(station, 0.6, hot)
		banner()
		return
	end
	local _, size = station:GetBoundingBox()
	local pad = station:GetPivot().Position
	local top = pad + Vector3.new(0, size.Y + RISE.Cloud.Above, 0)
	-- the tower waits under the ground while the sky darkens and the lightning strikes
	rise(station, RISE.EruptSeconds, RISE.EruptAt)
	local darken = Instance.new("ColorCorrectionEffect")
	darken.Name = "TowerDarken"
	darken.Parent = Lighting
	tweenTo(darken, RISE.Darken.Seconds, {
		Brightness = RISE.Darken.Brightness, Contrast = RISE.Darken.Contrast, Saturation = RISE.Darken.Saturation, TintColor = RISE.Darken.Tint,
	})
	-- the dark cloud over the pad
	local cloud = Instance.new("Part")
	cloud.Name = "TowerCloud"
	cloud.Anchored = true
	cloud.CanCollide, cloud.CanQuery, cloud.CanTouch = false, false, false
	cloud.Transparency = 1
	cloud.Size = Vector3.new(RISE.Cloud.Size, 3, RISE.Cloud.Size)
	cloud.CFrame = CFrame.new(top)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = EffectsConfig.Texture("SmokePuff")
	smoke.Color = ColorSequence.new(RISE.Cloud.Color[1], RISE.Cloud.Color[2])
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 10), NumberSequenceKeypoint.new(1, 18) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.15), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(2.4, 3.4)
	smoke.Speed = NumberRange.new(0.5, 2)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.RotSpeed = NumberRange.new(-20, 20)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.Shape = Enum.ParticleEmitterShape.Box
	smoke.Rate = RISE.Cloud.Rate
	smoke.Parent = cloud
	cloud.Parent = Effects.Folder()
	smoke:Emit(12)
	-- lightning into the empty pad
	for _, at in RISE.Strikes do
		task.delay(at, function()
			local from = top + Vector3.new((math.random() - 0.5) * 10, 0, (math.random() - 0.5) * 10)
			strike(from, pad + Vector3.new((math.random() - 0.5) * 2, 0.4, (math.random() - 0.5) * 2), hot)
			Effects.Shake(0.35, 0.25)
			puff(pad, 2, 5)
		end)
	end
	-- the tower erupts out of the ground
	task.delay(RISE.EruptAt, function()
		Effects.Sound("CometLand")
		Effects.Shake(1.1, RISE.EruptSeconds)
		rubble(pad, math.max(size.X, size.Z) / 2)
		puff(pad, math.max(size.X, size.Z) / 2, 18)
		banner()
	end)
	task.delay(RISE.EruptAt + RISE.EruptSeconds, function()
		flash(station, 0.7, hot)
	end)
	-- the darkness lifts
	task.delay(RISE.Lift, function()
		smoke.Enabled = false
		tweenTo(darken, RISE.LiftSeconds, { Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) })
		task.wait(math.max(RISE.LiftSeconds, 3.5))
		darken:Destroy()
		cloud:Destroy()
	end)
end

ClientState.Event("Built", function(payload)
	if type(payload) ~= "table" or type(payload.BuildingId) ~= "string" then
		return
	end
	local building = BuildingConfig.Get(payload.BuildingId)
	local owned = tonumber(payload.Owned) or 0
	local before = owned - (tonumber(payload.Count) or 0)
	local evolved = not payload.First and tierFor(owned) > tierFor(before)
	if not building or not (payload.First or evolved) then
		return
	end
	task.wait(0.1) -- (the server's new station arrives with or just after the notice)
	local tier = tierFor(owned)
	if evolved and tier >= #BuildingConfig.StationMilestones and BuildingConfig.DarkTowers[building.Id] then
		local station = stationOfTier(building.Id, tier)
		if station and station:IsA("Model") then
			darkTowerRises(station, building, owned)
			return
		end
	end
	local station = stationOf(payload.BuildingId)
	if not station then
		return
	end
	local cf, size = bounds(station)
	local base = cf.Position - Vector3.new(0, size.Y / 2, 0)
	if payload.First then
		rise(station)
		puff(base, math.max(size.X, size.Z) / 2, 14)
		Effects.Shake(0.35, 0.3)
	else
		flash(station, 0.9)
		puff(base, math.max(size.X, size.Z) / 2, 18)
		Effects.Shake(0.7, 0.45)
		Banners.Big(`Your {building.Name} evolved!`, `{owned} owned`, Color3.fromRGB(255, 230, 140), 2.4)
	end
end)

ClientState.Event("Upgraded", function(payload)
	local upgrade = type(payload) == "table" and UpgradeConfig.Get(payload.UpgradeId)
	if not upgrade or upgrade.Kind ~= "Building" or not upgrade.Building then
		return
	end
	task.wait(0.1)
	local station = stationOf(upgrade.Building)
	if not station then
		return
	end
	local cf, size = bounds(station)
	flash(station, 0.6)
	puff(cf.Position - Vector3.new(0, size.Y / 2, 0), math.max(size.X, size.Z) / 2, 10)
	Effects.Shake(0.3, 0.25)
end)
