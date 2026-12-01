--[[
SantaHatShape: the Christmas Santa hats (docs/GAME_DESIGN.md, "Christmas event"). The pets' hats (SantaHat, client)
are boxes in their voxel style; the players' hats (PlayerHats, server) are rounder (PlayerPieces, below). The pets' hat: a thick white fur rim (two
crossed boxes, round and fat from every side), a red cone in steps flopping back to one side, a big white pompom at
the tip (a fat cross of three boxes). The white rim and pompom make it read as a Santa hat at a glance, on a phone
too.

In the hat's own space: the brim's bottom centre at the origin, +Y up, the floppy tip falling back (+Z) and to one
side (+X). `w` scales it all: the rim is 1.5 w wide.

  SantaHatShape.Pieces(w) -> { { Name, Size, Offset, Color } }   (the rim first)
  SantaHatShape.Style(part)                                       the boxes' look: plastic with studs, no collisions
]]
local SantaHatShape = {}

SantaHatShape.Red = Color3.fromRGB(220, 34, 46)
SantaHatShape.RedDark = Color3.fromRGB(178, 20, 34)
SantaHatShape.White = Color3.fromRGB(255, 255, 255)

local STUD_FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }

function SantaHatShape.Pieces(w: number)
	local RED, RED_DARK, WHITE = SantaHatShape.Red, SantaHatShape.RedDark, SantaHatShape.White
	local pompom = Vector3.new(w * 0.5, w * 1.0, w * 0.42)
	return {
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
end

--[[
The players' hat (PlayerHats): rounder than the pets' boxes, so on an avatar's head it reads as a Santa hat and not a
bucket. `d` is the rim's width (just wider than the head). A puffy white rim (a flattened ball), a red body of
overlapping cylinders that tapers along a curve, rising and then flopping over to one side (+X) and a little back
(+Z), and a round white pompom at its tip. In the hat's own space, as Pieces: the brim's bottom centre at the origin.

  SantaHatShape.PlayerPieces(d) -> { { Name, Size, CFrame, Color, Shape } }   (the rim first; Shape "Ellipsoid",
                                                                                "Cylinder" or "Ball")
]]
local BODY_SEGMENTS = 12
function SantaHatShape.PlayerPieces(d: number)
	local RED, WHITE = SantaHatShape.Red, SantaHatShape.White
	local rimHeight = d * 0.38
	local pieces = {
		{ "Rim", Vector3.new(d, rimHeight, d), CFrame.new(0, rimHeight / 2, 0), WHITE, "Ellipsoid" },
	}
	-- the body's middle line: a curve from inside the rim, up, then over to the side and drooping (a quadratic Bezier)
	local p0 = Vector3.new(0, rimHeight * 0.5, 0)
	local p1 = Vector3.new(-d * 0.04, d * 1.02, d * 0.06)
	local p2 = Vector3.new(d * 0.62, d * 0.6, d * 0.16)
	local function at(t: number): Vector3
		return p0 * (1 - t) ^ 2 + p1 * 2 * (1 - t) * t + p2 * t ^ 2
	end
	local function radius(t: number): number
		return d * (0.42 * (1 - t) ^ 1.15 + 0.07 * t)
	end
	for index = 1, BODY_SEGMENTS do
		local t0, t1 = (index - 1) / BODY_SEGMENTS, index / BODY_SEGMENTS
		local a, b = at(t0), at(t1)
		local middle = (a + b) / 2
		local length = (b - a).Magnitude * 1.35 -- (overlapping, so the curve has no gaps)
		local thickness = radius((t0 + t1) / 2) * 2
		-- a Part cylinder's axis is its X: point X along the curve
		local frame = CFrame.lookAt(middle, middle + (b - a)) * CFrame.Angles(0, math.rad(90), 0)
		table.insert(pieces, {
			"Body" .. index,
			Vector3.new(length, thickness, thickness),
			frame,
			RED,
			"Cylinder",
		})
	end
	local tip, before = at(1), at(0.92)
	table.insert(pieces, {
		"Pompom",
		Vector3.new(d * 0.32, d * 0.32, d * 0.32),
		CFrame.new(tip + (tip - before).Unit * d * 0.08),
		WHITE,
		"Ball",
	})
	return pieces
end

-- The players' hat's look: smooth, round pieces (no studs), no collisions.
function SantaHatShape.StylePlayer(part: Part, shape: string)
	part.Material = Enum.Material.SmoothPlastic
	if shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	elseif shape == "Ball" then
		part.Shape = Enum.PartType.Ball
	elseif shape == "Ellipsoid" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Massless = true
	part.CastShadow = false
end

function SantaHatShape.Style(part: BasePart)
	part.Material = Enum.Material.Plastic
	for _, face in STUD_FACES do
		part[face] = Enum.SurfaceType.Studs
	end
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Massless = true
	part.CastShadow = false
end

return SantaHatShape
