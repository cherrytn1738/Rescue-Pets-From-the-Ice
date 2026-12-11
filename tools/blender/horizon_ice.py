# horizon_ice.py - the far ice on the horizon (WorldDressingConfig.Horizon and .Skyline), in the plaza props' smooth
# toy style (the shared BuildingPalette.png, weighted normals) and low poly: phones see them from 300-700 studs away.
#   GlacierTeaser    a smooth, rounded glacier wall (300 wide, about 170 tall) with a giant horned serpent frozen
#                    inside it, coiled, its head turned toward the plaza:
#                      GlacierTeaserBody      the glacier behind and round it, strata of blue ice, snow on its top
#                      GlacierTeaserCreature  the serpent (one dark shade in game: it reads as a shape in the ice)
#                      GlacierTeaserEyeGlow   its eyes (Neon in game)
#                      GlacierTeaserShell     the clear ice in front of it (see-through in game, no texture)
#   IceCliffs        three rounded buttes of layered ice, each tier set back from the one below, snow on every ledge,
#                    icicles under the lips (IceCliffsIce)
#   FrozenWaterfall  a rounded rock cliff with snow on its ledges (FrozenWaterfallRock) and a waterfall frozen down
#                    its middle in bulging columns, icicles along the lip and a frozen pool at its foot
#                    (FrozenWaterfallIce)
# Front faces -Y (Roblox -Z: the side toward the plaza). Origin on the ground under each model's centre. Built at
# 1 unit = 1 stud and exported at EXPORT_SCALE 0.01, so they arrive in Roblox at 1x (Studio's FBX import is 100x);
# WorldDressing/HorizonMeshes measures the import against the manifest's size anyway.
#   (the Blender MCP) EXPORT = False; ONLY = None; REPO = r"..."
#                     exec(open(REPO + r"\tools\blender\horizon_ice.py", encoding="utf-8").read())
#   blender -b --factory-startup --python tools/blender/horizon_ice.py [-- render]
# Out: store-assets/world/<Model>.fbx, world_manifest.json, render/<Model>_<view>.png
import math, os, sys, json, random
import bpy, bmesh
from mathutils import Vector, Matrix

if "REPO" not in globals():
    REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
EXPORT_SCALE = 0.01
exec(open(os.path.join(REPO, "tools", "blender", "model_helpers.py"), encoding="utf-8").read())
exec(open(os.path.join(REPO, "tools", "blender", "building_kit.py"), encoding="utf-8").read())
OUT = os.path.join(REPO, "store-assets", "world")
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
EXPORT = globals().get("EXPORT", True)
ONLY = globals().get("ONLY", None)
RENDER = "render" in ARGS or globals().get("RENDER", False)
MAX_TRIS = 3000  # per mesh: far scenery, drawn on phones (the three together about 7k)


# ---------- pieces ----------

def take_painted(part, bm, painter, matrix=Matrix()):
    """Part.take, but every face gets its own swatch: painter(face centre, face normal) -> swatch name."""
    bm.transform(matrix)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        u, v = swatch_uv(painter(f.calc_center_median(), f.normal))
        for loop in f.loops:
            loop[uv].uv = (u, v)
    temp = bpy.data.meshes.new("_kit_temp")
    bm.to_mesh(temp)
    bm.free()
    part.bm.from_mesh(temp)
    bpy.data.meshes.remove(temp)


def outline(rx, ry, n, rng, wobble=0.1, front_flat=0.0):
    """A closed, counter-clockwise blobby outline round the origin (x, y): an ellipse with a smoothed random wobble.
    front_flat pulls the front (-y) side in toward a straighter face."""
    raw = [1 + rng.uniform(-wobble, wobble) for _ in range(n)]
    smooth = [(raw[k - 1] + 2 * raw[k] + raw[(k + 1) % n]) / 4 for k in range(n)]
    points = []
    for k in range(n):
        a = 2 * math.pi * k / n
        x, y = rx * math.cos(a) * smooth[k], ry * math.sin(a) * smooth[k]
        if y < 0:
            y *= 1 - front_flat * (-math.sin(a)) ** 2 * 0.35
        points.append(Vector((x, y)))
    return points


