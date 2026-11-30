# plaza_welcome.py - the plaza's welcome arch over the spawn, in the leaderboard board's smooth toy style (plaza_boards.py's
# helpers, the shared BuildingPalette.png, weighted normals, every mesh under 10k triangles, mesh names ending in their
# colour role):
#   WelcomeArch   two snow-capped log posts on snowy rocky footings, a carved ice frame round a flat navy display
#                 panel that shows on BOTH sides (the game's title reads from the tree and from the paths), a wooden
#                 header plank with a snowflake medallion and a pillow of snow on top, icicles under the frame,
#                 crystal clusters on the corners. Players walk under it (the spawn stands beneath it).
# The title stays a SurfaceGui on the game's invisible "Welcome" part (PlazaService): 20 wide x 6 tall x 1 deep, its
# centre 10 studs up, a sign on its Front and Back faces. So the mesh panel is 20 x 6 from z = 7 to 13, its two flat
# faces at Blender y = -0.45 and +0.45 (0.05 inside the part's faces, so the GUI never z-fights).
# Origin on the ground under the panel's centre; front faces -Y (Roblox -Z, the Model's LookVector).
#   blender -b --factory-startup --python tools/blender/plaza_welcome.py [-- render]
#   (or the Blender MCP: REPO = r"..."; exec(open(REPO + r"\tools\blender\plaza_welcome.py", encoding="utf-8").read()))
# Out: store-assets/plaza/WelcomeArch.fbx, its entry in plaza_manifest.json, render/WelcomeArch_*.png
import math, os, sys, json, random
import bpy, bmesh
from mathutils import Vector, Matrix

if "REPO" not in globals():
    REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PLAZA_HELPERS_ONLY = True  # plaza_boards.py: load its helpers (box, lump, cone, prism, log, snow_roll...) only
exec(open(os.path.join(REPO, "tools", "blender", "plaza_boards.py"), encoding="utf-8").read())
RENDER = "render" in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) or globals().get("RENDER", False)

# PlazaService's Welcome part (studs): keep in step with PlazaService.Start
W_PANEL = {"Width": 20, "Height": 6, "Bottom": 7, "Face": 0.45}
W_TOP = W_PANEL["Bottom"] + W_PANEL["Height"]  # 13
W_FRAME = 1.3
W_DEPTH = 2.0            # the frame's depth (it stands proud of both panel faces)
W_POST_X, W_POST_R = 12.6, 1.05


def snowflake(part, at, radius, swatch, facing):
    """A flat six-armed snowflake on a face (facing -1: the -Y face, +1: the +Y face)."""
    for k in range(6):
        a = math.pi / 3 * k
        # an arm with a little V near its tip
        for along, length in ((radius * 0.62, radius * 0.42),):
            for side in (-1, 1):
                tip = Vector((math.cos(a) * along, 0, math.sin(a) * along))
                bm = bmesh.new()
                rounded_block(bm, (length, 0.22, 0.26), Matrix(), corner=0.08, edge=0.07, corner_seg=1, edge_seg=1)
                m = Matrix.Translation(Vector(at) + tip + Vector((0, facing * 0.02, 0))) @ Matrix.Rotation(-(a + side * 0.75), 4, "Y")
                m = m @ Matrix.Translation((length / 2, 0, 0))
                part.take(bm, swatch, m)
    for k in range(3):
        bm = bmesh.new()
        rounded_block(bm, (radius * 2, 0.24, 0.34), Matrix(), corner=0.1, edge=0.08, corner_seg=1, edge_seg=1)
        part.take(bm, swatch, Matrix.Translation(Vector(at)) @ Matrix.Rotation(-math.pi / 3 * k, 4, "Y"))
    lump(part, at, (0.42, 0.2, 0.42), swatch)


