"""render_icons.py - the 3D half of the store and game icons (headless Blender, EEVEE).

Renders each icon's subject on a transparent background at 1024x1024, in one or more layers (back to
front), for tools/icons/compose_icons.py to put on a background with outlines, glows, sparkles and text.
Usually run through compose_icons.py (--render), which calls Blender for you:

    python tools/icons/compose_icons.py --render                 # everything
    python tools/icons/compose_icons.py --render VIP LuckyIce    # some icons

By hand (Blender 5.x; the newest under C:\\Program Files\\Blender Foundation\\):
    blender -b --factory-startup --python tools/icons/render_icons.py -- picks  <work dir>
    blender -b --factory-startup --python tools/icons/render_icons.py -- render <work dir> <IconName>
    blender -b --factory-startup --python tools/icons/render_icons.py -- ui     <work dir> <Key>
    blender -b --factory-startup --python tools/icons/render_icons.py -- tools  <work dir>

  picks   builds the six ice pick tiers from tools/blender/tools_ice_picks.py (its geometry, nothing is
          written to store-assets/tools/) into <work>/picks.blend, which the icon scenes append from.
  tools   builds the tools (18 + the exclusive 19-20) from tools/blender/tools_tiers.py (its geometry, nothing is written to
          store-assets/tools/) into <work>/tools.blend and their head points into <work>/tools.json (the UI
          icons Tool1-Tool20 append from it).
  render  renders one icon into <work>/<IconName>/: <layer>.png per layer and meta.json (the layer order
          plus a few projected 2D points, e.g. the pick's pivot for the motion arcs).
  ui      the same for one in-game UI icon (compose_icons.py --ui) into <work>/ui/<Key>/.

What it uses: the game's own creature models (store-assets/creatures/<Id>/<Id>.blend, posed with their
own Idle/Cheer clips), the pick tiers, and two simple props made here: the ice block (a bevelled
translucent cube with crack lines, a frosted top, an optional rarity glow and a dark creature silhouette
inside) and the crystal (a faceted neon-cyan gem). Nothing is uploaded anywhere.
Axes as in the pet files: metres, Z up, the pets face -Y; the camera sits on the -Y side.
"""
import bpy, bmesh, math, os, sys, random, json
import numpy as np
from mathutils import Vector, Matrix, Euler
from bpy_extras.object_utils import world_to_camera_view

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
CREATURES = os.path.join(REPO, 'store-assets', 'creatures')
STUD_PNG = os.path.join(REPO, 'tools', 'pets', 'voxel', 'roblox_square_studs.png')
RES = 1024

argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
MODE = argv[0] if argv else 'render'
WORK = os.path.abspath(argv[1]) if len(argv) > 1 else os.path.join(REPO, 'tmp', 'icons')
NAMES = argv[2:]

# the Cheer frame each pet's own preview uses (tools/pets/creatures/<Id>.py, PREVIEW shots)
CHEER = {'ArcticFoxKit': 18, 'AuroraFox': 15, 'CrystalStag': 16, 'FrostDragonHatchling': 20, 'FrostMouse': 19,
         'FrostTurtle': 16, 'GlacierOtter': 10, 'IceHedgehog': 18, 'IceWolfPup': 16, 'MiniYeti': 17, 'PenguinChick': 17,
         'PolarBearCub': 17, 'PuffinPal': 17, 'SealPup': 13, 'SnowBunny': 21, 'SnowPhoenix': 19, 'SnowyOwlet': 18,
         'SpiritWhale': 14, 'NarwhalCalf': 24, 'SnowLeopardCub': 17, 'MammothCalf': 18, 'FrostGriffin': 18}
CRYSTAL = (120, 230, 255)          # the in-game crystal colour
GOLD = (255, 196, 60)


def lin(c):
    """sRGB 0-255 (or hex) -> linear RGBA"""
    if isinstance(c, str):
        c = [int(c[i:i + 2], 16) for i in (0, 2, 4)]
    return tuple(((x / 255 + 0.055) / 1.055) ** 2.4 if x / 255 > 0.04045 else x / 255 / 12.92 for x in c) + (1.0,)


def direction(yaw, pitch):
    """unit vector from the target toward a camera/light at this yaw (0 = in front, -Y) and pitch (degrees)"""
    y, p = math.radians(yaw), math.radians(pitch)
    return Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p)))


# ---------------------------------------------------------------- the ice picks (mode "picks")

def build_picks():
    src = open(os.path.join(REPO, 'tools', 'blender', 'tools_ice_picks.py'), encoding='utf-8').read()
    src = src.replace('\nbuild_picks()\n', '\n')          # use its geometry; don't write its sheet / fbx
    g = {'REPO': REPO, '__name__': 'tools_ice_picks', '__file__': os.path.join(REPO, 'tools', 'blender', 'tools_ice_picks.py')}
    exec(compile(src, 'tools_ice_picks.py', 'exec'), g)
    g['SCENE_NAME'] = 'B_IcePicks'
    scene = g['fresh_scene']()
    image = bpy.data.images.get('BuildingPalette') or bpy.data.images.load(os.path.join(REPO, 'assets', 'textures', 'BuildingPalette.png'))
    g['MATERIALS'] = g['palette_materials'](image)
    for tier in range(1, 7):
        g['Q'].update({'round': 1.0, 'minor': 1.0, 'corner': 2, 'edge': 2, 'bevel': 2, 'tiny': 0.6})
        b = g['Builder']('IcePickT%d' % tier, g['coll_in'](scene, 'Pick %d' % tier))
        g['pick'](b, tier)
        b.finish()
    image.pack()
    os.makedirs(WORK, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(WORK, 'picks.blend'))


def build_tools():
    src = open(os.path.join(REPO, 'tools', 'blender', 'tools_tiers.py'), encoding='utf-8').read()
    src = src.replace('\nbuild_tools()\n', '\n')          # use its geometry; don't write its sheets / fbx
    g = {'REPO': REPO, '__name__': 'tools_tiers', '__file__': os.path.join(REPO, 'tools', 'blender', 'tools_tiers.py')}
    exec(compile(src, 'tools_tiers.py', 'exec'), g)
    g['SCENE_NAME'] = 'B_Tools'
    scene = g['fresh_scene']()
    image = bpy.data.images.get('BuildingPalette') or bpy.data.images.load(os.path.join(REPO, 'assets', 'textures', 'BuildingPalette.png'))
    g['MATERIALS'] = g['palette_materials'](image)
    heads = {}
    for tier, look in sorted(g['TOOLS'].items()):
        g['Q'].update({'round': 1.0, 'minor': 1.0, 'corner': 2, 'edge': 2, 'bevel': 2, 'tiny': 0.6})
        b = g['Builder']('ToolT%d' % tier, g['coll_in'](scene, 'Tool %d' % tier))
        atts = g['BUILD'][tier](b, tier, g['SIZE'][tier])
        b.finish()
        a, z = atts['TrailA'].translation, atts['TrailB'].translation
        heads[tier] = list((a + z) / 2)     # the middle of the striking part: the icon's glow sits behind it
    image.pack()
    os.makedirs(WORK, exist_ok=True)
    json.dump(heads, open(os.path.join(WORK, 'tools.json'), 'w'))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(WORK, 'tools.blend'))


# ---------------------------------------------------------------- scene

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    for e in ('BLENDER_EEVEE', 'BLENDER_EEVEE_NEXT'):
        try:
            sc.render.engine = e
            break
        except TypeError:
            pass
    sc.render.resolution_x = sc.render.resolution_y = RES
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.view_settings.view_transform = 'Standard'
    sc.eevee.taa_render_samples = 96
    w = bpy.data.worlds.new('W')
    sc.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == 'BACKGROUND')
    bg.inputs['Color'].default_value = (0.62, 0.74, 0.95, 1)
    bg.inputs['Strength'].default_value = 0.85
    return sc


def lights(yaw, key=3.6, rim=4.5, fill=1.3):
    """key from above the camera's left, a strong rim from behind, a soft fill from the right"""
    for name, (dy, dp), energy, color in (('Key', (-35, 48), key, (1.0, 0.98, 0.94)),
                                          ('Rim', (165, 38), rim, (0.85, 0.95, 1.0)),
                                          ('Fill', (70, 12), fill, (0.9, 0.95, 1.0))):
        L = bpy.data.objects.new(name, bpy.data.lights.new(name, 'SUN'))
        bpy.context.scene.collection.objects.link(L)
        L.data.energy, L.data.color = energy, color
        L.data.angle = math.radians(8)
        L.rotation_euler = (-direction(yaw + dy, dp)).to_track_quat('-Z', 'Y').to_euler()


def link(ob):
    bpy.context.scene.collection.objects.link(ob)
    return ob


def world_points(objs):
    deps = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in objs:
        if o.type != 'MESH' or o.hide_render:
            continue
        oe = o.evaluated_get(deps)
        me = oe.to_mesh()
        M = oe.matrix_world.copy()
        pts += [M @ v.co for v in me.vertices]
        oe.to_mesh_clear()
    return pts


# ---------------------------------------------------------------- creatures

_templates = {}


def creature_template(name):
    if name not in _templates:
        path = os.path.join(CREATURES, name, name + '.blend')
        with bpy.data.libraries.load(path, link=False) as (src, dst):
            act_names = [str(n) for n in src.actions]
            dst.objects = [n for n in src.objects if n in (name, name + 'Rig')]
            dst.actions = list(act_names)
        rig = next(o for o in dst.objects if o.type == 'ARMATURE')
        mesh = next(o for o in dst.objects if o.type == 'MESH')
        acts = {n.split('_', 1)[1]: a for n, a in zip(act_names, dst.actions)}
        for img in bpy.data.images:
            if 'roblox_square_studs' in img.name.lower() and os.path.exists(STUD_PNG):
                img.filepath = STUD_PNG
                img.reload()
        _templates[name] = (rig, mesh, acts)
    return _templates[name]


_silhouette = None


def silhouette_material():
    global _silhouette
    if _silhouette is None:
        m = bpy.data.materials.new('Silhouette')     # flat dark navy, unlit, like the in-game silhouette
        m.use_nodes = True
        nt = m.node_tree
        for n in list(nt.nodes):
            if n.type == 'BSDF_PRINCIPLED':
                nt.nodes.remove(n)
        em = nt.nodes.new('ShaderNodeEmission')
        em.inputs['Color'].default_value = lin('121a30')
        em.inputs['Strength'].default_value = 1.0
        nt.links.new(em.outputs[0], next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL').inputs['Surface'])
        _silhouette = m
    return _silhouette


def add_pet(name, loc=(0, 0, 0), yaw=0.0, size=1.0, clip='Idle', frame=0, silhouette=False, tilt=(0.0, 0.0)):
    """A posed copy of a game creature. size = its biggest dimension (height or length), like the game's
    3-stud pets; the pet stands on loc (its own z = 0 is the ground)."""
    rig0, mesh0, acts = creature_template(name)
    rig = link(rig0.copy())
    ob = link(mesh0.copy())
    ob.parent = rig
    ob.matrix_parent_inverse = Matrix()
    ob.matrix_basis = Matrix()
    ob.modifiers['Armature'].object = rig
    rig.location, rig.rotation_euler, rig.scale = (0, 0, 0), (0, 0, 0), (1, 1, 1)
    if clip == 'Cheer' and frame is None:
        frame = CHEER.get(name, 18)
    rig.animation_data_create()
    act = acts[clip]
    rig.animation_data.action = act
    try:
        if rig.animation_data.action_slot is None and len(act.slots):
            rig.animation_data.action_slot = act.slots[0]
    except AttributeError:
        pass
    bpy.context.scene.frame_set(int(frame or 0))
    pose = {pb.name: pb.matrix_basis.copy() for pb in rig.pose.bones}
    rig.animation_data.action = None
    for pb in rig.pose.bones:
        pb.matrix_basis = pose[pb.name]
    bpy.context.view_layer.update()
    pts = world_points([ob])
    h = max(p.z for p in pts) - min(min(p.z for p in pts), 0.0)
    d = max(p.y for p in pts) - min(p.y for p in pts)
    s = size / max(h, d)
    rig.scale = (s, s, s)
    rig.rotation_euler = (math.radians(tilt[0]), math.radians(tilt[1]), math.radians(yaw))
    rig.location = loc
    if silhouette:
        ob.material_slots[0].link = 'OBJECT'
        ob.material_slots[0].material = silhouette_material()
    bpy.context.view_layer.update()
    return ob


# ---------------------------------------------------------------- the ice block

def crack_image(name, seed, amount=1.0, res=1024):
    """white branching crack lines on black (numpy), used as a mask on the ice faces"""
    rng = random.Random(seed)
    a = np.zeros((res, res), np.float32)
    yy, xx = np.mgrid[-8:9, -8:9]
    dist = np.sqrt(xx * xx + yy * yy)

    def stamp(x, y, w, v):
        x, y = int(x), int(y)
        if not (8 <= x < res - 8 and 8 <= y < res - 8):
            return
        disc = np.clip(w + 0.5 - dist, 0, 1) * v
        np.maximum(a[y - 8:y + 9, x - 8:x + 9], disc, out=a[y - 8:y + 9, x - 8:x + 9])

    def ray(x, y, ang, length, w, depth):
        travelled = 0.0
        while travelled < length and w > 0.8:
            step = rng.uniform(30, 70)
            ang += rng.uniform(-0.35, 0.35)
            nx, ny = x + math.cos(ang) * step, y + math.sin(ang) * step
            n = int(step / 1.5) + 1
            for i in range(n + 1):
                t = i / n
                px, py = x + (nx - x) * t, y + (ny - y) * t
                stamp(px, py, w + 2.2, 0.35)       # soft frosty edge
                stamp(px, py, w, 1.0)               # bright core
            x, y = nx, ny
            travelled += step
            w *= 0.9
            if depth < 1 and rng.random() < 0.22:
                ray(x, y, ang + rng.choice((-1, 1)) * rng.uniform(0.5, 1.0), length * 0.4, w * 0.75, depth + 1)

    centres = [(0.32, 0.3), (0.7, 0.68), (0.72, 0.25)][:1 + int(round(2 * amount))]
    for cx, cy in centres:
        x, y = (cx + rng.uniform(-0.06, 0.06)) * res, (cy + rng.uniform(-0.06, 0.06)) * res
        n = rng.randint(5, 6)
        for k in range(n):
            ray(x, y, k * math.tau / n + rng.uniform(-0.35, 0.35), res * rng.uniform(0.22, 0.42) * (0.6 + 0.5 * amount), 4.2, 0)
    img = bpy.data.images.new(name, res, res, alpha=True)
    img.colorspace_settings.name = 'Non-Color'      # before the pixels: changing it later reloads (blanks) the image
    px = np.ones((res, res, 4), np.float32)
    px[..., 0] = px[..., 1] = px[..., 2] = a
    img.pixels.foreach_set(px.ravel())
    img.pack()
    return img


def _rainbow_ramp(nt, fac_socket):
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    cols = ['ff4d6d', 'ffa43a', 'fff04a', '5dff7a', '3ff2ff', '5a7dff', 'c45cff', 'ff4d6d']
    el = ramp.color_ramp.elements
    el[0].position, el[0].color = 0.0, lin(cols[0])
    el[1].position, el[1].color = 1.0, lin(cols[-1])
    for i, c in enumerate(cols[1:-1], 1):
        e = el.new(i / (len(cols) - 1))
        e.color = lin(c)
    nt.links.new(fac_socket, ramp.inputs['Fac'])
    return ramp.outputs['Color']


def _math(nt, op, a, b=None, clamp=False):
    m = nt.nodes.new('ShaderNodeMath')
    m.operation = op
    m.use_clamp = clamp
    for i, v in enumerate((a, b)):
        if v is None:
            continue
        if isinstance(v, (int, float)):
            m.inputs[i].default_value = v
        else:
            nt.links.new(v, m.inputs[i])
    return m.outputs[0]


def ice_material(name, glow=None, glow_strength=0.35, cracks=0.6, seed=1, alpha=0.38, tint=(40, 160, 235),
                 inner=(25, 115, 225), inner_alpha=0.88):
    """translucent pale-blue ice: whiter, more opaque edges, a frosted top, white crack lines;
    glow = None, an (r, g, b) colour or 'rainbow' (tints the ice and makes it glow)"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    for attr, val in (('surface_render_method', 'DITHERED'), ('blend_method', 'HASHED')):
        try:
            setattr(m, attr, val)
            break
        except (AttributeError, TypeError):
            pass
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    P = next(n for n in N if n.type == 'BSDF_PRINCIPLED')
    tc = N.new('ShaderNodeTexCoord')
    lw = N.new('ShaderNodeLayerWeight')
    lw.inputs['Blend'].default_value = 0.25
    edge = lw.outputs['Facing']
    geo = N.new('ShaderNodeNewGeometry')
    sep = N.new('ShaderNodeSeparateXYZ')
    L.new(geo.outputs['Normal'], sep.inputs[0])
    frost = _math(nt, 'MULTIPLY', _math(nt, 'SUBTRACT', sep.outputs['Z'], 0.55, clamp=True), 2.4, clamp=True)
    noise = N.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 3.5
    L.new(tc.outputs['Object'], noise.inputs['Vector'])
    cloud = _math(nt, 'MULTIPLY', _math(nt, 'SUBTRACT', noise.outputs['Fac'], 0.47, clamp=True), 0.6)
    crack = 0.0
    if cracks > 0:
        tex = N.new('ShaderNodeTexImage')
        tex.image = crack_image(name + 'Cracks', seed, cracks)
        tex.projection = 'BOX'
        tex.projection_blend = 0.15
        L.new(tc.outputs['Generated'], tex.inputs['Vector'])
        crack = tex.outputs['Color']
    white = _math(nt, 'MAXIMUM', _math(nt, 'MAXIMUM', _math(nt, 'MULTIPLY', frost, 0.7), _math(nt, 'MULTIPLY', edge, 0.8)), cloud)
    if cracks > 0:
        white = _math(nt, 'MAXIMUM', white, crack)
    mix = N.new('ShaderNodeMix')
    mix.data_type = 'RGBA'
    mix.inputs[6].default_value = lin(tint)
    mix.inputs[7].default_value = lin((225, 250, 255))
    L.new(white, mix.inputs['Factor'])
    colour = mix.outputs[2]
    # the ice's colour comes mostly from emission (the scene's bright pet lighting would bleach it to white);
    # a dim diffuse keeps some shading between the faces
    dim = N.new('ShaderNodeVectorMath')
    dim.operation = 'SCALE'
    dim.inputs['Scale'].default_value = 0.16
    L.new(colour, dim.inputs[0])
    L.new(dim.outputs[0], P.inputs['Base Color'])
    a = _math(nt, 'ADD', _math(nt, 'ADD', alpha, _math(nt, 'MULTIPLY', edge, 0.7)), _math(nt, 'ADD', _math(nt, 'MULTIPLY', frost, 0.4), _math(nt, 'MULTIPLY', cloud, 0.4)), clamp=True)
    if cracks > 0:
        a = _math(nt, 'ADD', a, crack, clamp=True)
    # coverage is an explicit mix with a Transparent BSDF (Principled's own Alpha came out far too opaque)
    out = next(n for n in N if n.type == 'OUTPUT_MATERIAL')
    tr = N.new('ShaderNodeBsdfTransparent')
    ms = N.new('ShaderNodeMixShader')
    L.new(a, ms.inputs['Fac'])
    L.new(tr.outputs[0], ms.inputs[1])
    L.new(P.outputs[0], ms.inputs[2])
    L.new(ms.outputs[0], out.inputs['Surface'])
    P.inputs['Roughness'].default_value = 0.12
    for k, v in (('Coat Weight', 0.6), ('Specular IOR Level', 0.8)):
        if k in P.inputs:
            P.inputs[k].default_value = v
    # the inside walls (back faces) are a deeper, nearly opaque blue: through the near faces the block then
    # reads as blue ice (not the icon background), with the dark silhouette and the glow in front of them
    inner_col = N.new('ShaderNodeMix')
    inner_col.data_type = 'RGBA'
    inner_col.inputs[6].default_value = lin(inner)
    inner_col.inputs[7].default_value = lin((150, 220, 255))
    L.new(_math(nt, 'MULTIPLY', crack, 0.7) if cracks > 0 else _math(nt, 'MULTIPLY', cloud, 0.0), inner_col.inputs['Factor'])
    back = geo.outputs['Backfacing']

    def tinted(src, k):
        if not glow:
            return src
        gm = N.new('ShaderNodeMix')
        gm.data_type = 'RGBA'
        gm.inputs['Factor'].default_value = glow_strength * k
        L.new(src, gm.inputs[6])
        if glow == 'rainbow':
            sg = N.new('ShaderNodeSeparateXYZ')
            L.new(tc.outputs['Generated'], sg.inputs[0])
            fac = _math(nt, 'FRACT', _math(nt, 'ADD', _math(nt, 'MULTIPLY', sg.outputs['X'], 0.45), _math(nt, 'MULTIPLY', sg.outputs['Z'], 0.75)))
            L.new(_rainbow_ramp(nt, fac), gm.inputs[7])
        else:
            gm.inputs[7].default_value = lin(glow)
        return gm.outputs[2]

    emit = N.new('ShaderNodeMix')
    emit.data_type = 'RGBA'
    L.new(back, emit.inputs['Factor'])
    L.new(tinted(colour, 1.0), emit.inputs[6])
    L.new(tinted(inner_col.outputs[2], 0.8 if glow == 'rainbow' else 0.35), emit.inputs[7])
    L.new(emit.outputs[2], P.inputs['Emission Color'])
    L.new(emit.outputs[2], dim.inputs[0])
    P.inputs['Emission Strength'].default_value = 0.8
    a_mix = N.new('ShaderNodeMix')
    a_mix.data_type = 'FLOAT'
    L.new(back, a_mix.inputs['Factor'])
    L.new(a, a_mix.inputs[2])
    a_mix.inputs[3].default_value = inner_alpha
    L.new(a_mix.outputs[0], ms.inputs['Fac'])
    m.use_backface_culling = not inner_alpha
    return m


def glow_material(name, color, strength=4.0, falloff=1.2):
    """a soft glowing orb: bright in the middle, fading to nothing at its edges"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    for attr, val in (('surface_render_method', 'DITHERED'), ('blend_method', 'HASHED')):
        try:
            setattr(m, attr, val)
            break
        except (AttributeError, TypeError):
            pass
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    for n in list(N):
        if n.type == 'BSDF_PRINCIPLED':
            N.remove(n)
    out = next(n for n in N if n.type == 'OUTPUT_MATERIAL')
    em = N.new('ShaderNodeEmission')
    em.inputs['Strength'].default_value = strength
    tc = N.new('ShaderNodeTexCoord')
    sg = N.new('ShaderNodeSeparateXYZ')
    L.new(tc.outputs['Generated'], sg.inputs[0])
    gx = _math(nt, 'SUBTRACT', sg.outputs['X'], 0.5)
    gy = _math(nt, 'SUBTRACT', sg.outputs['Y'], 0.5)
    if color == 'rainbow':      # hue goes round the disc
        ang = _math(nt, 'ADD', _math(nt, 'DIVIDE', _math(nt, 'ARCTAN2', gy, gx), math.tau), 0.5)
        L.new(_rainbow_ramp(nt, ang), em.inputs['Color'])
    else:
        em.inputs['Color'].default_value = lin(color)
    dist = _math(nt, 'MULTIPLY', _math(nt, 'SQRT', _math(nt, 'ADD', _math(nt, 'MULTIPLY', gx, gx), _math(nt, 'MULTIPLY', gy, gy))), 2.0)
    centre = _math(nt, 'POWER', _math(nt, 'SUBTRACT', 1.0, dist, clamp=True), falloff)
    tr = N.new('ShaderNodeBsdfTransparent')
    mix = N.new('ShaderNodeMixShader')
    L.new(centre, mix.inputs['Fac'])
    L.new(tr.outputs[0], mix.inputs[1])
    L.new(em.outputs[0], mix.inputs[2])
    L.new(mix.outputs[0], out.inputs['Surface'])
    return m


def ice_block(loc=(0, 0, 0), size=(1.0, 1.0, 1.25), yaw=0.0, glow=None, glow_strength=0.35, cracks=0.6, seed=1,
              alpha=0.38, pet=None, pet_size=0.8, pet_yaw=-20, pet_clip='Idle', pet_frame=0, orb=None, orb_strength=4.0,
              view=(-25, 20), inner=(25, 115, 225), name='IceBlock'):
    """the in-game ice block: returns the list of its objects (cube, optional glow orb, optional silhouette)"""
    sx, sy, sz = size
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, sz / 2)) @ Matrix.Diagonal((sx, sy, sz, 1)))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    ob = link(bpy.data.objects.new(name, me))
    bev = ob.modifiers.new('Bevel', 'BEVEL')
    bev.width = 0.07 * min(sx, sy, sz)
    bev.segments = 3
    try:
        bev.harden_normals = True
    except AttributeError:
        pass
    me.materials.append(ice_material(name + 'Ice', glow, glow_strength, cracks, seed, alpha, inner=inner))
    ob.location = loc
    ob.rotation_euler = (0, 0, math.radians(yaw))
    made = [ob]
    centre = Vector(loc) + Vector((0, 0, sz * 0.5))
    if orb:     # the rarity glow: a soft glowing disc facing the camera, behind the silhouette
        d = direction(*view)
        bm = bmesh.new()
        r = max(sx, sz) * 0.5
        bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=r)
        me2 = bpy.data.meshes.new(name + 'Orb')
        bm.to_mesh(me2)
        bm.free()
        o = link(bpy.data.objects.new(name + 'Orb', me2))
        o.location = centre - d * (min(sx, sy) * 0.3)
        o.rotation_euler = d.to_track_quat('Z', 'Y').to_euler()
        me2.materials.append(glow_material(name + 'OrbGlow', orb, orb_strength))
        made.append(o)
    if pet:
        pet_ob = add_pet(pet, loc=(loc[0], loc[1], loc[2] + 0.06 * sz), yaw=yaw + pet_yaw, size=pet_size * min(sx, sz),
                         clip=pet_clip, frame=pet_frame, silhouette=True)
        # centre the silhouette in the block
        pts = world_points([pet_ob])
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        shift = centre - (lo + hi) / 2
        pet_ob.parent.location = Vector(pet_ob.parent.location) + shift
        bpy.context.view_layer.update()
        made.append(pet_ob)
    return made


