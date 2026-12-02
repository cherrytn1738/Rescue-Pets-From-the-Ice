# IcePickPost.py - the Ice Pick Post's five tiers and upgrade sets, for tools/blender/buildings/framework.py.
# Pad 8 (the smallest): compact footprints that grow tall. The working part is the ice pick, swinging at
# the ice in front (-Y): a pick on a wooden post, a brass clockwork hammer arm, two crystal-tipped piston
# picks, enchanted picks floating round a rune pillar, and (tier 5, 2026-12-01) the Shadow Spire's giant dark crystal
# pickaxe stabbed into the ground (a dark-energy tower: dark_towers.py).
# Upgrade sets (docs/GAME_DESIGN.md): 1 steel pick heads, 2 lantern on the post, 3 a spring that bounces
# with each swing, 4 ice chips (hit effect), 5 diamond picks with a frost trail.
import re

TIER_Q = {"Scrappy": {"round": 0.8}, "Workshop": {"round": 0.75}, "Frost-tech": {"round": 1.0},
          "Enchanted": {"round": 1.15}, "Legendary": {"round": 0.9}}

PICK_DIR_T1 = Vector((0, -1, -0.2)).normalized()
PICK_DIR_T2 = Vector((0, -1, -0.25)).normalized()
RAM_DIR_T3 = Vector((0, -0.6, -0.8)).normalized()
PICK_DIR_T4 = Vector((0, -1, -0.3)).normalized()
PICK_LEN = {1: 3.0, 2: 2.9, 3: 1.75, 4: 2.4, 5: 3.75}  # mount to the business end, per tier


# ---------- pieces of this building ----------

def pickaxe(L, handle_sw, head_sw, spike_sw, back_sw, r=0.13, spike=1.2, hw=0.3, back="adze",
            spike_glow=False, crystal_spike=False, bands=(), gem=None):
    """An ice pick along +Z from its mount (the pivot): the handle, a socket at z = L, a spike toward -Y
    (down at the ice when the handle points at it) curving a little forward, and an adze blade or a hammer
    face toward +Y."""
    pieces = []
    h = bmesh.new()
    lathe(h, [(0, -0.12), (r * 1.08, -0.12), (r, 0.02), (r * 0.86, L * 0.5), (r, L - 0.25), (r * 0.92, L + hw * 0.9), (0, L + hw * 0.98)], 12)
    pieces.append((h, handle_sw, 0.0, False))
    s = bmesh.new()
    rounded_block(s, (hw * 1.3, hw * 1.45, hw * 1.9), M((0, 0, L)), corner=hw * 0.22, edge=hw * 0.14)
    pieces.append((s, head_sw, 0.0, False))
    if crystal_spike:
        pieces += place(cut_crystal(spike, hw * 0.5, spike_sw, glow=spike_glow), frame((0, -hw * 0.62, L), out=(0, -1, 0.2)))
    else:
        pts = [Vector((0, -hw * 0.6 - spike * u, L + 0.2 * spike * u * u)) for u in (0, 0.25, 0.5, 0.75, 1.0)]
        sp = bmesh.new()
        sweep(sp, pts, hw * 0.42, 8, radius_end=0.03)
        pieces.append((sp, spike_sw, 0.0, spike_glow))
    if back == "adze":
        a = bmesh.new()
        rounded_block(a, (hw * 1.9, spike * 0.5, hw * 0.32), M((0, hw * 0.6 + spike * 0.22, L - 0.05), (0.18, 0, 0)), corner=0.05, edge=0.04)
        pieces.append((a, back_sw, 0.0, False))
    else:  # a hammer face
        hm = bmesh.new()
        lathe(hm, [(0, 0), (hw * 0.62, 0), (hw * 0.62, spike * 0.38), (hw * 0.78, spike * 0.42), (hw * 0.78, spike * 0.54), (hw * 0.6, spike * 0.57), (0, spike * 0.57)], 12,
              frame((0, hw * 0.55, L), out=(0, 1, 0)))
        pieces.append((hm, back_sw, 0.0, False))
    for z, sw in bands:
        ring = bmesh.new()
        torus(ring, M((0, 0, z)), r * 1.05, 0.035, 12, 4)
        pieces.append((ring, sw, 0.0, False))
    if gem:  # a glowing gem set into each side of the socket
        for sx in (-1, 1):
            pieces += place(cut_gem(hw * 0.28, gem), frame((sx * hw * 0.66, 0, L), out=(sx, 0, 0)))
    return pieces


def piston_ram(tip_sw, tip_glow, fin_sw, shaft_sw="SteelLight", diamond=False):
    """Tier 3's piston pick along +Z from the rod end: a collar, a cross head with swept-back fins and a
    long cut-crystal point."""
    pieces = []
    c = bmesh.new()
    lathe(c, [(0, -0.05), (0.26, -0.05), (0.3, 0.1), (0.3, 0.32), (0.22, 0.4), (0, 0.4)], 14)
    pieces.append((c, shaft_sw, 0.0, False))
    pieces += trim_ring(0.31, 0.2, "AuroraCyan", True, minor=0.04, segments=14)
    head = bmesh.new()
    rounded_block(head, (0.42, 1.25, 0.36), M((0, 0, 0.55)), corner=0.12, edge=0.08)
    pieces.append((head, shaft_sw, 0.0, False))
    for sy in (-1, 1):  # fins swept back from the cross head
        fin = bmesh.new()
        rounded_block(fin, (0.12, 0.45, 0.6), M((0, sy * 0.68, 0.32), (sy * 0.45, 0, 0)), corner=0.04, edge=0.03, taper=0.5)
        pieces.append((fin, fin_sw, 0.0, False))
    pieces += place(cut_crystal(1.25, 0.24, tip_sw, glow=tip_glow), M((0, 0, 0.62)))
    if diamond:
        pieces += place(cut_gem(0.12, "CrystalCyan"), frame((0.22, 0, 0.55), out=(1, 0, 0)))
        pieces += place(cut_gem(0.12, "CrystalCyan"), frame((-0.22, 0, 0.55), out=(-1, 0, 0)))
    return pieces


def pick_look(t, kind):
    """The working part of tier t in its own frame: kind is "base", "steel" (1st upgrade) or "diamond" (5th)."""
    L = PICK_LEN[t]
    if t == 1:
        head, spike, back = {"base": ("Iron", "Rust", "Iron"), "steel": ("SteelDark", "SteelLight", "Steel"), "diamond": ("SteelLight", "Diamond", "Diamond")}[kind]
        pieces = pickaxe(L, "PineLight", head, spike, back, r=0.13, spike=1.25, hw=0.32, crystal_spike=(kind == "diamond"),
                         bands=((0.25, "Iron"), (2.55, "Iron")), gem="CrystalCyan" if kind == "diamond" else None)
        for k in range(3):  # a rope grip wound round the handle by the pivot
            ring = bmesh.new()
            torus(ring, M((0, 0, 0.5 + 0.09 * k)), 0.14, 0.04, 10, 4)
            pieces.append((ring, "Pine", 0.0, False))
        return pieces
    if t == 2:
        head, spike, back = {"base": ("Brass", "SteelDark", "Iron"), "steel": ("Brass", "SteelLight", "SteelLight"), "diamond": ("Gold", "Diamond", "SteelLight")}[kind]
        pieces = pickaxe(L, "Iron", head, spike, back, r=0.16, spike=1.2, hw=0.36, back="hammer", crystal_spike=(kind == "diamond"),
                         bands=((0.35, "Brass"), (1.3, "Brass"), (2.3, "Brass")), gem="CrystalCyan" if kind == "diamond" else None)
        pieces += place(gear(0.3, 8, 0.1, 0.08, "Brass", "Copper"), frame((0.19, 0, 1.0), out=(1, 0, 0)))
        return pieces
    if t == 3:
        if kind == "base":
            return piston_ram("CrystalCyan", True, "GlacierBlue")
        if kind == "steel":
            return piston_ram("SteelLight", False, "IceBlue", "Steel")
        return piston_ram("Diamond", False, "CrystalCyan", "SteelLight", diamond=True)
    if t == 4:
        head, spike, glow = {"base": ("Gold", "RuneViolet", True), "steel": ("Gold", "SteelLight", False), "diamond": ("Gold", "Diamond", False)}[kind]
        pieces = pickaxe(L, "Moonstone", head, spike, "Moonstone" if kind != "steel" else "SteelLight", r=0.15, spike=1.45, hw=0.4,
                         spike_glow=glow, crystal_spike=True, bands=((0.3, "Gold"), (1.3, "Gold"), (2.1, "Gold")),
                         gem="AuroraCyan" if kind == "diamond" else "MagicPink")
        pieces += trim_ring(0.34, 0.8, "RuneGlow", True, minor=0.035, segments=16)  # floating rune bands on the handle
        pieces += trim_ring(0.3, 1.6, "RuneGlow", True, minor=0.03, segments=16)
        return pieces
    # t == 5: the knuckle picks on the golem's fist (the fist itself is the tier's working part)
    pieces = []
    for k in range(4):
        x = -0.6 + 0.4 * k
        base = M((x, 0.1, L - 0.15))
        if kind == "steel":
            cone = bmesh.new()
            lathe(cone, [(0, 0), (0.17, 0), (0.15, 0.25), (0.05, 0.75), (0, 0.82)], 8, base)
            pieces.append((cone, "SteelLight", 0.0, False))
            pieces += place(trim_ring(0.18, 0.02, "Gold", minor=0.04, segments=12), base)
        else:
            pieces += place(cut_crystal(0.95, 0.17, "Diamond", glow=False), base)
            pieces += place(trim_ring(0.19, 0.04, "Gold", minor=0.04, segments=12), base)
            pieces += place(cut_gem(0.07, "CrystalCyan"), base @ M((0, -0.2, 0.05)))
    return pieces


