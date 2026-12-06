"""pet_colour_sheets.py - review sheets of the pets' looks, staged in Edit mode with the game's own code (no Play, no
save): store-assets/visual-review/pet-colours/

    python tools/pet_colour_sheets.py kitsune   # KITSUNE_LOOKS.png: AuroraFox in the ice and on the plot, every variant
    python tools/pet_colour_sheets.py colours   # PET_COLOURS.png: every Common and Rare in its Normal look
    python tools/pet_colour_sheets.py clean     # (or store-assets/launch/thumb_parts/edit_stage.py clean)

Each pet is built exactly as the game builds it:
  on the plot   PetFollow's build: PetLooks.Build(id, cf, PetVariants.BuildLook(variant), { Strip, KeepTwin }) +
                PetVariants.Apply (its particles burst, then frozen)
  in the ice    IceBlocks' build: PetLooks.Build(id, cf, "Silhouette") (the block adds the rarity-coloured eyes, the
                outline and, at the last crack stages, some of the real colours)
shot alone on a mid-grey backdrop under the Day look, three-quarters from the front, captured natively (the Device
Simulator's hd_1080 at Actual Resolution, Studio in front) and cropped round the pet. The "1 in X" are the game's own
(RevealRules.ResultChance, VariantRules.Format; no luck): the Kitsune from a normal Frozen Core block with a Royal title.
"""
import json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "store-assets", "launch", "thumb_parts"))
from edit_stage import Edit  # noqa: E402
import compose  # noqa: E402  (the font)
from PIL import Image, ImageDraw, ImageFont  # noqa: E402

OUT = os.path.join(ROOT, "store-assets", "visual-review", "pet-colours")
TILES = os.path.join(OUT, "tiles")
ORIGIN = (0.0, 520.0, 0.0)
TURN = 128  # degrees (the Day sun from behind the camera)

LUAU = r'''
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local PetLooks = require(RS.Pets.PetLooks)
local PetVariants = (function() -- (a fresh copy: Edit mode keeps a module's first require even after Rojo updates its source)
	local copy = game.StarterPlayer.StarterPlayerScripts.PetVariants:Clone()
	copy.Parent = game.ServerStorage
	local module = require(copy)
	copy:Destroy()
	return module
end)()
local CreatureConfig = require(RS.CreatureConfig)
local RevealRules = require(RS.RevealRules)
local VariantRules = require(RS.VariantRules)
local P = HttpService:JSONDecode([==[%PARAMS%]==])
local stage = workspace.ThumbStage
for _, c in stage:GetChildren() do c:Destroy() end
-- (the set turned so the Day sun comes from behind the camera, a little from its side: stage_tiers.py's TURN)
local O = CFrame.new(P.origin[1], P.origin[2], P.origin[3]) * CFrame.Angles(0, math.rad(P.turn), 0)
-- the pet, facing -Z (the camera's side), turned a little
local cf = O * CFrame.Angles(0, math.rad(P.yaw), 0)
local model
if P.look == "Silhouette" then
	model = PetLooks.Build(P.creature, cf, "Silhouette")
else
	model = PetLooks.Build(P.creature, cf, PetVariants.BuildLook(P.look), { Strip = true, KeepTwin = PetVariants.KeepsTwin(P.look) })
end
model.Name = "Pet"
model.Parent = stage
local box, size = model:GetBoundingBox()
model:PivotTo(model:GetPivot() + Vector3.new(0, O.Position.Y - (box.Position.Y - size.Y / 2), 0))
local handle = nil
if P.look ~= "Silhouette" then
	handle = PetVariants.Apply(model, P.creature, P.look, CreatureConfig.PetSize(P.creature))
end
box, size = model:GetBoundingBox()
local radius = math.max(size.X, size.Y, size.Z) * 0.62
-- the backdrop: a mid-grey floor and wall
local function slab(name, s, at)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = name, s, at
	p.Material, p.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(128, 130, 136)
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Parent = stage
end
slab("Floor", Vector3.new(radius * 30, 1, radius * 30), O * CFrame.new(0, -0.5, 0))
slab("Wall", Vector3.new(radius * 30, radius * 30, 1), O * CFrame.new(0, radius * 6, radius * 3.5))
local list = {}
for _, p in model:GetDescendants() do if p:IsA("MeshPart") then table.insert(list, p) end end
game:GetService("ContentProvider"):PreloadAsync(list)
for _, e in handle and handle.emitters or {} do e.Enabled = true e:Emit(12) end
if handle and handle.light then handle.light.Enabled = true end
if handle then handle.Step(os.clock()) end
task.wait(P.settle)
for _, e in handle and handle.emitters or {} do e.TimeScale = 0 end
-- the camera: three-quarters from the front, a little above, the whole pet in view
local cam = workspace.CurrentCamera
cam.FieldOfView = 30
local target = box.Position
local dir = O:VectorToWorldSpace((CFrame.Angles(0, math.rad(32), 0) * Vector3.new(0, 0.32, -1)).Unit)
local distance = radius / math.tan(math.rad(15)) * 1.15
cam.CFrame = CFrame.lookAt(target + dir * distance, target)
cam.Focus = CFrame.new(target)
game:GetService("Selection"):Set({})
task.wait(0.4)
local lo, hi = Vector2.new(1e9, 1e9), Vector2.new(-1e9, -1e9)
for _, p in model:GetDescendants() do
	if p:IsA("BasePart") and p.Transparency < 1 then
		for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
			local v = cam:WorldToViewportPoint((p.CFrame * CFrame.new(p.Size.X / 2 * sx, p.Size.Y / 2 * sy, p.Size.Z / 2 * sz)).Position)
			lo = Vector2.new(math.min(lo.X, v.X), math.min(lo.Y, v.Y)) hi = Vector2.new(math.max(hi.X, v.X), math.max(hi.Y, v.Y))
		end end end
	end
end
local oneIn = nil
if P.oneIn then
	oneIn = VariantRules.Format(VariantRules.OneIn(RevealRules.ResultChance("Normal", P.oneIn, if P.look == "Silhouette" then "Normal" else P.look, 1, P.title)))
end
return HttpService:JSONEncode({ box = { lo.X, lo.Y, hi.X, hi.Y }, oneIn = oneIn, look = model:GetAttribute("Look") })
'''