def outward(points):
    n = len(points)
    normals = []
    for i in range(n):
        t = (points[(i + 1) % n] - points[i - 1]).normalized()
        normals.append(Vector((t.y, -t.x)))
    return normals


def loaf(bm, points, z0, height, round_top, top_scale=1.0, bulge=0.0, seg=3, at=(0, 0), mid=True):
    """A solid standing on z0 with a blobby outline, its sides leaning in (top_scale), bulging out a little at
    mid-height (bulge, a share of its size) and its top edge rounded (round_top): ledges, buttes, snow pillows.
    mid=False leaves out the two rings up its side (a thin snow pillow needs none)."""
    normals = outward(points)
    centre = sum(points, Vector((0, 0))) / len(points)
    top = z0 + height
    round_top = min(round_top, height * 0.6)
    levels = [(z0, 0.0)]
    for share in ((0.35, 0.7) if mid else ()):
        levels.append((z0 + (height - round_top) * share, 0.0))
    levels.append((top - round_top, 0.0))
    for k in range(1, seg + 1):
        a = k / seg * math.pi / 2
        levels.append((top - round_top + round_top * math.sin(a), round_top * (1 - math.cos(a))))
    sections = []
    for z, inset in levels:
        t = (z - z0) / height
        s = 1 + (top_scale - 1) * t + bulge * math.sin(math.pi * min(t, 1.0))
        sections.append([Vector((at[0] + centre.x + (p.x - centre.x) * s - n.x * inset,
                                 at[1] + centre.y + (p.y - centre.y) * s - n.y * inset, z))
                         for p, n in zip(points, normals)])
    loft(bm, sections)


def catmull(points, steps):
    """A smooth curve through the points (Catmull-Rom), `steps` pieces between each pair."""
    out = []
    p = [points[0]] + list(points) + [points[-1]]
    for i in range(1, len(p) - 2):
        p0, p1, p2, p3 = p[i - 1], p[i], p[i + 1], p[i + 2]
        for s in range(steps):
            t = s / steps
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t))
    out.append(points[-1])
    return out


def tube(bm, points, radii, segments=10):
    """A round tube along points, each point its own radius (a body that thickens and tapers), capped."""
    rings = []
    for p, r, (t, n, b) in zip(points, radii, sweep_frames(points)):
        rings.append([bm.verts.new(p + (n * math.cos(2 * math.pi * k / segments) + b * math.sin(2 * math.pi * k / segments)) * r)
                      for k in range(segments)])
    for a, b in zip(rings, rings[1:]):
        for k in range(segments):
            j = (k + 1) % segments
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bm.faces.new(tuple(reversed(rings[0])))
    bm.faces.new(tuple(rings[-1]))


def spike(bm, base, direction, length, radius, segments=6):
    """A cone from base along direction: a horn, a fin, an icicle, a claw."""
    lathe(bm, [(0, 0), (radius, 0), (radius * 0.55, length * 0.5), (0, length)], segments,
          Matrix.Translation(Vector(base)) @ align_z(direction))


def zones(snow_above, levels):
    """A painter: faces turned up are snow; the rest by height, in a few broad zones (levels: (below z, swatch), low to
    high; the last swatch for anything higher). Broad zones, not thin bands: thin bands on big faces read as checks."""
    def paint(centre, normal):
        if normal.z > snow_above:
            return "SnowWhite"
        for below, swatch in levels:
            if centre.z < below:
                return swatch
        return levels[-1][1]
    return paint


def solid(swatch):
    return lambda centre, normal: swatch


# ---------- GlacierTeaser ----------

GLACIER_W = 300.0


