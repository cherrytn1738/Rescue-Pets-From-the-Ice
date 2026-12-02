"""room_check.py - which meshes of a building's tier leave its room on the plot (heights.py), from its saved build.

    blender -b --factory-startup --python tools/blender/buildings/room_check.py -- <BuildingId> [tier]

Opens store-assets/buildings/<Id>/<Id>.blend (run.py's build step) and prints, for each mesh of the tier (station and
upgrade sets) whose vertices run into something, what they run into (the fence ring, a neighbouring pad, the plot
edge) and how far its base reaches past the pad. ROOM_OK when nothing does.
"""
import bpy, os, sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, os.path.join(REPO, "tools", "blender", "buildings"))
import heights as H

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
bid = argv[0]
tier = int(argv[1]) if len(argv) > 1 else 5
bpy.ops.wm.open_mainfile(filepath=os.path.join(REPO, "store-assets", "buildings", bid, bid + ".blend"))
pads, index_of, _ = H.from_config(REPO)
pad = pads[index_of[bid]]
others = H.neighbours(pads, index_of[bid])
prefix = "%sT%d" % (bid, tier)
bad = 0
for o in bpy.data.objects:
    if o.type != "MESH" or not o.name.startswith(prefix) or "Fx" in o.name[len(prefix):] or "Aura" in o.name[len(prefix):]:
        continue
    pts = [o.matrix_world @ v.co for v in o.data.vertices]
    hits = H.blocked_by(pad, others, [H.to_plot(pad, p.x, p.y) for p in pts])
    if hits:
        bad += 1
        worst = max(pts, key=lambda p: p.x * p.x + p.y * p.y)
        print("ROOM %s -> %s (farthest point %.1f, %.1f, %.1f)" % (o.name, ", ".join(sorted(hits)), worst.x, worst.y, worst.z))
print("ROOM_OK" if not bad else "ROOM_BAD %d" % bad)
