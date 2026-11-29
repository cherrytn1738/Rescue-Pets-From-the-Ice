# ice_comet.py - the plaza's Ice Comet in the plaza props' smooth toy style (plaza_boards.py's helpers, the shared
# BuildingPalette.png, weighted normals, every mesh under 10k triangles), two models in one FBX:
#   IceComet        a chunky faceted boulder of icy blue rock (pale to deep blue, white frost on its top facets, gold
#                   ore nuggets), about 9 studs across, its rock 7 tall and its crystals 9.3, sunk a little into the
#                   crater's middle and leaning a little toward the front left. It is split (a Voronoi split round six
#                   seeds) into six chunks, IceCometChunkA..F, each its own convex mesh, so the game can push them
#                   outward and fade them when it cracks apart; glowing seams between them zig-zag like cracks, and
#                   open where three chunks meet: on top (the core's crystal crown) and two side windows (front right
#                   and back right) with crystals breaking out.
#                     IceCometCoreGlow  cyan: the faceted gem at the middle, a glowing plate in every seam, the
#                                       crystals breaking out of the top and the windows
#                     IceCometGoldGlow  gold: crystals at the top, chips lodged in the seams and the windows
#   IceCometCrater  the crater it lands in, about 25 studs across, its lip under 2 studs high:
#                     IceCometCraterScorch  the scorched floor and inner slope (charcoal blue, darker rays from the
#                                           middle), a ring of pushed-up dirt and rubble round the comet's foot
#                     IceCometCraterSnow    the pushed-up snow lip, chunky clumps, a few clods thrown out
#                     IceCometShards        pale ice crystals blown out of the rim at angles, ice bits on the floor
#                     IceCometShardsGlow    the glowing tips of the biggest rim crystals
# Both models' origin is on the ground at the crater's centre; front faces -Y (Roblox -Z, the Model's LookVector).
# "...Glow" meshes become Neon in Studio (build_templates.luau). The comet's chunks hold everything that moves with
# them (their frost colours and gold nuggets); the two Glow meshes stay at the middle.
#   blender -b --factory-startup --python tools/blender/ice_comet.py [-- render [view ...]]
# Out: store-assets/plaza/IceComet.fbx, the two models' entries in plaza_manifest.json, render/IceComet_*.png
import math, os, sys, json, random
import bpy, bmesh
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

if "REPO" not in globals():
    REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GLOW_STRENGTH = globals().get("GLOW_STRENGTH", 1.35)  # preview only (building_kit.py reads it): Neon reads brighter
PLAZA_HELPERS_ONLY = True  # plaza_boards.py: load its helpers (box, lump, cone, prism, log, snow_roll...) only
exec(open(os.path.join(REPO, "tools", "blender", "plaza_boards.py"), encoding="utf-8").read())
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
RENDER = "render" in ARGS or globals().get("RENDER", False)
ONLY_VIEWS = [a for a in ARGS if a != "render"] or None
FILE = "IceComet.fbx"

# ---------- the comet's shape ----------
CENTRE = Vector((0.0, 0.0, 2.8))   # the rock's middle
RADII = (4.75, 4.55, 4.25, 4.8)    # the starting egg: half-widths along x and y, height above and below CENTRE
BASE_Z = -0.9                      # the rock's flat bottom, under the ground (it sits sunk in the crater)
# The chunks: a Voronoi split of the rock round six seeds (azimuth in degrees from +X, distance from the axis, height,
# skin), three up top round the hole and three lower down, staggered, so the cracks zig-zag like a cracked rock and
# never line up like a pumpkin's. Each chunk's skin scales its own copy of the rock a little, so neighbours step at
# the seams.
SEEDS = [(-112, 2.0, 5.5, 1.035), (8, 2.3, 5.0, 0.97), (128, 2.1, 5.4, 1.02),
         (-52, 3.1, 1.7, 1.0), (62, 3.0, 2.3, 1.045), (188, 3.1, 1.5, 0.965)]
