# stage_free_me.py - the "Free me!" store thumbnail (thumb_free_me.png), a Blender render of the game's own assets:
# the uploaded ice block kit (store-assets/ice-block/IceBlockKit.fbx, the Blue Ice atlas, its crack lines and shatter
# pieces), the Snow Bunny exactly as built for the game (store-assets/creatures/SnowBunny/SnowBunny.blend, the voxel
# rig the game's PetBuild data comes from; PET picks another), the Gold Hammer (store-assets/tools/fbx/Tool_T7.fbx), the snowy pines
# (store-assets/scenery/Pines.fbx), the world dressing's snow mound (DressingMound) and the default bacon-hair avatar
# with the Santa hat, exported from Studio (avatar_free_me.json: tools/studio/export_avatar_parts.luau).
# Run in the live Blender through the Blender MCP (a scene of its own, "FreeMe"; the file's other scenes untouched):
#   REPO = r"...RescuePetsFromTheIce"; QUICK = True; exec(open(REPO + r"\store-assets\launch\thumb_parts\stage_free_me.py").read())
# QUICK renders 960x540 to the scratch path RENDER_TO; otherwise 1920x1080 to thumb_parts/free_me_raw.png
# (compose_free_me.py grades and saves the final PNG and its previews).
import bpy, bmesh, json, math, os, random
from mathutils import Vector, Euler, Matrix

if "REPO" not in globals():
    REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
QUICK = globals().get("QUICK", True)
RENDER_TO = globals().get("RENDER_TO") if QUICK else None
RENDER_TO = RENDER_TO or os.path.join(REPO, "store-assets", "launch", "thumb_parts", "_free_me_test.png" if QUICK else "free_me_raw.png")
PARTS = os.path.join(REPO, "store-assets", "launch", "thumb_parts")

# ---------- the look (every number for the picture) ----------
SKY_TOP, SKY_HORIZON = (0.00, 0.09, 0.55), (0.16, 0.45, 0.95)
SNOW = (0.80, 0.90, 1.00)
CRACK = (1.00, 0.13, 0.00)          # the warm light through the cracks
CRACK_STRENGTH = 2.2  # (Standard view: each channel clips at 1, so green stays under it: orange-gold, not yellow)
CRACKS = ("IceCrack2", "IceCrack3", "IceCrack4")  # the crack stages drawn (cut away round the face: FACE_CLEAR)
ICE_TINT = (0.20, 0.55, 1.00)
BLOCK_AT = Vector((5.0, 0.0, 0.0))   # the block's ground middle (studs)
PET = globals().get("PET", "SnowBunny")  # the creature (its build in store-assets/creatures/<PET>/<PET>.blend)
PET_SCALE = 7.6                      # the Seal Pup's build is about 1.8 long: 5.2 x fills the block
PET_TILT = {"SealPup": 34.0}.get(PET, 6.0)  # degrees its head is raised (the seal lies down: raised to press against the front)
PET_TURN = -16.0                       # degrees about the vertical (its face towards the camera)
PET_OFFSET = Vector((-0.2, 0.0, 3.2))  # from the block's ground middle (y: set so its face touches the front)
FACE_CLEAR = (4.4, 3.3, 0.6)         # the clear oval round its face: half width, half height, raised by (studs)
PET_GAP = 0.45                       # studs between its face and the ice's front face
CAMERA_AT, CAMERA_LOOK = Vector((-1.0, -44.0, 7.0)), Vector((1.6, 0.0, 9.8))
LENS = 54
AVATAR_AT = Vector((-8.0, -9.0, 4.9))  # the rig's root (its feet 3.36 studs below it, times AVATAR_SCALE: just into the snow)
AVATAR_SCALE = 1.45                   # bigger than life so it reads, still well under the block
AVATAR_FACING = -135.0                # degrees about z: it faces the block (+x), turned a little to the camera
AVATAR_POSE = {  # joint: degrees about x, y, z (x raises a limb forward: the avatar faces +y before AVATAR_FACING)
    "RightUpperArm": (150, 0, -10), "RightLowerArm": (30, 0, 0), "RightHand": (0, 0, 0),
    "LeftUpperArm": (40, 0, 12), "LeftLowerArm": (25, 0, 0),
    "UpperTorso": (-8, 0, 12), "Head": (6, 0, 10),
    "RightUpperLeg": (22, 0, 0), "RightLowerLeg": (-20, 0, 0), "LeftUpperLeg": (-18, 0, 0), "LeftLowerLeg": (-6, 0, 0),
}
AVATAR_COLOURS = {  # the clothes (Roblox draws them as pictures on the body: their main colours here)
    "UpperTorso": (0.05, 0.22, 0.75), "LowerTorso": (0.02, 0.10, 0.06), "RightUpperArm": (0.05, 0.22, 0.75),
    "LeftUpperArm": (0.05, 0.22, 0.75), "RightLowerArm": (0.05, 0.22, 0.75), "LeftLowerArm": (0.05, 0.22, 0.75),
    "RightUpperLeg": (0.02, 0.10, 0.06), "LeftUpperLeg": (0.02, 0.10, 0.06), "RightLowerLeg": (0.02, 0.10, 0.06),
    "LeftLowerLeg": (0.02, 0.10, 0.06), "RightFoot": (0.02, 0.02, 0.02), "LeftFoot": (0.02, 0.02, 0.02),
}
HAIR_FACE = (0.18, 0.02)  # the hair stand-in: cut away in front (y over this share of its depth) under the fringe (z)
HAIR_COLOUR = (0.16, 0.07, 0.02)
HAMMER_IN_HAND, HAMMER_TURN, HAMMER_SCALE, HAMMER_GRIP = (0.0, 0.0, -0.1), (-150.0, 0.0, 0.0), 0.62, 0.9
BLOOM_THRESHOLD, BLOOM_STRENGTH, BLOOM_SIZE = 0.5, 2.8, 0.82  # (only the cracks are over the threshold)
BLOOM_FULL = 0.45  # the full-size render's share of the strength (the glare adds up stronger at 1920x1080: it hazed the face)