def spring(length, radius, wire, cap, turns=6, wire_r=None, cap_glow=False, wire_glow=False):
    """A coil spring along +Z from its base: a wound wire and a washer at each end."""
    n = turns * 10
    pts = [Vector((radius * math.cos(2 * math.pi * i / 10), radius * math.sin(2 * math.pi * i / 10), 0.15 + (length - 0.3) * i / n)) for i in range(n + 1)]
    s = bmesh.new()
    sweep(s, pts, wire_r or radius * 0.15, 6)
    pieces = [(s, wire, 0.0, wire_glow)]
    pieces += place(cyl(radius * 1.25, 0.14, cap, 14), M((0, 0, 0)))
    pieces += place(cyl(radius * 1.25, 0.14, cap, 14), M((0, 0, length - 0.14)))
    if cap_glow:
        pieces += trim_ring(radius * 1.3, 0.07, cap_glow, True, minor=0.035, segments=14)
        pieces += trim_ring(radius * 1.3, length - 0.07, cap_glow, True, minor=0.035, segments=14)
    return pieces


SPRING_LOOK = {  # (length, radius, wire, cap, glow ring, turns)
    1: (1.35, 0.17, "Rust", "Iron", None, 6),
    2: (1.3, 0.2, "Brass", "Copper", None, 6),
    3: (0.95, 0.27, "SteelLight", "GlacierBlue", "AuroraCyan", 5),
    4: (1.45, 0.2, "Gold", "Moonstone", "RuneGlow", 6),
    5: (1.7, 0.3, "Gold", "Gunmetal", "AuroraGreen", 5),
}


def snowflake(size, swatch="Diamond", glow=True):
    """A flat six-armed snowflake in the XY plane (a flurry stand-in)."""
    pieces = []
    for k in range(3):
        a = k * math.pi / 3
        arm = bmesh.new()
        box(arm, (0, 0, 0), (size * 0.12, size * 2, size * 0.06), rotation=(0, 0, a))
        pieces.append((arm, swatch, 0.0, glow))
    for k in range(6):
        a = k * math.pi / 3
        for side in (-1, 1):
            twig = bmesh.new()
            p = Vector((-math.sin(a), math.cos(a), 0)) * size * 0.6
            box(twig, p, (size * 0.08, size * 0.45, size * 0.05), rotation=(0, 0, a + side * 0.7))
            pieces.append((twig, swatch, 0.0, glow))
    return pieces


def ice_chips(t):
    """The 4th upgrade's hit effect stand-in (particles in game): ice shards and a snow puff bursting out
    along +Z, with sparks in the tier's colour."""
    pieces = []
    for k in range(9):
        a = k * 2.3
        sw = ("IceBlue", "Diamond", "FrostLight")[k % 3]
        pieces += place(cut_crystal(0.3 + 0.06 * (k % 3), 0.1 + 0.025 * (k % 2), sw, glow=False),
                        M((0.6 * math.cos(a), 0.6 * math.sin(a), 0.25 + 0.17 * k), (a, 0.6 * k, 0)))
    for dx, dz, r in ((0.0, 0.15, 0.3), (0.3, 0.35, 0.22), (-0.3, 0.3, 0.25)):
        puff = bmesh.new()
        blob(puff, (dx, 0, dz), (r, r, r * 0.8), 1)
        pieces.append((puff, "SnowWhite", 0.0, False))
    spark = {1: "FrostLight", 2: "LampYellow", 3: "CrystalCyan", 4: "RuneGlow", 5: "Gold"}[t]
    for k in range(5):
        a = k * 1.25 + 0.4
        s = bmesh.new()
        cylinder(s, (0.35 * math.cos(a), 0.35 * math.sin(a), 0.2), 0.05, 0.6, 4, direction=(math.cos(a), math.sin(a), 1.3), top=0.0)
        pieces.append((s, spark, 0.0, True))
    return pieces


def frost_trail(points, size=0.13):
    """The 5th upgrade's frost trail stand-in: glittering ice and snowflakes along the swing."""
    pieces = []
    n = len(points)
    for k, p in enumerate(points):
        s = size * (1 - 0.5 * k / n)
        pieces += place(cut_gem(s, "CrystalCyan" if k % 2 else "Diamond"), M(p, (k, 0.7 * k, 0)))
        if k % 3 == 1:
            pieces += place(snowflake(s * 1.8, "Diamond"), M(p + Vector((0.25, 0, 0)), (0.5 * k, 0.3, 0)))
    return pieces


def swing_arc(L, start=0.15, end=1.1, count=10):
    """Where a pick's head was just before it struck: an arc round its pivot, back up the swing (+Y)."""
    return [Vector((0, L * math.sin(a), L * math.cos(a))) for a in (start + (end - start) * k / (count - 1) for k in range(count))]


def pennant(length=0.8, height=0.45, thick=0.04):
    """A triangular cloth pennant in the YZ plane, flying toward -Y from its pole at the origin."""
    bm = bmesh.new()
    pts = [(0, 0), (-length, -height * 0.45 + 0.05), (-length * 0.55, -height * 0.5), (0, -height)]
    a = [bm.verts.new((-thick / 2, y, z)) for y, z in pts]
    b2 = [bm.verts.new((thick / 2, y, z)) for y, z in pts]
    bm.faces.new(a[::-1])
    bm.faces.new(b2)
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((a[i], a[j], b2[j], b2[i]))
    return bm


class Surface:
    """Measures a finished organic mesh so face parts sit on it, not in front of it or inside it."""

    def __init__(self, bm):
        self.points = [v.co.copy() for v in bm.verts]

    def front(self, x, z, reach=0.3):
        return min(p.y for p in self.points if abs(p.x - x) < reach and abs(p.z - z) < reach)

    def top(self, x=None, reach=0.4):
        return max(p.z for p in self.points if x is None or abs(p.x - x) < reach)

    def band(self, z, reach=0.2):
        ring = [p for p in self.points if abs(p.z - z) < reach]
        return ((max(p.x for p in ring) - min(p.x for p in ring)) / 2, (max(p.y for p in ring) - min(p.y for p in ring)) / 2,
                (max(p.x for p in ring) + min(p.x for p in ring)) / 2, (max(p.y for p in ring) + min(p.y for p in ring)) / 2)


def rock(size, cuts=1, levels=2, roundness=0.6, shape=None, lump=0.06, seed=0.0):
    """An icy rock: a box cage pulled toward an ellipsoid, shaped by shape(v), a little lumpy, subdivided."""
    cage = cage_box(size, cuts)
    radii = Vector(size) / 2
    for v in cage.verts:
        unit = Vector((v.co.x / radii.x, v.co.y / radii.y, v.co.z / radii.z))
        if unit.length > 1e-6:
            unit.normalize()
            v.co = v.co.lerp(Vector((unit.x * radii.x, unit.y * radii.y, unit.z * radii.z)), roundness)
        n = math.sin(v.co.x * 3.1 + seed) * math.cos(v.co.y * 2.7 + seed * 1.7) * math.sin(v.co.z * 2.3 + seed * 0.5)
        v.co *= 1 + lump * n
        if shape:
            shape(v)
    return subsurf(cage, levels)


def limb(p0, p1, r0, r1, swatch, seed=0.0, cuts=1):
    """A rock limb from p0 to p1 tapering from r0 to r1."""
    p0, p1 = Vector(p0), Vector(p1)
    L = (p1 - p0).length

    def taper(v):
        s = 0.5 + v.co.z / L
        k = (r0 + (r1 - r0) * s) / max(r0, r1)
        v.co.x *= k
        v.co.y *= k
    bm = rock((2 * max(r0, r1), 2 * max(r0, r1) * 0.92, L + max(r0, r1) * 0.8), cuts, 2, 0.45, taper, 0.07, seed)
    bm.transform(Matrix.Translation(p0) @ align_z(p1 - p0) @ M((0, 0, L / 2)))
    return [(bm, swatch, 0.0, False)]


# ---------- tier 1: Scrappy, a wooden post with a pick ----------