GAP = 0.62                         # the seams' width
BEVEL = 0.2                        # the chunks' rounded edges
CHOPS = 3                          # extra facets cut into each chunk's own outside
# Openings where three chunks meet, found near (azimuth, elevation) in degrees: depth below the surface and k (the
# opening's radius at the surface is about depth / k). The core's crystals break out of "top".
HOLES = {"top": ((0, 90), 1.4, 1.3), "front": ((-100, 32), 1.0, 1.6), "back": ((60, 25), 0.9, 1.6)}
# the crystals breaking out of each side opening: (which glow, length, radius, lean sideways, lean up)
WINDOW_CRYSTALS = [("core", 3.3, 0.6, 0.15, 0.55), ("core", 2.6, 0.45, 0.75, 0.15), ("gold", 2.4, 0.4, -0.65, 0.45)]
SEAM_SWATCH, NOTCH_SWATCH = "NavyIce", "NavyIce"  # the seam walls and the openings' walls
CORE_SWATCH, GOLD_SWATCH = "AuroraCyan", "Gold"   # the Glow meshes (in game: Neon in these colours)
TILT = (7.0, -5.0)                 # degrees about X and Y: the comet leans a little toward the front left
# the crystals breaking out of the top hole: (heading, lean, length, radius, which glow)
TOP_CRYSTALS = [(1.9, 0.12, 3.7, 0.8, "core"), (-0.5, 0.5, 3.1, 0.64, "core"), (3.5, 0.58, 2.8, 0.58, "core"),
                (0.75, 0.55, 2.9, 0.56, "gold"), (-2.3, 0.58, 2.7, 0.52, "gold")]


def clip(bm, co, no):
    """Cut bm with the plane through co, drop the side `no` points to, close the cut with one flat face.
    Returns the new faces."""
    co, no = Vector(co), Vector(no).normalized()
    geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
    res = bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-6, plane_co=co, plane_no=no, clear_outer=True)
    edges = [e for e in res["geom_cut"] if isinstance(e, bmesh.types.BMEdge) and e.is_valid and e.is_boundary]
    if not edges:
        return []
    return bmesh.ops.holes_fill(bm, edges=edges, sides=0)["faces"]


def take_faces(part, piece, swatch_of, matrix=Matrix(), recalc=True):
    """Like Part.take, but each face gets its own swatch (swatch_of(face)), so one mesh shows a faceted pattern."""
    piece.transform(matrix)
    if recalc:
        bmesh.ops.recalc_face_normals(piece, faces=piece.faces[:])
    piece.normal_update()
    uv = piece.loops.layers.uv.verify()
    for f in piece.faces:
        u, v = swatch_uv(swatch_of(f))
        for loop in f.loops:
            loop[uv].uv = (u, v)
    for layer in list(piece.faces.layers.int.values()):
        piece.faces.layers.int.remove(layer)
    temp = bpy.data.meshes.new("_kit_temp")
    piece.to_mesh(temp)
    piece.free()
    part.bm.from_mesh(temp)
    bpy.data.meshes.remove(temp)


def crystal(part, base, radius, length, swatch, heading=0.0, lean=0.0, spin=0.0, sides=6, tip=0.72, bevel=0.0, glow_tip=None):
    """A crystal standing on `base`, leaning `lean` radians toward the horizontal direction `heading`: a prism
    with a pointed top. glow_tip=(part, swatch): a slightly bigger cap over its point in that (glowing) part."""
    m = Matrix.Translation(Vector(base)) @ Matrix.Rotation(heading, 4, "Z") @ Matrix.Rotation(lean, 4, "Y") @ Matrix.Rotation(spin, 4, "Z")
    bm = bmesh.new()
    lathe(bm, [(0, 0), (radius, 0), (radius, length * tip), (0, length)], sides)
    part.take(bm, swatch, m, bevel=bevel)
    if glow_tip:
        cap = bmesh.new()
        r = radius * 1.07
        lathe(cap, [(0, length * (tip - 0.1)), (r, length * (tip - 0.1)), (r, length * tip), (0, length * 1.03)], sides)
        glow_tip[0].take(cap, glow_tip[1], m)
    return m


def gem(part, centre, axis, radius, length, swatch, sides=6, spin=0.0):
    """A double-pointed crystal centred on `centre` along `axis`."""
    bm = bmesh.new()
    lathe(bm, [(0, -length / 2), (radius, -length * 0.18), (radius, length * 0.18), (0, length / 2)], sides)
    part.take(bm, swatch, Matrix.Translation(Vector(centre)) @ align_z(axis) @ Matrix.Rotation(spin, 4, "Z"))


def support(n):
    """How far the rock's starting egg reaches along the unit direction n (an ellipsoid with a taller top)."""
    a, b, up, down = RADII
    c = up if n.z > 0 else down
    return math.sqrt((a * n.x) ** 2 + (b * n.y) ** 2 + (c * n.z) ** 2)


def facet_swatch(n, rng):
    """Frost on the top facets, pale icy blue on the upper sides, deeper blue lower down."""
    if n.z > 0.86:
        return "SnowWhite"
    if n.z > 0.6:
        return rng.choice(("FrostLight", "FrostLight", "IceBlue"))
    if n.z > 0.3:
        return rng.choice(("IceBlue", "IceBlue", "GlacierBlue"))
    if n.z > 0.0:
        return rng.choice(("IceBlue", "GlacierBlue", "GlacierBlue"))
    if n.z > -0.4:
        return rng.choice(("GlacierBlue", "GlacierBlue", "DeepIce"))
    return "DeepIce"


