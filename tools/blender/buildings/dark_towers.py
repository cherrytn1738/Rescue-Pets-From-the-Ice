# dark_towers.py - shared pieces of the dark-energy Legendary towers (tier 5 of every building since 2026-12-01,
# docs/GAME_DESIGN.md "Height grows fast with each tier"): a dark lord's fortress feel in the buildings' toy style
# (the same palette, bevels and kit), never a copy of a real tower, no giant eye, no skulls.
#
# Black stone and iron (Gunmetal, EyeDark, Iron, ArcaneDeep), sharp spikes and jagged battlements, tall and narrow,
# glowing purple and red energy cracks running up the walls (glow meshes named ...Cracks...: they pulse in game),
# floating rock shards (a ...Shards mesh: it turns round the tower in game).
#
# Loaded by a building module with: exec(open(os.path.join(REPO, "tools", "blender", "buildings", "dark_towers.py"),
# encoding="utf-8").read())  (it runs in the framework's namespace: Builder, lathe, sweep, rounded_block, ...).
# Blender space: z up, front -Y faces the ice, the pad centred on the origin.
import math, random
import bmesh
from mathutils import Vector, Matrix

STONE = "Gunmetal"        # the walls
STONE_DEEP = "EyeDark"    # recesses, the darkest stone
STONE_EDGE = "StoneDark"  # worn edges, rubble
IRON = "Iron"             # bands, doors, arms
IRON_DARK = "Rubber"      # the darkest iron
ARCANE = "ArcaneDeep"     # purple-black: trims, crystals
PURPLE = "RuneViolet"     # the energy (glow)
PURPLE_HOT = "AuroraViolet"
PINK = "MagicPink"
RED = "WarnRed"           # the red energy (glow)
CORONA = "Moonstone"      # the eclipse's bright rim (glow)


def _pt(r, a, z):
    return Vector((r * math.cos(a), r * math.sin(a), z))


def shaft(levels, sides=8, rot=0.0, swatch=STONE, jag=0.0, seed=0):
    """A faceted tapering shaft: levels [(z, radius)] bottom to top, `sides` flat faces, turned by rot. jag: each
    level's corners pushed in or out by up to this share (a rough, hand-cut look). Capped at both ends."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    rings = []
    for z, r in levels:
        ring = []
        for i in range(sides):
            a = rot + 2 * math.pi * i / sides
            k = 1 + (rnd.uniform(-jag, jag) if jag else 0.0)
            ring.append(bm.verts.new(_pt(r * k, a, z)))
        rings.append(ring)
    for lo, hi in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    bm.faces.new(tuple(reversed(rings[0])))
    bm.faces.new(tuple(rings[-1]))
    return [(faceted(bm), swatch, 0.0, False)]


def twisted_spire(z0, z1, r0, r1, sides=6, twist=1.2, steps=14, jag=0.12, swatch=STONE, seed=1, tip=None):
    """A jagged, twisting obsidian needle from z0 (radius r0) to a point at z1 (or a flat top of radius `tip`)."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    rings = []
    for s in range(steps + 1):
        t = s / steps
        z = z0 + (z1 - z0) * t
        r = r0 + (r1 - r0) * t ** 0.9
        if s == steps and tip is None:
            rings.append([bm.verts.new((0, 0, z))])
            continue
        if s == steps:
            r = tip
        rot = twist * t
        ring = []
        for i in range(sides):
            a = rot + 2 * math.pi * i / sides
            k = 1 + rnd.uniform(-jag, jag) * (1 if 0 < s < steps else 0.3)
            ring.append(bm.verts.new(_pt(r * k, a, z)))
        rings.append(ring)
    for lo, hi in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            if len(hi) == 1:
                bm.faces.new((lo[i], lo[j], hi[0]))
            else:
                bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    bm.faces.new(tuple(reversed(rings[0])))
    if len(rings[-1]) > 1:
        bm.faces.new(tuple(rings[-1]))
    return [(faceted(bm), swatch, 0.0, False)]


def spike(base, direction, length, radius, swatch=IRON, sides=4, glow=False):
    """A sharp faceted spike from base along direction."""
    bm = bmesh.new()
    lathe(bm, [(0, 0), (radius, 0), (radius * 0.62, length * 0.38), (0, length)], sides,
          Matrix.Translation(Vector(base)) @ align_z(direction))
    return [(faceted(bm), swatch, 0.0, glow)]


