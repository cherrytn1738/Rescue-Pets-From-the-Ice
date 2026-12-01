--[[
CometView (client): the Ice Comet in the world (docs/GAME_DESIGN.md, "Social and events"), drawn by every client from
Workspace.IceComet's attributes (IceCometService) and the templates ReplicatedStorage.IceComet / IceCometCrater
(tools/blender/ice_comet.py; a plain greybox comet stands in if they're missing).
 - Landing (a new Id with State "Landed"): no streak across the sky. A bright flash at the spot, the comet slams into
   its crater, a shockwave ring races out through the snow, a burst of snow and ice shards, a low boom (CometLand) and
   a small camera shake nearby. A comet already standing when you join just appears.
 - Standing: it steams and sparkles in its scorched crater, with a soft cyan-gold light (pulsing gently) that reads at
   day, dusk and night.
 - Fading (State back to "Idle"): its six rock chunks crack apart and drift outward, the core flashes, everything fades
   with sparkles over GameConfig.IceComet.FadeSeconds.
 - CometView.Hit(): your tap on it (TapInput): a flash, the chime (CometTap) and a burst of sparks. The server decides
   whether it counted.
 - Every character whose player has Comet Power (CometPowerEndsAt ahead) glows faintly cyan.
Reduced effects: no camera shake, half the particles, no sparkles on the glowing players.
CometView.Start() runs it (IceComet.client).
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local GameConfig = require(ReplicatedStorage.GameConfig)
local UIKit = require(ReplicatedStorage.UIKit)
local Effects = require(script.Parent.Effects)

local CometView = {}

local SETTINGS = GameConfig.IceComet
local CYAN = Color3.fromRGB(110, 230, 255)
local GOLD = Color3.fromRGB(255, 214, 64)
local LIGHT = Color3.fromRGB(150, 225, 255)
local ROCK_CENTRE = Vector3.new(0, 2.8, 0) -- the rock's middle above the crater's centre (ice_comet.py)
local GLOW_CENTRE = Vector3.new(0, 4, 0)

local player = Players.LocalPlayer
local state = Workspace:WaitForChild("IceComet")

local current = nil -- { id, model, crater, chunks = { { part, offset } }, glows = { parts }, light, emitters, fading }
local hitEmitter = nil

local function texture(name: string): string
	return EffectsConfig.Textures[name] or EffectsConfig.Placeholder
end

local function anchored(p: BasePart)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
end

-- The comet and its crater from the templates, or a greybox stand-in.
local function build(): (Model, Model)
	local template = ReplicatedStorage:FindFirstChild("IceComet")
	local craterTemplate = ReplicatedStorage:FindFirstChild("IceCometCrater")
	local model, crater
	if template and craterTemplate then
		model, crater = template:Clone(), craterTemplate:Clone()
	else
		warn("[Comet] ReplicatedStorage.IceComet / IceCometCrater are missing: a plain comet stands in")
		model, crater = Instance.new("Model"), Instance.new("Model")
		local rock = Instance.new("Part")
		rock.Name = "IceCometChunkA"
		rock.Shape = Enum.PartType.Ball
		rock.Size = Vector3.one * 8
		rock.Color = Color3.fromRGB(120, 190, 240)
		rock.Material = Enum.Material.Ice
		rock.CFrame = CFrame.new(ROCK_CENTRE)
		rock.Parent = model
		local core = Instance.new("Part")
		core.Name = "IceCometCoreGlow"
		core.Shape = Enum.PartType.Ball
		core.Size = Vector3.one * 3
		core.Color = CYAN
		core.Material = Enum.Material.Neon
		core.CFrame = CFrame.new(GLOW_CENTRE + Vector3.new(0, 2.5, 0))
		core.Parent = model
		local floor = Instance.new("Part")
		floor.Name = "IceCometCraterScorch"
		floor.Shape = Enum.PartType.Cylinder
		floor.Size = Vector3.new(0.2, 24, 24)
		floor.Color = Color3.fromRGB(45, 50, 65)
		floor.CFrame = CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90))
		floor.Parent = crater
		model.WorldPivot, crater.WorldPivot = CFrame.identity, CFrame.identity
	end
	for _, m in { model, crater } do
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				anchored(p)
			end
		end
	end
	return model, crater
end

local function emitter(parent: Instance, props): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

-- An invisible anchored part at a world position, to carry emitters and lights.
local function holder(at: Vector3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = "CometFx"
	p.Size = Vector3.one * 0.2
	p.Transparency = 1
	anchored(p)
	p.CFrame = CFrame.new(at)
	p.Parent = parent
	return p
end

local function setTransparency(m: Instance, value: number, baseline)
	for p, base in baseline do
		if p.Parent then
			p.Transparency = base + (1 - base) * value
		end
	end
end

local function baselineOf(...: Instance)
	local out = {}
	for _, m in { ... } do
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.Name ~= "CometFx" and p.Name ~= "CometCollider" then
				out[p] = p.Transparency
			end
		end
	end
	return out
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function nearMe(point: Vector3, distance: number): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and ((root :: BasePart).Position - point).Magnitude <= distance
end

-- The landing: flash, shockwave, snow and shards, boom, shake.
local function landingBurst(origin: CFrame)
	local spot = origin.Position
	local folder = Effects.Folder()
	-- the flash: a bright ball swelling and fading, and the light jumping up
	local flash = Instance.new("Part")
	flash.Name = "CometFlash"
	flash.Shape = Enum.PartType.Ball
	flash.Material = Enum.Material.Neon
	flash.Color = Color3.fromRGB(225, 250, 255)
	flash.Size = Vector3.one * 4
	flash.Transparency = 0.05
	anchored(flash)
	flash.CastShadow = false
	flash.CFrame = CFrame.new(spot + Vector3.new(0, 3, 0))
	flash.Parent = folder
	local flashLight = Instance.new("PointLight")
	flashLight.Color = LIGHT
	flashLight.Brightness = 8
	flashLight.Range = 60
	flashLight.Parent = flash
	TweenService:Create(flash, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * 34, Transparency = 1 }):Play()
	TweenService:Create(flashLight, TweenInfo.new(0.6), { Brightness = 0 }):Play()
	task.delay(0.7, function()
		flash:Destroy()
	end)
	-- the shockwave: a glowing ring racing out through the snow, a white snow ring behind it
	for index, ring in { { Color3.fromRGB(150, 235, 255), Enum.Material.Neon, 0.25, 0.7, 70 }, { Color3.fromRGB(245, 250, 255), Enum.Material.SmoothPlastic, 0.1, 0.95, 52 } } do
		local wave = Instance.new("Part")
		wave.Name = "CometShockwave"
		wave.Shape = Enum.PartType.Cylinder
		wave.Material = ring[2]
		wave.Color = ring[1]
		wave.Transparency = ring[3]
		wave.Size = Vector3.new(0.3 + index * 0.2, 6, 6)
		anchored(wave)
		wave.CastShadow = false
		wave.CFrame = CFrame.new(spot + Vector3.new(0, 0.3 + index * 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
		wave.Parent = folder
		TweenService:Create(wave, TweenInfo.new(ring[4], Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.1, ring[5], ring[5]),
			Transparency = 1,
		}):Play()
		task.delay(ring[4] + 0.1, function()
			wave:Destroy()
		end)
	end
	-- the burst of snow, and ice shards flying out of the crater
	local burst = holder(spot + Vector3.new(0, 1, 0), folder)
	local snow = emitter(burst, {
		Texture = texture("SmokePuff"),
		Color = ColorSequence.new(Color3.fromRGB(250, 252, 255)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.5), NumberSequenceKeypoint.new(1, 6) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(18, 36),
		SpreadAngle = Vector2.new(70, 70),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, -20, 0),
		Drag = 2,
		Rate = 0,
		LightInfluence = 1,
	})
	snow:Emit(Effects.Count(36))
	local sparkles = emitter(burst, {
		Texture = texture("Sparkle"),
		Color = ColorSequence.new(CYAN, GOLD),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.6, 1.2),
		Speed = NumberRange.new(20, 40),
		SpreadAngle = Vector2.new(80, 80),
		EmissionDirection = Enum.NormalId.Top,
		LightEmission = 1,
		Rate = 0,
	})
	sparkles:Emit(Effects.Count(30))
	task.delay(2, function()
		burst:Destroy()
	end)
	for _ = 1, Effects.Count(14) do
		local angle = math.random() * math.pi * 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		Effects.Debris({
			Size = Vector3.new(0.5 + math.random() * 0.6, 1 + math.random() * 1.4, 0.5 + math.random() * 0.6),
			CFrame = CFrame.new(spot + out * 4 + Vector3.new(0, 2, 0)),
			Color = Color3.fromRGB(170, 230, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.2,
			Velocity = out * (18 + math.random() * 16) + Vector3.new(0, 22 + math.random() * 16, 0),
			Life = 1.6,
			CanCollide = true,
		})
	end
	Effects.Sound("CometLand")
	if nearMe(spot, 150) then
		Effects.Shake(0.7, 0.5)
	end
end

-- The standing comet's steam, sparkles and light.
local function decorate(entry, origin: CFrame)
	local glowHolder = holder((origin * CFrame.new(GLOW_CENTRE)).Position, entry.model)
	local light = Instance.new("PointLight")
	light.Color = LIGHT
	light.Brightness = 2.2
	light.Range = 24
	light.Shadows = false
	light.Parent = glowHolder
	entry.light = light
	local top = holder((origin * CFrame.new(0, 6.5, 0)).Position, entry.model)
	entry.emitters = {
		emitter(top, {
			Texture = texture("SmokePuff"),
			Color = ColorSequence.new(Color3.fromRGB(235, 245, 255)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 4.5) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(2, 3),
			Speed = NumberRange.new(2, 4),
			SpreadAngle = Vector2.new(25, 25),
			EmissionDirection = Enum.NormalId.Top,
			Rate = Effects.Count(5),
			LightInfluence = 1,
		}),
		emitter(glowHolder, {
			Texture = texture("Sparkle"),
			Color = ColorSequence.new(CYAN, GOLD),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.5, 0.9), NumberSequenceKeypoint.new(1, 0) }),
			Lifetime = NumberRange.new(1, 1.8),
			Speed = NumberRange.new(2, 5),
			SpreadAngle = Vector2.new(180, 180),
			LightEmission = 1,
			Rate = Effects.Count(9),
		}),
	}
	hitEmitter = emitter(glowHolder, {
		Texture = texture("Sparkle"),
		Color = ColorSequence.new(GOLD, CYAN),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.3), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(16, 30),
		SpreadAngle = Vector2.new(180, 180),
		LightEmission = 1,
		Rate = 0,
	})
	-- a solid core you can't walk through (the meshes themselves don't collide)
	local collider = Instance.new("Part")
	collider.Name = "CometCollider"
	collider.Shape = Enum.PartType.Ball
	collider.Size = Vector3.one * 7.5
	collider.Transparency = 1
	collider.Anchored, collider.CanCollide, collider.CanQuery, collider.CanTouch = true, true, false, false
	collider.CFrame = origin * CFrame.new(ROCK_CENTRE)
	collider.Parent = entry.model
