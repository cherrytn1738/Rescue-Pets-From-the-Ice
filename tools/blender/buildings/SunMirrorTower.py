# SunMirrorTower.py - the Sun Mirror Tower's five tiers and upgrade sets, for
# tools/blender/buildings/framework.py (style reference: IceDrill.py).
#
# The working part in every tier is a mirror at the front, aimed at the ice (-Y, tilted a little down),
# with a converging glow beam stand-in ("Beam", a Neon mesh) from the mirror to the pad edge, where `Hit`
# sits. The game can hide that stand-in and draw a real Beam from `Work` along its +Z.
#   1 Scrappy     a polished round shield on a wooden pole, tilted by a rope crank
#   2 Workshop    an iron lattice tower with a brass telescope on a turntable and a brass-framed mirror
#   3 Frost-tech  a white tech column topped by a crystal prism that splits light into three rays
#   4 Enchanted   a column of light with rune rings, floating gold mirrors orbiting it
#   5 Legendary   the Eclipse Tower (2026-12-01, a dark-energy tower: dark_towers.py): an 80-stud black stone
#                 fortress tower crowned by a black eclipsed sun ringed with fire; a dark crystal lens at the
#                 front fires a purple beam at the ice
import re

TIER_Q = {"Scrappy": {"round": 1.0}, "Workshop": {"round": 1.0}, "Frost-tech": {"round": 1.1},
          "Enchanted": {"round": 1.25, "minor": 1.25, "corner": 3}, "Legendary": {"round": 1.1, "minor": 1.0}}

BEAM_SLOPE = 0.35          # the beam leaves the mirror toward -Y, this much down per stud forward
PAD_EDGE = -7.6            # the beam stand-in ends here (the pad is 16: +-8)
MIRROR_R = {1: 1.35, 2: 1.45, 3: 1.6, 4: 1.45, 5: 2.1}
METAL = {1: ("Iron", "Steel"), 2: ("Brass", "Copper"), 3: ("SteelLight", "GlacierBlue"), 4: ("Gold", "Moonstone"), 5: ("Gold", "Brass")}
BEAM_SWATCH = {1: "LampYellow", 2: "LampYellow", 3: "Diamond", 4: "RuneGlow", 5: "FlameYellow"}


def aim(slope=BEAM_SLOPE):
    return Vector((0, -1, -slope)).normalized()


# ---------- pieces of this building ----------

def mirror_disc(radius, face="SteelLight", rim="Iron", back="Steel", sides=24, glints=1, rim_minor=None, depth=0.26):
    """A mirror facing +Z: a back shell, a rim, a slightly concave polished face and glow glints."""
    pieces = []
    shell = bmesh.new()
    lathe(shell, [(0, -depth), (radius * 0.72, -depth), (radius * 0.97, -depth * 0.45), (radius, 0.02), (0, 0.02)], sides)
    pieces.append((shell, back, 0.0, False))
    dish = bmesh.new()
    lathe(dish, [(0, 0.03), (radius * 0.5, 0.055), (radius * 0.93, 0.12), (radius * 0.93, 0.02), (0, 0.02)], sides)
    pieces.append((dish, face, 0.0, False))
    rim_bm = bmesh.new()
    torus(rim_bm, M((0, 0, 0.08)), radius * 0.97, rim_minor or max(0.06, radius * 0.07), sides, 6)
    pieces.append((rim_bm, rim, 0.0, False))
    for k in range(glints):  # diagonal highlight streaks: it reads as polished
        g = bmesh.new()
        length = radius * (0.95 - 0.3 * k)
        rounded_block(g, (radius * 0.07 * (1.2 - 0.3 * k), length, 0.02), M((radius * (-0.28 + 0.24 * k), radius * (0.16 + 0.12 * k), 0.13), (0, 0, 0.75)),
                      corner=0.02, edge=0.005, corner_seg=1, edge_seg=1)
        pieces.append((g, "EyeWhite", 0.0, True))
    return pieces


def light_beam(p0, p1, r0, r1, swatch="LampYellow", segments=12):
    """A tapering glow cone from p0 to p1 (beam and ray stand-ins)."""
    p0, p1 = Vector(p0), Vector(p1)
    bm = bmesh.new()
    cylinder(bm, p0, r0, (p1 - p0).length, segments, top=r1, direction=p1 - p0)
    return [(bm, swatch, 0.0, True)]


def beam_to_edge(b, centre, d, radius, swatch, role="Beam"):
    """The converging beam stand-in from the mirror to the pad edge; returns its end (the Hit point)."""
    t = (centre.y - PAD_EDGE) / -d.y
    end = centre + d * t
    b.add(role, light_beam(centre + d * 0.35, end, radius * 0.32, 0.08, swatch))
    return end


def four_star(size, swatch="LampYellow"):
    """A flat four-pointed twinkle star facing +Z (faceted)."""
    bm = bmesh.new()
    pts = []
    for k in range(8):
        a = k * math.pi / 4
        r = size if k % 2 == 0 else size * 0.3
        pts.append(Vector((r * math.cos(a), r * math.sin(a), 0)))
    loft(bm, [[p + Vector((0, 0, z)) for p in pts] for z in (-0.03, 0.03)])
    return [(faceted(bm), swatch, 0.0, True)]


def prism(height, radius, swatch="CrystalCyan", glow=True):
    """A triangular crystal prism standing on z = 0, cut facets, a pointed top."""
    bm = bmesh.new()
    lathe(bm, [(0, -0.05), (radius * 0.8, -0.05), (radius, height * 0.12), (radius, height * 0.75), (radius * 0.4, height * 0.94), (0, height)], 3)
    return [(faceted(bm), swatch, 0.0, glow)]


def rope(p0, p1, sag=0.3, radius=0.035, swatch="PineLight"):
    """A thin sagging rope (cheaper than the kit's cable: no sleeves)."""
    p0, p1 = Vector(p0), Vector(p1)
    pts = [p0.lerp(p1, t / 8) - Vector((0, 0, sag * 4 * (t / 8) * (1 - t / 8))) for t in range(9)]
    bm = bmesh.new()
    sweep(bm, pts, radius, 5)
    return [(bm, swatch, 0.0, False)]


def rope_wrap(p0, p1, radius, turns, swatch="PineLight"):
    """Rope wound round a beam between two points."""
    p0, p1 = Vector(p0), Vector(p1)
    d = (p1 - p0)
    m = Matrix.Translation(p0) @ align_z(d)
    pts = [m @ Vector((radius * math.cos(2 * math.pi * turns * s / 16), radius * math.sin(2 * math.pi * turns * s / 16), d.length * s / 16)) for s in range(17)]
    bm = bmesh.new()
    sweep(bm, pts, 0.045, 5)
    return [(bm, swatch, 0.0, False)]


def tracker(t):
    """The 3rd upgrade: a small mirror that turns to track the sun, in tier t's look. Built on z = 0,
    turning about +Z; the mirror leans back to face the sky."""
    pieces = []
    tilt = frame((0, 0, 0), out=(0, -0.55, 0.85))
    if t == 1:
        pieces += grained_beam((0, 0, 0), (0, 0, 1.4), 0.24, "Pine", "PineDark", faces=(0, 2))
        pieces += place(cyl(0.3, 0.12, "Iron", 12), M((0, 0, 1.35)))
        pieces += place(mirror_disc(0.55, "SteelLight", "Iron", "Steel", 12, 1), Matrix.Translation((0, 0, 1.85)) @ tilt)
        pieces += rope_wrap((0, 0, 0.9), (0, 0, 1.2), 0.15, 2)
    elif t == 2:
        pieces += place(cyl(0.38, 0.25, "Brass", 14), M())
        pieces += place(cyl(0.11, 1.5, "Iron", 10), M((0, 0, 0.25)))
        pieces += place(gear(0.42, 8, 0.12, 0.09, "Brass", "Copper"), M((0, 0, 0.45)))
        for sx in (-1, 1):
            pieces += beam_between((sx * 0.62, 0, 1.6), (sx * 0.62, 0, 2.15), 0.1, swatch="Brass")
        pieces += beam_between((-0.62, 0, 1.6), (0.62, 0, 1.6), 0.12, swatch="Brass")
        pieces += place(mirror_disc(0.55, "SteelLight", "Brass", "Copper", 12, 1), Matrix.Translation((0, 0, 2.15)) @ tilt)
    elif t == 3:
        pieces += place(block((0.8, 0.8, 0.3), "SnowWhite", corner=0.2, edge=0.08), M())
        pieces += place(cyl(0.16, 1.5, "SteelLight", 12), M((0, 0, 0.3)))
        pieces += trim_ring(0.2, 1.0, "AuroraCyan", True, minor=0.05, segments=12)
        pieces += place(mirror_disc(0.62, "Diamond", "SteelLight", "GlacierBlue", 6, 1), Matrix.Translation((0, 0, 2.0)) @ tilt)
        pieces += place(trim_ring(0.62, 0, "AuroraCyan", True, minor=0.04, segments=6), Matrix.Translation((0, 0, 2.0)) @ tilt @ M((0, 0, 0.15)))
    elif t == 4:
        pieces += place(engraved_rune_ring(0.55, "RuneGlow", "ArcaneDeep", "RuneViolet", 6), M((0, 0, 0.05)))
        pieces += place(mirror_disc(0.6, "Diamond", "Gold", "Moonstone", 12, 1), Matrix.Translation((0, 0, 1.6)) @ tilt)
        pieces += place(cut_gem(0.14, "MagicPink"), Matrix.Translation((0, 0, 1.6)) @ tilt @ M((0, 0.72, 0.1)))
        hang = cut_crystal(0.5, 0.1, "RuneViolet", sides=6)
        pieces += place(hang, M((0, 0, 0.95), (math.pi, 0, 0)))
    else:
        pieces += place(cyl(0.45, 0.2, "Gold", 16), M())
        pieces += place(cyl(0.12, 1.6, "Brass", 12), M((0, 0, 0.2)))
        ring = bmesh.new()
        torus(ring, M((0, 0, 1.0), (math.pi / 2, 0, 0)), 0.5, 0.04, 12, 4)
        pieces.append((ring, "Brass", 0.0, False))
        pieces += place(mirror_disc(0.7, "Diamond", "Gold", "Gold", 12, 1), Matrix.Translation((0, 0, 2.2)) @ tilt)
        for k in range(6):  # a little ray crown on the mirror
            a = k * math.pi / 3
            ray = bmesh.new()
            lathe(ray, [(0, 0), (0.08, 0), (0, 0.3)], 4)
            ray.transform(Matrix.Translation((0, 0, 2.2)) @ tilt @ frame((0.78 * math.cos(a), 0.78 * math.sin(a), 0.0), out=(math.cos(a), math.sin(a), 0)))
            pieces.append((ray, "Gold", 0.0, False))
    return pieces


