--[[
SantaHatShape: the Christmas Santa hat's boxes (docs/GAME_DESIGN.md, "Christmas event"), shared by the pets' hats
(SantaHat, client) and the players' hats (PlayerHats, server), so both wear the same hat: a thick white fur rim (two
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