KITSUNE = ["Silhouette", "Normal", "Frosted", "Crystal", "Aurora", "Prismatic", "Celestial", "Eternal", "AbsoluteZero"]
# what each variant does to the Kitsune's own colours (PetVariants: a giant's meshes carry their colours in their
# vertices; a variant with a colour of its own (VariantConfig Look Colour / Colours / Rainbow) rebuilds it from its grey
# twin, tinted: BuildLook "Golden")
KEEPS = {"Normal": "its own colours", "Frosted": "keeps its colours (frost shell)",
         "Crystal": "recoloured: ice-blue glass", "Aurora": "recoloured: shifting colours",
         "Prismatic": "recoloured: cycling rainbow", "Celestial": "recoloured: deep blue",
         "Eternal": "recoloured: white-gold", "AbsoluteZero": "recoloured: near black"}
NAMES = {"AbsoluteZero": "Absolute Zero"}

COMMONS = ["SnowBunny", "PenguinChick", "FrostMouse", "PuffinPal"]
RARES = ["PolarBearCub", "GlacierOtter", "NarwhalCalf", "FrostTurtle", "SnowLeopardCub", "GingerbreadPenguin"]
LABELS = {  # name, its block, its main colour (judged from the Normal-look captures)
    "SnowBunny": ("Snow Bunny", "Fresh Snow and deeper", "white"),
    "PenguinChick": ("Penguin Chick", "Fresh Snow and deeper", "white, navy head"),
    "FrostMouse": ("Frost Mouse", "Fresh Snow and deeper", "white, ice-blue tail"),
    "PuffinPal": ("Puffin Pal", "Fresh Snow and deeper", "navy and white"),
    "PolarBearCub": ("Polar Bear Cub", "Blue Ice and deeper", "white, red scarf"),
    "GlacierOtter": ("Glacier Otter", "Blue Ice and deeper", "orange-brown"),
    "NarwhalCalf": ("Narwhal Calf", "Blue Ice and deeper", "pale blue"),
    "FrostTurtle": ("Frost Turtle", "Ancient Ice and deeper", "teal green"),
    "SnowLeopardCub": ("Snow Leopard Cub", "Ancient Ice and deeper", "white, black spots"),
    "GingerbreadPenguin": ("Gingerbread Penguin", "Present Blocks only", "ginger brown"),
}