def shard(loc, size, seed, mat, stretch=1.8, rot=None):
    """a broken piece of ice: the convex hull of a few random points, flat shaded (rot in radians, or random)"""
    rng = random.Random(seed)
    bm = bmesh.new()
    for _ in range(9):
        v = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1)))
        if v.length < 0.2:
            continue
        v = v.normalized() * rng.uniform(0.7, 1.0)
        bm.verts.new((v.x * 0.5 * size, v.y * 0.35 * size, v.z * 0.5 * size * stretch))
    bmesh.ops.convex_hull(bm, input=bm.verts)
    me = bpy.data.meshes.new('Shard')
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    ob = link(bpy.data.objects.new('Shard', me))
    ob.location = loc
    ob.rotation_euler = rot if rot is not None else (rng.uniform(0, 6.28), rng.uniform(0, 6.28), rng.uniform(0, 6.28))
    return ob


def broken_rim(sx, sy, top, mat, seed, count=12, height=0.42):
    """jagged ice spikes standing round the top edge of a block that has burst open"""
    rng = random.Random(seed)
    made = []
    perim = 2 * (sx + sy)
    for i in range(count):
        u = (i + rng.uniform(-0.25, 0.25)) / count * perim
        if u < sx:
            x, y, out = -sx / 2 + u, -sy / 2, (0, -1)
        elif u < sx + sy:
            x, y, out = sx / 2, -sy / 2 + (u - sx), (1, 0)
        elif u < 2 * sx + sy:
            x, y, out = sx / 2 - (u - sx - sy), sy / 2, (0, 1)
        else:
            x, y, out = -sx / 2, sy / 2 - (u - 2 * sx - sy), (-1, 0)
        x, y = x * 0.9, y * 0.9
        h = height * rng.uniform(0.6, 1.15)
        tilt = math.radians(rng.uniform(15, 35))
        rot = (-out[1] * tilt, out[0] * tilt, 0.0)
        made.append(shard((x, y, top + h * 0.35), h / 1.9, seed * 100 + i, mat, stretch=1.9, rot=rot))
    return made


# ---------------------------------------------------------------- crystals

_gem = {}


def gem_material():
    if 'mat' not in _gem:
        m = bpy.data.materials.new('Crystal')
        m.use_nodes = True
        P = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
        P.inputs['Base Color'].default_value = lin((0, 165, 225))     # deeper than the neon colour so the facets read under the bright lights
        P.inputs['Roughness'].default_value = 0.12
        P.inputs['Emission Color'].default_value = lin(CRYSTAL)
        P.inputs['Emission Strength'].default_value = 0.06
        for k, v in (('Coat Weight', 0.0), ('Specular IOR Level', 0.6)):
            if k in P.inputs:
                P.inputs[k].default_value = v
        _gem['mat'] = m
    return _gem['mat']


def gem_mesh():
    """a six-sided crystal: pointed top and bottom, a short straight band in the middle, flat facets"""
    if 'mesh' not in _gem:
        bm = bmesh.new()
        top = bm.verts.new((0, 0, 0.72))
        bot = bm.verts.new((0, 0, -0.62))
        r1 = [bm.verts.new((0.36 * math.cos(i * math.tau / 6), 0.36 * math.sin(i * math.tau / 6), 0.24)) for i in range(6)]
        r2 = [bm.verts.new((0.36 * math.cos(i * math.tau / 6), 0.36 * math.sin(i * math.tau / 6), -0.18)) for i in range(6)]
        for i in range(6):
            j = (i + 1) % 6
            bm.faces.new((top, r1[i], r1[j]))
            bm.faces.new((r1[j], r1[i], r2[i], r2[j]))
            bm.faces.new((bot, r2[j], r2[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new('Gem')
        bm.to_mesh(me)
        bm.free()
        me.materials.append(gem_material())
        _gem['mesh'] = me
    return _gem['mesh']


def gem(loc, size=0.3, rot=(0, 0, 0)):
    ob = link(bpy.data.objects.new('Crystal', gem_mesh()))
    ob.location = loc
    ob.rotation_euler = rot
    ob.scale = (size, size, size)
    return ob


def gem_pile(centre=(0, 0, 0), radius=1.0, height=0.7, size=0.3, seed=1, density=1.0):
    """a heap of crystals: gems spread over two nested dome surfaces (the inside never shows)"""
    rng = random.Random(seed)
    made = []
    cx, cy, cz = centre
    for layer, (rf, hf) in enumerate(((1.0, 1.0), (0.72, 0.8))):
        R, H = radius * rf, height * hf
        area = math.pi * (R * R + H * H)
        count = max(3, int(area / (size * size * 0.55) * density))
        for i in range(count):
            t = (i + 0.5) / count
            r = R * math.sqrt(t)
            a = i * 2.39996 + layer * 1.3 + rng.uniform(-0.2, 0.2)
            z = H * (1 - (r / R) ** 2) if R > 0 else H
            p = (cx + r * math.cos(a) + rng.uniform(-0.05, 0.05), cy + r * math.sin(a) + rng.uniform(-0.05, 0.05),
                 cz + max(z, 0) + size * 0.15 + rng.uniform(-0.06, 0.06))
            lean = 35 + 45 * (r / R) ** 2           # upright on top, lying over at the rim
            rot = (math.radians(rng.uniform(-lean, lean)), math.radians(rng.uniform(-lean, lean)), rng.uniform(0, math.tau))
            made.append(gem(p, size * rng.uniform(0.8, 1.25), rot))
    return made


def gem_burst(centre, radius, count, size, seed, up=1.0, spread=1.0):
    """crystals flying out of a point (an arc of gems above and around it)"""
    rng = random.Random(seed)
    made = []
    for i in range(count):
        a = math.radians(rng.uniform(-80, 80) * spread) + (math.pi / 2 if up else 0)
        r = radius * rng.uniform(0.75, 1.15)
        p = Vector(centre) + Vector((math.cos(a) * r, rng.uniform(-0.3, 0.1) * r, math.sin(a) * r * up))
        rot = (rng.uniform(-0.7, 0.7), rng.uniform(-0.7, 0.7), rng.uniform(0, 6.28))
        made.append(gem(p, size * rng.uniform(0.75, 1.2), rot))
    return made


# ---------------------------------------------------------------- picks

def add_pick(tier, loc, rot_deg, scale=1.0):
    path = os.path.join(WORK, 'picks.blend')
    prefix = 'IcePickT%d' % tier
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n == prefix or (n.startswith(prefix) and not n[len(prefix):][:1].isdigit())]
    root = None
    for o in dst.objects:
        link(o)
        if o.type == 'EMPTY':
            root = o
    root.location = loc
    root.rotation_euler = [math.radians(a) for a in rot_deg]
    root.scale = (scale, scale, scale)
    bpy.context.view_layer.update()
    return [o for o in dst.objects if o.type == 'MESH'], root


def add_tool(tier, loc, rot_deg, scale=1.0):
    path = os.path.join(WORK, 'tools.blend')
    prefix = 'ToolT%d' % tier
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n == prefix or (n.startswith(prefix) and not n[len(prefix):][:1].isdigit())]
    root = None
    for o in dst.objects:
        link(o)
        if o.type == 'EMPTY':
            root = o
    root.location = loc
    root.rotation_euler = [math.radians(a) for a in rot_deg]
    root.scale = (scale, scale, scale)
    bpy.context.view_layer.update()
    return [o for o in dst.objects if o.type == 'MESH'], root


# ---------------------------------------------------------------- camera + output

def camera(objs, yaw=-25, pitch=22, lens=60, fill=0.88, ortho=False, points=None, roll=0.0):
    """aim a camera from (yaw, pitch) and fit the objects (or explicit world points) to `fill` of the frame"""
    sc = bpy.context.scene
    cam = link(bpy.data.objects.new('Cam', bpy.data.cameras.new('Cam')))
    sc.camera = cam
    cam.data.clip_end = 500
    pts = points if points is not None else world_points([o for o in objs if 'Orb' not in o.name])
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    c = (lo + hi) / 2
    d = direction(yaw, pitch)
    radius = (hi - lo).length / 2
    if ortho:
        cam.data.type = 'ORTHO'
        cam.data.ortho_scale = radius * 2
        dist = radius * 8 + 10
    else:
        cam.data.lens = lens
        dist = radius / math.tan(math.atan(18 / lens)) / fill
    q = (-d).to_track_quat('-Z', 'Y')
    if roll:
        q = q @ Euler((0, 0, math.radians(roll))).to_quaternion()
    for it in range(9):
        cam.location = c + d * dist
        cam.rotation_euler = q.to_euler()
        cam.data.shift_x = cam.data.shift_y = 0
        bpy.context.view_layer.update()
        ndc = [world_to_camera_view(sc, cam, p) for p in pts]
        xs, ys = [v.x for v in ndc], [v.y for v in ndc]
        if it == 8:
            break
        span = max(max(xs) - min(xs), max(ys) - min(ys))
        if ortho:
            cam.data.ortho_scale *= span / fill
        else:
            dist *= span / fill
    cam.data.shift_x = (max(xs) + min(xs)) / 2 - 0.5
    cam.data.shift_y = (max(ys) + min(ys)) / 2 - 0.5
    bpy.context.view_layer.update()
    lights(yaw)
    return cam


def to_pixels(p):
    v = world_to_camera_view(bpy.context.scene, bpy.context.scene.camera, Vector(p))
    return [round(v.x * RES, 1), round((1 - v.y) * RES, 1)]


def render_layers(icon, layers, points=None):
    """layers: [(name, [objects]) or (name, [objects], [holdouts])] back to front. Each renders alone (the
    others hidden); holdouts are drawn as holes, so a layer stays correct where those objects are nearer."""
    out = os.path.join(WORK, icon)
    os.makedirs(out, exist_ok=True)
    every = [o for layer in layers for o in layer[1]]
    sc = bpy.context.scene
    for layer in layers:
        name, objs = layer[0], layer[1]
        keep, holds = set(objs), set(layer[2] if len(layer) > 2 else ())
        for o in every:
            o.hide_render = o not in keep and o not in holds
            o.is_holdout = o in holds
        sc.render.filepath = os.path.join(out, name + '.png')
        bpy.ops.render.render(write_still=True)
    for o in every:
        o.hide_render = False
        o.is_holdout = False
    meta = {'layers': [layer[0] for layer in layers], 'points': {k: to_pixels(v) for k, v in (points or {}).items()}}
    json.dump(meta, open(os.path.join(out, 'meta.json'), 'w'), indent=1)


def top_point(objs):
    pts = world_points(objs)
    zmax = max(p.z for p in pts)
    top = [p for p in pts if p.z > zmax - 0.04]
    return sum(top, Vector()) / len(top)


def bbox_points(lo, hi):
    return [Vector((x, y, z)) for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]


# ---------------------------------------------------------------- the icons

def icon_DoubleCrystals():
    pile = gem_pile((0, 0, 0), 1.05, 0.62, 0.38, seed=3)
    hero = [gem((0.0, -0.2, 1.0), 0.85, (math.radians(8), math.radians(-12), math.radians(20)))]
    burst = gem_burst((0, -0.1, 0.65), 1.3, 8, 0.34, seed=11, spread=1.0)
    objs = pile + hero + burst
    camera(objs, yaw=-18, pitch=30, lens=55, fill=0.9)
    render_layers('DoubleCrystals', [('main', objs)])


def icon_AutoPick():
    block = ice_block((0, 0, 0), (1.0, 1.0, 0.82), cracks=0.9, seed=4, glow=None)
    chips = [shard((0.05 + 0.3 * i, -0.45, 1.0 + 0.2 * (i % 2)), 0.17, 40 + i, ice_material('Chip', cracks=0, alpha=0.62)) for i in range(3)]
    sparks = gem_burst((0.3, -0.3, 0.85), 0.55, 4, 0.16, seed=7, spread=0.7)
    picks, root = add_pick(4, (1.55, -0.2, 2.38), (0, -118, 0), 0.62)
    objs = block + chips + sparks + picks
    camera(objs, yaw=-14, pitch=20, lens=55, fill=0.9)
    pivot = root.matrix_world @ Vector((0, 0, 0.3))
    head = root.matrix_world @ Vector((0, 0, 3.15))
    render_layers('AutoPick', [('main', objs)], {'pivot': pivot, 'head': head})


def icon_VIP():
    pet = add_pet('SnowBunny', (0, 0, 0), yaw=-22, size=1.0, clip='Cheer', frame=CHEER['SnowBunny'])
    camera([pet], yaw=-10, pitch=12, lens=60, fill=0.9)
    render_layers('VIP', [('main', [pet])], {'head_top': top_point([pet])})


def icon_ExtraPetSlot():
    pet = add_pet('ArcticFoxKit', (0, 0, 0), yaw=-30, size=1.0, clip='Idle', frame=0)
    camera([pet], yaw=-8, pitch=14, lens=60, fill=0.9)
    render_layers('ExtraPetSlot', [('main', [pet])])


def icon_PetSquad():
    a = add_pet('PenguinChick', (-0.66, 0.2, 0), yaw=8, size=1.05, clip='Cheer', frame=CHEER['PenguinChick'])
    b = add_pet('PolarBearCub', (0.0, -0.35, 0), yaw=-18, size=1.0, clip='Idle', frame=0)
    c = add_pet('PuffinPal', (0.66, 0.2, 0), yaw=-30, size=1.05, clip='Cheer', frame=CHEER['PuffinPal'])
    camera([a, b, c], yaw=-8, pitch=14, lens=55, fill=0.92)
    render_layers('PetSquad', [('back', [a, c]), ('front', [b])])


def icon_LuckyIce():
    block = ice_block((0, 0, 0), (1.0, 1.0, 1.2), glow=None, cracks=0.45, seed=6,
                      pet='FrostDragonHatchling', pet_size=0.72, pet_yaw=-25, orb=(255, 214, 90), orb_strength=8.0, view=(-28, 20))
    camera(block, yaw=-28, pitch=20, lens=55, fill=0.86)
    render_layers('LuckyIce', [('main', block)])


def _pile_frame():
    return bbox_points((-1.35, -1.35, -0.1), (1.35, 1.35, 1.55))


def icon_CrystalPouch():
    objs = gem_pile((0, 0, 0), 0.62, 0.32, 0.34, seed=21, density=1.2)
    objs += [gem((0.02, -0.08, 0.55), 0.52, (math.radians(10), math.radians(-14), 0.3))]
    camera(objs, yaw=-18, pitch=32, lens=55, fill=0.92, points=_pile_frame())
    render_layers('CrystalPouch', [('main', objs)])


def icon_CrystalSack():
    objs = gem_pile((0, 0, 0), 0.95, 0.6, 0.32, seed=22)
    objs += [gem((0.0, -0.12, 0.9), 0.62, (math.radians(10), math.radians(-14), 0.3))]
    camera(objs, yaw=-18, pitch=32, lens=55, fill=0.92, points=_pile_frame())
    render_layers('CrystalSack', [('main', objs)])


def icon_CrystalChest():
    objs = gem_pile((0, 0, 0), 1.3, 0.95, 0.31, seed=23)
    objs += [gem((0.0, -0.2, 1.3), 0.7, (math.radians(10), math.radians(-14), 0.3))]
    objs += gem_burst((0, -0.2, 1.0), 0.75, 7, 0.24, seed=24)
    camera(objs, yaw=-18, pitch=32, lens=55, fill=0.92, points=_pile_frame())
    render_layers('CrystalChest', [('main', objs)])


def icon_GiantCrystalChest():
    objs = gem_pile((0, 0, 0), 1.45, 1.15, 0.30, seed=25, density=1.15)
    objs += [gem((0.0, -0.2, 1.5), 0.78, (math.radians(10), math.radians(-14), 0.3))]
    objs += gem_burst((0, -0.2, 1.15), 0.95, 11, 0.24, seed=26)
    camera(objs, yaw=-18, pitch=32, lens=55, fill=0.92, points=_pile_frame())
    render_layers('GiantCrystalChest', [('main', objs)])


def icon_ShatterNow():
    block = ice_block((0, 0, 0), (1.3, 1.3, 0.6), cracks=1.0, seed=9)
    mat = ice_material('ShardIce', cracks=0, alpha=0.5, tint=(120, 200, 245))
    pet = add_pet('MiniYeti', (-0.1, 0.0, -0.1), yaw=-14, size=1.75, clip='Cheer', frame=CHEER['MiniYeti'])
    rim = broken_rim(1.3, 1.3, 0.6, mat, seed=5, count=12, height=0.45)
    rng = random.Random(5)
    shards = []
    for i, deg in enumerate((-5, 15, 35, 55, 125, 145, 165, 185)):     # out to the sides, clear of the face
        a = math.radians(deg + rng.uniform(-6, 6))
        r = rng.uniform(1.0, 1.25)
        shards.append(shard((math.cos(a) * r - 0.1, rng.uniform(-0.2, 0.4), 0.7 + math.sin(a) * r * 0.95),
                            rng.uniform(0.22, 0.34), 100 + i, mat))
    gems = gem_burst((-0.1, 0.1, 1.2), 1.1, 4, 0.24, seed=13)
    picks, root = add_pick(4, (1.85, -0.45, 1.5), (0, -115, 0), 0.47)
    objs = block + rim + shards + gems + picks
    camera(objs + [pet], yaw=-10, pitch=15, lens=40, fill=0.94)
    render_layers('ShatterNow', [('pet', [pet]), ('ice', objs, [pet])])


def icon_ServerFrostRush():
    pets = [add_pet('PenguinChick', (-0.78, 0.2, 0), yaw=10, size=1.0, clip='Cheer', frame=CHEER['PenguinChick']),
            add_pet('IceWolfPup', (0.0, -0.3, 0), yaw=-32, size=1.1, clip='Idle', frame=0),
            add_pet('SealPup', (0.8, 0.2, 0), yaw=-30, size=1.0, clip='Cheer', frame=CHEER['SealPup'])]
    camera(pets, yaw=-6, pitch=14, lens=55, fill=0.92)
    render_layers('ServerFrostRush', [('pets', pets)])


def heart_outline(size=1.0, steps=28):
    """a heart (a clover leaf), its point at the origin, the lobes up +y"""
    pts = []
    for i in range(steps):
        t = math.pi * 2 * (i + 0.5) / steps      # (no point on the notch: a bevelled sharp notch grows a spike)
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((x / 17 * size * 0.5, (y + 17) / 30 * size))
    return pts


def clover(name, size, loc, leaf_mat, rim_mat=None, depth=0.16, stem=True, rot=(90, 0, 0)):
    """a chunky four-leaf clover facing -Y (before rot): four heart leaves round the middle (and a gold rim behind
    each, slightly bigger, when rim_mat is given), a short curled stem"""
    parts = []
    for k in range(4):
        a = 45 + k * 90
        outline = [(x * math.cos(math.radians(a - 90)) - y * math.sin(math.radians(a - 90)),
                    x * math.sin(math.radians(a - 90)) + y * math.cos(math.radians(a - 90))) for x, y in heart_outline(size * 0.56)]
        parts.append(slab('%sLeaf%d' % (name, k), outline, depth, leaf_mat, round_edge=depth * 0.42, rot=(0, 0, 0)))
        if rim_mat:
            big = [(x * 1.16, y * 1.16) for x, y in outline]
            parts.append(slab('%sRim%d' % (name, k), big, depth * 0.7, rim_mat, round_edge=depth * 0.3, loc=(0, 0, -depth * 0.5), rot=(0, 0, 0)))
    if stem:
        curve = [(0.0, 0.0), (0.04, -0.22), (0.12, -0.42), (0.24, -0.56)]
        parts.append(slab(name + 'Stem', [(x * size, y * size, 0) for x, y in curve], 0, leaf_mat, round_edge=size * 0.05, tube=True, rot=(0, 0, 0)))
    bpy.ops.object.select_all(action='DESELECT')
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    ob = parts[0]
    ob.name = name
    ob.location = loc
    ob.rotation_euler = [math.radians(a) for a in rot]
    bpy.context.view_layer.update()
    return ob


def icon_LuckPotion():
    objs = _luck_potion()
    camera(objs, yaw=-14, pitch=10, lens=55, fill=0.88)
    render_layers('LuckPotion', [('main', objs)])


def _luck_potion():
    # a round glass potion bottle full of glowing green liquid, a four-leaf clover floating in it, a cork
    glass = ice_material('PotionGlass', cracks=0, alpha=0.22, tint=(190, 255, 220))
    liquid = plastic('PotionLiquid', (60, 215, 120), 0.15, emit=0.55, emit_colour=(110, 255, 160), coat=1.0)
    bm = bmesh.new()
    cyl_into(bm, 0.36, 0.7, loc=(0, 0, 2.15), segments=32)
    cyl_into(bm, 0.46, 0.14, loc=(0, 0, 2.48), segments=32)
    bottle = finish_mesh('PotionNeck', bm, [glass])
    # (the round body is the glowing liquid itself, with a glossy coat: see-through glass round it read as milky)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=24, radius=1.0, matrix=Matrix.Translation((0, 0, 1.0)))
    juice = finish_mesh('PotionBody', bm, [liquid])
    shine = finish_mesh('PotionShine', _sphere_bm(0.16, (-0.48, -0.72, 1.55)), [plastic('Shine', (255, 255, 255), 0.1, emit=1.5)])
    bm = bmesh.new()
    cyl_into(bm, 0.33, 0.42, loc=(0, 0, 2.7), segments=24, radius2=0.38)
    cork = finish_mesh('PotionCork', bm, [plastic('Cork', (176, 120, 70), 0.7)], bevel=0.05)
    leaf = plastic('CloverLeaf', (40, 170, 60), 0.32, emit=0.22, emit_colour=(90, 235, 110), coat=0.8)
    gold = plastic('CloverRim', (255, 205, 60), 0.25, metal=0.4, emit=0.15)
    emblem = clover('PotionClover', 1.0, (0.08, -1.04, 0.95), leaf, gold, depth=0.14)
    bubbles = [finish_mesh('Bubble%d' % i, _sphere_bm(r, c), [glass]) for i, (r, c) in
               enumerate([(0.12, (0.55, -0.6, 1.5)), (0.08, (-0.6, -0.5, 0.75)), (0.1, (0.35, -0.75, 0.45))])]
    return [juice, bottle, cork, emblem, shine] + bubbles


def _sphere_bm(radius, centre):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=radius, matrix=Matrix.Translation(centre))
    return bm