# ---------- tier 1: Scrappy - a polished shield on a pole ----------

def tier_scrappy(b):
    for L, W, swatch, grain, loc, turn, seed in ((4.4, 1.05, "PineDark", "RustDark", (-0.2, -1.15, 0), 0.08, 0.0),
                                                 (3.8, 1.0, "Pine", "PineDark", (0.3, 0.05, 0), -0.1, 1.3),
                                                 (3.3, 0.95, "PineLight", "Pine", (-0.15, 1.2, 0), 0.16, 2.1)):
        b.add("Planks", place(plank(L, W, 0.25, swatch, grain, True, seed), M(loc, (0, 0, turn))))
    pole = V(0, 0.5, 0.25)
    top = V(0, 0.5, 7.7)
    b.add("Pole", grained_beam(pole, top, 0.5, "PineDark", "RustDark"))
    b.add("Pole", place(cyl(0.34, 0.14, "Iron", 12), M(top)))
    feet = (V(-1.8, -0.7, 0.25), V(1.8, -0.5, 0.25), V(0.25, 2.2, 0.25))
    for k, foot in enumerate(feet):
        b.add("Pole", grained_beam(foot, V(0, 0.5, 2.7), 0.32, ("Pine", "PineLight", "Pine")[k], "PineDark", faces=(0, 2)))
        stone = bmesh.new()
        blob(stone, (foot.x, foot.y, 0.18), (0.4, 0.34, 0.2), 1, floor=0.0)
        b.add("Planks", [(stone, "StoneDark", 0.0, False)])
        b.add("Pole", place(rivet(0.06, "Iron"), frame(foot.lerp(V(0, 0.5, 2.7), 0.85) + V(0, -0.17, 0), out=(0, -1, 0))))
    b.add("Pole", rope_wrap((0, 0.5, 2.35), (0, 0.5, 2.95), 0.3, 4))
    # guy ropes to two stakes at the back
    for sx in (-1, 1):
        stake = V(sx * 2.6, 2.4, 0.0)
        b.add("Pole", beam_between(stake, stake + V(0, 0.1, 0.7), 0.16, swatch="PineDark"))
        b.add("Ropes", rope((0, 0.6, 7.2), stake + V(0, 0.1, 0.6), 0.35))
    # the yoke: a crossbar on the pole, iron straps up to the pivots
    P = V(0, -0.2, 6.3)
    D = aim()
    b.add("Yoke", beam_between((-1.75, 0.12, 5.35), (1.75, 0.12, 5.35), 0.28, swatch="Pine"))
    for sx in (-1, 1):
        b.add("Yoke", beam_between((sx * 1.62, 0.12, 5.2), (sx * 1.62, P.y, P.z + 0.15), 0.16, swatch="Iron"))
        b.add("Yoke", place(cyl(0.12, 0.12, "Iron", 6), frame((sx * 1.7, P.y, P.z), out=(sx, 0, 0))))
        b.add("Yoke", place(rivet(0.05, "SteelDark"), frame((sx * 1.62, 0.12 - 0.15, 5.35), out=(0, -1, 0))))
    b.add("Yoke", place(block((0.7, 0.6, 0.06), "PatchGreen", corner=0.08, edge=0.02), frame((0, -0.02, 5.05), out=(0, -1, 0))))
    for sx in (-1, 1):
        b.add("Yoke", place(rivet(0.05, "RustDark"), frame((sx * 0.24, -0.09, 5.35), out=(0, -1, 0))))
    # the shield: a dished steel face, an iron rim with rivets, boards and a strap on the back
    W = frame(P, out=D)
    R = MIRROR_R[1]
    b.add("Shield", place(mirror_disc(R, "SteelLight", "Iron", "Steel", 24, 1), W))
    b.add("Shield", place(rivet_ring(R * 0.84, 6, 0.05, "Iron"), W @ M((0, 0, 0.1))))
    for k, x in enumerate((-0.35, 0.35)):
        b.add("Shield", place(plank(2.0, 0.6, 0.12, "Pine", "PineDark", False, k), W @ M((x, 0, -0.42), (0, 0, math.pi / 2))))
    b.add("Shield", place(handle(0.7, 0.22, 0.05, "RustDark", "Iron"), W @ M((0, 0, -0.42), (math.pi, 0, 0))))
    b.add("Shield", place(block((0.45, 0.4, 0.04), "Copper", corner=0.06, edge=0.015), W @ M((-0.65, -0.55, 0.11), (0, 0, 0.3))))
    # the crank: a little wheel on the right pivot, a rope down to a cleat on the pole
    wheel_at = frame((1.95, P.y, P.z), out=(1, 0, 0))
    wheel = bmesh.new()
    torus(wheel, wheel_at, 0.42, 0.06, 12, 4)
    b.add("Crank", [(wheel, "Pine", 0.0, False)])
    for k in range(3):
        a = k * math.pi / 3
        b.add("Crank", place(beam_between((-0.4 * math.cos(a), -0.4 * math.sin(a), 0), (0.4 * math.cos(a), 0.4 * math.sin(a), 0), 0.07, swatch="PineDark"), wheel_at))
    b.add("Crank", place(cyl(0.1, 0.16, "Iron", 8), wheel_at @ M((0, 0, -0.08))))
    b.add("Crank", place(cyl(0.06, 0.35, "PineLight", 8), frame((2.05, P.y + 0.3, P.z + 0.15), out=(1, 0, 0))))
    b.add("Ropes", rope((1.95, P.y + 0.05, P.z - 0.4), (0.3, 0.45, 3.6), 0.15))
    b.add("Crank", place(block((0.15, 0.2, 0.5), "Iron", corner=0.04, edge=0.03), M((0.3, 0.45, 3.35))))
    # junk: a crate of polish tins, a bucket of rags, two stumps for the trackers
    b.add("Junk", place(block((1.0, 0.9, 0.8), "PineLight", corner=0.08, edge=0.05), M((2.0, 1.2, 0.0), (0, 0, 0.2))))
    for z in (0.4,):
        b.add("Junk", place(block((1.04, 0.94, 0.08), "PineDark", corner=0.08, edge=0.02), M((2.0, 1.2, z), (0, 0, 0.2))))
    for k in range(2):
        b.add("Junk", place(cyl(0.14, 0.2, "Copper" if k % 2 else "PatchGreen", 10), M((1.8 + 0.28 * k, 1.1 + 0.05 * k, 0.8))))
    bucket = bmesh.new()
    lathe(bucket, [(0, 0), (0.3, 0), (0.42, 0.6), (0.38, 0.6), (0.27, 0.06), (0, 0.06)], 14, M((-2.2, 0.8, 0)))
    rag = bmesh.new()
    blob(rag, (-2.2, 0.8, 0.62), (0.32, 0.3, 0.14), 1)
    b.add("Junk", [(bucket, "Steel", 0.0, False), (rag, "Cream", 0.0, False)])
    for sx in (-1, 1):
        stump = bmesh.new()
        lathe(stump, [(0, 0), (0.46, 0), (0.42, 0.2), (0.4, 0.75), (0, 0.75)], 12, M((sx * 2.5, -1.3, 0)))
        ring = bmesh.new()
        lathe(ring, [(0, 0.75), (0.38, 0.75), (0, 0.77)], 12, M((sx * 2.5, -1.3, 0)))
        b.add("Junk", [(stump, "PineDark", 0.0, False), (ring, "PineLight", 0.0, False)])
    hit = beam_to_edge(b, P, D, R, BEAM_SWATCH[1])
    return {"Work": frame(P + D * 0.15, out=D), "Lamp1": up_(top + V(0, 0, 0.14)), "Lamp2": up_((2.0, 1.2, 0.9)),
            "Gear1": up_((-2.5, -1.3, 0.77)), "Gear2": up_((2.5, -1.3, 0.77)), "Steam1": up_((-2.2, 0.8, 0.8)),
            "Hit": frame(hit, out=(0, -1, 0.6)), "Trail": frame(P + D * 0.15, out=D), "NamePlate": front((0, -1.7, 0.4)),
            "Aura": up_((0, 0, 0.3)), "Top": up_(top + V(0, 0, 0.14))}


