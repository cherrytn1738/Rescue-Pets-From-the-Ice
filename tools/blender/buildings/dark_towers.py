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


def box_piece(size, matrix=Matrix(), taper=1.0, swatch=STONE, glow=False):
    """A hewn block: a sharp-edged box (taper scales its top), 12 triangles. The dark towers' merlons, corbels and window
    frames: cut stone with hard edges suits them, and a rounded block costs ten times the triangles at Legendary quality."""
    w, d, h = size
    bm = bmesh.new()
    rings = []
    for z, s in ((-h / 2, 1.0), (h / 2, taper)):
        rings.append([bm.verts.new(matrix @ Vector((x * s, y * s, z))) for x, y in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2))])
    lo, hi = rings
    bm.faces.new(tuple(reversed(lo)))
    bm.faces.new(tuple(hi))
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    return (faceted(bm), swatch, 0.0, glow)


def battlement(z, radius, count, height=1.0, tooth=1.2, depth=0.8, rot=0.0, ledge=0.55, swatch=STONE, spike_sw=IRON,
               ledge_sw=STONE_DEEP, seed=3, sides=None, spikes=True, spike_every=1):
    """A jagged battlement ring on a shaft of this radius at height z: an outward ledge, hewn merlons, and sharp iron
    spikes of uneven heights on the merlons (every `spike_every`-th one, leaning out a little)."""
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
        hh = height * rnd.uniform(0.85, 1.15)
        m = Matrix.Translation(n * (radius + ledge * 0.45) + Vector((0, 0, z + 0.25 + hh / 2))) @ Matrix.Rotation(a + math.pi / 2, 4, "Z")
        pieces.append(box_piece((width, depth, hh), m, 0.8, swatch))
        if spikes and i % spike_every == 0:
            h = tooth * rnd.uniform(0.6, 1.35)
            lean = n * 0.35 + Vector((0, 0, 1))
            pieces += spike(n * (radius + ledge * 0.45) + Vector((0, 0, z + 0.25 + hh)), lean, h, width * 0.32, spike_sw)
    return pieces


def iron_band(z, radius, sides=8, rot=0.0, height=0.45, studs=True, swatch=IRON, stud_sw=IRON_DARK):
    """An iron band round a faceted shaft, with a stud on every other face."""
    pieces = []
    band = bmesh.new()
    lathe(band, [(0, z - height / 2), (radius + 0.12, z - height / 2), (radius + 0.12, z + height / 2), (0, z + height / 2)], sides, M(rotation=(0, 0, rot)))
    pieces.append((faceted(band), swatch, 0.0, False))
    if studs:
        for i in range(0, sides, 2):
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


def _arch_prism(width, height, depth, y0, z0, swatch, glow):
    """A pointed-arch window shape (a rectangle with a pointed top) in the XY plane, extruded depth along +Z from z0."""
    bm = bmesh.new()
    w = width / 2
    outline = [(-w, y0), (w, y0), (w, y0 + height - w), (0, y0 + height + w * 0.4), (-w, y0 + height - w)]
    lo = [bm.verts.new((x, y, z0)) for x, y in outline]
    hi = [bm.verts.new((x, y, z0 + depth)) for x, y in outline]
    bm.faces.new(tuple(reversed(lo)))
    bm.faces.new(tuple(hi))
    for i in range(len(outline)):
        j = (i + 1) % len(outline)
        bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
    return (faceted(bm), swatch, 0.0, glow)


def slit_window(width=0.42, height=1.8, glow=RED, frame_sw=IRON, depth=0.12):
    """A narrow arrow-slit window (a pointed top) in an iron frame, glowing: on z = 0 facing +Z (place it on a wall)."""
    return [_arch_prism(width, height, 0.1, 0.0, -0.04, glow, True), _arch_prism(width + 0.3, height + 0.3, depth, -0.15, -0.08, frame_sw, False)] \
        + spike((0, height + width * 0.2 + 0.12, 0), (0, 1, 0.15), 0.6, 0.16, frame_sw)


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


FORTRESS_ROLES = {"Talus", "Keep", "Ledges", "Buttresses", "Turrets", "UpperTurrets", "Spires", "Bands", "Windows", "Gate"}


