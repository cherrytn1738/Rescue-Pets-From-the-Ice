"""stage_tiers.py - thumbnail 2's pictures ("the tier progression", thumb_tiers.png): three pets, each captured natively at
1920x1080 in Edit mode (edit_stage.py: Device Simulator hd_1080 at Actual Resolution, the Day look, Studio in front),
standing on a floor and a stepped wall of their layer's real ice blocks.

    python store-assets/launch/thumb_parts/stage_tiers.py [bunny|bear|fox ...]     # -> tier_<name>_*.png, tiers.json
    python store-assets/launch/thumb_parts/edit_stage.py clean                      # (or stage_titan_player.py clean)

The pets are built by the game's own code, as a rescue gives them (a debug give needs a save, which this Edit-mode
staging doesn't have): PetLooks.Build in PetVariants.BuildLook(variant) + PetVariants.Apply (the variant's real look:
the Frosted sheen, Ice and sparkles; Celestial's deep blue, drifting stars and halo), scaled for the picture: each until
its height on screen is its panel's share (PANELS target: 40%, 65%, 90%), measured from its visible parts' corners, its
feet on the floor; the camera tilts down a little if a big pet's front paws reach below the frame. The blocks are the ice
kit's own block body (IceTemplates.Kit IceShell) on the layer's atlas (IceLooks.LayerLooks: Fresh Snow for the bunny's
layer, Frozen Core for the bear's and the Kitsune's; the Kitsune's wall stands a block further back, so the matte walls
fit in front of it, behind its tails). Two PetVariants slips are put right on the staged copy only: the particles start
from the pet's middle (Apply sets VariantFX's WorldPosition before parenting it) and the halo sits over the head (Apply
puts it at the pivot, a pet's feet, plus half its height).
Each panel is shot four more times against a black Neon and a white plastic wall just behind the pet, with and without
it (its shadows off, its particles frozen: TimeScale 0), so compose_tiers.py can grade the background and not the pet.
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from edit_stage import Edit  # noqa: E402

ORIGIN = (0.0, 420.0, 0.0)  # (high over the plaza: nothing of the world in the picture but the sky)
CAMERA = {"eye": (0.0, 10.4, -26.5), "target": (0.0, 8.8, 0.0), "fov": 40}
TURN = 128  # degrees: the set turned so the sun comes from behind the camera, a little from its side (Day: sun from -X, +Z)
BLOCK = 5.2
FEET_Y = 1050  # px: the lowest a pet may reach on screen
WALL_Z = {"bunny": 4.6, "bear": 4.6, "fox": 10.0}  # studs behind the pet: the matte walls, clear of its back

PANELS = {
    # name: creature, variant, title, layer (its block look), turn (degrees toward the camera's side), target (its
    # height on screen as a share of the panel's: the size progression, not the real sizes)
    "bunny": dict(creature="SnowBunny", variant="Normal", title="Sleepy", layer=1, yaw=24, target=0.40),
    "bear": dict(creature="PolarBearCub", variant="Frosted", title="Fluffy", layer=6, yaw=-22, target=0.65),
    "fox": dict(creature="AuroraFox", variant="Celestial", title="Royal", layer=6, yaw=18, target=0.94, wallBack=1),
}

LUAU = r'''
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local PetLooks = require(RS.Pets.PetLooks)
local PetVariants = require(game.StarterPlayer.StarterPlayerScripts.PetVariants)
local CreatureConfig = require(RS.CreatureConfig)
local IceLooks = require(RS.IceLooks)
local P = HttpService:JSONDecode([==[%PARAMS%]==])
local function v3(t) return Vector3.new(t[1], t[2], t[3]) end
local stage = workspace.ThumbStage
local O = CFrame.new(v3(P.origin)) * CFrame.Angles(0, math.rad(P.turn), 0)
local root = stage:FindFirstChild("Tiers")
if P.rebuild or not root then
	for _, c in stage:GetChildren() do c:Destroy() end
	root = Instance.new("Model")
	root.Name = "Tiers"
	root.Parent = stage
	-- the blocks: a floor three deep and a stepped wall behind, all the kit's own block body on the layer's atlas
	local kit = game.ServerStorage.IceTemplates.Kit
	local shell = kit.IceShell
	local atlas = IceLooks.Textures[IceLooks.LayerLooks[P.layer].Atlas]
	local B = P.block
	local rng = Random.new(7)
	local function block(x, y, z)
		local part = shell:Clone()
		part.Size = Vector3.new(B, B, B) * 0.985
		part.CFrame = O * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rng:NextInteger(0, 3) * 90), 0)
		part.TextureID = atlas
		part.Transparency = 0
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Parent = root
	end
	for ix = -4, 4 do
		for iz = -2, 1 + (P.wallBack or 0) do
			block(ix * B, -B / 2, iz * B)
		end
		-- the wall: columns stepping up away from the middle, a second, taller row behind
		local h = 2 + math.abs(ix) % 3
		local back = P.wallBack or 0 -- (rows pushed back: a deep pet's matte wall must stand clear in front of the wall)
		for iy = 0, h - 1 do block(ix * B, B / 2 + iy * B, (2 + back) * B) end
		for iy = 0, h + 1 do block(ix * B + B / 2, B / 2 + iy * B, (3 + back) * B) end
	end
end
local oldWall = stage:FindFirstChild("MatteWall") if oldWall then oldWall:Destroy() end
local pet = root:FindFirstChild("Pet")
if P.buildPet or not pet then
if pet then pet:Destroy() end
-- the pet, as the game builds a rescued one, standing on the floor, turned a little toward the camera's side
local size = CreatureConfig.PetSize(P.creature)
local at = O * CFrame.Angles(0, math.rad(P.yaw), 0) -- (facing -Z: the camera)
pet = PetLooks.Build(P.creature, at, PetVariants.BuildLook(P.variant), {})
pet.Name = "Pet"
pet.Parent = root
-- scaled for the picture: its height on screen P.target of the panel's, its feet on the floor (measured from every
-- visible part's corners, three passes)
local cam0 = workspace.CurrentCamera
local scale0 = pet:GetScale()
local function screenSpan()
	local lo, hi = 1e9, -1e9
	for _, p in pet:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
				local v = cam0:WorldToViewportPoint((p.CFrame * CFrame.new(p.Size.X / 2 * sx, p.Size.Y / 2 * sy, p.Size.Z / 2 * sz)).Position)
				lo, hi = math.min(lo, v.Y), math.max(hi, v.Y)
			end end end
		end
	end
	return lo, hi
end
for _ = 1, 3 do
	local lo, hi = screenSpan()
	pet:ScaleTo(pet:GetScale() * (P.target * cam0.ViewportSize.Y / (hi - lo)))
	local bcf, bsz = pet:GetBoundingBox()
	pet:PivotTo(pet:GetPivot() + Vector3.new(0, O.Position.Y - (bcf.Position.Y - bsz.Y / 2), 0))
end
size *= pet:GetScale() / scale0
local spanLo, spanHi = screenSpan()
local handle = PetVariants.Apply(pet, P.creature, P.variant, size)
-- (staged copy only, two PetVariants slips put right: the particles from the pet's middle (Apply sets the attachment's
-- WorldPosition before parenting it), the halo over the head (Apply puts it at the pivot plus half the height, and a
-- pet's pivot is at its feet))
local bcf, bsz = pet:GetBoundingBox()
for _, d in pet:GetDescendants() do
	if d.Name == "VariantHalo" or d.Name == "VariantFrost" then
		for _, w in d:GetChildren() do if w:IsA("WeldConstraint") then w:Destroy() end end
		d.Anchored = true
	end
end
local fx = pet:FindFirstChild("VariantFX", true)
if fx then fx.WorldPosition = bcf.Position end
local headPart = pet:FindFirstChild("head__Gold", true) or pet:FindFirstChild("B_head", true)
local halo = {}
for _, d in pet:GetDescendants() do if d.Name == "VariantHalo" then table.insert(halo, d) end end
if headPart and #halo > 0 then
	local hcf, hsz = headPart.CFrame, headPart.Size
	local topY = -1e9
	for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
		topY = math.max(topY, (hcf * CFrame.new(hsz.X / 2 * sx, hsz.Y / 2 * sy, hsz.Z / 2 * sz)).Position.Y)
	end end end
	local centre = Vector3.zero
	for _, h in halo do centre += h.Position end
	centre /= #halo
	local target = Vector3.new(hcf.Position.X, topY + size * 0.06, hcf.Position.Z)
	for _, h in halo do h.CFrame = h.CFrame + (target - centre) end
end
local list = {}
for _, p in pet:GetDescendants() do if p:IsA("MeshPart") then table.insert(list, p) end end
for _, p in root:GetDescendants() do if p:IsA("MeshPart") and p.Parent == root then table.insert(list, p) break end end
game:GetService("ContentProvider"):PreloadAsync(list)
-- its particles: a burst, then frozen where they are (TimeScale 0), so every shot of the panel has the same ones
for _, e in handle and handle.emitters or {} do
	e.Enabled = true
	e:Emit(P.emit)
end
if handle and handle.light then handle.light.Enabled = true end
task.wait(P.settle)
for _, e in handle and handle.emitters or {} do e.TimeScale = 0 end
pet:SetAttribute("SpanLo", spanLo)
pet:SetAttribute("SpanHi", spanHi)
end
if P.wall then
	local wall = Instance.new("Part")
	wall.Name = "MatteWall"
	wall.Material = if P.wall == "white" then Enum.Material.SmoothPlastic else Enum.Material.Neon
	wall.Color = if P.wall == "white" then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
	wall.Anchored, wall.CanCollide, wall.CanQuery, wall.CanTouch, wall.CastShadow = true, false, false, false, false
	wall.Size = Vector3.new(60, 60, 0.2)
	wall.CFrame = O * CFrame.new(0, 10, P.wallZ)
	wall.Parent = stage
end
if P.noShadows then for _, d in pet:GetDescendants() do if d:IsA("BasePart") then d.CastShadow = false end end end
if P.hidePet then
	-- (the last shots of a panel: its frozen particles go with it)
	for _, d in pet:GetDescendants() do
		if d:IsA("BasePart") then d.Transparency = 1 end
		if d:IsA("ParticleEmitter") then d:Clear() d:Destroy() elseif d:IsA("Light") then d.Enabled = false end
	end
end
task.wait(0.6)
local cam = workspace.CurrentCamera
local cf, box = pet:GetBoundingBox()
local lo, hi = Vector2.new(1e9, 1e9), Vector2.new(-1e9, -1e9)
for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
	local v = cam:WorldToViewportPoint((cf * CFrame.new(box.X / 2 * sx, box.Y / 2 * sy, box.Z / 2 * sz)).Position)
	lo = Vector2.new(math.min(lo.X, v.X), math.min(lo.Y, v.Y)) hi = Vector2.new(math.max(hi.X, v.X), math.max(hi.Y, v.Y))
end end end
local head = pet:FindFirstChild("head__Gold", true) or pet:FindFirstChild("B_head", true)
local hp = head and cam:WorldToViewportPoint(head.Position)
return HttpService:JSONEncode({ box = { lo.X, lo.Y, hi.X, hi.Y }, size = size, head = hp and { hp.X, hp.Y } or nil,
	span = pet:GetAttribute("SpanLo") and { pet:GetAttribute("SpanLo"), pet:GetAttribute("SpanHi") } or nil, scale = pet:GetScale(),
	floor = { cam:WorldToViewportPoint((O * CFrame.new(0, 0, 0)).Position).Y } })
'''


def run(e, panel, **kw):
    params = dict(PANELS[panel], origin=ORIGIN, block=BLOCK, turn=TURN, emit=kw.pop("emit", 30), settle=kw.pop("settle", 0.7),
                  wallZ=kw.pop("wallZ", WALL_Z[panel]), **kw)
    raw = e.luau(LUAU.replace("%PARAMS%", json.dumps(params)))
    try:
        return json.loads(raw.replace('\\"', '"'))
    except ValueError:
        raise SystemExit(f"{panel}: {raw}")


def main():
    names = sys.argv[1:] or list(PANELS)
    e = Edit()
    print(e.prep("Day"), flush=True)
    import math
    t = math.radians(TURN)
    def world(v):  # (the set's frame: CFrame.Angles(0, TURN, 0) at ORIGIN)
        return [ORIGIN[0] + v[0] * math.cos(t) + v[2] * math.sin(t), ORIGIN[1] + v[1], ORIGIN[2] - v[0] * math.sin(t) + v[2] * math.cos(t)]
    eye, target = world(CAMERA["eye"]), world(CAMERA["target"])
    print(e.camera(eye, target, CAMERA["fov"]), flush=True)
    path = os.path.join(HERE, "tiers.json")
    info = json.load(open(path)) if os.path.exists(path) else {}
    for name in names:
        layer = PANELS[name]["layer"]
        # (the camera tilted until the pet's feet sit just above the frame's bottom: a big pet's front paws reach
        # toward the camera, below the floor line)
        tilt = 0.0
        for _ in range(3):
            t = math.radians(TURN)
            eye, target = world(CAMERA["eye"]), world((CAMERA["target"][0], CAMERA["target"][1] + tilt, CAMERA["target"][2]))
            e.camera(eye, target, CAMERA["fov"])
            data = run(e, name, rebuild=True, buildPet=True, settle=3.0)
            low = data["span"][1]
            if low <= FEET_Y + 8:
                break
            tilt -= (low - FEET_Y) / 1080 * 2 * 26.5 * math.tan(math.radians(CAMERA["fov"] / 2)) * 1.15
        data["tilt"] = tilt
        e.capture("tier_" + name).save(os.path.join(HERE, f"tier_{name}_full.png"))
        print(name, data, flush=True)
        e.luau("for _, b in game.Lighting:GetChildren() do if b:IsA('BloomEffect') or b:IsA('SunRaysEffect') then b.Enabled = false end end return 'ok'")
        for shot, kw in [("fg_black", dict(wall="black", noShadows=True)), ("fg_white", dict(wall="white", noShadows=True)),
                         ("bg_black", dict(wall="black", hidePet=True)), ("bg_white", dict(wall="white", hidePet=True))]:
            run(e, name, **kw)
            e.capture(f"tier_{name}_{shot}").save(os.path.join(HERE, f"tier_{name}_{shot}.png"))
        e.luau("for _, b in game.Lighting:GetChildren() do if b:IsA('BloomEffect') or b:IsA('SunRaysEffect') then b.Enabled = true end end return 'ok'")
        info[name] = {**PANELS[name], **data}
        with open(path, "w") as f:
            json.dump(info, f, indent=1)
        print(name, "done", flush=True)


if __name__ == "__main__":
    main()