# ---------- tier 2: Workshop - a brass telescope tower ----------

def tier_workshop(b):
    for k in range(5):
        y = -3.2 + 1.6 * k
        b.add("Deck", place(plank(8.0, 1.56, 0.5, "Pine" if k % 2 else "PineLight", "PineDark", k in (0, 4), k * 1.1), M((0, y, 0))))
    legs = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            foot, head = V(sx * 3.0, sy * 3.0, 0.5), V(sx * 1.6, sy * 1.6, 7.4)
            legs.append((foot, head))
            b.add("Tower", beam_between(foot, head, 0.36, swatch="Iron"))
            b.add("Tower", place(cyl(0.42, 0.22, "Brass", 8), M(foot)))
            for t in (0.5,):
                p = foot.lerp(head, t)
                b.add("Tower", place(trim_ring(0.27, 0, "Brass", minor=0.06, segments=12), Matrix.Translation(p) @ align_z(head - foot)))
    # X braces on all four faces, two storeys
    faces = ((legs[0], legs[1]), (legs[2], legs[3]), (legs[0], legs[2]), (legs[1], legs[3]))
    for (fa, ha), (fb, hb) in faces:
        for t0, t1 in ((0.06, 0.94),):
            a0, a1, b0, b1 = fa.lerp(ha, t0), fa.lerp(ha, t1), fb.lerp(hb, t0), fb.lerp(hb, t1)
            b.add("Braces", beam_between(a0, b1, 0.14, swatch="SteelDark"))
            b.add("Braces", beam_between(b0, a1, 0.14, swatch="SteelDark"))
            mid = (a0 + b1) / 2
            n = (mid - V(0, 0, mid.z)).normalized()
            b.add("Braces", place(rivet(0.12, "Brass"), frame(mid + n * 0.08, out=n)))
    b.add("Tower", place(ladder(6.9, 0.8, "PineDark", "Pine"), M((0, 2.55, 0.5), (-0.2, 0, 0))))
    # the platform: a round wooden deck with a brass rim and a railing
    b.add("Platform", place(cyl(2.7, 0.32, "PineDark", 24), M((0, 0, 7.4))))
    b.add("Platform", place(trim_ring(2.72, 7.56, "Brass", minor=0.12, segments=24), M()))
    rail_posts = []
    for k in range(12):
        a = k * math.pi / 6 + math.pi / 12
        if abs(math.sin(a) + 1) < 0.2:  # leave the front open for the mirror
            continue
        p = V(2.5 * math.cos(a), 2.5 * math.sin(a), 7.72)
        rail_posts.append(p)
        b.add("Platform", place(cyl(0.06, 0.8, "Brass", 8), M(p)))
    rail = []
    for k in range(13):
        a = -math.pi / 2 + 0.55 + (2 * math.pi - 1.1) * k / 12
        rail.append(V(2.5 * math.cos(a), 2.5 * math.sin(a), 8.52))
    r = bmesh.new()
    sweep(r, rail, 0.07, 8)
    b.add("Platform", [(r, "Brass", 0.0, False)])
    # the telescope: a turntable, a fork, a banded brass tube aimed at the sky, a lens cap
    b.add("Telescope", place(cyl(1.2, 0.35, "Brass", 20), M((0, 0.3, 7.72))))
    b.add("Telescope", place(rivet_ring(1.0, 8, 0.06, "Copper"), M((0, 0.3, 8.07))))
    c = V(0, 0.3, 9.5)
    for sx in (-1, 1):
        b.add("Telescope", beam_between((sx * 0.95, 0.3, 8.0), (sx * 0.95, 0.3, 9.7), 0.24, swatch="Brass"))
        b.add("Telescope", place(cyl(0.16, 0.1, "Iron", 8), frame((sx * 1.07, 0.3, 9.5), out=(sx, 0, 0))))
    tdir = Vector((0, 0.75, 1)).normalized()
    tube = bmesh.new()
    lathe(tube, [(0, -1.1), (0.32, -1.1), (0.42, -0.9), (0.55, -0.6), (0.55, 2.6), (0.68, 2.7), (0.68, 3.3), (0.6, 3.3), (0, 3.2)], 20, Matrix.Translation(c) @ align_z(tdir))
    b.add("Telescope", [(tube, "Brass", 0.0, False)])
    for s in (0.2, 2.2):
        b.add("Telescope", place(trim_ring(0.57, 0, "Copper", minor=0.07, segments=20), Matrix.Translation(c + tdir * s) @ align_z(tdir)))
    lens = bmesh.new()
    lathe(lens, [(0, 3.22), (0.58, 3.22), (0.5, 3.3), (0, 3.34)], 20, Matrix.Translation(c) @ align_z(tdir))
    b.add("Telescope", [(lens, "Diamond", 0.0, True)])
    b.add("Telescope", place(cyl(0.16, 0.5, "Iron", 10), Matrix.Translation(c + tdir * -1.1) @ align_z(-tdir)))
    b.add("Telescope", place(cyl(0.22, 0.12, "Brass", 10), Matrix.Translation(c + tdir * -1.55) @ align_z(-tdir)))
    finder = c + Vector((0.62, 0, 0)) + tdir * 0.8
    b.add("Telescope", place(cyl(0.14, 1.1, "Copper", 10), Matrix.Translation(finder) @ align_z(tdir)))
    b.add("TelescopeGear", place(gear(0.75, 10, 0.18, 0.12, "Brass", "Copper"), frame((1.2, 0.3, 9.5), out=(1, 0, 0))))
    # the mirror on a brass fork at the front of the platform
    P = V(0, -2.75, 9.15)
    D = aim()
    R = MIRROR_R[2]
    W = frame(P, out=D)
    b.add("Mirror", place(mirror_disc(R, "SteelLight", "Brass", "Copper", 24, 1), W))
    b.add("Mirror", place(rivet_ring(R * 0.97, 8, 0.06, "Copper"), W @ M((0, 0, -0.1))))
    for sx in (-1, 1):
        b.add("MirrorFork", beam_between((sx * 1.62, -2.3, 7.72), (sx * 1.62, P.y, P.z + 0.2), 0.2, swatch="Brass"))
        b.add("MirrorFork", place(cyl(0.16, 0.25, "Copper", 12), frame((sx * 1.45, P.y, P.z), out=(sx, 0, 0))))
        b.add("MirrorFork", place(bolt(0.08, "Iron", "Brass"), frame((sx * 1.72, P.y, P.z), out=(sx, 0, 0))))
    b.add("MirrorFork", beam_between((-1.7, -2.3, 7.85), (1.7, -2.3, 7.85), 0.22, swatch="Brass"))
    # the steam winch at the foot of the tower that turns the telescope, with its drive belt
    b.add("Engine", place(block((1.6, 1.2, 0.95), "Copper", corner=0.18, edge=0.1), M((1.9, -1.7, 0.5))))
    b.add("Engine", place(block((1.68, 1.28, 0.25), "Brass", corner=0.2, edge=0.08), M((1.9, -1.7, 1.45))))
    b.add("Engine", place(dial(0.25, "Cream", "Brass", "WarnRed", 0.8), front((1.6, -2.32, 1.0))))
    b.add("Engine", place(cyl(0.16, 1.75, "Brass", 12), M((2.4, -1.5, 1.68))))
    b.add("Engine", place(trim_ring(0.18, 2.6, "Copper", minor=0.05, segments=12), M((2.4, -1.5, 0))))
    cap = bmesh.new()
    lathe(cap, [(0, 3.4), (0.26, 3.4), (0.3, 3.5), (0.2, 3.65), (0, 3.68)], 12, M((2.4, -1.5, 0)))
    b.add("Engine", [(cap, "Copper", 0.0, False)])
    b.add("Engine", trim_strip((1.5, -1.25, 1.75), (0.45, 0.2, 7.75), 0.1, "Rubber"))
    # a beacon mast at the back of the platform, a toolbox and a crate on the deck
    b.add("Platform", place(cyl(0.1, 2.6, "Iron", 10), M((-1.9, 1.3, 7.72))))
    b.add("Platform", place(cyl(0.22, 0.12, "Brass", 12), M((-1.9, 1.3, 10.3))))
    b.add("Deck", place(block((1.0, 0.6, 0.45), "WarnRed", corner=0.08, edge=0.05), M((-2.3, -3.2, 0.5), (0, 0, 0.15))))
    b.add("Deck", place(block((0.9, 0.9, 0.8), "PineLight", corner=0.08, edge=0.05), M((-3.2, 0.6, 0.5))))
    hit = beam_to_edge(b, P, D, R, BEAM_SWATCH[2])
    post = max(rail_posts, key=lambda p: p.x + p.y)
    return {"Work": frame(P + D * 0.15, out=D), "Lamp1": up_((-1.9, 1.3, 10.42)), "Lamp2": up_(post + V(0, 0, 0.82)),
            "Gear1": up_((-3.5, -1.6, 0.5)), "Gear2": up_((3.5, 1.0, 0.5)), "Steam1": up_((2.4, -1.5, 3.7)),
            "Hit": frame(hit, out=(0, -1, 0.6)), "Trail": frame(P + D * 0.15, out=D), "NamePlate": front((0, -4.0, 0.25)),
            "Aura": up_((0, 0, 0.5)), "Top": up_(c + tdir * 3.34)}


