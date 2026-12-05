# tools_tiers.py - the player's tools (docs/GAME_DESIGN.md, "The tools' look"): 18 tiers in five families (Pick,
# Hammer, Axe, Sword, Spear: the Ice Drill is a spear), on the building kit (same palette texture, bevels, weighted
# normals, glow meshes). Every tool has its own shape (its own builder below), and tools grow with the tier (SIZE).
#   blender -b --factory-startup --python tools/blender/tools_tiers.py
# or in the Blender MCP: REPO = r"..."; ONLY_TIERS = (4, 7); RENDER = False; EXPORT = False
#   exec(open(REPO + r"\tools\blender\tools_tiers.py").read())
# Writes store-assets/tools/: Tools_sheet.png, _2, _3 (the tools built, with the 3-stud pet and the 5.5-stud avatar),
# views/<Family>.png and views/layout.json (side views at one scale; python tools/tools_silhouettes.py makes
# Tools_silhouettes.png from them), Tools_manifest.json (meshes, triangles, attachments; entries for tiers not rebuilt
# are kept), fbx/Tool_T<n>.fbx.
#
# Every tool: the handle along +Z from its butt (z = 0); the striking side toward +X (Roblox -X: the families' grips
# in SwingConfig turn it into the swing). Meshes: Tool<T>Handle, Tool<T>Head (or Blade), Tool<T>Bit (a drill's bit,
# its own mesh, round its axis: it spins), "...Glow" for glowing pieces. Attachments: Grip (where the hand holds
# it), Tip (the striking point), TrailA and TrailB (a swing trail runs between them), Bit (a drill bit's spin axis).
# Tiers 1-10 are real materials (no glow but the Diamond Sword's gems); tiers 11-18 are magical, with glowing pieces
# (Neon in game), and the game adds their light, trail and hit effect (IceLooks.ToolMagic).
# Tiers 19-20 are exclusive looks outside the buyable 18 (the Frostfang Twinblade, a sword; the Aurora Scythe, an axe,
# its light one mesh ToolT20BladeGlow): build them with ONLY_TIERS = (19, 20), which renders views/Exclusive_Tool<n>.png
# close-ups and leaves the 18 tools' sheets, views, fbx and manifest entries as they are.
import os, sys, math, json
if "REPO" not in globals():
    REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BUILDING = "Tools"
exec(open(os.path.join(REPO, "tools", "blender", "buildings", "framework.py"), encoding="utf-8").read())

ONLY_TIERS = globals().get("ONLY_TIERS")  # e.g. (4, 7): just these (the rest of the manifest is kept)
EXPORT = globals().get("EXPORT", True)
RENDER = globals().get("RENDER", True)
from mathutils.geometry import tessellate_polygon

# Each tool has its own builder and its own silhouette (a family's tools differ in shape, not only in colour), and
# tools grow with the tier: SIZE is the head's scale against the old tools (0.85 at tier 1 to 1.5 at 16-17, the
# Starbreaker 1.6); handles grow only half as fast (reach()), so a strike still meets the ice's surface when the
# player stands against the ring round the ice (tools/studio/tool_reach_check.luau), and spears grow behind the hand
# (their Grip moves up the shaft, keeping the reach in front of it).
TOOLS = {
    1: dict(name="Wooden Pick", family="Pick"),
    2: dict(name="Stone Hammer", family="Hammer"),
    3: dict(name="Copper Axe", family="Axe"),
    4: dict(name="Iron Pick", family="Pick"),
    5: dict(name="Steel Sword", family="Sword"),
    6: dict(name="Frost Spear", family="Spear"),
    7: dict(name="Gold Hammer", family="Hammer"),
    8: dict(name="Crystal Axe", family="Axe"),
    9: dict(name="Ice Drill", family="Drill"),
    10: dict(name="Diamond Sword", family="Sword"),
    # the magical tiers
    11: dict(name="Flame Pick", family="Pick"),
    12: dict(name="Thunder Hammer", family="Hammer"),
    13: dict(name="Aurora Blade", family="Sword"),
    14: dict(name="Lava Axe", family="Axe"),
    15: dict(name="Starfall Spear", family="Spear"),
    16: dict(name="Comet Hammer", family="Hammer"),
    17: dict(name="Cosmic Pick", family="Pick"),
    18: dict(name="Starbreaker", family="Sword"),
    # the exclusive tools: looks outside the 18 buyable tiers (each swings as a tier of its family: tools/tool_reach.py
    # POSE_TIER). Build them on their own (ONLY_TIERS = (19, 20)): RENDER then draws views/Exclusive_Tool<n>.png
    # close-ups instead of the sheets and family views, which keep the 18.
    19: dict(name="Frostfang Twinblade", family="Sword"),
    20: dict(name="Aurora Scythe", family="Axe"),
}
EXCLUSIVE = (19, 20)
SIZE = {1: 0.85, 2: 0.89, 3: 0.94, 4: 0.98, 5: 1.0, 6: 1.06, 7: 1.11, 8: 1.15, 9: 1.19, 10: 1.24, 11: 1.28, 12: 1.33,
        13: 1.37, 14: 1.41, 15: 1.46, 16: 1.5, 17: 1.5, 18: 1.6, 19: 1.45, 20: 1.5}


def reach(k):
    """How much longer a handle gets for a head scale k (half as fast as the head)."""
    return 1 + (k - 1) * 0.5


def V(x, z, y=0.0):
    return Vector((x, y, z))


def frange(a, b, n):
    return [a + (b - a) * i / (n - 1) for i in range(n)]


def ring(z, radius, minor, swatch, tilt=0.0, segments=12, glow=False):
    bm = bmesh.new()
    torus(bm, M((0, 0, z), (tilt, 0, 0)), radius, minor, segments, 4)
    return (bm, swatch, 0.0, glow)


def shaft(b, top, radius, wood, wrap, band, grip=(0.25, 1.15), bands=(), wraps=5, pommel=None, base=0.0):
    """A turned handle: a slightly waisted shaft from z = base to top, a wrapped grip, trim bands, a pommel."""
    bm = bmesh.new()
    lathe(bm, [(0, base + 0.06), (radius * 0.9, base + 0.06), (radius, base + 0.35), (radius * 0.86, base + (top - base) * 0.55),
               (radius * 0.95, top - 0.35), (radius * 1.04, top), (0, top)], 12)
    b.add("Handle", [(bm, wood, 0.0, False)])
    p = bmesh.new()
    lathe(p, [(0, base - 0.04), (radius * 1.2, base - 0.04), (radius * 1.38, base + 0.08), (radius * 1.2, base + 0.2), (0, base + 0.2)], 12)
    b.add("Handle", [(p, pommel or band, 0.0, False)])
    step = (grip[1] - grip[0]) / max(1, wraps - 1)
    for k in range(wraps):
        b.add("Handle", [ring(grip[0] + k * step, radius * 1.02, 0.05, wrap, 0.22, 10)])
    for z in bands:
        b.add("Handle", [ring(z, radius * 1.05, 0.045, band, 0.0, 12)])


def stick(b, top, radius, swatch, wrap, wobble=0.05, knots=(), grip=(0.3, 1.1)):
    """A rough branch for a handle: a little crooked, with knots, a cord wound round the grip."""
    pts = [V(wobble * math.sin(z * 1.9 + 0.5), z, wobble * 0.4 * math.sin(z * 1.3)) for z in frange(0, top, 8)]
    bm = bmesh.new()
    sweep(bm, pts, radius, 8, radius_end=radius * 0.85)
    b.add("Handle", [(faceted(bm), swatch, 0.0, False)])
    for z, side in knots:
        knot = bmesh.new()
        blob(knot, (side * radius * 0.8 + wobble * math.sin(z * 1.9 + 0.5), 0, z), (radius * 0.55, radius * 0.5, radius * 0.7), 1)
        b.add("Handle", [(faceted(knot), swatch, 0.0, False)])
    for z in frange(grip[0], grip[1], 4):
        b.add("Handle", [ring(z, radius * 1.05, 0.045, wrap, 0.3, 8)])


def star_points(centre, normal, outer, inner, points=4, depth=0.12, swatch="Gold", glow=False, spin=0.0):
    """A flat faceted star facing `normal`: `points` diamond rays from the centre."""
    pieces = []
    m = frame(centre, out=normal)
    for k in range(points):
        a = spin + 2 * math.pi * k / points
        ray = bmesh.new()
        tip = Vector((outer * math.cos(a), outer * math.sin(a), 0))
        side = Vector((-math.sin(a), math.cos(a), 0)) * inner
        verts = [ray.verts.new(v) for v in (Vector((0, 0, depth)), side, tip, -side, Vector((0, 0, -depth)))]
        top, s1, t, s2, bot = verts
        for f in ((top, s1, t), (top, t, s2), (bot, t, s1), (bot, s2, t)):
            ray.faces.new(f)
        bmesh.ops.recalc_face_normals(ray, faces=ray.faces)
        ray.transform(m)
        pieces.append((faceted(ray), swatch, 0.0, glow))
    return pieces


def zigzag(points, radius, swatch, glow=True):
    """A crack or a lightning bolt: a thin tube through (x, y, z) points."""
    bm = bmesh.new()
    sweep(bm, [Vector(p) for p in points], radius, 6, radius_end=radius * 0.5)
    return (bm, swatch, 0.0, glow)


def plate(outline, thickness, swatch, holes=(), glow=False, y=0.0):
    """A flat plate in the XZ plane (the silhouette plane), any outline ((x, z) points, concave is fine) with holes
    cut through, `thickness` along Y; flat-shaded."""
    loops = [list(outline)] + [list(h) for h in holes]
    tris = tessellate_polygon([[Vector((x, z, 0)) for x, z in loop] for loop in loops])
    flat = [p for loop in loops for p in loop]
    bm = bmesh.new()
    front = [bm.verts.new((x, y - thickness / 2, z)) for x, z in flat]
    back = [bm.verts.new((x, y + thickness / 2, z)) for x, z in flat]
    for a, c, d in tris:
        for face in ((front[a], front[c], front[d]), (back[d], back[c], back[a])):
            try:
                bm.faces.new(face)
            except ValueError:
                pass
    start = 0
    for loop in loops:
        n = len(loop)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((front[start + i], front[start + j], back[start + j], back[start + i]))
        start += n
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return (faceted(bm), swatch, 0.0, glow)