def t1_scrappy(b):
    for k, (sw, grain, y, L, turn) in enumerate((("PineDark", "RustDark", -1.0, 4.3, 0.03), ("Pine", "PineDark", 0.02, 3.9, -0.04), ("PineLight", "Pine", 1.04, 4.1, 0.05))):
        b.add("Base", place(plank(L, 0.98, 0.25, sw, grain, k != 1, k * 1.3), M((0.05 * k, y, 0), (0, 0, turn))))
    for sx in (-1, 1):  # battens nailed across the boards
        b.add("Base", place(plank(3.0, 0.42, 0.14, "PineDark", "RustDark", False, 3 + sx), M((sx * 1.7, 0, 0.25), (0, 0, math.pi / 2))))
    post_y = 0.9
    b.add("Post", place(block((0.95, 0.95, 0.42), "PineDark", corner=0.1, edge=0.06), M((0, post_y, 0.25))))
    b.add("Post", grained_beam((0, post_y, 0.6), (0, post_y, 4.75), 0.55, "Pine", "PineDark"))
    b.add("Post", place(block((0.72, 0.72, 0.16), "PineDark", corner=0.08, edge=0.05), M((0, post_y, 4.72))))
    b.add("Braces", grained_beam((-1.75, post_y, 0.32), (-0.27, post_y, 2.5), 0.3, "PineDark", "RustDark"))
    b.add("Braces", grained_beam((0, 2.6, 0.32), (0, 1.17, 2.6), 0.3, "PineDark", "RustDark"))
    for p in ((-1.75, post_y, 0.4), (0, 2.6, 0.4)):
        b.add("Braces", place(cyl(0.24, 0.12, "StoneDark", 10), M((p[0], p[1], 0.25))))
    for z, tilt in ((2.35, 0.25), (2.55, -0.3)):  # rope lashing where the braces meet the post
        ring = bmesh.new()
        torus(ring, M((0, post_y, z), (tilt, tilt * 0.5, 0)), 0.42, 0.055, 12, 4)
        b.add("Braces", [(ring, "PineLight", 0.0, False)])
    for z in (1.3, 3.3):  # iron straps nailed round the post
        b.add("Post", trim_strip((-0.3, post_y - 0.29, z), (0.3, post_y - 0.29, z), 0.2, "Iron"))
    # the pivot: two oak cheeks out of the post front, an iron axle and bolts
    for sx in (-1, 1):
        b.add("Pivot", place(block((0.14, 0.9, 0.75), "PineDark", corner=0.05, edge=0.04), M((sx * 0.25, 0.27, 3.72))))
        b.add("Pivot", place(bolt(0.09, "Iron", "SteelDark"), frame((sx * 0.32, 0.25, 4.1), out=(sx, 0, 0))))
        b.add("Pivot", place(rivet(0.05, "Iron"), frame((sx * 0.32, 0.5, 3.85), out=(sx, 0, 0))))
    b.add("Pivot", place(cyl(0.08, 0.7, "Iron", 12), frame((-0.35, 0.25, 4.1), out=(1, 0, 0))))
    b.add("Pivot", trim_strip((-0.33, 0.62, 3.6), (0.33, 0.62, 3.6), 0.12, "Iron"))
    # the winch on the post's side: a drum with rope, end boards and an iron crank
    b.add("Winch", place(cyl(0.26, 0.55, "PineDark", 14), frame((0.3, post_y, 1.75), out=(1, 0, 0))))
    for x in (0.3, 0.8):
        b.add("Winch", place(cyl(0.4, 0.06, "Pine", 14), frame((x, post_y, 1.75), out=(1, 0, 0))))
    for k in range(2):
        ring = bmesh.new()
        torus(ring, frame((0.48 + 0.2 * k, post_y, 1.75), out=(1, 0, 0)), 0.28, 0.05, 12, 4)
        b.add("Winch", [(ring, "PineLight", 0.0, False)])
    crank = bmesh.new()
    sweep(crank, [V(0.85, post_y, 1.75), V(1.0, post_y, 1.75), V(1.02, post_y - 0.05, 1.42), V(1.02, post_y - 0.1, 1.2)], 0.045, 6)
    b.add("Winch", [(crank, "Iron", 0.0, False)])
    b.add("Winch", place(cyl(0.07, 0.32, "PineLight", 10), frame((1.02, post_y - 0.1, 1.2), out=(1, 0, 0))))
    b.add("Winch", cable((0.55, post_y - 0.25, 1.95), (0.2, post_y - 0.2, 4.6), 0.12, 0.035, "PineLight", "Iron"))
    # the lantern hook arm on the left of the post
    hook = bmesh.new()
    sweep(hook, [V(-0.25, post_y, 4.4), V(-0.7, post_y, 4.45), V(-1.0, post_y, 4.38), V(-1.0, post_y, 4.2)], 0.045, 6)
    b.add("Post", [(hook, "Iron", 0.0, False)])
    b.add("Post", place(block((0.3, 0.3, 0.04), "Iron", corner=0.04, edge=0.015), frame((-0.28, post_y, 4.4), out=(-1, 0, 0))))
    # the spring bracket on the post front (the 3rd upgrade's spring stands on it)
    b.add("Post", place(block((0.6, 0.38, 0.22), "PineDark", corner=0.06, edge=0.04), M((0, 0.55, 2.5))))
    b.add("Post", place(rivet_ring(0.15, 4, 0.04, "Iron"), M((0, 0.55, 2.72))))
    # a pennant on the post top
    b.add("Post", place(cyl(0.04, 1.0, "PineLight", 8), M((0, post_y, 4.85))))
    b.add("Post", [(pennant(0.75, 0.42), "WarnRed", 0.0, False)], M((0, post_y, 5.82), (0, 0, math.pi / 2 + 0.25)))
    # junk: a wooden bucket of ice chunks, a nailed crate, a rope coil
    bucket = bmesh.new()
    lathe(bucket, [(0, 0), (0.32, 0), (0.42, 0.55), (0.37, 0.55), (0.28, 0.06), (0, 0.06)], 14, M((-1.55, -1.05, 0.25)))
    b.add("Junk", [(bucket, "Pine", 0.0, False)])
    for z, r in ((0.45, 0.41),):
        hoop = bmesh.new()
        torus(hoop, M((-1.55, -1.05, 0.25 + z)), r, 0.03, 14, 4)
        b.add("Junk", [(hoop, "Iron", 0.0, False)])
    for k in range(2):
        a = k * 3.0
        b.add("Junk", place(cut_crystal(0.45 + 0.1 * (k % 2), 0.13, "IceBlue", (0.3 * math.cos(a), 0.3 * math.sin(a)), glow=False), M((-1.55 + 0.15 * math.cos(a), -1.05 + 0.15 * math.sin(a), 0.6))))
    b.add("Junk", place(block((1.0, 0.85, 0.75), "Pine", corner=0.06, edge=0.05), M((1.55, 1.3, 0.25), (0, 0, 0.15))))
    for z in (0.45, 0.8):
        b.add("Junk", place(trim_strip((-0.5, -0.44, 0), (0.5, -0.44, 0), 0.1, "PineDark"), M((1.55, 1.3, z), (0, 0, 0.15))))
    work = frame((0, 0.25, 4.1), out=PICK_DIR_T1)
    b.add("Pick", pick_look(1, "base"), work)
    return {"Work": work, "Lamp1": up_((-1.0, post_y, 3.37)), "Gear1": frame((0, 0.55, 2.72), out=(0, -0.48, 0.88)),
            "Hit": frame((0, -3.3, 0.3), out=(0, -1, 0.6)), "Trail": work, "NamePlate": front((0, -1.55, 0.45)),
            "Aura": up_((0, 0, 0.25)), "Top": up_((0, post_y, 5.85))}


# ---------- tier 2: Workshop, a brass clockwork hammer arm ----------