# ---------- tier 3: Frost-tech - a crystal prism tower splitting light ----------

def tier_frosttech(b):
    b.add("Deck", block((11.0, 11.0, 0.8), "SnowWhite", corner=1.6, edge=0.3))
    b.add("Deck", place(block((10.0, 10.0, 0.3), "IceBlue", corner=1.2, edge=0.12), M((0, 0, 0.8))))
    for x, y in ((-2.6, -3.3), (2.6, -3.3), (-3.3, 2.8), (3.3, 2.8)):
        b.add("Deck", place(inset_panel(1.8, 1.2, 0.05, "FrostLight", "GlacierBlue", True), M((x, y, 1.1))))
    for sx in (-1, 1):
        b.add("Deck", place(vent(1.6, 0.4, 5, "GlacierBlue", "SteelLight"), front((sx * 3.0, -5.49, 0.42))))
        for sy in (-1, 1):
            b.add("Deck", place(bolt(0.1, "SteelLight", "GlacierBlue"), M((sx * 4.6, sy * 4.6, 1.1))))
    for p0, p1 in (((-3.6, -5.53, 0.42), (3.6, -5.53, 0.42)), ((-3.6, 5.53, 0.42), (3.6, 5.53, 0.42)),
                   ((-5.53, -3.6, 0.42), (-5.53, 3.6, 0.42)), ((5.53, -3.6, 0.42), (5.53, 3.6, 0.42))):
        b.add("Deck", trim_strip(p0, p1, 0.16, "AuroraCyan", True))
    b.add("Deck", place(cyl(0.55, 0.12, "GlacierBlue", 6), front((0, -5.5, 0.42))))
    # the column: tapering white tower with panel bands, glowing coil rings, screens and vents
    col = bmesh.new()
    profile = [(0, 1.1), (2.1, 1.1), (2.1, 1.7), (1.75, 2.0), (1.5, 6.0), (1.22, 9.8), (1.55, 10.0), (1.55, 10.5), (0, 10.5)]
    lathe(col, profile, 24)
    b.add("Column", [(col, "SnowWhite", 0.0, False)])
    radius_at = lambda z: 1.75 + (1.5 - 1.75) * (z - 2.0) / 4.0 if z < 6 else 1.5 + (1.22 - 1.5) * (z - 6.0) / 3.8
    for z in (3.0, 5.2, 7.4, 9.2):
        b.add("Column", place(trim_ring(radius_at(z) + 0.02, 0, "GlacierBlue", minor=0.06, segments=24), M((0, 0, z))))
    for z in (4.1, 6.3, 8.3):
        b.add("ColumnGlow", place(trim_ring(radius_at(z) + 0.03, 0, "AuroraCyan", True, minor=0.08, segments=24), M((0, 0, z))))
    b.add("Column", place(screen(0.9, 0.55, "AuroraCyan", "NavyIce", 3), front((0, -radius_at(3.6) - 0.02, 3.6), 0.07)))
    for a in (math.radians(30), math.radians(150)):
        n = V(math.cos(a), math.sin(a), 0)
        b.add("Column", place(vent(0.8, 0.5, 4, "GlacierBlue", "SteelLight"), frame(n * (radius_at(4.6) + 0.01) + V(0, 0, 4.6), out=n)))
    for k in range(3):
        a = k * 2 * math.pi / 3 + math.pi / 2
        fin = bmesh.new()
        rounded_block(fin, (0.18, 1.4, 2.4), M((2.0 * math.cos(a), 2.0 * math.sin(a), 2.3), (0, 0, a + math.pi / 2)), corner=0.06, edge=0.05, taper=0.55)
        line = bmesh.new()
        rounded_block(line, (0.2, 0.08, 1.8), M((2.0 * math.cos(a), 2.0 * math.sin(a), 2.2), (0, 0, a + math.pi / 2)), corner=0.02, edge=0.02, corner_seg=1, edge_seg=1)
        b.add("Column", [(fin, "GlacierBlue", 0.0, False), (line, "AuroraCyan", 0.0, True)])
    # the prism holder: a collar, three claw prongs, a halo ring; the prism and its three split rays
    b.add("Prism", place(cyl(1.25, 0.3, "SteelLight", 18), M((0, 0, 10.5))))
    b.add("Prism", place(trim_ring(1.27, 10.65, "AuroraCyan", True, minor=0.06, segments=18), M()))
    for k in range(3):
        a = k * 2 * math.pi / 3 + math.pi / 2
        prong = bmesh.new()
        sweep(prong, [V(1.0 * math.cos(a), 1.0 * math.sin(a), 10.7), V(1.25 * math.cos(a), 1.25 * math.sin(a), 11.4), V(0.95 * math.cos(a), 0.95 * math.sin(a), 12.2)], 0.11, 8, radius_end=0.05)
        b.add("Prism", [(prong, "SteelLight", 0.0, False)])
    b.add("Prism", prism(3.4, 1.0, "CrystalCyan"), M((0, 0, 10.8), (0, 0, math.pi / 2)))
    halo = bmesh.new()
    torus(halo, M((0, 0, 12.4), (0.25, 0, 0)), 1.55, 0.05, 24, 4)
    b.add("Prism", [(halo, "AuroraCyan", 0.0, True)])
    # the main mirror on an arm from the column
    P = V(0, -3.6, 7.4)
    D = aim()
    R = MIRROR_R[3]
    W = frame(P, out=D)
    b.add("Mirror", place(mirror_disc(R, "Diamond", "SteelLight", "GlacierBlue", 6, 1, rim_minor=0.12), W))
    b.add("Mirror", place(trim_ring(R * 0.82, 0, "AuroraCyan", True, minor=0.05, segments=6), W @ M((0, 0, 0.12))))
    b.add("Mirror", place(cyl(0.45, 0.3, "SteelLight", 16), W @ M((0, 0, -0.55))))
    shoulder = V(0, -radius_at(7.0) + 0.1, 7.0)
    b.add("Arm", place(block((0.9, 0.7, 0.9), "SteelLight", corner=0.25, edge=0.12), M(shoulder + V(0, -0.2, -0.45))))
    b.add("Arm", piston(shoulder + V(0, -0.5, 0.0), P - D * 0.5, 0.18, "GlacierBlue", "SteelLight"))
    for sx in (-1, 1):
        b.add("Arm", cable(shoulder + V(sx * 0.4, -0.3, -0.3), P - D * 0.3 + V(sx * 0.4, 0, -0.3), 0.3, 0.06, "NavyIce", "GlacierBlue"))
    # the split rays: white to the mirror, pink and green out to crystal receivers on two coil pods
    top = V(0, 0, 11.6)
    b.add("Rays", light_beam(top + V(0, -0.5, -0.2), P + V(0, 0.35, 0.6), 0.22, 0.08, "Diamond", 8))
    for sx, swatch in ((-1, "MagicPink"), (1, "AuroraGreen")):
        pod = V(sx * 3.6, 1.8, 1.1)
        b.add("Pods", place(cyl(0.95, 0.4, "SteelLight", 16), M(pod)))
        b.add("Pods", place(coil(0.7, 2.6, 5, "GlacierBlue", "IceBlue", "AuroraCyan"), M(pod + V(0, 0, 0.4))))
        b.add("Pods", place(cut_crystal_cluster(0.7, swatch if swatch == "MagicPink" else "AuroraGreen", "SteelLight", 5), M(pod + V(0, 0, 3.75))))
        b.add("Pods", place(trim_ring(0.98, 0, "AuroraCyan", True, minor=0.05, segments=16), M(pod + V(0, 0, 0.42))))
        b.add("Rays", light_beam(top + V(sx * 0.6, 0.1, -0.3), pod + V(0, 0, 4.4), 0.18, 0.06, swatch, 8))
        b.add("Cables", cable(pod + V(-sx * 0.8, -0.2, 0.3), V(sx * 1.6, 0.6, 1.4), 0.35, 0.1, "NavyIce", "GlacierBlue", ribs=2))
    for x, y, a in ((-4.4, 0.4, 0.3), (4.4, -1.2, 1.9), (-1.6, 4.5, 2.6), (1.9, 4.4, 4.0)):
        b.add("DeckCrystals", place(cut_crystal_cluster(0.55, "IceBlue", "SnowWhite", 5), M((x, y, 1.1), (0, 0, a))))
    # tracker plinths at the front corners, a gem lamp at the back
    for sx in (-1, 1):
        b.add("Deck", place(cyl(0.6, 0.15, "GlacierBlue", 6), M((sx * 4.0, -3.9, 1.1))))
    hit = beam_to_edge(b, P, D, R, BEAM_SWATCH[3])
    return {"Work": frame(P + D * 0.15, out=D), "Lamp1": up_((0, 0, 14.2)), "Lamp2": up_((-4.3, 4.2, 1.1)),
            "Gear1": up_((-4.0, -3.9, 1.25)), "Gear2": up_((4.0, -3.9, 1.25)), "Steam1": up_((3.3, 4.3, 1.1)),
            "Hit": frame(hit, out=(0, -1, 0.6)), "Trail": frame(P + D * 0.15, out=D), "NamePlate": front((0, -5.55, 0.4)),
            "Aura": up_((0, 0, 1.1)), "Top": up_((0, 0, 14.2))}