end

local function show(id: number, landing: boolean)
	local spot = state:GetAttribute("Spot")
	if typeof(spot) ~= "Vector3" then
		return
	end
	local model, crater = build()
	local yaw = math.rad((id * 137.5) % 360) -- (every client turns it the same way)
	local origin = CFrame.new(spot) * CFrame.Angles(0, yaw, 0)
	model.Name, crater.Name = "IceCometView", "IceCometCraterView"
	model:PivotTo(origin)
	crater:PivotTo(origin)
	local entry = { id = id, model = model, crater = crater, origin = origin, chunks = {}, glows = {}, born = os.clock() }
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			if string.match(p.Name, "^IceCometChunk") then
				table.insert(entry.chunks, { part = p, start = p.CFrame })
			elseif string.match(p.Name, "Glow$") then
				table.insert(entry.glows, p)
			end
		end
	end
	decorate(entry, origin)
	entry.baseline = baselineOf(model, crater)
	crater.Parent = Effects.Folder()
	model.Parent = Effects.Folder()
	current = entry
	if landing then
		-- it slams in: a little high, then down into the crater with a squash, the crater punching in round it
		model:PivotTo(origin * CFrame.new(0, 6, 0))
		setTransparency(crater, 1, entry.baseline)
		local start = os.clock()
		local connection
		connection = RunService.RenderStepped:Connect(function()
			local t = os.clock() - start
			if current ~= entry or t > 0.5 then
				connection:Disconnect()
				if current == entry then
					model:PivotTo(origin)
					setTransparency(crater, 0, entry.baseline)
				end
				return
			end
			local drop = math.max(0, 1 - t / 0.08)
			local squash = if t > 0.08 then math.sin(math.min(1, (t - 0.08) / 0.3) * math.pi) * 0.6 else 0
			model:PivotTo(origin * CFrame.new(0, drop * 6 - squash, 0))
			setTransparency(crater, math.max(0, 1 - t / 0.12), entry.baseline)
		end)
		landingBurst(origin)
	end
