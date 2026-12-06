-- PetVariants spec: where a variant's extras go on a pet (src/player/PetVariants.luau). A pet's pivot is at its feet,
-- so everything is placed from its bounding box: the particles start on the surface of a box round the pet (an
-- invisible part its size), the halo just above its top, centred over its head, the frost aura at its feet. Built on a
-- small stand-in pet far from the origin (never parented to the game). Run: python tools/run_specs.py PetVariants
return function(sources)
	local passed = 0
	local function check(condition, message)
		assert(condition, message)
		passed += 1
	end
	local function near(a, b, tolerance)
		return a ~= nil and b ~= nil and math.abs(a - b) <= (tolerance or 1e-3)
	end

	local modules = {}
	local function loadPure(name)
		local chunk = assert(loadstring(sources[name], name))
		setfenv(chunk, setmetatable({
			game = { GetService = function() return modules end },
			script = { Parent = modules },
			require = function(module) return module end,
		}, { __index = getfenv(1) }))
		modules[name] = chunk()
		return modules[name]
	end
	for _, name in { "LuckConfig", "VariantConfig", "VariantRules" } do
		loadPure(name)
	end
	modules.EffectsConfig = { Textures = {} }
	modules.Pets = { PetLooks = { Data = function() return { Eyes = {} } end } }
	local PetVariants = loadPure("PetVariants")

	-- a stand-in pet: its root (the pivot) at its feet, a body, a head off to one side, far from the origin
	local FEET = Vector3.new(512, 40, -300)
	local function standIn()
		local model = Instance.new("Model")
		local function part(name, size, position)
			local p = Instance.new("Part")
			p.Name, p.Size, p.Anchored = name, size, true
			p.CFrame = CFrame.new(position)
			p.Parent = model
			return p
		end
		local root = part("Root", Vector3.new(1, 0.2, 1), FEET + Vector3.new(0, 0.1, 0))
		root.Transparency = 1
		part("Body", Vector3.new(4, 4, 6), FEET + Vector3.new(0, 2, 0))
		part("B_head", Vector3.new(2, 2, 2), FEET + Vector3.new(0, 5, -2.5))
		model.PrimaryPart = root
		return model
	end
	local function named(model, name)
		local list = {}
		for _, d in model:GetDescendants() do
			if d.Name == name then
				table.insert(list, d)
			end
		end
		return list
	end
	local SIZE = 6

	for _, variantId in { "Frosted", "Celestial", "AbsoluteZero" } do
		local model = standIn()
		local box, extents = model:GetBoundingBox()
		local top, bottom = box.Position.Y + extents.Y / 2, box.Position.Y - extents.Y / 2
		local handle = PetVariants.Apply(model, "StandIn", variantId, SIZE)
		check(handle ~= nil and #handle.emitters > 0, `{variantId}: particles`)
		-- the particles: on the surface of a box round the pet, parented to the pet, off until the caller turns them on
		local fx = model:FindFirstChild("VariantFX", true)
		check(fx ~= nil and fx.Parent == model.PrimaryPart, `{variantId}: the effects point is on the pet's root`)
		check((fx.WorldPosition - box.Position).Magnitude < 1e-3, `{variantId}: ...at the pet's middle, not off the pet`)
		local surface = model:FindFirstChild("VariantFXBox")
		check(surface ~= nil and surface.Transparency == 1 and not surface.CanCollide and not surface.CanQuery, `{variantId}: an invisible box round the pet`)
		check((surface.Size - extents).Magnitude < 1e-3 and (surface.Position - box.Position).Magnitude < 1e-3, `{variantId}: ...the pet's size, where it is`)
		for _, e in handle.emitters do
			if e.Name ~= "VariantRays" then
				check(e.Parent == surface and e.Shape == Enum.ParticleEmitterShape.Box and e.ShapeStyle == Enum.ParticleEmitterShapeStyle.Surface,
					`{variantId}: {e.Name} start on the box's surface`)
			end
			check(e.Enabled == false, `{variantId}: {e.Name} off until the caller turns them on`)
		end
		-- the halo: just above the pet's top, centred over its head
		local halo = named(model, "VariantHalo")
		if variantId == "Celestial" then
			check(#halo == 12, "Celestial: a ring of 12 halo pieces")
			local centre = Vector3.zero
			for _, piece in halo do
				centre += piece.Position
			end
			centre /= #halo
			check(near(centre.Y, top + SIZE * 0.08), "...just above the pet's top (not inside it: the pivot is at its feet)")
			check(centre.Y > top, "...above everything else")
			local head = model.B_head.Position
			check(near(centre.X, head.X) and near(centre.Z, head.Z), "...centred over its head")
		else
			check(#halo == 0, `{variantId}: no halo`)
		end
		-- the frost aura: at the pet's feet, under its middle
		local frost = named(model, "VariantFrost")
		if variantId == "AbsoluteZero" then
			check(#frost == 1, "Absolute Zero: a frost aura")
			check(near(frost[1].Position.Y, bottom + 0.05), "...at the pet's feet (not half its height under the ground)")
			check(near(frost[1].Position.X, box.Position.X) and near(frost[1].Position.Z, box.Position.Z), "...under its middle")
		else
			check(#frost == 0, `{variantId}: no frost aura`)
		end
		model:Destroy()
	end
	check(PetVariants.Apply(standIn(), "StandIn", "Normal", SIZE) == nil, "Normal: nothing added")

	return passed
end