def icon_ServerLuck():
    # a big glowing four-leaf clover over three cheering pets (everyone in the server)
    pets = [add_pet('PenguinChick', (-1.05, 0.3, 0), yaw=10, size=1.3, clip='Cheer', frame=CHEER['PenguinChick']),
            add_pet('ArcticFoxKit', (0.0, -0.3, 0), yaw=-22, size=1.4, clip='Idle', frame=0),
            add_pet('SealPup', (1.08, 0.3, 0), yaw=-30, size=1.3, clip='Cheer', frame=CHEER['SealPup'])]
    leaf = plastic('CloverLeaf', (70, 220, 90), 0.3, emit=0.55, emit_colour=(120, 255, 140), coat=0.8)
    gold = plastic('CloverRim', (255, 205, 60), 0.25, metal=0.4, emit=0.15)
    big = clover('BigClover', 1.25, (0, -0.1, 2.45), leaf, gold, depth=0.2)
    camera(pets + [big], yaw=-6, pitch=12, lens=55, fill=0.92)
    render_layers('ServerLuck', [('clover', [big]), ('pets', pets)])


def icon_MythicBlock():
    block = ice_block((0, 0, 0), (1.0, 1.0, 1.2), glow='rainbow', glow_strength=0.65, cracks=0.4, seed=12, inner=(80, 45, 200),
                      pet='SpiritWhale', pet_size=0.74, pet_yaw=-35, orb='rainbow', orb_strength=8.0, view=(-28, 20))
    camera(block, yaw=-28, pitch=20, lens=55, fill=0.86)
    render_layers('MythicBlock', [('main', block)])


def icon_MythicBlock3():
    # three Mythic Blocks: two behind, one in front, each with a dark silhouette inside
    left = ice_block((-0.95, 0.45, 0), (0.78, 0.78, 0.95), glow='rainbow', glow_strength=0.65, cracks=0.35, seed=31, inner=(80, 45, 200),
                     pet='AuroraFox', pet_size=0.6, pet_yaw=-20, orb='rainbow', orb_strength=7.0, view=(-28, 20))
    right = ice_block((0.95, 0.45, 0), (0.78, 0.78, 0.95), glow='rainbow', glow_strength=0.65, cracks=0.35, seed=32, inner=(80, 45, 200),
                      pet='SnowPhoenix', pet_size=0.6, pet_yaw=-40, orb='rainbow', orb_strength=7.0, view=(-28, 20))
    front = ice_block((0, -0.55, 0), (0.9, 0.9, 1.08), glow='rainbow', glow_strength=0.65, cracks=0.4, seed=12, inner=(80, 45, 200),
                      pet='SpiritWhale', pet_size=0.68, pet_yaw=-35, orb='rainbow', orb_strength=8.0, view=(-28, 20))
    camera(left + right + front, yaw=-12, pitch=18, lens=55, fill=0.88)
    render_layers('MythicBlock3', [('back', left + right), ('front', front)])


def icon_concept_1():
    block = ice_block((0, 0, 0), (1.45, 1.45, 0.75), cracks=1.0, seed=17)
    mat = ice_material('ShardIce', cracks=0, alpha=0.5, tint=(120, 200, 245))
    pet = add_pet('SnowBunny', (0, -0.05, -0.05), yaw=-14, size=1.85, clip='Cheer', frame=CHEER['SnowBunny'])
    rim = broken_rim(1.45, 1.45, 0.75, mat, seed=3, count=13, height=0.5)
    rng = random.Random(8)
    shards = []
    for i in range(8):
        a = math.radians(-5 + i * 190 / 7 + rng.uniform(-8, 8))
        r = rng.uniform(1.05, 1.3)
        shards.append(shard((math.cos(a) * r, rng.uniform(-0.6, 0.3), 0.75 + math.sin(a) * r * 1.0),
                            rng.uniform(0.2, 0.32), 200 + i, mat))
    gems = gem_burst((0, -0.3, 1.35), 1.15, 6, 0.28, seed=19, spread=1.15)
    objs = block + rim + shards + gems
    frame_pts = world_points([pet]) + bbox_points((-0.95, -0.9, 0.35), (0.95, 0.9, 1.0))
    camera(objs + [pet], yaw=-12, pitch=16, lens=40, fill=0.97, points=frame_pts)
    render_layers('icon_concept_1', [('pet', [pet]), ('ice', objs, [pet])])


def icon_concept_1_christmas():
    """the Christmas event's game icon: concept 1 (the Snow Bunny bursting out of its ice) in a voxel Santa hat like the
    pets wear in game, a string of fairy lights swagged across the block's face (the snow is drawn in 2D: compose)"""
    objs, pet, hat = _christmas_bunny()
    frame_pts = world_points([pet, hat]) + bbox_points((-0.95, -0.9, 0.35), (0.95, 0.9, 1.0))
    camera(objs + [pet, hat], yaw=-12, pitch=16, lens=40, fill=0.97, points=frame_pts)
    render_layers('icon_concept_1_christmas', [('pet', [pet, hat]), ('ice', objs, [pet, hat])])


def icon_concept_1_christmas_tower():
    """a Christmas icon option: icon_concept_1_christmas with the Eclipse Tower (the Sun Mirror Tower's dark tower, its
    gold glow from the dark palette) rising behind the bunny, its eclipse crown over the bunny's hat (compose glows it)"""
    objs, pet, hat = _christmas_bunny()
    tower = add_building('SunMirrorTower', 5, loc=(0.85, 2.6, -2.6), yaw=-25)
    root = tower[0]
    while root.parent is not None:
        root = root.parent
    root.scale = (TOWER_SCALE, TOWER_SCALE, TOWER_SCALE)
    bpy.context.view_layer.update()
    top = max(p.z for p in world_points(tower))
    frame_pts = world_points([pet, hat]) + bbox_points((-0.95, -0.9, 0.35), (0.95, 0.9, 1.0)) + [Vector((0.85, 2.6, top))]
    camera(objs + [pet, hat] + tower, yaw=-12, pitch=16, lens=40, fill=0.97, points=frame_pts)
    render_layers('icon_concept_1_christmas_tower', [('tower', tower), ('pet', [pet, hat]), ('ice', objs, [pet, hat])])


TOWER_SCALE = 0.075


def _christmas_bunny():
    """the festive icon's subject: the Snow Bunny bursting out of its ice in a Santa hat, fairy lights on the block
    -> (the ice objects, the pet, the hat)"""
    block = ice_block((0, 0, 0), (1.45, 1.45, 0.75), cracks=1.0, seed=17)
    mat = ice_material('ShardIce', cracks=0, alpha=0.5, tint=(120, 200, 245))
    pet = add_pet('SnowBunny', (0, -0.05, -0.05), yaw=-14, size=1.85, clip='Cheer', frame=CHEER['SnowBunny'])
    rim = broken_rim(1.45, 1.45, 0.75, mat, seed=3, count=13, height=0.5)
    rng = random.Random(8)
    shards = []
    for i in range(8):
        a = math.radians(-5 + i * 190 / 7 + rng.uniform(-8, 8))
        r = rng.uniform(1.05, 1.3)
        shards.append(shard((math.cos(a) * r, rng.uniform(-0.6, 0.3), 0.75 + math.sin(a) * r * 1.0),
                            rng.uniform(0.2, 0.32), 200 + i, mat))
    gems = gem_burst((0, -0.3, 1.35), 1.15, 6, 0.28, seed=19, spread=1.15)
    # the hat: stud-voxel steps like SantaHat.luau's, sat on the top of the head, tipped to one side
    pts = world_points([pet])
    top = max(p[2] for p in pts)
    low = min(p[2] for p in pts)
    upper = [p for p in pts if p[2] > top - (top - low) * 0.25]
    cx = sum(p[0] for p in upper) / len(upper)
    cy = sum(p[1] for p in upper) / len(upper)
    w = (max(p[0] for p in upper) - min(p[0] for p in upper)) * HAT_WIDTH
    red, dark, white = plastic('HatRed', (214, 38, 50), 0.4), plastic('HatRedDark', (172, 24, 38), 0.45), plastic('HatFur', (252, 252, 255), 0.6)
    steps = [((1.04, 1.0, 0.24), (0, 0, 0.12), 2), ((0.86, 0.84, 0.26), (0, -0.02, 0.37), 0), ((0.66, 0.64, 0.24), (0.04, -0.07, 0.62), 0),
             ((0.46, 0.44, 0.22), (0.1, -0.15, 0.84), 1), ((0.3, 0.32, 0.2), (0.22, -0.3, 0.98), 0), ((0.3, 0.3, 0.3), (0.36, -0.48, 0.96), 2)]
    hat = boxes('SantaHat', [((sx * w, sy * w, sz * w), (ox * w, -oy * w, oz * w), (0, 0, 0), mi) for (sx, sy, sz), (ox, oy, oz), mi in steps],
                [red, dark, white], bevel=0.012)
    hat.location = (cx + HAT_NUDGE[0], cy + HAT_NUDGE[1], top - w * HAT_SINK)
    hat.rotation_euler = (math.radians(6), math.radians(14), math.radians(-14))
    # fairy lights: a dark green wire in two swags across the block's front face, bulbs in four colours
    wire_mat = plastic('LightWire', (28, 90, 52), 0.6)
    bulb_mats = [plastic('Bulb' + n, c, 0.2, emit=2.2) for n, c in
                 (('Red', (255, 40, 40)), ('Gold', (255, 190, 20)), ('Green', (40, 230, 80)), ('Blue', (50, 150, 255)))]
    face_y = -0.745
    lights, n_bulb = [], 0
    for x0, x1 in ((-0.74, 0.0), (0.0, 0.74)):
        line = []
        for k in range(13):
            t = k / 12
            x = x0 + (x1 - x0) * t
            line.append((x, face_y - 0.01, 0.62 - 0.17 * math.sin(math.pi * t)))
        lights.append(slab('LightWire%d' % len(lights), line, 0.0, wire_mat, round_edge=0.012, rot=(0, 0, 0), tube=True))
        for k in (2, 4, 6, 8, 10):
            x, y, z = line[k]
            lights.append(blob('Bulb%d' % n_bulb, (x, y - 0.02, z - 0.05), 0.045, (1.0, 1.0, 1.4), bulb_mats[n_bulb % 4], segments=10))
            n_bulb += 1
    objs = block + rim + shards + gems + lights
    return objs, pet, hat


HAT_WIDTH, HAT_NUDGE, HAT_SINK = 0.5, (-0.07, 0.0), 0.16