def welcome_arch(seed):
    rng = random.Random(seed)
    name = "WelcomeArch"
    panel, ice, wood, snow, stone, crystals = (Part(name + r) for r in ("Panel", "Ice", "Wood", "Snow", "Stone", "Crystals"))
    w, bottom, face = W_PANEL["Width"], W_PANEL["Bottom"], W_PANEL["Face"]
    cz = bottom + W_PANEL["Height"] / 2

    # the display panel: one flat navy slab, its two faces exactly at -face and +face
    box(panel, (w, face * 2, W_PANEL["Height"]), (0, 0, cz), "NavyIce", corner=0.08, edge=0.08, seg=1)

    # the carved ice frame round it: rounded blocks along the top and bottom, a corner block at each end
    inner_x = w / 2
    bars = ((W_TOP, W_TOP + W_FRAME), (bottom - W_FRAME, bottom))
    for z0, z1 in bars:
        x = -inner_x
        while x < inner_x - 0.4:
            seg = min(rng.uniform(3.4, 4.6), inner_x - x)
            if inner_x - x - seg < 1.4:
                seg = inner_x - x
            box(ice, (seg - 0.12, W_DEPTH - rng.uniform(0, 0.12), (z1 - z0) - 0.06), (x + seg / 2, rng.uniform(-0.04, 0.04), (z0 + z1) / 2),
                rng.choice(ICE_SWATCHES), corner=0.4, edge=0.4, rot=math.radians(rng.uniform(-1.2, 1.2)))
            x += seg
    corner = W_FRAME + 0.6
    for side in (-1, 1):
        # the side bars, then a bigger block at each corner with a cut gem on both faces
        box(ice, (W_FRAME, W_DEPTH, W_PANEL["Height"] + 0.1), (side * (inner_x + W_FRAME / 2), 0, cz), rng.choice(ICE_SWATCHES), corner=0.4, edge=0.4)
        for zc in (bottom - W_FRAME + corner / 2 - 0.3, W_TOP + W_FRAME - corner / 2 + 0.3):
            cx = side * (inner_x + W_FRAME / 2 + 0.35)
            box(ice, (corner, W_DEPTH + 0.35, corner), (cx, 0, zc), "FrostLight", corner=0.55, edge=0.5, rot=math.radians(rng.uniform(-3, 3)))
            for facing in (-1, 1):
                gem = bmesh.new()
                cylinder(gem, (0, 0, 0), 0.55, 0.3, 4, top=0.3, direction=(0, facing, 0))
                crystals.take(gem, "CrystalCyan", Matrix.Translation((cx, facing * (W_DEPTH / 2 + 0.18), zc)), bevel=0.06)
        # a log beam from the frame's end into the post, so the sign hangs from the posts
        box(wood, (W_POST_X - inner_x - W_FRAME + 0.6, 1.2, 1.0), (side * (W_POST_X + inner_x + W_FRAME) / 2, 0, cz + 1.2), "PineDark", corner=0.3, edge=0.25)
        box(wood, (W_POST_X - inner_x - W_FRAME + 0.6, 1.2, 1.0), (side * (W_POST_X + inner_x + W_FRAME) / 2, 0, cz - 1.4), "PineDark", corner=0.3, edge=0.25)

    # icicles under the bottom bar on both faces (short over the walkway), longer ones under the corner blocks
    for facing in (-1, 1):
        x = -inner_x + 0.5
        while x < inner_x - 0.4:
            cone(ice, (x + rng.uniform(-0.12, 0.12), facing * (W_DEPTH / 2 - 0.3), bottom - W_FRAME + 0.05), rng.uniform(0.15, 0.22),
                 rng.uniform(0.2, 0.45), rng.choice(("Diamond", "IceBlue", "FrostLight")))
            x += rng.uniform(0.8, 1.3)
    for side in (-1, 1):
        cx = side * (inner_x + W_FRAME / 2 + 0.05)
        for k in range(3):
            cone(ice, (cx + (k - 1) * 0.55, rng.uniform(-0.4, 0.4), bottom - W_FRAME - corner / 2 + 0.35), rng.uniform(0.2, 0.28), (1.6, 1.1, 1.3)[k], ("Diamond", "IceBlue", "Diamond")[k])

    # the posts: two chunky logs with snow caps
    post_h = W_TOP + W_FRAME + 4.2
    for side in (-1, 1):
        log(wood, side * W_POST_X, 0, post_h, W_POST_R, rng)
        lump(snow, (side * W_POST_X, 0, post_h + 0.1), (W_POST_R * 1.45, W_POST_R * 1.45, 0.95), subdivisions=2)
        lump(snow, (side * W_POST_X + side * 0.15, 0.1, post_h + 0.85), (W_POST_R * 0.9, W_POST_R * 0.9, 0.7), subdivisions=2)
        lump(snow, (side * (W_POST_X + W_POST_R * 0.7), -0.4, post_h - 0.35), (0.4, 0.4, 0.6))

    # the header: a wooden plank across the posts' tops with a snowflake medallion on both faces and snow on top
    hz0, hh = W_TOP + W_FRAME + 0.15, 2.6
    hw = 2 * W_POST_X
    box(wood, (hw, 1.1, hh), (0, 0, hz0 + hh / 2), "PineDark", corner=0.35, edge=0.25)
    for facing in (-1, 1):
        for row in range(2):
            rh = hh / 2
            box(wood, (hw - 2 * W_POST_R - 0.4, 0.3, rh - 0.14), (0, facing * 0.62, hz0 + rh * (row + 0.5)), ("PineLight", "Pine")[row], corner=0.12, edge=0.1)
        disc = bmesh.new()
        cylinder(disc, (0, 0, 0), 1.6, 0.4, 24, direction=(0, facing, 0))
        ice.take(disc, "DeepIce", Matrix.Translation((0, facing * 0.75, hz0 + hh / 2 + 0.1)), bevel=0.1)
        ring = bmesh.new()
        torus(ring, Matrix.Translation((0, facing * 1.15, hz0 + hh / 2 + 0.1)) @ Matrix.Rotation(math.pi / 2, 4, "X"), 1.58, 0.2, 24, 6)
        ice.take(ring, "FrostLight")
        snowflake(crystals, (0, facing * 1.2, hz0 + hh / 2 + 0.1), 1.05, "Diamond", facing)
    snow_roll(snow, hw - 1.6, 1.8, hz0 + hh - 0.05, rng, height=0.9, centre=(0, 0))
    # snow along the frame's top bar
    for k in range(7):
        lump(snow, (rng.uniform(-inner_x + 1, inner_x - 1), rng.uniform(-0.3, 0.3), W_TOP + W_FRAME - 0.05), (rng.uniform(0.9, 1.6), 0.9, rng.uniform(0.2, 0.32)))

    # crystal clusters on the top corner blocks, both faces' sides
    for side in (-1, 1):
        base = Vector((side * (inner_x + W_FRAME / 2 + 0.3), 0, W_TOP + W_FRAME + 0.25))
        for k in range(3):
            off = Vector((side * (0.15 + 0.3 * k), rng.uniform(-0.4, 0.4), 0))
            lean = (math.radians(rng.uniform(-14, 14)), math.radians(side * (14 + 15 * k)))
            prism(crystals, base + off, (0.38, 0.3, 0.26)[k], (2.0, 1.5, 1.1)[k] * rng.uniform(0.9, 1.1), ("CrystalCyan", "Diamond", "IceBlue")[k], lean=lean, rot=rng.uniform(0, 1))

    # the footings: a ring of snowy rocks round each post, an ice chunk and a drift, crystals out of the snow
    for side in (-1, 1):
        fx = side * W_POST_X
        for k, (dx, dy, r) in enumerate(((-0.8, -1.2, 1.15), (0.8, -1.15, 1.1), (1.05, 0.7, 1.05), (-1.05, 0.75, 1.0), (0.0, 1.35, 0.95), (side * 1.3, -0.1, 0.9))):
            lump(stone, (fx + dx, dy, 0.3), (r * rng.uniform(0.95, 1.1), r * rng.uniform(0.85, 1.0), r * 0.85),
                 ("Stone", "StoneLight", "Stone", "StoneDark", "StoneLight", "Stone")[k], subdivisions=1, rot=rng.uniform(0, 3), floor=0.0)
        box(ice, (1.3, 1.1, 1.2), (fx + side * 1.7, -0.9, 0.55), "IceBlue", corner=0.4, edge=0.35, rot=math.radians(rng.uniform(-20, 20)), tilt=(0.15, 0.1))
        lump(snow, (fx, -0.1, 1.05), (1.7, 1.55, 0.6), subdivisions=2, floor=0.0)
        lump(snow, (fx + side * 0.9, 1.2, 0.2), (1.3, 1.0, 0.55), subdivisions=2, floor=0.0)
        for facing in (-1, 1):
            base = Vector((fx + side * 0.6, facing * 1.9, 0.3))
            for k in range(2):
                off = Vector((side * rng.uniform(-0.5, 0.5), rng.uniform(-0.3, 0.3), 0))
                lean = (math.radians(facing * rng.uniform(10, 28)), math.radians(side * rng.uniform(0, 25)))
                prism(crystals, base + off, rng.uniform(0.3, 0.42), rng.uniform(1.0, 1.7), rng.choice(("CrystalCyan", "IceBlue", "Diamond")), lean=lean, rot=rng.uniform(0, 1))
    return [panel, ice, wood, snow, stone, crystals]