end

-- The comet cracks apart: the chunks drift outward and fade, the core flashes, sparkles.
local function fade(entry)
	if entry.fading then
		return
	end
	entry.fading = true
	local seconds = SETTINGS.FadeSeconds
	local rock = entry.origin * CFrame.new(ROCK_CENTRE)
	for _, e in entry.emitters or {} do
		e.Enabled = false
	end
	if hitEmitter then
		hitEmitter:Emit(Effects.Count(40))
	end
	local collider = entry.model:FindFirstChild("CometCollider")
	if collider then
		collider:Destroy()
	end
	local start = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - start) / seconds, 0, 1)
		for _, chunk in entry.chunks do
			local away = chunk.start.Position - rock.Position
			local direction = if away.Magnitude > 0.01 then away.Unit else Vector3.yAxis
			local ease = 1 - (1 - t) ^ 2
			chunk.part.CFrame = chunk.start * CFrame.new(chunk.start:VectorToObjectSpace(direction * 7 * ease + Vector3.new(0, 2.5 * math.sin(ease * math.pi), 0)))
				* CFrame.Angles(ease * 0.5, ease * 0.3, 0)
			chunk.part.Transparency = math.clamp((t - 0.25) / 0.75, 0, 1)
		end
		for _, glow in entry.glows do
			glow.Transparency = math.clamp(t * 1.6, 0, 1)
		end
		if entry.light then
			entry.light.Brightness = if t < 0.12 then 6 else 2.2 * (1 - t)
		end
		setTransparency(entry.crater, math.clamp((t - 0.3) / 0.7, 0, 1), entry.baseline)
		if t >= 1 then
			connection:Disconnect()
			entry.model:Destroy()
			entry.crater:Destroy()
		end
	end)