sc = bpy.data.scenes.get("FreeMe") or bpy.data.scenes.new("FreeMe")
bpy.context.window.scene = sc


def coll(name):
    c = bpy.data.collections.get(name) or bpy.data.collections.new(name)
    if c.name not in sc.collection.children:
        sc.collection.children.link(c)
    return c


def clear(c):
    for o in list(c.objects):
        bpy.data.objects.remove(o, do_unlink=True)


def import_fbx(path, name):
    c = coll(name)
    clear(c)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    for o in new:
        for old in list(o.users_collection):
            old.objects.unlink(o)
        c.objects.link(o)
    return {o.name.split(".")[0]: o for o in new}


def node_mat(name):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    m.node_tree.nodes.clear()
    return m, m.node_tree.nodes, m.node_tree.links


def out_node(nodes):
    return nodes.new("ShaderNodeOutputMaterial")


def emission_mat(name, colour, strength):
    m, nodes, links = node_mat(name)
    e = nodes.new("ShaderNodeEmission")
    e.inputs["Color"].default_value = (*colour, 1)
    e.inputs["Strength"].default_value = strength
    links.new(e.outputs[0], out_node(nodes).inputs["Surface"])
    return m


def ice_mat(name, clarity):
    """The block's ice: the game's Blue Ice atlas, see-through by `clarity` (more at the middle of a face, frosty and
    brighter at grazing angles), lit plus a little cool glow so it stays bright blue."""
    m, nodes, links = node_mat(name)
    atlas = bpy.data.images.load(os.path.join(REPO, "assets", "textures", "ice", "IceBlueIceAtlas.png"), check_existing=True)
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = atlas
    tex.interpolation = "Linear"
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    tint = nodes.new("ShaderNodeMix")
    tint.data_type = "RGBA"
    tint.blend_type = "MULTIPLY"
    tint.inputs["Factor"].default_value = 0.55
    links.new(tex.outputs["Color"], tint.inputs["A"])
    tint.inputs["B"].default_value = (*ICE_TINT, 1)
    links.new(tint.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.12
    bsdf.inputs["Specular IOR Level"].default_value = 0.8
    links.new(tint.outputs["Result"], bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 0.1
    # alpha: the atlas's own alpha, cleared toward the middle of a face, frosty at the rim (Layer Weight facing)
    weight = nodes.new("ShaderNodeLayerWeight")
    weight.inputs["Blend"].default_value = 0.35
    ramp = nodes.new("ShaderNodeMapRange")
    ramp.inputs["From Min"].default_value = 0.0
    ramp.inputs["From Max"].default_value = 0.8
    ramp.inputs["To Min"].default_value = 1.0 - clarity
    ramp.inputs["To Max"].default_value = 0.95
    links.new(weight.outputs["Facing"], ramp.inputs["Value"])
    mult = nodes.new("ShaderNodeMath")
    mult.operation = "MULTIPLY"
    links.new(ramp.outputs["Result"], mult.inputs[0])
    links.new(tex.outputs["Alpha"], mult.inputs[1])
    links.new(mult.outputs[0], bsdf.inputs["Alpha"])
    links.new(bsdf.outputs[0], out_node(nodes).inputs["Surface"])
    m.surface_render_method = "BLENDED"
    m.use_backface_culling = True
    return m


def world():
    w = bpy.data.worlds.get("FreeMeSky") or bpy.data.worlds.new("FreeMeSky")
    sc.world = w
    w.use_nodes = True
    nodes, links = w.node_tree.nodes, w.node_tree.links
    nodes.clear()
    coord = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    links.new(coord.outputs["Generated"], sep.inputs[0])
    # (Generated on the world is the view direction: z up)
    norm = nodes.new("ShaderNodeVectorMath")
    norm.operation = "NORMALIZE"
    links.new(coord.outputs["Generated"], norm.inputs[0])
    sep2 = nodes.new("ShaderNodeSeparateXYZ")
    links.new(norm.outputs[0], sep2.inputs[0])
    rng = nodes.new("ShaderNodeMapRange")
    rng.inputs["From Min"].default_value = -0.05
    rng.inputs["From Max"].default_value = 0.55
    links.new(sep2.outputs["Z"], rng.inputs["Value"])
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    links.new(rng.outputs["Result"], mix.inputs["Factor"])
    mix.inputs["A"].default_value = (*SKY_HORIZON, 1)
    mix.inputs["B"].default_value = (*SKY_TOP, 1)
    bg = nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 1.0
    links.new(mix.outputs["Result"], bg.inputs["Color"])
    out = nodes.new("ShaderNodeOutputWorld")
    links.new(bg.outputs[0], out.inputs["Surface"])


def light(name, kind, at, energy, colour, size=1.0, aim=None, c=None):
    data = bpy.data.lights.get(name) or bpy.data.lights.new(name, kind)
    data.energy, data.color = energy, colour
    if kind in ("AREA",):
        data.size = size
    if kind in ("POINT", "SPOT"):
        data.shadow_soft_size = size
    obj = bpy.data.objects.get(name) or bpy.data.objects.new(name, data)
    if obj.name not in (c or coll("FM_Lights")).objects:
        (c or coll("FM_Lights")).objects.link(obj)
    obj.location = at
    if aim is not None:
        obj.rotation_euler = (Vector(aim) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    return obj


# ---------- build ----------
world()
for name in ("FM_Ice", "FM_Tool", "FM_Pet", "FM_Lights", "FM_Ground", "FM_Avatar", "FM_Shards"):
    coll(name)

# the ice block: the shell, its snow cap and icicles, its bubbles, every crack line (the cracked look)
ice = import_fbx(os.path.join(REPO, "store-assets", "ice-block", "IceBlockKit.fbx"), "FM_Ice")
ICE = ice_mat("FM_IceShell", clarity=0.8)
ICE_SOLID = ice_mat("FM_IceSolid", clarity=0.25)
CRACK_MAT = emission_mat("FM_Crack", CRACK, CRACK_STRENGTH)
keep = {"IceShell": ICE, "IceV1Snow": None, "IceV1Crystals": ICE_SOLID, "IceV1Inner": ICE,
        **{name: CRACK_MAT for name in CRACKS}}
pieces = []
for name, obj in ice.items():
    obj.scale = (1, 1, 1)
    obj.location = BLOCK_AT
    if name.startswith("IcePiece"):
        pieces.append(obj)
        continue
    if name not in keep:
        bpy.data.objects.remove(obj, do_unlink=True)
        continue
    if keep[name] is not None:
        obj.data.materials.clear()
        obj.data.materials.append(keep[name])
# the snow cap keeps the atlas's own colours, opaque
snow_cap = ice["IceV1Snow"]
snow_cap.data.materials[0].surface_render_method = "DITHERED"


# the Seal Pup, exactly as built for the game (its rig at rest), big in the block, its head raised against the front
pc = coll("FM_Pet")
clear(pc)
with bpy.data.libraries.load(os.path.join(REPO, "store-assets", "creatures", PET, PET + ".blend"), link=False) as (src, dst):
    dst.objects = [PET + "Rig", PET]
rig, pet = dst.objects
for o in (rig, pet):
    pc.objects.link(o)
rig.scale = (PET_SCALE,) * 3
rig.rotation_euler = Euler((-math.radians(PET_TILT), 0, math.radians(PET_TURN)), "XYZ")  # (its face is at -Y: -X raises it)
rig.location = BLOCK_AT + PET_OFFSET
bpy.context.view_layer.update()
deps = bpy.context.evaluated_depsgraph_get()
evaluated = pet.evaluated_get(deps)
front = min((pet.matrix_world @ v.co).y for v in evaluated.to_mesh().vertices)
evaluated.to_mesh_clear()
shell_front = min((ice["IceShell"].matrix_world @ v.co).y for v in ice["IceShell"].data.vertices)
rig.location.y += (shell_front + PET_GAP) - front
bpy.context.view_layer.update()

# no crack across its face: the crack lines within FACE_CLEAR of its head (seen from the front) are cut away, so the
# cracks spread in from the edges towards it
head = rig.matrix_world @ rig.data.bones["head"].head_local
for name in CRACKS:
    obj = ice[name]
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    doomed = []
    for face in bm.faces:
        c = obj.matrix_world @ face.calc_center_median()
        dx, dz = (c.x - head.x) / FACE_CLEAR[0], (c.z - (head.z + FACE_CLEAR[2])) / FACE_CLEAR[1]
        if c.y < BLOCK_AT.y - 3.0 and dx * dx + dz * dz < 1.0:
            doomed.append(face)
    bmesh.ops.delete(bm, geom=doomed, context="FACES")
    bm.to_mesh(obj.data)
    bm.free()

# ice shards flying off the block (the kit's own pre-cut pieces), on the upper corners towards the camera
for c in (coll("FM_Shards"),):
    for o in list(c.objects):
        c.objects.unlink(o)
shard_spots = [  # (piece, where, scale, spin degrees)
    ("IcePiece02", Vector((-6.8, -7.0, 14.2)), 0.42, (35, 20, 60)),
    ("IcePiece08", Vector((7.6, -7.5, 15.4)), 0.45, (-20, 40, 15)),
    ("IcePiece10", Vector((8.4, -9.0, 10.4)), 0.32, (60, -30, 10)),
    ("IcePiece03", Vector((-7.2, -9.5, 10.2)), 0.3, (10, 70, -40)),
    ("IcePiece09", Vector((4.6, -11.5, 17.0)), 0.26, (-50, 10, 80)),
]
used = set()
for name, at, size, spin in shard_spots:
    obj = ice.get(name)
    if not obj:
        continue
    used.add(name)
    for old in list(obj.users_collection):
        old.objects.unlink(obj)
    coll("FM_Shards").objects.link(obj)
    obj.data.materials.clear()
    obj.data.materials.append(ICE_SOLID)
    # (a piece's mesh sits where it was cut from the block: centre it on its own middle first)
    mid = sum((v.co for v in obj.data.vertices), Vector()) / len(obj.data.vertices)
    obj.data.transform(Matrix.Translation(-mid))
    obj.location = BLOCK_AT + at
    obj.scale = (size,) * 3
    obj.rotation_euler = Euler(tuple(math.radians(a) for a in spin))
for p in pieces:
    if p.name.split(".")[0] not in used:
        bpy.data.objects.remove(p, do_unlink=True)

# the hammer waits for the avatar's hand (below); hidden until then
for o in coll("FM_Tool").objects:
    o.hide_render = o.hide_viewport = True

# the snowy ground, the world dressing's snow mounds and the game's pines behind
gc = coll("FM_Ground")
clear(gc)
SNOW_MAT, n, l = node_mat("FM_Snow")
b = n.new("ShaderNodeBsdfPrincipled")
b.inputs["Base Color"].default_value = (*SNOW, 1)
b.inputs["Roughness"].default_value = 0.55
b.inputs["Subsurface Weight"].default_value = 0.15
l.new(b.outputs[0], out_node(n).inputs["Surface"])
bpy.ops.mesh.primitive_plane_add(size=600, location=(0, 120, 0))
ground = bpy.context.active_object
ground.name = "FM_GroundPlane"
for old in list(ground.users_collection):
    old.objects.unlink(ground)
gc.objects.link(ground)
ground.data.materials.append(SNOW_MAT)
mound = bpy.data.meshes.get("DressingMound")
if mound:
    for i, (at, size) in enumerate([((-16, 6, -0.3), (9, 6, 2.2)), ((15, 4, -0.4), (11, 7, 2.6)), ((2, -9, -0.5), (16, 5, 1.4)),
                                     ((-30, 40, -1), (30, 14, 5)), ((34, 46, -1), (34, 16, 6)), ((-6, 70, -2), (60, 20, 8))]):
        o = bpy.data.objects.new("FM_Mound%d" % i, mound)
        o.location, o.scale = at, (size[0] / 2, size[1] / 2, size[2] / 1.35)
        o.data.materials.clear()
        o.data.materials.append(SNOW_MAT)
        gc.objects.link(o)
pines = import_fbx(os.path.join(REPO, "store-assets", "scenery", "Pines.fbx"), "FM_Pines")
pine_spots = [(-34, 34, 1.0), (-22, 52, 1.3), (-46, 60, 1.5), (28, 40, 1.15), (44, 58, 1.5), (16, 70, 1.6), (-8, 84, 1.8), (58, 30, 1.2)]
# (each pine is three meshes, Short and Tall: copies of them, the imported ones hidden)
pc2 = coll("FM_Pines")
for name, obj in pines.items():
    obj.hide_render = obj.hide_viewport = True
for i, (x, y, size) in enumerate(pine_spots):
    kind = "Tall" if i % 2 == 0 else "Short"
    for part in ("Trunk", "Needles", "Snow"):
        src = pines.get("Pine%s%s" % (kind, part))
        if not src:
            continue
        o = bpy.data.objects.new("FM_Pine%d%s" % (i, part), src.data)
        o.location = (x, y, 0)
        o.scale = tuple(v * size for v in src.scale)
        o.rotation_euler = (src.rotation_euler.x, src.rotation_euler.y, i * 1.3)
        pc2.objects.link(o)

# the avatar: the default bacon hair with the game's Santa hat (exported from Studio: avatar_free_me.json), posed
# mid-swing with the Gold Hammer raised, at the left edge, turned to the block
ac = coll("FM_Avatar")
clear(ac)
AVATAR_JSON = os.path.join(PARTS, "avatar_free_me.json")
R2B = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # Roblox (x, y up, z back) to Blender (z up)


def roblox_matrix(c):
    x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = c
    return Matrix(((r00, r01, r02, x), (r10, r11, r12, y), (r20, r21, r22, z), (0, 0, 0, 1)))


def flat_mat(name, colour, rough=0.55):
    m, n, l = node_mat(name)
    b = n.new("ShaderNodeBsdfPrincipled")
    b.inputs["Base Color"].default_value = (*colour, 1)
    b.inputs["Roughness"].default_value = rough
    l.new(b.outputs[0], out_node(n).inputs["Surface"])
    return m


def srgb(c):
    return tuple(((v / 255) ** 2.2) for v in c)


JOINTS = [  # (parent, child, the rig attachment both carry)
    ("LowerTorso", "UpperTorso", "WaistRigAttachment"), ("UpperTorso", "Head", "NeckRigAttachment"),
    ("UpperTorso", "RightUpperArm", "RightShoulderRigAttachment"), ("RightUpperArm", "RightLowerArm", "RightElbowRigAttachment"),
    ("RightLowerArm", "RightHand", "RightWristRigAttachment"), ("UpperTorso", "LeftUpperArm", "LeftShoulderRigAttachment"),
    ("LeftUpperArm", "LeftLowerArm", "LeftElbowRigAttachment"), ("LeftLowerArm", "LeftHand", "LeftWristRigAttachment"),
    ("LowerTorso", "RightUpperLeg", "RightHipRigAttachment"), ("RightUpperLeg", "RightLowerLeg", "RightKneeRigAttachment"),
    ("RightLowerLeg", "RightFoot", "RightAnkleRigAttachment"), ("LowerTorso", "LeftUpperLeg", "LeftHipRigAttachment"),
    ("LeftUpperLeg", "LeftLowerLeg", "LeftKneeRigAttachment"), ("LeftLowerLeg", "LeftFoot", "LeftAnkleRigAttachment"),
]
if os.path.exists(AVATAR_JSON):
    data = json.load(open(AVATAR_JSON, encoding="utf-8"))
    root = bpy.data.objects.new("FM_AvatarRoot", None)
    ac.objects.link(root)
    objs, mats = {}, {}
    for part in data["Parts"]:
        name = part["Name"]
        mesh = bpy.data.meshes.new("FM_Av_" + name)
        sx, sy, sz = part["Size"]
        bm = bmesh.new()
        if part.get("Mesh"):
            v, f = part["Mesh"]["V"], part["Mesh"]["F"]
            verts = [bm.verts.new((v[i], -v[i + 2], v[i + 1])) for i in range(0, len(v), 3)]  # (Roblox x, y, z: Blender x, -z, y)
            for i in range(0, len(f), 3):
                try:
                    bm.faces.new((verts[f[i]], verts[f[i + 1]], verts[f[i + 2]]))
                except ValueError:
                    pass
        elif name.endswith("/Handle") and part.get("Special") or name.endswith("/Pompom") or name.startswith("Pal Hair"):
            # the hat's rim (an ellipsoid), its pompom (a ball) and the hair (Roblox won't open Pal Hair's mesh for
            # anyone but its owner: a brown cap of its size, the face cut out under the fringe)
            k = part.get("Special", {}).get("Scale", [1, 1, 1])
            bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=14, radius=0.5)
            for vert in bm.verts:
                vert.co = Vector((vert.co.x * sx * k[0], vert.co.y * sz * k[2], vert.co.z * sy * k[1]))
            if name.startswith("Pal Hair"):
                bmesh.ops.delete(bm, geom=[vert for vert in bm.verts if vert.co.y > sz * HAIR_FACE[0] and vert.co.z < sy * HAIR_FACE[1]], context="VERTS")
        elif "/Body" in name:  # the hat's body: cylinders along their x
            bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=0.5, radius2=0.5, depth=1)
            for vert in bm.verts:
                vert.co = Vector((vert.co.z * sx, vert.co.y * sz, vert.co.x * sy))
        else:
            bmesh.ops.create_cube(bm, size=1)
            for vert in bm.verts:
                vert.co = Vector((vert.co.x * sx, vert.co.y * sz, vert.co.z * sy))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(mesh)
        bm.free()
        smooth = "/" in name  # (the hat and hair round; the body meshes keep their own hard edges)
        for poly in mesh.polygons:
            poly.use_smooth = smooth
        colour = (HAIR_COLOUR if name.startswith("Pal Hair") else AVATAR_COLOURS.get(name, srgb(part["Colour"])))
        key = tuple(round(c, 3) for c in colour)
        mats[key] = mats.get(key) or flat_mat("FM_Av%d" % len(mats), colour)
        mesh.materials.append(mats[key])
        obj = bpy.data.objects.new("FM_Av_" + name, mesh)
        ac.objects.link(obj)
        obj.matrix_world = R2B @ roblox_matrix(part["CFrame"]) @ R2B.inverted()
        objs[name] = obj
    attach = {p["Name"]: p.get("Attachments", {}) for p in data["Parts"]}
    pivots = {}
    bpy.context.view_layer.update()
    # joints: an empty at each joint, the child part under it, so a pose is a turn of the empty
    for parent, child, at in JOINTS:
        if parent not in objs or child not in objs or at not in attach.get(parent, {}):
            continue
        world = objs[parent].matrix_world @ (R2B @ roblox_matrix(attach[parent][at]) @ R2B.inverted())
        pivot = bpy.data.objects.new("FM_Joint_" + child, None)
        ac.objects.link(pivot)
        pivot.matrix_world = Matrix.Translation(world.translation)
        pivots[child] = pivot
    bpy.context.view_layer.update()
    for parent, child, at in JOINTS:
        if child in pivots:
            pivot, obj = pivots[child], objs[child]
            keep = obj.matrix_world.copy()
            obj.parent = pivot
            obj.matrix_world = keep
            up = pivots.get(parent) and objs[parent] or objs[parent]
            keep = pivot.matrix_world.copy()
            pivot.parent = objs[parent]
            pivot.matrix_world = keep
    # accessories (hair, the Santa hat) ride on the head
    for name, obj in objs.items():
        if "/" in name and "Head" in objs:
            keep = obj.matrix_world.copy()
            obj.parent = objs["Head"]
            obj.matrix_world = keep
    keep = objs["LowerTorso"].matrix_world.copy()
    objs["LowerTorso"].parent = root
    objs["LowerTorso"].matrix_world = keep
    bpy.context.view_layer.update()
    # the pose: degrees about each joint's own axes (x: forward and back for the limbs: the avatar faces +y here)
    for child, angles in AVATAR_POSE.items():
        if child in pivots:
            pivots[child].rotation_euler = Euler(tuple(math.radians(a) for a in angles), "XYZ")
    # the face: the classic smile, drawn on (two eyes and a mouth on the head's front)
    if "Head" in objs:
        head = objs["Head"]
        face_mat = flat_mat("FM_AvFace", (0.02, 0.02, 0.02), 0.8)
        hx = max(abs(v.co.x) for v in head.data.vertices)
        hy = max(-v.co.y for v in head.data.vertices)  # (its front: Roblox -z, Blender +y... read below)
        front = max(v.co.y for v in head.data.vertices)
        for i, (x, z, w, h) in enumerate([(-0.17, 0.08, 0.09, 0.16), (0.17, 0.08, 0.09, 0.16)]):
            bpy.ops.mesh.primitive_cube_add(size=1)
            eye = bpy.context.active_object
            for old in list(eye.users_collection):
                old.objects.unlink(eye)
            ac.objects.link(eye)
            eye.name = "FM_AvEye%d" % i
            eye.scale = (w, 0.04, h)
            eye.data.materials.append(face_mat)
            eye.parent = head
            eye.location = (x, front + 0.005, z)
        bpy.ops.mesh.primitive_torus_add(major_radius=0.22, minor_radius=0.035, major_segments=24, minor_segments=6)
        mouth = bpy.context.active_object
        for old in list(mouth.users_collection):
            old.objects.unlink(mouth)
        ac.objects.link(mouth)
        mouth.name = "FM_AvMouth"
        bm = bmesh.new()
        bm.from_mesh(mouth.data)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y > -0.08], context="VERTS")  # (the lower arc: a smile)
        bm.to_mesh(mouth.data)
        bm.free()
        mouth.rotation_euler = (math.radians(90), 0, 0)
        mouth.data.materials.append(face_mat)
        mouth.parent = head
        mouth.location = (0, front + 0.01, -0.02)
    # the Gold Hammer in the right hand
    tool_objs = list(coll("FM_Tool").objects)
    if "RightHand" in objs:
        hand = objs["RightHand"]
        holder = bpy.data.objects.new("FM_ToolHold", None)
        ac.objects.link(holder)
        holder.parent = hand
        holder.location = HAMMER_IN_HAND
        holder.rotation_euler = Euler(tuple(math.radians(a) for a in HAMMER_TURN), "XYZ")
        holder.scale = (HAMMER_SCALE,) * 3
        for o in tool_objs:
            o.hide_render = o.hide_viewport = False
            o.parent = holder
            o.location = (0, 0, -HAMMER_GRIP)
            o.rotation_euler = (0, 0, 0)
            o.scale = (1, 1, 1)
    root.location = AVATAR_AT
    root.rotation_euler = (0, 0, math.radians(AVATAR_FACING))
    root.scale = (AVATAR_SCALE,) * 3