def merged_role(role):
    """The mesh a dark tower's piece goes into: a few big meshes instead of thirty (a maxed plot never fades its eight
    towers, and each mesh is a draw call): Body (the fortress), Top (the crown and the job), Cracks (every energy crack: they
    pulse in game), and on their own the base (Platform, PlinthCracks), the turning Shards and the black Eclipse."""
    if role in ("Platform", "PlinthCracks", "Eclipse", "Shards"):
        return role
    if "Crack" in role:
        return "Cracks"
    if role in FORTRESS_ROLES or role.startswith("Stage"):
        return "Body"
    return "Top"


class Merged:
    """A Builder that puts a dark tower's pieces into merged_role's meshes (the tier functions wrap theirs: b = Merged(b))."""

    def __init__(self, b):
        self.b = b

    def add(self, role, pieces, matrix=Matrix(), organic=False):
        return self.b.add(merged_role(role), pieces, matrix, organic)

    def __getattr__(self, name):
        return getattr(self.b, name)


def octagon_r(face):
    """The corner radius of an octagon whose flat faces are `face` from its centre."""
    return face / math.cos(math.pi / 8)


OCT = math.pi / 8  # an octagon turned so a flat face looks at the ice (-Y)


def turret(c, z0, z1, r, roof_h, seed=1, sides=6, slit=RED, roof=ARCANE, finial=True, band=True):
    """A round tower (a bartizan, or a corner tower down to the ground) at c (x, y): a stone shaft from z0 to z1, a
    jutting battlement, a spiked conical roof `roof_h` tall and an arrow slit facing out."""
    pieces = []
    s = r / 1.3
    m = Matrix.Translation(V(c[0], c[1], 0))
    pieces += place(shaft([(z0, r * 1.08), (z0 + (z1 - z0) * 0.25, r), (z1, r * 0.96)], sides, 0.0, STONE, jag=0.03, seed=seed), m)
    if band:
        pieces += place(iron_band(z0 + (z1 - z0) * 0.6, r, sides, 0.0, 0.3 * s, False), m)
    pieces += place(battlement(z1 - 0.1, r * 0.96, sides, 0.6 * s, 0.7 * s, 0.4 * s, 0.0, 0.38 * s, STONE, IRON, STONE_DEEP, seed=seed + 1, sides=sides), m)
    cap = bmesh.new()
    lathe(cap, [(0, z1 + 0.15), (r * 1.2, z1 + 0.15), (r * 0.66, z1 + roof_h * 0.45), (r * 0.2, z1 + roof_h * 0.88), (0, z1 + roof_h)], sides, m)
    pieces.append((faceted(cap), roof, 0.0, False))
    if finial:
        pieces += spike(V(c[0], c[1], z1 + roof_h - 0.1), (0, 0, 1), roof_h * 0.35, r * 0.15, IRON)
    out = V(c[0], c[1], 0).normalized() if V(c[0], c[1], 0).length > 0.1 else V(0, -1, 0)
    pieces += place(slit_window(0.26 * s + 0.04, 1.0 * s + 0.2, slit, IRON, 0.08), frame(V(c[0], c[1], z0 + (z1 - z0) * 0.72) + out * (r * 0.93), out=out, up=(0, 0, 1)))
    return pieces


def gate(face_y, width, height, z=1.0, glow=PURPLE):
    """A studded iron gate in the front face (-Y) at y = face_y, with a pointed stone arch, a glowing seam and a
    spiked lintel."""
    pieces = []
    k = width / 2.6
    g = front((0, face_y, z))
    pieces.append(box_piece((width, height, 0.2), g @ M((0, height / 2, 0)), 1.0, IRON_DARK))
    for x in (-width * 0.24, width * 0.24):
        for j in range(3):
            pieces += place(rivet(0.09 * k, IRON), g @ M((x, height * (0.2 + 0.28 * j), 0.16)))
    pieces.append(box_piece((0.12, height * 0.92, 0.06), g @ M((0, height * 0.47, 0.13)), 1.0, glow, True))
    w = width / 2 + 0.25
    arch = bmesh.new()
    sweep(arch, [g @ V(-w, 0, 0.05), g @ V(-w, height, 0.05), g @ V(-w * 0.5, height + w * 0.55, 0.05), g @ V(0, height + w * 0.8, 0.05),
                 g @ V(w * 0.5, height + w * 0.55, 0.05), g @ V(w, height, 0.05), g @ V(w, 0, 0.05)], 0.28 * k, 5)
    pieces.append((arch, STONE_DEEP, 0.0, False))
    for x in (-w * 0.6, 0.0, w * 0.6):
        pieces += spike(g @ V(x, height + w * 0.8 - 0.3 * abs(x), 0.15), g.to_3x3() @ V(0, 1, 0.25), (1.0 - 0.2 * abs(x)) * k, 0.15 * k, IRON)
    return pieces