def rock_planes(rng, count=30):
    """The rock's facets: planes spread over its top and sides (big flat facets: a convex chunky boulder), each
    with its colour. [(normal, distance from CENTRE, swatch)]"""
    planes = []
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(count):
        z = 0.92 - 1.5 * (i + 0.5) / count + rng.uniform(-0.04, 0.04)  # no flat top: tilted facets meet in a peak
        z = max(-0.95, min(0.995, z))
        r = math.sqrt(1 - z * z)
        phi = i * golden + rng.uniform(-0.3, 0.3)
        n = Vector((r * math.cos(phi), r * math.sin(phi), z)).normalized()
        planes.append((n, support(n) * rng.uniform(0.88, 0.98), facet_swatch(n, rng)))
    return planes


def rock(planes, skin=1.0, rng=None):
    """A copy of the boulder: a big cube cut by the planes (scaled by skin, each jittered a little when rng is
    given), then a flat bottom. Faces carry a "role": 100 + plane index, 99 the bottom."""
    bm = bmesh.new()
    role = bm.faces.layers.int.new("role")
    bmesh.ops.create_cube(bm, size=26, matrix=Matrix.Translation(CENTRE))
    for f in bm.faces:
        f[role] = -1
    for i, (n, h, _) in enumerate(planes):
        for f in clip(bm, CENTRE + n * h * skin * (rng.uniform(0.98, 1.02) if rng else 1.0), n):
            f[role] = 100 + i
    for f in clip(bm, (0, 0, BASE_Z), (0, 0, -1)):
        f[role] = 99
    if any(f[role] == -1 for f in bm.faces):
        print("WARNING: the rock kept faces of its starting cube")
    return bm


def surface_along(tree, origin, direction):
    d = Vector(direction).normalized()
    hit = tree.ray_cast(Vector(origin) + d * 40, -d)
    return hit if hit[0] is not None else None


def direction(az, el):
    az, el = math.radians(az), math.radians(el)
    return Vector((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), math.sin(el)))


# ---------- the comet ----------