def glacier_height(x):
    """The glacier's crest along its width: a broad rounded wall, higher in the middle, with gentle summits and saddles,
    its shoulders rounding down to the ends."""
    u = min(1.0, abs(x) / (GLACIER_W / 2))
    envelope = (1 - u ** 4) ** 0.6
    bumps = 0.06 * math.cos(x / GLACIER_W * 2 * math.pi * 2.2 + 0.6) + 0.04 * math.cos(x / GLACIER_W * 2 * math.pi * 4.7 + 1.3)
    return 22 + 148 * envelope * (0.92 + bumps)


def glacier_section(x, front, back, height, n=22, power=0.55, sink=3.0):
    """A cross-section (y, z) of a rounded glacier: a steep front, a round crest, a long back slope."""
    loop = []
    for k in range(n):
        t = math.pi * k / (n - 1)
        depth = front if t < math.pi / 2 else back
        y = -math.cos(t) * depth
        z = height * (max(0.0, math.sin(t)) ** power)
        loop.append(Vector((x, y, z)))
    loop.append(Vector((x, back, -sink)))
    loop.append(Vector((x, -front, -sink)))
    return loop


def glacier_creature(creature, glow, rng):
    """The giant horned serpent, coiled behind the clear ice (y round CREATURE_Y), its head turned toward the plaza."""
    y0 = -29.0
    spine = [(-142, 15, 2.2), (-127, 11, 5), (-112, 18, 8), (-96, 32, 11), (-76, 46, 13), (-52, 52, 14.5), (-28, 46, 15),
             (-6, 34, 15.5), (16, 28, 15.5), (38, 34, 15), (56, 50, 14.5), (66, 72, 13.5), (64, 96, 12.5), (52, 116, 11.5), (34, 128, 11)]
    controls = [Vector((x, y0 + 5 * math.sin(i * 0.9), z - 8)) for i, (x, z, _) in enumerate(spine)]
    points = catmull(controls, 2)
    radius_at = catmull([Vector((r, 0, 0)) for _, _, r in spine], 2)
    bm = bmesh.new()
    tube(bm, points, [r.x for r in radius_at], segments=8)
    take_painted(creature, bm, solid("NavyIce"))
    # fins along its back: on the outside of each bend, every few points
    for i in range(3, len(points) - 3, 3):
        p, prev, nxt = points[i], points[i - 1], points[i + 1]
        tangent = (nxt - prev).normalized()
        up = Vector((-tangent.z, 0, tangent.x))
        if up.z < 0:
            up = -up
        r = radius_at[i].x
        bm = bmesh.new()
        spike(bm, p + up * r * 0.8, up - tangent * 0.5, r * 0.85, r * 0.32, segments=4)
        take_painted(creature, bm, solid("NavyIce"))
    # two front legs reaching down the ice, three claws each
    for hip, foot in (((-34, y0 + 2, 36), (-46, y0 - 6, 8)), ((10, y0 + 2, 22), (24, y0 - 6, 3))):
        hip, foot = Vector(hip), Vector(foot)
        knee = (hip + foot) / 2 + Vector((0, -6, 6))
        bm = bmesh.new()
        tube(bm, catmull([hip, knee, foot], 2), [7, 6.2, 5.4, 4.8, 4.2], segments=6)
        take_painted(creature, bm, solid("NavyIce"))
        for k in (-1, 0, 1):
            bm = bmesh.new()
            spike(bm, foot + Vector((k * 3.5, -2, 0)), Vector((k * 0.3, -0.7, -0.8)), 8, 1.8, segments=4)
            take_painted(creature, bm, solid("NavyIce"))
    # the head, at the neck's end, looking out of the ice toward the plaza and down a little
    neck = points[-1]
    forward = Vector((-0.72, -0.4, -0.36)).normalized()
    side = forward.cross(Vector((0, 0, 1))).normalized()
    up = side.cross(forward).normalized()
    head = neck + forward * 12 + up * 2
    turn = Matrix((side, forward, up)).transposed()  # local x = side, y = forward, z = up

    def blob_at(centre, radii, sub=2):
        bm = bmesh.new()
        sphere = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
        for v in sphere["verts"]:
            v.co = centre + turn @ Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))
        take_painted(creature, bm, solid("NavyIce"))
    blob_at(head, (15, 21, 12.5))  # skull
    blob_at(head + forward * 19 + up * 0.5, (10, 15, 7.5), 1)  # upper snout
    blob_at(head + forward * 14 - up * 10, (10.5, 16, 5), 1)  # lower jaw, a little open
    blob_at(head - side * 11 - up * 5, (5, 9, 7.5), 1)  # cheeks
    blob_at(head + side * 11 - up * 5, (5, 9, 7.5), 1)
    for s in (-1, 1):  # horns swept back and up
        bm = bmesh.new()
        spike(bm, head - forward * 6 + up * 9 + side * s * 8, -forward * 0.85 + up * 0.5 + side * s * 0.3, 34, 4.4, segments=5)
        take_painted(creature, bm, solid("NavyIce"))
        bm = bmesh.new()  # a small second horn
        spike(bm, head - forward * 2 + up * 4 + side * s * 11, -forward * 0.7 + up * 0.2 + side * s * 0.6, 18, 3, segments=4)
        take_painted(creature, bm, solid("NavyIce"))
        bm = bmesh.new()  # the eye, glowing
        sphere = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
        eye = head + forward * 10 + up * 5.5 + side * s * 10.2
        for v in sphere["verts"]:
            v.co = eye + turn @ Vector((v.co.x * 2.2, v.co.y * 3.4, v.co.z * 2))
        take_painted(glow, bm, solid("AuroraCyan"))