def battlement(z, radius, count, height=1.0, tooth=1.2, depth=0.8, rot=0.0, ledge=0.55, swatch=STONE, spike_sw=IRON,
               ledge_sw=STONE_DEEP, seed=3, sides=None, spikes=True):
    """A jagged battlement ring on a shaft of this radius at height z: an outward ledge, merlons, and sharp iron
    spikes of uneven heights on the merlons (leaning out a little)."""
    rnd = random.Random(seed)
    pieces = []
    sides = sides or count
    ledge_bm = bmesh.new()
    lathe(ledge_bm, [(0, z - 0.5), (radius + 0.05, z - 0.5), (radius + ledge, z - 0.15), (radius + ledge, z + 0.25), (0, z + 0.25)], sides, M(rotation=(0, 0, rot)))
    pieces.append((faceted(ledge_bm), ledge_sw, 0.0, False))
    width = 2 * math.pi * (radius + ledge * 0.5) / count * 0.56
    for i in range(count):
        a = rot + 2 * math.pi * (i + 0.5) / count
        n = Vector((math.cos(a), math.sin(a), 0))
        m = Matrix.Translation(n * (radius + ledge * 0.45) + Vector((0, 0, z + 0.25 + height / 2))) @ align_z(Vector((0, 0, 1))) @ Matrix.Rotation(a + math.pi / 2, 4, "Z")
        merlon = bmesh.new()
        rounded_block(merlon, (width, depth, height), m, corner=0.08, edge=0.06, corner_seg=1, edge_seg=1, taper=0.82)
        pieces.append((merlon, swatch, 0.0, False))
        if spikes:
            h = tooth * rnd.uniform(0.6, 1.35)
            lean = n * 0.35 + Vector((0, 0, 1))
            pieces += spike(n * (radius + ledge * 0.45) + Vector((0, 0, z + 0.25 + height)), lean, h, width * 0.32, spike_sw)
    return pieces


def iron_band(z, radius, sides=8, rot=0.0, height=0.45, studs=True, swatch=IRON, stud_sw=IRON_DARK):
    """An iron band round a faceted shaft, with studs."""
    pieces = []
    band = bmesh.new()
    lathe(band, [(0, z - height / 2), (radius + 0.12, z - height / 2), (radius + 0.12, z + height / 2), (0, z + height / 2)], sides, M(rotation=(0, 0, rot)))
    pieces.append((faceted(band), swatch, 0.0, False))
    if studs:
        for i in range(sides):
            a = rot + 2 * math.pi * (i + 0.5) / sides
            r_face = (radius + 0.12) * math.cos(math.pi / sides)
            stud = bmesh.new()
            lathe(stud, [(0, 0), (0.1, 0), (0.07, 0.09), (0, 0.11)], 4, frame(_pt(r_face, a, z), out=(math.cos(a), math.sin(a), 0)))
            pieces.append((stud, stud_sw, 0.0, False))
    return pieces