# ---------- tier 4: Enchanted - mirrors orbiting a column of light ----------

def gold_mirror(b, role, at, radius, gem="MagicPink", sides=24, gems=6):
    """A floating mirror in a gold frame with a gem on top and a crystal hanging below."""
    b.add(role, place(mirror_disc(radius, "Diamond", "Gold", "Moonstone", sides, 1), at))
    b.add(role, place(gem_setting(radius * 0.14, gem, "Gold", 4), at @ frame((0, radius * 1.05, -0.05), out=(0, 1, 0))))
    b.add(role, place(cut_crystal(radius * 0.55, radius * 0.1, "RuneViolet", sides=6), at @ M((0, -radius * 1.0, -0.05), (math.pi / 2, 0, 0))))
    for k in range(gems):
        a = k * 2 * math.pi / gems + math.pi / 6
        b.add(role, place(cut_gem(radius * 0.06, "AuroraCyan"), at @ M((radius * 0.97 * math.cos(a), radius * 0.97 * math.sin(a), 0.16))))


def tier_enchanted(b):
    dais = bmesh.new()
    lathe(dais, [(0, 0), (5.2, 0), (5.2, 0.3), (5.0, 0.35), (5.0, 0.55), (4.75, 0.8), (0, 0.8)], 6)
    b.add("Dais", [(dais, "Moonstone", 0.04, False)])
    plinth = bmesh.new()
    lathe(plinth, [(0, -0.01), (5.35, -0.01), (5.35, 0.18), (0, 0.18)], 6)
    b.add("Dais", [(plinth, "StoneDark", 0.03, False)])
    b.add("Dais", place(trim_ring(4.87, 0, "RuneViolet", minor=0.08, segments=6), M((0, 0, 0.56))))
    b.add("Dais", place(engraved_rune_ring(3.6, "RuneGlow", "ArcaneDeep", "RuneViolet", 16), M((0, 0, 0.8))))
    for k in range(6):
        a = k * math.pi / 3 + math.pi / 6
        if k in (4,):  # the front corner stays clear for the beam
            continue
        b.add("DaisCrystals", place(cut_crystal_cluster(0.6, "CrystalCyan" if k % 2 else "RuneViolet", "Moonstone", 4), M((4.5 * math.cos(a), 4.5 * math.sin(a), 0.78), (0, 0, a))))
    for k in range(6):
        fa = k * math.pi / 3
        apothem = 5.2 * math.cos(math.pi / 6)
        b.add("Dais", place(gem_setting(0.15, "AuroraCyan", "Gold", 4), frame((apothem * math.cos(fa) * 0.99, apothem * math.sin(fa) * 0.99, 0.18), out=(math.cos(fa), math.sin(fa), 0))))
    # the pedestal and the column of light
    ped = bmesh.new()
    lathe(ped, [(0, 0.8), (1.6, 0.8), (1.5, 1.2), (1.1, 1.45), (0.9, 1.6), (0.9, 2.3), (1.25, 2.45), (1.25, 2.7), (0, 2.7)], 6)
    b.add("Pedestal", [(ped, "Moonstone", 0.03, False)])
    b.add("Pedestal", place(trim_ring(1.27, 2.58, "Gold", minor=0.07, segments=6), M()))
    b.add("Pedestal", place(trim_ring(1.55, 0.98, "Gold", minor=0.07, segments=6), M()))
    for k in range(6):
        a = k * math.pi / 3 + math.pi / 6
        b.add("Pedestal", place(rune_glyph(0.4, k, "RuneGlow", 0.04), frame((0.9 * math.cos(a) * 1.02, 0.9 * math.sin(a) * 1.02, 1.95), out=(math.cos(a), math.sin(a), 0))))
    light = bmesh.new()
    lathe(light, [(0, 2.6), (0.62, 2.6), (0.5, 3.6), (0.45, 9.0), (0.5, 14.6), (0.3, 15.2), (0, 15.3)], 16)
    b.add("Column", [(light, "RuneGlow", 0.0, True)])
    for k in range(18):  # motes spiralling up the column
        a = k * 1.1
        b.add("Column", place(cut_gem(0.09, "Moonstone" if k % 2 else "CrystalCyan"), M((0.75 * math.cos(a), 0.75 * math.sin(a), 3.2 + k * 0.65))))
    for z, r, role in ((5.0, 1.45, "RuneRingA"), (9.6, 1.2, "RuneRingB"), (13.6, 0.95, "RuneRingC")):
        b.add(role, place(engraved_rune_ring(r, "RuneGlow", "ArcaneDeep", "Gold", 6), M((0, 0, z))))
    # the crown on top: a crystal cluster on a floating gold cup, a gem, a halo
    cup = bmesh.new()
    lathe(cup, [(0, 15.5), (0.5, 15.5), (0.95, 15.8), (1.0, 15.95), (0, 15.9)], 16)
    b.add("Crown", [(cup, "Gold", 0.0, False)])
    b.add("Crown", place(cut_crystal_cluster(1.0, "CrystalCyan", "Moonstone", 6), M((0, 0, 15.8))))
    b.add("Crown", place(gem_setting(0.3, "MagicPink", "Gold", 6), M((0, 0, 17.4))))
    halo = bmesh.new()
    torus(halo, M((0, 0, 17.8), (math.pi / 2, 0, 0.5)), 0.62, 0.04, 24, 4)
    b.add("Crown", [(halo, "Gold", 0.0, False)])
    # the orbiting mirrors: three small ones facing the column on glowing orbit paths, the main one at the front
    for k, (ang, z, role, gem) in enumerate(((math.radians(25), 6.2, "MirrorB", "AuroraCyan"), (math.radians(150), 9.8, "MirrorC", "MagicPink"), (math.radians(270 + 180), 12.6, "MirrorD", "AuroraGreen"))):
        pos = V(3.0 * math.cos(ang), 3.0 * math.sin(ang), z)
        inward = (V(0, 0, z + 0.8) - pos).normalized()
        gold_mirror(b, role, frame(pos, out=inward), 0.8, gem, 16, 3)
        orbit = bmesh.new()
        torus(orbit, M((0, 0, z), (0.12 * (k - 1), 0.1, 0)), 3.0, 0.03, 24, 4)
        b.add("Orbits", [(orbit, "RuneViolet", 0.0, True)])
    P = V(0, -3.3, 7.6)
    D = aim()
    R = MIRROR_R[4]
    W = frame(P, out=D)
    gold_mirror(b, "Mirror", W, R, "MagicPink")
    b.add("MirrorRing", place(engraved_rune_ring(R * 1.22, "RuneGlow", "ArcaneDeep", "Gold", 8), W @ M((0, 0, -0.45))))
    # floating rune stones round the base
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        stone = cage_box((0.55, 0.4, 0.65), 1)
        stone = subsurf(stone, 1)
        stone.transform(M((3.4 * math.cos(a), 3.4 * math.sin(a), 2.4 + 0.4 * (k % 2)), (0.2, 0.1, a)))
        b.add("RuneStones", [(stone, "StoneDark", 0.0, False)])
        b.add("RuneStones", place(rune_glyph(0.36, k + 1, "RuneGlow", 0.03), frame((3.4 * math.cos(a), 3.4 * math.sin(a), 2.4 + 0.4 * (k % 2)), out=(math.cos(a), math.sin(a), 0)) @ M((0, 0, 0.2))))
    hit = beam_to_edge(b, P, D, R, BEAM_SWATCH[4])
    return {"Work": frame(P + D * 0.15, out=D), "Lamp1": up_((0, 0, 18.0)), "Lamp2": up_((3.0, 1.6, 0.8)),
            "Gear1": up_((-3.4, -2.7, 0.8)), "Gear2": up_((3.4, -2.7, 0.8)), "Steam1": up_((0, 0, 15.4)),
            "Hit": frame(hit, out=(0, -1, 0.6)), "Trail": frame(P + D * 0.15, out=D), "NamePlate": front((0, -4.55, 0.4)),
            "Aura": up_((0, 0, 0.8)), "Top": up_((0, 0, 18.0))}


# ---------- upgrade sets ----------

RAINBOW = ("WarnRed", "Amber", "LampYellow", "AuroraGreen", "GlacierBlue", "RuneViolet")