def icon_concept_2():
    block = ice_block((0, 0, 0), (1.45, 1.25, 1.25), glow='rainbow', glow_strength=0.6, cracks=0.55, seed=27,
                      orb='rainbow', orb_strength=4.0, view=(-10, 16), alpha=0.55)
    pet = add_pet('PolarBearCub', (0.0, -0.1, 0.55), yaw=-14, size=1.3, clip='Idle', frame=0)
    gems = [gem((-0.92, -0.55, 1.55), 0.22, (0.4, 0.2, 0.3)), gem((0.9, -0.6, 1.8), 0.18, (0.1, 0.6, 0.2)),
            gem((-0.68, -0.65, 2.05), 0.15, (1.0, 0.3, 0.6))]
    frame_pts = world_points([pet]) + bbox_points((-0.72, -0.62, 0.3), (0.72, 0.62, 1.25))
    camera(block + [pet] + gems, yaw=-10, pitch=16, lens=50, fill=0.98, points=frame_pts)
    render_layers('icon_concept_2', [('back', block[1:]), ('pet', [pet]), ('front', [block[0]] + gems, [pet])])


def icon_concept_3():
    block = ice_block((0, 0.75, 0), (1.4, 1.1, 1.55), glow=None, cracks=0.6, seed=33,
                      pet='FrostDragonHatchling', pet_size=0.7, pet_yaw=-25, orb=(255, 214, 90), orb_strength=8.0, view=(-6, 12))
    picks, root = add_pick(4, (1.7, 0.3, 2.2), (0, -110, 0), 0.47)
    pets = [add_pet('PenguinChick', (-0.82, -0.45, 0), yaw=14, size=1.0, clip='Cheer', frame=CHEER['PenguinChick']),
            add_pet('SnowBunny', (0.0, -0.8, 0), yaw=-8, size=1.05, clip='Idle', frame=0),
            add_pet('ArcticFoxKit', (0.85, -0.45, 0), yaw=-32, size=1.05, clip='Cheer', frame=CHEER['ArcticFoxKit'])]
    camera(block + picks + pets, yaw=-6, pitch=12, lens=45, fill=0.95)
    render_layers('icon_concept_3', [('block', block + picks), ('pets', pets)])


def icon_DoubleWelcomeBack():
    """the Welcome Back alarm clock (alarm_clock, below) behind a crystal pile"""
    clock, _ = alarm_clock(badge=False)
    move_group(clock, (-0.7, 0.9, 1.3 * 0.9 + 0.35), yaw=16, scale=0.9)
    pile = gem_pile((0.15, -0.45, 0), 1.3, 0.8, 0.34, seed=81, density=1.1)
    pile += [gem((0.2, -0.65, 1.2), 0.82, (math.radians(10), math.radians(-14), 0.3))]
    pile += [gem((-1.25, -1.0, 0.12), 0.34, (0.3, 1.3, 0.2)), gem((1.55, -0.85, 0.1), 0.3, (1.2, 0.4, 0.8))]
    camera(clock + pile, yaw=-12, pitch=16, lens=55, fill=0.92)
    render_layers('DoubleWelcomeBack', [('clock', clock), ('pile', pile)])


ICONS = {k if k.startswith('icon_concept') else k[5:]: v for k, v in globals().items() if k.startswith('icon_') and callable(v)}


# ================================================================ UI icons (mode "ui")
# The in-game button and window icons: one subject each, no background or text (compose_icons.py --ui adds the
# outline, glow and sparkles). Layers go to <work>/ui/<Key>/. The buildings come from their own .blend files
# (store-assets/buildings/<Id>/<Id>.blend, the tier-1 "Scrappy" station); the other props are simple shapes made here.

BUILDINGS = os.path.join(REPO, 'store-assets', 'buildings')
BUILDING_IDS = ['IcePickPost', 'ChiselMill', 'IceDrill', 'HeatLamp', 'WreckingCrane', 'FlamethrowerTurret', 'LavaPump', 'SunMirrorTower']
BUILDING_VIEW = dict(yaw=-34, pitch=24, lens=50, fill=0.9)      # one camera for every building icon
# the Wrecking Crane's long boom (about 45 studs, from its pad to the block) points at the shared camera and shrinks
# the base to a speck: its icons look at it side on, the boom across the card, the ball hanging at its tip
CRANE_VIEW = dict(yaw=10, pitch=20, lens=30, fill=0.94)
PICK_ROT = (0, 38, -12)                                          # the picks lean right, head at the top
GREEN = (70, 215, 90)


def ui_out(key):
    return 'ui/' + key


def plastic(name, colour, rough=0.35, metal=0.0, emit=0.0, emit_colour=None, coat=0.3):
    """a plain toy-like material (sRGB 0-255 colour); emit adds a little self-light so it stays saturated"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    P = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    P.inputs['Base Color'].default_value = lin(colour)
    P.inputs['Roughness'].default_value = rough
    P.inputs['Metallic'].default_value = metal
    P.inputs['Emission Color'].default_value = lin(emit_colour or colour)
    P.inputs['Emission Strength'].default_value = emit
    if 'Coat Weight' in P.inputs:
        P.inputs['Coat Weight'].default_value = coat
    return m


def finish_mesh(name, bm, mats, bevel=0.0, smooth=True, segments=3):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    for p in me.polygons:
        p.use_smooth = smooth
    ob = link(bpy.data.objects.new(name, me))
    if bevel:
        bev = ob.modifiers.new('Bevel', 'BEVEL')
        bev.width = bevel
        bev.segments = segments
        bev.limit_method = 'ANGLE'
        try:
            bev.harden_normals = True
        except AttributeError:
            pass
    return ob


def box_into(bm, size, loc=(0, 0, 0), rot=(0, 0, 0), mat_index=0):
    """add a box (size, centre loc, rot in degrees XYZ) to a bmesh"""
    M = Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4() @ Matrix.Diagonal(tuple(size) + (1,))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=M)
    for f in {f for v in ret['verts'] for f in v.link_faces}:
        f.material_index = mat_index


def cyl_into(bm, radius, depth, loc=(0, 0, 0), rot=(0, 0, 0), mat_index=0, segments=20, radius2=None):
    """a cylinder (or a cone with radius2) along its local Z"""
    M = Matrix.Translation(Vector(loc)) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
    ret = bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius,
                                radius2=radius if radius2 is None else radius2, depth=depth, matrix=M)
    for f in {f for v in ret['verts'] for f in v.link_faces}:
        f.material_index = mat_index


def boxes(name, parts, mats, bevel=0.05):
    """one object from [(size, loc, rot, material index)] boxes, bevelled"""
    bm = bmesh.new()
    for size, loc, rot, mi in parts:
        box_into(bm, size, loc, rot, mi)
    return finish_mesh(name, bm, mats, bevel)


def slab(name, outline, depth, mat, round_edge=0.06, loc=(0, 0, 0), rot=(90, 0, 0), scale=1.0, tube=False, radii=None, closed=False):
    """a chunky flat shape: the 2D outline (x, y points, counter-clockwise) filled and made `depth` thick with
    rounded edges (a filled curve, turned into a mesh). rot (degrees) stands it up: the default faces -Y.
    tube=True instead runs a round tube of radius round_edge along the outline (closed=True: a loop)."""
    cu = bpy.data.curves.new(name, 'CURVE')
    cu.dimensions = '3D' if tube else '2D'
    sp = cu.splines.new('POLY')
    pts = [tuple(p) + ((0.0,) if len(p) == 2 else ()) for p in outline]
    sp.points.add(len(pts) - 1)
    for i, (p, xyz) in enumerate(zip(sp.points, pts)):
        p.co = (xyz[0], xyz[1], xyz[2], 1.0)
        if radii:
            p.radius = radii[i]
    if tube:
        cu.bevel_depth = round_edge
        cu.bevel_resolution = 4
        cu.use_fill_caps = True
        sp.use_cyclic_u = closed
    else:
        sp.use_cyclic_u = True
        cu.fill_mode = 'BOTH'
        cu.extrude = max(depth / 2 - round_edge, 0.001)
        cu.bevel_depth = round_edge
        cu.bevel_resolution = 3
    tmp = link(bpy.data.objects.new(name + 'Curve', cu))
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tmp)
    me.materials.clear()
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = True
    ob = link(bpy.data.objects.new(name, me))
    ob.location = loc
    ob.rotation_euler = [math.radians(a) for a in rot]
    ob.scale = (scale, scale, scale)
    bpy.context.view_layer.update()
    return ob


def arrow_outline(w=0.5, head=1.25, h=1.7, head_h=0.75):
    """an up-arrow, its base at y = 0"""
    return [(-w / 2, 0), (w / 2, 0), (w / 2, h - head_h), (head / 2, h - head_h), (0, h), (-head / 2, h - head_h), (-w / 2, h - head_h)]


def plus_outline(arm=0.42, span=1.4):
    a, s = arm / 2, span / 2
    return [(-a, -s), (a, -s), (a, -a), (s, -a), (s, a), (a, a), (a, s), (-a, s), (-a, a), (-s, a), (-s, -a), (-a, -a)]


def ring_arrow_outline(r=1.0, band=0.26, a0=20, a1=160, head=0.62, head_len=34):
    """a curved arrow: a band round the circle from angle a0 to a1 (degrees, counter-clockwise), with a head at a1"""
    out, inn = r + band / 2, r - band / 2
    steps = 24
    end = a1 - head_len
    pts = []
    for i in range(steps + 1):          # outer edge, a0 -> end
        a = math.radians(a0 + (end - a0) * i / steps)
        pts.append((math.cos(a) * out, math.sin(a) * out))
    e = math.radians(end)
    pts.append((math.cos(e) * (r + head / 2), math.sin(e) * (r + head / 2)))
    t = math.radians(a1)
    pts.append((math.cos(t) * r, math.sin(t) * r))
    pts.append((math.cos(e) * (r - head / 2), math.sin(e) * (r - head / 2)))
    for i in range(steps + 1):          # inner edge, end -> a0
        a = math.radians(end + (a0 - end) * i / steps)
        pts.append((math.cos(a) * inn, math.sin(a) * inn))
    return pts


def snowflake(name, radius, loc, mat, thick=0.08, rot=(90, 0, 0)):
    """a chunky six-armed snowflake (bars and chevrons), in the XY plane before rot (default: faces -Y)"""
    bm = bmesh.new()
    w = radius * 0.2
    for k in range(3):
        box_into(bm, (radius * 2, w, thick), (0, 0, 0), (0, 0, k * 60))
    for k in range(6):
        a = math.radians(k * 60)
        tip = Vector((math.cos(a), math.sin(a), 0)) * radius * 0.6
        for turn in (-50, 50):
            b = math.radians(k * 60 + turn)
            c = tip + Vector((math.cos(b), math.sin(b), 0)) * radius * 0.18
            box_into(bm, (radius * 0.38, w * 0.85, thick), c, (0, 0, k * 60 + turn))
    cyl_into(bm, radius * 0.22, thick * 1.1, segments=6)
    ob = finish_mesh(name, bm, [mat], bevel=min(thick, w) * 0.3)
    ob.location = loc
    ob.rotation_euler = [math.radians(a) for a in rot]
    bpy.context.view_layer.update()
    return ob


def turn(objs, yaw, tilt=0.0):
    """turn a group of objects together round the origin: yaw about Z, then tilt (roll) about Y, in degrees"""
    bpy.context.view_layer.update()
    M = Matrix.Rotation(math.radians(tilt), 4, 'Y') @ Matrix.Rotation(math.radians(yaw), 4, 'Z')
    for o in objs:
        if o.parent is None:
            o.matrix_world = M @ o.matrix_world
    bpy.context.view_layer.update()


def add_building(bid, tier=1, loc=(0, 0, 0), yaw=0.0):
    """the tier's station from the building's own .blend: its meshes (not the upgrade parts, effects or attachments)"""
    path = os.path.join(BUILDINGS, bid, bid + '.blend')
    prefix = '%sT%d' % (bid, tier)

    def wanted(n):
        if not n.startswith(prefix):
            return False
        rest = n[len(prefix):]
        if rest == '':
            return True
        # (not the upgrade parts, nor the render-only stand-ins: the upgrade effects and a Legendary's aura)
        return not (rest[0].isdigit() or rest[0] == '_' or rest.startswith('Fx') or rest.startswith('Aura')
                    or (rest[0] == 'U' and rest[1:2].isdigit()))

    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if wanted(n)]
    root = None
    for o in dst.objects:
        link(o)
        if o.name == prefix:
            root = o
    palette = os.path.join(REPO, 'assets', 'textures', 'BuildingPalette.png')
    for img in bpy.data.images:
        if img.name.startswith('BuildingPalette') and os.path.exists(palette):
            img.filepath = palette
            img.reload()
    meshes = [o for o in dst.objects if o.type == 'MESH']
    if root is None:
        root = next(o for o in dst.objects if o.parent is None)
    root.location = loc
    root.rotation_euler = (0, 0, math.radians(yaw))
    bpy.context.view_layer.update()
    return meshes


def ui_building(bid, tier=1):
    """Building_<Id> (tier 1) and Building_<Id>_T<tier>: the Build card shows the owned tier and the next one's silhouette"""
    objs = add_building(bid, tier)
    if bid == 'WreckingCrane':
        # the whole crane, the dark tower too (its boom hangs halfway up), but not a Legendary's ground platform
        pts = world_points(objs)
        top = max(p.z for p in pts)
        camera(objs, points=[p for p in pts if p.z >= top * (0.08 if tier == 5 else 0.0)], **CRANE_VIEW)
    elif tier == 5:
        # a Legendary is a dark tower 40-80 studs tall: whole, it is a thin needle in a square card, so the card
        # frames its upper part (the crown, the battlements and the job), a little from below
        pts = world_points(objs)
        top = max(p.z for p in pts)
        camera(objs, yaw=BUILDING_VIEW['yaw'], pitch=14, lens=50, fill=0.94, points=[p for p in pts if p.z >= top * 0.45])
    else:
        camera(objs, **BUILDING_VIEW)
    render_layers(ui_out('Building_' + bid + ('' if tier == 1 else '_T%d' % tier)), [('main', objs)])


for _bid in BUILDING_IDS:
    globals()['ui_Building_' + _bid] = (lambda b: (lambda: ui_building(b)))(_bid)
    for _t in range(2, 6):
        globals()['ui_Building_%s_T%d' % (_bid, _t)] = (lambda b, t: (lambda: ui_building(b, t)))(_bid, _t)


# The pick icons push each tier's head colour much further than the game models' palette swatches, so the six
# tiers tell apart at 48 px (the models themselves are unchanged). Per tier: (dark, main, light) sRGB that the
# head's own palette shading is remapped to (its most common shade becomes `main`), metallic, self-light.
PICK_HEADS = {
    1: ((74, 32, 8), (172, 84, 32), (228, 150, 88), 0.0, 0.15),       # warm brown wood
    2: ((52, 54, 60), (150, 153, 160), (226, 228, 232), 0.0, 0.05),   # grey stone
    3: ((14, 26, 58), (58, 92, 160), (150, 190, 245), 0.45, 0.08),    # dark steel-blue iron
    4: ((140, 70, 0), (255, 196, 20), (255, 245, 150), 0.55, 0.12),   # gold
    5: ((0, 110, 160), (40, 220, 255), (210, 255, 255), 0.0, 0.35),   # cyan crystal
    6: ((45, 0, 120), (120, 45, 255), (205, 150, 255), 0.0, 0.5),     # violet cosmic
}


PICK_HEAD_SCALE = 1.15