def t2_workshop(b):
    for k in range(6):
        b.add("Deck", place(plank(6.8, 1.0, 0.45, "Pine", "PineDark", k in (0, 5), k * 0.9), M((0, -2.65 + k * 1.06, 0))))
    rail_tops = {}
    for sx in (-1, 1):
        for sy in (-1, 1):
            p = (sx * 3.05, sy * 2.85)
            b.add("Rail", beam_between((p[0], p[1], 0.45), (p[0], p[1], 1.95), 0.3, swatch="PineDark"))
            b.add("Rail", place(cyl(0.22, 0.12, "Brass", 8), M((p[0], p[1], 1.95))))
            rail_tops[(sx, sy)] = Vector((p[0], p[1], 1.75))
    for a, c in (((-1, 1), (1, 1)), ((-1, -1), (-1, 1)), ((1, -1), (1, 1))):
        b.add("Rail", pipe_between(rail_tops[a], rail_tops[c], 0.06, "Brass"))
    # the clockwork housing: iron with a brass lid, a riveted brass plate and a pressure dial
    b.add("Housing", place(lidded_box((2.8, 2.3, 2.6), "Iron", "Brass", "Brass"), M((0, 1.15, 0.45))))
    b.add("Housing", place(riveted_plate(1.6, 0.9, 0.06, "Brass", "Copper", 0.5), front((0, -0.02, 1.25))))
    b.add("Housing", place(vent(1.0, 0.6, 4, "Iron", "Brass"), frame((-1.42, 1.15, 1.5), out=(-1, 0, 0))))
    b.add("Housing", place(dial(0.25, "Cream", "Brass", "WarnRed", 0.4), frame((-1.42, 0.45, 2.45), out=(-1, 0, 0))))
    # the clock tower: a brass box with a big clock face, copper corner trims, a cornice and a pyramid roof
    b.add("Tower", place(block((2.1, 1.9, 2.3), "Brass", corner=0.25, edge=0.12), M((0, 1.15, 3.05))))
    b.add("Tower", place(dial(0.78, "Cream", "Brass", "Iron", 0.9), front((0, 0.19, 4.25))))
    b.add("Tower", place(trim_ring(0.84, 0, "Copper", minor=0.07, segments=24), front((0, 0.18, 4.25))))
    for k in range(4):  # hour studs
        a = k * math.pi / 2
        b.add("Tower", place(rivet(0.05, "Iron"), front((0.66 * math.cos(a), 0.16, 4.25 + 0.66 * math.sin(a)))))
    for sx in (-1, 1):
        for y in (0.22,):
            b.add("Tower", trim_strip((sx * 1.04, y, 3.1), (sx * 1.04, y, 5.3), 0.16, "Copper"))
    b.add("Tower", place(block((2.45, 2.25, 0.22), "Copper", corner=0.25, edge=0.06), M((0, 1.15, 5.33))))
    roof = bmesh.new()
    lathe(roof, [(0, 5.55), (1.72, 5.55), (1.6, 5.72), (0.3, 6.95), (0, 7.05)], 4, M((0, 1.15, 0), (0, 0, math.pi / 4)))
    b.add("Tower", [(roof, "Copper", 0.0, False)])
    b.add("Tower", place(cyl(0.1, 0.55, "Brass", 10), M((0, 1.15, 6.95))))
    ball = bmesh.new()
    blob(ball, (0, 1.15, 7.6), (0.17, 0.17, 0.17), 2)
    b.add("Tower", [(ball, "Brass", 0.0, False)])
    b.add("Tower", place(cut_crystal(0.4, 0.08, "Brass", glow=False, sides=4), M((0, 1.15, 7.72))))
    # the wind-up key on the back
    b.add("Key", place(cyl(0.1, 0.65, "Brass", 10), frame((0, 2.1, 4.25), out=(0, 1, 0))))
    for sx in (-1, 1):
        loop = bmesh.new()
        torus(loop, frame((sx * 0.34, 2.8, 4.25), out=(0, 1, 0)), 0.28, 0.08, 14, 4)
        b.add("Key", [(loop, "Brass", 0.0, False)])
    hub = bmesh.new()
    blob(hub, (0, 2.8, 4.25), (0.16, 0.12, 0.16), 1)
    b.add("Key", [(hub, "Brass", 0.0, False)])
    # gears on the sides: a big spoked gear meshing with a small one, an escapement wheel on the tower
    b.add("Gears", place(spoked_gear(1.0, 10, 0.24, 0.14, 4, "Brass", "Copper"), frame((1.52, 1.15, 1.75), out=(1, 0, 0))))
    b.add("Gears", place(gear(0.5, 8, 0.22, 0.12, "Copper", "Brass"), frame((1.52, 2.05, 2.85), out=(1, 0, 0))))
    b.add("Gears", place(gear(0.55, 10, 0.16, 0.1, "Brass", "Iron"), frame((-1.1, 1.15, 4.3), out=(-1, 0, 0))))
    # the steam pipe with copper bands and a whistle
    b.add("Pipe", pipe_between((-1.3, 2.0, 3.05), (-1.3, 2.0, 6.3), 0.16, "Brass"))
    for z in (4.0, 5.4):
        b.add("Pipe", place(trim_ring(0.18, 0, "Copper", minor=0.04, segments=12), M((-1.3, 2.0, z))))
    whistle = bmesh.new()
    lathe(whistle, [(0, 6.3), (0.2, 6.3), (0.24, 6.45), (0.18, 6.6), (0.22, 6.72), (0, 6.78)], 12, M((-1.3, 2.0, 0)))
    b.add("Pipe", [(whistle, "Copper", 0.0, False)])
    # the arm's mount: brass cheek plates, an iron axle with bolts, a ratchet wheel
    for sx in (-1, 1):
        b.add("Mount", place(block((0.14, 0.8, 0.85), "Brass", corner=0.06, edge=0.04), M((sx * 0.32, -0.3, 2.88))))
        b.add("Mount", place(bolt(0.1, "Iron", "Brass"), frame((sx * 0.4, -0.35, 3.3), out=(sx, 0, 0))))
    b.add("Mount", place(cyl(0.09, 0.84, "Iron", 12), frame((-0.42, -0.35, 3.3), out=(1, 0, 0))))
    b.add("Mount", place(block((0.7, 0.4, 0.25), "Iron", corner=0.06, edge=0.04), M((0, -0.15, 1.7))))
    # deck clutter: a toolbox, an oil can, a coal scuttle
    b.add("Clutter", place(lidded_box((0.9, 0.5, 0.45), "WarnRedDark", "WarnRed", "Brass"), M((2.2, 1.6, 0.45), (0, 0, -0.2))))
    can = bmesh.new()
    lathe(can, [(0, 0), (0.2, 0), (0.2, 0.38), (0.11, 0.5), (0, 0.5)], 12, M((-2.3, -1.7, 0.45)))
    spout = bmesh.new()
    sweep(spout, [V(-2.2, -1.7, 0.88), V(-2.0, -1.8, 1.08), V(-1.8, -1.9, 1.15)], 0.03, 6, radius_end=0.02)
    b.add("Clutter", [(can, "Brass", 0.0, False), (spout, "Copper", 0.0, False)])
    work = frame((0, -0.35, 3.3), out=PICK_DIR_T2)
    b.add("Arm", pick_look(2, "base"), work)
    return {"Work": work, "Lamp1": up_((-3.05, -2.85, 2.02)), "Lamp2": up_((3.05, -2.85, 2.02)),
            "Gear1": frame((0, -0.15, 1.95), out=(0, -0.42, 0.91)), "Steam1": up_((-1.3, 2.0, 6.8)),
            "Hit": frame((0, -3.4, 0.3), out=(0, -1, 0.6)), "Trail": work, "NamePlate": front((0, -3.17, 0.25)),
            "Aura": up_((0, 0, 0.45)), "Top": up_((0, 1.15, 8.1))}


# ---------- tier 3: Frost-tech, crystal-tipped piston picks with blue coils ----------

