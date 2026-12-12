# stage_free_me.py - the "Free me!" store thumbnail (thumb_free_me.png, second pass), a Blender render of the game's own
# assets: the uploaded ice block kit (store-assets/ice-block/IceBlockKit.fbx, the Blue Ice atlas, its snow cap), the
# Snow Bunny exactly as built for the game (store-assets/creatures/SnowBunny/SnowBunny.blend, the voxel rig the game's
# PetBuild data comes from; PET picks another), the snowy pines (store-assets/scenery/Pines.fbx) and the world dressing's
# snow mound (DressingMound). The avatar isn't here: he is shot in Studio from Roblox's own default items
# (stage_free_me_avatar.py) and laid over the left edge by compose_free_me.py. Drawn here for the picture only: thin
# gold-white cracks branching from where his hammer strikes (the block's front-left), warm light spilling from them,
# and chunky ice shards flying off the impact.
# Run in the live Blender through the Blender MCP (a scene of its own, "FreeMe"; the file's other scenes untouched):
#   REPO = r"...RescuePetsFromTheIce"; QUICK = True; exec(open(REPO + r"\store-assets\launch\thumb_parts\stage_free_me.py").read())
# QUICK renders 960x540 to the scratch path RENDER_TO; otherwise 1920x1080 to thumb_parts/free_me_raw.png
# (compose_free_me.py grades it, adds the avatar and saves the final PNG and its previews).
import bpy, bmesh, json, math, os, random
from mathutils import Vector, Euler, Matrix

if "REPO" not in globals():
    REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
QUICK = globals().get("QUICK", True)
RENDER_TO = globals().get("RENDER_TO") if QUICK else None
RENDER_TO = RENDER_TO or os.path.join(REPO, "store-assets", "launch", "thumb_parts", "_free_me_test.png" if QUICK else "free_me_raw.png")
PARTS = os.path.join(REPO, "store-assets", "launch", "thumb_parts")

# ---------- the look (every number for the picture) ----------
SKY_TOP, SKY_MID, SKY_HORIZON = (0.01, 0.07, 0.36), (0.07, 0.30, 0.82), (1.00, 0.66, 0.42)  # deep blue over a warm low band
SKY_BAND = (0.0, 0.10, 0.55)         # the view heights (z) of the warm band, the blue's start and the deep top
SNOW = (0.80, 0.88, 1.00)
CRACK = (1.00, 0.80, 0.46)           # the cracks' core: gold-white (the Standard view clips it toward white)
CRACK_STRENGTH = 2.0  # (green and red clip, blue just under: a gold-white core; the halo and bloom carry the gold)
HALO, HALO_STRENGTH, HALO_ALPHA, HALO_WIDTH = (1.00, 0.36, 0.04), 1.5, 0.45, 4.0  # the soft gold glow round each crack
CRACK_WIDTH = 0.06                  # studs: a main crack's radius at its start (its branches thinner, every crack tapering)
CRACK_GLOW = (1.00, 0.56, 0.20)      # the warm light the cracks spill on the ice and the bunny
ICE_TINT = (0.20, 0.55, 1.00)
BLOCK_AT = Vector((5.0, 0.0, 0.0))   # the block's ground middle (studs)
PET = globals().get("PET", "SnowBunny")  # the creature (its build in store-assets/creatures/<PET>/<PET>.blend)
PET_SCALE = 8.3                      # bigger than the block holds in the game: it fills the block's front
PET_TILT = {"SealPup": 34.0}.get(PET, 4.0)  # degrees its head is raised
PET_TURN = -12.0                     # degrees about the vertical (its face towards the camera)
PET_OFFSET = Vector((0.3, 0.0, 0.5))  # from the block's ground middle (y: set so its face touches the front)
PET_GAP = 0.3                        # studs between its face and the ice's front face
FACE_CLEAR = (3.4, 2.7, 0.0)         # the cracks stop at this oval round its face: half width, half height, raised by
FACE_CLEAR_ICE = (2.2, 5.5)          # the shell turns clear from this far from its face (studs) to this far
IMPACTS = [  # where the hammer strikes: (face, across, up as a share of the height, main cracks, their length)
    ("front", 0.7, 0.62, 4, 7.5),    # (front: studs in from the left edge; left: studs back from the front edge)
    ("front", 0.35, 0.32, 3, 6.0),
    ("left", 0.9, 0.5, 3, 3.5),
]
SEED = 11
CAMERA_AT, CAMERA_LOOK = Vector((-1.5, -44.0, 7.0)), Vector((0.9, 0.0, 9.0))
LENS = 50
SUN_FROM, SUN_COLOUR, SUN_ENERGY = Vector((60, -26, 22)), (1.00, 0.74, 0.50), 3.4  # a warm, low late-afternoon sun
BLOOM_THRESHOLD, BLOOM_STRENGTH, BLOOM_SIZE = 0.5, 1.6, 0.84  # (only the cracks are over the threshold)
BLOOM_FULL = 0.5  # the full-size render's share of the strength (the glare adds up stronger at 1920x1080)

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


