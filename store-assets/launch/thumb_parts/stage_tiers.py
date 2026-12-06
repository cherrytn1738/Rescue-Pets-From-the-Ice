"""stage_tiers.py - thumbnail 2's pictures ("the tier progression", thumb_tiers.png): three pets, each captured natively at
1920x1080 in Edit mode (edit_stage.py: Device Simulator hd_1080 at Actual Resolution, the Day look, Studio in front),
standing on a floor and a stepped wall of their layer's real ice blocks.

    python store-assets/launch/thumb_parts/stage_tiers.py [bunny|bear|titan ...]   # -> tier_<name>_*.png, tiers.json
    python store-assets/launch/thumb_parts/edit_stage.py clean                      # (or stage_titan_player.py clean)

The pets are built by the game's own code, as a rescue gives them (a debug give needs a save, which this Edit-mode
staging doesn't have): PetLooks.Build in PetVariants.BuildLook(variant) + PetVariants.Apply (the variant's real look:
the Frosted sheen, Ice and sparkles; Celestial's deep blue, drifting stars and halo), at their real sizes
(CreatureConfig.PetSize: Common 3 studs, Rare 4.05, Mythic 15). Every panel uses the same camera and the same blocks, so
the sizes compare truly. The blocks are the ice kit's own block body (IceTemplates.Kit IceShell) on the layer's atlas
(IceLooks.LayerLooks: Fresh Snow for the bunny's layer, Frozen Core for the bear's and the Titan's).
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

PANELS = {
    # name: creature, variant, title, layer (its block look), turn (degrees toward the camera's side)
    "bunny": dict(creature="SnowBunny", variant="Normal", title="Sleepy", layer=1, yaw=24),
    "bear": dict(creature="PolarBearCub", variant="Frosted", title="Fluffy", layer=6, yaw=-22),
    "titan": dict(creature="SpiritWhale", variant="Celestial", title="Royal", layer=6, yaw=18),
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
		for iz = -2, 1 do
			block(ix * B, -B / 2, iz * B)
		end
		-- the wall: columns stepping up away from the middle, a second, taller row behind
		local h = 2 + math.abs(ix) % 3
		for iy = 0, h - 1 do block(ix * B, B / 2 + iy * B, 2 * B) end
		for iy = 0, h + 1 do block(ix * B + B / 2, B / 2 + iy * B, 3 * B) end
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
local handle = PetVariants.Apply(pet, P.creature, P.variant, size)
local list = {}
for _, p in pet:GetDescendants() do if p:IsA("MeshPart") then table.insert(list, p) end end
for _, p in root:GetDescendants() do if p:IsA("MeshPart") and p.Parent == root then table.insert(list, p) break end end
game:GetService("ContentProvider"):PreloadAsync(list)
-- its particles: a burst, then frozen where they are (TimeScale 0), so every shot of the panel has the same ones
for _, e in handle and handle.emitters or {} do
	e.Enabled = true
	e:Emit(P.emit)
	e.Enabled = false
end
if handle and handle.light then handle.light.Enabled = true end
task.wait(P.settle)
for _, e in handle and handle.emitters or {} do e.TimeScale = 0 end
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
	floor = { cam:WorldToViewportPoint((O * CFrame.new(0, 0, 0)).Position).Y } })
'''


def run(e, panel, **kw):
    params = dict(PANELS[panel], origin=ORIGIN, block=BLOCK, turn=TURN, emit=kw.pop("emit", 30), settle=kw.pop("settle", 0.7),
                  wallZ=kw.pop("wallZ", 4.6 if panel != "titan" else 6.2), **kw)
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
        data = run(e, name, rebuild=True, buildPet=True)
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