def comet(seed):
    rng = random.Random(seed)
    planes = rock_planes(rng)
    swatch_of_role = {100 + i: sw for i, (_, _, sw) in enumerate(planes)}
    swatch_of_role[99] = "DeepIce"
    base = rock(planes)
    base_tree = BVHTree.FromBMesh(base)
    seeds = [Vector((r * math.cos(math.radians(az)), r * math.sin(math.radians(az)), z)) for az, r, z, _ in SEEDS]
    skins = [s[3] for s in SEEDS]
    count = len(seeds)

    def by_distance(p):
        return sorted(range(count), key=lambda i: (p - seeds[i]).length)

    def bisector(i, j):  # (a point on the plane half way between seeds i and j, its normal toward j)
        return (seeds[i] + seeds[j]) / 2, (seeds[j] - seeds[i]).normalized()

    # surface samples: where every seam and chunk lies on the outside
    samples = []
    for az in range(-180, 180, 3):
        for el in range(-10, 91, 3):
            hit = surface_along(base_tree, CENTRE, direction(az, el))
            if hit:
                p = hit[0]
                order = by_distance(p)
                ds = [(p - seeds[i]).length for i in order]
                samples.append((p, hit[1], order, ds))

    # the openings: the surface point near each wanted direction where three chunks meet
    holes = {}
    for name, ((az, el), depth, k) in HOLES.items():
        want = direction(az, el)
        best = None
        for p, normal, order, ds in samples:
            if (p - CENTRE).normalized().dot(want) < math.cos(math.radians(32)):
                continue
            score = (ds[1] - ds[0]) + (ds[2] - ds[0])
            if best is None or score < best[0]:
                best = (score, p, order)
        _, at, order = best
        axis = (at - CENTRE).normalized()
        if name == "top":
            axis = (axis + Vector((0, 0, 1))).normalized()
        cells = {}
        for i in order[:3]:  # each meeting chunk is cut by one tilted plane facing the opening's middle
            near = [p for p, normal, o, ds in samples if o[0] == i and (p - at).length < 2.2]
            c = sum(near, Vector()) / len(near) if near else seeds[i]
            t = (c - at) - axis * (c - at).dot(axis)
            cells[i] = t.normalized() if t.length > 1e-3 else Vector((1, 0, 0))
        holes[name] = {"at": at, "axis": axis, "apex": at - axis * depth, "k": k, "cells": cells}
        print("hole", name, "at", tuple(round(c, 2) for c in at), "chunks", ["ABCDEF"[i] for i in cells])

    core = Part("IceCometCoreGlow", glow=True)
    gold = Part("IceCometGoldGlow", glow=True)
    chunk_parts = []
    nugget_chunks = set(rng.sample(range(count), 4))
    for i in range(count):
        part = Part("IceCometChunk" + "ABCDEF"[i])
        bm = rock(planes, skins[i], rng)
        role = bm.faces.layers.int.get("role")
        # a few extra chops on this chunk's own outside, so every chunk has its own facets
        inside = [smp for smp in samples if smp[2][0] == i and smp[3][1] - smp[3][0] > 0.9 and smp[0].z > 0.6]
        for c in range(CHOPS if inside else 0):
            p = rng.choice(inside)[0]
            d = ((p - CENTRE).normalized() + Vector((rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), rng.uniform(-0.1, 0.25)))).normalized()
            depth = (p - CENTRE).dot(d) * skins[i] * rng.uniform(0.935, 0.965)
            swatch_of_role[200 + 10 * i + c] = facet_swatch(d, rng)
            for f in clip(bm, CENTRE + d * depth, d):
                f[role] = 200 + 10 * i + c
        for j in range(count):
            if j != i:
                mid, nrm = bisector(i, j)
                for f in clip(bm, mid - nrm * (GAP / 2), nrm):
                    f[role] = 1
        for h in holes.values():
            if i in h["cells"]:
                for f in clip(bm, h["apex"], h["axis"] - h["cells"][i] * h["k"]):
                    f[role] = 2
        bevel_edges(bm, BEVEL, segments=2, angle=15)
        bm.faces.index_update()
        bm.faces.ensure_lookup_table()
        # gold ore nuggets on four of the chunks, away from the seams and openings
        if i in nugget_chunks:
            tree = BVHTree.FromBMesh(bm)
            spots = [s for s in samples if s[2][0] == i and s[3][1] - s[3][0] > 1.0 and 1.0 < s[0].z < CENTRE.z + 2.2
                     and all((s[0] - h["at"]).length > 2.4 for h in holes.values())]
            if spots:
                p0 = rng.choice(spots)[0]
                normal0 = (p0 - CENTRE).normalized()
                tangent = normal0.cross(Vector((0, 0, 1)))
                tangent = tangent.normalized() if tangent.length > 1e-3 else Vector((1, 0, 0))
                bit = normal0.cross(tangent)
                for size, off in ((0.5, (0, 0)), (0.3, (0.72, 0.15)), (0.24, (-0.42, 0.6))):
                    hit = surface_along(tree, CENTRE, p0 + tangent * off[0] + bit * off[1] - CENTRE)
                    if hit and bm.faces[hit[2]][role] >= 99:
                        nug = bmesh.new()
                        blob(nug, (0, 0, 0), (size, size * 0.82, size * 0.55), subdivisions=1, rotation=(0, 0, rng.uniform(0, 3)))
                        part.take(nug, "Gold", Matrix.Translation(hit[0] - hit[1] * size * 0.12) @ align_z(hit[1]))

        def swatch_of(f, role=role):
            r = f[role]
            return SEAM_SWATCH if r == 1 else NOTCH_SWATCH if r == 2 else swatch_of_role.get(r, "GlacierBlue")
        take_faces(part, bm, swatch_of)
        chunk_parts.append(part)

    # the core: a glowing plate in every seam (flush with the rock's surface, so the cracks glow) ...
    for i in range(count):
        for j in range(i + 1, count):
            plate = rock(planes, min(skins[i], skins[j]) * 0.995)
            mid, nrm = bisector(i, j)
            half = GAP * 0.38
            clip(plate, mid + nrm * half, nrm)
            clip(plate, mid - nrm * half, -nrm)
            for k in range(count):
                if k not in (i, j):
                    mk, nk = bisector(i, k)
                    clip(plate, mk + nk * (GAP / 2), nk)
                    mk, nk = bisector(j, k)
                    clip(plate, mk + nk * (GAP / 2), nk)
            if len(plate.faces) >= 4:
                for layer in list(plate.faces.layers.int.values()):
                    plate.faces.layers.int.remove(layer)
                core.take(plate, CORE_SWATCH)
            else:
                plate.free()
    # ... a big faceted gem up the middle to the top opening ...
    top = holes["top"]
    foot = Vector((0, 0, 0.4))
    up = (top["apex"] + top["axis"] * 0.7 - foot)
    body = bmesh.new()
    lathe(body, [(0, 0), (1.5, 1.4), (1.6, up.length - 1.6), (0, up.length)], 6)
    core.take(body, CORE_SWATCH, Matrix.Translation(foot) @ align_z(up) @ Matrix.Rotation(rng.uniform(0, 1), 4, "Z"))
    # ... crystals breaking out of the top opening: three cyan, two gold
    for heading, lean, length, radius, which in TOP_CRYSTALS:
        crystal(core if which == "core" else gold, top["apex"] + Vector((math.cos(heading) * 0.35, math.sin(heading) * 0.35, 0)) - top["axis"] * 0.15,
                radius, length, CORE_SWATCH if which == "core" else GOLD_SWATCH, heading=heading, lean=lean, spin=rng.uniform(0, 1))
    # ... and a cyan crystal pointing out of each window, gold chips round it
    for name, h in holes.items():
        if name == "top":
            continue
        side = h["axis"].cross(Vector((0, 0, 1))).normalized()
        lift = h["axis"].cross(side).normalized()
        if lift.z < 0:
            lift = -lift
        for which, length, radius, tilt_side, tilt_up in WINDOW_CRYSTALS:
            out = (h["axis"] + side * tilt_side + lift * tilt_up).normalized()
            m = Matrix.Translation(h["apex"] - h["axis"] * 0.6) @ align_z(out) @ Matrix.Rotation(rng.uniform(0, 1), 4, "Z")
            bm = bmesh.new()
            lathe(bm, [(0, 0), (radius, 0), (radius, length * 0.72), (0, length)], 6 if which == "core" else 5)
            (core if which == "core" else gold).take(bm, CORE_SWATCH if which == "core" else GOLD_SWATCH, m)
    # gold chips lodged in the seams, their points just out of the crack
    chips = []
    for p, normal, order, ds in samples:
        if ds[1] - ds[0] < 0.08 and ds[2] - ds[0] > 1.1 and p.z > 0.9 and all((p - h["at"]).length > 2.0 for h in holes.values()):
            if all((p - q).length > 2.6 for q in chips) and rng.random() < 0.5:
                chips.append(p)
                gem(gold, p - normal * 0.22, (normal + Vector((rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), 0.2))).normalized(), 0.3, 1.0, GOLD_SWATCH, sides=4, spin=rng.uniform(0, 1))
    print("gold seam chips:", len(chips))
    parts = chunk_parts + [core, gold]
    tilt = Matrix.Rotation(math.radians(TILT[0]), 4, "X") @ Matrix.Rotation(math.radians(TILT[1]), 4, "Y")
    for p in parts:  # lean the whole comet a little, about its foot on the ground
        p.bm.transform(tilt)
    rot = tilt.to_3x3()
    return parts, {name: (tilt @ h["at"], rot @ h["axis"]) for name, h in holes.items()}


