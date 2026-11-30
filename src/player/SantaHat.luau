--[[
SantaHat: the small Santa hat every pet wears while the Christmas event is on (docs/GAME_DESIGN.md, "Christmas
event"), unless the player turned "Santa hats" off in Settings (Settings.SantaHats; it is what YOU see, on every pet).
A few stud boxes in the pets' own voxel style (a thick white fur rim, a red cone in steps flopping back to one side, a
big white pompom at the tip: the white rim and pompom make it read as a Santa hat at a glance, on a phone too), welded to the pet's head bone (B_head) so it moves with the head. Sized to the head: the biggest box on the
head bone (a part-built pet's skull), or the creature's entry in HAT_FIT (the big mesh pets, whose head mesh carries
ears and horns, and any pet the auto-fit misses). The frozen silhouette in the ice never wears one (IceBlocks builds
it on its own). Client only.

  SantaHat.Wanted() -> boolean                      the event is on and the player's setting allows hats
  SantaHat.Wear(model, creatureId) -> (Model?, { BasePart })   puts one on (nil when the pet has no head bone)
  SantaHat.Remove(model)
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventRules = require(ReplicatedStorage.EventRules)
local ClientState = nil -- (required on first use: tools/studio/hat_check.luau uses this module in Edit mode)

local SantaHat = {}

local RED = Color3.fromRGB(220, 34, 46)
local RED_DARK = Color3.fromRGB(178, 20, 34)
local WHITE = Color3.fromRGB(255, 255, 255)
local STUD_FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }

-- Per creature, in the head bone's space at the pet's own size: Top (where the brim sits, studs from the bone), Width
-- (the brim's width, studs), Tilt (degrees, to the side) and Lean (degrees, back). Measured from the pets themselves
-- (tools/studio/hat_check.luau). Anything not listed fits itself to the head's biggest box; an entry with Forward
-- (in hat widths, towards the face), WidthScale and SkullTop (sit on the skull itself, not on the highest box over
-- it) moves and sizes that fit instead (the Jingle Reindeer: between and
-- in front of its antlers, so the hat isn't lost in them).
local HAT_FIT = {
	-- the big mesh pets: the head mesh's box includes the ears, horns and crest
	FrostDragonHatchling = { Top = Vector3.new(0, 1.45, 0.35), Width = 1.7, Tilt = 10, Lean = 8 },
	SnowPhoenix = { Top = Vector3.new(0, 1.4, 0.15), Width = 1.5, Tilt = -10, Lean = 6 },
	AuroraFox = { Top = Vector3.new(0, 1.95, 0.3), Width = 2.2, Tilt = 10, Lean = 6 },
	SpiritWhale = { Top = Vector3.new(0, 1.6, 0), Width = 2.0, Tilt = -8, Lean = 4 },
	-- part-built, fitted from the skull
	JingleReindeer = { Forward = 0.5, WidthScale = 0.95, Tilt = 6, Lean = -6, SkullTop = true },
}

function SantaHat.Wanted(): boolean
	if not EventRules.Live("Christmas") then
		return false
	end
	ClientState = ClientState or require(script.Parent:WaitForChild("ClientState"))
	local data = ClientState.Data()
	return not (data and data.Settings and data.Settings.SantaHats == false)
end

-- The head bone's parts, each with its frame in the bone's space (from its weld, whatever the pose).
local function headParts(model: Model, bone: BasePart)
	local list = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part ~= bone then
			local weld = part:FindFirstChildOfClass("Weld")
			if weld and (weld.Part0 == bone or weld.Part1 == bone) then
				local rel = weld.C0 * weld.C1:Inverse()
				if weld.Part1 == bone then
					rel = rel:Inverse()
				end
				table.insert(list, { part = part, rel = rel })
			end
		end
	end
	return list
end

-- Where the brim sits and how wide it is, in the bone's space.
local function fit(model: Model, bone: BasePart, creatureId: string)
	local fixed = HAT_FIT[creatureId]
	if fixed and fixed.Top then
		-- (a mesh pet's template is at its own size; a model scaled since keeps the ratio in GetScale)
		local k = model:GetScale()
		return fixed.Top * k, fixed.Width * k, fixed.Tilt, fixed.Lean
	end
	local best, bestVolume = nil, 0
	for _, entry in headParts(model, bone) do
		local size = entry.part.Size
		local volume = size.X * size.Y * size.Z
		if volume > bestVolume and entry.part.Transparency < 1 then
			best, bestVolume = entry, volume
		end
	end
	if not best then
		return nil
	end
	-- (a box's own axes needn't be the bone's: its extent along the bone's axes, from its rotation)
	local function extentOf(entry)
		local half = entry.part.Size / 2
		local r = entry.rel
		return Vector3.new(
			math.abs(r.XVector.X) * half.X + math.abs(r.YVector.X) * half.Y + math.abs(r.ZVector.X) * half.Z,
			math.abs(r.XVector.Y) * half.X + math.abs(r.YVector.Y) * half.Y + math.abs(r.ZVector.Y) * half.Z,
			math.abs(r.XVector.Z) * half.X + math.abs(r.YVector.Z) * half.Y + math.abs(r.ZVector.Z) * half.Z)
	end
	local extent = extentOf(best)
	local centre = best.rel.Position
	local width = math.min(extent.X, extent.Z) * 2 * 0.8
	-- the rim sits on the highest box over the skull's middle (a crown, a tuft, the brows), not inside it: the skull's
	-- own top hid it on most pets. (Boxes out at the sides, like ears and horns on the head bone, don't count.)
	local topY = centre.Y + extent.Y
	for _, entry in if fixed and fixed.SkullTop then {} else headParts(model, bone) do
		local at = entry.rel.Position
		if entry.part.Transparency < 1 and math.abs(at.X - centre.X) < extent.X * 0.55 and math.abs(at.Z - centre.Z) < extent.Z * 0.55 then
			topY = math.max(topY, at.Y + extentOf(entry).Y)
		end
	end
	local top = Vector3.new(centre.X, topY - width * 0.1, centre.Z)
	if fixed then
		-- (the face is towards -Z in the bone's space)
		top -= Vector3.new(0, 0, (fixed.Forward or 0) * width)
		width *= fixed.WidthScale or 1
		return top, width, fixed.Tilt or 12, fixed.Lean or 6
	end
	return top, width, 12, 6
end

local function box(hat: Model, name: string, size: Vector3, color: Color3): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Plastic
	for _, face in STUD_FACES do
		part[face] = Enum.SurfaceType.Studs
	end
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Massless = true
	part.CastShadow = false
	part.Parent = hat
	return part
end

function SantaHat.Wear(model: Model, creatureId: string): (Model?, { BasePart })
	SantaHat.Remove(model)
	local bone = model:FindFirstChild("B_head", true)
	if not (bone and bone:IsA("BasePart")) then
		return nil, {}
	end
	local top, width, tilt, lean = fit(model, bone, creatureId)
	if not top then
		return nil, {}
	end
	local w = width
	local hat = Instance.new("Model")
	hat.Name = "SantaHat"
	-- the hat in its own space: the brim's bottom centre at the origin, +Y up, the floppy tip falling back (+Z) and to
	-- one side (+X)
	-- (the rim is two crossed boxes, so it reads round and fat from every side; the pompom is a fat cross of three
	-- boxes, round from every side too)
	local pompom = Vector3.new(w * 0.5, w * 1.0, w * 0.42)
	local pieces = {
		{ "Rim", Vector3.new(w * 1.5, w * 0.38, w * 1.24), Vector3.new(0, w * 0.17, 0), WHITE },
		{ "RimCross", Vector3.new(w * 1.24, w * 0.38, w * 1.5), Vector3.new(0, w * 0.17, 0), WHITE },
		{ "Cone1", Vector3.new(w * 0.84, w * 0.26, w * 0.82), Vector3.new(0, w * 0.49, w * 0.03), RED },
		{ "Cone2", Vector3.new(w * 0.64, w * 0.24, w * 0.62), Vector3.new(w * 0.08, w * 0.71, w * 0.1), RED },
		{ "Cone3", Vector3.new(w * 0.46, w * 0.22, w * 0.42), Vector3.new(w * 0.2, w * 0.9, w * 0.2), RED_DARK },
		{ "Tip", Vector3.new(w * 0.34, w * 0.2, w * 0.3), Vector3.new(w * 0.34, w * 1.02, w * 0.3), RED },
		{ "Pompom", Vector3.new(w * 0.46, w * 0.34, w * 0.34), pompom, WHITE },
		{ "PompomTall", Vector3.new(w * 0.34, w * 0.46, w * 0.34), pompom, WHITE },
		{ "PompomDeep", Vector3.new(w * 0.34, w * 0.34, w * 0.46), pompom, WHITE },
	}
	local place = CFrame.new(top) * CFrame.Angles(math.rad(-lean), 0, math.rad(-tilt))
	local parts = {}
	for _, piece in pieces do
		local part = box(hat, piece[1], piece[2], piece[4])
		local local_ = place * CFrame.new(piece[3])
		part.CFrame = bone.CFrame * local_
		local weld = Instance.new("Weld")
		weld.Part0 = bone
		weld.Part1 = part
		weld.C0 = local_
		weld.Parent = part
		table.insert(parts, part)
	end
	hat.Parent = model
	return hat, parts
end

function SantaHat.Remove(model: Model)
	local old = model:FindFirstChild("SantaHat")
	if old then
		old:Destroy()
	end
end

return SantaHat