def bevelled_plate(outline, thickness, swatch, rim, rim_swatch, holes=(), glow=False, rim_glow=False):
    """A plate with a second, larger and thinner plate behind it showing as a rim round the outline (a cutting edge
    in another colour, or a glowing edge). `rim` grows the outline away from its centre, in studs."""
    cx = sum(x for x, _ in outline) / len(outline)
    cz = sum(z for _, z in outline) / len(outline)
    grown = []
    for x, z in outline:
        d = Vector((x - cx, z - cz))
        grown.append((x + d.normalized().x * rim, z + d.normalized().y * rim) if d.length > 1e-4 else (x, z))
    return [plate(outline, thickness, swatch, holes, glow), plate(grown, thickness * 0.55, rim_swatch, holes, rim_glow)]


def star_outline(cx, cz, outer, inner, points=5, spin=math.pi / 2):
    out = []
    for k in range(points * 2):
        a = spin + math.pi * k / points
        r = outer if k % 2 == 0 else inner
        out.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    return out


def loft_section(sections, swatch, glow=False, sides=4):
    """A faceted solid along Z: sections of (z, half width along X, half thickness along Y, x offset). sides 4 = a
    rhombus section (a blade), 6 = a cut gem's (a flat top facet on each face)."""
    bm = bmesh.new()
    loops = []
    for sec in sections:
        z, w, th = sec[:3]
        dx = sec[3] if len(sec) > 3 else 0.0
        if sides == 6:
            pts = [(w, 0), (w * 0.45, th), (-w * 0.45, th), (-w, 0), (-w * 0.45, -th), (w * 0.45, -th)]
        else:
            pts = [(w, 0), (0, th), (-w, 0), (0, -th)]
        loops.append([Vector((dx + x, y, z)) for x, y in pts])
    loft(bm, loops)
    return (faceted(bm), swatch, 0.0, glow)


def mirror_x(piece):
    bm = piece[0]
    bm.transform(Matrix.Scale(-1, 4, (1, 0, 0)))
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    return piece


def curve_tube(points, r0, r1, swatch, segments=8, glow=False, facets=False):
    bm = bmesh.new()
    sweep(bm, [Vector(p) for p in points], r0, segments, radius_end=r1)
    return ((faceted(bm) if facets else bm), swatch, 0.0, glow)


def pick_atts(top, tip, tip_out, trail_from=0.3):
    return {"Grip": frame((0, 0, 0.7)), "Tip": frame(tip, out=tip_out), "TrailA": frame((trail_from, 0, top)), "TrailB": frame(tip)}


# ---------- picks: a strike point forward and down from the top of the handle ----------

def wooden_pick(b, t, k):
    """A small sharpened wooden point lashed to a branch with rope: one point, no back arm."""
    top = 3.78 * reach(k) * 0.92
    stick(b, top + 0.12, 0.15, "Pine", "PineLight", knots=((1.7, 1), (2.6, -1)))
    head = []
    pts = [V(-0.32 * k, top + 0.02), V(0.05, top + 0.06), V(0.5 * k, top + 0.0), V(0.9 * k, top - 0.17 * k),
           V(1.18 * k, top - 0.44 * k), V(1.32 * k, top - 0.72 * k)]
    head.append(curve_tube(pts, 0.31 * k, 0.08 * k, "PineDark", 7, facets=True))
    # a short stub point out the back, so it reads as a pick (not a sickle)
    stub = [V(-0.2 * k, top + 0.03), V(-0.5 * k, top - 0.02), V(-0.74 * k, top - 0.16 * k), V(-0.86 * k, top - 0.3 * k)]
    head.append(curve_tube(stub, 0.26 * k, 0.06 * k, "PineDark", 7, facets=True))
    back = bmesh.new()
    lathe(back, [(0, -0.02), (0.075 * k, 0.0), (0.05 * k, 0.1 * k), (0, 0.2 * k)], 5)
    back.transform(frame(Vector((-0.85 * k, 0, top - 0.28 * k)), out=(-0.5, 0, -0.87)))
    head.append((faceted(back), "StoneLight", 0.0, False))
    point = bmesh.new()  # a knapped flint point bound into the wood
    lathe(point, [(0, -0.02), (0.1 * k, 0.0), (0.075 * k, 0.16 * k), (0, 0.34 * k)], 5)
    tip = Vector((1.32 * k, 0, top - 0.72 * k)) + Vector((0.4, 0, -0.92)).normalized() * 0.3 * k
    point.transform(frame(Vector((1.3 * k, 0, top - 0.68 * k)), out=(0.4, 0, -0.92)))
    head.append((faceted(point), "StoneLight", 0.0, False))
    for x, lean in ((-0.18, 0.5), (-0.02, -0.5), (0.13, 0.5)):  # rope crossed over the joint
        lash = bmesh.new()
        torus(lash, M((x * k, 0, top), (0, math.pi / 2 + lean * 0.5, 0)), 0.27 * k, 0.05, 10, 4)
        head.append((lash, "Cream", 0.0, False))
    for z in (top - 0.32, top - 0.45):
        head.append(ring(z, 0.18, 0.05, "Cream", 0.0, 10))
    b.add("Head", head)
    return pick_atts(top, tip, (0.4, 0, -0.92))


def iron_pick(b, t, k):
    """A proper double-ended pickaxe: two long curved arms with steel points, a riveted collar."""
    top = 3.78 * reach(k) + 0.1
    shaft(b, top + 0.1, 0.17, "PineDark", "Rubber", "Iron", grip=(0.28, 1.2), bands=(1.45, top * 0.62, top - 0.45))
    head = []
    span, bend = 1.62 * k, 0.7 * k
    for side in (-1, 1):
        pts = [Vector((side * (0.14 + span * s), 0, top - bend * s * s)) for s in [i / 8 for i in range(9)]]
        arm = bmesh.new()
        sweep(arm, pts[:7], 0.28 * k, 10, radius_end=0.11 * k)
        head.append((arm, "Iron", 0.0, False))
        point = bmesh.new()
        sweep(point, pts[6:], 0.11 * k, 10, radius_end=0.02)
        head.append((point, "SteelLight", 0.0, False))
    collar = bmesh.new()
    rounded_block(collar, (0.6, 0.5, 0.7), M((0, 0, top)), corner=0.12, edge=0.08, corner_seg=2, edge_seg=2)
    head.append((collar, "SteelLight", 0.0, False))
    for sx in (-1, 1):
        for sy in (-1, 1):
            head += place(rivet(0.07, "SteelDark"), frame((sx * 0.17, sy * 0.25, top + 0.13), out=(0, sy, 0)))
    b.add("Head", head)
    tip = Vector((0.14 + span, 0, top - bend))
    return pick_atts(top, tip, (0.86, 0, -0.51))


def flame_pick(b, t, k):
    """A big swept blade sweeping forward and down, a crest of flame-shaped spikes, a flame hook behind."""
    top = 3.78 * reach(k) - 0.15
    shaft(b, top + 0.1, 0.18, "Gunmetal", "Rubber", "Copper", grip=(0.28, 1.2), bands=(1.45, top * 0.62, top - 0.45))
    head, glow = [], []
    # the blade: wide at the socket, sweeping out and down to a point (thick, flattened: a 6-sided tube)
    blade_pts = [V(0.0, top + 0.05), V(0.5 * k, top + 0.08 * k), V(1.0 * k, top - 0.05 * k), V(1.4 * k, top - 0.35 * k),
                 V(1.66 * k, top - 0.75 * k), V(1.78 * k, top - 1.12 * k)]
    head.append(curve_tube(blade_pts, 0.34 * k, 0.03, "Iron", 6, facets=True))
    # its glowing cutting edge: a crack of fire along the underside
    edge = [(p.x, 0, p.z - 0.2 * k * (1 - i / 5) - 0.02) for i, p in enumerate(blade_pts[1:-1])]
    head.append(zigzag([(x, -0.17 * k * (1 - i / 4), z) for i, (x, _, z) in enumerate(edge)], 0.05, "FlameYellow"))
    head.append(zigzag([(x, 0.17 * k * (1 - i / 4), z) for i, (x, _, z) in enumerate(edge)], 0.05, "FlameYellow"))
    # flame-shaped spikes on top: wavy tongues leaning back, glowing
    for x, h, lean in ((-0.05, 0.9, -0.45), (0.38, 1.1, -0.3), (0.78, 0.78, -0.2)):
        pts = [V(x * k + lean * k * s + 0.12 * k * math.sin(s * 5.0), top + 0.2 * k + h * k * s) for s in frange(0, 1, 6)]
        head.append(curve_tube(pts, 0.19 * k, 0.02, "FlameOrange", 6, glow=True, facets=True))
    # the hook behind: a flame curling back and up
    hook = [V(-0.1, top + 0.05), V(-0.55 * k, top + 0.15 * k), V(-0.9 * k, top + 0.5 * k), V(-0.88 * k, top + 0.85 * k), V(-0.65 * k, top + 1.05 * k)]
    head.append(curve_tube(hook, 0.2 * k, 0.02, "Iron", 6, facets=True))
    socket = bmesh.new()
    rounded_block(socket, (0.56, 0.5, 0.72), M((0, 0, top)), corner=0.12, edge=0.08, corner_seg=2, edge_seg=1)
    head.append((socket, "Gunmetal", 0.0, False))
    head.append(ring(top - 0.3, 0.27, 0.05, "Copper", 0.0, 12))
    b.add("Head", head)
    tip = blade_pts[-1]
    return pick_atts(top, tip, (0.3, 0, -0.95))