def _median_luminance(ob):
    """the area-weighted median linear luminance of the palette swatches on the head's two points (the faces
    away from the handle, |x| > 0.35; the collar, rope and gems don't count)"""
    me = ob.data
    img = next(n for n in me.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE').image
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    uv = me.uv_layers.active.data
    samples = []
    for p in me.polygons:
        if abs(p.center.x) < 0.35:
            continue
        u = sum(uv[i].uv.x for i in p.loop_indices) / p.loop_total
        v = sum(uv[i].uv.y for i in p.loop_indices) / p.loop_total
        r, g, b = px[min(h - 1, max(0, int(v * h))), min(w - 1, max(0, int(u * w))), :3]
        if img.colorspace_settings.name == 'sRGB':
            r, g, b = (((c + 0.055) / 1.055) ** 2.4 if c > 0.04045 else c / 12.92 for c in (r, g, b))
        samples.append((0.2126 * r + 0.7152 * g + 0.0722 * b, p.area))
    samples.sort()
    half, acc = sum(a for _, a in samples) / 2, 0.0
    for lum, a in samples:
        acc += a
        if acc >= half:
            return max(lum, 1e-3)
    return 0.2


def pick_head_material(tier, ob):
    """the palette texture's luminance, divided by the head's median, through a dark-main-light ramp"""
    dark, main, light, metal, emit = PICK_HEADS[tier]
    median = _median_luminance(ob)
    src = ob.data.materials[0]
    img = next(n for n in src.node_tree.nodes if n.type == 'TEX_IMAGE').image
    m = bpy.data.materials.new('PickHeadT%d' % tier)
    m.use_nodes = True
    nt = m.node_tree
    P = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    tex = nt.nodes.new('ShaderNodeTexImage')
    tex.image, tex.interpolation = img, 'Closest'
    bw = nt.nodes.new('ShaderNodeRGBToBW')
    scale = nt.nodes.new('ShaderNodeMath')
    scale.operation, scale.inputs[1].default_value = 'MULTIPLY', 0.5 / median    # the median shade lands at 0.5
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    els = ramp.color_ramp.elements
    els[0].position, els[0].color = 0.15, lin(dark)
    els[1].position, els[1].color = 0.9, lin(light)
    mid = els.new(0.5)
    mid.color = lin(main)
    nt.links.new(tex.outputs['Color'], bw.inputs[0])
    nt.links.new(bw.outputs[0], scale.inputs[0])
    nt.links.new(scale.outputs[0], ramp.inputs['Fac'])
    nt.links.new(ramp.outputs['Color'], P.inputs['Base Color'])
    nt.links.new(ramp.outputs['Color'], P.inputs['Emission Color'])
    P.inputs['Emission Strength'].default_value = emit
    P.inputs['Metallic'].default_value = metal
    P.inputs['Roughness'].default_value = 0.32 if metal else 0.45
    if 'Coat Weight' in P.inputs:
        P.inputs['Coat Weight'].default_value = 0.3
    return m


def _pick_icon(tier):
    picks, root = add_pick(tier, (0, 0, 0), PICK_ROT)
    for o in picks:
        # the cosmic head's points are glow meshes: tint them too (they keep some self-light)
        if 'Head' in o.name and o.data.materials and o.data.materials[0].name.startswith('BuildingPalette') \
                and ('Glow' not in o.data.materials[0].name or tier == 6):
            o.data.materials[0] = pick_head_material(tier, o)
    head = root.matrix_world @ Vector((0, 0, 3.15))
    grow = Matrix.Translation(head) @ Matrix.Scale(PICK_HEAD_SCALE, 4) @ Matrix.Translation(-head)
    for o in picks:
        if 'Head' in o.name:            # a slightly bigger head: more of the tier colour at 48 px
            o.matrix_world = grow @ o.matrix_world
    bpy.context.view_layer.update()
    camera(picks, yaw=0, pitch=8, lens=60, fill=0.9)
    render_layers(ui_out('Pick%d' % tier), [('main', picks)], {'head': head})


for _t in range(1, 7):
    globals()['ui_Pick%d' % _t] = (lambda t: (lambda: _pick_icon(t)))(_t)


# The tools (Tool1-Tool18, and the exclusive Tool19-Tool20): each tool leaning right with its head at the top, the striking side out; the
# composer puts its tier colour behind the head and its tier number in a badge.
TOOL_ROT = (0, 40, -14)


def _tool_icon(tier):
    objs, root = add_tool(tier, (0, 0, 0), TOOL_ROT)
    heads = json.load(open(os.path.join(WORK, 'tools.json')))
    head = root.matrix_world @ Vector(heads[str(tier)])
    camera(objs, yaw=0, pitch=8, lens=60, fill=0.9)
    render_layers(ui_out('Tool%d' % tier), [('main', objs)], {'head': head})


for _t in range(1, 21):  # (19-20: the exclusive tools)
    globals()['ui_Tool%d' % _t] = (lambda t: (lambda: _tool_icon(t)))(_t)


def ui_Build():
    objs = add_building('IcePickPost')
    wood, steel = plastic('HammerWood', (165, 100, 50), 0.5), plastic('HammerSteel', (175, 185, 200), 0.3, metal=0.5)
    bm = bmesh.new()
    cyl_into(bm, 0.16, 2.6, (0, 0, 1.3), mat_index=0, segments=12)
    box_into(bm, (1.25, 0.55, 0.6), (0.15, 0, 2.75), mat_index=1)
    box_into(bm, (0.2, 0.62, 0.68), (-0.5, 0, 2.75), mat_index=1)
    hammer = finish_mesh('Hammer', bm, [wood, steel], bevel=0.08)
    hammer.location = (1.9, -2.2, 0.4)
    hammer.rotation_euler = (math.radians(8), math.radians(-28), math.radians(-30))
    bpy.context.view_layer.update()
    camera(objs + [hammer], **BUILDING_VIEW)
    render_layers(ui_out('Build'), [('station', objs), ('hammer', [hammer])])


def ui_Upgrades():
    arrow = slab('Arrow', arrow_outline(0.62, 1.5, 2.1, 0.9), 0.45, plastic('ArrowGreen', GREEN, 0.3, emit=0.12),
                 round_edge=0.12, loc=(0.75, 0.6, 0.7), rot=(90, 0, 0), scale=1.35)
    picks, root = add_pick(4, (-0.5, -0.4, 0.0), (0, 38, -12), 1.0)
    camera(picks + [arrow], yaw=0, pitch=8, lens=60, fill=0.92)
    render_layers(ui_out('Upgrades'), [('arrow', [arrow]), ('pick', picks)])


def ui_Pets():
    pet = add_pet('SnowBunny', (0, 0, 0), yaw=-22, size=1.0, clip='Cheer', frame=CHEER['SnowBunny'])
    camera([pet], yaw=-10, pitch=12, lens=60, fill=0.92)
    render_layers(ui_out('Pets'), [('main', [pet])])


def ui_Book():
    cover, pages, gold = plastic('Cover', (60, 150, 235), 0.4, emit=0.08), plastic('Pages', (250, 244, 225), 0.6), \
        plastic('Gold', GOLD, 0.3, metal=0.4, emit=0.1)
    W, D, H = 1.5, 0.62, 1.85
    parts = [((W, 0.12, H), (0.04, -D / 2 + 0.06, H / 2), (0, 0, 0), 0),         # front cover
             ((W, 0.12, H), (0.04, D / 2 - 0.06, H / 2), (0, 0, 0), 0),          # back cover
             ((0.18, D, H), (-W / 2 + 0.07, 0, H / 2), (0, 0, 0), 0),            # spine
             ((W - 0.2, D - 0.2, H - 0.14), (0.06, 0, H / 2), (0, 0, 0), 1)]     # pages
    for z in (0.28, H - 0.28):                                                   # gold bands on the spine
        parts.append(((0.24, D + 0.04, 0.14), (-W / 2 + 0.07, 0, z), (0, 0, 0), 2))
    book = boxes('Book', parts, [cover, pages, gold], bevel=0.05)
    bm = bmesh.new()                                                              # a gold paw on the front cover
    y = -D / 2 - 0.02
    cyl_into(bm, 0.3, 0.08, (0.08, y, 0.78), (90, 0, 0), segments=24)
    for dx, dz in ((-0.3, 1.1), (-0.11, 1.24), (0.11, 1.24), (0.3, 1.1)):
        cyl_into(bm, 0.12, 0.08, (0.08 + dx * 1.05, y, dz), (90, 0, 0), segments=16)
    paw = finish_mesh('Paw', bm, [gold], bevel=0.025)
    paw.scale = (1, 1, 1)
    pet = add_pet('PenguinChick', (0.1, 0.45, 0.95), yaw=20, size=1.9, clip='Cheer', frame=CHEER['PenguinChick'])
    turn([book, paw, pet.parent], -30)
    camera([book, paw, pet], yaw=5, pitch=14, lens=60, fill=0.92)
    render_layers(ui_out('Book'), [('pet', [pet]), ('book', [book, paw])])


def ui_Rebirth():
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.78)
    core = finish_mesh('FrostCore', bm, [plastic('Core', (120, 205, 255), 0.08, emit=0.55, emit_colour=(150, 230, 255), coat=0.8)], smooth=False)
    core.rotation_euler = (0.3, 0.2, 0.4)
    ring_mat = plastic('RingArrow', (255, 205, 70), 0.3, metal=0.3, emit=0.12)
    arrows = [slab('RingA', ring_arrow_outline(1.32, 0.32, 15, 165, 0.75, 36), 0.36, ring_mat, 0.1, loc=(0, 0.15, 0), rot=(90, 0, 0)),
              slab('RingB', ring_arrow_outline(1.32, 0.32, 195, 345, 0.75, 36), 0.36, ring_mat, 0.1, loc=(0, 0.15, 0), rot=(90, 0, 0))]
    camera([core] + arrows, yaw=0, pitch=6, lens=60, fill=0.92)
    render_layers(ui_out('Rebirth'), [('arrows', arrows), ('core', [core])])


def ui_Home():
    """a cosy igloo: ice bricks round a dome, a snow cap, a tunnel with a warm glowing doorway"""
    ice_a, ice_b = plastic('IceA', (150, 215, 255), 0.25, emit=0.1), plastic('IceB', (205, 238, 255), 0.25, emit=0.1)
    inner = plastic('IceInner', (110, 180, 235), 0.4)
    snow = plastic('Snow', (250, 252, 255), 0.6, emit=0.05)
    door = plastic('Door', (255, 175, 70), 0.5, emit=2.2, emit_colour=(255, 170, 70))
    R = 1.3
    bm = bmesh.new()
    rows = 5
    for row in range(rows):
        phi0, phi1 = row / rows * 78, (row + 1) / rows * 78
        phi = math.radians((phi0 + phi1) / 2)
        r = R * math.cos(phi)
        count = max(5, int(round(2 * math.pi * r / 0.62)))
        h = R * math.radians(phi1 - phi0) * 0.92
        for k in range(count):
            a = (k + 0.5 * (row % 2)) / count * 360
            ar = math.radians(a)
            loc = (math.cos(ar) * r, math.sin(ar) * r, R * math.sin(phi))
            box_into(bm, (0.24, 2 * math.pi * r / count * 0.93, h), loc, (0, -math.degrees(phi), a), (row + k) % 2)
    dome = finish_mesh('Dome', bm, [ice_a, ice_b], bevel=0.045)
    bm = bmesh.new()                                                     # the solid dome behind the bricks
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=16, radius=R - 0.1)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, -1), clear_outer=True)
    shell = finish_mesh('Shell', bm, [inner])
    bm = bmesh.new()                                                     # the snow cap
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=12, radius=0.62)
    cap = finish_mesh('Cap', bm, [snow])
    cap.location, cap.scale = (0.05, 0.0, R - 0.02), (1.0, 1.0, 0.55)
    bm = bmesh.new()                                                     # the tunnel: a half cylinder of bricks
    tr, tl = 0.62, 0.8
    for k in range(7):
        a = k / 6 * 180
        ar = math.radians(a)
        box_into(bm, (0.26, tl, 0.3), (math.cos(ar) * tr, 0, math.sin(ar) * tr), (0, -a, 0), k % 2)
    tunnel_bricks = finish_mesh('Tunnel', bm, [ice_a, ice_b], bevel=0.045)
    tunnel_bricks.location = (0, -R + 0.05, 0)
    bm = bmesh.new()
    cyl_into(bm, tr - 0.04, tl * 0.98, (0, 0, 0), (90, 0, 0), segments=24)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, -1), clear_outer=True)
    tunnel_core = finish_mesh('TunnelCore', bm, [inner])
    tunnel_core.location = (0, -R + 0.05, 0)
    bm = bmesh.new()                                                     # the warm doorway
    cyl_into(bm, tr - 0.2, 0.06, (0, 0, 0), (90, 0, 0), segments=24)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, -1), clear_outer=True)
    doorway = finish_mesh('Doorway', bm, [door])
    doorway.location = (0, -R + 0.05 - tl / 2 - 0.03, 0)
    bm = bmesh.new()                                                     # snow drifts round the foot
    for k, (x, y, s) in enumerate(((-1.25, -0.35, 0.42), (1.2, -0.5, 0.38), (0.75, -1.25, 0.3), (-0.8, -1.2, 0.28), (1.35, 0.5, 0.36))):
        ret = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=8, radius=s)
        bmesh.ops.scale(bm, vec=(1.4, 1.1, 0.55), verts=ret['verts'])
        bmesh.ops.translate(bm, vec=(x, y, 0.02), verts=ret['verts'])
    drifts = finish_mesh('Drifts', bm, [snow])
    objs = [dome, shell, cap, tunnel_bricks, tunnel_core, doorway, drifts]
    turn(objs, -20)
    camera(objs, yaw=-14, pitch=20, lens=55, fill=0.92)
    render_layers(ui_out('Home'), [('main', objs)])


def ui_Shop():
    """an open treasure chest heaped with crystals"""
    wood, wood_dark, gold = plastic('ChestWood', (185, 105, 50), 0.55), plastic('ChestWoodDark', (130, 70, 35), 0.6), \
        plastic('ChestGold', GOLD, 0.3, metal=0.45, emit=0.1)
    W, D, H = 1.9, 1.2, 0.95
    parts = [((W, D, H), (0, 0, H / 2), (0, 0, 0), 0)]
    for x in (-W / 2 + 0.28, W / 2 - 0.28):                                     # gold straps
        parts.append(((0.2, D + 0.06, H + 0.04), (x, 0, H / 2), (0, 0, 0), 2))
    parts.append(((W + 0.06, D + 0.06, 0.14), (0, 0, H - 0.07), (0, 0, 0), 2))   # gold rim
    parts.append(((W + 0.04, D + 0.04, 0.1), (0, 0, 0.05), (0, 0, 0), 1))        # dark foot
    parts.append(((0.34, 0.14, 0.4), (0, -D / 2 - 0.05, H - 0.3), (0, 0, 0), 2))  # the lock
    body = boxes('ChestBody', parts, [wood, wood_dark, gold], bevel=0.04)
    lid_parts = [((W, D, 0.34), (0, -D / 2, 0.17), (0, 0, 0), 0),
                 ((W + 0.06, D + 0.06, 0.12), (0, -D / 2, 0.06), (0, 0, 0), 2)]
    for x in (-W / 2 + 0.28, W / 2 - 0.28):
        lid_parts.append(((0.2, D + 0.06, 0.38), (x, -D / 2, 0.17), (0, 0, 0), 2))
    lid = boxes('ChestLid', lid_parts, [wood, wood_dark, gold], bevel=0.04)
    lid.location = (0, D / 2, H)
    lid.rotation_euler = (math.radians(-105), 0, 0)
    bpy.context.view_layer.update()
    gems = gem_pile((0, -0.05, H - 0.25), 0.82, 0.5, 0.3, seed=31, density=1.3)
    gems += [gem((0.05, -0.15, H + 0.55), 0.62, (math.radians(10), math.radians(-14), 0.3))]
    gems += [gem((-1.05, -0.75, 0.12), 0.3, (0.3, 1.3, 0.2)), gem((1.1, -0.7, 0.1), 0.26, (1.2, 0.4, 0.8))]
    objs = [body, lid]
    turn(objs + gems, -22)
    camera(objs + gems, yaw=-6, pitch=24, lens=55, fill=0.92)
    render_layers(ui_out('Shop'), [('main', objs + gems)])


def ui_Codes():
    """a gold ticket with a snowflake on it"""
    W, H, notch = 2.4, 1.3, 0.24
    corner = 0.16
    pts = [(-W / 2 + corner, -H / 2), (W / 2 - corner, -H / 2), (W / 2, -H / 2 + corner)]
    for i in range(13):                                       # the right notch
        a = math.radians(-90 + 180 * i / 12)
        pts.append((W / 2 - math.cos(a) * notch, math.sin(a) * notch))
    pts += [(W / 2, H / 2 - corner), (W / 2 - corner, H / 2), (-W / 2 + corner, H / 2), (-W / 2, H / 2 - corner)]
    for i in range(13):                                       # the left notch
        a = math.radians(90 - 180 * i / 12)
        pts.append((-W / 2 + math.cos(a) * notch, math.sin(a) * notch))
    pts.append((-W / 2, -H / 2 + corner))
    ticket = slab('Ticket', pts, 0.22, plastic('Ticket', (255, 200, 60), 0.35, emit=0.12), round_edge=0.07, rot=(90, 0, 0))
    bm = bmesh.new()                                           # the tear line: a row of dashes
    for i in range(5):
        box_into(bm, (0.07, 0.06, 0.16), (-0.42, -0.13, -0.48 + i * 0.24))
    dashes = finish_mesh('Dashes', bm, [plastic('TicketDark', (215, 130, 30), 0.5)], bevel=0.02)
    flake = snowflake('Flake', 0.42, (0.4, -0.14, 0.0), plastic('Flake', (90, 185, 255), 0.3, emit=0.15), thick=0.08)
    star = snowflake('FlakeSmall', 0.2, (-0.82, -0.14, 0.0), plastic('Flake2', (255, 255, 255), 0.3, emit=0.1), thick=0.06)
    objs = [ticket, dashes, flake, star]
    turn(objs, -14, tilt=-16)
    camera(objs, yaw=-6, pitch=14, lens=60, fill=0.92)
    render_layers(ui_out('Codes'), [('main', objs)])


def ui_Advent():
    """the advent calendar's menu button: a chunky red present with a gold ribbon both ways and a big gold bow, a little
    snow on its lid and a small green present tucked beside it"""
    red, gold, green, snow = (plastic('GiftRed', (220, 36, 52), 0.35, emit=0.1), plastic('GiftGold', (255, 200, 50), 0.3, emit=0.12),
                              plastic('GiftGreen', (40, 170, 90), 0.4, emit=0.08), plastic('GiftSnow', (250, 252, 255), 0.6))
    S_, H_ = 1.6, 1.25
    box = boxes('Gift', [((S_, S_, H_), (0, 0, H_ / 2), (0, 0, 0), 0), ((S_ + 0.12, S_ + 0.12, 0.3), (0, 0, H_ + 0.08), (0, 0, 0), 0),
                         ((0.3, S_ + 0.14, H_ + 0.32), (0, 0, (H_ + 0.32) / 2), (0, 0, 0), 1),
                         ((S_ + 0.14, 0.3, H_ + 0.32), (0, 0, (H_ + 0.32) / 2), (0, 0, 0), 1)], [red, gold], bevel=0.06)
    bow = [blob('BowL', (-0.36, 0, H_ + 0.42), 0.32, (1.25, 0.55, 0.8), gold), blob('BowR', (0.36, 0, H_ + 0.42), 0.32, (1.25, 0.55, 0.8), gold),
           blob('Knot', (0, -0.02, H_ + 0.34), 0.17, (1, 1, 1), gold)]
    for b in bow[:2]:
        b.rotation_euler = (0, math.radians(-25 if b.name.startswith('BowL') else 25), 0)
    lumps = [blob('Snow1', (-0.5, -0.45, H_ + 0.25), 0.2, (1.6, 1.2, 0.45), snow), blob('Snow2', (0.55, 0.4, H_ + 0.25), 0.18, (1.4, 1.2, 0.4), snow)]
    small = boxes('GiftSmall', [((0.75, 0.75, 0.62), (1.25, -0.35, 0.31), (0, 0, 0), 0), ((0.16, 0.78, 0.66), (1.25, -0.35, 0.33), (0, 0, 0), 1),
                                ((0.78, 0.16, 0.66), (1.25, -0.35, 0.33), (0, 0, 0), 1)], [green, red], bevel=0.04)
    objs = [box, small] + bow + lumps
    turn(objs, -24)
    camera(objs, yaw=-6, pitch=20, lens=55, fill=0.9)
    render_layers(ui_out('Advent'), [('main', objs)])


def ui_FrostTouch():
    """the pick wrapped in a frost swirl"""
    picks, root = add_pick(3, (0, 0, 0), PICK_ROT)
    pts, radii = [], []
    turns, z0, z1 = 1.6, 0.5, 3.6
    for i in range(80):
        t = i / 79
        a = t * turns * math.tau + 0.6
        r = 0.55 + 0.35 * math.sin(t * math.pi)
        pts.append((math.cos(a) * r, math.sin(a) * r, z0 + (z1 - z0) * t))
        radii.append(0.25 + 0.75 * math.sin(t * math.pi) ** 0.7)
    swirl = slab('Swirl', pts, 0, plastic('Frost', (120, 215, 255), 0.2, emit=0.9, emit_colour=(130, 215, 255)), round_edge=0.11,
                 rot=(0, 0, 0), tube=True, radii=radii)
    swirl.parent = root
    frost = ice_material('FrostChip', cracks=0, alpha=0.7, tint=(120, 200, 245))
    chips = []
    rng = random.Random(4)
    for i in range(7):                                       # ice crusted on the head
        x = rng.uniform(-1.0, 1.0)
        s = shard((x, rng.uniform(-0.2, 0.2), 3.05 + rng.uniform(-0.15, 0.2)), rng.uniform(0.25, 0.4), 70 + i, frost, stretch=1.3)
        s.parent = root
        chips.append(s)
    bpy.context.view_layer.update()
    camera(picks + [swirl] + chips, yaw=0, pitch=8, lens=60, fill=0.9)
    render_layers(ui_out('FrostTouch'), [('main', picks + chips + [swirl])])


def ui_BiggerBurst():
    block = ice_block((0, 0, 0), (1.5, 1.5, 0.55), cracks=1.0, seed=41)
    mat = ice_material('ShardIce', cracks=0, alpha=0.5, tint=(120, 200, 245))
    rim = broken_rim(1.5, 1.5, 0.55, mat, seed=7, count=13, height=0.5)
    gems = [gem((0.0, -0.1, 1.45), 0.7, (math.radians(8), math.radians(-10), 0.3))]
    for i, (deg, r, size) in enumerate(((20, 1.35, 0.42), (48, 1.5, 0.48), (78, 1.75, 0.4), (104, 1.65, 0.46), (133, 1.5, 0.48),
                                        (160, 1.3, 0.42), (64, 0.95, 0.32), (118, 1.0, 0.34))):
        a = math.radians(deg)
        gems.append(gem((math.cos(a) * r * 1.05, -0.15, 0.55 + math.sin(a) * r * 0.95), size,
                        (math.radians(10), -(a - math.pi / 2) * 0.8, 0.4 * i)))
    objs = block + rim + gems
    camera(objs, yaw=-14, pitch=18, lens=50, fill=0.92)
    render_layers(ui_out('BiggerBurst'), [('main', objs)])


def ui_CrystalYield():
    pile = gem_pile((0, 0, 0), 0.95, 0.6, 0.36, seed=51)
    pile += [gem((-0.1, -0.15, 0.95), 0.72, (math.radians(10), math.radians(-14), 0.3))]
    plus = slab('Plus', plus_outline(0.55, 1.5), 0.4, plastic('PlusGreen', GREEN, 0.3, emit=0.12), round_edge=0.12,
                loc=(1.05, -0.9, 1.35), rot=(90, 0, -18), scale=0.8)
    camera(pile + [plus], yaw=-16, pitch=24, lens=55, fill=0.92)
    render_layers(ui_out('CrystalYield'), [('pile', pile), ('plus', [plus])])


