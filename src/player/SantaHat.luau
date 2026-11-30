--[[
SantaHat: the small Santa hat every pet wears while the Christmas event is on (docs/GAME_DESIGN.md, "Christmas
event"), unless the player turned "Santa hats" off in Settings (Settings.SantaHats; it is what YOU see, on every pet).
A few stud boxes in the pets' own voxel style (a white fur brim, a red cone in steps flopping back to one side, a white
pompom), welded to the pet's head bone (B_head) so it moves with the head. Sized to the head: the biggest box on the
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

local RED = Color3.fromRGB(214, 38, 50)
local RED_DARK = Color3.fromRGB(176, 24, 38)
local WHITE = Color3.fromRGB(250, 250, 252)
local STUD_FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }

-- Per creature, in the head bone's space at the pet's own size: Top (where the brim sits, studs from the bone), Width
-- (the brim's width, studs), Tilt (degrees, to the side) and Lean (degrees, back). Measured from the pets themselves
-- (tools/studio/hat_check.luau). Anything not listed fits itself to the head's biggest box.
local HAT_FIT = {
	-- the big mesh pets: the head mesh's box includes the ears, horns and crest
	FrostDragonHatchling = { Top = Vector3.new(0, 1.3, 0.35), Width = 2.1, Tilt = 10, Lean = 8 },
	SnowPhoenix = { Top = Vector3.new(0, 1.15, 0.15), Width = 1.9, Tilt = -10, Lean = 6 },
	AuroraFox = { Top = Vector3.new(0, 1.95, 0.3), Width = 3.1, Tilt = 10, Lean = 6 },
	SpiritWhale = { Top = Vector3.new(0, 1.55, 0), Width = 2.4, Tilt = -8, Lean = 4 },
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
	if fixed then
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
	local half = best.part.Size / 2
	local r = best.rel
	local extent = Vector3.new(
		math.abs(r.XVector.X) * half.X + math.abs(r.YVector.X) * half.Y + math.abs(r.ZVector.X) * half.Z,
		math.abs(r.XVector.Y) * half.X + math.abs(r.YVector.Y) * half.Y + math.abs(r.ZVector.Y) * half.Z,
		math.abs(r.XVector.Z) * half.X + math.abs(r.YVector.Z) * half.Y + math.abs(r.ZVector.Z) * half.Z)
	local top = r.Position + Vector3.new(0, extent.Y, 0)
	local width = math.min(extent.X, extent.Z) * 2 * 0.8
	return top - Vector3.new(0, width * 0.06, 0), width, 12, 6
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
	local pieces = {
		{ "Brim", Vector3.new(w * 1.04, w * 0.24, w * 1.0), Vector3.new(0, w * 0.12, 0), WHITE },
		{ "Cone1", Vector3.new(w * 0.86, w * 0.26, w * 0.84), Vector3.new(0, w * 0.37, w * 0.02), RED },
		{ "Cone2", Vector3.new(w * 0.66, w * 0.24, w * 0.64), Vector3.new(w * 0.04, w * 0.62, w * 0.07), RED },
		{ "Cone3", Vector3.new(w * 0.46, w * 0.22, w * 0.44), Vector3.new(w * 0.1, w * 0.84, w * 0.15), RED_DARK },
		{ "Tip", Vector3.new(w * 0.3, w * 0.2, w * 0.32), Vector3.new(w * 0.22, w * 0.98, w * 0.3), RED },
		{ "Pompom", Vector3.new(w * 0.3, w * 0.3, w * 0.3), Vector3.new(w * 0.36, w * 0.96, w * 0.48), WHITE },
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