def cosmic_pick(b, t, k):
    """A crescent-moon head (its horns are the points) with small planets and stars on a glowing orbit round it."""
    top = 3.78 * reach(k) - 0.52  # (its heavy overhead leans further in: tools/tool_reach.py)
    shaft(b, top + 0.1, 0.19, "ArcaneDeep", "Rubber", "RuneViolet", grip=(0.28, 1.2), bands=(1.45, top * 0.62, top - 0.45))
    head = []
    centre = Vector((0.0, top - 0.75 * k))
    radius, width = 1.12 * k, 0.5 * k
    outer, inner, band = [], [], []
    steps = 20
    for i in range(steps + 1):
        u = i / steps
        a = math.radians(200 - 220 * u)
        w = width * max(0.0, math.sin(math.pi * u)) ** 0.75
        d = Vector((math.cos(a), math.sin(a)))
        o = centre + d * radius
        outer.append((o.x, o.y))
        inner.append(((o - d * w).x, (o - d * w).y))
        band.append(((o - d * w * 0.3).x, (o - d * w * 0.3).y))
    crescent = outer + list(reversed(inner[1:-1]))
    head.append(plate(crescent, 0.34 * k, "ArcaneDeep"))
    # the inner edge glows: a slightly thicker band along the inside curve
    glow_band = inner[1:-1] + list(reversed(band[1:-1]))
    head.append(plate(glow_band, 0.4 * k, "RuneGlow", glow=True))
    socket = bmesh.new()
    rounded_block(socket, (0.5, 0.5, 0.6), M((0, 0, top + 0.05)), corner=0.12, edge=0.08, corner_seg=2, edge_seg=1)
    head.append((socket, "ArcaneDeep", 0.0, False))
    for sy in (-1, 1):  # a star gem on each face of the crescent's crown
        head += star_points((0, sy * 0.19 * k, top + 0.13 * k), (0, sy, 0), 0.26 * k, 0.08 * k, 4, 0.05, "LampYellow", True, spin=math.pi / 4)
    # the orbit: a tilted glowing ring round the head with planets and stars riding it
    orbit = M((0, 0, top - 0.15 * k), (math.radians(72), 0, math.radians(-18)))
    o_r = 1.12 * k
    head += place([ring(0.0, o_r, 0.045, "RuneViolet", 0.0, 24, glow=True)], orbit.copy())
    for a, size, swatch, glow in ((0.5, 0.17, "MagicPink", True), (2.3, 0.13, "CrystalCyan", True), (3.9, 0.2, "AuroraViolet", False)):
        planet = bmesh.new()
        blob(planet, orbit @ Vector((o_r * math.cos(a), o_r * math.sin(a), 0)), (size * k, size * k, size * k), 1)
        head.append((planet, swatch, 0.0, glow))
    for a in (1.4, 3.0, 5.2):
        head += star_points(orbit @ Vector((o_r * math.cos(a), o_r * math.sin(a), 0)), (0, -1, 0), 0.14 * k, 0.04 * k, 4, 0.04, "Moonstone", True)
    b.add("Head", head)
    tip = Vector((outer[-1][0], 0, outer[-1][1]))
    return pick_atts(top, tip, (0.35, 0, -0.94))


# ---------- hammers: the striking face toward +X ----------

def stone_hammer(b, t, k):
    """A rough boulder lashed to a crooked stick."""
    top = 3.5 * reach(k) - 0.15
    stick(b, top + 0.45, 0.16, "Pine", "PineLight", knots=((1.8, -1),))
    head = []
    rock = bmesh.new()
    blob(rock, (0.12 * k, 0, top + 0.05), (0.92 * k, 0.6 * k, 0.66 * k), 2)
    for v in rock.verts:  # knock it about: a hand-picked stone, lumpy and chipped
        n = v.co - Vector((0.12 * k, 0, top + 0.05))
        bump = 0.08 * math.sin(v.co.x * 6.1 + v.co.z * 3.3) + 0.06 * math.sin(v.co.y * 9.0 + v.co.x * 2.0)
        v.co += n.normalized() * bump * k
    head.append((faceted(rock), "Stone", 0.0, False))
    chip = bmesh.new()  # a paler chipped face where it strikes
    blob(chip, (0.95 * k, 0, top + 0.08), (0.12 * k, 0.4 * k, 0.4 * k), 1)
    head.append((faceted(chip), "StoneLight", 0.0, False))
    for x, lean in ((-0.25, 0.35), (0.02, -0.35), (0.28, 0.0)):  # rope round the stone and the stick
        lash = bmesh.new()
        torus(lash, M((x * k, 0, top + 0.05), (0, math.pi / 2 + lean, 0)), 0.64 * k, 0.065, 12, 4)
        head.append((lash, "Cream", 0.0, False))
    b.add("Head", head)
    return {"Grip": frame((0, 0, 0.7)), "Tip": frame((1.04 * k, 0, top + 0.05), out=(1, 0, 0)),
            "TrailA": frame((0.5, 0, top)), "TrailB": frame((1.04 * k, 0, top + 0.05))}


def gold_hammer(b, t, k):
    """An ornate banded mallet: a flared barrel with three bands, gems, and a crown finial on top."""
    top = 3.5 * reach(k)
    shaft(b, top + 0.1, 0.18, "PineDark", "Rubber", "Brass", grip=(0.28, 1.2), bands=(1.45, top * 0.6))
    head = []
    h = 0.95 * k
    body = bmesh.new()
    lathe(body, [(0, -h), (0.5 * k, -h), (0.6 * k, -0.86 * h), (0.5 * k, -0.7 * h), (0.42 * k, -0.38 * h), (0.4 * k, 0.0),
                 (0.42 * k, 0.38 * h), (0.5 * k, 0.7 * h), (0.6 * k, 0.86 * h), (0.5 * k, h), (0, h)], 18, M((0, 0, top), (0, math.pi / 2, 0)))
    head.append((body, "Gold", 0.0, False))
    for side in (-1, 1):
        face = bmesh.new()
        cylinder(face, (side * h, 0, top), 0.46 * k, 0.1 * side, 18, direction=(1, 0, 0))
        head.append((face, "Brass", 0.03, False))
        for x in (0.55, 0.8):
            r = bmesh.new()
            torus(r, M((side * x * h, 0, top), (0, math.pi / 2, 0)), (0.44 + 0.08 * (x - 0.55) / 0.25) * k, 0.055, 18, 4)
            head.append((r, "Brass", 0.0, False))
    r = bmesh.new()
    torus(r, M((0, 0, top), (0, math.pi / 2, 0)), 0.42 * k, 0.07, 18, 4)
    head.append((r, "Brass", 0.0, False))
    for sy in (-1, 1):
        head += place(gem_setting(0.15 * k, "WarnRed", "Brass", 4), frame((0, sy * 0.4 * k, top), out=(0, sy, 0)))
    crown = bmesh.new()  # a crown finial standing on the barrel
    lathe(crown, [(0, top + 0.36 * k), (0.2 * k, top + 0.36 * k), (0.26 * k, top + 0.5 * k), (0.14 * k, top + 0.62 * k),
                  (0.18 * k, top + 0.78 * k), (0, top + 1.05 * k)], 8)
    head.append((faceted(crown), "Brass", 0.0, False))
    for side in (-1, 1):  # scroll curls on the crown's shoulders
        curl = bmesh.new()
        sweep(curl, [V(side * (0.18 + 0.16 * math.sin(a)) * k, top + (0.42 + 0.16 * (1 - math.cos(a))) * k) for a in frange(0, 4.2, 7)], 0.06 * k, 8, radius_end=0.04 * k)
        head.append((curl, "Gold", 0.0, False))
    b.add("Head", head)
    return {"Grip": frame((0, 0, 0.7)), "Tip": frame((h + 0.1, 0, top), out=(1, 0, 0)),
            "TrailA": frame((0.5, 0, top)), "TrailB": frame((h + 0.1, 0, top))}


def bolt_outline(h, w):
    """A lightning bolt standing on (0, 0): a zigzag flash, `h` tall, about `w` wide."""
    return [(-0.18 * w, 0.0), (0.22 * w, 0.0), (0.12 * w, 0.32 * h), (0.5 * w, 0.32 * h), (0.0, 1.0 * h), (0.08 * w, 0.55 * h),
            (-0.35 * w, 0.55 * h), (-0.18 * w, 0.0)][:-1]


def thunder_hammer(b, t, k):
    """A big hexagonal war hammer with lightning-bolt fins standing up off its head."""
    top = 3.5 * reach(k) - 0.35
    shaft(b, top + 0.1, 0.19, "Gunmetal", "Rubber", "SteelLight", grip=(0.28, 1.2), bands=(1.45, top * 0.6))
    head = []
    h = 0.95 * k
    hexframe = Matrix.Translation((0, 0, top)) @ Matrix.Rotation(math.pi / 2, 4, "Y") @ Matrix.Rotation(math.pi / 6, 4, "Z")
    body = bmesh.new()
    lathe(body, [(0, -h), (0.6 * k, -h), (0.68 * k, -0.85 * h), (0.56 * k, -0.7 * h), (0.52 * k, 0.0), (0.56 * k, 0.7 * h),
                 (0.68 * k, 0.85 * h), (0.6 * k, h), (0, h)], 6, hexframe)
    head.append((faceted(body), "SteelDark", 0.0, False))
    for side in (-1, 1):
        face = bmesh.new()  # (the lathe's axis is its Z: after the turn, -Z is +X)
        z0, z1 = -side * h, -side * (h + 0.1)
        lathe(face, [(0, min(z0, z1)), (0.48 * k, min(z0, z1)), (0.48 * k, max(z0, z1)), (0, max(z0, z1))], 6, hexframe)
        head.append((faceted(face), "SteelLight", 0.0, False))
        band = bmesh.new()
        z = -side * 0.42 * h
        lathe(band, [(0.55 * k, z - 0.07), (0.58 * k, z - 0.07), (0.58 * k, z + 0.07), (0.55 * k, z + 0.07)], 6, hexframe)
        head.append((faceted(band), "LampYellow", 0.0, True))
    # the fins: two lightning bolts standing on the head, leaning out, glowing
    for x, height, lean in ((-0.42, 0.9, 0.32), (0.42, 0.78, -0.28)):
        fin = plate(bolt_outline(height * k, 0.75 * k), 0.12, "LampYellow", glow=True)
        fin[0].transform(Matrix.Translation((x * k, 0, top + 0.45 * k)) @ Matrix.Rotation(lean, 4, "Y") @ Matrix.Scale(1 if x > 0 else -1, 4, (1, 0, 0)))
        if x < 0:
            bmesh.ops.reverse_faces(fin[0], faces=fin[0].faces[:])
        head.append(fin)
    b.add("Head", head)
    return {"Grip": frame((0, 0, 0.7)), "Tip": frame((h + 0.1, 0, top), out=(1, 0, 0)),
            "TrailA": frame((0.5, 0, top)), "TrailB": frame((h + 0.1, 0, top))}