def ui_FastSled():
    """a wooden sled on two metal runners, carrying an ice block (the speed streaks are 2D, in compose)"""
    wood, wood_dark = plastic('SledWood', (200, 120, 55), 0.5), plastic('SledWoodDark', (150, 80, 35), 0.55)
    steel = plastic('Runner', (190, 200, 215), 0.25, metal=0.6)
    L, Wd = 2.5, 1.3
    parts = []
    for i, y in enumerate((-0.42, 0.0, 0.42)):
        parts.append(((L, 0.38, 0.12), (0, y, 0.55), (0, 0, 0), i % 2))
    for x in (-0.85, 0.0, 0.85):
        parts.append(((0.2, Wd + 0.1, 0.12), (x, 0, 0.44), (0, 0, 0), 1))
        for y in (-0.55, 0.55):
            parts.append(((0.14, 0.12, 0.38), (x, y, 0.25), (0, 0, 0), 1))
    deck = boxes('SledDeck', parts, [wood, wood_dark], bevel=0.035)
    runner_pts = []
    for i in range(9):
        runner_pts.append((-1.3 + i * 0.28, 0.06))
    for i in range(1, 15):                                  # the curl at the front
        a = math.radians(-90 + i * 18)
        runner_pts.append((1.0 + math.cos(a) * 0.42, 0.48 + math.sin(a) * 0.42))
    runners = []
    for y in (-0.55, 0.55):
        runners.append(slab('Runner', [(x, y, z) for x, z in runner_pts], 0, steel, round_edge=0.075, rot=(0, 0, 0), tube=True))
    block = ice_block((-0.1, 0, 0.61), (1.05, 1.0, 1.0), cracks=0.5, seed=61, pet='SealPup', pet_size=0.75, pet_yaw=-60,
                      orb=(140, 220, 255), orb_strength=5.0, view=(-22, 16))
    objs = [deck] + runners + block
    camera(objs, yaw=-22, pitch=16, lens=55, fill=0.92)
    render_layers(ui_out('FastSled'), [('main', objs)])


def ui_UpgradeBadge():
    arrow = slab('Arrow', arrow_outline(0.62, 1.5, 2.0, 0.9), 0.5, plastic('ArrowGreen', GREEN, 0.3, emit=0.12),
                 round_edge=0.13, rot=(90, 0, -14))
    camera([arrow], yaw=0, pitch=8, lens=60, fill=0.9)
    render_layers(ui_out('UpgradeBadge'), [('main', [arrow])])


# ---------------------------------------------------------------- the Rebirth and Welcome Back screens

def ice_gloss(name, deep=(110, 200, 250), pale=(240, 250, 255), emit=0.35, edge=0.3, rough=0.1, top=0.5, cloud=0.35):
    """opaque glossy toy ice: `deep` where it faces the camera, whitening to `pale` towards its edges (fresnel), on
    up-facing faces and in soft frosty clouds; a little self-light keeps it saturated under the bright lights"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    P = next(n for n in N if n.type == 'BSDF_PRINCIPLED')
    lw = N.new('ShaderNodeLayerWeight')
    lw.inputs['Blend'].default_value = edge
    geo = N.new('ShaderNodeNewGeometry')
    sep = N.new('ShaderNodeSeparateXYZ')
    L.new(geo.outputs['Normal'], sep.inputs[0])
    up = _math(nt, 'MULTIPLY', _math(nt, 'SUBTRACT', sep.outputs['Z'], 0.4, clamp=True), top * 1.7, clamp=True)
    tc = N.new('ShaderNodeTexCoord')
    noise = N.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 2.5
    L.new(tc.outputs['Object'], noise.inputs['Vector'])
    fog = _math(nt, 'MULTIPLY', _math(nt, 'SUBTRACT', noise.outputs['Fac'], 0.5, clamp=True), cloud * 4, clamp=True)
    white = _math(nt, 'MAXIMUM', _math(nt, 'MAXIMUM', _math(nt, 'MULTIPLY', lw.outputs['Facing'], 0.9), up), fog)
    mix = N.new('ShaderNodeMix')
    mix.data_type = 'RGBA'
    mix.inputs[6].default_value = lin(deep)
    mix.inputs[7].default_value = lin(pale)
    L.new(white, mix.inputs['Factor'])
    L.new(mix.outputs[2], P.inputs['Base Color'])
    L.new(mix.outputs[2], P.inputs['Emission Color'])
    P.inputs['Emission Strength'].default_value = emit
    P.inputs['Roughness'].default_value = rough
    for k, v in (('Coat Weight', 1.0), ('Coat Roughness', 0.05), ('Specular IOR Level', 0.7)):
        if k in P.inputs:
            P.inputs[k].default_value = v
    return m


def lava_ice_material(name='CoreIce'):
    """the Frozen Core: glossy black ice with a network of glowing orange veins (Voronoi cell edges)"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    P = next(n for n in N if n.type == 'BSDF_PRINCIPLED')
    tc = N.new('ShaderNodeTexCoord')
    warp = N.new('ShaderNodeTexNoise')
    warp.inputs['Scale'].default_value = 1.6
    L.new(tc.outputs['Object'], warp.inputs['Vector'])
    vec = N.new('ShaderNodeVectorMath')
    vec.operation = 'ADD'
    L.new(tc.outputs['Object'], vec.inputs[0])
    sc = N.new('ShaderNodeVectorMath')
    sc.operation = 'SCALE'
    sc.inputs['Scale'].default_value = 0.35
    L.new(warp.outputs['Color'], sc.inputs[0])
    L.new(sc.outputs[0], vec.inputs[1])
    vor = N.new('ShaderNodeTexVoronoi')
    vor.feature = 'DISTANCE_TO_EDGE'
    vor.inputs['Scale'].default_value = 2.6
    L.new(vec.outputs[0], vor.inputs['Vector'])
    vein = _math(nt, 'SUBTRACT', 1.0, _math(nt, 'DIVIDE', vor.outputs['Distance'], 0.07), clamp=True)
    mix = N.new('ShaderNodeMix')
    mix.data_type = 'RGBA'
    mix.inputs[6].default_value = lin((26, 24, 44))
    mix.inputs[7].default_value = lin((255, 120, 25))
    L.new(vein, mix.inputs['Factor'])
    L.new(mix.outputs[2], P.inputs['Base Color'])
    P.inputs['Emission Color'].default_value = lin((255, 95, 15))
    L.new(_math(nt, 'MULTIPLY', vein, 3.5), P.inputs['Emission Strength'])
    P.inputs['Roughness'].default_value = 0.12
    for k, v in (('Coat Weight', 1.0), ('Coat Roughness', 0.05)):
        if k in P.inputs:
            P.inputs[k].default_value = v
    return m