def render_welcome(out_dir):
    scene = bpy.context.scene
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            continue
    scene.view_settings.view_transform = "Standard"
    world = scene.world or bpy.data.worlds.new("World")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.62, 0.78, 0.95, 1)
    bg.inputs["Strength"].default_value = 0.9
    sun = bpy.data.objects.new("PreviewSun", bpy.data.lights.new("PreviewSun", "SUN"))
    sun.data.energy = 2.6
    sun.rotation_euler = Vector((0.45, 0.65, -0.75)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(sun)
    cam = bpy.data.objects.new("ShotCamera", bpy.data.cameras.new("ShotCamera"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 1000, 700, 100
    os.makedirs(out_dir, exist_ok=True)
    for view, (eye, target, lens) in {"front": ((0, -55, 10), (0, 0, 10), 42), "three_quarter": ((-28, -36, 14), (0, 0, 10), 38),
                                      "back": ((20, 40, 12), (0, 0, 10), 40), "walk_under": ((0, -16, 5), (0, 0, 9), 22)}.items():
        cam.data.lens = lens
        cam.location = Vector(eye)
        cam.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(out_dir, "WelcomeArch_" + view + ".png")
        bpy.ops.render.render(write_still=True)


coll = begin("PlazaWelcome")
image = bpy.data.images.get("BuildingPalette") or bpy.data.images.load(os.path.join(REPO, "assets", "textures", "BuildingPalette.png"))
image.name = "BuildingPalette"
materials = palette_materials(image)
parts = welcome_arch(29)
objs = [p.finish(coll, materials) for p in parts]
problems = []
lo, hi = bounds(objs)
info = {"meshes": {o.name: tris_of(o) for o in objs}, "size": [round(hi.x - lo.x, 2), round(hi.z - lo.z, 2), round(hi.y - lo.y, 2)],
        "top": round(hi.z, 2), "bounds": {"x": [round(lo.x, 2), round(hi.x, 2)], "y": [round(lo.y, 2), round(hi.y, 2)], "z": [round(lo.z, 2), round(hi.z, 2)]}}
info["triangles"] = sum(info["meshes"].values())
# nothing may stand in front of either panel face inside its rectangle, nor hang into the walkway under 6 studs
for o in objs:
    if o.name.endswith("Panel"):
        continue
    for v in o.data.vertices:
        p = o.matrix_world @ v.co
        if abs(p.x) < W_PANEL["Width"] / 2 - 0.05 and W_PANEL["Bottom"] + 0.05 < p.z < W_TOP - 0.05 and abs(p.y) > W_PANEL["Face"] - 0.01 and abs(p.y) < 1.4:
            problems.append("%s has a vertex in front of the panel at %s" % (o.name, tuple(round(c, 2) for c in p)))
            break
        if abs(p.x) < W_PANEL["Width"] / 2 - 0.5 and p.z < 5.2:
            problems.append("%s hangs into the walkway at %s" % (o.name, tuple(round(c, 2) for c in p)))
            break
for o in objs:
    if info["meshes"][o.name] > MAX_TRIS:
        problems.append("%s has %d triangles" % (o.name, info["meshes"][o.name]))
problems += check(objs)
manifest = read_manifest()
manifest["models"]["WelcomeArch"] = info
print("WelcomeArch", json.dumps(info))
if globals().get("EXPORT", True):
    os.makedirs(OUT, exist_ok=True)
    export_fbx(objs, os.path.join(OUT, "WelcomeArch.fbx"))
    with open(os.path.join(OUT, "plaza_manifest.json"), "w", encoding="utf-8") as handle:
        json.dump(manifest, handle, indent=1, sort_keys=True)
if RENDER:
    render_welcome(os.path.join(OUT, "render"))
for p in problems:
    print("PROBLEM:", p)
print("PLAZA_WELCOME_DONE", "problems:", len(problems))