else:
    print("NO AVATAR: run tools/studio/export_avatar_parts.luau first (avatar_free_me.json)")

# lights: a bright sun, a cool rim on the block and pet from behind, warm light from inside the cracks
lc = coll("FM_Lights")
light("FM_Sun", "SUN", (0, 0, 50), 2.4, (1.0, 0.97, 0.92), aim=(14, 30, 0))
light("FM_RimLeft", "AREA", BLOCK_AT + Vector((-12, 14, 18)), 9000, (0.75, 0.9, 1.0), size=10, aim=BLOCK_AT + Vector((0, 0, 8)))
light("FM_RimRight", "AREA", BLOCK_AT + Vector((14, 12, 14)), 9000, (0.75, 0.9, 1.0), size=10, aim=BLOCK_AT + Vector((0, 0, 8)))
light("FM_Face", "SPOT", CAMERA_AT + Vector((-4, 10, 8)), 9000, (1.0, 0.97, 0.93), size=2, aim=BLOCK_AT + Vector((0, -4, 10)))
light("FM_Fill", "AREA", CAMERA_AT + Vector((0, 4, 6)), 2500, (0.9, 0.95, 1.0), size=20, aim=BLOCK_AT + Vector((0, 0, 8)))
light("FM_CrackGlow", "POINT", BLOCK_AT + Vector((3.5, 3.5, 11.0)), 7000, CRACK, size=2)  # (behind the pet: through the cracks, a warm rim on it)
light("FM_CrackGlow2", "POINT", BLOCK_AT + Vector((-3.5, 3.0, 5.0)), 5000, CRACK, size=2)