class Fortress:
    """The mass of a dark tower on a square pad (half-size `half`), all in Blender station space (dark_towers.py):
      - a slab filling the pad (the base) and a battered talus (an angled stone skirt) with glowing cracks;
      - a heavy keep with angled walls (keep = (top z, face at the bottom, face at the top); a face is the flat faces'
        distance from the axis), stepped buttresses on its faces (not the front), an iron gate in front (gate_w);
      - `turrets` (r, top z, roof): four round towers on the keep's diagonal corners, from the ground up;
      - `stages` [(z0, z1, face0, face1)]: an octagonal tower narrowing as it rises, each stage turned against the one
        below, set back from it with a jutting battlement ledge on corbels;
      - `upper` (r, height, roof): four turrets on the first setback's corners; `spires` (r, height): spires on the
        second setback's side and back faces;
      - iron bands, arrow slits, purple and red energy cracks up every stage.
    Builds into Builder b and keeps the wall's shape (face, wall) for the crown and the job piece."""

    def __init__(self, b, half, keep, stages, turrets=None, upper=None, spires=None, seed=1, cracks=(6, 5, 4, 3),
                 gate_w=None, buttress_faces=(0, 1, 2, 3, 4, 5, 7), front_clear=None, slits=True, keep_merlons=16):
        self.b, self.half, self.stages, self.seed = b, half, stages, seed
        h = half
        self.top = stages[-1][1]
        # the slab (the base: it fills the pad) and a battered talus on it
        b.add("Platform", shaft([(0.0, octagon_r(h)), (1.0, octagon_r(h) - 0.08)], 8, OCT, STONE_DEEP))
        b.add("Talus", shaft([(0.95, octagon_r(h * 0.96)), (2.4, octagon_r(h * 0.88)), (2.9, octagon_r(h * 0.865))], 8, OCT, STONE_EDGE, jag=0.01, seed=seed))
        for k in range(8):
            a = k * math.pi / 4
            if abs(a - 3 * math.pi / 2) < 0.1:
                continue
            n = V(math.cos(a), math.sin(a), 0)
            t = V(-n.y, n.x, 0)
            p = n * (h * 0.97) + V(0, 0, 0.55)
            w = h * 0.3
            b.add("PlinthCracks", crack([p - t * w + V(0, 0, -0.2), p - t * w * 0.2 + V(0, 0, 0.15), p + t * w * 0.4 + V(0, 0, -0.15), p + t * w + V(0, 0, 0.2)],
                                        0.05 + 0.006 * h, PURPLE if k % 2 else RED))
        # the keep: angled walls and a heavy jutting battlement on corbels
        kz, kf0, kf1 = keep
        self.keep = (2.9, kz, kf0, kf1)
        b.add("Keep", shaft([(2.85, octagon_r(kf0)), (kz, octagon_r(kf1))], 8, OCT, STONE, jag=0.012, seed=seed + 1))
        b.add("Ledges", battlement(kz, octagon_r(kf1), keep_merlons, 0.18 * h, 0.2 * h, 0.14 * h, OCT, 0.2 * h, STONE, IRON, STONE_DEEP, seed=seed + 2, sides=8, spike_every=2))
        self._corbels(kz - 0.08 * h, kf1, 0.1 * h)
        b.add("Bands", iron_band(2.9 + (kz - 2.9) * 0.5, octagon_r(kf0 + (kf1 - kf0) * 0.5), 8, OCT, 0.07 * h, False))
        for k in buttress_faces:
            a = k * math.pi / 4
            r = kf0 - 0.1
            prof = [(r, 1.0), (r + 0.34 * h, 1.0), (r + 0.3 * h, kz * 0.3), (r + 0.22 * h, kz * 0.36), (r + 0.2 * h, kz * 0.66),
                    (r + 0.1 * h, kz * 0.72), (r + 0.06 * h, kz * 0.98), (r - 0.1 * h, kz * 1.02)]
            b.add("Buttresses", fin(a, prof, 0.22 * h, STONE_DEEP))
            d = V(math.cos(a), math.sin(a), 0)
            b.add("Buttresses", spike(d * (r + 0.27 * h) + V(0, 0, kz * 0.33), d * 0.8 + V(0, 0, 1), 0.16 * h, 0.035 * h, IRON))
        b.add("CracksKeep", wall_cracks(lambda z: octagon_r(kf0 + (kf1 - kf0) * (z - 2.9) / (kz - 2.9)), 3.3, kz - 0.6, cracks[0], OCT,
                                        seed=seed + 3, width=0.05 + 0.007 * h, start=OCT + 0.3))
        if gate_w:
            b.add("Gate", gate(-(kf0 + 0.02), gate_w, gate_w * 1.3, 2.85))
        # four round towers on the keep's diagonal corners
        if turrets:
            tr, tz, troof = turrets
            for k in range(4):
                a = math.pi / 4 + k * math.pi / 2
                c = (math.cos(a) * kf0 * 1.1, math.sin(a) * kf0 * 1.1)
                b.add("Turrets", turret(c, 1.0, tz, tr, troof, seed=seed + 10 + k))
        # the stages: narrowing octagons set back from one another, ledges, upper turrets and spires on the setbacks
        for i, (z0, z1, f0, f1) in enumerate(stages):
            rot = OCT if i % 2 == 0 else 0.0
            b.add("Stage%d" % (i + 1), shaft([(z0 - 0.4, octagon_r(f0) + 0.05), (z1, octagon_r(f1))], 8, rot, STONE, jag=0.02, seed=seed + 20 + i))
            n_cracks = cracks[min(i + 1, len(cracks) - 1)]
            b.add("Cracks%d" % (i + 1), wall_cracks(lambda z, i=i: octagon_r(self._face_of(i, z)), z0 + 0.4, z1 - 0.5, n_cracks, rot,
                                                     seed=seed + 30 + i, width=0.045 + 0.006 * h, start=rot + 0.35 + i * 0.4))
            z = z0 + (z1 - z0) * 0.5
            b.add("Bands", iron_band(z, octagon_r(self._face_of(i, z)), 8, rot, 0.06 * h, i == 0))
            if slits:
                for k, a in enumerate((0.0, math.pi / 2, math.pi, -math.pi / 2)):
                    z = z0 + (z1 - z0) * (0.7 if k % 2 else 0.28)
                    if front_clear and abs(a + math.pi / 2) < 0.1 and front_clear[0] < z < front_clear[1]:
                        continue
                    aa = a + (0.0 if rot == OCT else math.pi / 8)
                    p = _pt(on_face(octagon_r(self._face_of(i, z)), aa, 8, rot, 0.0), aa, z)
                    s = min(1.0, f0 / 4.0)
                    b.add("Windows", place(slit_window(0.36 * s + 0.06, 1.6 * s + 0.3, PINK if (k + i) % 2 else RED, IRON, 0.1), frame(p, out=(math.cos(aa), math.sin(aa), 0), up=(0, 0, 1))))
            if i < len(stages) - 1:
                nxt = stages[i + 1][2]
                ledge = 0.15 * h + 0.06 * f1
                b.add("Ledges", battlement(z1, octagon_r(f1), 12 if f1 > 2.2 else 8, 0.15 * h, 0.18 * h, 0.12 * h, rot, ledge, STONE, IRON, STONE_DEEP, seed=seed + 40 + i, sides=8, spike_every=2))
                self._corbels(z1 - 0.08 * h, f1, 0.085 * h, rot)
                if i == 0 and upper:
                    ur, uh, uroof = upper
                    rr = (f1 + nxt) / 2 + ledge * 0.35
                    for k in range(4):
                        a = math.pi / 4 + k * math.pi / 2
                        b.add("UpperTurrets", turret((math.cos(a) * rr, math.sin(a) * rr), z1 + 0.1, z1 + uh, ur, uroof, seed=seed + 50 + k, band=False))
                if i == 1 and spires:
                    sr, sh = spires
                    rr = (f1 + nxt) / 2 + ledge * 0.3
                    for a in (0.0, math.pi / 2, math.pi):
                        c = V(math.cos(a), math.sin(a), 0) * rr
                        b.add("Spires", place(twisted_spire(z1 + 0.2, z1 + sh, sr, 0.0, 5, 0.5, 9, 0.1, STONE, seed=seed + 60 + int(a * 3)), Matrix.Translation(c)))
                        b.add("Spires", place(battlement(z1 + 0.3, sr * 0.95, 5, 0.3 * sr, 0.5 * sr, 0.25 * sr, 0.0, 0.25 * sr, STONE, IRON, STONE_DEEP, seed=seed + 70 + int(a * 3), sides=5, spikes=False), Matrix.Translation(c)))

    def _face_of(self, i, z):
        z0, z1, f0, f1 = self.stages[i]
        t = max(0.0, min(1.0, (z - z0) / (z1 - z0)))
        return f0 + (f1 - f0) * t

    def _corbels(self, z, face, size, rot=OCT):
        for k in range(8):
            a = rot + k * math.pi / 4 + math.pi / 8
            n = V(math.cos(a), math.sin(a), 0)
            p = n * (face + size * 0.4) + V(0, 0, z)
            m = Matrix.Translation(p) @ Matrix.Rotation(a + math.pi / 2, 4, "Z")
            self.b.add("Ledges", [box_piece((size * 1.1, size * 1.3, size * 2.0), m, 1.6, STONE_DEEP)])

    def face(self, z):
        """The flat faces' distance from the axis at height z (the keep, then the stage there), and the stage's turn."""
        z0, kz, kf0, kf1 = self.keep
        if z <= kz:
            return kf0 + (kf1 - kf0) * max(0.0, (z - z0)) / (kz - z0), OCT
        for i, (s0, s1, f0, f1) in enumerate(self.stages):
            if z <= s1 + 0.3:
                return self._face_of(i, z), (OCT if i % 2 == 0 else 0.0)
        return self.stages[-1][3], (OCT if (len(self.stages) - 1) % 2 == 0 else 0.0)

    def wall(self, z, a, lift=0.03):
        """The point on the tower's wall at height z, angle a, and its outward normal."""
        f, rot = self.face(z)
        n = V(math.cos(a), math.sin(a), 0)
        return _pt(on_face(octagon_r(f), a, 8, rot, lift), a, z), n