def comet_hammer(b, t, k):
    """A huge round head with a comet's tail of glowing streaks sweeping back from it."""
    top = 3.5 * reach(k) - 0.55  # (its heavy slam leans further in: tools/tool_reach.py)
    shaft(b, top + 0.1, 0.19, "ArcaneDeep", "Rubber", "Moonstone", grip=(0.28, 1.2), bands=(1.45, top * 0.6))
    head = []
    r = 0.78 * k
    c = Vector((0.22 * k, 0, top + 0.08))
    ball = bmesh.new()
    lathe(ball, [(r * math.sin(a), r * math.cos(a)) for a in frange(math.pi, 0, 9)], 14, Matrix.Translation(c) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
    head.append((ball, "NavyIce", 0.0, False))
    face = bmesh.new()  # the glowing front where it strikes
    cylinder(face, (c.x + r * 0.84, 0, c.z), 0.46 * k, 0.16, 14, direction=(1, 0, 0))
    head.append((face, "CrystalCyan", 0.0, True))
    for x, rr in ((0.55, 0.88), (-0.2, 0.98)):  # moonstone bands round the ball
        band = bmesh.new()
        torus(band, M((c.x + x * r, 0, c.z), (0, math.pi / 2, 0)), r * rr, 0.06, 16, 4)
        head.append((band, "Moonstone", 0.0, False))
    # the tail: streaks fanning back and up from behind the ball, thick to thin
    for dz, dy, length, rad, swatch in ((0.0, 0.0, 2.3, 0.42, "CrystalCyan"), (0.36, 0.2, 1.9, 0.26, "AuroraCyan"),
                                        (-0.34, -0.2, 1.8, 0.26, "AuroraCyan"), (0.22, -0.34, 1.5, 0.18, "Moonstone"),
                                        (-0.2, 0.34, 1.5, 0.18, "Moonstone")):
        pts = []
        for s in frange(0, 1, 6):
            pts.append((c.x - (0.45 + length * s) * k, (dy * (0.6 + s)) * k, c.z + (dz * (0.6 + 0.6 * s) + 0.55 * s * s) * k))
        head.append(curve_tube(pts, rad * k, 0.02, swatch, 8, glow=True))
    b.add("Head", head)
    tip_x = c.x + r + 0.08
    return {"Grip": frame((0, 0, 0.7)), "Tip": frame((tip_x, 0, c.z), out=(1, 0, 0)),
            "TrailA": frame((0.5, 0, top)), "TrailB": frame((tip_x, 0, c.z))}


# ---------- axes: the blade toward +X ----------

def copper_axe(b, t, k):
    """A small hatchet: a short handle, a little bearded blade, a flat poll behind."""
    top = 3.1
    shaft(b, top + 0.12, 0.16, "Pine", "Rubber", "Copper", grip=(0.28, 1.05), bands=(1.3,), wraps=4)
    head = []
    hz = top - 0.2
    outline = [(0.2, hz + 0.28), (0.62 * k, hz + 0.3 * k), (0.95 * k, hz + 0.42 * k), (1.06 * k, hz + 0.12 * k),
               (1.04 * k, hz - 0.28 * k), (0.92 * k, hz - 0.55 * k), (0.62 * k, hz - 0.42 * k), (0.42 * k, hz - 0.2 * k), (0.2, hz - 0.18)]
    head += bevelled_plate(outline, 0.2, "Copper", 0.07, "PineLight")
    socket = bmesh.new()
    rounded_block(socket, (0.46, 0.42, 0.72), M((0, 0, hz + 0.05)), corner=0.12, edge=0.08, corner_seg=2, edge_seg=1)
    head.append((socket, "Copper", 0.0, False))
    poll = bmesh.new()
    rounded_block(poll, (0.3, 0.36, 0.42), M((-0.32, 0, hz + 0.05)), corner=0.08, edge=0.05, corner_seg=1, edge_seg=1)
    head.append((poll, "Copper", 0.0, False))
    b.add("Head", head)
    tip = Vector((1.1 * k, 0, hz - 0.08))
    return {"Grip": frame((0, 0, 0.7)), "Tip": frame(tip, out=(1, 0, 0)), "TrailA": frame((0.35, 0, hz)), "TrailB": frame(tip)}


def crystal_axe(b, t, k):
    """A blade made of a fan of crystal shards growing out of the socket."""
    top = 3.75 * reach(k)
    shaft(b, top + 0.15, 0.17, "NavyIce", "Rubber", "SteelLight", grip=(0.28, 1.2), bands=(1.45, top * 0.62))
    head = []
    hz = top - 0.25
    socket = bmesh.new()
    rounded_block(socket, (0.52, 0.5, 0.9), M((0, 0, hz + 0.05)), corner=0.13, edge=0.09, corner_seg=2, edge_seg=1)
    head.append((socket, "SteelLight", 0.0, False))
    shards = ((-55, 1.05, 0.24, "IceBlue"), (-32, 1.4, 0.29, "CrystalCyan"), (-10, 1.68, 0.33, "Diamond"), (12, 1.6, 0.32, "CrystalCyan"),
              (34, 1.35, 0.28, "IceBlue"), (57, 1.0, 0.23, "Diamond"))
    longest = None
    for angle, length, radius, swatch in shards:
        a = math.radians(angle)
        out = Vector((math.cos(a), 0, math.sin(a)))
        base = Vector((0.12, 0, hz + 0.05))
        head += place(cut_crystal(length * k, radius * k, swatch, sides=5, glow=False), frame(base, out=out, up=(0, 1, 0)))
        if angle == -10:
            longest = base + out * length * k
    for angle, length in ((165, 0.6), (195, 0.5)):  # little shards out the back
        a = math.radians(angle)
        head += place(cut_crystal(length * k, 0.13 * k, "IceBlue", sides=5, glow=False),
                      frame((-0.15, 0, hz + 0.05), out=(math.cos(a), 0, math.sin(a)), up=(0, 1, 0)))
    head.append(ring(hz - 0.42, 0.27, 0.05, "SteelLight", 0.0, 12))
    b.add("Head", head)
    return {"Grip": frame((0, 0, 0.7)), "Tip": frame(longest, out=(1, 0, -0.16)), "TrailA": frame((0.4, 0, hz)), "TrailB": frame(longest)}


def lava_axe(b, t, k):
    """A huge double-bladed battle axe: two jagged crescent blades with glowing rims and cracks, a spike on top."""
    top = 3.75 * reach(k) + 0.1
    shaft(b, top + 0.5, 0.19, "Gunmetal", "Rubber", "Iron", grip=(0.28, 1.2), bands=(1.45, top * 0.62))
    head = []
    hz = top - 0.2
    edge = []
    n = 11
    for i in range(n):  # the edge: an arc from the upper horn to the lower one, with jagged teeth
        u = i / (n - 1)
        a = math.radians(62 - 124 * u)
        rr = (1.32 if i % 2 == 0 else 1.18) * k
        edge.append((0.2 * k + rr * math.cos(a), hz + 1.12 * k * math.sin(a) / math.sin(math.radians(62))))
    outline = [(0.22, hz + 0.32 * k), (0.55 * k, hz + 0.42 * k)] + edge + [(0.55 * k, hz - 0.42 * k), (0.22, hz - 0.32 * k)]
    outline = [(x, z) for x, z in outline]
    for side in (1, -1):
        pieces = bevelled_plate(outline, 0.26, "Gunmetal", 0.09, "FlameOrange", rim_glow=True)
        if side < 0:
            pieces = [mirror_x(p) for p in pieces]
        head += pieces
        for sy in (-1, 1):  # glowing cracks of lava across both faces
            for crack in ([(0.4, 0.25), (0.65, 0.05), (0.9, 0.3), (1.15, 0.12)], [(0.45, -0.2), (0.72, -0.4), (1.0, -0.22), (1.2, -0.52)]):
                head.append(zigzag([(side * x * k, sy * 0.14, hz + z * k) for x, z in crack], 0.04, "FlameYellow"))
    socket = bmesh.new()
    rounded_block(socket, (0.6, 0.56, 1.0), M((0, 0, hz)), corner=0.14, edge=0.09, corner_seg=2, edge_seg=1)
    head.append((socket, "Iron", 0.0, False))
    head += place(cut_crystal(0.85 * k, 0.2 * k, "Gunmetal", sides=5, glow=False), M((0, 0, hz + 0.45)))
    head += place(gem_setting(0.14 * k, "FlameOrange", "Iron", 4), frame((0, 0.29, hz), out=(0, 1, 0)))
    head += place(gem_setting(0.14 * k, "FlameOrange", "Iron", 4), frame((0, -0.29, hz), out=(0, -1, 0)))
    b.add("Head", head)
    tip = Vector((edge[n // 2][0], 0, edge[n // 2][1]))
    return {"Grip": frame((0, 0, 0.7)), "Tip": frame(tip, out=(1, 0, 0)), "TrailA": frame((0.4, 0, hz)), "TrailB": frame(tip)}


# ---------- swords: the edges toward +X and -X, the point along +Z ----------

def hilt(b, guard_z, wrap, band, pommel_swatch, grip_from=0.12, rings=5, radius=0.15):
    g = bmesh.new()
    lathe(g, [(0, grip_from), (radius, grip_from), (radius * 1.06, (grip_from + guard_z) / 2), (radius, guard_z - 0.05), (0, guard_z - 0.05)], 12)
    b.add("Handle", [(g, wrap, 0.0, False)])
    step = (guard_z - grip_from - 0.25) / max(1, rings - 1)
    for i in range(rings):
        b.add("Handle", [ring(grip_from + 0.12 + i * step, radius * 1.02, 0.035, band, 0.25, 10)])
    pommel = bmesh.new()
    lathe(pommel, [(0, grip_from - 0.14), (0.18, grip_from - 0.14), (0.23, grip_from - 0.05), (0.18, grip_from + 0.04), (0, grip_from + 0.04)], 12)
    b.add("Handle", [(pommel, pommel_swatch, 0.0, False)])


def sword_atts(edge_x, tip_z, blade_from, blade_to, grip_z=0.62):
    return {"Grip": frame((0, 0, grip_z)), "Tip": frame((edge_x, 0, tip_z), out=(1, 0, 0)),
            "TrailA": frame((0, 0, blade_from)), "TrailB": frame((0, 0, blade_to))}


def steel_sword(b, t, k):
    """A short straight sword: parallel edges, a short point, a plain bar guard."""
    guard_z = 1.05
    hilt(b, guard_z, "Rubber", "Steel", "Steel")
    guard = bmesh.new()
    rounded_block(guard, (1.1, 0.32, 0.22), M((0, 0, guard_z)), corner=0.1, edge=0.07, corner_seg=2, edge_seg=1)
    b.add("Head", [(guard, "Steel", 0.0, False)])
    z0, length = guard_z + 0.1, 3.75
    b.add("Blade", [loft_section([(z0, 0.28, 0.1), (z0 + 1.9, 0.28, 0.1), (length - 0.42, 0.25, 0.09), (length, 0.0, 0.0)], "SteelLight")])
    b.add("Blade", [loft_section([(z0 + 0.05, 0.07, 0.115), (length - 0.6, 0.06, 0.105), (length - 0.3, 0.0, 0.07)], "Steel")])
    return sword_atts(0.28, length - 0.9, z0 + 0.3, length - 0.05)


def diamond_sword(b, t, k):
    """A broad blade cut like a gem: wide, with flat facets, a diamond set in a rhombus guard."""
    guard_z = 1.12
    hilt(b, guard_z, "NavyIce", "Gold", "Gold")
    guard = [plate([(-0.8 * k, guard_z), (0, guard_z - 0.28), (0.8 * k, guard_z), (0, guard_z + 0.34)], 0.3, "Gold")]
    for sy in (-1, 1):
        guard += place(cut_gem(0.2 * k, "AuroraCyan", glow=True), frame((0, sy * 0.15, guard_z + 0.02), out=(0, sy, 0)))
    b.add("Head", guard)
    z0, length = guard_z + 0.12, 4.8
    w = 0.55 * k
    b.add("Blade", [loft_section([(z0, 0.3 * k, 0.11), (z0 + 0.55, w, 0.19), (z0 + 1.55, w, 0.19), (length - 1.0, 0.48 * k, 0.16), (length, 0.0, 0.0)],
                                 "Diamond", sides=6)])
    b.add("Blade", [loft_section([(z0 + 0.1, 0.12, 0.205), (length - 1.1, 0.1, 0.17), (length - 0.35, 0.0, 0.06)], "AuroraCyan")])
    return sword_atts(w, length - 1.25, z0 + 0.4, length - 0.05)


def aurora_blade(b, t, k):
    """A long, curving, wavy blade with aurora ribbons winding up it."""
    guard_z = 1.15
    hilt(b, guard_z, "ArcaneDeep", "Moonstone", "Moonstone")
    guard = []
    bar = bmesh.new()
    rounded_block(bar, (1.2, 0.32, 0.24), M((0, 0, guard_z)), corner=0.11, edge=0.08, corner_seg=2, edge_seg=1)
    guard.append((bar, "Moonstone", 0.0, False))
    for side in (-1, 1):  # aurora wings sweeping up from the guard
        guard.append(curve_tube([V(side * 0.45, guard_z + 0.05), V(side * 0.72, guard_z + 0.4), V(side * 0.7, guard_z + 0.85), V(side * 0.55, guard_z + 1.1)],
                                0.1, 0.02, "AuroraViolet", 8, glow=True))
    for sy in (-1, 1):
        guard += place(gem_setting(0.11, "AuroraGreen", "Moonstone", 4), frame((0, sy * 0.16, guard_z), out=(0, sy, 0)))
    b.add("Head", guard)
    z0, length = guard_z + 0.12, 5.1
    n = 24
    left, right, spine = [], [], []
    for i in range(n + 1):
        u = i / n
        z = z0 + (length - z0) * u
        bend = 0.42 * k * u * u  # it curves toward the striking side
        w = 0.34 * k * (1 - u ** 3) + 0.1 * k * math.sin(u * math.pi * 6) * (1 - u)
        right.append((bend + w, z))
        left.append((bend - w * 0.85, z))
        spine.append((bend, z))
    outline = right + list(reversed(left[:-1]))
    b.add("Blade", [plate(outline, 0.15, "AuroraCyan")])
    ridge = [(x + 0.045, z) for x, z in spine[:-2]] + list(reversed([(x - 0.045, z) for x, z in spine[:-2]]))
    b.add("Blade", [plate(ridge, 0.2, "AuroraGreen", glow=True)])
    for phase, swatch in ((0.0, "AuroraViolet"), (math.pi, "AuroraGreen")):  # two ribbons winding up the blade
        pts = []
        for s in frange(0, 1, 14):
            z = z0 + 0.1 + (length - z0) * 0.72 * s
            u = (z - z0) / (length - z0)
            a = phase + s * math.pi * 3
            pts.append((0.42 * k * u * u + 0.38 * k * math.cos(a), 0.2 * math.sin(a), z))
        guard_r = curve_tube(pts, 0.05, 0.02, swatch, 6, glow=True)
        b.add("Blade", [guard_r])
    tip_u = 0.7
    return sword_atts(0.42 * k * tip_u * tip_u + 0.3 * k, z0 + (length - z0) * tip_u, z0 + 0.4, length - 0.05)


def starbreaker(b, t, k):
    """A giant greatsword: a long two-handed grip, a star guard, a wide blade tapering to a sharp point, a star cut
    through it."""
    guard_z = 1.45
    hilt(b, guard_z, "Gunmetal", "Gold", "Gold", rings=6, radius=0.16)
    b.add("Handle", star_points((0, 0, 0.0), (0, -1, 0), 0.22, 0.07, 4, 0.05, "LampYellow", True, spin=math.pi / 4))
    guard = []
    for sy in (-1, 1):  # the guard: a big gold four-point star, a glowing one at its heart
        guard += star_points((0, sy * 0.12, guard_z + 0.05), (0, sy, 0), 1.25, 0.24, 4, 0.12, "Gold", False)
        guard += star_points((0, sy * 0.2, guard_z + 0.05), (0, sy, 0), 0.5, 0.13, 4, 0.06, "LampYellow", True, spin=math.pi / 4)
    b.add("Head", guard)
    z0, length = guard_z + 0.1, 5.5
    w = 0.92  # widest just above the guard, then narrowing steadily all the way to a sharp point

    def half_width(z):
        u = (z - z0) / (length - z0)
        if u < 0.06:
            return w * (0.84 + 0.16 * u / 0.06)
        return w * ((1 - u) / 0.94) ** 0.85
    zs = [z0, z0 + 0.06 * (length - z0)] + [z0 + (length - z0) * (0.06 + 0.94 * i / 10) for i in range(1, 10)] + [length]
    right = [(half_width(z), z) for z in zs[:-1]]
    outline = right + [(0, length)] + [(-x, z) for x, z in reversed(right)]
    sz = z0 + 1.15
    hole = star_outline(0, sz, 0.5, 0.21)
    b.add("Blade", bevelled_plate(outline, 0.22, "ArcaneDeep", 0.07, "Gold", holes=[hole]))
    b.add("Blade", [plate(star_outline(0, sz, 0.62, 0.28), 0.26, "LampYellow", holes=[hole], glow=True)])
    ridge = [(0.05, sz + 0.65), (0.05, length - 0.55), (0, length - 0.3), (-0.05, length - 0.55), (-0.05, sz + 0.65)]
    b.add("Blade", [plate(ridge, 0.26, "LampYellow", glow=True)])
    # (held higher up its long two-handed grip: the pommel end reaches back past the hand, and the strike still
    # meets the ice's surface)
    return sword_atts(half_width(length - 1.6), length - 1.6, z0 + 0.4, length - 0.05, grip_z=0.9)


# ---------- spears: the point along +Z; a spear grows behind the hand (its grip moves up the shaft) ----------

def spear_atts(grip_z, length, head_from):
    return {"Grip": frame((0, 0, grip_z)), "Tip": frame((0, 0, length), out=(0, 0, 1)),
            "TrailA": frame((0, 0, head_from)), "TrailB": frame((0, 0, length))}


FORWARD = 4.05  # the old spears' reach in front of the hand


def frost_spear(b, t, k):
    """An icicle spear: a leaf blade of ice, icicles hanging from the socket."""
    length = 5.15
    grip_z = length - FORWARD
    socket_z = length - 2.0
    shaft(b, socket_z + 0.05, 0.14, "NavyIce", "Rubber", "SteelLight", grip=(grip_z - 0.45, grip_z + 0.45), bands=(grip_z + 0.75, socket_z - 0.8), wraps=5)
    head = []
    socket = bmesh.new()
    lathe(socket, [(0, socket_z - 0.05), (0.2, socket_z - 0.05), (0.22, socket_z + 0.12), (0.15, socket_z + 0.34), (0, socket_z + 0.36)], 10)
    head.append((socket, "SteelLight", 0.0, False))
    h0 = socket_z + 0.3
    head.append(loft_section([(h0, 0.1, 0.09), (h0 + 0.5, 0.48 * k, 0.13), (h0 + 0.95, 0.42 * k, 0.12), (length - 0.35, 0.15, 0.06), (length, 0.0, 0.0)], "IceBlue"))
    head.append(loft_section([(h0 + 0.05, 0.07, 0.14), (length - 0.4, 0.05, 0.09), (length - 0.1, 0.0, 0.035)], "Diamond"))
    for i, (a, l) in enumerate(((0.0, 0.85), (1.26, 0.6), (2.51, 0.75), (3.77, 0.55), (5.03, 0.7))):  # icicles hanging down
        head += place(cut_crystal(l * k, 0.075 * k, "FrostLight" if i % 2 else "IceBlue", sides=5, glow=False),
                      frame((0.17 * math.cos(a), 0.17 * math.sin(a), socket_z + 0.05), out=(0.25 * math.cos(a), 0.25 * math.sin(a), -1)))
    for side in (-1, 1):  # two ice barbs at the blade's base
        head += place(cut_crystal(0.55 * k, 0.09 * k, "IceBlue", sides=5, glow=False), frame((side * 0.16, 0, h0 + 0.05), out=(side, 0, -0.55)))
    b.add("Head", head)
    return spear_atts(grip_z, length, h0)


def starfall_spear(b, t, k):
    """A trident: two curved side prongs and a big star on the middle one, its point above the star."""
    length = 6.1
    grip_z = length - FORWARD
    socket_z = length - 1.95
    shaft(b, socket_z + 0.05, 0.16, "ArcaneDeep", "Rubber", "Gold", grip=(grip_z - 0.45, grip_z + 0.45),
          bands=(grip_z - 1.1, grip_z + 0.8, socket_z - 0.8), wraps=5)
    head = []
    bar = curve_tube([V(-0.62 * k, socket_z + 0.42), V(-0.3 * k, socket_z + 0.12), V(0, socket_z + 0.05), V(0.3 * k, socket_z + 0.12), V(0.62 * k, socket_z + 0.42)],
                     0.11, 0.11, "Gold", 8)
    head.append(bar)
    for side in (-1, 1):  # the side prongs curving out and up
        head.append(curve_tube([V(side * 0.62 * k, socket_z + 0.4), V(side * 0.7 * k, socket_z + 0.85), V(side * 0.62 * k, socket_z + 1.25), V(side * 0.48 * k, socket_z + 1.55)],
                               0.11, 0.02, "Moonstone", 6, facets=True))
    centre = loft_section([(socket_z, 0.12, 0.1), (socket_z + 0.5, 0.1, 0.09), (length - 0.5, 0.1, 0.09), (length - 0.3, 0.16, 0.08), (length, 0.0, 0.0)], "Moonstone")
    head.append(centre)
    sz = socket_z + 0.95
    head.append(plate(star_outline(0, sz, 0.55 * k, 0.24 * k), 0.24, "Gold"))
    head.append(plate(star_outline(0, sz, 0.3 * k, 0.13 * k), 0.34, "LampYellow", glow=True))
    for sy in (-1, 1):
        head += star_points((0, sy * 0.15, sz), (0, sy, 0), 0.12 * k, 0.04, 4, 0.03, "Moonstone", True)
    b.add("Head", head)
    return spear_atts(grip_z, length, socket_z + 0.3)


def ice_drill(b, t, k):
    """A hand ice drill held like a spear: a rear grip, the motor housing, and a two-flute bit that spins. The old
    drill, a bit bigger (its grip moves up so the reach in front of the hand stays a spear's)."""
    s = 1.12
    length = 4.2 * s
    grip = bmesh.new()
    lathe(grip, [(0, 0.06), (0.17, 0.06), (0.18, 0.35), (0.17, 1.3 * s), (0.2, 1.42 * s), (0, 1.42 * s)], 12)
    b.add("Handle", [(grip, "SteelDark", 0.0, False)])
    knob = bmesh.new()
    lathe(knob, [(0, -0.05), (0.22, -0.05), (0.26, 0.07), (0.22, 0.2), (0, 0.2)], 12)
    b.add("Handle", [(knob, "SteelLight", 0.0, False)])
    for i in range(6):
        b.add("Handle", [ring(0.3 + i * 0.19 * s, 0.175, 0.05, "Rubber", 0.22, 10)])
    body = []
    housing = bmesh.new()
    lathe(housing, [(0, 1.38 * s), (0.38 * s, 1.38 * s), (0.52 * s, 1.5 * s), (0.56 * s, 1.75 * s), (0.56 * s, 2.2 * s), (0.5 * s, 2.42 * s),
                    (0.34 * s, 2.52 * s), (0, 2.52 * s)], 18)
    body.append((housing, "IceBlue", 0.0, False))
    for z in (1.5, 2.4):
        body.append(ring(z * s, 0.52 * s, 0.065, "SteelLight", 0.0, 18))
    stripe = bmesh.new()
    torus(stripe, M((0, 0, 1.96 * s)), 0.56 * s, 0.055, 18, 4)
    body.append((stripe, "SnowWhite", 0.0, False))
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        vent = bmesh.new()
        rounded_block(vent, (0.18, 0.1, 0.34), frame((0.55 * s * math.cos(a), 0.55 * s * math.sin(a), 1.78 * s), out=(math.cos(a), math.sin(a), 0), up=(0, 0, 1)),
                      corner=0.05, edge=0.03, corner_seg=1, edge_seg=1)
        body.append((vent, "SteelDark", 0.0, False))
    chuck = bmesh.new()
    lathe(chuck, [(0, 2.48 * s), (0.34 * s, 2.48 * s), (0.3 * s, 2.64 * s), (0.2 * s, 2.76 * s), (0, 2.76 * s)], 14)
    body.append((chuck, "SteelDark", 0.0, False))
    b.add("Head", body)
    bit = []
    core = bmesh.new()
    lathe(core, [(0, 2.7 * s), (0.15 * s, 2.7 * s), (0.13 * s, length - 0.5 * s), (0, length - 0.4 * s)], 10)
    bit.append((core, "SteelLight", 0.0, False))
    for start in (0, math.pi):
        steps = 24
        pts = []
        for i in range(steps + 1):
            u = i / steps
            r = 0.27 * s * (1 - 0.6 * u ** 1.5)
            a = start + 2 * math.pi * 1.25 * u
            pts.append(Vector((r * math.cos(a), r * math.sin(a), 2.8 * s + (length - 0.55 * s - 2.8 * s) * u)))
        flute = bmesh.new()
        sweep(flute, pts, 0.11 * s, 8, radius_end=0.06 * s)
        bit.append((flute, "SteelLight", 0.0, False))
    point = bmesh.new()
    lathe(point, [(0, length - 0.62 * s), (0.17 * s, length - 0.62 * s), (0, length)], 6)
    bit.append((faceted(point), "Diamond", 0.0, False))
    b.add("Bit", bit)
    grip_z = length - (FORWARD - 0.1)  # (the old drill reached 3.45 in front of the hand; 0.5 more still stops at the ice)
    return {"Grip": frame((0, 0, grip_z)), "Tip": frame((0, 0, length), out=(0, 0, 1)),
            "TrailA": frame((0, 0, 2.6 * s)), "TrailB": frame((0, 0, length)), "Bit": frame((0, 0, 2.7 * s))}


# ---------- the exclusive tools (19-20): looks outside the 18 buyable tiers ----------

def strip(a, b, thickness, swatch, glow=False, y=0.0):
    """A flat plate between two (x, z) polylines running the same way (a band along a curve)."""
    return plate(list(a) + list(reversed(b)), thickness, swatch, glow=glow, y=y)


def curve_normals(pts):
    """Unit normals in the XZ plane to the right (+X side) of a polyline running upward."""
    out = []
    for i in range(len(pts)):
        p0, p1 = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        tx, tz = p1[0] - p0[0], p1[1] - p0[1]
        n = math.hypot(tx, tz)
        out.append((tz / n, -tx / n))
    return out


def frostfang_twinblade(b, t, k):
    """Two curved fangs of ice rising from one dark-steel yoke, bowing apart and curling back in until their tips
    nearly meet (a pincer), a glowing frost core up each and pale ice edges."""
    guard_z = 1.15
    hilt(b, guard_z, "Gunmetal", "SteelLight", "SteelLight")
    yoke = [(-0.62, guard_z + 0.5), (-0.74, guard_z + 0.2), (-0.56, guard_z - 0.1), (-0.2, guard_z - 0.17), (0.2, guard_z - 0.17),
            (0.56, guard_z - 0.1), (0.74, guard_z + 0.2), (0.62, guard_z + 0.5), (0.4, guard_z + 0.4), (0.26, guard_z + 0.16),
            (0, guard_z + 0.1), (-0.26, guard_z + 0.16), (-0.4, guard_z + 0.4)]
    guard = bevelled_plate(yoke, 0.32, "Iron", 0.06, "SteelLight")
    for sy in (-1, 1):
        guard += place(cut_gem(0.15, "CrystalCyan", glow=True), frame((0, sy * 0.17, guard_z + 0.01), out=(0, sy, 0)))
        for sx in (-1, 1):  # a frost stud on each arm of the yoke
            guard += place(cut_gem(0.08, "Diamond", glow=False), frame((sx * 0.58, sy * 0.17, guard_z + 0.28), out=(0, sy, 0)))
    b.add("Head", guard)
    z0 = guard_z + 0.22
    blades = []
    tip_point = None
    for side, z_tip, y in ((1, 5.0, 0.075), (-1, 4.72, -0.075)):
        n = 18
        us = [i / n for i in range(n + 1)]
        centre = [(side * (0.42 + 0.34 * k * math.sin(math.pi * u) * (1 - 0.3 * u) - 0.34 * u * u), z0 + (z_tip - z0) * u) for u in us]
        normals = [(side * nx, nz) for nx, nz in curve_normals(centre)]  # (out: away from the other blade)
        outer, inner, edge_out, edge_in = [], [], [], []
        for (cx, cz), (nx, nz), u in zip(centre, normals, us):
            wo, wi = 0.27 * k * (1 - u) ** 0.6, 0.12 * k * (1 - u) ** 0.6
            outer.append((cx + nx * wo, cz + nz * wo))
            inner.append((cx - nx * wi, cz - nz * wi))
            edge_out.append((cx + nx * (wo + 0.07 * (1 - u) ** 0.5), cz + nz * (wo + 0.07 * (1 - u) ** 0.5)))
            edge_in.append((cx + nx * (wo - 0.03), cz + nz * (wo - 0.03)))
        tip = centre[-1]
        body = outer[:-1] + [tip] + list(reversed(inner[:-1]))
        if side < 0:  # (keep every outline counter-clockwise)
            body = list(reversed(body))
        blades.append(plate(body, 0.13, "IceBlue", y=y))
        edge = edge_out[:-1] + [tip] + list(reversed(edge_in[:-1]))
        blades.append(plate(edge if side > 0 else list(reversed(edge)), 0.085, "Diamond", y=y))
        # the frost core: a glowing vein up the middle, standing out of both faces
        core_a = [(cx + nx * (0.025 + 0.035 * (1 - u)), cz + nz * (0.025 + 0.035 * (1 - u))) for (cx, cz), (nx, nz), u in zip(centre, normals, us)][1:15]
        core_b = [(cx - nx * (0.025 + 0.035 * (1 - u)), cz - nz * (0.025 + 0.035 * (1 - u))) for (cx, cz), (nx, nz), u in zip(centre, normals, us)][1:15]
        blades.append(strip(core_a, core_b, 0.19, "CrystalCyan", glow=True, y=y))
        for i, length in ((3, 0.36), (6, 0.28)):  # frost barbs on the outer edge, raking back
            (ex, ez), (nx, nz) = outer[i], normals[i]
            blades += place(cut_crystal(length * k, 0.07 * k, "Diamond", sides=5, glow=False),
                            frame((ex - nx * 0.05, y, ez - nz * 0.05), out=(nx * 0.75, 0, nz * 0.75 - 0.66)))
        if side > 0:
            i = 11  # the striking point: the right fang's outer edge, a little past its middle
            tip_point = Vector((outer[i][0], 0, outer[i][1]))
    b.add("Blade", blades)
    return sword_atts(tip_point.x, tip_point.z, z0 + 0.4, 4.95)


def aurora_scythe(b, t, k):
    """A long dark scythe: a big crescent blade out to the striking side, its body a window of aurora light (one glow
    mesh, so the game can cycle its colour) in a dark frame with ribs, a pale cutting edge and thorns on the spine."""
    top = 3.75 * reach(k) + 0.2
    shaft(b, top + 0.3, 0.19, "ArcaneDeep", "Rubber", "Moonstone", grip=(0.28, 1.2), bands=(1.45, top * 0.6, top - 0.55))
    head = []
    socket = bmesh.new()
    rounded_block(socket, (0.56, 0.5, 0.86), M((0, 0, top)), corner=0.13, edge=0.08, corner_seg=2, edge_seg=1)
    head.append((socket, "Gunmetal", 0.0, False))
    head.append(ring(top - 0.5, 0.27, 0.05, "Moonstone", 0.0, 12))
    for sy in (-1, 1):
        head += place(gem_setting(0.13, "MagicPink", "Moonstone", 4), frame((0, sy * 0.27, top), out=(0, sy, 0)))
    head += place(cut_crystal(0.55, 0.13, "Moonstone", sides=5, glow=False), M((0, 0, top + 0.4)))
    # a short hook out the back
    head.append(curve_tube([V(-0.2, top + 0.15), V(-0.5 * k, top + 0.25), V(-0.72 * k, top + 0.1), V(-0.8 * k, top - 0.15)], 0.13, 0.02, "Gunmetal", 6, facets=True))
    b.add("Head", head)
    # the blade: a crescent whose back (the spine) is an arc round C, its cutting edge on the inside
    cx, cz, radius = 0.62 * k, top - 0.75 * k, 1.25 * k
    n = 22
    us = [i / n for i in range(n + 1)]
    spine, radial, width = [], [], []
    for u in us:
        a = math.radians(118 - 123 * u)
        d = (math.cos(a), math.sin(a))
        spine.append((cx + d[0] * radius, cz + d[1] * radius))
        radial.append(d)
        width.append(0.6 * k * (1 - u ** 1.5))
    def at(i, w):  # a point w in from the spine, toward the cutting edge
        return (spine[i][0] - radial[i][0] * w, spine[i][1] - radial[i][1] * w)
    edge = [at(i, width[i]) for i in range(n + 1)]
    blade = []
    spine_band = [min(width[i], 0.34 * width[i] + 0.07) for i in range(n + 1)]
    edge_band = [min(width[i], 0.12 * width[i] + 0.05) for i in range(n + 1)]
    # the dark spine (the frame's back), to the point
    blade.append(strip(spine, [at(i, spine_band[i]) for i in range(n + 1)], 0.3, "Gunmetal"))
    # the pale cutting edge
    blade.append(strip([at(i, width[i] - edge_band[i]) for i in range(n + 1)], edge, 0.16, "Moonstone"))
    # the base (where it meets the socket) and two ribs across the light: the frame's windows
    for u0, u1 in ((0.0, 0.07), (0.33, 0.37), (0.6, 0.635)):
        i0, i1 = round(u0 * n), max(round(u0 * n) + 1, round(u1 * n))
        blade.append(strip([at(i, 0.0) for i in range(i0, i1 + 1)], [at(i, width[i]) for i in range(i0, i1 + 1)], 0.26, "ArcaneDeep"))
    # thorns on the spine
    for u in (0.3, 0.55):
        i = round(u * n)
        p, d = spine[i], radial[i]
        tx, tz = -d[1], d[0]  # along the spine, toward its start
        blade.append(plate([(p[0] - tx * 0.2, p[1] - tz * 0.2), (p[0] + d[0] * 0.34 * k + tx * 0.12, p[1] + d[1] * 0.34 * k + tz * 0.12),
                            (p[0] + tx * 0.18, p[1] + tz * 0.18)][::-1], 0.18, "Gunmetal"))
    # the aurora light: bands of pale aurora colours (one glow mesh) filling the frame
    colours = ["Mint", "CrystalCyan", "RuneGlow", "Blush"]  # (pale: the game's colour cycle tints them)
    last = max(i for i in range(n + 1) if width[i] - spine_band[i] - edge_band[i] > 0.05)
    for j, i in enumerate(range(1, last)):
        lo, hi = i, i + 1
        a = [at(q, spine_band[q] - 0.01) for q in (lo, hi)]
        c = [at(q, width[q] - edge_band[q] + 0.01) for q in (lo, hi)]
        blade.append(strip(a, c, 0.2, colours[(j // 3) % len(colours)], glow=True))
    b.add("Blade", blade)
    point = Vector((spine[-1][0], 0, spine[-1][1]))
    tangent = (Vector(spine[-1] + (0,)) - Vector(spine[-3] + (0,))).normalized()
    out = Vector((tangent.x, 0, tangent.y))
    return {"Grip": frame((0, 0, 0.7)), "Tip": frame(point, out=out), "TrailA": frame((0.4, 0, top)), "TrailB": frame(point)}


BUILD = {1: wooden_pick, 2: stone_hammer, 3: copper_axe, 4: iron_pick, 5: steel_sword, 6: frost_spear, 7: gold_hammer, 8: crystal_axe,
         9: ice_drill, 10: diamond_sword, 11: flame_pick, 12: thunder_hammer, 13: aurora_blade, 14: lava_axe, 15: starfall_spear,
         16: comet_hammer, 17: cosmic_pick, 18: starbreaker, 19: frostfang_twinblade, 20: aurora_scythe}
# the game's family name (UpgradeConfig.Tools: the drill swings as a spear)
GAME_FAMILY = {"Drill": "Spear"}
FAMILY_ORDER = ["Pick", "Hammer", "Axe", "Sword", "Spear"]


def tool_bounds(tier):
    root = bpy.data.objects["ToolT%d" % tier]
    pts = [o.matrix_world @ Vector(c) for o in root.children_recursive if o.type == "MESH" for c in o.bound_box]
    return Vector([min(p[i] for p in pts) for i in range(3)]), Vector([max(p[i] for p in pts) for i in range(3)])


def render_views(scene, cam, tiers, out):
    """Side views (the silhouette plane), one transparent picture per family at the same scale (VIEW_PX a stud),
    and views/layout.json for tools/tools_silhouettes.py, which makes Tools_silhouettes.png from them."""
    views = os.path.join(out, "views")
    os.makedirs(views, exist_ok=True)
    def root_of(o):
        while o.parent:
            o = o.parent
        return o
    hidden = [o for o in scene.objects if o.type in ("MESH", "ARMATURE", "FONT") and not root_of(o).name.startswith("ToolT")
              and not o.hide_render]
    for o in hidden:
        o.hide_render = True
    scene.render.film_transparent = True
    for t in tiers:
        bpy.data.objects["ToolT%d" % t].location, bpy.data.objects["ToolT%d" % t].rotation_euler = (0, 0, 0), (0, 0, 0)
    bpy.context.view_layer.update()  # (matrix_world follows a moved root only after an update)
    bounds = {t: tool_bounds(t) for t in tiers}
    height = max(hi.z for lo, hi in bounds.values()) + 0.35
    floor = min(lo.z for lo, hi in bounds.values()) - 0.25
    layout = {"px_per_stud": VIEW_PX, "families": []}
    for family in FAMILY_ORDER:
        members = [t for t in tiers if GAME_FAMILY.get(TOOLS[t]["family"], TOOLS[t]["family"]) == family]
        if not members:
            continue
        x, placed = 0.4, []
        for t in members:
            lo, hi = bounds[t]
            root = bpy.data.objects["ToolT%d" % t]
            root.location = (x - lo.x, 0, 0)
            placed.append({"tier": t, "name": TOOLS[t]["name"], "x0": x, "x1": x + hi.x - lo.x})
            x += hi.x - lo.x + 0.9
        width = x - 0.5
        for t in tiers:
            show = t in members
            for o in [bpy.data.objects["ToolT%d" % t]] + list(bpy.data.objects["ToolT%d" % t].children_recursive):
                o.hide_render = not show
        h = height - floor
        ortho(cam, (width / 2, 0, floor + h / 2), 0, max(width, h))
        path = os.path.join(views, "%s.png" % family)
        shoot(scene, path, int(width * VIEW_PX), int(h * VIEW_PX))
        layout["families"].append({"family": family, "file": "%s.png" % family, "width": width, "floor": floor, "height": h, "tools": placed})
    json.dump(layout, open(os.path.join(views, "layout.json"), "w", encoding="utf-8"), indent=1)
    scene.render.film_transparent = False
    for o in hidden:
        o.hide_render = False
    for t in tiers:
        root = bpy.data.objects["ToolT%d" % t]
        root.location = (0, 0, 0)
        for o in [root] + list(root.children_recursive):
            o.hide_render = False


VIEW_PX = 80


def render_closeups(scene, cam, tiers, out, px=1024):
    """The exclusive tools' big pictures: each tool alone, leaning, three-quarter, on a transparent background
    (views/Exclusive_Tool<n>.png; the Daily Rewards window shows them)."""
    views = os.path.join(out, "views")
    os.makedirs(views, exist_ok=True)
    def root_of(o):
        while o.parent:
            o = o.parent
        return o
    hidden = [o for o in scene.objects if o.type in ("MESH", "ARMATURE", "FONT") and not root_of(o).name.startswith("ToolT")
              and not o.hide_render]
    for o in hidden:
        o.hide_render = True
    scene.render.film_transparent = True
    built = [t for t in TOOLS if "ToolT%d" % t in bpy.data.objects]
    for t in tiers:
        for other in built:
            for o in [bpy.data.objects["ToolT%d" % other]] + list(bpy.data.objects["ToolT%d" % other].children_recursive):
                o.hide_render = other != t
        root = bpy.data.objects["ToolT%d" % t]
        root.location, root.rotation_euler = (0, 0, 0), (0, math.radians(38), math.radians(-28))
        bpy.context.view_layer.update()
        pts = [o.matrix_world @ v.co for o in root.children_recursive if o.type == "MESH" for v in o.data.vertices]
        lo = Vector([min(p[i] for p in pts) for i in range(3)])
        hi = Vector([max(p[i] for p in pts) for i in range(3)])
        centre = (lo + hi) / 2
        yaw, pitch = math.radians(-12), math.radians(14)
        d = Vector((math.sin(yaw) * math.cos(pitch), -math.cos(yaw) * math.cos(pitch), math.sin(pitch)))
        cam.data.type, cam.data.lens, cam.data.clip_end = "PERSP", 70, 500
        half = math.tan(math.atan(18 / 70)) * 0.86
        dist = 12.0
        for _ in range(12):  # fit every point inside 86% of the frame
            cam.location = centre + d * dist
            cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
            bpy.context.view_layer.update()
            inv = cam.matrix_world.inverted()
            ratio = max(max(abs(q.x), abs(q.y)) / -q.z for q in (inv @ p for p in pts))
            # re-centre on the projected box, then scale the distance
            qs = [inv @ p for p in pts]
            mx = (max(q.x / -q.z for q in qs) + min(q.x / -q.z for q in qs)) / 2
            my = (max(q.y / -q.z for q in qs) + min(q.y / -q.z for q in qs)) / 2
            right, up = cam.matrix_world.to_3x3() @ Vector((1, 0, 0)), cam.matrix_world.to_3x3() @ Vector((0, 1, 0))
            centre = centre + (right * mx + up * my) * dist
            dist *= ratio / half
        shoot(scene, os.path.join(views, "Exclusive_Tool%d.png" % t), px, px)
        root.location, root.rotation_euler = (0, 0, 0), (0, 0, 0)
    scene.render.film_transparent = False
    for o in hidden:
        o.hide_render = False
    for other in built:
        for o in [bpy.data.objects["ToolT%d" % other]] + list(bpy.data.objects["ToolT%d" % other].children_recursive):
            o.hide_render = False


def build_tools():
    global MATERIALS, SCENE_NAME
    SCENE_NAME = "B_Tools"
    scene = fresh_scene()
    path = os.path.join(REPO, "assets", "textures", "BuildingPalette.png")
    image = bpy.data.images.get("BuildingPalette") or bpy.data.images.load(path)
    MATERIALS = palette_materials(image)
    out = os.path.join(REPO, "store-assets", "tools")
    os.makedirs(os.path.join(out, "fbx"), exist_ok=True)
    manifest_path = os.path.join(out, "Tools_manifest.json")
    manifest = json.load(open(manifest_path, encoding="utf-8")) if os.path.exists(manifest_path) else {"tools": []}
    kept = {entry["tier"]: entry for entry in manifest["tools"]}
    tiers = [t for t in sorted(TOOLS) if not ONLY_TIERS or t in ONLY_TIERS]
    for tier in tiers:
        look = TOOLS[tier]
        Q.update({"round": 1.0, "minor": 1.0, "corner": 2, "edge": 2, "bevel": 2, "tiny": 0.6})
        coll = coll_in(scene, "Tool %d" % tier)
        b = Builder("ToolT%d" % tier, coll)
        atts = BUILD[tier](b, tier, SIZE[tier])
        b.finish()
        attach(b, atts)
        meshes = counts(b.made)
        kept[tier] = {"tier": tier, "name": look["name"], "family": look["family"], "size": SIZE[tier], "meshes": meshes,
                      "triangles": sum(n for _, n in meshes),
                      "attachments": {k: roblox_frame(m) for k, m in atts.items()}}
        print("Tool T%d %-15s %d tris" % (tier, look["name"], kept[tier]["triangles"]))
    manifest["tools"] = [kept[t] for t in sorted(kept)]
    json.dump(manifest, open(manifest_path, "w", encoding="utf-8"), indent=1)
    rig, avatar, _ = reference(coll_in(scene, "Reference"))
    cam = stage(scene)
    if RENDER and any(t in EXCLUSIVE for t in tiers):
        render_closeups(scene, cam, [t for t in tiers if t in EXCLUSIVE], out)
    sheet_tiers = [t for t in tiers if t not in EXCLUSIVE]  # (the sheets and family views keep the 18)
    if RENDER and sheet_tiers:
        tiers_built, tiers = tiers, sheet_tiers
        for t in tiers_built:
            if t in EXCLUSIVE:
                for o in [bpy.data.objects["ToolT%d" % t]] + list(bpy.data.objects["ToolT%d" % t].children_recursive):
                    o.hide_render = True
        # the sheets: six tools at a time standing in a row, each turned three-quarter, labelled, with the pet and the
        # avatar (Tools_sheet.png, then Tools_sheet_2.png, Tools_sheet_3.png for more)
        per_row = 6
        for row in range((len(tiers) + per_row - 1) // per_row):
            labels = []
            chunk = tiers[row * per_row:(row + 1) * per_row]
            for tier in tiers:
                for o in [bpy.data.objects["ToolT%d" % tier]] + list(bpy.data.objects["ToolT%d" % tier].children_recursive):
                    o.hide_render = tier not in chunk
            for i, tier in enumerate(chunk):
                root = bpy.data.objects["ToolT%d" % tier]
                root.location = (i * 4.0, 0, 0)
                root.rotation_euler = (0, 0, math.radians(-25))
                labels.append(label(scene, "T%d %s" % (tier, TOOLS[tier]["name"]), (i * 4.0, -6.0, 0.4), 0.3))
            x = len(chunk) * 4.0 + 0.5
            rig.location, avatar.location = (x, 0, 0), (x + 3.5, 0, 0)
            labels.append(label(scene, "pet 3 studs", (x, -6.0, 0.4), 0.3))
            labels.append(label(scene, "avatar 5.5 studs", (x + 3.5, -6.0, 0.4), 0.3))
            ortho(cam, ((x + 3.5) / 2, 0, 3.4), 10, x + 7)
            shoot(scene, os.path.join(out, "Tools_sheet.png" if row == 0 else "Tools_sheet_%d.png" % (row + 1)), 2600, 1000)
            for lab in labels:
                bpy.data.objects.remove(lab, do_unlink=True)
        for tier in tiers:
            root = bpy.data.objects["ToolT%d" % tier]
            root.location, root.rotation_euler = (0, 0, 0), (0, 0, 0)
            for o in [root] + list(root.children_recursive):
                o.hide_render = False
        render_views(scene, cam, tiers, out)
        tiers = tiers_built
        for t in tiers:
            for o in [bpy.data.objects["ToolT%d" % t]] + list(bpy.data.objects["ToolT%d" % t].children_recursive):
                o.hide_render = False
    if EXPORT:
        # every tool's points in the game's model frame (Roblox axes: Blender (x, y, z) is (-x, z, y)), for
        # tools/tool_reach.py: how deep a strike goes into the ice, and how close the tool comes to the avatar
        points_path = os.path.join(out, "Tools_points.json")
        points = json.load(open(points_path, encoding="utf-8")) if os.path.exists(points_path) else {}
        bpy.context.view_layer.update()
        for tier in tiers:
            root = bpy.data.objects["ToolT%d" % tier]
            root.location, root.rotation_euler = (0, 0, 0), (0, 0, 0)
        bpy.context.view_layer.update()
        for tier in tiers:
            pts = set()
            for o in bpy.data.objects["ToolT%d" % tier].children_recursive:
                if o.type == "MESH":
                    for v in o.data.vertices:
                        q = o.matrix_world @ v.co
                        pts.add((round(-q.x, 2), round(q.z, 2), round(q.y, 2)))
            points[str(tier)] = sorted(pts)
        json.dump(points, open(points_path, "w", encoding="utf-8"), separators=(",", ":"))
        for tier in tiers:
            root = bpy.data.objects["ToolT%d" % tier]
            root.location, root.rotation_euler = (0, 0, 0), (0, 0, 0)
            export_fbx([o for o in root.children if o.type == "MESH"], os.path.join(out, "fbx", "Tool_T%d.fbx" % tier))
    return kept


build_tools()