def glacier_teaser(seed=31):
    rng = random.Random(seed)
    body = Part("GlacierTeaserBody")
    shell = Part("GlacierTeaserShell")
    creature = Part("GlacierTeaserCreature")
    glow = Part("GlacierTeaserEyeGlow", glow=True)
    # the glacier behind: lofted along x, its sections a steep front, a round crest and a long back slope
    count = 26
    sections = []
    for k in range(count + 1):
        x = -GLACIER_W / 2 + GLACIER_W * k / count
        u = abs(x) / (GLACIER_W / 2)
        end = math.sqrt(max(0.0, 1 - u ** 6))  # the ends round off
        h = glacier_height(x) * (0.35 + 0.65 * end)
        sections.append(glacier_section(x, 14 + 8 * end, 30 + 26 * end, h, n=14))
    bm = bmesh.new()
    loft(bm, sections)
    take_painted(body, bm, zones(0.5, ((30, "GlacierBlue"), (110, "IceBlue"), (999, "FrostLight"))))
    # the clear ice in front: one smooth, thick lens bulging toward the plaza, its top rounded back into the glacier
    count = 18
    sections = []
    for k in range(count + 1):
        x = -GLACIER_W * 0.47 + GLACIER_W * 0.94 * k / count
        u = abs(x) / (GLACIER_W * 0.47)
        end = math.sqrt(max(0.0, 1 - u ** 4))
        top = glacier_height(x) * (0.35 + 0.65 * end) * 0.96
        front = 50 + 7 * end + 2.5 * math.sin(x * 0.07)
        n = 9  # from the bottom of the face up and over its rounded top, back into the glacier
        loop = [Vector((x, -front + (front - 10) * (1 - math.cos(t)) ** 3, top * math.sin(t) ** 0.75))
                for t in ((math.pi / 2) * i / (n - 1) for i in range(n))]
        loop.append(Vector((x, -8, top * 0.97)))
        loop.append(Vector((x, -8, -3)))
        loop.append(Vector((x, -front, -3)))
        sections.append(loop)
    bm = bmesh.new()
    loft(bm, sections)
    take_painted(shell, bm, solid("FrostLight"))
    glacier_creature(creature, glow, rng)
    return [body, shell, creature, glow]


# ---------- IceCliffs ----------