def dark_cog(radius, teeth=10, thick=0.35, hub=PURPLE_HOT, edge=PURPLE):
    """A spiked iron cog (the 3rd upgrade's moving extra: it turns about +Z), on z = 0, readable on black stone: a
    glowing rim round its edge and a ring round each face (`edge`: the tower's accent, its palette's Main), and a big
    bright hub (`hub`: the accent's Light) inside a glowing ring."""
    pieces = []
    disc = bmesh.new()
    lathe(disc, [(0, -thick / 2), (radius * 0.8, -thick / 2), (radius * 0.84, 0.0), (radius * 0.8, thick / 2), (0, thick / 2)], 12)
    pieces.append((faceted(disc), IRON, 0.0, False))
    for k in range(teeth):
        a = 2 * math.pi * k / teeth
        d = V(math.cos(a), math.sin(a), 0)
        pieces += spike(d * radius * 0.78, d + V(-d.y, d.x, 0) * 0.25, radius * 0.42, thick * 0.55, IRON_DARK)
    rim = bmesh.new()  # the glowing edge, round the disc's rim
    torus(rim, M((0, 0, 0)), radius * 0.83, thick * 0.32, 24, 4)
    pieces.append((rim, edge, 0.0, True))
    for side in (-1, 1):  # and a glowing ring on each face, so it reads face-on too
        ring = bmesh.new()
        torus(ring, M((0, 0, side * thick * 0.5)), radius * 0.66, thick * 0.16, 20, 4)
        pieces.append((ring, edge, 0.0, True))
    core = bmesh.new()
    lathe(core, [(0, -thick / 2 - 0.08), (radius * 0.4, -thick / 2 - 0.08), (radius * 0.4, thick / 2 + 0.08), (0, thick / 2 + 0.18)], 10)
    pieces.append((faceted(core), hub, 0.0, True))
    collar = bmesh.new()  # a glowing collar round the hub
    torus(collar, M((0, 0, 0)), radius * 0.44, thick * 0.22, 16, 4)
    pieces.append((collar, edge, 0.0, True))
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        pieces.append(box_piece((radius * 0.12, radius * 0.5, thick * 1.1), Matrix.Translation(_pt(radius * 0.55, a, 0)) @ Matrix.Rotation(a + math.pi / 2, 4, "Z"), 1.0, IRON_DARK))
    return pieces