# camera
cam_data = bpy.data.cameras.get("FM_Camera") or bpy.data.cameras.new("FM_Camera")
cam = bpy.data.objects.get("FM_Camera") or bpy.data.objects.new("FM_Camera", cam_data)
if cam.name not in lc.objects:
    lc.objects.link(cam)
cam_data.lens = LENS
cam.location = CAMERA_AT
cam.rotation_euler = (CAMERA_LOOK - CAMERA_AT).to_track_quat("-Z", "Y").to_euler()
sc.camera = cam

# render
r = sc.render
r.engine = "BLENDER_EEVEE"
r.resolution_x, r.resolution_y = (960, 540) if QUICK else (1920, 1080)
r.resolution_percentage = 100
r.film_transparent = False
sc.eevee.taa_render_samples = 16 if QUICK else 128
try:
    sc.eevee.use_raytracing = True
except AttributeError:
    pass
sc.view_settings.view_transform = "Standard"
sc.view_settings.look = "None"
sc.view_settings.exposure = -0.15
r.filepath = RENDER_TO

# a soft glow round the cracks only: the emission pass (the cracks; the ice's faint glow is under the threshold)
# bloomed and added over the picture (a bloom on the whole picture hazed the bright snow)
tree = bpy.data.node_groups.get("FM_Comp") or bpy.data.node_groups.new("FM_Comp", "CompositorNodeTree")
tree.nodes.clear()
for item in list(tree.interface.items_tree):
    tree.interface.remove(item)
tree.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
layers = tree.nodes.new("CompositorNodeRLayers")
layers.scene = sc
glare = tree.nodes.new("CompositorNodeGlare")
glare.inputs["Type"].default_value = "Bloom"
glare.inputs["Quality"].default_value = "High"
glare.inputs["Threshold"].default_value = BLOOM_THRESHOLD
glare.inputs["Strength"].default_value = BLOOM_STRENGTH * (1 if QUICK else BLOOM_FULL)
glare.inputs["Size"].default_value = BLOOM_SIZE
sc.view_layers[0].use_pass_emit = True
tree.links.new(layers.outputs["Emission"], glare.inputs["Image"])
add = tree.nodes.new("ShaderNodeMix")
add.data_type = "RGBA"
add.blend_type = "ADD"
add.inputs["Factor"].default_value = 1.0
tree.links.new(layers.outputs["Image"], add.inputs["A"])
tree.links.new(glare.outputs["Glare"], add.inputs["B"])
tree.links.new(add.outputs["Result"], tree.nodes.new("NodeGroupOutput").inputs[0])
sc.compositing_node_group = tree
print("STAGED")
