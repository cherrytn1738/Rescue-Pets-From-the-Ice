--[[
PetVariants (client): a pet's variant look (docs/GAME_DESIGN.md, "Variants"; VariantConfig's Look). On every pet:
the part-built ones get each part tinted (keeping its shading; the eyes stay), the four mesh giants show their grey twin
(the Gold set, PetLooks) tinted instead, since their own meshes carry their colours in the vertices.

  Frosted     a frost-blue sheen, the Ice material and a few sparkles; on a mesh giant (its meshes carry their colours
              in their vertices) a see-through frost-white shell over it (its grey twin, a hair bigger: GiantShell) and
              bigger, more sparkles
  Crystal     translucent ice-blue glass
  Aurora      slowly shifting green, teal and purple       (Step)
  Prismatic   a cycling rainbow                            (Step)
  Celestial   deep blue with drifting stars and a halo
  Eternal     radiant white-gold with light rays
  Absolute Zero  black ice with blue flame wisps and a frost aura on the ground

  PetVariants.BuildLook(variantId, golden) -> "Normal" | "Golden"   the look to build the pet with (PetLooks.Build)
  PetVariants.KeepsTwin(variantId) -> boolean   a stripped mesh giant must keep its grey twin (the Frosted shell)
  PetVariants.Apply(model, creatureId, variantId, size) -> handle?  { emitters, light, Step(now) }: the colours now, the
                                       particles (off until the caller turns them on: PetFollow's rules, half rate for
                                       others', none far away or with reduced effects)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local PetLooks = require(ReplicatedStorage.Pets.PetLooks)
local VariantRules = require(ReplicatedStorage.VariantRules)

local PetVariants = {}

local TEX = EffectsConfig.Textures

local function tinted(look): boolean
	return look ~= nil and (look.Colour ~= nil or look.Colours ~= nil or look.Rainbow == true)
end

function PetVariants.BuildLook(variantId: string?, golden: boolean?): string
	local look = VariantRules.Get(variantId).Look
	if tinted(look) then
		return "Golden" -- (the giants' grey twin, tinted below; part-built pets are re-coloured anyway)
	end
	return if golden then "Golden" else "Normal"
end

function PetVariants.KeepsTwin(variantId: string?): boolean
	local look = VariantRules.Get(variantId).Look
	return look ~= nil and look.GiantShell ~= nil
end

local function luminance(c: Color3): number
	return 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
end

local function shade(tint: Color3, base: Color3): Color3
	local k = 0.45 + 0.8 * luminance(base)
	return Color3.new(math.min(1, tint.R * k), math.min(1, tint.G * k), math.min(1, tint.B * k))
end

-- The colour a cycling look has at `now` (Aurora's three colours, or Prismatic's rainbow), for a part at offset `phase`.
local function cycleColour(look, now: number, phase: number): Color3
	local t = (now / (look.CycleSeconds or 4) + phase) % 1
	if look.Rainbow then
		return Color3.fromHSV(t, 0.65, 1)
	end
	local colours = look.Colours
	local scaled = t * #colours
	local index = math.floor(scaled)
	local a, b = colours[index % #colours + 1], colours[(index + 1) % #colours + 1]
	local f = scaled - index
	f = f * f * (3 - 2 * f)
	return a:Lerp(b, f)
end

local function emitter(parent: Instance, name: string, texture: string?, colour: Color3, size: number, rate: number)
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = texture or ""
	e.Color = ColorSequence.new(colour)
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(1, 1.8)
	e.Rate = rate
	e.SpreadAngle = Vector2.new(180, 180)
	e.Enabled = false
	e:SetAttribute("BaseRate", rate)
	e.Parent = parent
	return e
end

local function weldedPart(model: Model, root: BasePart, name: string, size: Vector3, cframe: CFrame, colour: Color3, transparency: number)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false, false
	part.Material = Enum.Material.Neon
	part.Color = colour
	part.Transparency = transparency
	part.Size = size
	part.CFrame = cframe
	part.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, part
	weld.Parent = part
	part.Parent = model
	return part
end

-- The pet's head: a part-built pet's "B_head" box, a mesh giant's head mesh (its "head__Normal" or "head__Gold" twin).
local HEADS = { b_head = true, head__normal = true, head__gold = true }
local function headPart(model: Model): BasePart?
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and HEADS[string.lower(part.Name)] then
			return part
		end
	end
	return nil
end

function PetVariants.Apply(model: Model, creatureId: string, variantId: string?, size: number)
	local variant = VariantRules.Get(variantId)
	local look = variant.Look
	if not look then
		return nil
	end
	local data = PetLooks.Data(creatureId)
	local mesh = model:GetAttribute("MeshPet") == true
	local eyes = data and data.Eyes or {}
	-- the parts to colour, with their own colours
	local parts = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local set = part:GetAttribute("Set")
			local skip = set == "Glow" or set == "Far" or part:GetAttribute("GlowKey") == "Eye" or eyes[part.Name] ~= nil
				or (mesh and set ~= "Gold")
			if not skip then
				table.insert(parts, { part = part, base = part.Color, phase = (part.Position.Y * 0.05) % 1 })
			end
		end
	end
	for _, entry in parts do
		local part = entry.part
		if look.Sheen then
			part.Color = entry.base:Lerp(look.Sheen, look.SheenShare or 0.35) -- (a frost-blue sheen: it shows on white fur too)
		elseif look.Colour then
			part.Color = shade(look.Colour, if mesh then Color3.new(0.75, 0.75, 0.75) else entry.base)
		end
		if look.Transparency then
			part.Transparency = look.Transparency
		end
		if look.Material then
			part.Material = Enum.Material[look.Material]
		elseif look.Colour or look.Colours or look.Rainbow then
			part.Material = Enum.Material.SmoothPlastic
		end
	end
	-- a mesh giant in its normal colours: its grey twin becomes a frost-white shell over it (it moves with it: the same
	-- joints), shown and hidden with the near version (PetFollow: FrostShell, ShownTransparency)
	local shell = mesh and look.GiantShell
	if shell and model:GetAttribute("Look") == "Normal" then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part:GetAttribute("Set") == "Gold" then
				part.Color = shell.Colour
				part.Material = Enum.Material[shell.Material]
				part.Transparency = shell.Transparency
				part.Size *= 1 + shell.Grow
				part.CastShadow = false
				part:SetAttribute("FrostShell", true)
				part:SetAttribute("ShownTransparency", shell.Transparency)
			end
		end
	end
	-- the extras: particles round the pet, a halo, a frost aura on the ground, a warm light
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	local handle = { emitters = {}, parts = parts, look = look }
	if root then
		-- (placed from the pet's bounding box, not its pivot: a pet's pivot is at its feet)
		local box, extents = model:GetBoundingBox()
		local middle = box.Position
		local top = middle.Y + extents.Y * 0.5
		local bottom = middle.Y - extents.Y * 0.5
		local at = Instance.new("Attachment")
		at.Name = "VariantFX"
		at.Parent = root -- (parented first: a WorldPosition set before has no part to be relative to, and ends up off the pet)
		at.WorldPosition = middle
		-- the drifting particles (sparkles, stars, wisps) start on the surface of a box round the pet: an invisible part
		-- its size, welded on (PetFade and PetFollow skip invisible parts). From the middle of a big pet they never left
		-- its body.
		local surface = weldedPart(model, root, "VariantFXBox", extents, box, Color3.new(1, 1, 1), 1)
		local function onSurface(e: ParticleEmitter)
			e.Shape = Enum.ParticleEmitterShape.Box
			e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
			e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
			return e
		end
		local spark = look.Sparkle or look.Stars or look.Wisps
		if look.Sparkle then
			local giant = mesh and look.GiantSparkleRate
			local sparkles = onSurface(emitter(surface, "VariantSparkles", TEX.Sparkle, look.Sparkle, size * (if giant then 0.09 else 0.06),
				if giant then look.GiantSparkleRate else (look.SparkleRate or 3)))
			if giant then
				-- (a giant's spread out over its whole body, slowing as they go, so they twinkle on it, not in a clump)
				sparkles.Speed = NumberRange.new(size * 0.05, size * 0.12)
				sparkles.Drag = 3
				sparkles.Lifetime = NumberRange.new(0.8, 1.4)
				sparkles.LightEmission = 0.35 -- (white specks that read on snow by day too: a fully additive one vanished)
				sparkles.Brightness = 2
			end
			table.insert(handle.emitters, sparkles)
		end
		if look.Stars then
			local stars = onSurface(emitter(surface, "VariantStars", TEX.Star or TEX.Sparkle, look.Stars, size * 0.07, look.SparkleRate or 5))
			stars.Speed = NumberRange.new(size * 0.02, size * 0.06)
			stars.Lifetime = NumberRange.new(2, 3.5)
			table.insert(handle.emitters, stars)
		end
		if look.Rays then
			local rays = emitter(at, "VariantRays", TEX.SoftGlow, look.Rays, size * 0.9, 1.5)
			rays.LockedToPart = true
			rays.Speed = NumberRange.new(0)
			rays.Rotation = NumberRange.new(0, 360)
			rays.RotSpeed = NumberRange.new(-25, 25)
			rays.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.6), NumberSequenceKeypoint.new(1, 1) })
			table.insert(handle.emitters, rays)
			local light = Instance.new("PointLight")
			light.Color, light.Brightness, light.Range, light.Shadows = look.Rays, 1.2, size * 1.2, false
			light.Enabled = false
			light.Parent = at
			handle.light = light
		end
		if look.Wisps then
			local wisps = onSurface(emitter(surface, "VariantWisps", TEX.Ember, look.Wisps, size * 0.12, look.SparkleRate or 6))
			wisps.Acceleration = Vector3.new(0, size * 0.4, 0)
			wisps.Speed = NumberRange.new(size * 0.05, size * 0.15)
			table.insert(handle.emitters, wisps)
		end
		if look.Halo then
			-- a ring of small glowing pieces over the head: just above the top of the pet, centred over its head
			local head = headPart(model)
			local over = if head then head.Position else middle
			local y = top + size * 0.08
			local radius = math.max(0.35, size * 0.16)
			for k = 0, 11 do
				local a = k / 12 * math.pi * 2
				local position = Vector3.new(over.X + math.cos(a) * radius, y, over.Z + math.sin(a) * radius)
				weldedPart(model, root, "VariantHalo", Vector3.new(radius * 0.55, size * 0.025, size * 0.025),
					CFrame.lookAt(position, position + Vector3.new(-math.sin(a), 0, math.cos(a))), look.Halo, 0.15)
			end
		end
		if look.Frost then
			-- a disc just above the pet's lowest point (its feet), under its middle
			weldedPart(model, root, "VariantFrost", Vector3.new(0.06, extents.X * 1.3 + 1, extents.Z * 1.3 + 1),
				CFrame.new(middle.X, bottom + 0.05, middle.Z) * CFrame.Angles(0, 0, math.rad(90)), look.Frost, 0.6).Shape = Enum.PartType.Cylinder
		end
		handle.sparkColour = spark
	end
	function handle.Step(now: number)
		if not (look.Colours or look.Rainbow) then
			return
		end
		for _, entry in parts do
			local colour = cycleColour(look, now, entry.phase)
			entry.part.Color = shade(colour, if mesh then Color3.new(0.8, 0.8, 0.8) else entry.base)
		end
	end
	handle.Step(os.clock())
	return handle
end

return PetVariants