def spike_crown(z, radius, count, length, flames=0, lean=1.4, swatch=IRON_DARK, seed=5):
    """The 5th upgrade's signature: a ring of iron spikes leaning out round a crown at height z, with red fire tongues
    between them."""
    rnd = random.Random(seed)
    pieces = []
    for k in range(count):
        a = 2 * math.pi * k / count + 0.13
        pieces += spike(_pt(radius, a, z), V(math.cos(a), math.sin(a), lean), length * rnd.uniform(0.8, 1.25), length * 0.12, swatch)
    for k in range(flames):
        a = 2 * math.pi * (k + 0.5) / flames
        pieces += place(flame_tongue(length * 0.22, length * 1.1, 1.5, RED, "FlameOrange", 5, 6), M(_pt(radius * 1.02, a, z + 0.1)))
    return pieces


class OneRole:
    """A Builder that puts every piece into one role (an upgrade set: one mesh and its glow, not one per piece)."""

    def __init__(self, b, role):
        self.b, self.role = b, role

    def add(self, role, pieces, matrix=Matrix(), organic=False):
        return self.b.add(self.role, pieces, matrix, organic)

    def __getattr__(self, name):
        return getattr(self.b, name)


SET_ROLES = {1: "Better", 2: "Lights", 3: "Extra", 4: "Hit", 5: "Signature"}