def ice_mat(name, clarity, clear_at=None):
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
    bsdf.inputs["Emission Strength"].default_value = 0.16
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
    alpha = mult.outputs[0]
    if clear_at is not None:  # (clear round the pet's face: its distance from the empty, in studs)
        coord = nodes.new("ShaderNodeTexCoord")
        coord.object = clear_at
        far = nodes.new("ShaderNodeVectorMath")
        far.operation = "LENGTH"
        links.new(coord.outputs["Object"], far.inputs[0])
        fade = nodes.new("ShaderNodeMapRange")
        fade.inputs["From Min"].default_value = FACE_CLEAR_ICE[0]
        fade.inputs["From Max"].default_value = FACE_CLEAR_ICE[1]
        fade.inputs["To Min"].default_value = 0.18
        fade.inputs["To Max"].default_value = 1.0
        links.new(far.outputs["Value"], fade.inputs["Value"])
        clear = nodes.new("ShaderNodeMath")
        clear.operation = "MULTIPLY"
        links.new(alpha, clear.inputs[0])
        links.new(fade.outputs["Result"], clear.inputs[1])
        alpha = clear.outputs[0]
    links.new(alpha, bsdf.inputs["Alpha"])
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
    ramp = nodes.new("ShaderNodeValToRGB")
    els = ramp.color_ramp.elements
    els[0].position, els[0].color = 0.5 + SKY_BAND[0] / 2, (*SKY_HORIZON, 1)
    els[1].position, els[1].color = 0.5 + SKY_BAND[2] / 2, (*SKY_TOP, 1)
    mid = els.new(0.5 + SKY_BAND[1] / 2)
    mid.color = (*SKY_MID, 1)
    half = nodes.new("ShaderNodeMapRange")  # (z from -1..1 to 0..1)
    half.inputs["From Min"].default_value = -1.0
    links.new(sep2.outputs["Z"], half.inputs["Value"])
    links.new(half.outputs["Result"], ramp.inputs["Fac"])
    bg = nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 1.0
    links.new(ramp.outputs["Color"], bg.inputs["Color"])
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
for name in ("FM_Ice", "FM_Pet", "FM_Lights", "FM_Ground", "FM_Shards", "FM_Cracks"):
    coll(name)
