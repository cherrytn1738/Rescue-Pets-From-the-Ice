"""tower_views.py - close-up review renders of one building's Legendary (tier 5) tower from its saved build.

    blender -b --factory-startup --python tools/blender/buildings/tower_views.py -- <BuildingId> [upgrades] [aura]

Opens store-assets/buildings/<Id>/<Id>.blend (written by run.py's build step), shows tier 5 alone (with every upgrade
set: "upgrades"; with the aura stand-ins: "aura"), puts the avatar stand-in beside it for scale and renders:
<Id>_T5_view_full.png (the whole tower, three-quarter front), _top.png (its crown), _base.png (the plinth and
avatar), _side.png (from the side). Into store-assets/buildings/<Id>/views/.
"""
import os, sys, math

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
BID = argv[0]
WITH_UPGRADES = "upgrades" in argv
WITH_AURA = "aura" in argv
BUILDING, STEPS = BID, ()
exec(open(os.path.join(REPO, "tools", "blender", "buildings", "run.py"), encoding="utf-8").read())

import bpy
from mathutils import Vector

bpy.ops.wm.open_mainfile(filepath=os.path.join(OUT_ROOT, BID, BID + ".blend"))
scene = bpy.data.scenes["B_" + BID]
cam = scene.camera if scene.camera and scene.camera.name.startswith("StyleCam") else stage(scene)
roots = [bpy.data.objects["%sT%d" % (BID, t)] for t in range(1, 6)]
for r in roots:
    visible(tree(r), False)
root = roots[4]
root.location, root.rotation_euler = (0, 0, 0), (0, 0, 0)
visible(tree(root), True)
show_tier(root, upgrades=WITH_UPGRADES, fx=False, aura=WITH_AURA)
for o in scene.collection.all_objects:  # the avatar stand-in, beside the pad's front corner
    if o.name.startswith("AvatarStandIn") and o.parent is None:
        visible(tree(o), True)
        o.location = (5.5, -7.5, 0)
    elif o.type == "ARMATURE":
        visible([o] + list(o.children_recursive), False)
bpy.context.view_layer.update()
lo, hi = bounds_of([o for o in tree(root) if o.type == "MESH" and not o.hide_render])
h = hi.z
out = os.path.join(OUT_ROOT, BID, "views")
os.makedirs(out, exist_ok=True)
views = {
    "full": ((0, 0, h * 0.5), (h * 0.85, -h * 1.45, h * 0.5), 50, (1000, 1400)),
    "back": ((0, 0, h * 0.5), (-h * 0.5, h * 1.6, h * 0.45), 50, (1000, 1400)),
    "side": ((0, 0, h * 0.5), (h * 1.7, h * 0.08, h * 0.45), 50, (1000, 1400)),
    "top": ((0, 0, h * 0.87), (h * 0.24, -h * 0.36, h * 0.92), 50, (1200, 1000)),
    "top_side": ((0, 0, h * 0.87), (h * 0.42, h * 0.06, h * 0.9), 50, (1200, 1000)),
    "middle": ((0, 0, h * 0.45), (h * 0.2, -h * 0.36, h * 0.5), 50, (1200, 1000)),
    "base": ((1.0, -2.0, 4.0), (14.0, -24.0, 9.0), 50, (1200, 1000)),
}
for name, (target, eye, lens, (w, hh)) in views.items():
    persp(cam, target, eye, lens)
    shoot(scene, os.path.join(out, "%s_T5_view_%s.png" % (BID, name)), w, hh)
print("VIEWS_DONE", BID)