def _earlier_upgrades(u, t, atts, b, fx):
    """Tiers 1-4 (tier 5: eclipse_upgrades)."""
    work, hit = atts["Work"], atts["Hit"]
    R = MIRROR_R[t]
    rim, back = METAL[t]
    if u == 1:  # a polished mirror: a bright face, a heavier rim, more glints
        sides = 6 if t == 3 else 24
        b.add("PolishedMirror", place(mirror_disc(R * 1.03, "Diamond", rim, back, sides, 3, rim_minor=R * 0.09, depth=0.1), work @ M((0, 0, 0.08))))
        if t == 1:
            b.add("PolishedMirror", place(rivet_ring(R * 0.9, 12, 0.06, "Copper"), work @ M((0, 0, 0.2))))
        elif t == 2:
            b.add("PolishedMirror", place(rivet_ring(R * 0.9, 12, 0.06, "Copper"), work @ M((0, 0, 0.2))))
        elif t == 3:
            b.add("PolishedMirror", place(trim_ring(R * 0.92, 0, "AuroraCyan", True, minor=0.05, segments=6), work @ M((0, 0, 0.22))))
        else:
            for k in range(4):
                a = k * math.pi / 2 + math.pi / 4
                b.add("PolishedMirror", place(cut_gem(0.1 + 0.03 * (t == 5), "MagicPink" if k % 2 else "AuroraCyan"), work @ M((R * 0.92 * math.cos(a), R * 0.92 * math.sin(a), 0.26))))
    elif u == 2:  # a beacon on top (and a second light)
        b.add("Beacon1", place(tier_lamp(t), atts["Lamp1"]))
        if t >= 4:
            b.add("Beacon1", place(trim_ring(0.55, 0.05, "Gold", minor=0.05, segments=16), atts["Lamp1"]))
        if "Lamp2" in atts:
            b.add("Beacon2", place(tier_lamp(t), atts["Lamp2"]))
    elif u == 3:  # mirrors that turn to track the sun
        for key in ("Gear1", "Gear2"):
            if key in atts:
                b.add("Tracker" + key[-1], place(tracker(t), atts[key]))
        if t >= 4 and "Steam1" in atts:
            fx.add("Sparkle", place(tier_puff(t), atts["Steam1"]))
    elif u == 4:  # a brighter beam with heat glow (render-only stand-ins; particles and a Beam in game)
        p0 = work.to_translation()
        p1 = hit.to_translation()
        fx.add("HotBeam", light_beam(p0 + (p1 - p0).normalized() * 0.5, p1, R * 0.42, 0.18, "FlameOrange", 12))
        for k in range(3):
            ring = bmesh.new()
            torus(ring, hit @ M((0, 0, 0.15 + 0.3 * k)), 0.45 + 0.25 * k, 0.04, 20, 4)
            fx.add("Heat", [(ring, "FlameYellow" if k % 2 else "FlameOrange", 0.0, True)])
        fx.add("Hit", place(hit_standin(t, "FlameYellow"), hit))
    else:  # a rainbow beam: a prism lens on the mirror, rainbow ray stand-ins along the beam
        lens = []
        lens += trim_ring(0.42, 0, rim, False, minor=0.06, segments=16)
        for k in range(3):
            a = k * 2 * math.pi / 3
            lens += beam_between((0.42 * math.cos(a), 0.42 * math.sin(a), 0), (0.85 * R * math.cos(a), 0.85 * R * math.sin(a), -0.05), 0.07, swatch=rim)
        lens += place(prism(0.7, 0.34, "Diamond"), M((0, 0, -0.1)))
        b.add("RainbowLens", place(lens, work @ M((0, 0, 0.45))))
        p0 = work.to_translation() + (work.to_3x3() @ Vector((0, 0, 0.9)))
        p1 = hit.to_translation()
        side = work.to_3x3() @ Vector((1, 0, 0))
        for k, swatch in enumerate(RAINBOW):
            off = (k - 2.5) * 0.14
            fx.add("Rainbow", light_beam(p0 + side * off * 0.3, p1 + side * off * 2.2, 0.07, 0.1, swatch, 6))


# ---------- tier 5: Legendary - the Eclipse Tower (a dark-energy tower, dark_towers.py) ----------
#
# The tallest of the dark towers (80 studs, the back pads' Legendary height): a black stone fortress on an octagonal
# plinth (buttress fins, an iron gate, two spiked side turrets), a tall faceted shaft in two stages with iron bands,
# red arrow slits and purple and red energy cracks, jagged battlements, floating rock shards, and at the top iron
# talons cradling a black eclipsed sun ringed with fire (glowing corona rings and purple and red flame tongues).
# Its job: a dark crystal lens on an iron arm at the front gathers the eclipse's light and fires a purple beam at the
# ice (Work at the lens, Hit at the pad's front edge).

exec(open(os.path.join(REPO, "tools", "blender", "buildings", "dark_towers.py"), encoding="utf-8").read())

ECLIPSE = V(0, 0, 71.4)   # the black sun's centre
ECLIPSE_R = 3.6
LOW = (6.0, 4.6, 30.0, 3.95)    # the lower shaft: z0, corner radius, z1, corner radius
HIGH = (33.0, 3.5, 57.0, 2.65)  # the upper shaft
OCT = math.pi / 8               # an octagon turned so a flat face looks at the ice (-Y)
LENS_AT = V(0, -6.15, 16.2)
ECLIPSE_HIT = V(0, -7.55, 0.35)


def _lerp_r(stage, z):
    z0, r0, z1, r1 = stage
    return r0 + (r1 - r0) * (z - z0) / (z1 - z0)


def _face(r, z, a):
    """The wall point of an octagon (corner radius r) at angle a, and its outward normal."""
    n = V(math.cos(a), math.sin(a), 0)
    return n * (r * math.cos(math.pi / 8) + 0.02) + V(0, 0, z), n


