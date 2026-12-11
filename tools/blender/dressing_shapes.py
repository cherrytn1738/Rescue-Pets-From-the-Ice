# dressing_shapes.py - two small stand-in shapes for the world dressing's many snow mounds and flat discs, cheaper
# than Roblox's own (WorldShapes: a Ball or sphere-meshed Part is 432 triangles, a cylinder 96, measured):
#   DressingMound  the top of a ball (radius 1) and a short skirt below its middle (down to -0.35), closed by a flat
#                  bottom: 158 triangles. A drift, a snowy bank, a cap of snow on a rock or a crate: things whose lower
#                  half is in the ground or in what they sit on, so a whole ball drew twice what shows.
#   DressingDisc   a 16-sided flat disc (radius 1, 1 thick), no bottom (it lies on the ground): 46 triangles. Footprints,
#                  the paths' trodden snow, ice patches.
# Each is placed and sized in Roblox by WorldShapes (Mound, Disc), coloured there (the palette here is a preview).
# Built at 1 unit = 1 stud and exported at EXPORT_SCALE 0.01, like the horizon's meshes (Studio's FBX import is 100x).
#   (the Blender MCP) EXPORT = False; REPO = r"..."
#                     exec(open(REPO + r"\tools\blender\dressing_shapes.py", encoding="utf-8").read())
# Out: store-assets/world/DressingShapes.fbx and its entry in world_manifest.json.
import math, os, json
import bpy, bmesh
from mathutils import Vector

if "REPO" not in globals():
    REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
EXPORT_SCALE = 0.01
exec(open(os.path.join(REPO, "tools", "blender", "model_helpers.py"), encoding="utf-8").read())
exec(open(os.path.join(REPO, "tools", "blender", "building_kit.py"), encoding="utf-8").read())
OUT = os.path.join(REPO, "store-assets", "world")
EXPORT = globals().get("EXPORT", True)

SEGMENTS = 16
SKIRT = -0.35  # how far below its middle the mound goes (a share of its height): sunk on a slope, no gap shows


def mound():
    """A ball's top, rings at these heights (sines of the latitude), and a flat bottom at SKIRT."""
    bm = bmesh.new()
    heights = [SKIRT, 0.0, 0.47, 0.82, 0.98]
    rings = []
    for z in heights:
        r = math.sqrt(max(0.0, 1 - z * z))
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * k / SEGMENTS), r * math.sin(2 * math.pi * k / SEGMENTS), z))
                      for k in range(SEGMENTS)])
    pole = bm.verts.new((0, 0, 1))
    for a, b in zip(rings, rings[1:]):
        for k in range(SEGMENTS):
            j = (k + 1) % SEGMENTS
            bm.faces.new((a[k], a[j], b[j], b[k]))
    for k in range(SEGMENTS):
        bm.faces.new((rings[-1][k], rings[-1][(k + 1) % SEGMENTS], pole))
    bottom = bm.faces.new(tuple(reversed(rings[0])))
    for e in bottom.edges:  # the bottom's rim stays sharp: its big flat face mustn't bend the sides' shading
        e.smooth = False
    return bm


def disc():
    bm = bmesh.new()
    low = [bm.verts.new((math.cos(2 * math.pi * k / SEGMENTS), math.sin(2 * math.pi * k / SEGMENTS), 0)) for k in range(SEGMENTS)]
    high = [bm.verts.new((v.co.x, v.co.y, 1)) for v in low]
    for k in range(SEGMENTS):
        j = (k + 1) % SEGMENTS
        bm.faces.new((low[k], low[j], high[j], high[k]))
    top = bm.faces.new(tuple(high))
    for e in top.edges:
        e.smooth = False
    return bm


def shape(name, bm):
    part = Part(name)
    part.take(bm, "SnowWhite")
    return part


coll = begin("DressingShapes")
image = bpy.data.images.get("BuildingPalette") or bpy.data.images.load(os.path.join(REPO, "assets", "textures", "BuildingPalette.png"))
image.name = "BuildingPalette"
materials = palette_materials(image)
objs = [shape("DressingMound", mound()).finish(coll, materials), shape("DressingDisc", disc()).finish(coll, materials)]
objs[1].location = (3, 0, 0)  # (side by side in Blender only: the export puts each back on the origin)
bpy.context.view_layer.update()
info = {"meshes": {o.name: triangles(o) for o in objs}}
info["triangles"] = sum(info["meshes"].values())
problems = check(objs)
print("DressingShapes", json.dumps(info))
for p in problems:
    print("PROBLEM:", p)
if EXPORT and not problems:
    objs[1].location = (0, 0, 0)
    bpy.context.view_layer.update()
    lo, hi = bounds(objs)
    info.update({"size": [round(hi.x - lo.x, 2), round(hi.z - lo.z, 2), round(hi.y - lo.y, 2)], "top": round(hi.z, 2), "bottom": round(lo.z, 2)})
    export_fbx(objs, os.path.join(OUT, "DressingShapes.fbx"))
    path = os.path.join(OUT, "world_manifest.json")
    with open(path, encoding="utf-8") as handle:
        manifest = json.load(handle)
    manifest["models"]["DressingShapes"] = info
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(manifest, handle, indent=1, sort_keys=True)
    objs[1].location = (3, 0, 0)
print("DRESSING_SHAPES_DONE", "problems:", len(problems))
