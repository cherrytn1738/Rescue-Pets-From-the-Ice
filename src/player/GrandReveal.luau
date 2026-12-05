--[[
GrandReveal (client): the world side of the grand reveal, a Legendary's or Mythic's (docs/GAME_DESIGN.md, "The rescue
reveal"; numbers and colours in RouletteConfig.Grand; RescueReveal drives it from its own clock, so StudioRevealAt
pictures work too). The Mythic's is the Legendary's, bigger, in shifting aurora and rainbow colours instead of gold.

  local fx = GrandReveal.new(args)   args: { Kind, Line (RouletteRules.GrandTimeline), Focus (the block's middle),
                                     Ground (the mound's ground point), BlockSize, ToCamera (flat, from the block towards
                                     the camera), CreatureId, Variant, Reduced }
  fx:Step(t, dt)                     the sky darkening, the ground pulses and the beams out of the cracks (the build-up),
                                     embers and snow lifting, the landing's ring and eruption in slow motion, the creature
  fx:Slam(t)                         the landing: a shockwave ring across the ground, the eruption, a white-gold light
  fx:Rise(t)                         the reveal: the creature rises out of a pillar of light (its flourish FlourishAt s in),
                                     god rays behind it, an aura ring spreading on the ground
  fx:Frame(tilt, fov) -> CFrame?     where the camera frames the risen creature, tilting up (tilt 0..1) to show its size
  fx:Destroy() -> CFrame?            everything goes; returns where the creature stood (RescueMoment takes over there)
Reduced effects: no slow motion, half the particles (the camera is RescueReveal's: it doesn't move then).
]]
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CreatureConfig = require(ReplicatedStorage.CreatureConfig)
local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local PetLooks = require(ReplicatedStorage.Pets.PetLooks)
local RouletteConfig = require(ReplicatedStorage.RouletteConfig)
local Effects = require(script.Parent.Effects)
local PetVariants = require(script.Parent.PetVariants)

local GrandReveal = {}
GrandReveal.__index = GrandReveal

local TEX = EffectsConfig.Textures

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function neon(parent: Instance, name: string, colour: Color3, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = Enum.Material.Neon
	part.Color = colour
	part.Transparency = transparency
	part.Parent = parent
	return part
end

-- A flat disc on the ground (a cylinder lying on its side: its axis up)
local function disc(parent: Instance, name: string, colour: Color3): Part
	local part = neon(parent, name, colour, 1)
	part.Shape = Enum.PartType.Cylinder
	return part
end

local function placeDisc(part: Part, ground: Vector3, radius: number, thickness: number)
	part.Size = Vector3.new(thickness, radius * 2, radius * 2)
	part.CFrame = CFrame.new(ground + Vector3.new(0, thickness / 2 + 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90))
end

-- The kind's colour at time `now` for item `index`: gold tones in turn, or the aurora's colours shifting (Mythic)
function GrandReveal.Colour(kind: string, now: number, index: number?): Color3
	local grand = RouletteConfig.Grand[kind]
	local list = grand.Colours
	if grand.Rainbow then
		local x = (now * 0.35 + (index or 0) * 0.27) % 1 * #list
		local i = math.floor(x)
		local a, b = list[i % #list + 1], list[(i + 1) % #list + 1]
		return a:Lerp(b, smooth(x - i))
	end
	return list[((index or 0) % #list) + 1]
end

local function sequenceOf(kind: string): ColorSequence
	local grand = RouletteConfig.Grand[kind]
	local keys = {}
	for i, colour in grand.Colours do
		table.insert(keys, ColorSequenceKeypoint.new((i - 1) / math.max(1, #grand.Colours - 1), colour))
	end
	return ColorSequence.new(keys)
end

local function emitter(parent: Instance, name: string, texture: string?, colour: ColorSequence, size: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = texture or ""
	e.Color = colour
	e.LightEmission = 0.6
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.8, 0.4), NumberSequenceKeypoint.new(1, 1) })
	e.Rate = 0
	e.Enabled = true
	e.Parent = parent
	return e
end

function GrandReveal.new(args)
	local self = setmetatable({}, GrandReveal)
	self.kind = args.Kind
	self.grand = RouletteConfig.Grand[args.Kind]
	self.line = args.Line
	self.focus = args.Focus
	self.ground = args.Ground
	self.blockSize = args.BlockSize
	self.toCamera = args.ToCamera
	self.creatureId = args.CreatureId
	self.variant = args.Variant
	self.reduced = args.Reduced == true
	self.particles = if self.reduced then 0.5 else 1
	self.folder = Instance.new("Folder")
	self.folder.Name = "GrandReveal"
	self.folder.Parent = Effects.Folder()
	-- the sky around the plot darkens (a colour correction of its own: the day-night look is left alone)
	self.sky = Instance.new("ColorCorrectionEffect")
	self.sky.Name = "GrandRevealSky"
	self.sky.Parent = Lighting
	-- embers and snow lifting off the ground round the block
	local width = math.max(self.blockSize.X, self.blockSize.Z)
	local floor = neon(self.folder, "LiftArea", Color3.new(1, 1, 1), 1)
	floor.Size = Vector3.new(width * 2.6, 0.2, width * 2.6)
	floor.CFrame = CFrame.new(self.ground + Vector3.new(0, 0.3, 0))
	self.embers = emitter(floor, "Embers", TEX.Ember or TEX.Sparkle, sequenceOf(self.kind), 0.45)
	self.embers.Lifetime = NumberRange.new(1.4, 2.4)
	self.embers.Speed = NumberRange.new(3, 7)
	self.embers.Acceleration = Vector3.new(0, 6, 0)
	self.embers.SpreadAngle = Vector2.new(20, 20)
	self.embers.EmissionDirection = Enum.NormalId.Top
	self.snow = emitter(floor, "Snow", TEX.Sparkle, ColorSequence.new(Color3.fromRGB(240, 250, 255)), 0.35)
	self.snow.LightEmission = 0
	self.snow.Lifetime = NumberRange.new(1.2, 2)
	self.snow.Speed = NumberRange.new(2, 5)
	self.snow.Acceleration = Vector3.new(0, 3, 0)
	self.snow.EmissionDirection = Enum.NormalId.Top
	-- the eruption at the landing (slowed down: its TimeScale)
	local erupt = neon(self.folder, "Eruption", Color3.new(1, 1, 1), 1)
	erupt.Size = Vector3.new(width, 0.2, width)
	erupt.CFrame = CFrame.new(self.ground + Vector3.new(0, 0.5, 0))
	self.eruption = emitter(erupt, "Eruption", TEX.Sparkle, sequenceOf(self.kind), 0.9)
	self.eruption.Enabled = false
	self.eruption.Lifetime = NumberRange.new(1.6, 2.6)
	self.eruption.Speed = NumberRange.new(24, 46)
	self.eruption.SpreadAngle = Vector2.new(28, 28)
	self.eruption.Acceleration = Vector3.new(0, -18, 0)
	self.eruption.EmissionDirection = Enum.NormalId.Top
	self.eruption.LightEmission = 1
	self.light = Instance.new("PointLight")
	self.light.Brightness, self.light.Range, self.light.Shadows = 0, 50, false
	self.light.Color = self.grand.Flash
	self.light.Parent = erupt
	self.pulsed = {}
	for index, at in self.line.Pulses do
		if at < 0 then
			self.pulsed[index] = true -- (no build-up to show: RescueReveal skipped it)
		end
	end
	self.beams = {}
	return self
end

-- A beam of light shooting up out of the block's cracks (one per ground pulse)
function GrandReveal:_beam(index: number, t: number)
	local size = self.blockSize
	local angle = index * 2.39996 -- (a golden-angle spread round the block)
	local radius = math.max(size.X, size.Z) * 0.32
	local from = self.focus + Vector3.new(math.cos(angle) * radius, size.Y * (0.15 - 0.1 * (index % 3)), math.sin(angle) * radius)
	local part = neon(self.folder, "CrackBeam" .. index, GrandReveal.Colour(self.kind, t, index), 0.2)
	part.Shape = Enum.PartType.Cylinder
	table.insert(self.beams, { part = part, from = from, born = t, index = index, tilt = CFrame.Angles(math.cos(angle) * 0.18, 0, math.sin(angle) * 0.18) })
end

function GrandReveal:Step(t: number, dt: number)
	local line, grand = self.line, self.grand
	-- the sky: darker over the build-up, a little lighter for the reveal, back as the bars leave
	local dark = smooth(t / 0.8)
	if t >= line.Reveal then
		dark *= 1 - 0.35 * smooth((t - line.Reveal) / 0.8)
	end
	if t >= line.Leave then
		dark *= 1 - smooth((t - line.Leave) / 0.4)
	end
	self.sky.Brightness = -grand.Darken * dark
	self.sky.Contrast = 0.18 * dark
	self.sky.Saturation = -0.1 * dark
	self.sky.TintColor = Color3.new(1, 1, 1):Lerp(grand.Tint, dark)
	-- the ground pulses: a shake and a beam out of the cracks each
	for index, at in line.Pulses do
		if not self.pulsed[index] and t >= at then
			self.pulsed[index] = true
			Effects.Shake(0.35 + 0.12 * index, 0.28)
			self:_beam(index, t)
		end
	end
	for _, beam in self.beams do
		local age = t - beam.born
		local grow = smooth(age / 0.25)
		local gone = if t >= line.Break then smooth((t - line.Break) / 0.35) else 0
		local height = grand.BeamHeight * grow
		local width = (0.5 + 0.35 * math.sin(age * 9 + beam.index)) * (1 + 0.6 * math.max(0, 1 - age * 3))
		beam.part.Size = Vector3.new(math.max(height, 0.1), width, width)
		beam.part.CFrame = CFrame.new(beam.from) * beam.tilt * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
		beam.part.Transparency = 0.15 + 0.25 * (0.5 + 0.5 * math.sin(age * 13)) + 0.85 * gone
		beam.part.Color = GrandReveal.Colour(self.kind, t, beam.index)
	end
	-- embers and snow lift harder towards the break, then settle
	local lift = if t < line.Break then smooth(t / line.Break) else math.max(0, 1 - (t - line.Break) / 1.5)
	self.embers.Rate = 40 * lift * self.particles
	self.snow.Rate = 30 * lift * self.particles
	-- the landing in slow motion: the ring races out, the eruption hangs in the air, then everything speeds up again
	if self.slamAt then
		local since = t - self.slamAt
		local rate = 1
		if not self.reduced then
			local share = math.clamp(since / grand.SlowSeconds, 0, 1)
			rate = grand.SlowRate + (1 - grand.SlowRate) * share * share
		end
		self.eruption.TimeScale = rate
		self.slowTime = (self.slowTime or 0) + math.max(dt, 0) * rate
		local ringShare = math.clamp((if self.reduced then since else self.slowTime) / 0.9, 0, 1)
		if self.ring then
			placeDisc(self.ring, self.ground, 2 + 70 * (1 - (1 - ringShare) ^ 2), 0.35)
			self.ring.Transparency = 0.15 + 0.85 * ringShare
			self.ring.Color = GrandReveal.Colour(self.kind, t, 1)
		end
		self.light.Brightness = 10 * math.exp(-since * 2.5)
	end
	-- the creature: rising out of the light, its flourish, the god rays and the aura ring
	if self.model then
		self:_stepCreature(t, dt)
	end
end

function GrandReveal:Slam(t: number)
	if self.slamAt then
		return
	end
	self.slamAt = t
	self.ring = disc(self.folder, "Shockwave", self.grand.Flash)
	self.eruption:Emit(math.floor(self.grand.Eruption * self.particles))
	Effects.Shake(1.2, 0.5)
end

-- Where the creature stands: in front of the mound, towards the camera (the next block comes in behind it)
function GrandReveal:_spot(size: number): CFrame
	local half = math.max(self.blockSize.X, self.blockSize.Z) / 2
	local at = self.ground + self.toCamera * (half + size * 0.4 + 1)
	return CFrame.lookAt(at, at + self.toCamera)
end

function GrandReveal:Rise(t: number)
	if self.model or self.riseAt then
		return
	end
	self.riseAt = t
	local size = CreatureConfig.PetSize(self.creatureId)
	self.spot = self:_spot(size)
	local model = PetLooks.Build(self.creatureId, self.spot * CFrame.new(0, -size * 1.2, 0), PetVariants.BuildLook(self.variant, false))
	if not model then
		return
	end
	if self.variant and self.variant ~= "Normal" then
		self.variantLook = PetVariants.Apply(model, self.creatureId, self.variant, size)
		for _, e in (self.variantLook and self.variantLook.emitters) or {} do
			e.Enabled = not self.reduced
		end
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		end
	end
	model.Parent = self.folder
	self.model = model
	self.height = model:GetExtentsSize().Y
	self.animator = PetLooks.Animator(model, self.creatureId)
	if self.animator then
		self.animator:Play("Idle", true, 0)
		self.animator.OnSlam = function() -- the Titan's fists hit the ground: a burst of snow
			Effects.Shake(1, 0.4)
			local at = self.spot.Position
			for _ = 1, Effects.Count(24) do
				Effects.Debris({
					Size = Vector3.one * (0.6 + math.random() * 0.9),
					CFrame = CFrame.new(at + Vector3.new((math.random() - 0.5) * size, 0.5, (math.random() - 0.5) * size)),
					Color = Color3.fromRGB(240, 250, 255),
					Material = Enum.Material.Snow,
					Velocity = Vector3.new((math.random() - 0.5) * 40, 18 + math.random() * 22, (math.random() - 0.5) * 40),
					Life = 1.4,
				})
			end
		end
	end
	-- the pillar of light it rises out of, the aura ring, the god rays
	local h = math.max(self.height, size)
	self.pillar = neon(self.folder, "LightPillar", self.grand.Flash, 0.2)
	self.pillar.Shape = Enum.PartType.Cylinder
	self.aura = disc(self.folder, "AuraRing", GrandReveal.Colour(self.kind, t, 0))
	-- god rays: Beams fanning out from behind it, thin at the middle, wide and fading at their tips (not additive: an
	-- additive beam vanishes against snow by day)
	local holder = neon(self.folder, "GodRays", Color3.new(1, 1, 1), 1)
	holder.Size = Vector3.one * 0.2
	self.rays = {}
	for i = 1, self.grand.GodRays do
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Parent, a1.Parent = holder, holder
		local ray = Instance.new("Beam")
		ray.Name = "GodRay" .. i
		ray.Attachment0, ray.Attachment1 = a0, a1
		ray.FaceCamera = true
		ray.LightEmission, ray.LightInfluence = 0.35, 0
		ray.Width0, ray.Width1 = h * 0.03, h * (0.22 + 0.1 * (i % 3))
		ray.Segments = 1
		ray.Parent = holder
		table.insert(self.rays, { beam = ray, a0 = a0, a1 = a1, length = h * (1.5 + 0.35 * (i % 2)) })
	end
	self.size = h
	-- your own avatar steps out of the shot while the creature is up (it stood between the camera and the creature)
	self:_hideAvatar(true)
end

function GrandReveal:_stepCreature(t: number, dt: number)
	local grand = self.grand
	self:_hideAvatar(t < self.line.Leave) -- (every frame: Roblox's camera scripts set the character's fade too)
	local since = t - self.riseAt
	local h = self.size
	local rise = 1 - (1 - math.clamp(since / grand.Rise, 0, 1)) ^ 3
	self.model:PivotTo(self.spot * CFrame.new(0, -h * 1.2 * (1 - rise), 0))
	if self.animator then
		if not self.flourished and since >= grand.FlourishAt then
			self.flourished = true
			self.animator:Play("Flourish", false, 0.15)
		end
		pcall(self.animator.Step, self.animator, math.max(dt, 0))
	end
	if self.variantLook and self.variantLook.Step then
		self.variantLook.Step(os.clock())
	end
	-- the pillar flares and fades as it rises
	local pillarFade = smooth(since / (grand.Rise + 0.4))
	self.pillar.Size = Vector3.new(h * 2.4, h * (0.5 + 0.3 * (1 - pillarFade)), h * (0.5 + 0.3 * (1 - pillarFade)))
	self.pillar.CFrame = CFrame.new(self.spot.Position + Vector3.new(0, h * 1.1, 0)) * CFrame.Angles(0, 0, math.rad(90))
	self.pillar.Transparency = 0.25 + 0.75 * pillarFade
	-- the aura ring spreads on the ground and breathes
	local spread = smooth(since / 1.5)
	placeDisc(self.aura, self.spot.Position, h * (0.35 + 0.85 * spread), 0.2)
	self.aura.Transparency = 0.35 + 0.3 * spread + 0.12 * math.sin(t * 4)
	self.aura.Color = GrandReveal.Colour(self.kind, t, 0)
	-- god rays fanning behind it, facing the camera, turning slowly
	local camera = Workspace.CurrentCamera
	local centre = self.spot.Position + Vector3.new(0, h * 0.55, 0)
	local away = centre - camera.CFrame.Position
	away = Vector3.new(away.X, 0, away.Z)
	away = if away.Magnitude > 1e-3 then away.Unit else -self.toCamera
	local behind = centre + away * h * 0.6
	local face = CFrame.lookAt(behind, behind - away)
	local show = smooth(since / 0.8)
	for i, ray in self.rays do
		local angle = (i / #self.rays) * math.pi * 2 + t * 0.25
		local direction = (face * CFrame.Angles(0, 0, angle)).UpVector
		ray.a0.WorldPosition = behind + direction * h * 0.08
		ray.a1.WorldPosition = behind + direction * ray.length
		local strength = show * (0.55 + 0.2 * math.sin(t * 2.3 + i))
		ray.beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1 - strength), NumberSequenceKeypoint.new(0.6, 1 - strength * 0.6), NumberSequenceKeypoint.new(1, 1),
		})
		ray.beam.Color = ColorSequence.new(GrandReveal.Colour(self.kind, t, i))
	end
end

function GrandReveal:_hideAvatar(hidden: boolean)
	local character = Players.LocalPlayer.Character
	if not character then
		return
	end
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			item.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
	self.avatarHidden = hidden
end

-- The camera on the risen creature: pulled back far enough for all of it between the letterbox bars, a little below its
-- middle, looking up at it (tilt 0..1 raises the look from its middle towards its head).
function GrandReveal:Frame(tilt: number, fov: number): CFrame?
	if not self.spot then
		return nil
	end
	local h = self.size
	local distance = (h * 0.72) / math.tan(math.rad(fov / 2)) + h * 0.35
	local base = self.spot.Position
	local eye = base + self.toCamera * distance + Vector3.new(0, h * 0.28, 0)
	local target = base + Vector3.new(0, h * (0.46 + 0.16 * tilt), 0)
	return CFrame.lookAt(eye, target)
end

function GrandReveal:Destroy(): CFrame?
	local stood = self.model and self.model:GetPivot()
	if self.avatarHidden then
		self:_hideAvatar(false)
	end
	self.sky:Destroy()
	self.folder:Destroy()
	return stood
end

return GrandReveal