def tier_eclipse(b):
    # the plinth: an octagonal slab with a dark ledge, glowing cracks and purple crystals at the corners
    b.add("Platform", shaft([(0.0, 8.0), (1.2, 7.85)], 8, OCT, STONE_DEEP))
    b.add("Platform", place(iron_band(1.15, 7.7, 8, OCT, 0.22, False, STONE_EDGE), M()))
    for k in range(8):
        a = k * math.pi / 4
        p, n = _face(7.9, 0.6, a)
        if abs(a - 3 * math.pi / 2) < 0.1:
            continue  # (the steps)
        b.add("PlinthCracks", crack([p + V(-n.y, n.x, 0) * -1.6 + V(0, 0, -0.25), p + V(-n.y, n.x, 0) * -0.4 + V(0, 0, 0.15),
                                     p + V(-n.y, n.x, 0) * 0.5 + V(0, 0, -0.2), p + V(-n.y, n.x, 0) * 1.7 + V(0, 0, 0.2)], 0.09, PURPLE if k % 2 else RED))
        corner = V(math.cos(a + OCT), math.sin(a + OCT), 0)
        b.add("Crystals", place(dark_crystal(1.5 + 0.5 * (k % 3), 0.34), Matrix.Translation(corner * 6.6 + V(0, 0, 1.15)) @ align_z(corner * 0.35 + V(0, 0, 1))))
    # front steps up to the gate
    for k, (y, z, w) in enumerate(((-7.75, 0.6, 3.6), (-7.2, 1.05, 3.2))):
        b.add("Steps", place(block((w, 1.1, 0.45), STONE_EDGE, corner=0.15, edge=0.06), M((0, y + 0.5, z))))
    # the foundation: a wide octagonal keep with four jagged buttress fins and a spiked battlement at 6 studs
    b.add("Keep", shaft([(1.15, 6.7), (4.8, 6.4), (5.6, 6.2)], 8, OCT, STONE, jag=0.015, seed=2))
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        prof = [(6.0, 1.15), (8.1, 1.15), (7.9, 2.2), (7.2, 2.5), (7.4, 3.6), (6.6, 4.0), (6.8, 5.2), (6.0, 6.8)]
        b.add("Keep", fin(a, prof, 0.85, STONE_DEEP))
        b.add("Keep", spike(V(math.cos(a), math.sin(a), 0) * 7.6 + V(0, 0, 2.35), V(math.cos(a), math.sin(a), 0.9), 1.3, 0.28, IRON))
    b.add("Battlements", battlement(5.6, 6.2, 16, 1.0, 1.0, 0.7, OCT, 0.6, STONE, IRON, STONE_DEEP, seed=5, sides=8))
    # the iron gate in the front face, studded, with a glowing seam and a spiked lintel
    gate = front((0, -6.28, 1.15))
    b.add("Gate", place(block((2.6, 3.6, 0.2), IRON_DARK, corner=0.12, edge=0.05), gate @ M((0, 1.8, 0))))
    for x in (-0.62, 0.62):
        for y in (0.6, 1.5, 2.4, 3.2):
            b.add("Gate", place(rivet(0.09, IRON), gate @ M((x, y, 0.16))))
    seam = bmesh.new()
    rounded_block(seam, (0.12, 3.3, 0.06), gate @ M((0, 1.7, 0.13)), corner=0.04, edge=0.02, corner_seg=1, edge_seg=1)
    b.add("Gate", [(seam, PURPLE, 0.0, True)])
    arch = bmesh.new()
    sweep(arch, [gate @ V(-1.55, 0, 0.05), gate @ V(-1.55, 3.7, 0.05), gate @ V(-0.8, 4.5, 0.05), gate @ V(0, 4.9, 0.05),
                 gate @ V(0.8, 4.5, 0.05), gate @ V(1.55, 3.7, 0.05), gate @ V(1.55, 0, 0.05)], 0.28, 6)
    b.add("Gate", [(arch, STONE_DEEP, 0.0, False)])
    for x in (-1.0, 0.0, 1.0):
        b.add("Gate", spike(gate @ V(x, 4.9 - 0.35 * abs(x), 0.15), gate.to_3x3() @ V(0, 1, 0.25), 1.1 - 0.25 * abs(x), 0.16, IRON))
    # two small spiked turrets on the keep's back corners
    for sx in (-1, 1):
        c = V(sx * 4.3, 3.2, 0)
        b.add("Turrets", place(shaft([(5.0, 1.35), (13.5, 1.15)], 6, 0.0, STONE, jag=0.03, seed=8 + sx), Matrix.Translation(c)))
        b.add("Turrets", place(battlement(13.4, 1.15, 6, 0.6, 0.7, 0.45, 0.0, 0.35, STONE, IRON, STONE_DEEP, seed=9 + sx, sides=6), Matrix.Translation(c)))
        roof = bmesh.new()
        lathe(roof, [(0, 13.6), (1.25, 13.6), (0.55, 15.8), (0, 18.2)], 6, Matrix.Translation(c))
        b.add("Turrets", [(faceted(roof), ARCANE, 0.0, False)])
        b.add("Turrets", place(slit_window(0.3, 1.1, RED), frame(c + V(0, -1.27, 8.0), out=(0, -1, 0), up=(0, 0, 1))))
    # the lower shaft: a tall octagon with bands, fins, arrow slits and cracks
    z0, r0, z1, r1 = LOW
    b.add("ShaftLow", shaft([(z0 - 0.4, r0 + 0.05), (z1, r1)], 8, OCT, STONE, jag=0.02, seed=12))
    for z in (12.5, 20.0, 27.5):
        b.add("Bands", iron_band(z, _lerp_r(LOW, z), 8, OCT, 0.5))
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        prof = [(r0 - 0.2, z0), (r0 + 1.6, z0), (r0 + 1.1, z0 + 4.0), (r0 + 1.4, z0 + 4.6), (r0 + 0.7, z0 + 9.5),
                (r0 + 1.0, z0 + 10.2), (r0 + 0.3, z0 + 15.5), (r0 - 0.2, z0 + 18.0)]
        b.add("Fins", fin(a, prof, 0.6, STONE_DEEP))
        b.add("Fins", spike(V(math.cos(a), math.sin(a), 0) * (r0 + 1.3) + V(0, 0, z0 + 4.4), V(math.cos(a), math.sin(a), 0.7), 1.2, 0.2, IRON))
        b.add("Fins", spike(V(math.cos(a), math.sin(a), 0) * (r0 + 0.9) + V(0, 0, z0 + 10.0), V(math.cos(a), math.sin(a), 0.7), 1.0, 0.18, IRON))
    for k, (a, z) in enumerate(((-math.pi / 2, 9.0), (0.0, 15.5), (math.pi, 15.5), (-math.pi / 2, 22.5), (math.pi / 2, 9.5), (0.0, 23.5), (math.pi, 23.5))):
        p, n = _face(_lerp_r(LOW, z), z, a)
        b.add("Windows", place(slit_window(0.42, 1.9, RED if k % 3 else PINK), frame(p, out=n, up=(0, 0, 1))))
    b.add("CracksLow", wall_cracks(lambda z: _lerp_r(LOW, z), z0 + 0.4, z1 - 0.6, 6, OCT, seed=21, start=0.4))
    # the mid battlement: a wide jagged crown with corbels below
    b.add("Battlements", battlement(30.6, 4.0, 12, 1.1, 1.4, 0.65, OCT, 0.85, STONE, IRON, STONE_DEEP, seed=31, sides=8))
    for k in range(8):
        a = k * math.pi / 4
        p, n = _face(r1, 29.7, a)
        corbel = bmesh.new()
        rounded_block(corbel, (0.7, 0.8, 1.3), frame(p + n * 0.3, out=n, up=(0, 0, 1)), corner=0.08, edge=0.05, corner_seg=1, edge_seg=1, taper=1.4)
        b.add("Battlements", [(corbel, STONE_DEEP, 0.0, False)])
    # the upper shaft
    z0, r0, z1, r1 = HIGH
    b.add("ShaftHigh", shaft([(z0 - 1.5, r0 + 0.1), (z1, r1), (z1 + 1.6, r1 * 0.92)], 8, OCT, STONE, jag=0.02, seed=41))
    for z in (39.0, 46.0, 53.0):
        b.add("Bands", iron_band(z, _lerp_r(HIGH, z), 8, OCT, 0.45))
    for k in range(4):
        a = k * math.pi / 2
        prof = [(r0 - 0.2, z0), (r0 + 1.0, z0), (r0 + 0.6, z0 + 5.0), (r0 + 0.85, z0 + 5.6), (r0 + 0.3, z0 + 11.0), (r0 - 0.2, z0 + 14.0)]
        b.add("Fins", fin(a + math.pi / 4, prof, 0.45, STONE_DEEP))
    for k, (a, z) in enumerate(((-math.pi / 2, 37.0), (0.0, 42.5), (math.pi, 42.5), (-math.pi / 2, 49.5), (math.pi / 2, 44.0))):
        p, n = _face(_lerp_r(HIGH, z), z, a)
        b.add("Windows", place(slit_window(0.36, 1.6, PINK if k % 2 else RED), frame(p, out=n, up=(0, 0, 1))))
    b.add("CracksHigh", wall_cracks(lambda z: _lerp_r(HIGH, z), z0 + 0.6, z1 - 0.4, 6, OCT, seed=51, start=0.9))
    # the top battlement, a jagged stone cup on it, and six iron claws rising out of the cup to grip the eclipse
    b.add("Crown", battlement(57.6, 2.7, 8, 0.9, 1.1, 0.55, OCT, 0.7, STONE, IRON, STONE_DEEP, seed=61, sides=8))
    b.add("Cup", shaft([(58.8, 2.4), (61.2, 3.3), (63.4, 3.95), (64.6, 4.05)], 8, OCT, STONE, jag=0.05, seed=63))
    b.add("Cup", battlement(64.4, 3.85, 8, 0.7, 0.9, 0.5, OCT, 0.35, STONE, IRON, STONE_DEEP, seed=64, sides=8))
    b.add("CupCracks", wall_cracks(lambda z: 2.4 + (z - 58.8) * 0.68, 59.2, 63.6, 4, OCT, seed=65, width=0.1, branch=False))
    for k in range(6):
        a = math.pi / 6 + k * math.pi / 3
        pts = [_pt(3.6, a, 63.8), _pt(4.65, a, 66.0), _pt(4.85, a, 68.4), _pt(4.4, a, 70.6), _pt(3.75, a, 72.3)]
        claw = bmesh.new()
        sweep(claw, pts, 0.62, 6, radius_end=0.07)
        b.add("Claws", [(claw, IRON, 0.0, False)])
        knuckle = bmesh.new()
        blob(knuckle, _pt(4.72, a, 66.6), (0.55, 0.55, 0.62), 1)
        b.add("Claws", [(faceted(knuckle), IRON_DARK, 0.0, False)])
        b.add("Claws", spike(_pt(4.95, a, 67.4), V(math.cos(a), math.sin(a), 0.3), 1.2, 0.2, IRON_DARK))
    # the eclipsed sun: a black sphere (untextured black in game: build_templates.luau) with fire tongues in two
    # crossed planes round it. Its corona is drawn in game (BuildingEffects: a camera-facing glow behind the sphere),
    # so from anywhere it is a black disc rimmed with fire; rings in fixed planes would cross its face like an eye's lid.
    sun = bmesh.new()
    blob(sun, ECLIPSE, (ECLIPSE_R, ECLIPSE_R, ECLIPSE_R), 3)
    b.add("Eclipse", [(sun, STONE_DEEP, 0.0, False)], organic=True)
    rings = [Matrix.Rotation(0.0, 3, "Z") @ Matrix.Rotation(math.pi / 2 + 0.55, 3, "X"),
             Matrix.Rotation(1.2, 3, "Z") @ Matrix.Rotation(math.pi / 2 - 0.5, 3, "X")]
    count = 0
    for ring_index, R in enumerate(rings):
        for k in range(16):
            th = 2 * math.pi * (k + 0.5 * ring_index) / 16
            d = R @ V(math.cos(th), math.sin(th), 0)
            if d.z < -0.5:
                continue  # (the claws hold it there)
            count += 1
            length = 2.5 + 1.3 * ((k * 5 + ring_index) % 4) / 3
            red = count % 3 == 0
            tongue = flame_tongue(0.5, length, 2.4 if k % 2 else -2.4, RED if red else PURPLE, "FlameOrange" if red else PINK, 7, 6)
            b.add("Flames", place(tongue, Matrix.Translation(ECLIPSE + d * (ECLIPSE_R + 0.15)) @ align_z(d)))
    b.add("Flames", place(flame_tongue(0.75, 4.6, 2.6, PURPLE, PINK, 8, 7), Matrix.Translation(ECLIPSE + V(0, 0, ECLIPSE_R - 0.1))))
    # floating rock shards round the upper shaft (they turn round the tower in game)
    b.add("Shards", shard_ring(V(0, 0, 44.5), 7.2, 9, 1.25, seed=71))
    # the job: an iron arm out of the front face holding a dark crystal lens that fires a purple beam at the ice
    D = (ECLIPSE_HIT - LENS_AT).normalized()
    arm = bmesh.new()
    sweep(arm, [V(0, -4.0, 18.4), V(0, -5.0, 18.6), V(0, -5.9, 17.6), LENS_AT + V(0, 0.15, 0.9)], 0.3, 6)
    b.add("Arm", [(arm, IRON, 0.0, False)])
    b.add("Arm", place(battlement(0.0, 0.32, 5, 0.25, 0.35, 0.2, 0.0, 0.12, IRON, IRON, IRON_DARK, seed=81, sides=5), Matrix.Translation(V(0, -4.15, 18.1)) @ align_z((0, -1, 0))))
    cradle = bmesh.new()
    torus(cradle, Matrix.Translation(LENS_AT) @ align_z(D), 0.95, 0.13, 20, 4)
    b.add("Arm", [(cradle, IRON, 0.0, False)])
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        b.add("Arm", spike(Matrix.Translation(LENS_AT) @ align_z(D) @ V(1.0 * math.cos(a), 1.0 * math.sin(a), 0), (Matrix.Translation(LENS_AT) @ align_z(D)).to_3x3() @ V(math.cos(a), math.sin(a), -0.6), 0.7, 0.12, IRON))
    b.add("Lens", place(dark_crystal(2.2, 0.62, 6), Matrix.Translation(LENS_AT - D * 1.1) @ align_z(D)))
    b.add("Beam", light_beam(LENS_AT + D * 1.2, ECLIPSE_HIT, 0.38, 0.14, PURPLE, 10))
    top = ECLIPSE + V(0, 0, ECLIPSE_R + 5.0)
    return {"Work": frame(LENS_AT + D * 0.9, out=D), "Trail": frame(LENS_AT + D * 0.9, out=D),
            "Hit": frame(ECLIPSE_HIT, out=(0, -1, 0.6)),
            "Lamp1": up_((-3.2, -3.0, 31.9)), "Lamp2": up_((3.2, -3.0, 31.9)),
            "Gear1": frame((-4.9, -0.6, 31.4), out=(-1, -0.3, 0.2)), "Gear2": frame((4.9, -0.6, 31.4), out=(1, -0.3, 0.2)),
            "Steam1": up_((2.9, -2.9, 65.2)), "NamePlate": front((0, -7.95, 0.6)),
            "Aura": up_((0, 0, 1.2)), "Top": up_(top), "Crown": up_(ECLIPSE), "Storm": up_((0, 0, 63.0)),
            "Shards": up_((0, 0, 44.5))}