def t3_frosttech(b):
    b.add("Deck", block((7.7, 7.7, 0.75), "SnowWhite", corner=1.2, edge=0.28))
    b.add("Deck", place(block((6.9, 6.9, 0.25), "IceBlue", corner=0.95, edge=0.1), M((0, 0, 0.75))))
    for sx in (-1, 1):
        b.add("Deck", place(inset_panel(1.3, 1.0, 0.05, "FrostLight", "GlacierBlue", True), M((sx * 2.6, -2.5, 1.0))))
        b.add("Deck", place(vent(1.2, 0.36, 4, "GlacierBlue", "SteelLight"), front((sx * 2.5, -3.84, 0.38))))
        for sy in (-1, 1):
            b.add("Deck", place(bolt(0.1, "SteelLight", "GlacierBlue"), M((sx * 3.1, sy * 3.1, 1.0))))
    for p0, p1 in (((-1.5, -3.87, 0.4), (1.5, -3.87, 0.4)), ((-2.6, 3.87, 0.4), (2.6, 3.87, 0.4)),
                   ((-3.87, -2.6, 0.4), (-3.87, 2.6, 0.4)), ((3.87, -2.6, 0.4), (3.87, 2.6, 0.4))):
        b.add("Deck", trim_strip(p0, p1, 0.16, "AuroraCyan", True))
    # the core tower: banded white shell, a visor, a screen, a back vent, a hinged lid
    ty = 1.2
    b.add("Tower", place(block((2.8, 2.3, 4.3), "SnowWhite", corner=0.9, edge=0.55), M((0, ty, 1.0))))
    for z in (2.3, 3.75):
        b.add("Tower", place(block((2.86, 2.36, 0.07), "GlacierBlue", corner=0.92, edge=0.02), M((0, ty, z))))
    b.add("Tower", place(block((2.1, 0.3, 0.6), "NavyIce", corner=0.25, edge=0.1), M((0, ty - 1.12, 4.25))))
    for z in (4.12, 4.95):
        b.add("Tower", trim_strip((-0.9, ty - 1.28, z), (0.9, ty - 1.28, z), 0.07, "AuroraCyan", True))
    b.add("Tower", place(screen(0.9, 0.5, "AuroraCyan", "NavyIce", 3), front((0, ty - 1.15, 3.05))))
    b.add("Tower", place(vent(1.2, 0.6, 5, "GlacierBlue", "SteelLight"), frame((0, ty + 1.16, 3.0), out=(0, 1, 0))))
    b.add("Tower", place(block((2.4, 1.9, 0.3), "SteelLight", corner=0.7, edge=0.12), M((0, ty, 5.3))))
    b.add("Tower", place(hinge(1.2, 0.07, 4, "GlacierBlue"), M((0, ty + 0.95, 5.38))))
    b.add("Tower", place(handle(0.5, 0.18, 0.04, "GlacierBlue"), front((0, ty - 0.93, 5.45))))
    # the coil spire: insulators, the wound coil and its glowing top
    b.add("Coil", place(cyl(0.7, 0.3, "GlacierBlue", 16), M((0, ty, 5.6))))
    b.add("Coil", place(coil(0.5, 3.2, turns=6, core="SteelDark", wire="IceBlue", top="AuroraCyan"), M((0, ty, 5.9))))
    for z in (6.2, 6.8):
        b.add("Coil", place(cyl(0.82, 0.12, "IceBlue", 16), M((0, ty, z))))
    for k in range(3):
        a = k * 2 * math.pi / 3 + math.pi / 2
        fin = bmesh.new()
        rounded_block(fin, (0.12, 0.7, 1.1), M((0.72 * math.cos(a), ty + 0.72 * math.sin(a), 6.5), (0, 0, a)), corner=0.05, edge=0.04, taper=0.5)
        b.add("Coil", [(fin, "GlacierBlue", 0.0, False)])
    # back coils on the deck corners, hoses to the tower
    for sx in (-1, 1):
        b.add("BackCoils", place(block((1.0, 1.0, 0.5), "SteelLight", corner=0.25, edge=0.1), M((sx * 2.65, 2.65, 1.0))))
        b.add("BackCoils", place(coil(0.3, 2.0, turns=5, core="SteelDark", wire="GlacierBlue", top="AuroraCyan"), M((sx * 2.65, 2.65, 1.5))))
        b.add("BackCoils", cable((sx * 1.4, ty + 0.6, 2.0), (sx * 2.2, 2.65, 1.35), 0.25, 0.1, "NavyIce", "GlacierBlue", ribs=2))
        b.add("BackCoils", place(cut_crystal_cluster(0.4, "CrystalCyan", "SteelLight", 4), M((sx * 3.0, -1.0, 1.0), (0, 0, sx))))
    # the two piston picks: a mount on each side of the tower, a piston wound with a glowing coil, a rod
    atts = {}
    D = RAM_DIR_T3
    for i, sx in enumerate((-1, 1)):
        side = "PistonA" if sx < 0 else "PistonB"
        b.add(side, place(block((0.8, 1.2, 1.2), "SteelLight", corner=0.3, edge=0.15), M((sx * 1.75, 0.7, 3.8))))
        b.add(side, place(inset_panel(0.6, 0.6, 0.04, "FrostLight", "GlacierBlue", False), frame((sx * 2.16, 0.7, 4.4), out=(sx, 0, 0))))
        p0 = Vector((sx * 1.75, 0.15, 4.3))
        b.add(side, place(cyl(0.3, 0.5, "GlacierBlue", 14), frame(p0 - D * 0.35, out=D)))
        b.add(side, place(cyl(0.34, 1.5, "SteelLight", 16), frame(p0, out=D)))
        for s in (0.05, 1.45):
            b.add(side, place(trim_ring(0.35, 0, "GlacierBlue", minor=0.06, segments=16), frame(p0 + D * s, out=D)))
        helix = [Vector((0.39 * math.cos(2 * math.pi * k / 10), 0.39 * math.sin(2 * math.pi * k / 10), 0.25 + 1.0 * k / 50)) for k in range(51)]
        wire = bmesh.new()
        sweep(wire, helix, 0.05, 6)
        b.add(side + "Coil", [(wire, "AuroraCyan", 0.0, True)], frame(p0, out=D))
        p1 = p0 + D * 1.5
        b.add(side, place(cyl(0.14, 1.0, "Steel", 12), frame(p1, out=D)))
        b.add(side, beam_between((sx * 1.75, -0.45, 1.0), (sx * 1.75, -0.45, 3.45), 0.24, swatch="SteelLight"))
        b.add(side, place(cyl(0.28, 0.12, "GlacierBlue", 12), M((sx * 1.75, -0.45, 1.0))))
        b.add(side, cable((sx * 1.4, ty - 0.6, 2.2), (sx * 1.75, -0.75, 3.15), 0.3, 0.07, "NavyIce", "GlacierBlue"))
        work = frame(p1 + D * 1.0, out=D)
        b.add("Pick" + "AB"[i], pick_look(3, "base"), work)
        suffix = "" if i == 0 else "2"
        atts["Work" + suffix] = work
        atts["Trail" + suffix] = work
        atts["Lamp" + str(i + 1)] = up_((sx * 1.75, 0.7, 5.0))
        atts["Gear" + str(i + 1)] = frame(p1 + D * 0.02, out=D)
    atts.update({"Hit": frame((0, -3.4, 0.3), out=(0, -1, 0.6)), "NamePlate": front((0, -3.86, 0.38)),
                 "Aura": up_((0, 0, 1.0)), "Top": up_((0, ty, 9.6)), "Steam1": up_((0, ty, 9.6))})
    return atts


# ---------- tier 4: Enchanted, picks orbiting a rune pillar ----------

PILLAR_Y = 0.6


def pillar_radius(z):
    return 0.95 + (0.78 - 0.95) * (z - 2.0) / 6.4


