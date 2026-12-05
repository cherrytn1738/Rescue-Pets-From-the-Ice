# hand_pick.py - the store thumbnail's foreground: a first-person blocky Roblox hand holding the game's real Iron Pick
# (tier 4: store-assets/tools/fbx/Tool_T4.fbx on assets/textures/BuildingPalette.png) up toward the camera from the
# bottom-right corner, its double head broadside (the way the reference thumbnail holds up its dice).
#   "C:\Program Files\Blender Foundation\Blender 5.2lender.exe" -b --factory-startup --python store-assets/launch/thumb_parts/hand_pick.py [-- KEY=VALUE ...]
#   python store-assets/launch/thumb_parts/hand_pick_post.py      (glow, outline -> hand_pick.png)
# Renders (1920x1080, transparent, full size): _render_full.png (everything) and _render_head.png (the pick's head alone,
# the rest held out: the glow's mask). KEY=VALUE overrides a pose number for tuning (FIST=3,8,-1.7 TOOL_SPIN=80 SAMPLES=16).
import bpy, math, os, sys
from mathutils import Vector, Euler, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
FBX = os.path.join(REPO, "store-assets", "tools", "fbx", "Tool_T4.fbx")
PALETTE = os.path.join(REPO, "assets", "textures", "BuildingPalette.png")

# ---- pose (tuned by eye), in world space: the camera at the origin looks along +Y (x right, z up) ----
GRIP_Z = 0.62                       # where the fist holds the handle (the Grip attachment's 0.7, a touch lower)
FIST = (3.3, 9.5, -2.45)            # the fist low in the bottom-right corner
HANDLE = (-0.5, -0.15, 1.0)         # the handle's direction, butt -> head: up, leaning left, a little toward the camera
FOREARM = (0.6, 0.05, -0.8)         # fist -> elbow: out of frame to the right (square to the handle)
TOOL_SPIN = 90.0                    # degrees round the handle (the head's crossbar square to the camera)
ARM_LENGTH = 5.5
LENS = 32.0
SAMPLES = 64
SKIN = (255, 204, 153)

for arg in sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []:
    key, _, value = arg.partition("=")
    numbers = tuple(float(v) for v in value.split(","))
    globals()[key] = numbers if len(numbers) > 1 else numbers[0]

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def srgb(c):
    def lin(x):
        x /= 255.0
        return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
    return (lin(c[0]), lin(c[1]), lin(c[2]), 1.0)