TIER_FNS = [tier_scrappy, tier_workshop, tier_frosttech, tier_enchanted, tier_eclipse]


def eclipse_upgrades(u, atts, b, fx):
    work, hit = atts["Work"], atts["Hit"]
    if u == 1:  # a polished lens: an obsidian mirror ring round the lens, gems, a second ring of spikes
        W = work @ M((0, 0, -0.9))
        ring = bmesh.new()
        lathe(ring, [(1.1, -0.1), (1.6, -0.12), (1.7, 0.05), (1.15, 0.08)], 24, W)
        b.add("PolishedLens", [(ring, STONE_DEEP, 0.0, False)])
        rim = bmesh.new()
        torus(rim, W @ M((0, 0, 0.06)), 1.66, 0.07, 32, 4)
        b.add("PolishedLens", [(rim, CORONA, 0.0, True)])
        for k in range(6):
            a = k * math.pi / 3
            b.add("PolishedLens", place(cut_gem(0.13, PURPLE if k % 2 else RED), W @ M((1.38 * math.cos(a), 1.38 * math.sin(a), 0.1))))
            b.add("PolishedLens", spike(W @ V(1.75 * math.cos(a + 0.5), 1.75 * math.sin(a + 0.5), 0), W.to_3x3() @ V(math.cos(a + 0.5), math.sin(a + 0.5), -0.2), 0.55, 0.1, IRON))
    elif u == 2:  # dark lanterns on the mid battlement
        b.add("Beacon1", place(dark_lantern(0.36), atts["Lamp1"]))
        b.add("Beacon2", place(dark_lantern(0.36), atts["Lamp2"]))
    elif u == 3:  # small spiked dark mirrors on iron arms that turn to track the eclipse
        for key in ("Gear1", "Gear2"):
            g = atts[key]
            arm = bmesh.new()
            sweep(arm, [g @ V(0, 0, -0.2), g @ V(0, 0.5, 0.9), g @ V(0, 1.4, 1.6)], 0.12, 5)
            b.add("Tracker" + key[-1], [(arm, IRON, 0.0, False)])
            m = g @ M((0, 1.6, 1.8), (-0.6, 0, 0))
            disc = bmesh.new()
            lathe(disc, [(0, -0.08), (0.75, -0.08), (0.82, 0.0), (0.75, 0.08), (0, 0.1)], 16, m)
            b.add("Tracker" + key[-1], [(disc, STONE_DEEP, 0.0, False)])
            rim = bmesh.new()
            torus(rim, m @ M((0, 0, 0.1)), 0.74, 0.05, 20, 4)
            b.add("Tracker" + key[-1], [(rim, PURPLE, 0.0, True)])
            for k in range(5):
                a = k * 2 * math.pi / 5
                b.add("Tracker" + key[-1], spike(m @ V(0.8 * math.cos(a), 0.8 * math.sin(a), 0), m.to_3x3() @ V(math.cos(a), math.sin(a), 0), 0.4, 0.08, IRON))
        fx.add("Sparkle", place(tier_puff(5), atts["Steam1"]))
    elif u == 4:  # a hotter beam (render-only stand-ins: particles and a Beam in game)
        p0, p1 = work.to_translation(), hit.to_translation()
        fx.add("HotBeam", light_beam(p0 + (p1 - p0).normalized() * 0.4, p1, 0.55, 0.2, PINK, 10))
        for k in range(3):
            ring = bmesh.new()
            torus(ring, hit @ M((0, 0, 0.15 + 0.3 * k)), 0.5 + 0.28 * k, 0.05, 20, 4)
            fx.add("Heat", [(ring, PURPLE if k % 2 else RED, 0.0, True)])
        fx.add("Hit", place(hit_standin(5, PURPLE), hit))
    else:  # the signature: a crown of iron spikes and red fire round the top battlement
        for k in range(12):
            a = k * math.pi / 6 + 0.13
            b.add("SpikeCrown", spike(_pt(3.9, a, 64.9), V(math.cos(a), math.sin(a), 1.4), 1.7 + 0.5 * (k % 2), 0.2, IRON_DARK))
        for k in range(8):
            a = k * math.pi / 4 + 0.4
            b.add("SpikeCrown", spike(_pt(2.75, a, 58.3), V(math.cos(a), math.sin(a), -0.35), 1.4, 0.18, IRON_DARK))
        for k in range(6):
            a = k * math.pi / 3 + 0.4
            b.add("SpikeCrown", place(flame_tongue(0.4, 1.9, 1.5, RED, "FlameOrange", 5, 6), M(_pt(3.95, a, 65.0))))


def UPGRADES(u, t, atts, b, fx):
    if t == 5:
        return eclipse_upgrades(u, atts, b, fx)
    return _earlier_upgrades(u, t, atts, b, fx)


# ---------- the Legendary's signature aura (render-only stand-ins: particles, lightning and a sky beam in game) ----------

def AURA(atts, fx):
    """Dark clouds swirling round the eclipse, crackling lightning, and a faint purple beam into the sky."""
    storm = atts["Storm"].to_translation()
    for k in range(14):
        a = k * 2 * math.pi / 14
        cloud = bmesh.new()
        blob(cloud, storm + V(7.2 * math.cos(a), 7.2 * math.sin(a), 0.8 * math.sin(3 * a)), (2.2, 1.6, 1.1), 1, rotation=(0, 0, a))
        fx.add("AuraClouds", [(cloud, ARCANE if k % 2 else STONE_DEEP, 0.0, False)])
    for k in range(4):
        a = k * math.pi / 2 + 0.5
        pts = [storm + V(6.5 * math.cos(a + 0.08 * j * (-1) ** j), 6.5 * math.sin(a + 0.08 * j * (-1) ** j), 1.5 - 1.6 * j) for j in range(5)]
        fx.add("AuraLightning", crack(pts, 0.09, PURPLE_HOT))
    beam = bmesh.new()
    lathe(beam, [(0, 0), (1.2, 0), (0.5, 22), (0, 22)], 10, Matrix.Translation(atts["Top"].to_translation()))
    fx.add("AuraSkyBeam", [(beam, PURPLE, 0.0, True)])