def ice_cliffs(seed=41):
    """A ridge of layered ice cliffs: four overlapping buttes of different heights, each a stack of rounded layers. Toward
    the plaza every layer stands almost flush with the one below (a sheer face banded with thin snowy ledges); the
    layers step back at the sides and behind. Deeper blue low, paler high, snow on every ledge and on the top, icicles
    under the front lips."""
    rng = random.Random(seed)
    ice = Part("IceCliffsIce")
    colours = ("GlacierBlue", "IceBlue", "GlacierBlue", "IceBlue", "FrostLight")
    for bx, by, height, rx, ry, layers in ((-96, 16, 78, 34, 26, 3), (-38, 2, 122, 42, 32, 5), (30, 8, 100, 40, 30, 4), (96, 20, 64, 32, 24, 3)):
        z = -3.0
        sx, sy = 1.0, 1.0
        for k in range(layers):
            last = k == layers - 1
            top = -3 + (height + 3) * (k + 1) / layers * rng.uniform(0.94, 1.0) if not last else height
            points = outline(rx * sx, ry * sy, 10, rng, wobble=0.1, front_flat=0.8)
            # the front (y = by - ry) stays nearly where it was: each layer sets back 2.5 studs there
            at = (bx + rng.uniform(-2, 2), by - ry + ry * sy + k * 2.5)
            bm = bmesh.new()
            loaf(bm, points, z, top - z, round_top=min(9.0 if last else 4.0, (top - z) * 0.4), top_scale=0.9 if last else 0.97,
                 bulge=0.03, seg=2, at=at)
            take_painted(ice, bm, zones(0.6, ((999, colours[min(k, len(colours) - 1)] if not last else "FrostLight"),)))
            # the snow on the ledge (and the top): a thin pillow just inside the layer's top
            bm = bmesh.new()
            loaf(bm, [p * 0.93 for p in points], top - 1.6, 3.4 if last else 2.6, round_top=1.6, top_scale=0.9, seg=1, at=at, mid=False)
            take_painted(ice, bm, solid("SnowWhite"))
            if not last:  # icicles under the lip's front
                for i in range(2):
                    a = math.pi * (1.3 + 0.4 * (i + rng.uniform(0.15, 0.85)) / 2)
                    lip = Vector((at[0] + math.cos(a) * rx * sx * 0.9, at[1] + math.sin(a) * ry * sy * 0.92, top - 2))
                    bm = bmesh.new()
                    spike(bm, lip, (0, 0, -1), rng.uniform(6, 12), rng.uniform(1.4, 2.1), segments=4)
                    take_painted(ice, bm, solid("FrostLight"))
            z = top - 2
            sx *= rng.uniform(0.84, 0.9)
            sy *= rng.uniform(0.8, 0.86)
    return [ice]


# ---------- FrozenWaterfall ----------