def principled(name, colour, rough=0.55, metal=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = srgb(colour)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    mat.diffuse_color = srgb(colour)
    return mat


def box(name, size, location, mat, bevel=0.08, parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 3
        mod.limit_method = "NONE"
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.use_smooth = True
    if parent:
        obj.parent = parent
    return obj


# ---- the real Iron Pick ----
bpy.ops.import_scene.fbx(filepath=FBX)
tool = [o for o in bpy.data.objects if o.type == "MESH"]
image = bpy.data.images.load(PALETTE)
palette = bpy.data.materials.new("PaletteThumb")
palette.use_nodes = True
nodes, links = palette.node_tree.nodes, palette.node_tree.links
bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
tex = nodes.new("ShaderNodeTexImage")
tex.image = image
tex.interpolation = "Closest"
links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.42
bsdf.inputs["Metallic"].default_value = 0.35
for obj in tool:
    obj.data.materials.clear()
    obj.data.materials.append(palette)

# ---- the rig: the fist at the origin, the handle along local +Z, the forearm along local -Y ----
H = Vector(HANDLE).normalized()
F = Vector(FOREARM)
F = (F - H * F.dot(H)).normalized()          # the forearm square to the handle
Y = -F
X = Y.cross(H).normalized()
basis = Matrix((X, Y, H)).transposed()        # columns: local X, Y, Z in world
rig = bpy.data.objects.new("Rig", None)
scene.collection.objects.link(rig)
rig.matrix_world = Matrix.Translation(Vector(FIST)) @ basis.to_4x4()
bpy.context.view_layer.update()

spin = bpy.data.objects.new("ToolSpin", None)
scene.collection.objects.link(spin)
spin.parent = rig
spin.rotation_euler = Euler((0, 0, math.radians(TOOL_SPIN)), "XYZ")
for obj in tool:
    obj.parent = spin
    obj.location = (0, 0, -GRIP_Z)

# where the camera is, seen from the fist (local), squared to the handle: the fingers curl round that side
to_cam = rig.matrix_world.inverted().to_3x3() @ (Vector((0, 0, 0)) - Vector(FIST))
to_cam.z = 0
to_cam.normalize()
side = Vector((-to_cam.y, to_cam.x, 0))       # across the fingers

skin = principled("Skin", SKIN, rough=0.6)
skin_dark = principled("SkinShade", (214, 160, 112), rough=0.7)


def placed(name, size, centre, mat, bevel):
    """a box at a local point, its local Y turned to face the camera side (the fingers' rows)"""
    obj = box(name, size, (0, 0, 0), mat, bevel=bevel, parent=rig)
    angle = math.atan2(to_cam.y, to_cam.x) - math.pi / 2
    obj.rotation_euler = Euler((0, 0, angle), "XYZ")
    obj.location = centre
    return obj


# the forearm: a classic 1x1 Roblox arm block, out of frame to the bottom right
box("Forearm", (1.0, ARM_LENGTH, 1.0), (0, -0.35 - ARM_LENGTH / 2, 0.0), skin, bevel=0.09, parent=rig)
# the fist: a little wider than the arm, round the handle
box("Fist", (1.1, 1.0, 1.06), (0, 0.0, 0.0), skin, bevel=0.15, parent=rig)
# four curled fingers round the handle on the camera's side, a dark crease between each
for i in range(4):
    z = 0.39 - i * 0.26
    c = to_cam * 0.52 + Vector((0, 0, z))
    placed(f"Finger{i + 1}", (0.98, 0.3, 0.235), c, skin, 0.07)
    if i < 3:
        placed(f"Crease{i + 1}", (0.9, 0.05, 0.03), c + to_cam * 0.13 + Vector((0, 0, -0.13)), skin_dark, 0.0)
# the thumb across the top of the fingers
placed("Thumb", (0.66, 0.32, 0.3), to_cam * 0.42 + side * 0.18 + Vector((0, 0, 0.66)), skin, 0.08)

# ---- camera and light: bright snowy day ----
cam_data = bpy.data.cameras.new("Cam")
cam_data.lens = LENS
cam = bpy.data.objects.new("Cam", cam_data)
scene.collection.objects.link(cam)
cam.location = (0, 0, 0)
cam.rotation_euler = Euler((math.radians(90), 0, 0), "XYZ")  # looking along +Y
scene.camera = cam

sun_data = bpy.data.lights.new("Sun", "SUN")
sun_data.energy = 4.2
sun_data.color = (1.0, 0.97, 0.92)
sun = bpy.data.objects.new("Sun", sun_data)
sun.rotation_euler = Euler((math.radians(50), math.radians(-25), math.radians(-40)), "XYZ")
scene.collection.objects.link(sun)
fill_data = bpy.data.lights.new("Fill", "SUN")
fill_data.energy = 1.4
fill_data.color = (0.75, 0.88, 1.0)
fill = bpy.data.objects.new("Fill", fill_data)
fill.rotation_euler = Euler((math.radians(70), math.radians(30), math.radians(140)), "XYZ")
scene.collection.objects.link(fill)

world = bpy.data.worlds.new("World")
scene.world = world
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs["Color"].default_value = (0.78, 0.86, 1.0, 1.0)
bg.inputs["Strength"].default_value = 0.9

scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x, scene.render.resolution_y = 1920, 1080
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
try:
    scene.view_settings.view_transform = "Standard"
except TypeError:
    pass
try:
    scene.eevee.taa_render_samples = int(SAMPLES)
except AttributeError:
    pass

scene.render.filepath = os.path.join(HERE, "_render_full.png")
bpy.ops.render.render(write_still=True)

# the head alone (everything else held out): the glow's mask
head = next(o for o in tool if o.name.endswith("Head"))
for obj in bpy.data.objects:
    if obj.type == "MESH" and obj != head:
        obj.is_holdout = True
scene.render.filepath = os.path.join(HERE, "_render_head.png")
bpy.ops.render.render(write_still=True)
print("HAND_PICK_DONE")