def t4_enchanted(b):
    dais = bmesh.new()
    lathe(dais, [(0, 0), (3.75, 0), (3.75, 0.3), (3.55, 0.35), (3.55, 0.55), (3.3, 0.8), (0, 0.8)], 6)
    b.add("Dais", [(dais, "Moonstone", 0.04, False)])
    plinth = bmesh.new()
    lathe(plinth, [(0, -0.01), (3.9, -0.01), (3.9, 0.18), (0, 0.18)], 6)
    b.add("Dais", [(plinth, "StoneDark", 0.03, False)])
    b.add("Dais", place(trim_ring(3.5, 0, "RuneViolet", minor=0.08, segments=6), M((0, 0, 0.56))))
    b.add("Dais", place(engraved_rune_ring(2.6, "RuneGlow", "ArcaneDeep", "RuneViolet", 14), M((0, 0, 0.8))))
    for k in range(6):
        a = k * math.pi / 3
        if k not in (4, 5):  # the two front corners stay clear for the lamps' pedestals
            b.add("DaisCrystals", place(cut_crystal_cluster(0.45, "CrystalCyan" if k % 2 else "RuneViolet", "Moonstone", 4), M((3.25 * math.cos(a), 3.25 * math.sin(a), 0.78), (0, 0, a))))
        fa = a + math.pi / 6
        ap = 3.75 * math.cos(math.pi / 6)
        b.add("Dais", place(gem_setting(0.13, "AuroraCyan", "Gold", 4), frame((ap * math.cos(fa), ap * math.sin(fa), 0.18), out=(math.cos(fa), math.sin(fa), 0))))
    # the rune pillar: a tapering obelisk on a plinth, gold bands, glowing runes and gems on its faces
    py = PILLAR_Y
    b.add("Pillar", place(block((2.0, 2.0, 0.6), "StoneDark", corner=0.15, edge=0.08), M((0, py, 0.8))))
    b.add("Pillar", place(block((1.75, 1.75, 0.2), "Gold", corner=0.12, edge=0.05), M((0, py, 1.3))))
    obelisk = bmesh.new()
    lathe(obelisk, [(0, 1.4), (1.35, 1.4), (1.34, 2.0), (pillar_radius(8.4) * 1.414, 8.4), (1.2, 8.55), (1.2, 8.8), (0, 9.5)], 4,
          M((0, py, 0), (0, 0, math.pi / 4)))
    b.add("Pillar", [(obelisk, "Moonstone", 0.04, False)])
    for z in (2.05, 8.45):
        band = bmesh.new()
        torus(band, M((0, py, z), (0, 0, math.pi / 4)), pillar_radius(z) * 1.414 + 0.05, 0.08, 4, 4)
        b.add("Pillar", [(band, "Gold", 0.0, False)])
    for f in range(4):
        a = f * math.pi / 2
        n = Vector((math.cos(a), math.sin(a), 0))
        for j, z in enumerate((3.0, 4.6, 6.2)):
            p = Vector((0, py, z)) + n * (pillar_radius(z) * 0.99 + 0.02)
            b.add("Runes", place(rune_glyph(0.55, f * 3 + j, "RuneGlow", 0.05), frame(p, out=n)))
        p = Vector((0, py, 7.55)) + n * (pillar_radius(7.55) * 0.99)
        b.add("Pillar", place(gem_setting(0.17, "MagicPink" if f % 2 else "AuroraCyan", "Gold", 4), frame(p, out=n)))
    # the floating crown crystal with a gold halo and orbiting gems
    b.add("Crown", place(cut_crystal(2.3, 0.55, "CrystalCyan"), M((0, py, 10.0))))
    b.add("Crown", place(cut_crystal(0.7, 0.55, "CrystalCyan"), Matrix.Translation((0, py, 10.08)) @ Matrix.Rotation(math.pi, 4, "X")))
    halo = bmesh.new()
    torus(halo, M((0, py, 10.7), (0.35, 0.2, 0)), 0.95, 0.05, 24, 4)
    b.add("Crown", [(halo, "Gold", 0.0, False)])
    for k in range(3):
        a = k * 2 * math.pi / 3
        b.add("Crown", place(cut_gem(0.13, "MagicPink"), M((1.0 * math.cos(a), py + 1.0 * math.sin(a), 10.7 + 0.3 * math.sin(a)))))
    # rune rings orbiting the pillar
    b.add("Orbit", place(engraved_rune_ring(1.9, "AuroraGreen", "ArcaneDeep", "Moonstone", 12), M((0, py, 5.1), (0.22, 0.1, 0))))
    b.add("Orbit", place(engraved_rune_ring(1.55, "RuneGlow", "ArcaneDeep", "RuneViolet", 10), M((0, py, 8.0), (-0.18, 0.15, 0.4))))
    # two more enchanted picks orbiting behind (decoration), floating rune stones
    b.add("OrbitPicks", pick_look(4, "base"), frame((-0.5, py + 1.0, 7.2), out=(-1, 0.35, 0.2)))
    b.add("OrbitPicks", pick_look(4, "base"), frame((0.5, py + 1.0, 3.4), out=(1, 0.45, -0.15)))
    for f in range(4):  # gold strips down the obelisk's corners
        a = f * math.pi / 2 + math.pi / 4
        c = Vector((math.cos(a), math.sin(a), 0))
        b.add("Pillar", trim_strip(Vector((0, py, 2.15)) + c * pillar_radius(2.15) * 1.414, Vector((0, py, 8.35)) + c * pillar_radius(8.35) * 1.414, 0.14, "Gold"))
        b.add("Pillar", place(cut_crystal_cluster(0.32, "RuneViolet" if f % 2 else "CrystalCyan", "Moonstone", 3), M((1.15 * math.cos(a), py + 1.15 * math.sin(a), 0.8), (0, 0, a))))
    for k in range(4):  # crystal shards floating round the crown
        a = k * math.pi / 2 + 0.5
        b.add("Crown", place(cut_crystal(0.6, 0.12, "RuneViolet" if k % 2 else "CrystalCyan"), M((1.45 * math.cos(a), py + 1.3 * math.sin(a), 9.3 + 0.35 * k), (0.3 * math.sin(a), 0.3 * math.cos(a), 0))))
    for k in range(5):
        a = k * 2 * math.pi / 5 + 0.9
        stone = rock((0.5, 0.35, 0.6), 1, 1, 0.3, seed=k)
        stone.transform(M((2.75 * math.cos(a), py + 2.4 * math.sin(a) * 0.9, 3.3 + 0.6 * k), (0.2, 0.1, a)))  # inside the pad
        b.add("RuneStones", [(stone, "StoneDark", 0.0, False)])
        n = Vector((math.cos(a), math.sin(a), 0))
        b.add("RuneStones", place(rune_glyph(0.32, k + 1, "RuneGlow", 0.03), frame(Vector((2.75 * math.cos(a), py + 2.4 * math.sin(a) * 0.9, 3.3 + 0.6 * k)) + n * 0.18, out=n)))
    # moonstone pedestals for the lamps, floating rune discs under the picks' pivots
    for sx in (-1, 1):
        ped = bmesh.new()
        lathe(ped, [(0, 0), (0.42, 0), (0.42, 0.12), (0.22, 0.25), (0.18, 0.65), (0.32, 0.75), (0.3, 0.8), (0, 0.8)], 6, M((sx * 2.5, -1.9, 0.8)))
        b.add("Pedestals", [(ped, "Moonstone", 0.0, False)])
        b.add("Pedestals", place(trim_ring(0.31, 0.75, "Gold", minor=0.04, segments=6), M((sx * 2.5, -1.9, 0.8))))
    work_at = {1: Vector((-1.15, -0.9, 4.3)), 2: Vector((1.15, -0.9, 6.4))}
    atts = {}
    for i in (1, 2):
        p = work_at[i]
        disc = bmesh.new()
        lathe(disc, [(0, -0.08), (0.42, -0.08), (0.46, 0.0), (0.42, 0.08), (0, 0.08)], 6)
        b.add("Pedestals", [(disc, "Moonstone", 0.0, False)], M((p.x, p.y, p.z - 1.95)))
        b.add("Pedestals", place(trim_ring(0.46, 0, "RuneGlow", True, minor=0.03, segments=6), M((p.x, p.y, p.z - 1.95))))
        work = frame(p, out=PICK_DIR_T4)
        b.add("Pick" + "AB"[i - 1], pick_look(4, "base"), work)
        b.add("Pick" + "AB"[i - 1], trim_ring(0.3, 0, "RuneGlow", True, minor=0.04, segments=16), frame(p, out=(1, 0, 0)))
        suffix = "" if i == 1 else "2"
        atts["Work" + suffix], atts["Trail" + suffix] = work, work
        atts["Gear" + str(i)] = up_((p.x, p.y, p.z - 1.87))
    atts.update({"Lamp1": up_((-2.5, -1.9, 1.6)), "Lamp2": up_((2.5, -1.9, 1.6)), "Steam1": up_((0, py, 12.4)),
                 "Hit": frame((0, -3.4, 0.3), out=(0, -1, 0.6)), "NamePlate": front((0, -3.27, 0.4)),
                 "Aura": up_((0, 0, 0.8)), "Top": up_((0, py, 12.4))})
    return atts


# ---------- the framework's interface ----------



def _works(atts):
    return [(k, atts[k]) for k in sorted(atts) if re.fullmatch(r"Work\d*", k)]


def _earlier_upgrades(u, t, atts, b, fx):
    """Tiers 1-4 (tier 5: shadow_upgrades)."""
    works = _works(atts)
    if u in (1, 5):  # steel pick heads, then diamond picks with a frost trail
        for i, (key, m) in enumerate(works):
            b.add(("Spikes" if t == 5 else "Pick") + "AB"[i], pick_look(t, "steel" if u == 1 else "diamond"), m)
        if u == 5:
            for i, (key, m) in enumerate(works):
                if t == 3:
                    points = [Vector((0, 0.0, 1.2 - 0.3 * k)) for k in range(9)]
                elif t == 5:
                    points = swing_arc(3.2, 0.2, 1.2, 12)
                else:
                    points = swing_arc(PICK_LEN[t], 0.15, 1.1, 10)
                fx.add("Trail" + "AB"[i], place(frost_trail(points), m))
    elif u == 2:  # the lantern on the post (warning lamps, then glowing gems from Frost-tech on)
        for key in ("Lamp1", "Lamp2"):
            if key in atts:
                b.add("Lamp" + key[-1], place(tier_lamp(t), atts[key]))
    elif u == 3:  # the spring that bounces with each swing
        length, radius, wire, cap, ring, turns = SPRING_LOOK[t]
        for key in ("Gear1", "Gear2"):
            if key in atts:
                b.add("Spring" + key[-1], place(spring(length, radius, wire, cap, turns, cap_glow=ring), atts[key]))
    else:  # ice chips
        fx.add("Hit", place(ice_chips(t), atts["Hit"]))


# ---------- tier 5: Legendary - the Shadow Spire (a dark-energy tower, dark_towers.py) ----------
#
# A front-pad Legendary (40 studs): a slim, jagged spire each side of the plot's open front frames the ice block and
# never hides it from the plaza. A black stone needle in three stepped hexagonal stages (each turned against the one
# below) on a jagged rock base, iron bands and battlements, thorns spiralling up, purple and red energy cracks, a
# glowing dark crystal at its tip and floating rock shards. Its job: it holds a giant dark crystal pickaxe whose long
# point stabs the ground in front of it, cracking it with purple light (Work at the pick's head, Hit at its point).

exec(open(os.path.join(REPO, "tools", "blender", "buildings", "dark_towers.py"), encoding="utf-8").read())

SPIRE = [(3.3, 2.35, 14.0, 1.85, 0.0), (14.9, 1.72, 25.9, 1.2, math.pi / 6), (26.8, 1.08, 35.6, 0.5, 0.0)]
PICK_HEAD = V(0.2, -3.45, 5.0)    # the pickaxe's head (its crystal crescent, across the pad: it reads from front and back)
PICK_TIP = V(-3.15, -3.4, 0.12)   # its long point, stabbed into the ground
PICK_GRIP = V(0.0, -2.45, 14.2)   # the top of its haft, held by the spire's clamp
SPIRE_TOP = 40.0


def _spire_r(z):
    """The spire's corner radius and its stage's turn at height z."""
    for z0, r0, z1, r1, rot in SPIRE:
        if z <= z1 + 0.45:
            t = max(0.0, min(1.0, (z - z0) / (z1 - z0)))
            return r0 + (r1 - r0) * t, rot
    z0, r0, z1, r1, rot = SPIRE[-1]
    return r1, rot


def _wall(z, a, lift=0.03):
    r, rot = _spire_r(z)
    return _pt(on_face(r, a, 6, rot, lift), a, z)