def frozen_waterfall(seed=51):
    rng = random.Random(seed)
    rock = Part("FrozenWaterfallRock")
    ice = Part("FrozenWaterfallIce")
    rock_paint = zones(0.55, ((12, "StoneDark"), (70, "Stone"), (999, "StoneLight")))
    height = 104.0
    # the cliff: a back wall behind the fall and rounded rock shoulders stepping down either side
    bm = bmesh.new()
    loaf(bm, outline(40, 22, 12, rng, wobble=0.1, front_flat=0.8), -3, height + 3, round_top=16, top_scale=0.78, bulge=0.06, at=(0, 20))
    take_painted(rock, bm, rock_paint)
    for side in (-1, 1):
        for k, (dx, share, rx, ry) in enumerate(((40, 0.9, 30, 26), (68, 0.6, 28, 24), (92, 0.34, 24, 20))):
            top = height * share
            points = outline(rx, ry, 10, rng, wobble=0.16, front_flat=0.4)
            at = (side * dx + rng.uniform(-3, 3), 6 + k * 5)
            bm = bmesh.new()
            loaf(bm, points, -3, top + 3, round_top=top * 0.32, top_scale=0.72, bulge=0.1, seg=2, at=at)
            take_painted(rock, bm, rock_paint)
            bm = bmesh.new()
            loaf(bm, [p * 0.62 for p in points], top - 2.5, 5, round_top=2.4, top_scale=0.85, seg=1, at=at, mid=False)
            take_painted(rock, bm, solid("SnowWhite"))
    for x in (-26, -9, 9, 26):  # lumps of snow along the top of the back wall
        bm = bmesh.new()
        blob(bm, (x + rng.uniform(-2, 2), 20 + rng.uniform(-3, 3), height - 1), (rng.uniform(11, 14), rng.uniform(13, 16), rng.uniform(4, 5.5)), subdivisions=1)
        take_painted(rock, bm, solid("SnowWhite"))
    # the fall: a solid lofted down from the lip, wider at the foot, its front in bulging columns
    count = 10
    sections = []
    for k in range(count + 1):
        t = k / count
        z = height - 2 - t * (height - 4)
        half = 15 + 9 * t ** 1.5
        loop = []
        n = 14
        for i in range(n):
            u = -1 + 2 * i / (n - 1)
            x = u * half
            columns = 2.2 * math.cos(u * math.pi * 2.5 + t * 1.5) + 1.5
            y = -(8 + 6 * t ** 2 + columns * (1 - u * u) + 3 * (1 - u * u))
            loop.append(Vector((x, y, z)))
        loop.append(Vector((half, 12, z)))
        loop.append(Vector((-half, 12, z)))
        sections.append(loop)
    sections.reverse()  # bottom to top
    bm = bmesh.new()
    loft(bm, sections)
    fall_paint = lambda c, n: "SnowWhite" if n.z > 0.7 else ("FrostLight" if (n.y < -0.85 and math.sin(c.x * 0.42) > 0.2) else "IceBlue")
    take_painted(ice, bm, fall_paint)
    # icicles along the lip either side of the fall, and a fringe in front of it
    for k in range(-9, 10):
        if abs(k) < 2:
            continue
        x = k * 4.6
        lip_y = -6 if abs(x) > 16 else -12
        bm = bmesh.new()
        spike(bm, (x, lip_y, height - 3), (0, 0, -1), rng.uniform(8, 20) * (1.3 if abs(x) < 22 else 1.0), rng.uniform(1.4, 2.4), segments=4)
        take_painted(ice, bm, solid("FrostLight" if k % 2 else "IceBlue"))
    # the frozen pool at its foot, with a snowy rim
    bm = bmesh.new()
    lathe(bm, [(0, -1), (30, -1), (31, 0.6), (28, 1.6), (0, 1.6)], 16, Matrix.Translation((0, -20, 0)) @ Matrix.Diagonal((1.0, 0.55, 1.0, 1.0)))
    take_painted(ice, bm, lambda c, n: "IceBlue" if n.z > 0.5 else "GlacierBlue")
    for k in range(7):
        a = math.pi * (1.05 + 0.9 * k / 6)
        bm = bmesh.new()
        blob(bm, (math.cos(a) * 31, -20 + math.sin(a) * 31 * 0.55, 0.6), (rng.uniform(4, 7), rng.uniform(3, 4.5), rng.uniform(1.6, 2.6)), subdivisions=1)
        take_painted(rock, bm, solid("SnowWhite"))
    return [rock, ice]


# ---------- previews (never exported) ----------

def render_views(objects, name, out_dir):
    """EEVEE previews from the front (as the plaza sees it) and three-quarter, flat palette colours."""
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
    sun = bpy.data.objects.get("PreviewSun") or bpy.data.objects.new("PreviewSun", bpy.data.lights.new("PreviewSun", "SUN"))
    if sun.name not in scene.collection.objects:
        scene.collection.objects.link(sun)
    sun.data.energy = 2.6
    sun.rotation_euler = Vector((0.45, -0.65, 0.75)).to_track_quat("Z", "Y").to_euler()
    cam = bpy.data.objects.get("ShotCamera") or bpy.data.objects.new("ShotCamera", bpy.data.cameras.new("ShotCamera"))
    if cam.name not in scene.collection.objects:
        scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 1000, 560, 100
    lo, hi = bounds(objects)
    centre = (lo + hi) / 2
    size = max(hi - lo)
    os.makedirs(out_dir, exist_ok=True)
    for view, direction in (("front", (0, -1, 0.12)), ("three_quarter", (-0.7, -1, 0.45))):
        cam.data.lens = 50
        eye = centre + Vector(direction).normalized() * size * 1.9
        cam.location = eye
        cam.rotation_euler = (centre - eye).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(out_dir, "%s_%s.png" % (name, view))
        bpy.ops.render.render(write_still=True)
        print("rendered", scene.render.filepath)