# ---------- the crater ----------

def polar_surface(part, rings, segments, swatch_of, wobble, height_noise, rng, z_of=None):
    """An open surface of rings round the origin: rings = [(radius, height)], inner to outer (a radius of 0 is a
    single centre point). wobble(angle) scales every radius past 5 studs (a lumpy outline); swatch_of(r, angle)."""
    bm = bmesh.new()
    grid = []
    for j, (r, z) in enumerate(rings):
        if r < 1e-4:
            grid.append([bm.verts.new((0, 0, z))])
            continue
        row = []
        for i in range(segments):
            a = 2 * math.pi * i / segments
            rr = r * (wobble(a) if r > 5 else 1.0)
            zz = z + (rng.uniform(-height_noise, height_noise) if 0 < j < len(rings) - 1 else 0.0)
            row.append(bm.verts.new((rr * math.cos(a), rr * math.sin(a), zz)))
        grid.append(row)
    centres = []
    for j in range(len(grid) - 1):
        a, b = grid[j], grid[j + 1]
        for i in range(segments):
            i2 = (i + 1) % segments
            if len(a) == 1:
                f = bm.faces.new((a[0], b[i], b[i2]))
            else:
                f = bm.faces.new((a[i], b[i], b[i2], a[i2]))
            centres.append((f, (rings[j][0] + rings[j + 1][0]) / 2, 2 * math.pi * (i + 0.5) / segments))
    sw = {f: swatch_of(r, ang) for f, r, ang in centres}
    bm.normal_update()
    down = sum(1 for f in bm.faces if f.normal.z < 0)
    if down:  # Roblox culls back faces: an open surface must face up
        print("WARNING: %s surface has %d faces facing down" % (part.name, down))
    take_faces(part, bm, lambda f: sw[f], recalc=False)