def stage(e, creature, look, yaw=-20, one_in=None, title=None, settle=1.5):
    params = dict(origin=ORIGIN, turn=TURN, creature=creature, look=look, yaw=yaw, settle=settle, oneIn=one_in, title=title)
    raw = e.luau(LUAU.replace("%PARAMS%", json.dumps(params)), 240)
    try:
        return json.loads(raw.replace('\\"', '"'))
    except ValueError:
        raise SystemExit(f"{creature} {look}: {raw}")


def tile(e, name, creature, look, size=420, **kw):
    path = os.path.join(TILES, name + ".png")
    meta = os.path.join(TILES, name + ".json")
    if os.environ.get("REUSE_TILES") and os.path.exists(path) and os.path.exists(meta):
        return path, json.load(open(meta))  # (the sheet again from the tiles already captured)
    data = stage(e, creature, look, **kw)
    image = e.capture(name)
    x0, y0, x1, y1 = data["box"]
    side = max(x1 - x0, y1 - y0) * 1.12
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    left, top = int(cx - side / 2), int(cy - side / 2)
    # (a crop past the capture's edge is filled with the backdrop's colour, not black)
    crop = Image.new("RGB", (int(side), int(side)), image.getpixel((4, 4)))
    crop.paste(image, (-left, -top))
    crop.resize((size, size), Image.LANCZOS).save(path)
    with open(meta, "w") as f:
        json.dump(data, f)
    print(name, data, flush=True)
    return path, data


def sheet(path, title, rows, size=420, gap=18, label_h=96, subtitle=None):
    """rows: [(heading or None, [(tile path, [label lines])...])]"""
    font = lambda s: ImageFont.truetype(compose.FONT, s)
    cols = max(len(r[1]) for r in rows)
    width = gap + cols * (size + gap)
    height = 110 + sum((44 if heading else 0) + size + label_h + gap for heading, _ in rows)
    img = Image.new("RGB", (width, height), (24, 28, 40))
    d = ImageDraw.Draw(img)
    d.text((gap, 20), title, font=font(46), fill=(240, 245, 255))
    if subtitle:
        d.text((gap, 74), subtitle, font=font(24), fill=(170, 185, 210))
    y = 110
    for heading, items in rows:
        if heading:
            d.text((gap, y), heading, font=font(34), fill=(150, 205, 255))
            y += 44
        for i, (tile_path, lines) in enumerate(items):
            x = gap + i * (size + gap)
            img.paste(Image.open(tile_path).convert("RGB"), (x, y))
            for k, line in enumerate(lines):
                d.text((x + 4, y + size + 6 + k * 30), line, font=font(26 if k == 0 else 22), fill=(255, 255, 255) if k == 0 else (190, 200, 220))
        y += size + label_h + gap
    img.save(path)
    print(path)


def main():
    step = sys.argv[1] if len(sys.argv) > 1 else ""
    e = Edit()
    if step == "clean":
        print(e.clean())
        return
    os.makedirs(TILES, exist_ok=True)
    print(e.prep("Day"), flush=True)
    if step == "kitsune":
        frozen_core = {"Layer": 6, "Rarity": "Mythic", "Luck": 1}
        items = []
        for look in KITSUNE:
            path, data = tile(e, "kitsune_" + look, "AuroraFox", look, one_in=frozen_core, title="Royal", settle=2.0)
            if look == "Silhouette":
                lines = ["In the ice", "same model, Silhouette look", "+ the block's eyes and outline"]
            else:
                lines = [f"{NAMES.get(look, look)} (on the plot)", f"Royal: {data['oneIn']}", KEEPS[look]]
            items.append((path, lines))
        sheet(os.path.join(OUT, "KITSUNE_LOOKS.png"),
              "Aurora Kitsune: in the ice, and on the plot in every variant",
              [(None, items[:5]), (None, items[5:])],
              subtitle="Every 1 in X: a normal Frozen Core block (where Mythics are commonest), a Royal title, no luck")
    elif step == "colours":
        rows = []
        for heading, ids in (("Common", COMMONS), ("Rare", RARES)):
            items = []
            for creature in ids:
                path, _ = tile(e, "colour_" + creature, creature, "Normal")
                name, block, colour = LABELS[creature]
                items.append((path, [name, block, "main colour: " + colour]))
            rows.append((heading, items))
        sheet(os.path.join(OUT, "PET_COLOURS.png"), "Every Common and Rare pet on the plot, Normal look", rows)
    else:
        raise SystemExit(__doc__)
    e.luau("for _, c in workspace.ThumbStage:GetChildren() do c:Destroy() end return 'ok'")


if __name__ == "__main__":
    main()