def rainbow_plastic(name, x0=-0.8, x1=0.8, rough=0.4, emit=0.3):
    """a glossy plastic whose hue runs across it left to right, red at the object's own x0 to violet at x1"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    P = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    tc = nt.nodes.new('ShaderNodeTexCoord')
    sg = nt.nodes.new('ShaderNodeSeparateXYZ')
    nt.links.new(tc.outputs['Object'], sg.inputs[0])
    fac = _math(nt, 'ADD', _math(nt, 'MULTIPLY', _math(nt, 'SUBTRACT', sg.outputs['X'], x0), 0.84 / (x1 - x0)), 0.0, clamp=True)
    col = _rainbow_ramp(nt, fac)
    dim = nt.nodes.new('ShaderNodeVectorMath')
    dim.operation = 'SCALE'
    dim.inputs['Scale'].default_value = 0.45
    nt.links.new(col, dim.inputs[0])
    nt.links.new(dim.outputs[0], P.inputs['Base Color'])
    nt.links.new(col, P.inputs['Emission Color'])
    P.inputs['Emission Strength'].default_value = emit
    P.inputs['Roughness'].default_value = rough
    if 'Coat Weight' in P.inputs:
        P.inputs['Coat Weight'].default_value = 0.3
    return m


def frost_core(radius=0.78, loc=(0, 0, 0), rot=(0.3, 0.2, 0.4), base=(80, 180, 255), glow=(130, 220, 255), emit=0.6):
    """the Frost Core: a faceted, glowing ice-blue gem ball (an icosphere, flat shaded)"""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=radius)
    core = finish_mesh('FrostCore', bm, [plastic('Core', base, 0.08, emit=emit, emit_colour=glow, coat=0.8)], smooth=False)
    core.location, core.rotation_euler = loc, rot
    return core


def move_group(objs, loc=(0, 0, 0), yaw=0.0, scale=1.0):
    """scale, turn (about Z) and move a group of objects together, round the origin"""
    bpy.context.view_layer.update()
    M = Matrix.Translation(Vector(loc)) @ Matrix.Rotation(math.radians(yaw), 4, 'Z') @ Matrix.Scale(scale, 4)
    for o in objs:
        if o.parent is None:
            o.matrix_world = M @ o.matrix_world
    bpy.context.view_layer.update()


def ui_RebirthBadge():
    """two ice circular arrows chasing round a glowing Frost Core"""
    core = frost_core(0.8, base=(60, 165, 255), glow=(110, 210, 255), emit=0.75)
    ice = ice_gloss('IceArrow', deep=(150, 222, 255), pale=(250, 253, 255), emit=0.45, edge=0.35)
    arrows = [slab('RingA', ring_arrow_outline(1.32, 0.34, 15, 165, 0.78, 36), 0.4, ice, 0.12, loc=(0, 0.15, 0), rot=(90, 0, 0)),
              slab('RingB', ring_arrow_outline(1.32, 0.34, 195, 345, 0.78, 36), 0.4, ice, 0.12, loc=(0, 0.15, 0), rot=(90, 0, 0))]
    camera([core] + arrows, yaw=-8, pitch=10, lens=60, fill=0.92)
    render_layers(ui_out('RebirthBadge'), [('arrows', arrows), ('core', [core])])


def ui_FrostCore():
    """the Frost Core alone, with three tiny ice shards floating round it"""
    core = frost_core(0.8, base=(60, 165, 255), glow=(110, 210, 255), emit=0.75)
    ice = ice_gloss('Shard', deep=(90, 200, 255), pale=(225, 248, 255), emit=0.45, edge=0.4)
    shards = [shard((1.1, -0.2, 0.82), 0.5, 5, ice, stretch=1.5, rot=(0.3, 0.6, 0.5)),
              shard((-1.15, -0.1, 0.42), 0.4, 8, ice, stretch=1.5, rot=(0.2, -0.5, 0.3)),
              shard((0.95, -0.3, -0.85), 0.36, 11, ice, stretch=1.4, rot=(0.9, 0.4, 0.2))]
    camera([core] + shards, yaw=-6, pitch=10, lens=60, fill=0.92)
    render_layers(ui_out('FrostCore'), [('shards', shards), ('core', [core])])


def shield_outline(W=1.0, top=1.0, arch=0.1, r=0.26, side_end=0.0, tip=-1.32):
    """a chunky heater shield, counter-clockwise: a gently arched top, rounded corners, straight sides curving in
    to a point at the bottom"""
    right = []
    p0, c, p1 = Vector((0, tip)), Vector((W * 0.92, tip + 0.62)), Vector((W, side_end))
    for i in range(1, 17):                                   # the lower curve, tip -> side (a quadratic bezier)
        t = i / 16
        right.append(tuple((1 - t) ** 2 * p0 + 2 * (1 - t) * t * c + t * t * p1))
    right.append((W, top - r))                                # the straight side
    for i in range(1, 9):                                    # the rounded corner
        a = math.radians(90 * i / 8)
        right.append((W - r + math.cos(a) * r, top - r + math.sin(a) * r))
    for i in range(1, 9):                                    # the arched top, corner -> middle
        x = (W - r) * (1 - i / 8)
        right.append((x, top + arch * (1 - (x / (W - r)) ** 2)))
    left = [(-x, y) for x, y in reversed(right[:-1])]
    return [(0.0, tip)] + right + left


def star_outline(r=0.5, inner=0.5, n=5, rot=90.0):
    return [(math.cos(math.radians(rot + i * 180 / n)) * (r if i % 2 == 0 else r * inner),
             math.sin(math.radians(rot + i * 180 / n)) * (r if i % 2 == 0 else r * inner)) for i in range(n * 2)]


# rank -> (shield colour or 'rainbow', star count); stars: (x, z, outer radius) on the face, by count
# (the stars step up at the big unlocks: 3 for ranks 3-5, 4 for 6-9, 5 for 10; the shield is the rank's colour)
RANK_LOOKS = {0: ((118, 134, 162), 0), 1: ((150, 215, 255), 1), 2: ((60, 210, 190), 2), 3: ((175, 110, 255), 3),
              4: ((120, 240, 170), 3), 5: ((255, 130, 170), 3), 6: ((255, 205, 60), 4), 7: ((80, 120, 255), 4),
              8: ((235, 60, 80), 4), 9: ('platinum', 4), 10: ('rainbow', 5)}
STAR_LAYOUTS = {1: [(0, 0.05, 0.5)],
                2: [(-0.37, 0.08, 0.3), (0.37, 0.08, 0.3)],
                3: [(0, 0.38, 0.25), (-0.4, -0.13, 0.25), (0.4, -0.13, 0.25)],
                4: [(-0.36, 0.4, 0.21), (0.36, 0.4, 0.21), (-0.36, -0.2, 0.21), (0.36, -0.2, 0.21)],
                5: [(-0.52, 0.4, 0.17), (0, 0.5, 0.17), (0.52, 0.4, 0.17), (-0.27, -0.12, 0.17), (0.27, -0.12, 0.17)]}


def _rank_badge(rank):
    colour, count = RANK_LOOKS[rank]
    outline = shield_outline()
    cy = -0.16
    rim_emit = 0.15
    if colour == 'rainbow':
        face_mat, rim_col = rainbow_plastic('Face'), (245, 240, 255)
    elif colour == 'platinum':    # icy platinum (rank 9): a white face glowing cyan, a bright cyan rim; reads above gold
        face_mat = plastic('Face', (228, 244, 252), 0.22, metal=0.35, emit=0.32, emit_colour=(110, 225, 255), coat=0.9)
        rim_col, rim_emit = (140, 232, 255), 0.45
    else:     # a darker base than the target colour: the icon lights are bright and would bleach it (gold less so)
        k = 0.88 if rank == 6 else 0.72
        face_mat = plastic('Face', tuple(int(c * k) for c in colour), 0.32, emit=0.14 if rank == 6 else 0.1, emit_colour=colour, coat=0.6)
        rim_col = tuple(int(c + (255 - c) * 0.5) for c in colour)
    back = slab('ShieldRim', outline, 0.36, plastic('Rim', rim_col, 0.25, emit=rim_emit, coat=0.9), round_edge=0.1)
    inset = [(x * 0.79, cy + (y - cy) * 0.79) for x, y in outline]
    face = slab('ShieldFace', inset, 0.3, face_mat, round_edge=0.09, loc=(0, -0.08, 0))
    objs = [back, face]
    front_y = -0.08 - 0.15 - 0.04
    star_mat = plastic('Star', (255, 255, 255), 0.3, emit=0.3, emit_colour=(190, 245, 255)) if colour == 'platinum' else         plastic('Star', (255, 255, 255), 0.3, emit=0.12) if rank in (6, 10) else \
        plastic('Star', (255, 212, 60), 0.25, metal=0.3, emit=0.15)
    stars = [slab('Star', star_outline(r, 0.5), 0.14, star_mat, round_edge=0.045, loc=(x, front_y, z))
             for x, z, r in STAR_LAYOUTS.get(count, [])]
    if count:
        flake_col = (40, 175, 235) if colour == 'platinum' else (255, 255, 255)    # (white vanished on platinum)
        flake = snowflake('Flake', 0.17, (0, front_y + 0.02, -0.7), plastic('Flake', flake_col, 0.3, emit=0.15), thick=0.06)
    else:
        flake = snowflake('Flake', 0.5, (0, front_y + 0.02, cy + 0.06), plastic('Flake', (205, 218, 238), 0.3, emit=0.12), thick=0.09)
    objs.append(flake)
    turn(objs + stars, -12)
    camera(objs + stars, yaw=-4, pitch=6, lens=60, fill=0.92, points=world_points([back]))
    render_layers(ui_out('Rank%d' % rank), [('shield', objs)] + ([('stars', stars)] if stars else []))


for _r in RANK_LOOKS:
    globals()['ui_Rank%d' % _r] = (lambda r: (lambda: _rank_badge(r)))(_r)


def ui_Luck():
    leaf = plastic('CloverLeaf', (40, 170, 60), 0.32, emit=0.22, emit_colour=(90, 235, 110), coat=0.8)
    gold = plastic('CloverRim', (255, 205, 60), 0.25, metal=0.4, emit=0.15)
    c = clover('Clover', 1.6, (0, 0, 0), leaf, gold, depth=0.2)
    turn([c], -14)
    camera([c], yaw=-6, pitch=8, lens=60, fill=0.9)
    render_layers(ui_out('Luck'), [('main', [c])])


def ice_pedestal(radius=0.8, height=0.34):
    """a round ice pedestal with a glowing ring round its top"""
    bm = bmesh.new()
    cyl_into(bm, radius, height, (0, 0, height / 2), segments=48)
    ped = finish_mesh('Pedestal', bm, [ice_gloss('Pedestal', deep=(55, 150, 240), pale=(170, 225, 255), emit=0.3, top=0.25, cloud=0.2)],
                      bevel=0.08)
    ring_pts = [(math.cos(a) * radius * 0.8, math.sin(a) * radius * 0.8, height + 0.01)
                for a in (i / 48 * math.tau for i in range(48))]
    ring = slab('GlowRing', ring_pts, 0, plastic('Glow', (150, 240, 255), 0.3, emit=3.0, emit_colour=(90, 225, 255)),
                round_edge=0.06, rot=(0, 0, 0), tube=True, closed=True)
    return [ped, ring]


def ui_UnlockPetSlot():
    """a pet on a glowing ice pedestal, a green plus: a new pet slot opens"""
    ped = ice_pedestal(0.72, 0.3)
    pet = add_pet('ArcticFoxKit', (0, 0, 0.3), yaw=-28, size=1.4, clip='Idle', frame=0)
    plus = slab('Plus', plus_outline(0.55, 1.5), 0.4, plastic('PlusGreen', GREEN, 0.3, emit=0.12), round_edge=0.12,
                loc=(1.0, -0.6, 1.45), rot=(90, 0, -14), scale=0.52)
    camera(ped + [pet, plus], yaw=-10, pitch=16, lens=55, fill=0.92)
    render_layers(ui_out('UnlockPetSlot'), [('main', ped + [pet]), ('plus', [plus])])


def ui_UnlockLayer():
    """a cut-away stack of three ice layers (pale, deep blue, the Frozen Core's black ice with orange veins) and a
    green down-arrow: a deeper ice layer opens"""
    W, D = 1.7, 1.3
    mats = [lava_ice_material(), ice_gloss('MidIce', deep=(30, 100, 220), pale=(120, 185, 255), emit=0.3, cloud=0.25),
            ice_gloss('TopIce', deep=(160, 220, 255), pale=(248, 252, 255), emit=0.3)]
    layers, z = [], 0.0
    for i, h in enumerate((0.58, 0.5, 0.46)):
        inset = 0.0
        bm = bmesh.new()
        box_into(bm, (W - inset, D - inset, h), (0, 0, z + h / 2))
        layers.append(finish_mesh('Layer%d' % i, bm, [mats[i]], bevel=0.07))
        z += h + 0.035
    arrow = [(x, -y) for x, y in reversed(arrow_outline(0.5, 1.2, 1.55, 0.7))]
    arrow = slab('Down', arrow, 0.4, plastic('ArrowGreen', GREEN, 0.3, emit=0.12), round_edge=0.12,
                 loc=(1.55, -0.55, 1.6), rot=(90, 0, 0))
    turn(layers + [arrow], -28)
    camera(layers + [arrow], yaw=-6, pitch=20, lens=55, fill=0.92)
    render_layers(ui_out('UnlockLayer'), [('stack', layers), ('arrow', [arrow])])


def ui_IceBlock():
    """the rounded ice block with a creature silhouette inside: block level"""
    block = ice_block((0, 0, 0), (1.1, 1.0, 1.1), cracks=0.3, seed=71, pet='SnowBunny', pet_size=0.8, pet_yaw=-24,
                      pet_clip='Cheer', pet_frame=CHEER['SnowBunny'], orb=(140, 220, 255), orb_strength=5.0, view=(-24, 18))
    bev = block[0].modifiers['Bevel']
    bev.width, bev.segments = 0.17, 4
    camera(block, yaw=-24, pitch=18, lens=55, fill=0.9)
    render_layers(ui_out('IceBlock'), [('main', block)])


def ui_LuckPotionCut():
    """the Luck Potion bottle alone, the shop icon's own model with no box or words (the daily calendar's tiles)"""
    objs = _luck_potion()
    camera(objs, yaw=-14, pitch=10, lens=55, fill=0.9)
    render_layers(ui_out('LuckPotionCut'), [('main', objs)])


def ui_CrystalPile():
    """a big generous heap of crystals with a big one on top"""
    pile = gem_pile((0, 0, 0), 1.15, 1.05, 0.36, seed=55, density=1.15)
    pile += [gem((-0.05, -0.25, 1.55), 1.0, (math.radians(10), math.radians(-14), 0.3)),
             gem((-0.55, -0.55, 0.95), 0.58, (math.radians(-14), math.radians(-32), 1.2)),
             gem((0.58, -0.5, 0.88), 0.56, (math.radians(16), math.radians(30), 0.5)),
             gem((-1.25, -0.8, 0.14), 0.34, (0.3, 1.3, 0.2)), gem((1.3, -0.7, 0.12), 0.32, (1.2, 0.4, 0.8))]
    camera(pile, yaw=-16, pitch=20, lens=55, fill=0.92)
    render_layers(ui_out('CrystalPile'), [('main', pile)])


def ui_RobuxItems():
    """a purple gift box with a gold ribbon and bow"""
    purple, lid_purple = plastic('Box', (150, 70, 235), 0.3, emit=0.15), plastic('Lid', (175, 105, 250), 0.3, emit=0.15)
    gold = plastic('Ribbon', GOLD, 0.28, metal=0.4, emit=0.14)
    W, H, LH = 1.5, 1.05, 0.34
    body = boxes('GiftBox', [((W, W, H), (0, 0, H / 2), (0, 0, 0), 0),
                             ((0.32, W + 0.03, H), (0, 0, H / 2), (0, 0, 0), 1),
                             ((W + 0.03, 0.32, H), (0, 0, H / 2), (0, 0, 0), 1)], [purple, gold], bevel=0.05)
    lid = boxes('GiftLid', [((W + 0.14, W + 0.14, LH), (0, 0, H + LH / 2 - 0.02), (0, 0, 0), 0),
                            ((0.34, W + 0.17, LH + 0.02), (0, 0, H + LH / 2 - 0.02), (0, 0, 0), 1),
                            ((W + 0.17, 0.34, LH + 0.02), (0, 0, H + LH / 2 - 0.02), (0, 0, 0), 1)], [lid_purple, gold], bevel=0.05)
    knot_z = H + LH + 0.06
    loops = []
    for ang in (35, 145):
        pts = []
        for i in range(40):
            phi = -math.pi / 2 + math.pi * i / 40
            rr = 0.78 * math.cos(phi)
            u, v = rr * math.cos(phi), rr * math.sin(phi) * 0.6
            a = math.radians(ang)
            pts.append((u * math.cos(a) - v * math.sin(a), 0.0, u * math.sin(a) + v * math.cos(a)))
        lp = slab('BowLoop', pts, 0, gold, round_edge=0.11, loc=(0, 0, knot_z), rot=(0, 0, 0), tube=True, closed=True)
        lp.scale = (1, 2.1, 1)
        loops.append(lp)
    bm = bmesh.new()
    ret = bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=0.2)
    bmesh.ops.scale(bm, vec=(1.0, 1.25, 0.95), verts=ret['verts'])
    knot = finish_mesh('Knot', bm, [gold])
    knot.location = (0, 0, knot_z)
    objs = [body, lid, knot] + loops
    turn(objs, -30)
    camera(objs, yaw=-8, pitch=22, lens=55, fill=0.92)
    render_layers(ui_out('RobuxItems'), [('main', objs)])


def alarm_clock(badge=True):
    """a round alarm clock, its face toward -Y and centred on the origin (body radius 1): an ice-blue body, a white
    face with dark hands at 10:10, two gold bells on top, little feet; badge=True adds a snowflake badge over its
    lower right. Returns (clock objects, badge objects)."""
    body_mat = ice_gloss('ClockBody', deep=(80, 175, 250), pale=(215, 240, 255), emit=0.3, cloud=0.2)
    face_mat = plastic('ClockFace', (252, 253, 255), 0.4, emit=0.18)
    ink = plastic('ClockHands', (28, 32, 66), 0.4)
    gold = plastic('ClockGold', GOLD, 0.3, metal=0.45, emit=0.12)
    marks = plastic('ClockMarks', (70, 130, 210), 0.4, emit=0.1)
    feet_mat = plastic('ClockFeet', (50, 110, 205), 0.35, emit=0.1)
    bm = bmesh.new()
    cyl_into(bm, 1.0, 0.62, (0, 0, 0), (90, 0, 0), segments=64)
    body = finish_mesh('ClockBody', bm, [body_mat], bevel=0.15, segments=4)
    bm = bmesh.new()
    cyl_into(bm, 0.8, 0.08, (0, -0.3, 0), (90, 0, 0), segments=64)
    face = finish_mesh('ClockFace', bm, [face_mat], bevel=0.02)
    fy = -0.36
    bm = bmesh.new()
    for k in range(12):
        a = math.radians(k * 30)
        big = k % 3 == 0
        cyl_into(bm, 0.075 if big else 0.042, 0.04, (math.sin(a) * 0.64, fy + 0.02, math.cos(a) * 0.64), (90, 0, 0), segments=16)
    ticks = finish_mesh('ClockMarks', bm, [marks], bevel=0.01)
    bm = bmesh.new()
    for a_deg, length, width in ((305, 0.42, 0.13), (60, 0.6, 0.095)):         # 10:10, clockwise from 12
        a = math.radians(a_deg)
        box_into(bm, (length, 0.05, width), (math.sin(a) * length / 2, fy - 0.01, math.cos(a) * length / 2), (0, a_deg - 90, 0))
    hands = finish_mesh('ClockHands', bm, [ink], bevel=0.02)
    bm = bmesh.new()
    cyl_into(bm, 0.1, 0.07, (0, fy - 0.05, 0), (90, 0, 0), segments=20)
    cap = finish_mesh('ClockCap', bm, [gold], bevel=0.02)
    parts = [body, face, ticks, hands, cap]
    for s in (-1, 1):                                                            # the two bells, tilted outward
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=28, v_segments=14, radius=0.42)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, -1), clear_outer=True)
        cyl_into(bm, 0.43, 0.06, (0, 0, 0.0), segments=28)                       # the bell's lip
        cyl_into(bm, 0.07, 0.16, (0, 0, 0.46), segments=12)                      # the knob on top
        bell = finish_mesh('Bell', bm, [gold], bevel=0.0)
        a = math.radians(40)
        bell.location = (s * math.sin(a) * 0.98, 0.04, math.cos(a) * 0.98)
        bell.rotation_euler = (0, s * a, 0)
        bell.scale = (1, 1, 0.9)
        parts.append(bell)
        bm = bmesh.new()                                                         # a little foot
        a = math.radians(142)
        d = Vector((s * math.sin(a), 0, math.cos(a)))
        cyl_into(bm, 0.085, 0.34, tuple(d * 1.08), (0, math.degrees(s * a), 0), segments=12)
        ret = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=8, radius=0.15)
        bmesh.ops.translate(bm, vec=tuple(d * 1.26), verts=ret['verts'])
        parts.append(finish_mesh('Foot', bm, [feet_mat]))
    bm = bmesh.new()                                                             # the striker between the bells
    cyl_into(bm, 0.06, 0.26, (0, 0.04, 1.08), segments=12)
    ret = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=8, radius=0.11)
    bmesh.ops.translate(bm, vec=(0, 0.04, 1.24), verts=ret['verts'])
    parts.append(finish_mesh('Striker', bm, [gold]))
    extra = []
    if badge:
        bx, by, bz = 0.78, -0.62, -0.72
        bm = bmesh.new()
        cyl_into(bm, 0.44, 0.18, (bx, by, bz), (90, 0, 0), segments=40)
        disc = finish_mesh('Badge', bm, [plastic('BadgeCyan', (40, 185, 255), 0.25, emit=0.35, emit_colour=(80, 210, 255), coat=0.9)],
                           bevel=0.06)
        flake = snowflake('BadgeFlake', 0.3, (bx, by - 0.11, bz), plastic('BadgeFlake', (255, 255, 255), 0.3, emit=0.2), thick=0.06)
        extra = [disc, flake]
    bpy.context.view_layer.update()
    return parts, extra


def ui_WelcomeClock():
    clock, badge = alarm_clock()
    camera(clock + badge, yaw=-12, pitch=8, lens=60, fill=0.92)
    render_layers(ui_out('WelcomeClock'), [('clock', clock), ('badge', badge)])


# ---------------------------------------------------------------- pet cards, the Ice Comet, the six ice layers,
# Shatter Now, the crystal counter, the empty state and the 18 creature portraits

def veined_ice(name, deep, pale, vein, core=None, edge=0.3, top=0.5, cloud=0.2, emit=0.25, scale=2.6, width=0.07,
               strength=3.5, warp=0.35, inner=None, rough=0.12, core_share=0.4):
    """ice_gloss's colouring (deep facing the camera, pale at the edges and on top) with a network of glowing veins
    over it (warped Voronoi cell edges): `vein` along them, an optional brighter `core` colour down their middle
    (core_share of their width);
    inner=(colour, amount) adds a light from inside, strongest at the middle of the object (its own coordinates
    centred on the origin, about 1 across)"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    P = next(n for n in N if n.type == 'BSDF_PRINCIPLED')
    lw = N.new('ShaderNodeLayerWeight')
    lw.inputs['Blend'].default_value = edge
    geo = N.new('ShaderNodeNewGeometry')
    sep = N.new('ShaderNodeSeparateXYZ')
    L.new(geo.outputs['Normal'], sep.inputs[0])
    up = _math(nt, 'MULTIPLY', _math(nt, 'SUBTRACT', sep.outputs['Z'], 0.4, clamp=True), top * 1.7, clamp=True)
    tc = N.new('ShaderNodeTexCoord')
    noise = N.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 2.5
    L.new(tc.outputs['Object'], noise.inputs['Vector'])
    fog = _math(nt, 'MULTIPLY', _math(nt, 'SUBTRACT', noise.outputs['Fac'], 0.5, clamp=True), cloud * 4, clamp=True)
    white = _math(nt, 'MAXIMUM', _math(nt, 'MAXIMUM', _math(nt, 'MULTIPLY', lw.outputs['Facing'], 0.9), up), fog)
    base = N.new('ShaderNodeMix')
    base.data_type = 'RGBA'
    base.inputs[6].default_value = lin(deep)
    base.inputs[7].default_value = lin(pale)
    L.new(white, base.inputs['Factor'])
    colour = base.outputs[2]
    if inner:
        dist = N.new('ShaderNodeVectorMath')
        dist.operation = 'LENGTH'
        L.new(tc.outputs['Object'], dist.inputs[0])
        glow = _math(nt, 'MULTIPLY', _math(nt, 'SUBTRACT', 1.0, _math(nt, 'DIVIDE', dist.outputs['Value'], 0.75), clamp=True), inner[1], clamp=True)
        im = N.new('ShaderNodeMix')
        im.data_type = 'RGBA'
        L.new(colour, im.inputs[6])
        im.inputs[7].default_value = lin(inner[0])
        L.new(glow, im.inputs['Factor'])
        colour = im.outputs[2]
    warp_tex = N.new('ShaderNodeTexNoise')
    warp_tex.inputs['Scale'].default_value = 1.6
    L.new(tc.outputs['Object'], warp_tex.inputs['Vector'])
    sc = N.new('ShaderNodeVectorMath')
    sc.operation = 'SCALE'
    sc.inputs['Scale'].default_value = warp
    L.new(warp_tex.outputs['Color'], sc.inputs[0])
    vec = N.new('ShaderNodeVectorMath')
    vec.operation = 'ADD'
    L.new(tc.outputs['Object'], vec.inputs[0])
    L.new(sc.outputs[0], vec.inputs[1])
    vor = N.new('ShaderNodeTexVoronoi')
    vor.feature = 'DISTANCE_TO_EDGE'
    vor.inputs['Scale'].default_value = scale
    L.new(vec.outputs[0], vor.inputs['Vector'])
    v = _math(nt, 'SUBTRACT', 1.0, _math(nt, 'DIVIDE', vor.outputs['Distance'], width), clamp=True)
    vein_col = N.new('ShaderNodeMix')
    vein_col.data_type = 'RGBA'
    vein_col.inputs[6].default_value = lin(vein)
    vein_col.inputs[7].default_value = lin(core or vein)
    L.new(_math(nt, 'SUBTRACT', 1.0, _math(nt, 'DIVIDE', vor.outputs['Distance'], width * core_share), clamp=True), vein_col.inputs['Factor'])
    out = N.new('ShaderNodeMix')
    out.data_type = 'RGBA'
    L.new(colour, out.inputs[6])
    L.new(vein_col.outputs[2], out.inputs[7])
    L.new(v, out.inputs['Factor'])
    L.new(out.outputs[2], P.inputs['Base Color'])
    L.new(out.outputs[2], P.inputs['Emission Color'])
    L.new(_math(nt, 'ADD', emit, _math(nt, 'MULTIPLY', v, strength - emit)), P.inputs['Emission Strength'])
    P.inputs['Roughness'].default_value = rough
    for k, val in (('Coat Weight', 1.0), ('Coat Roughness', 0.05), ('Specular IOR Level', 0.7)):
        if k in P.inputs:
            P.inputs[k].default_value = val
    return m


