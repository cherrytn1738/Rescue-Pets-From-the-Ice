--[[
WorldShapes: the world dressing's small shapes, built from plain Parts and two small meshes of its own, shared by the
server's builders (src/server/WorldDressing) and the clients (PadDressing, WorldLife). Every part is anchored, not
queryable (the tap's and the hover's rays pass through) and not touchable; it collides only where a builder says so.

  WorldShapes.Part(parent, name, size, cframe, color, material?, collide?)      a block
  WorldShapes.Ball(...) / Ellipsoid(...) / Cylinder(...) / Wedge(...)          the same, other shapes (a cylinder's
                                                                              axis is its X, as Roblox's)
  WorldShapes.Mound(parent, name, size, cframe, color, material?)   an Ellipsoid's top half (and a little below its
                                                        middle), for snow whose lower half is hidden: 158 triangles
                                                        where the whole ball is 432
  WorldShapes.Disc(parent, name, diameter, thickness, cframe, color, material?)   a flat 16-sided disc, 46 triangles
  (Mound and Disc clone ReplicatedStorage.DressingShapes, which the server publishes before it builds the dressing:
  tools/blender/dressing_shapes.py, MeshModels.PublishShapes. Until it's there, or if it didn't load, they are a
  sphere-meshed Part and a cylinder, as before.)
  WorldShapes.Rock(parent, cframe, size, color?)        two rough stones and a cap of snow
  WorldShapes.Drift(parent, cframe, size)               a mound of snow, half in the ground
  WorldShapes.Crate(parent, cframe, size) / Barrel(parent, cframe) / Sled(parent, cframe)
  WorldShapes.Lantern(parent, cframe, height, bulb)     a post and a lantern; its bulb carries the attribute
                                                        DressingBulb (WorldAmbience.client dims it by day)
  WorldShapes.Pickaxe(parent, cframe, scale)            a pick, its head at cframe
  WorldShapes.Igloo(parent, cframe, radius)             a snow dome and its tunnel, a warm glow inside
  WorldShapes.Snowman(parent, cframe, height)
  WorldShapes.Pine(parent, cframe, height, tall)        a snowy pine cloned from Workspace.Scenery (build_world.luau;
                                                        server: nothing if the place has none)
  WorldShapes.GroundAt(x, z)                            the terrain's height there (a ray down)
  WorldShapes.Emitter(part, kind)                       chimney smoke or a pot's steam (WorldDressingConfig.Ambient)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local EffectsConfig = require(ReplicatedStorage.EffectsConfig)
local MapConfig = require(ReplicatedStorage.MapConfig)
local WorldDressingConfig = require(ReplicatedStorage.WorldDressingConfig)

local WorldShapes = {}

WorldShapes.Snow = Color3.fromRGB(238, 245, 252)
WorldShapes.SnowShade = Color3.fromRGB(214, 228, 244)
-- The top of the plaza's snow (PlazaService: a disc 1 stud thick centred 0.1 above MapConfig.Ground).
WorldShapes.PlazaTop = MapConfig.Ground + 0.6

function WorldShapes.Part(parent: Instance?, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function WorldShapes.Ball(parent, name, diameter: number, cframe, color, material, collide)
	local p = WorldShapes.Part(parent, name, Vector3.one * diameter, cframe, color, material, collide)
	p.Shape = Enum.PartType.Ball
	return p
end

-- A squashed ball (a Ball part stays round, so a sphere mesh stretched to the size).
function WorldShapes.Ellipsoid(parent, name, size: Vector3, cframe, color, material)
	local p = WorldShapes.Part(parent, name, size, cframe, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- The dressing's own shape `name` (ReplicatedStorage.DressingShapes), or nil while it isn't there.
local function shapeTemplate(name: string): MeshPart?
	local folder = ReplicatedStorage:FindFirstChild("DressingShapes")
	local found = folder and folder:FindFirstChild(name)
	return if found and found:IsA("MeshPart") then found else nil
end

local function fromShape(template: MeshPart, parent, name, size: Vector3, cframe: CFrame, color, material): MeshPart
	local p = template:Clone()
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = true
	p.Transparency, p.Reflectance = 0, 0
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

-- The top half of an Ellipsoid of this size and centre, and a little below its middle (so a mound sunk on a slope
-- shows no gap), closed by a flat bottom: a drift, a bank, a cap of snow on a rock, a crate or a sign.
function WorldShapes.Mound(parent, name, size: Vector3, cframe, color, material)
	local template = shapeTemplate("DressingMound")
	if not template then
		return WorldShapes.Ellipsoid(parent, name, size, cframe, color, material)
	end
	-- (the mesh runs from 0.35 of the half-height below the middle to the top: its box's middle is 0.325 of it up)
	local half = size.Y / 2
	return fromShape(template, parent, name, Vector3.new(size.X, half * 1.35, size.Z), cframe * CFrame.new(0, half * 0.325, 0), color, material)
end

-- A flat round disc lying in cframe's XZ plane, centred on it: the many small flat things (footprints, trodden snow,
-- ice patches). (Round only: neither a mesh's nor a cylinder's size stretches it to an oval without flattening its
-- edge, so an oval is a few discs.)
function WorldShapes.Disc(parent, name, diameter: number, thickness: number, cframe, color, material)
	local template = shapeTemplate("DressingDisc")
	if template then
		return fromShape(template, parent, name, Vector3.new(diameter, thickness, diameter), cframe, color, material)
	end
	local p = WorldShapes.Part(parent, name, Vector3.new(thickness, diameter, diameter), cframe * CFrame.Angles(0, 0, math.rad(90)), color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

function WorldShapes.Cylinder(parent, name, length: number, diameter: number, cframe, color, material, collide)
	local p = WorldShapes.Part(parent, name, Vector3.new(length, diameter, diameter), cframe, color, material, collide)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- An upright cylinder standing on `base` (its axis up).
function WorldShapes.Post(parent, name, height: number, diameter: number, base: CFrame, color, material, collide)
	return WorldShapes.Cylinder(parent, name, height, diameter, base * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), color, material, collide)
end

function WorldShapes.Wedge(parent, name, size: Vector3, cframe, color, material, collide)
	local p = WorldShapes.Part(parent, name, size, cframe, color, material, collide)
	p.Shape = Enum.PartType.Wedge
	return p
end

local function model(parent: Instance?, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- A rough rock: two tilted stones and a cap of snow. `size` is about its width; turn it with cframe.
function WorldShapes.Rock(parent, cframe: CFrame, size: number, color: Color3?): Model
	local rock = model(parent, "Rock")
	local stone = color or Color3.fromRGB(112, 122, 138)
	WorldShapes.Part(rock, "Stone", Vector3.new(size, size * 0.7, size * 0.85), cframe * CFrame.new(0, size * 0.22, 0) * CFrame.Angles(math.rad(8), math.rad(20), math.rad(-6)), stone, Enum.Material.Slate, true)
	WorldShapes.Part(rock, "Stone2", Vector3.new(size * 0.6, size * 0.55, size * 0.6), cframe * CFrame.new(size * 0.42, size * 0.12, size * 0.2) * CFrame.Angles(math.rad(-10), math.rad(40), math.rad(12)), stone:Lerp(Color3.new(0, 0, 0), 0.12), Enum.Material.Slate)
	WorldShapes.Mound(rock, "SnowCap", Vector3.new(size * 0.95, size * 0.3, size * 0.8), cframe * CFrame.new(-size * 0.03, size * 0.58, 0) * CFrame.Angles(math.rad(6), math.rad(20), math.rad(-5)), WorldShapes.Snow, Enum.Material.Snow)
	return rock
end

-- A mound of snow, its lower half in the ground (size: width, height above the ground, depth).
function WorldShapes.Drift(parent, cframe: CFrame, size: Vector3): BasePart
	local p = WorldShapes.Mound(parent, "Drift", Vector3.new(size.X, size.Y * 2, size.Z), cframe, WorldShapes.Snow, Enum.Material.Snow)
	p.CastShadow = false
	return p
end

function WorldShapes.Crate(parent, cframe: CFrame, size: number): Model
	local crate = model(parent, "Crate")
	local wood, dark = WorldDressingConfig.Wood, WorldDressingConfig.DarkWood
	WorldShapes.Part(crate, "Box", Vector3.one * size, cframe * CFrame.new(0, size / 2, 0), wood, Enum.Material.WoodPlanks, true)
	for _, x in { -1, 1 } do -- dark edge boards on two faces
		WorldShapes.Part(crate, "Edge", Vector3.new(size * 0.12, size * 1.02, size * 1.04), cframe * CFrame.new(x * size * 0.44, size / 2, 0), dark, Enum.Material.Wood)
	end
	WorldShapes.Mound(crate, "SnowTop", Vector3.new(size * 0.9, size * 0.22, size * 0.85), cframe * CFrame.new(0, size + 0.02, 0), WorldShapes.Snow, Enum.Material.Snow)
	return crate
end

function WorldShapes.Barrel(parent, cframe: CFrame): Model
	local barrel = model(parent, "Barrel")
	WorldShapes.Post(barrel, "Body", 3, 2.2, cframe, WorldDressingConfig.Wood, Enum.Material.Wood, true)
	for _, y in { 0.5, 2.5 } do
		WorldShapes.Post(barrel, "Hoop", 0.2, 2.3, cframe * CFrame.new(0, y - 0.1, 0), Color3.fromRGB(70, 70, 78), Enum.Material.Metal)
	end
	WorldShapes.Mound(barrel, "SnowTop", Vector3.new(2, 0.35, 2), cframe * CFrame.new(0, 3.02, 0), WorldShapes.Snow, Enum.Material.Snow)
	return barrel
end

-- A red wooden sled, its front at -Z (cframe's LookVector), lying on the ground.
function WorldShapes.Sled(parent, cframe: CFrame): Model
	local sled = model(parent, "Sled")
	local red, runner = Color3.fromRGB(196, 54, 48), Color3.fromRGB(70, 60, 56)
	for _, x in { -0.9, 0.9 } do
		WorldShapes.Part(sled, "Runner", Vector3.new(0.18, 0.18, 4.4), cframe * CFrame.new(x, 0.1, 0.2), runner, Enum.Material.Metal)
		WorldShapes.Part(sled, "Curl", Vector3.new(0.18, 0.18, 0.9), cframe * CFrame.new(x, 0.42, -2.25) * CFrame.Angles(math.rad(55), 0, 0), runner, Enum.Material.Metal)
		WorldShapes.Part(sled, "Leg", Vector3.new(0.16, 0.5, 0.16), cframe * CFrame.new(x, 0.4, 1.2), runner, Enum.Material.Metal)
		WorldShapes.Part(sled, "Leg", Vector3.new(0.16, 0.5, 0.16), cframe * CFrame.new(x, 0.4, -0.9), runner, Enum.Material.Metal)
	end
	WorldShapes.Part(sled, "Seat", Vector3.new(2.3, 0.2, 3.4), cframe * CFrame.new(0, 0.72, 0.15), red, Enum.Material.WoodPlanks)
	return sled
end

-- A lantern on a short post. The bulb (Neon) carries DressingBulb: WorldAmbience.client dims it by day.
function WorldShapes.Lantern(parent, cframe: CFrame, height: number, bulb: Color3): Model
	local lantern = model(parent, "Lantern")
	local iron = Color3.fromRGB(46, 44, 52)
	WorldShapes.Post(lantern, "Post", height, 0.35, cframe, WorldDressingConfig.DarkWood, Enum.Material.Wood)
	WorldShapes.Part(lantern, "Cap", Vector3.new(0.9, 0.25, 0.9), cframe * CFrame.new(0, height + 0.85, 0), iron, Enum.Material.Metal)
	WorldShapes.Part(lantern, "Base", Vector3.new(0.8, 0.15, 0.8), cframe * CFrame.new(0, height + 0.05, 0), iron, Enum.Material.Metal)
	local light = WorldShapes.Part(lantern, "Bulb", Vector3.new(0.55, 0.65, 0.55), cframe * CFrame.new(0, height + 0.45, 0), bulb, Enum.Material.Neon)
	light.CastShadow = false
	light:SetAttribute("DressingBulb", true)
	light:SetAttribute("BulbColor", bulb)
	-- (a flat slab, not a sphere: a sphere is about 430 triangles, a block about 12, and lanterns stand on every built pad)
	WorldShapes.Part(lantern, "SnowCap", Vector3.new(0.95, 0.16, 0.95), cframe * CFrame.new(0, height + 1.03, 0), WorldShapes.Snow, Enum.Material.Snow)
	return lantern
end

-- A pickaxe: its head's middle at cframe, the handle along cframe's -Y (down) for 3 * scale studs.
function WorldShapes.Pickaxe(parent, cframe: CFrame, scale: number): Model
	local pick = model(parent, "Pickaxe")
	WorldShapes.Part(pick, "Handle", Vector3.new(0.25, 3, 0.25) * scale, cframe * CFrame.new(0, -1.5 * scale, 0), WorldDressingConfig.Wood, Enum.Material.Wood)
	local steel = Color3.fromRGB(150, 160, 176)
	WorldShapes.Part(pick, "Head", Vector3.new(0.3, 0.35, 1.4) * scale, cframe * CFrame.new(0, 0, -0.5 * scale) * CFrame.Angles(math.rad(-12), 0, 0), steel, Enum.Material.Metal)
	WorldShapes.Part(pick, "Head2", Vector3.new(0.3, 0.35, 1.4) * scale, cframe * CFrame.new(0, 0, 0.5 * scale) * CFrame.Angles(math.rad(12), 0, 0), steel, Enum.Material.Metal)
	return pick
end

-- A snow dome with its tunnel toward cframe's LookVector and a warm glow in the doorway.
function WorldShapes.Igloo(parent, cframe: CFrame, radius: number): Model
	local igloo = model(parent, "Igloo")
	local snow = Color3.fromRGB(232, 242, 252)
	WorldShapes.Ball(igloo, "Dome", radius * 2, cframe * CFrame.new(0, -radius * 0.08, 0), snow, Enum.Material.Snow, true)
	-- the blocks' seams: two rings a little out from the dome
	for i, up in { 0.35, 0.68 } do
		local ringRadius = radius * math.sqrt(1 - up * up) + 0.05
		WorldShapes.Cylinder(igloo, "Seam" .. i, 0.18, ringRadius * 2, cframe * CFrame.new(0, radius * up - radius * 0.08, 0) * CFrame.Angles(0, 0, math.rad(90)), WorldShapes.SnowShade, Enum.Material.Snow)
	end
	local tunnel = radius * 0.5
	WorldShapes.Cylinder(igloo, "Tunnel", radius * 0.7, tunnel * 2, cframe * CFrame.new(0, 0, -radius * 0.95) * CFrame.Angles(0, math.rad(90), 0), snow, Enum.Material.Snow, true)
	local door = WorldShapes.Part(igloo, "Door", Vector3.new(tunnel * 1.1, tunnel * 0.95, 0.2), cframe * CFrame.new(0, tunnel * 0.47, -radius * 1.31), Color3.fromRGB(255, 170, 90), Enum.Material.Neon)
	door.CastShadow = false
	door:SetAttribute("DressingBulb", true)
	door:SetAttribute("BulbColor", door.Color)
	return igloo
end

function WorldShapes.Snowman(parent, cframe: CFrame, height: number): Model
	local snowman = model(parent, "Snowman")
	local s = height / 6
	WorldShapes.Ball(snowman, "Bottom", 2.6 * s, cframe * CFrame.new(0, 1.2 * s, 0), WorldShapes.Snow, Enum.Material.Snow, true)
	WorldShapes.Ball(snowman, "Middle", 2 * s, cframe * CFrame.new(0, 3 * s, 0), WorldShapes.Snow, Enum.Material.Snow)
	WorldShapes.Ball(snowman, "Head", 1.45 * s, cframe * CFrame.new(0, 4.5 * s, 0), WorldShapes.Snow, Enum.Material.Snow)
	-- (the coal: little cubes turned on a corner; a Ball is about 400 triangles, a cube 12)
	local coal = Color3.fromRGB(34, 34, 40)
	local lump = CFrame.Angles(math.rad(45), math.rad(45), 0)
	for _, x in { -0.25, 0.25 } do
		WorldShapes.Part(snowman, "Eye", Vector3.one * 0.17 * s, cframe * CFrame.new(x * s, 4.7 * s, -0.66 * s) * lump, coal, Enum.Material.SmoothPlastic)
	end
	for i = 0, 2 do
		WorldShapes.Part(snowman, "Button", Vector3.one * 0.17 * s, cframe * CFrame.new(0, (2.6 + i * 0.45) * s, -0.97 * s) * lump, coal, Enum.Material.SmoothPlastic)
	end
	-- (a wedge's tall face is its back, +Z, against the head; its point toward the front)
	WorldShapes.Wedge(snowman, "Nose", Vector3.new(0.2, 0.2, 0.8) * s, cframe * CFrame.new(0, 4.5 * s, -1.05 * s), Color3.fromRGB(255, 140, 40), Enum.Material.SmoothPlastic)
	local scarf = Color3.fromRGB(70, 140, 220)
	WorldShapes.Cylinder(snowman, "Scarf", 0.35 * s, 1.55 * s, cframe * CFrame.new(0, 3.85 * s, 0) * CFrame.Angles(0, 0, math.rad(90)), scarf, Enum.Material.Fabric)
	WorldShapes.Part(snowman, "ScarfEnd", Vector3.new(0.4, 1.1, 0.15) * s, cframe * CFrame.new(0.35 * s, 3.35 * s, -0.78 * s) * CFrame.Angles(0, 0, math.rad(10)), scarf, Enum.Material.Fabric)
	for _, side in { -1, 1 } do -- stick arms
		WorldShapes.Part(snowman, "Arm", Vector3.new(1.8, 0.14, 0.14) * s, cframe * CFrame.new(side * 1.6 * s, 3.4 * s, 0) * CFrame.Angles(0, 0, math.rad(side * 25)), WorldDressingConfig.DarkWood, Enum.Material.Wood)
	end
	return snowman
end

-- A snowy pine from the world's scenery (Workspace.Scenery.Pines: PineTall, PineShort), scaled to `height`.
function WorldShapes.Pine(parent, cframe: CFrame, height: number, tall: boolean): Model?
	local scenery = Workspace:FindFirstChild("Scenery")
	local pines = scenery and scenery:FindFirstChild("Pines")
	local source = pines and pines:FindFirstChild(if tall then "PineTall" else "PineShort")
	if not (source and source:IsA("Model")) then
		return nil
	end
	local copy = source:Clone()
	local _, size = copy:GetBoundingBox()
	copy:ScaleTo(copy:GetScale() * height / math.max(size.Y, 1))
	copy:PivotTo(cframe * CFrame.new(0, -0.4, 0))
	copy.Parent = parent
	return copy
end

-- The terrain's height under (x, z): a ray down from high up (MapConfig.Ground where there's none).
local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
function WorldShapes.GroundAt(x: number, z: number): number
	terrainParams.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -800, 0), terrainParams)
	return if hit then hit.Position.Y else MapConfig.Ground
end

-- Smoke from a chimney or steam from a pot, rising from `part`'s top.
function WorldShapes.Emitter(part: BasePart, kind: string): ParticleEmitter
	local settings = WorldDressingConfig.Ambient[kind]
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = kind
	emitter.Texture = EffectsConfig.Textures.SmokePuff or EffectsConfig.Placeholder
	emitter.Color = ColorSequence.new(settings.Color)
	emitter.LightEmission = 0
	emitter.Rate = settings.Rate
	emitter.Lifetime = NumberRange.new(settings.Life[1], settings.Life[2])
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, settings.Size[1]), NumberSequenceKeypoint.new(1, settings.Size[2]) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.3, 0.62), NumberSequenceKeypoint.new(1, 1) })
	emitter.Speed = NumberRange.new(settings.Rise * 0.7, settings.Rise * 1.3)
	emitter.SpreadAngle = Vector2.new(12, 12)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Acceleration = Vector3.new(1.2, 0.3, 0.4) -- (a little wind)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-20, 20)
	emitter.Parent = part
	return emitter
end

return WorldShapes