# ---------- build, check, export ----------

def shell_preview():
    mat = bpy.data.materials.get("ShellPreview") or bpy.data.materials.new("ShellPreview")
    if mat.node_tree is None:
        mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (0.75, 0.9, 1.0, 1)
    bsdf.inputs["Alpha"].default_value = 0.5
    try:
        mat.surface_render_method = "BLENDED"
    except (AttributeError, TypeError):
        pass
    return mat


BUILDERS = {"GlacierTeaser": glacier_teaser, "IceCliffs": ice_cliffs, "FrozenWaterfall": frozen_waterfall}

coll = begin("HorizonIce")
image = bpy.data.images.get("BuildingPalette") or bpy.data.images.load(os.path.join(REPO, "assets", "textures", "BuildingPalette.png"))
image.name = "BuildingPalette"
materials = palette_materials(image)
manifest_path = os.path.join(OUT, "world_manifest.json")
manifest = {"exportScale": EXPORT_SCALE, "models": {}}
if os.path.exists(manifest_path):
    with open(manifest_path, encoding="utf-8") as handle:
        manifest["models"].update(json.load(handle).get("models", {}))
problems = []
built = {}
for index, (name, builder) in enumerate(BUILDERS.items()):
    if ONLY and name not in ONLY:
        continue
    objs = [p.finish(coll, materials) for p in builder()]
    for o in objs:
        if o.name.endswith("Shell"):  # preview only: see-through, as the game draws it (Roblox ignores FBX materials)
            o.data.materials.clear()
            o.data.materials.append(shell_preview())
    lo, hi = bounds(objs)
    # rest on the ground (z = 0 is the ground: the bottoms sink 3 below it), centred on its footprint
    shift = Matrix.Translation((-(lo.x + hi.x) / 2, -(lo.y + hi.y) / 2, 0))
    for o in objs:
        o.data.transform(shift)
    lo, hi = bounds(objs)
    info = {"meshes": {o.name: triangles(o) for o in objs},
            "size": [round(hi.x - lo.x, 2), round(hi.z - lo.z, 2), round(hi.y - lo.y, 2)],
            "top": round(hi.z, 2), "bottom": round(lo.z, 2)}
    info["triangles"] = sum(info["meshes"].values())
    for o in objs:
        if info["meshes"][o.name] > MAX_TRIS:
            problems.append("%s has %d triangles" % (o.name, info["meshes"][o.name]))
    problems += check(objs)
    built[name] = objs
    manifest["models"][name] = info
    print(name, json.dumps(info))
    # spread the models out in Blender only (the export moves each back to the origin)
    for o in objs:
        o.location = (index * 420.0, 0, 0)
    bpy.context.view_layer.update()
for p in problems:
    print("PROBLEM:", p)
if EXPORT and not ONLY and not problems:
    os.makedirs(OUT, exist_ok=True)
    for name, objs in built.items():
        for o in objs:
            o.location = (0, 0, 0)
        bpy.context.view_layer.update()
        export_fbx(objs, os.path.join(OUT, name + ".fbx"))
        if RENDER:
            render_views(objs, name, os.path.join(OUT, "render"))
        for o in objs:
            o.location = (list(built).index(name) * 420.0, 0, 0)
    with open(manifest_path, "w", encoding="utf-8") as handle:
        json.dump(manifest, handle, indent=1, sort_keys=True)
print("HORIZON_ICE_DONE", "problems:", len(problems))