for name in ("FM_Avatar", "FM_Tool"):  # (the first pass's avatar and hammer: the avatar is Studio's now)
    old = bpy.data.collections.get(name)
    if old:
        for o in list(old.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.collections.remove(old)
rnd = random.Random(SEED)

# the ice block: the shell, its snow cap and icicles, its bubbles (the cracks are drawn below, from the impacts)
ice = import_fbx(os.path.join(REPO, "store-assets", "ice-block", "IceBlockKit.fbx"), "FM_Ice")
FACE_AT = bpy.data.objects.get("FM_FaceAt") or bpy.data.objects.new("FM_FaceAt", None)
if FACE_AT.name not in coll("FM_Pet").objects:
    coll("FM_Pet").objects.link(FACE_AT)
ICE = ice_mat("FM_IceShell", clarity=0.8, clear_at=FACE_AT)
ICE_SOLID = ice_mat("FM_IceSolid", clarity=0.25)
CRACK_MAT = emission_mat("FM_Crack", CRACK, CRACK_STRENGTH)
keep = {"IceShell": ICE, "IceV1Snow": None, "IceV1Crystals": ICE_SOLID, "IceV1Inner": ICE}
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


# the pet, exactly as built for the game (its rig at rest), big in the block, its face pressed against the front
pc = coll("FM_Pet")
for o in list(pc.objects):
    if o is not FACE_AT:
        bpy.data.objects.remove(o, do_unlink=True)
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

# its face: where the shell clears and the cracks stop
bone = rig.data.bones["head"]
head = rig.matrix_world @ ((bone.head_local + bone.tail_local) / 2)  # (the middle of its head)
FACE_AT.location = Vector((head.x, shell_front, head.z + FACE_CLEAR[2]))
shell = ice["IceShell"]
xs = [(shell.matrix_world @ v.co).x for v in shell.data.vertices]
zs = [(shell.matrix_world @ v.co).z for v in shell.data.vertices]
X0, X1, Z0, Z1 = min(xs), max(xs), min(zs), max(zs)
print("block", round(X0, 2), round(X1, 2), "front", round(shell_front, 2), "height", round(Z0, 2), round(Z1, 2), "face", tuple(round(v, 2) for v in head))

# the cracks: thin glowing lines branching from each impact across the face it struck, tapering, never across the
# pet's face; each a curve of tapering radius (the bloom below gives each its soft glow)
cc = coll("FM_Cracks")
clear(cc)
for c in list(bpy.data.curves):
    if c.name.startswith("FM_Crack") and c.users == 0:
        bpy.data.curves.remove(c)
MARGIN = 0.5


def on_face(face, u, v):
    """A point of a face (front: u = x, v = z; left: u = y going back, v = z) in the world, a hair outside the ice."""
    if face == "front":
        return Vector((u, shell_front - 0.04, v))
    return Vector((X0 - 0.04, shell_front + u, v))


def allowed(face, u, v):
    if v < Z0 + MARGIN or v > Z1 - 1.4:  # (not into the snow cap's lip)
        return False
    if face == "front":
        if u < X0 + 0.15 or u > X1 - MARGIN:
            return False
        dx, dz = (u - FACE_AT.location.x) / FACE_CLEAR[0], (v - FACE_AT.location.z) / FACE_CLEAR[1]
        return dx * dx + dz * dz > 1.0
    return 0.15 < u < (-shell_front * 2) - MARGIN


lines = []


def grow(face, u, v, angle, length, width, depth):
    pts, widths = [(u, v)], [width]
    walked = 0.0
    while walked < length:
        step = rnd.uniform(0.45, 0.9)
        angle += rnd.uniform(-0.38, 0.38)
        nu, nv = u + math.cos(angle) * step, v + math.sin(angle) * step
        if not allowed(face, nu, nv):
            break
        u, v = nu, nv
        walked += step
        pts.append((u, v))
        widths.append(width * max(0.22, 1 - 0.8 * walked / length))
        if depth < 3 and rnd.random() < 0.26:
            grow(face, u, v, angle + rnd.choice((-1, 1)) * rnd.uniform(0.45, 1.0), (length - walked) * rnd.uniform(0.35, 0.7),
                 widths[-1] * 0.75, depth + 1)
    if len(pts) > 1:
        lines.append((face, pts, widths))


impact_points = []
for face, across, up, count, length in IMPACTS:
    v0 = Z0 + (Z1 - Z0) * up
    u0 = X0 + across if face == "front" else across
    impact_points.append(on_face(face, u0, v0))
    for i in range(count):  # the main cracks, fanned away from the edge it was struck near
        base = -1.5 + 3.0 * (i + rnd.uniform(0.3, 0.7)) / count
        grow(face, u0, v0, base, length * rnd.uniform(0.6, 1.15), CRACK_WIDTH, 0)
    for i in range(4):  # the star round the strike
        grow(face, u0, v0, rnd.uniform(0, math.tau), rnd.uniform(0.5, 1.2), CRACK_WIDTH * 0.8, 2)

curve = bpy.data.curves.new("FM_CrackLines", "CURVE")
curve.dimensions = "3D"
curve.bevel_depth = 1.0
curve.bevel_resolution = 1
curve.use_fill_caps = True
for face, pts, widths in lines:
    sp = curve.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for point, (u, v), w in zip(sp.points, pts, widths):
        point.co = (*on_face(face, u, v), 1)
        point.radius = w
crack_obj = bpy.data.objects.new("FM_CrackLines", curve)
crack_obj.data.materials.append(CRACK_MAT)
cc.objects.link(crack_obj)
# the halo: the same lines HALO_WIDTH times wider, a faint see-through gold glow (over it the bloom softens it further)
HALO_MAT, n, l = node_mat("FM_CrackHalo")
e = n.new("ShaderNodeEmission")
e.inputs["Color"].default_value = (*HALO, 1)
e.inputs["Strength"].default_value = HALO_STRENGTH
t = n.new("ShaderNodeBsdfTransparent")
mix = n.new("ShaderNodeMixShader")
mix.inputs["Fac"].default_value = HALO_ALPHA
l.new(t.outputs[0], mix.inputs[1])
l.new(e.outputs[0], mix.inputs[2])
l.new(mix.outputs[0], out_node(n).inputs["Surface"])
HALO_MAT.surface_render_method = "BLENDED"
halo_curve = curve.copy()
halo_curve.name = "FM_CrackHaloLines"
halo_curve.bevel_depth = HALO_WIDTH
halo_curve.materials.clear()
halo_curve.materials.append(HALO_MAT)
halo_obj = bpy.data.objects.new("FM_CrackHalo", halo_curve)
cc.objects.link(halo_obj)
print("cracks", len(lines))

# chunky shards flying off the strikes: convex lumps of ice, faceted so their faces catch the sun and the crack light
sc_ = coll("FM_Shards")
clear(sc_)
SHARD, n, l = node_mat("FM_Shard")
b = n.new("ShaderNodeBsdfPrincipled")
b.inputs["Base Color"].default_value = (0.55, 0.80, 1.00, 1)
b.inputs["Roughness"].default_value = 0.06
b.inputs["Specular IOR Level"].default_value = 1.0
b.inputs["Coat Weight"].default_value = 0.6
b.inputs["Alpha"].default_value = 0.88
edge = n.new("ShaderNodeLayerWeight")
edge.inputs["Blend"].default_value = 0.3
glow = n.new("ShaderNodeMapRange")
glow.inputs["To Min"].default_value = 0.08
glow.inputs["To Max"].default_value = 0.9
l.new(edge.outputs["Fresnel"], glow.inputs["Value"])
l.new(glow.outputs["Result"], b.inputs["Emission Strength"])
b.inputs["Emission Color"].default_value = (0.75, 0.90, 1.00, 1)
l.new(b.outputs[0], out_node(n).inputs["Surface"])
SHARD.surface_render_method = "BLENDED"
SHARD_SPOTS = [  # (which impact, offset from it, size, its spin seed)
    (0, Vector((-1.4, -2.6, 2.6)), 0.95, 1), (0, Vector((-3.2, -4.6, 4.4)), 0.7, 2), (0, Vector((0.6, -3.6, 4.0)), 0.55, 3),
    (0, Vector((-2.6, -1.8, -1.9)), 0.6, 4), (1, Vector((-1.8, -3.0, -1.6)), 0.65, 5), (1, Vector((-0.6, -5.0, 1.0)), 0.42, 6),
    (0, Vector((-4.6, -6.2, 1.4)), 0.38, 7), (2, Vector((-2.4, -1.0, 2.8)), 0.5, 8), (0, Vector((1.6, -6.4, 5.6)), 0.32, 9),
]
for i, (which, offset, size, seed) in enumerate(SHARD_SPOTS):
    r2 = random.Random(seed * 97)
    bm = bmesh.new()
    stretch = Vector((r2.uniform(1.1, 1.7), r2.uniform(0.6, 0.9), r2.uniform(0.8, 1.2)))
    for _ in range(16):
        d = Vector((r2.gauss(0, 1), r2.gauss(0, 1), r2.gauss(0, 1))).normalized() * r2.uniform(0.75, 1.0)
        bm.verts.new(Vector((d.x * stretch.x, d.y * stretch.y, d.z * stretch.z)) * size)
    hull = bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.delete(bm, geom=[g for g in hull["geom_interior"] if isinstance(g, bmesh.types.BMVert)], context="VERTS")
    mesh = bpy.data.meshes.new("FM_Shard%d" % i)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("FM_Shard%d" % i, mesh)
    obj.data.materials.append(SHARD)
    obj.location = impact_points[which] + offset
    obj.rotation_euler = Euler((r2.uniform(0, 6.3), r2.uniform(0, 6.3), r2.uniform(0, 6.3)))
    bev = obj.modifiers.new("Bevel", "BEVEL")
    bev.width, bev.segments = 0.035 * size / 0.6, 1
    sc_.objects.link(obj)
for p in pieces:  # (the kit's flat pre-cut pieces: not used)
    bpy.data.objects.remove(p, do_unlink=True)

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

# lights: a warm, low late-afternoon sun from the right, a cool sky fill and rim on the ice, warm light from the cracks
lc = coll("FM_Lights")
for o in list(lc.objects):
    if o.name.startswith("FM_") and o.type == "LIGHT":
        bpy.data.objects.remove(o, do_unlink=True)
light("FM_Sun", "SUN", SUN_FROM, SUN_ENERGY, SUN_COLOUR, aim=(0, 0, 0))
light("FM_SunRim", "AREA", BLOCK_AT + Vector((16, 12, 16)), 9000, (1.0, 0.72, 0.46), size=10, aim=BLOCK_AT + Vector((0, 0, 9)))
light("FM_RimLeft", "AREA", BLOCK_AT + Vector((-14, 14, 18)), 7000, (0.62, 0.80, 1.0), size=10, aim=BLOCK_AT + Vector((0, 0, 8)))
light("FM_Fill", "AREA", CAMERA_AT + Vector((-6, 4, 6)), 2600, (0.70, 0.82, 1.0), size=20, aim=BLOCK_AT + Vector((0, 0, 8)))
for i, at in enumerate(impact_points):  # (just inside the ice behind each strike: the warm spill)
    inward = Vector((0, 1.2, 0)) if IMPACTS[i][0] == "front" else Vector((1.2, 0.6, 0))
    light("FM_Crack%d" % i, "POINT", at + inward, 260 if i == 0 else 160, CRACK_GLOW, size=0.8)
light("FM_FaceWarm", "POINT", FACE_AT.location + Vector((-2.6, -1.4, 0.2)), 900, CRACK_GLOW, size=1.5)  # (the crack light on its face)
light("FM_FaceKey", "SPOT", CAMERA_AT + Vector((4, 12, 8)), 6000, (1.0, 0.88, 0.74), size=2, aim=FACE_AT.location)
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