def tier_shadow_spire(b):
    # the plinth: a dark octagonal slab with glowing cracks; a jagged rock base on it
    b.add("Platform", shaft([(0.0, 4.15), (0.95, 4.05)], 8, math.pi / 8, STONE_DEEP))
    for k in range(8):
        a = k * math.pi / 4
        if abs(a - 3 * math.pi / 2) < 0.1:
            continue
        n = V(math.cos(a), math.sin(a), 0)
        t = V(-n.y, n.x, 0)
        p = n * 3.86 + V(0, 0, 0.5)
        b.add("PlinthCracks", crack([p - t * 1.1 + V(0, 0, -0.2), p - t * 0.2 + V(0, 0, 0.15), p + t * 0.6 + V(0, 0, -0.15), p + t * 1.2 + V(0, 0, 0.18)], 0.07, PURPLE if k % 2 else RED))
    b.add("Rocks", shaft([(0.9, 3.45), (2.2, 3.05), (3.5, 2.5)], 7, 0.3, STONE, jag=0.14, seed=4))
    for k in range(7):
        a = 0.75 + k * 2 * math.pi / 7
        d = V(math.cos(a), math.sin(a), 0)
        b.add("Rocks", spike(d * 2.9 + V(0, 0, 1.7), d * 0.8 + V(0, 0, 1), 1.3 + 0.5 * (k % 3), 0.32, STONE_EDGE, 5))
        if k % 2 == 0:
            b.add("Crystals", place(dark_crystal(1.2 + 0.4 * (k % 3), 0.26), Matrix.Translation(d * 3.35 + V(0, 0, 0.95)) @ align_z(d * 0.5 + V(0, 0, 1))))
    # the spire: three stepped hexagonal stages, each turned against the one below, with ledges between them
    for i, (z0, r0, z1, r1, rot) in enumerate(SPIRE):
        b.add("Spire" + "ABC"[i], shaft([(z0 - 0.3, r0 + 0.05), (z1, r1)], 6, rot, STONE, jag=0.03, seed=20 + i))
        b.add("Cracks" + "ABC"[i], wall_cracks(lambda z, i=i: SPIRE[i][1] + (SPIRE[i][3] - SPIRE[i][1]) * (z - SPIRE[i][0]) / (SPIRE[i][2] - SPIRE[i][0]),
                                                 z0 + 0.4, z1 - 0.4, (4, 3, 2)[i], rot, seed=30 + i, width=0.09, sides=6, start=rot + 0.5))
    b.add("Battlements", battlement(14.3, 1.86, 6, 0.75, 0.9, 0.5, 0.0, 0.55, STONE, IRON, STONE_DEEP, seed=41, sides=6))
    b.add("Battlements", battlement(26.2, 1.2, 6, 0.6, 0.75, 0.42, math.pi / 6, 0.45, STONE, IRON, STONE_DEEP, seed=42, sides=6))
    for z in (7.0, 10.9, 18.4, 22.4, 30.0, 33.2):
        r, rot = _spire_r(z)
        b.add("Bands", iron_band(z, r, 6, rot, 0.36))
        for k in range(6):  # a spiked collar
            a = rot + k * math.pi / 3
            if abs(math.atan2(math.sin(a + math.pi / 2), math.cos(a + math.pi / 2))) < 0.3 and z < 20:
                continue
            b.add("Bands", spike(_pt(r + 0.1, a, z), V(math.cos(a), math.sin(a), 0.25), 0.75 - 0.012 * z, 0.13, IRON))
    # thorns spiralling up the spire
    for k in range(26):
        z = 4.4 + k * 1.18
        if 13.4 < z < 15.4 or 25.3 < z < 27.2:
            continue
        a = 0.4 + k * 2.399
        if abs(math.atan2(math.sin(a + math.pi / 2), math.cos(a + math.pi / 2))) < 0.6 and z < 20.5:
            continue  # (the pick's haft and clamp)
        d = V(math.cos(a), math.sin(a), 0)
        length = 1.6 + 1.4 * ((k * 3) % 5) / 4 - 0.03 * z
        b.add("Thorns", spike(_wall(z, a, -0.05), d + V(0, 0, 0.65), max(0.8, length), 0.32 - 0.005 * z, IRON_DARK))
    # arrow slits
    for k, (a, z) in enumerate(((-math.pi / 2 + 1.05, 6.2), (math.pi / 2, 8.6), (math.pi / 2 + 1.05, 11.2), (0.0, 18.0), (math.pi, 20.5), (-math.pi / 2, 22.8), (-math.pi / 2, 29.8), (math.pi / 2, 31.0))):
        r, rot = _spire_r(z)
        p = _wall(z, a, 0.0)
        n = V(math.cos(a), math.sin(a), 0)
        b.add("Windows", place(slit_window(0.3 - 0.003 * z, 1.4 - 0.012 * z, RED if k % 2 else PINK, IRON, 0.1), frame(p, out=n, up=(0, 0, 1))))
    # the crown: iron prongs holding a glowing dark crystal at the tip
    b.add("Crown", battlement(35.4, 0.55, 5, 0.35, 0.55, 0.3, 0.0, 0.3, STONE, IRON, STONE_DEEP, seed=51, sides=6))
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        prong = bmesh.new()
        sweep(prong, [_pt(0.45, a, 35.6), _pt(0.95, a, 36.6), _pt(0.85, a, 38.0), _pt(0.4, a, 39.0)], 0.16, 5, radius_end=0.04)
        b.add("Crown", [(prong, IRON, 0.0, False)])
    b.add("TipCrystal", place(dark_crystal(SPIRE_TOP - 35.75, 0.62, 6, ARCANE, PURPLE), M((0, 0, 35.75))))
    glow = bmesh.new()
    lathe(glow, [(0, 36.6), (0.36, 37.2), (0.3, 38.6), (0, 39.4)], 6)
    b.add("TipCrystal", [(faceted(glow), PURPLE_HOT, 0.0, True)])
    # floating rock shards round the top stage (they turn round the spire in game)
    b.add("Shards", shard_ring(V(0, 0, 29.6), 4.2, 7, 1.0, seed=61, tilt=0.12))
    # blade fins on the lower stage (not at the front, where the pick's haft is) and horns at the battlement corners
    for a in (math.pi / 2, math.pi / 2 + 2 * math.pi / 3, math.pi / 2 - 2 * math.pi / 3):
        prof = [(2.1, 3.4), (3.65, 3.4), (3.15, 6.4), (3.45, 7.1), (2.75, 10.6), (2.95, 11.3), (2.05, 13.9)]
        b.add("Fins", fin(a, prof, 0.42, STONE_DEEP))
        d = V(math.cos(a), math.sin(a), 0)
        b.add("Fins", spike(d * 3.3 + V(0, 0, 7.0), d + V(0, 0, 0.6), 1.2, 0.18, IRON))
    for a in (math.pi / 2 + math.pi / 3, math.pi / 2 - math.pi / 3, -math.pi / 2 + math.pi / 3 * 0.0 + math.pi):
        prof = [(1.5, 15.2), (2.6, 15.2), (2.25, 17.9), (2.45, 18.5), (1.95, 21.8), (1.3, 25.6)]
        b.add("Fins", fin(a, prof, 0.34, STONE_DEEP))
    for k in range(3):
        a = math.pi / 6 + k * 2 * math.pi / 3
        prof = [(0.9, 26.9), (1.9, 26.9), (1.55, 29.9), (1.7, 30.5), (1.15, 33.4), (0.6, 35.6)]
        b.add("Fins", fin(a, prof, 0.28, STONE_DEEP))
    for z, r, rot in ((14.55, 2.45, 0.0), (26.45, 1.68, math.pi / 6)):
        for k in range(6):
            a = rot + k * math.pi / 3
            horn = bmesh.new()
            d = V(math.cos(a), math.sin(a), 0)
            sweep(horn, [d * r + V(0, 0, z), d * (r + 0.55) + V(0, 0, z + 0.45), d * (r + 0.75) + V(0, 0, z + 1.3)], 0.17, 5, radius_end=0.03)
            b.add("Horns", [(horn, IRON_DARK, 0.0, False)])
    # the job: a giant pickaxe with a dark crystal head, its long point stabbed into the ground at the spire's foot; its
    # iron haft rises to a spiked clamp on the spire (an arm and a chain hold it)
    C = PICK_HEAD
    long_pts = [C + V(-0.35, 0, -0.1), C + V(-1.5, 0.0, -0.7), C + V(-2.6, 0.03, -2.1), PICK_TIP]
    short_pts = [C + V(0.35, 0, 0.1), C + V(1.5, 0, 0.65), C + V(2.5, 0, 1.55), C + V(3.05, 0, 2.9)]
    for pts, r0 in ((long_pts, 0.86), (short_pts, 0.72)):
        blade = bmesh.new()
        sweep(blade, pts, r0, 6, radius_end=0.04)
        b.add("PickBlade", [(faceted(blade), ARCANE, 0.0, False)])
        core = [p + V(0, -0.42 * r0 * (1 - k / (len(pts) - 1)) - 0.06, 0.12 * (1 - k / (len(pts) - 1))) for k, p in enumerate(pts)]
        b.add("PickBlade", crack(core, 0.15, PURPLE_HOT))
        back = [p + V(0, 0.42 * r0 * (1 - k / (len(pts) - 1)) + 0.06, 0.1 * (1 - k / (len(pts) - 1))) for k, p in enumerate(pts)]
        b.add("PickBlade", crack(back, 0.13, PINK))
    haft_dir = (PICK_GRIP - C).normalized()
    socket = bmesh.new()
    rounded_block(socket, (1.9, 1.5, 1.9), Matrix.Translation(C) @ align_z(haft_dir), corner=0.26, edge=0.14, corner_seg=2, edge_seg=1)
    b.add("PickHead", [(socket, IRON_DARK, 0.0, False)])
    for sx in (-1, 1):
        b.add("PickHead", spike(C + V(0, sx * 0.62, 0.15), (0, sx, 0.25), 0.7, 0.16, IRON))
    haft = bmesh.new()
    sweep(haft, [C + haft_dir * 0.6, C + haft_dir * 5.0, PICK_GRIP + haft_dir * 0.6], 0.3, 8)
    b.add("Haft", [(haft, IRON, 0.0, False)])
    for f in (0.62, 0.7, 0.78):  # the grip's wraps
        wrap = bmesh.new()
        torus(wrap, Matrix.Translation(C + (PICK_GRIP - C) * f) @ align_z(haft_dir), 0.33, 0.08, 10, 4)
        b.add("Haft", [(wrap, IRON_DARK, 0.0, False)])
    b.add("Haft", spike(PICK_GRIP + haft_dir * 0.6, haft_dir, 1.1, 0.26, IRON_DARK))
    # the clamp on the spire that holds the haft: an iron ring with spikes, an arm to the wall and a chain from above
    clamp = PICK_GRIP - haft_dir * 0.4
    ring = bmesh.new()
    torus(ring, Matrix.Translation(clamp) @ align_z(haft_dir), 0.52, 0.17, 16, 6)
    b.add("Clamp", [(ring, IRON_DARK, 0.0, False)])
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        m = Matrix.Translation(clamp) @ align_z(haft_dir)
        b.add("Clamp", spike(m @ V(0.58 * math.cos(a), 0.58 * math.sin(a), 0), m.to_3x3() @ V(math.cos(a), math.sin(a), 0.2), 0.6, 0.12, IRON))
    face = _wall(clamp.z, -math.pi / 2, 0.0)
    arm = bmesh.new()
    sweep(arm, [face + V(0, 0.35, 0.1), face + V(0, -0.2, 0.15), clamp + V(0, 0.45, 0.05)], 0.26, 6)
    b.add("Clamp", [(arm, IRON, 0.0, False)])
    chain_top = _wall(19.6, -math.pi / 2, 0.0)
    chain_end = clamp + V(0, 0.1, 0.5)
    links = max(3, int((chain_end - chain_top).length / (0.18 * 2.3)))  # (kit chain: down -Z, a link every 2.3 sizes)
    b.add("Clamp", place(chain(links, 0.18, IRON_DARK), Matrix.Translation(chain_top + V(0, -0.15, 0)) @ align_z(chain_top - chain_end)))
    # where it stabs: glowing cracks in the ground round the point (kept on the pad) and broken rock
    T = PICK_TIP
    for k in range(6):
        a = -0.2 + k * 0.42  # (round the point's inner side and back: never off the pad's edges)
        d = V(math.cos(a), math.sin(a), 0)
        t = V(-d.y, d.x, 0)
        p0 = V(T.x, T.y, 0.04)
        pts = [p0 + d * 0.35, p0 + d * 0.75 + t * 0.18, p0 + d * 1.1 - t * 0.12]
        b.add("ImpactCracks", crack(pts, 0.07, PURPLE if k % 2 else RED))
    for k, (dx, dy) in enumerate(((0.8, 0.2), (0.3, 0.75), (1.1, 0.7))):
        chunk = rock_shard(0.32 + 0.06 * k, 80 + k, STONE_EDGE, PURPLE)
        b.add("Rubble", place(chunk[:1], Matrix.Translation(V(T.x + dx, T.y + dy, 0.22)) @ Matrix.Rotation(1.35, 4, "X") @ Matrix.Rotation(k * 1.7, 4, "Y")))
    work_dir = (PICK_TIP - C).normalized()
    return {"Work": frame(C, out=work_dir), "Trail": frame(C + work_dir * 1.5, out=work_dir),
            "Hit": frame(V(T.x, T.y, 0.35), out=(0, -1, 0.6)),
            "Lamp1": up_((-1.55, -1.05, 14.65)), "Lamp2": up_((1.55, -1.05, 14.65)),
            "Gear1": frame(clamp + V(-0.75, 0.2, -2.0), out=(0, 0, 1)), "Gear2": frame(clamp + V(0.75, 0.2, -2.0), out=(0, 0, 1)),
            "Steam1": up_((0, -1.0, 26.6)), "NamePlate": front((1.7, -3.9, 0.48)),
            "Aura": up_((0, 0, 0.95)), "Top": up_((0, 0, SPIRE_TOP)), "Crown": up_((0, 0, 37.5)), "Storm": up_((0, 0, 37.0)),
            "Shards": up_((0, 0, 29.6))}