def dark_upgrades(u, atts, b, fx, better=None, extra=None, signature=None, lantern=0.32):
    """A dark tower's five upgrade sets (BuildingConfig UpgradeParts: a better working part, lights, a moving extra, a hit
    effect, the signature), at its attachment points. better/extra/signature: the building's own pieces (functions of
    (atts, b, fx)); without one, the shared one: spiked cogs at Gear1/Gear2 for the moving extra. Each set is one mesh
    and its glow (OneRole)."""
    b = OneRole(b, SET_ROLES[u])
    if u == 1 and better:
        better(atts, b, fx)
    elif u == 2:  # dark lanterns
        b.add("Lamps", place(dark_lantern(lantern), atts["Lamp1"]))  # (one mesh for both: fewer draw calls)
        b.add("Lamps", place(dark_lantern(lantern), atts["Lamp2"]))
    elif u == 3:
        if extra:
            extra(atts, b, fx)
        else:
            for key in ("Gear1", "Gear2"):
                b.add("Cogs", place(dark_cog(lantern * 3.2), atts[key] @ M((0, 0, 0.2))))
    elif u == 4:  # a dark burst on every hit (render-only stand-ins: particles in game)
        fx.add("Hit", place(hit_standin(5, PURPLE), atts["Hit"]))
    elif u == 5 and signature:
        signature(atts, b, fx)


def dark_beam(p0, p1, r0, r1, swatch=PURPLE, segments=10):
    """A tapering glow cone from p0 to p1 (a beam or a jet stand-in)."""
    p0, p1 = Vector(p0), Vector(p1)
    bm = bmesh.new()
    cylinder(bm, p0, r0, (p1 - p0).length, segments, top=r1, direction=p1 - p0)
    return [(bm, swatch, 0.0, True)]


def dark_ball(c, r, spikes=14, crack_sw=RED, seed=3):
    """A lumpy black iron ball with sharp spikes and glowing cracks across it (a wrecking ball, a mace head)."""
    pieces = []
    ball = bmesh.new()
    blob(ball, c, (r, r, r * 0.96), 2)
    pieces.append((faceted(ball), STONE_DEEP, 0.0, False))
    for k, d in enumerate(fibonacci_dirs(spikes, 0.4)):
        pieces += spike(Vector(c) + d * (r * 0.9), d, r * 0.6, r * 0.16, IRON_DARK)
    rnd = random.Random(seed)
    for k in range(5):
        a = rnd.uniform(0, 2 * math.pi)
        tilt = rnd.uniform(-0.9, 0.9)
        axis = V(math.cos(a), math.sin(a), tilt).normalized()
        u = axis.orthogonal().normalized()
        w = axis.cross(u)
        pts = []
        for j in range(6):
            th = -0.8 + j * 0.32
            p = (u * math.cos(th) + w * math.sin(th)) * (r * 1.005)
            pts.append(Vector(c) + p + axis * rnd.uniform(-0.12, 0.12) * r)
        pieces += crack(pts, r * 0.05, crack_sw if k % 2 else PURPLE)
    return pieces