def crater(seed):
    rng = random.Random(seed)
    scorch, snow = Part("IceCometCraterScorch"), Part("IceCometCraterSnow")
    shards, shards_glow = Part("IceCometShards"), Part("IceCometShardsGlow", glow=True)
    phases = [rng.uniform(0, 2 * math.pi) for _ in range(3)]

    def wobble(a):
        return 1 + 0.035 * math.sin(3 * a + phases[0]) + 0.025 * math.sin(5 * a + phases[1]) + 0.015 * math.sin(8 * a + phases[2])

    # scorch rays: darker streaks from the middle out and up the slope
    rays = [(2 * math.pi * (i + rng.uniform(-0.25, 0.25)) / 7, rng.uniform(0.1, 0.15), rng.uniform(9.4, 10.9)) for i in range(7)]
    bands = ["Rubber", "Gunmetal", "Iron", "SteelDark", "StoneDark"]
    band_phase = [rng.uniform(0, 2 * math.pi) for _ in range(2)]

    def scorch_swatch(r, a):
        # clean, wobbly rings from a near-black middle out to grey at the lip, and darker rays out of the middle
        r *= 1 + 0.07 * math.sin(4 * a + band_phase[0]) + 0.04 * math.sin(7 * a + band_phase[1])
        level = 0 if r < 5.0 else 1 if r < 6.9 else 2 if r < 8.6 else 3 if r < 10.0 else 4
        for ra, width, reach in rays:
            da = abs((a - ra + math.pi) % (2 * math.pi) - math.pi)
            if da < width * (1.35 - r / 13) and r < reach:
                level = max(0, level - 1)
        return bands[level]

    floor = [(0.0, 0.1), (1.8, 0.1), (3.4, 0.11), (4.8, 0.13), (5.9, 0.22), (6.9, 0.42), (7.8, 0.72), (8.7, 1.05),
             (9.5, 1.32), (10.2, 1.48), (10.9, 1.25), (11.5, 0.3)]
    polar_surface(scorch, floor, 64, scorch_swatch, wobble, 0.05, rng)
    # a low ring of pushed-up dirt round the comet's foot, rubble piled on it and strewn over the floor
    ring = bmesh.new()
    lathe(ring, [(3.3, -0.2), (4.6, 0.3), (5.2, 0.42), (5.8, 0.3), (6.6, 0.05), (6.6, -0.2), (3.3, -0.2)], 36)
    bmesh.ops.remove_doubles(ring, verts=ring.verts[:], dist=1e-4)  # close the profile into a solid ring
    scorch.take(ring, "Gunmetal")
    for i in range(16):
        a = 2 * math.pi * i / 16 + rng.uniform(-0.15, 0.15)
        r = rng.uniform(4.5, 5.6)
        s = rng.uniform(0.35, 0.7)
        lump(scorch, (r * math.cos(a), r * math.sin(a), 0.3), (s, s * rng.uniform(0.7, 1.0), s * 0.75), rng.choice(("StoneDark", "Iron", "Gunmetal", "Iron")), subdivisions=1, rot=rng.uniform(0, 3))
    for i in range(9):
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(6.4, 9.2)
        s = rng.uniform(0.3, 0.55)
        z = 0.2 + max(0, (r - 6.0)) * 0.27
        lump(scorch, (r * math.cos(a), r * math.sin(a), z), (s, s * 0.85, s * 0.7), rng.choice(("StoneDark", "Iron", "SteelDark")), subdivisions=1, rot=rng.uniform(0, 3))

    # the snow lip: a lumpy ring surface, chunky clumps along its crest, clods thrown out
    lip = [(9.3, 1.15), (9.9, 1.5), (10.5, 1.68), (11.1, 1.62), (11.6, 1.25), (12.0, 0.7), (12.35, 0.18), (12.55, -0.12)]

    def snow_swatch(r, a):
        for ra, width, reach in rays:  # soot where a scorch ray reaches the lip
            if abs((a - ra + math.pi) % (2 * math.pi) - math.pi) < width * 0.75 and r < 10.6:
                return "StoneLight"
        return "FrostLight" if r < 10.3 and rng.random() < 0.6 else "SnowWhite"
    polar_surface(snow, lip, 48, snow_swatch, wobble, 0.08, rng)
    count = 24
    for i in range(count):
        a = 2 * math.pi * (i + rng.uniform(-0.25, 0.25)) / count
        r = rng.uniform(10.6, 11.3) * wobble(a)
        size = (rng.uniform(1.3, 1.9), rng.uniform(0.9, 1.2), rng.uniform(0.45, 0.6))
        bm = bmesh.new()
        blob(bm, (0, 0, 0), size, subdivisions=2, rotation=(0, rng.uniform(-0.12, 0.12), a + math.pi / 2))
        snow.take(bm, "SnowWhite" if rng.random() < 0.72 else "FrostLight", Matrix.Translation((r * math.cos(a), r * math.sin(a), 1.42)))
    for i in range(14):  # smaller, sooty clumps on the inner face
        a = 2 * math.pi * (i + rng.uniform(-0.3, 0.3)) / 14
        r = rng.uniform(9.7, 10.0) * wobble(a)
        lump(snow, (r * math.cos(a), r * math.sin(a), 1.25), (rng.uniform(0.6, 0.9), rng.uniform(0.5, 0.7), rng.uniform(0.32, 0.42)), "FrostLight", subdivisions=1, rot=a + math.pi / 2)
    for i in range(12):  # clods thrown out past the lip
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(12.1, 12.6)
        s = rng.uniform(0.3, 0.5)
        lump(snow, (r * math.cos(a), r * math.sin(a), 0.05), (s, s * 0.85, s * 0.7), "SnowWhite", subdivisions=1, rot=rng.uniform(0, 3), floor=0.0)

    # ice crystals blown out of the rim, leaning outward; the biggest have glowing tips
    clusters = 10
    big = {2, 4, 6, 7}  # (none of the big ones in front, where players walk up to the comet)
    for c in range(clusters):
        a = 2 * math.pi * (c + rng.uniform(-0.15, 0.15)) / clusters + math.radians(-72)
        r = rng.uniform(10.3, 10.8) * wobble(a)
        base = Vector((r * math.cos(a), r * math.sin(a), 0.75))
        length = rng.uniform(3.8, 4.6) if c in big else rng.uniform(2.3, 3.0)
        radius = rng.uniform(0.75, 0.92) if c in big else rng.uniform(0.5, 0.62)
        lean = rng.uniform(0.42, 0.62)
        lean = min(lean, math.asin(min(1.0, max(0.1, (12.7 - r) / length))))  # keep the tips inside the crater's ~26 studs
        swatch = rng.choice(("CrystalCyan", "IceBlue", "CrystalCyan", "Diamond"))
        crystal(shards, base, radius, length, swatch, heading=a + rng.uniform(-0.25, 0.25), lean=lean, spin=rng.uniform(0, 1), bevel=0.05,
                glow_tip=(shards_glow, "CrystalCyan") if c in big else None)
        for j in range(1 if c % 2 == 0 else 0):
            off = Vector((math.cos(a + 1.6 * (1 if j else -1)), math.sin(a + 1.6 * (1 if j else -1)), 0)) * rng.uniform(0.55, 0.85)
            crystal(shards, base + off - Vector((0, 0, 0.1)), radius * rng.uniform(0.5, 0.7), length * rng.uniform(0.42, 0.62),
                    rng.choice(("IceBlue", "Diamond", "CrystalCyan", "FrostLight")), heading=a + (0.55 if j else -0.55) + rng.uniform(-0.2, 0.2),
                    lean=rng.uniform(0.35, 0.8), spin=rng.uniform(0, 1), bevel=0.04)
    # ice bits knocked off the comet, on the crater floor
    for i in range(10):
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(5.9, 8.8)
        s = rng.uniform(0.28, 0.5)
        z = 0.15 + max(0, (r - 6.0)) * 0.26
        bm = bmesh.new()
        blob(bm, (0, 0, 0), (s, s * 0.8, s * 0.65), subdivisions=1, rotation=(rng.uniform(0, 1), rng.uniform(0, 1), rng.uniform(0, 3)))
        shards.take(bm, rng.choice(("IceBlue", "GlacierBlue", "Diamond")), Matrix.Translation((r * math.cos(a), r * math.sin(a), z)))
    return [scorch, snow, shards, shards_glow]