TIER_FNS = [t1_scrappy, t2_workshop, t3_frosttech, t4_enchanted, tier_shadow_spire]


def shadow_upgrades(u, atts, b, fx):
    work, hit = atts["Work"], atts["Hit"]
    down = work.to_3x3() @ V(0, 0, 1)
    if u == 1:  # steel pick heads: iron sheaths on both points of the crystal head, iron straps by the socket
        C = PICK_HEAD
        for base, tip, r in ((C + V(-2.3, 0.02, -1.6), PICK_TIP + V(0.05, 0, 0.15), 0.56), (C + V(2.3, 0, 1.35), C + V(3.12, 0, 3.05), 0.44)):
            sheath = bmesh.new()
            lathe(sheath, [(0, -0.05), (r, -0.05), (r * 0.82, (tip - base).length * 0.45), (0, (tip - base).length)], 6,
                  Matrix.Translation(base) @ align_z(tip - base))
            b.add("SteelHead", [(faceted(sheath), IRON, 0.0, False)])
        for x in (-0.85, 0.95):
            strap = bmesh.new()
            torus(strap, Matrix.Translation(C + V(x * 1.1, 0, 0.42 * (x > 0) - 0.4 * (x < 0))) @ align_z((1, 0, 0.45 if x > 0 else -0.45)), 0.8, 0.11, 12, 4)
            b.add("SteelHead", [(strap, IRON, 0.0, False)])
    elif u == 2:  # dark lanterns on the lower battlement
        b.add("Lamp1", place(dark_lantern(0.3), atts["Lamp1"]))
        b.add("Lamp2", place(dark_lantern(0.3), atts["Lamp2"]))
    elif u == 3:  # the springs that bounce with each strike, with glowing rings
        for key in ("Gear1", "Gear2"):
            b.add("Spring" + key[-1], place(spring(1.7, 0.3, IRON, IRON_DARK, 5, cap_glow=PURPLE), atts[key]))
    elif u == 4:  # a crystal-chip burst (render-only stand-ins: particles in game)
        fx.add("Hit", place(hit_standin(5, PURPLE), hit))
    else:  # the signature: a second crystal pick stabbed in behind, and a purple trail (render-only) down the blade
        back = V(1.4, 3.6, 0.95)
        b.add("BackPick", place(dark_crystal(6.0, 0.55, 6), Matrix.Translation(back + V(0, 0, 5.6)) @ align_z((0.08, 0.12, -1))))
        b.add("BackPick", place(dark_crystal(2.0, 0.42, 6), Matrix.Translation(back + V(0, 0, 5.9)) @ align_z((-0.05, -0.1, 1))))
        hilt = bmesh.new()
        lathe(hilt, [(0, -0.4), (0.5, -0.4), (0.55, 0.0), (0.5, 0.4), (0, 0.4)], 8, Matrix.Translation(back + V(0, 0, 5.75)) @ align_z((1, 0, 0)))
        b.add("BackPick", [(faceted(hilt), IRON_DARK, 0.0, False)])
        trail = [work.to_translation() + down * (1.0 + 1.05 * k) + V(0, -0.6 + 0.05 * k, 0.4) for k in range(10)]
        fx.add("Trail", crack(trail, 0.18, PURPLE_HOT))


def UPGRADES(u, t, atts, b, fx):
    if t == 5:
        return shadow_upgrades(u, atts, b, fx)
    return _earlier_upgrades(u, t, atts, b, fx)


def AURA(atts, fx):
    """Dark clouds swirling round the spire's crystal, crackling lightning, and a faint purple beam into the sky."""
    storm = atts["Storm"].to_translation()
    for k in range(10):
        a = k * 2 * math.pi / 10
        cloud = bmesh.new()
        blob(cloud, storm + V(4.0 * math.cos(a), 4.0 * math.sin(a), 0.6 * math.sin(3 * a)), (1.5, 1.1, 0.8), 1, rotation=(0, 0, a))
        fx.add("AuraClouds", [(cloud, ARCANE if k % 2 else STONE_DEEP, 0.0, False)])
    for k in range(3):
        a = k * 2 * math.pi / 3 + 0.5
        pts = [storm + V(3.6 * math.cos(a + 0.1 * j * (-1) ** j), 3.6 * math.sin(a + 0.1 * j * (-1) ** j), 1.2 - 1.2 * j) for j in range(5)]
        fx.add("AuraLightning", crack(pts, 0.07, PURPLE_HOT))
    beam = bmesh.new()
    lathe(beam, [(0, 0), (0.8, 0), (0.35, 16), (0, 16)], 10, Matrix.Translation(atts["Top"].to_translation()))
    fx.add("AuraSkyBeam", [(beam, PURPLE, 0.0, True)])