end

-- Your tap on the comet: a flash, the chime and sparks (TapInput calls this; the server decides if it counted).
function CometView.Hit()
	local entry = current
	if not entry or entry.fading then
		return
	end
	Effects.Sound("CometTap")
	if hitEmitter then
		hitEmitter:Emit(Effects.Count(28))
	end
	local flash = Instance.new("Part")
	flash.Name = "CometHitFlash"
	flash.Shape = Enum.PartType.Ball
	flash.Material = Enum.Material.Neon
	flash.Color = Color3.fromRGB(235, 252, 255)
	flash.Size = Vector3.one * 7
	flash.Transparency = 0.35
	anchored(flash)
	flash.CastShadow = false
	flash.CFrame = entry.origin * CFrame.new(ROCK_CENTRE)
	flash.Parent = Effects.Folder()
	TweenService:Create(flash, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * 14, Transparency = 1 }):Play()
	task.delay(0.35, function()
		flash:Destroy()
	end)
	if entry.light then
		entry.light.Brightness = 6
	end
end

-- Where the comet stands now (nil when none): TapInput's range check, the HUD's GO! and chip.
function CometView.Standing(): (number?, Vector3?)
	if state:GetAttribute("State") ~= "Landed" then
		return nil, nil
	end
	return state:GetAttribute("Id"), state:GetAttribute("Spot")