def fin(angle, profile, thick=0.5, swatch=STONE):
    """A blade-like buttress fin on the half-plane at `angle`: profile is a closed polygon [(r, z)] (r out from the
    tower axis), extruded `thick` across."""
    bm = bmesh.new()
    t = Vector((-math.sin(angle), math.cos(angle), 0)) * (thick / 2)
    out = Vector((math.cos(angle), math.sin(angle), 0))
    a_side = [bm.verts.new(out * r + Vector((0, 0, z)) + t) for r, z in profile]
    b_side = [bm.verts.new(out * r + Vector((0, 0, z)) - t) for r, z in profile]
    bm.faces.new(a_side)
    bm.faces.new(tuple(reversed(b_side)))
    n = len(profile)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a_side[j], a_side[i], b_side[i], b_side[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return [(faceted(bm), swatch, 0.0, False)]


def crack(points, width=0.11, swatch=PURPLE):
    """A glowing energy crack along a polyline (a thin tube, proud of the wall)."""
    bm = bmesh.new()
    sweep(bm, points, width, 4, radius_end=width * 0.45)
    return [(bm, swatch, 0.0, True)]


def on_face(radius, a, sides, rot=0.0, lift=0.04):
    """The distance from the axis to a faceted shaft's wall at angle a (radius: its corner radius), plus lift."""
    step = 2 * math.pi / sides
    centre = rot + (math.floor((a - rot) / step) + 0.5) * step
    return radius * math.cos(math.pi / sides) / math.cos(a - centre) + lift


def wall_cracks(radius_at, z0, z1, count, rot=0.0, seed=7, swatch=PURPLE, alt=RED, width=0.11, wiggle=0.16, branch=True, sides=8, start=None):
    """`count` jagged energy cracks running up a faceted shaft (corner radius radius_at(z), `sides` faces turned by
    rot) from z0 to z1, zig-zagging across its faces, with short side branches. Every other one in `alt`."""
    rnd = random.Random(seed)
    pieces = []
    for c in range(count):
        a0 = (start if start is not None else rot) + 2 * math.pi * (c + 0.5) / count
        sw = swatch if c % 2 == 0 else alt
        pts = []
        steps = max(4, int((z1 - z0) / 1.6))
        for s in range(steps + 1):
            z = z0 + (z1 - z0) * s / steps + rnd.uniform(-0.3, 0.3) * (0 < s < steps)
            a = a0 + rnd.uniform(-wiggle, wiggle) * (0 < s < steps)
            pts.append(_pt(on_face(radius_at(z), a, sides, rot), a, z))
        pieces += crack(pts, width, sw)
        if branch:
            for k in range(1, steps - 1, 3):
                p = pts[k]
                side = 1 if rnd.random() < 0.5 else -1
                aa = math.atan2(p.y, p.x) + side * 0.22
                zz = p.z + rnd.uniform(0.6, 1.3)
                q = _pt(on_face(radius_at(zz), aa, sides, rot), aa, zz)
                mid = _pt(on_face(radius_at((p.z + zz) / 2), (math.atan2(p.y, p.x) + aa) / 2, sides, rot, 0.07), (math.atan2(p.y, p.x) + aa) / 2, (p.z + zz) / 2)
                pieces += crack([p, mid, q], width * 0.7, sw)
    return pieces


def slit_window(width=0.42, height=1.8, glow=RED, frame_sw=IRON, depth=0.12):
    """A narrow arrow-slit window (a pointed top) in an iron frame, glowing: on z = 0 facing +Z (place it on a wall)."""
    pieces = []
    pane = bmesh.new()
    rounded_block(pane, (width, height, 0.1), M((0, height / 2, 0.03)), corner=width * 0.45, edge=0.02, corner_seg=2, edge_seg=1)
    pieces.append((pane, glow, 0.0, True))
    frm = bmesh.new()
    rounded_block(frm, (width + 0.3, height + 0.3, depth), M((0, height / 2, -0.02)), corner=0.08, edge=0.03, corner_seg=1, edge_seg=1)
    pieces.append((frm, frame_sw, 0.0, False))
    pieces += place(spike((0, height + 0.12, 0), (0, 1, 0.15), 0.6, 0.16, frame_sw), Matrix())
    return pieces


def rock_shard(size, seed, swatch=STONE_EDGE, vein=PURPLE):
    """A jagged floating rock shard (pointed both ends) with a glowing vein, centred on the origin, long along Z."""
    rnd = random.Random(seed)
    bm = bmesh.new()
    sides = 5
    lev = [(-1.0, 0.0), (-0.45, 0.55), (0.15, 0.62), (0.6, 0.38), (1.15, 0.0)]
    rings = []
    for z, r in lev:
        if r == 0:
            rings.append([bm.verts.new((rnd.uniform(-0.1, 0.1) * size, rnd.uniform(-0.1, 0.1) * size, z * size))])
            continue
        rot = rnd.uniform(0, 1)
        rings.append([bm.verts.new(_pt(r * size * rnd.uniform(0.75, 1.2), rot + 2 * math.pi * i / sides, z * size + rnd.uniform(-0.12, 0.12) * size)) for i in range(sides)])
    for lo, hi in zip(rings, rings[1:]):
        for i in range(sides):
            j = (i + 1) % sides
            if len(lo) == 1:
                bm.faces.new((lo[0], hi[j], hi[i]))
            elif len(hi) == 1:
                bm.faces.new((lo[i], lo[j], hi[0]))
            else:
                bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    pieces = [(faceted(bm), swatch, 0.0, False)]
    v = [Vector((0.0, -0.58 * size, -0.55 * size)), Vector((0.08 * size, -0.62 * size, 0.0)), Vector((-0.05 * size, -0.5 * size, 0.55 * size))]
    pieces += crack(v, 0.07 * size, vein)
    return pieces


def shard_ring(centre, radius, count, size, seed=11, tilt=0.18, swatch=STONE_EDGE, vein=PURPLE):
    """`count` rock shards in a loose ring round `centre` (they turn round the tower in game: one ...Shards mesh)."""
    rnd = random.Random(seed)
    pieces = []
    for k in range(count):
        a = 2 * math.pi * k / count + rnd.uniform(-0.2, 0.2)
        r = radius * rnd.uniform(0.9, 1.08)
        p = Vector(centre) + Vector((r * math.cos(a), r * math.sin(a), rnd.uniform(-1.4, 1.4) + math.sin(a * 2) * radius * tilt))
        s = size * rnd.uniform(0.7, 1.25)
        m = Matrix.Translation(p) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(rnd.uniform(-0.7, 0.7), 4, "X") @ Matrix.Rotation(rnd.uniform(-0.5, 0.5), 4, "Y")
        pieces += place(rock_shard(s, seed * 31 + k, swatch, vein), m)
    return pieces


def flame_tongue(radius, height, twist=1.6, outer=PURPLE, inner=PINK, rings=6, segments=6, core=True):
    """A cheap twisting flame tongue along +Z (two meshes: the tongue and a hotter core), glowing."""
    pieces = []
    a = bmesh.new()
    _flame_shape(a, radius, height, twist, rings, segments)
    pieces.append((a, outer, 0.0, True))
    if core:
        c = bmesh.new()
        _flame_shape(c, radius * 0.55, height * 0.55, -twist, max(4, rings - 2), segments, offset=(0, 0, height * 0.05))
        pieces.append((c, inner, 0.0, True))
    return pieces


def fibonacci_dirs(n, seed=0.0):
    """n directions spread evenly over a sphere."""
    out = []
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(n):
        y = 1 - 2 * (i + 0.5) / n
        r = math.sqrt(max(0.0, 1 - y * y))
        a = golden * i + seed
        out.append(Vector((r * math.cos(a), r * math.sin(a), y)))
    return out


def dark_lantern(radius=0.32, glow=PURPLE, metal=IRON):
    """A spiked iron cage lantern with a purple flame (the tier-5 lamp, the 2nd upgrade's light): on z = 0."""
    pieces = []
    cap = bmesh.new()
    lathe(cap, [(0, 0), (radius * 1.25, 0), (radius * 1.25, 0.12), (radius * 0.9, 0.16), (0, 0.16)], 6)
    pieces.append((faceted(cap), metal, 0.0, False))
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        bar = bmesh.new()
        sweep(bar, [_pt(radius * 1.05, a, 0.12), _pt(radius * 1.3, a, radius * 1.4), _pt(radius * 0.9, a, radius * 2.7)], 0.045, 4)
        pieces.append((bar, metal, 0.0, False))
    top = bmesh.new()
    lathe(top, [(0, radius * 2.6), (radius * 1.0, radius * 2.6), (radius * 0.75, radius * 2.85), (0, radius * 2.85)], 6)
    pieces.append((faceted(top), metal, 0.0, False))
    pieces += spike((0, 0, radius * 2.85), (0, 0, 1), radius * 1.6, radius * 0.35, metal)
    pieces += place(flame_tongue(radius * 0.7, radius * 2.1, 1.4, glow, PINK, 5, 6), M((0, 0, 0.18)))
    return pieces


def dark_crystal(height, radius, sides=6, solid=ARCANE, core=PURPLE):
    """A big dark crystal: a faceted ArcaneDeep shell with a glowing purple core showing through cut slots."""
    pieces = []
    shell = bmesh.new()
    lathe(shell, [(0, -0.05), (radius * 0.7, -0.05), (radius, height * 0.12), (radius * 0.95, height * 0.62),
                  (radius * 0.55, height * 0.84), (0, height)], sides)
    pieces.append((faceted(shell), solid, 0.0, False))
    for i in range(sides):
        a = 2 * math.pi * (i + 0.5) / sides
        n = Vector((math.cos(a), math.sin(a), 0))
        pts = [n * (radius * 0.98 * math.cos(math.pi / sides) + 0.02) + Vector((0, 0, height * f)) for f in (0.16, 0.32, 0.5, 0.64)]
        pts = [p + Vector((-n.y, n.x, 0)) * (0.06 * radius * (1 if k % 2 else -1)) for k, p in enumerate(pts)]
        pieces += crack(pts, radius * 0.07, core)
    return pieces