def snow_material(name, colour=(236, 243, 252), shade=(200, 220, 245), emit=0.2, top=None):
    """matte packed snow: `colour`, turning a cooler `shade` towards its edges (fresnel), `top` on up-facing
    faces (if given), a soft lumpy bump"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    P = next(n for n in N if n.type == 'BSDF_PRINCIPLED')
    lw = N.new('ShaderNodeLayerWeight')
    lw.inputs['Blend'].default_value = 0.35
    mix = N.new('ShaderNodeMix')
    mix.data_type = 'RGBA'
    mix.inputs[6].default_value = lin(colour)
    mix.inputs[7].default_value = lin(shade)
    L.new(lw.outputs['Facing'], mix.inputs['Factor'])
    col = mix.outputs[2]
    if top:
        geo = N.new('ShaderNodeNewGeometry')
        sep = N.new('ShaderNodeSeparateXYZ')
        L.new(geo.outputs['Normal'], sep.inputs[0])
        up = N.new('ShaderNodeMix')
        up.data_type = 'RGBA'
        L.new(col, up.inputs[6])
        up.inputs[7].default_value = lin(top)
        L.new(_math(nt, 'MULTIPLY', _math(nt, 'SUBTRACT', sep.outputs['Z'], 0.45, clamp=True), 2.5, clamp=True), up.inputs['Factor'])
        col = up.outputs[2]
    L.new(col, P.inputs['Base Color'])
    L.new(col, P.inputs['Emission Color'])
    P.inputs['Emission Strength'].default_value = emit
    P.inputs['Roughness'].default_value = 0.85
    tc = N.new('ShaderNodeTexCoord')
    noise = N.new('ShaderNodeTexNoise')
    noise.inputs['Scale'].default_value = 9.0
    L.new(tc.outputs['Object'], noise.inputs['Vector'])
    bump = N.new('ShaderNodeBump')
    bump.inputs['Strength'].default_value = 0.25
    L.new(noise.outputs['Fac'], bump.inputs['Height'])
    L.new(bump.outputs['Normal'], P.inputs['Normal'])
    if 'Coat Weight' in P.inputs:
        P.inputs['Coat Weight'].default_value = 0.0
    return m


def round_block(name, size, mat, bevel=0.17, segments=4):
    """a bevelled box centred on its own origin (its own coordinates run -size/2 .. size/2), standing on z = 0"""
    sx, sy, sz = size
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((sx, sy, sz, 1)))
    ob = finish_mesh(name, bm, [mat], bevel=bevel, segments=segments)
    ob.location = (0, 0, sz / 2)
    bpy.context.view_layer.update()
    return ob


def blob(name, loc, radius, squash, mat, segments=20):
    """a squashed sphere (a snow lump, a bubble): squash = (x, y, z) scale"""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=segments // 2, radius=radius)
    ob = finish_mesh(name, bm, [mat])
    ob.location, ob.scale = loc, squash
    return ob


def crystal_spike(name, loc, radius, length, rot_deg, mat, tip=1.5):
    """a six-sided crystal point: a prism `length` long with a pyramid tip (tip x radius long), its foot at loc,
    pointing up its own Z before rot (degrees)"""
    bm = bmesh.new()
    h = length - radius * tip
    lo = [bm.verts.new((radius * math.cos(i * math.tau / 6), radius * math.sin(i * math.tau / 6), -0.3)) for i in range(6)]
    hi = [bm.verts.new((radius * math.cos(i * math.tau / 6), radius * math.sin(i * math.tau / 6), h)) for i in range(6)]
    apex = bm.verts.new((0, 0, length))
    for i in range(6):
        j = (i + 1) % 6
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
        bm.faces.new((hi[i], hi[j], apex))
    bm.faces.new(list(reversed(lo)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = finish_mesh(name, bm, [mat], smooth=False)
    ob.location = loc
    ob.rotation_euler = [math.radians(a) for a in rot_deg]
    return ob


def group_transform(objs, M):
    bpy.context.view_layer.update()
    for o in objs:
        if o.parent is None:
            o.matrix_world = M @ o.matrix_world
    bpy.context.view_layer.update()


def steel_pick():
    """a chunky steel ice pick: a curved, double-pointed head along X (its points curving down) on a short thick
    wooden handle running down -Z from the head's middle. Returns (objects, the -X point's tip)"""
    steel = plastic('Steel', (128, 144, 172), 0.26, metal=0.6, emit=0.05)
    collar = plastic('SteelDark', (74, 84, 108), 0.32, metal=0.5, emit=0.04)
    wood = plastic('Handle', (178, 104, 52), 0.5, emit=0.05)
    grip = plastic('Grip', (112, 60, 34), 0.6)
    Lh, A, D, T = 1.2, 0.42, 0.08, 0.4
    top, bot = [], []
    n = 32
    for i in range(n + 1):
        t = -1 + 2 * i / n
        yc = A * (1 - t * t) - D
        th = T * max(0.0, 1 - abs(t) ** 3.5) ** 0.6           # about as thick all along, then sharp points
        top.append((t * Lh, yc + th / 2))
        bot.append((t * Lh, yc - th / 2))
    outline = bot + list(reversed(top))[1:-1]
    head = slab('PickHead', outline, 0.42, steel, round_edge=0.09, rot=(90, 0, 0))
    collar_ob = boxes('Collar', [((0.5, 0.56, 0.66), (0, 0, 0.18), (0, 0, 0), 0)], [collar], bevel=0.07)
    bm = bmesh.new()
    cyl_into(bm, 0.15, 2.1, (0, 0, -1.03), segments=16)
    handle = finish_mesh('Handle', bm, [wood], bevel=0.04)
    bm = bmesh.new()
    cyl_into(bm, 0.175, 0.6, (0, 0, -1.78), segments=16)
    grip_ob = finish_mesh('Grip', bm, [grip], bevel=0.05)
    return [head, collar_ob, handle, grip_ob], Vector((-Lh, 0, -D))


def ui_Breaking():
    """a steel ice pick swung down at an angle (the hands up right, the head down left), its lower point striking;
    compose_ui draws the impact star at that point"""
    objs, tip = steel_pick()
    M = Matrix.Rotation(math.radians(-135), 4, 'Y')
    group_transform(objs, M)
    tip = M @ tip
    ice = ice_gloss('Chip', deep=(110, 205, 255), pale=(240, 252, 255), emit=0.45, edge=0.4)
    chips = []
    for dx, dz, s, seed in ((0.62, 0.42, 0.4, 3), (-0.62, -0.05, 0.34, 7), (0.78, -0.12, 0.28, 11), (0.2, 0.82, 0.26, 17)):
        chips.append(shard(tip + Vector((dx, -0.5, dz)), s, seed, ice, stretch=1.25))
    camera(objs + chips, yaw=-10, pitch=8, lens=60, fill=0.9)
    render_layers(ui_out('Breaking'), [('main', objs), ('chips', chips)], {'tip': tip})


def ui_IceComet():
    """a chunky faceted icy rock with glowing cyan-and-gold cracks; compose_ui adds the tail toward the upper right"""
    rng = random.Random(14)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    for v in bm.verts:
        v.co *= 1 + rng.uniform(-0.13, 0.13)
    mat = veined_ice('CometRock', deep=(45, 105, 215), pale=(170, 215, 255), vein=(40, 215, 255), core=(255, 175, 20),
                     edge=0.25, top=0.0, cloud=0.25, emit=0.3, scale=1.15, width=0.12, strength=2.2, warp=0.5, core_share=0.55)
    frost = snow_material('Frost', colour=(250, 253, 255), shade=(200, 228, 255), emit=0.3)
    bm.normal_update()
    for f in bm.faces:                  # frost on the facets that face up
        f.material_index = 1 if f.normal.z > 0.78 else 0
    rock = finish_mesh('Rock', bm, [mat, frost], smooth=False)
    rock.scale = (1.12, 1.0, 0.92)
    rock.rotation_euler = (0.12, 0.05, 0.5)
    bpy.context.view_layer.update()
    camera([rock], yaw=-10, pitch=14, lens=60, fill=0.9)
    render_layers(ui_out('IceComet'), [('rock', [rock])])


# the six ice layers: one block shape and one camera; the composer keeps the framing (fixed) so all six match
LAYER_BLOCK = (1.12, 1.0, 1.0)
LAYER_VIEW = dict(yaw=-26, pitch=24, lens=55, fill=0.8)


def _layer_frame():
    return bbox_points((-0.56, -0.5, 0.0), (0.56, 0.5, 1.2))


def _layer_finish(n, objs, extra=()):
    camera(objs, points=_layer_frame(), **LAYER_VIEW)
    render_layers(ui_out('Layer%d' % n), [('block', objs)] + list(extra))


def ui_Layer1():
    """Fresh Snow: a packed snow block (white on top, cool blue-grey sides), a soft drift heaped on top"""
    block = round_block('Block', LAYER_BLOCK, snow_material('Snow', colour=(196, 214, 240), shade=(150, 178, 225), emit=0.05,
                                                          top=(248, 251, 255)), bevel=0.2, segments=5)
    drift_mat = snow_material('Drift', colour=(225, 236, 252), shade=(175, 200, 240), emit=0.08, top=(255, 255, 255))
    sx, sy, sz = LAYER_BLOCK
    drifts = [blob('Drift', (x, y, sz + z), r, sq, drift_mat, 28) for x, y, z, r, sq in (
        (-0.18, 0.12, 0.0, 0.34, (1.15, 1.1, 0.78)), (0.22, 0.06, -0.03, 0.27, (1.15, 1.15, 0.62)),
        (-0.06, -0.2, -0.04, 0.25, (1.3, 1.0, 0.56)), (0.3, -0.27, -0.05, 0.15, (1.2, 1.1, 0.62)))]
    _layer_finish(1, [block] + drifts)


def ui_Layer2():
    """Blue Ice: clear pale blue, with two white shine streaks across its front"""
    block = round_block('Block', LAYER_BLOCK, ice_gloss('BlueIce', deep=(105, 170, 250), pale=(215, 236, 255), emit=0.4, edge=0.3,
                                                        cloud=0.15), bevel=0.17)
    shine = plastic('Shine', (255, 255, 255), 0.3, emit=1.0)
    sx, sy, sz = LAYER_BLOCK
    y = -sy / 2 - 0.012
    streaks = boxes('Shine', [((0.13, 0.02, 0.62), (-0.2, y, sz * 0.58), (0, 42, 0), 0),
                              ((0.06, 0.02, 0.4), (0.02, y, sz * 0.66), (0, 42, 0), 0)], [shine], bevel=0.02)
    side = boxes('ShineSide', [((0.02, 0.1, 0.5), (-sx / 2 - 0.012, -0.05, sz * 0.58), (-42, 0, 0), 0)], [shine], bevel=0.008)
    _layer_finish(2, [block, streaks, side])


def ui_Layer3():
    """Ancient Ice: deep blue with bubbles trapped near its surface"""
    block = round_block('Block', LAYER_BLOCK, ice_gloss('AncientIce', deep=(30, 70, 185), pale=(95, 150, 240), emit=0.3, edge=0.3,
                                                        cloud=0.2), bevel=0.17)
    # a bubble: a flat lens, blue in the middle and white round its rim (fresnel), with a white glint up left
    bub = ice_gloss('Bubble', deep=(70, 130, 235), pale=(255, 255, 255), emit=0.5, edge=0.75, top=0.0, cloud=0.0)
    glint = plastic('Glint', (255, 255, 255), 0.3, emit=1.2)
    sx, sy, sz = LAYER_BLOCK
    bubbles = []
    spots = {'-Y': [(-0.24, 0.32, 0.15), (0.2, 0.6, 0.11), (0.3, 0.2, 0.07), (-0.02, 0.1, 0.05), (-0.3, 0.74, 0.06),
                    (0.0, 0.42, 0.04), (0.36, 0.8, 0.04)],
             '-X': [(0.16, 0.36, 0.12), (-0.2, 0.66, 0.07), (-0.24, 0.2, 0.05), (0.3, 0.78, 0.04)],
             '+Z': [(-0.22, 0.12, 0.1), (0.24, -0.2, 0.06), (0.2, 0.25, 0.04)]}
    for face, pts in spots.items():
        for u, v, r in pts:
            if face == '-Y':
                loc, sq, gl = (u * sx, -sy / 2 + r * 0.04, v * sz), (1, 0.28, 1), Vector((-0.4, -0.12, 0.4))
            elif face == '-X':
                loc, sq, gl = (-sx / 2 + r * 0.04, u * sy, v * sz), (0.28, 1, 1), Vector((-0.12, -0.4, 0.4))
            else:
                loc, sq, gl = (u * sx, v * sy, sz - r * 0.04), (1, 1, 0.28), Vector((-0.4, 0.4, 0.12))
            bubbles.append(blob('Bubble', loc, r, sq, bub, 20))
            if r >= 0.06:
                bubbles.append(blob('Glint', Vector(loc) + gl * r, r * 0.22, (1, 1, 1), glint, 10))
    _layer_finish(3, [block] + bubbles)


def ui_Layer4():
    """Crystal Ice: clear cyan with clusters of faceted crystals growing out of its top"""
    block = round_block('Block', LAYER_BLOCK, ice_gloss('CrystalIce', deep=(0, 200, 220), pale=(185, 250, 250), emit=0.45, edge=0.3,
                                                        cloud=0.12), bevel=0.17)
    cm = ice_gloss('Crystals', deep=(20, 175, 235), pale=(235, 255, 255), emit=0.5, edge=0.25, top=0.7, cloud=0.0)
    sx, sy, sz = LAYER_BLOCK
    spikes = [crystal_spike('Spike', loc, r, ln, rot, cm) for loc, r, ln, rot in (
        ((-0.22, 0.12, sz - 0.02), 0.13, 0.42, (-8, -14, 10)), ((-0.02, 0.2, sz - 0.02), 0.1, 0.32, (-14, 18, 30)),
        ((-0.4, -0.06, sz - 0.02), 0.09, 0.3, (8, -34, 0)), ((-0.2, -0.14, sz - 0.02), 0.075, 0.24, (26, -6, 20)),
        ((0.33, -0.2, sz - 0.02), 0.09, 0.28, (16, 22, 5)), ((0.42, 0.04, sz - 0.02), 0.07, 0.21, (-6, 30, 40)))]
    _layer_finish(4, [block] + spikes)


def ui_Layer5():
    """Primordial Ice: dark teal with glowing green-cyan veins"""
    mat = veined_ice('PrimordialIce', deep=(12, 78, 90), pale=(45, 140, 145), vein=(70, 255, 210), core=(215, 255, 240),
                     edge=0.3, top=0.35, cloud=0.15, emit=0.25, scale=2.2, width=0.075, strength=4.0)
    _layer_finish(5, [round_block('Block', LAYER_BLOCK, mat, bevel=0.17)])


def ui_Layer6():
    """Frozen Core: black ice lit from inside, glowing orange veins"""
    mat = veined_ice('FrozenCore', deep=(12, 12, 22), pale=(48, 48, 72), vein=(255, 110, 20), core=(255, 230, 130),
                     edge=0.3, top=0.25, cloud=0.05, emit=0.3, scale=2.2, width=0.08, strength=4.5, inner=((110, 30, 8), 0.55))
    _layer_finish(6, [round_block('Block', LAYER_BLOCK, mat, bevel=0.17)])


def exploded_block(size, cells, seed, spread, outer, inner, jitter=0.22, turn_deg=22, bevel=0.035):
    """an ice block split into cells (nx, ny, nz) along a jittered grid, each piece pushed out from the middle and
    turned a little: the block's own faces get `outer`, the fresh broken faces `inner`"""
    rng = random.Random(seed)
    half = Vector(size) / 2
    nx, ny, nz = cells
    grid = {}
    for i in range(nx + 1):
        for j in range(ny + 1):
            for k in range(nz + 1):
                p = Vector((-half.x + size[0] * i / nx, -half.y + size[1] * j / ny, -half.z + size[2] * k / nz))
                for a, (idx, n) in enumerate(((i, nx), (j, ny), (k, nz))):
                    if 0 < idx < n:
                        p[a] += rng.uniform(-1, 1) * jitter * size[a] / n
                grid[i, j, k] = p
    pieces = []
    for i in range(nx):
        for j in range(ny):
            for k in range(nz):
                corners = [grid[i + a, j + b, k + c] for a in (0, 1) for b in (0, 1) for c in (0, 1)]
                centre = sum(corners, Vector()) / 8
                bm = bmesh.new()
                for c in corners:
                    bm.verts.new(c - centre)
                bmesh.ops.convex_hull(bm, input=bm.verts)
                bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(1), verts=bm.verts[:], edges=bm.edges[:])
                bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
                for f in bm.faces:
                    on_side = any(all(abs(abs(v.co[a] + centre[a]) - half[a]) < 1e-4 for v in f.verts) for a in range(3))
                    f.material_index = 0 if on_side else 1
                ob = finish_mesh('Chunk', bm, [outer, inner], bevel=bevel, smooth=False)
                d = Vector(centre)
                d.y *= 0.35             # apart mostly across the picture, so the burst behind shows between them
                ob.location = centre + d.normalized() * spread * rng.uniform(0.75, 1.25)
                ob.rotation_euler = [math.radians(rng.uniform(-turn_deg, turn_deg)) for _ in range(3)]
                pieces.append(ob)
    return pieces


def ui_ShatterBurst():
    """an ice block bursting apart: chunks and shards flying out (compose_ui draws the lightning burst behind)"""
    outer = ice_gloss('BurstIce', deep=(60, 150, 245), pale=(200, 235, 255), emit=0.35, edge=0.28, top=0.35, cloud=0.15)
    inner = plastic('BurstInside', (175, 232, 255), 0.2, emit=0.45, emit_colour=(150, 225, 255), coat=0.8)
    pieces = exploded_block((1.5, 1.5, 1.5), (3, 2, 2), seed=5, spread=0.8, outer=outer, inner=inner, jitter=0.3, turn_deg=26)
    rng = random.Random(8)
    shards = []
    for i in range(9):
        a = math.radians(i * 40 + rng.uniform(-12, 12))
        r = rng.uniform(1.55, 1.85)
        shards.append(shard((math.cos(a) * r, rng.uniform(-0.6, 0.0), math.sin(a) * r * 0.95), rng.uniform(0.22, 0.32), 300 + i, outer,
                            stretch=1.6))
    objs = pieces + shards
    group_transform(objs, Matrix.Translation((0, 0, 0.9)))
    camera(objs, yaw=-16, pitch=14, lens=55, fill=0.9)
    render_layers(ui_out('ShatterBurst'), [('main', objs)], {'centre': Vector((0, 0, 0.9))})


def ui_Crystal():
    """one big chunky faceted crystal, standing up and a little tilted, its upper facets catching the light"""
    mat = ice_gloss('HeroCrystal', deep=(0, 165, 230), pale=(205, 252, 255), emit=0.3, edge=0.1, rough=0.08, top=1.0, cloud=0.0)
    P = next(n for n in mat.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    P.inputs['Coat Weight'].default_value = 0.2         # less of the pale sky mirrored in the lower facets
    bm = bmesh.new()
    r, t1, t2 = 0.46, 0.26, -0.2
    top = bm.verts.new((0, 0, 0.8))
    bot = bm.verts.new((0, 0, -0.72))
    r1 = [bm.verts.new((r * math.cos(i * math.tau / 6), r * math.sin(i * math.tau / 6), t1)) for i in range(6)]
    r2 = [bm.verts.new((r * math.cos(i * math.tau / 6), r * math.sin(i * math.tau / 6), t2)) for i in range(6)]
    for i in range(6):
        j = (i + 1) % 6
        bm.faces.new((top, r1[i], r1[j]))
        bm.faces.new((r1[j], r1[i], r2[i], r2[j]))
        bm.faces.new((bot, r2[j], r2[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    gem_ob = finish_mesh('Crystal', bm, [mat], smooth=False)
    gem_ob.rotation_euler = (math.radians(6), math.radians(-12), math.radians(18))
    bpy.context.view_layer.update()
    camera([gem_ob], yaw=-8, pitch=12, lens=60, fill=0.9)
    render_layers(ui_out('Crystal'), [('main', [gem_ob])])


def ui_EmptyBox():
    """an open, empty wooden crate with snow on its rim and two snowflakes floating above it"""
    wood, dark, inside = plastic('CrateWood', (200, 132, 70), 0.55, emit=0.06), plastic('CrateDark', (138, 82, 42), 0.6, emit=0.03), \
        plastic('CrateInside', (122, 74, 40), 0.75)
    snow = snow_material('RimSnow', colour=(225, 236, 252), shade=(170, 196, 238), emit=0.08, top=(255, 255, 255))
    W, D, H, t = 1.9, 1.35, 0.95, 0.12
    gap = 0.035
    ph = (H - t - gap) / 2
    parts = [((W - 0.1, D - 0.1, t), (0, 0, t / 2), (0, 0, 0), 2)]
    for z in (t + ph / 2, t + gap + ph * 1.5):
        for y in (-D / 2 + t / 2, D / 2 - t / 2):
            parts.append(((W - 0.08, t, ph), (0, y, z), (0, 0, 0), 0))
        for x in (-W / 2 + t / 2, W / 2 - t / 2):
            parts.append(((t, D - 0.08, ph), (x, 0, z), (0, 0, 0), 0))
    for x in (-W / 2 + 0.07, W / 2 - 0.07):              # corner posts
        for y in (-D / 2 + 0.07, D / 2 - 0.07):
            parts.append(((0.2, 0.2, H + 0.04), (x, y, (H + 0.04) / 2), (0, 0, 0), 1))
    for y in (-D / 2 + 0.01, D / 2 - 0.01):              # a diagonal brace on the long sides
        ang = math.degrees(math.atan2(H - 0.3, W - 0.45))
        parts.append(((math.hypot(W - 0.45, H - 0.3), 0.07, 0.16), (0, y + (-0.03 if y < 0 else 0.03), H / 2), (0, -ang, 0), 1))
    parts.append(((W - 0.32, D - 0.32, 0.02), (0, 0, t + 0.005), (0, 0, 0), 2))     # the dark floor inside
    crate = boxes('Crate', parts, [wood, dark, inside], bevel=0.03)
    lumps = [blob('Snow', loc, r, sq, snow, 20) for loc, r, sq in (
        ((-0.55, -D / 2 + 0.06, H + 0.03), 0.2, (1.9, 0.8, 0.5)), ((-W / 2 + 0.07, -D / 2 + 0.07, H + 0.07), 0.15, (1.1, 1.1, 0.7)),
        ((0.35, -D / 2 + 0.06, H + 0.02), 0.14, (1.6, 0.75, 0.45)), ((W / 2 - 0.07, D / 2 - 0.07, H + 0.06), 0.14, (1.1, 1.1, 0.7)),
        ((-W / 2 + 0.06, 0.25, H + 0.03), 0.16, (0.8, 1.9, 0.5)))]
    flake_mat = plastic('Flake', (235, 248, 255), 0.3, emit=0.35, emit_colour=(200, 235, 255))
    flakes = [snowflake('Flake', 0.27, (0.42, -0.2, H + 0.78), flake_mat, thick=0.07, rot=(90, 0, 10)),
              snowflake('FlakeSmall', 0.19, (-0.38, -0.1, H + 0.5), flake_mat, thick=0.06, rot=(90, 0, -15))]
    for f in flakes:
        f.visible_shadow = False        # no flake shadows on the crate
    objs = [crate] + lumps
    turn(objs, -22)
    camera(objs + flakes, yaw=-6, pitch=30, lens=55, fill=0.92)
    render_layers(ui_out('EmptyBox'), [('main', objs + flakes)])


# the 22 creature portraits: one pose, one turn and one camera for all, so they fill the frame the same way
CREATURE_IDS = ['SnowBunny', 'PenguinChick', 'FrostMouse', 'PuffinPal', 'ArcticFoxKit', 'SealPup', 'SnowyOwlet', 'IceHedgehog',
                'PolarBearCub', 'GlacierOtter', 'NarwhalCalf', 'FrostTurtle', 'SnowLeopardCub', 'MiniYeti', 'CrystalStag',
                'MammothCalf', 'IceWolfPup', 'FrostGriffin', 'FrostDragonHatchling', 'SnowPhoenix', 'AuroraFox', 'SpiritWhale',
                'GingerbreadPenguin', 'JingleReindeer']  # (the holiday creatures of the Christmas event)


def _creature_icon(cid):
    pet = add_pet(cid, (0, 0, 0), yaw=-30, size=1.0, clip='Idle', frame=0)
    camera([pet], yaw=-4, pitch=12, lens=60, fill=0.92)
    render_layers(ui_out('Creature_' + cid), [('main', [pet])])


for _c in CREATURE_IDS:
    globals()['ui_Creature_' + _c] = (lambda c: (lambda: _creature_icon(c)))(_c)


UI_ICONS = {k[3:]: v for k, v in globals().items() if k.startswith('ui_') and k != 'ui_out' and k != 'ui_building' and callable(v)}

if __name__ == '__main__':
    if MODE == 'picks':
        build_picks()
    elif MODE == 'tools':
        build_tools()
    elif MODE in ('render', 'ui'):
        table = ICONS if MODE == 'render' else UI_ICONS
        for icon in NAMES or sorted(table):
            reset()
            _templates.clear()
            _gem.clear()
            _silhouette = None
            table[icon]()
            print('ICON_DONE', icon)
    else:
        raise SystemExit('mode must be picks, tools, render or ui')