# ---------- renders (preview only: never exported) ----------

def preview_setup():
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
    sun.data.angle = math.radians(3)
    sun.rotation_euler = Vector((0.45, 0.65, -0.75)).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(sun)
    # the game's own soft cyan-gold PointLight at the comet (client-side in game)
    glow_light = bpy.data.objects.new("PreviewCometLight", bpy.data.lights.new("PreviewCometLight", "POINT"))
    glow_light.data.energy = 1800
    glow_light.data.color = (0.62, 0.93, 1.0)
    glow_light.data.shadow_soft_size = 1.5
    glow_light.location = (0, -0.5, 9.5)
    scene.collection.objects.link(glow_light)
    ground = Part("PreviewGround")
    gbm = bmesh.new()
    rounded_block(gbm, (160, 160, 0.4), Matrix.Translation((0, 0, -0.205)), corner=1, edge=0.1, corner_seg=1, edge_seg=1)
    ground.take(gbm, "SnowWhite")
    ground.finish(scene.collection, materials)
    cam = bpy.data.objects.new("ShotCamera", bpy.data.cameras.new("ShotCamera"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 900, 900, 100
    return cam, sun, bg, glow_light


VIEWS = {
    "three_quarter": ((-25, -31, 17), (0, 0, 2.6), 40),
    "front": ((0, -40, 6.5), (0, 0, 3.6), 45),
    "top": ((0, -0.01, 52), (0, 0, 0), 40),
    "closeup": ((-8.5, -12.5, 7.5), (0, 0, 4.4), 32),
    "eye_60": ((0, -60, 5), (0, 0, 4), 26),
    "eye_20": ((7, -19, 5), (0, 0, 4), 30),
    "back": ((22, 28, 12), (0, 0, 3.2), 40),
}


def render_views(cam, sun, bg, out_dir):
    scene = bpy.context.scene
    os.makedirs(out_dir, exist_ok=True)
    views = dict(VIEWS)
    views["night"] = VIEWS["three_quarter"]
    for name, (at, axis) in comet_info.items():  # straight into each opening, close up (only when named)
        if ONLY_VIEWS and "hole_" + name in ONLY_VIEWS:
            views["hole_" + name] = (tuple(at + axis * 9), tuple(at), 35)
    for view, (eye, target, lens) in views.items():
        if ONLY_VIEWS and view not in ONLY_VIEWS:
            continue
        night = view == "night"
        bg.inputs["Color"].default_value = (0.05, 0.07, 0.16, 1) if night else (0.62, 0.78, 0.95, 1)
        bg.inputs["Strength"].default_value = 0.5 if night else 0.9
        sun.data.energy = 0.25 if night else 2.6
        cam.data.lens = lens
        cam.location = Vector(eye)
        cam.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(out_dir, "IceComet_%s.png" % view)
        bpy.ops.render.render(write_still=True)
        print("rendered", scene.render.filepath)


# ---------- build, check, export ----------

def roblox_centre(obj):
    lo, hi = bounds([obj])
    c = (lo + hi) / 2
    return [round(-c.x, 2), round(c.z, 2), round(c.y, 2)]  # Blender (x, y, z) arrives as Roblox (-x, z, y)


image = bpy.data.images.get("BuildingPalette") or bpy.data.images.load(os.path.join(REPO, "assets", "textures", "BuildingPalette.png"))
image.name = "BuildingPalette"
materials = palette_materials(image)
manifest = read_manifest()
problems = []
os.makedirs(OUT, exist_ok=True)
coll = begin("PlazaIceComet")
comet_parts, comet_info = comet(5)
models = {"IceComet": [p.finish(coll, materials) for p in comet_parts],
          "IceCometCrater": [p.finish(coll, materials) for p in crater(9)]}
everything = []
for name, objs in models.items():
    lo, hi = bounds(objs)
    info = {"file": FILE, "meshes": {o.name: tris_of(o) for o in objs}, "size": [round(hi.x - lo.x, 2), round(hi.z - lo.z, 2), round(hi.y - lo.y, 2)],
            "top": round(hi.z, 2), "bounds": {"x": [round(lo.x, 2), round(hi.x, 2)], "y": [round(lo.y, 2), round(hi.y, 2)], "z": [round(lo.z, 2), round(hi.z, 2)]},
            "centresRoblox": {o.name: roblox_centre(o) for o in objs}}
    info["triangles"] = sum(info["meshes"].values())
    if name == "IceComet":  # the rock alone (its six chunks): where the game's light and tap point go
        rlo, rhi = bounds([o for o in objs if "Chunk" in o.name])
        rc = (rlo + rhi) / 2
        info["rock"] = {"centreRoblox": [round(-rc.x, 2), round(rc.z, 2), round(rc.y, 2)], "top": round(rhi.z, 2),
                        "size": [round(rhi.x - rlo.x, 2), round(rhi.z - rlo.z, 2), round(rhi.y - rlo.y, 2)]}
    for o in objs:
        if info["meshes"][o.name] > MAX_TRIS:
            problems.append("%s has %d triangles" % (o.name, info["meshes"][o.name]))
    problems += check(objs)
    manifest["models"][name] = info
    print(name, json.dumps(info))
    for o in objs:
        print("  %-24s %5d tris  size %s  centre (Roblox) %s" % (o.name, tris_of(o), tuple(round(d, 2) for d in o.dimensions), roblox_centre(o)))
    everything += objs
total = sum(tris_of(o) for o in everything)
print("TOTAL triangles", total)
if total > 25000:
    problems.append("the file has %d triangles (budget about 25k)" % total)
export_fbx(everything, os.path.join(OUT, FILE))
with open(os.path.join(OUT, "plaza_manifest.json"), "w", encoding="utf-8") as handle:
    json.dump(manifest, handle, indent=1, sort_keys=True)
if RENDER:
    cam, sun, bg, light = preview_setup()
    render_views(cam, sun, bg, os.path.join(OUT, "render"))
for p in problems:
    print("PROBLEM:", p)
print("ICE_COMET_DONE", "problems:", len(problems))