end

-- Comet Power glow on characters ------------------------------------------------------------------------------

local function glowOn(character: Model)
	if character:FindFirstChild("CometGlow") then
		return
	end
	local highlight = Instance.new("Highlight")
	highlight.Name = "CometGlow"
	highlight.FillColor = Color3.fromRGB(90, 220, 255)
	highlight.FillTransparency = 0.82
	highlight.OutlineColor = Color3.fromRGB(150, 240, 255)
	highlight.OutlineTransparency = 0.4
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = character
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		local light = Instance.new("PointLight")
		light.Name = "CometGlowLight"
		light.Color = Color3.fromRGB(120, 225, 255)
		light.Brightness = 0.9
		light.Range = 10
		light.Parent = root
		if not Effects.Reduced() then
			emitter(root, {
				Name = "CometGlowSparkles",
				Texture = texture("Sparkle"),
				Color = ColorSequence.new(CYAN),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }),
				Lifetime = NumberRange.new(0.6, 1),
				Speed = NumberRange.new(1, 3),
				SpreadAngle = Vector2.new(180, 180),
				LightEmission = 1,
				Rate = 5,
			})
		end
	end
end

local function glowOff(character: Model)
	for _, name in { "CometGlow" } do
		local found = character:FindFirstChild(name)
		if found then
			found:Destroy()
		end
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		for _, name in { "CometGlowLight", "CometGlowSparkles" } do
			local found = root:FindFirstChild(name)
			if found then
				found:Destroy()
			end
		end
	end
end

local function refreshGlows()
	local now = serverNow()
	local windowOpen = UIKit.AnyWindowOpen()
	for _, other in Players:GetPlayers() do
		local character = other.Character
		if character then
			local endsAt = other:GetAttribute("CometPowerEndsAt")
			if type(endsAt) == "number" and endsAt > now then
				glowOn(character)
				-- (off while a window is open: a Highlight is drawn after the window's blur, sharp over a blurred world)
				local glow = character:FindFirstChild("CometGlow")
				if glow and glow:IsA("Highlight") then
					glow.Enabled = not windowOpen
				end
			else
				glowOff(character)
			end
		end
	end
end

-- Start ------------------------------------------------------------------------------------------------------

local function sync()
	local landed = state:GetAttribute("State") == "Landed"
	local id = state:GetAttribute("Id") or 0
	if current and (not landed or current.id ~= id) then
		fade(current)
		current = nil
	end
	if landed and not current then
		local landsAt = state:GetAttribute("LandsAt") or 0
		show(id, serverNow() - landsAt < 2)
	end
end

function CometView.Start()
	state:GetAttributeChangedSignal("State"):Connect(sync)
	state:GetAttributeChangedSignal("Id"):Connect(sync)
	sync()
	local last = 0
	RunService.Heartbeat:Connect(function()
		local entry = current
		if entry and entry.light and not entry.fading then
			-- a gentle pulse, settling back after a hit's flash
			local target = 2.2 + 0.5 * math.sin(os.clock() * 4)
			entry.light.Brightness += (target - entry.light.Brightness) * 0.15
		end
		if os.clock() - last > 0.25 then
			last = os.clock()
			refreshGlows()
		end
	end)
end

return CometView