def dark_chain(top, end, size=0.5, swatch=IRON_DARK):
    """A heavy chain from top to end: oval links, each turned a quarter against the last (about 48 triangles a link)."""
    top, end = Vector(top), Vector(end)
    d = end - top
    n = max(2, int(d.length / (size * 1.7)))
    pieces = []
    for k in range(n):
        c = top + d * ((k + 0.5) / n)
        m = Matrix.Translation(c) @ align_z(d) @ Matrix.Rotation(k * math.pi / 2, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "X") @ Matrix.Diagonal((1.0, 1.6, 1.0, 1.0))
        bm = bmesh.new()
        torus(bm, m, size * 0.55, size * 0.17, 8, 3)
        pieces.append((bm, swatch, 0.0, False))
    return pieces


def barrel(p0, direction, length, r, muzzle=1.35, swatch=IRON, sides=10):
    """A tapered iron barrel (a cannon, a nozzle) from p0 along direction, flaring to a spiked muzzle."""
    pieces = []
    d = Vector(direction).normalized()
    m = Matrix.Translation(Vector(p0)) @ align_z(d)
    bm = bmesh.new()
    lathe(bm, [(0, 0), (r * 1.15, 0), (r, length * 0.15), (r * 0.9, length * 0.82), (r * muzzle, length * 0.94), (r * muzzle, length), (r * 0.6, length), (0, length - 0.05)], sides, m)
    pieces.append((faceted(bm), swatch, 0.0, False))
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        pieces += spike(m @ V(r * muzzle * math.cos(a), r * muzzle * math.sin(a), length * 0.97), m.to_3x3() @ V(math.cos(a), math.sin(a), 0.6), r * 1.1, r * 0.22, IRON_DARK)
    return pieces


def fire_bowl(z, r, depth, swatch=IRON):
    """A wide spiked iron bowl (a brazier, a crucible) standing at z: its rim r across, `depth` deep, an inner floor."""
    bm = bmesh.new()
    lathe(bm, [(0, z), (r * 0.4, z), (r * 0.82, z + depth * 0.55), (r, z + depth), (r * 0.94, z + depth + 0.15), (r * 0.78, z + depth * 0.72), (0, z + depth * 0.72)], 12)
    return [(faceted(bm), swatch, 0.0, False)]


def dark_aura(atts, fx):
    """A dark tower's aura stand-ins (render only: particles, lightning and a sky beam in game): dark clouds swirling
    round the tower below its crown (a helix down from Storm), crackling purple lightning, a faint purple sky beam."""
    storm = atts["Storm"].to_translation()
    top = atts["Top"].to_translation()
    k_size = max(0.45, min(1.0, top.z / 80.0))
    for k in range(14):
        a = k * 2 * math.pi / 7
        r = (5.0 + 3.0 * math.sin(math.pi * k / 13)) * k_size
        cloud = bmesh.new()
        blob(cloud, storm + V(r * math.cos(a), r * math.sin(a), -1.3 * k * k_size), (2.2 * k_size, 1.6 * k_size, 1.1 * k_size), 1, rotation=(0, 0, a))
        fx.add("AuraClouds", [(cloud, ARCANE if k % 2 else STONE_DEEP, 0.0, False)])
    for k in range(4):
        a = k * math.pi / 2 + 0.5
        r = 5.0 * k_size
        pts = [storm + V(r * math.cos(a + 0.08 * j * (-1) ** j), r * math.sin(a + 0.08 * j * (-1) ** j), (0.5 - 1.6 * j) * k_size) for j in range(5)]
        fx.add("AuraLightning", crack(pts, 0.09, PURPLE_HOT))
    beam = bmesh.new()
    lathe(beam, [(0, 0), (1.2 * k_size, 0), (0.5 * k_size, 22), (0, 22)], 10, Matrix.Translation(top))
    fx.add("AuraSkyBeam", [(beam, PURPLE, 0.0, True)])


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
