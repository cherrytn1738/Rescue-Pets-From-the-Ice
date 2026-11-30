# christmas_decor.py - the Christmas decorations in the plaza props' smooth "toy" style (plaza_boards.py's helpers,
# the shared BuildingPalette.png, weighted normals, every mesh under 10k triangles, mesh names <Model><Part>).
# "...Glow" meshes become Neon in Studio in ONE flat colour each (GLOW below: the palette washes out under Neon), so
# every bulb colour is its own Glow mesh. The palette is full (48 of 48 cells), so every colour reuses a swatch:
# ribbon red WarnRedDark, berry red WarnRed, gold Gold/Brass, evergreen PatchGreen (the only green), candy white
# EyeWhite, snow SnowWhite/FrostLight, ice IceBlue/GlacierBlue, silver SteelLight, tag Cream.
#
# Plaza models (origin on the ground under the model's centre, front -Y = Roblox -Z, the Model's LookVector):
#   ChristmasTree    the plaza's centrepiece, 53.7 tall, 24.5 across: six scalloped fir tiers with snow on their
#                    shoulders, a short trunk on a snowy skirt, 33 red/gold/silver/ice baubles hanging under the hems, a
#                    twisted gold tinsel garland spiralling down, 51 bulbs (two Glow meshes) and a chunky 5-point star
#                    (Neon, with a Brass rim plate; both star meshes are centred on the tree's axis, so they could spin)
#                    on a stem; 12 wrapped presents round the base. Foliage above 6 studs stays within 12 studs of the
#                    centre, everything within 14 (clear of the welcome sign at 24 and the comet crater's edge at 21).
#                    Collider (measured): the needles reach 11.6 from the centre from z 6.3 up to 46, the trunk 3.5 at
#                    the ground, the presents 13.2 (up to 6.8 high). An invisible Cylinder 24 across x 46 tall keeps
#                    players out of the foliage; a second one 27 across x 7 tall if the presents should block too.
#   CandyCane        a 9.5-stud candy-cane post planted in a snow mound: red-and-white spiral stripes, its crook curling
#                    toward +X, a green ribbon bow on the shaft's front. Pairs flank each path entrance (turn the second
#                    one 180 degrees to mirror the crook).
#   PresentStackA/B/C  little stacks of 3, 4 and 5 wrapped presents (ribbons and bows) on a snow patch, 5.4-6.5 tall.
#   DecoratedPine    a 14.8-stud snowy pine (the scenery pines' faceted tiers) with baubles, a short string of bulbs (two
#                    Glow meshes) and a little Neon star with a Brass rim.
# Ribbons for the plaza models, each in the SAME frame as its target (plaza_boards.py / plaza_props.py: pivot the
# ribbon to the target model's pivot):
#   BoardRibbon      LeaderboardBoard: a red ribbon garland with gold edges swagging along the ice frame's top bar
#                    (above the text panel, which it never covers), a big bow in its middle under the crown medallion,
#                    small bows at the two top corners.
#   KioskRibbon      CodesKiosk: red-and-gold ribbon spiralling round both posts (a little bow where each ends) and a
#                    big bow on the gable's peak; the display panel stays clear.
#   ChestRibbon      DailyChestStand: a red ribbon band with gold edges round the chest body under the lock, a bow on
#                    its front; the half-open lid, the loot and the sign post stay clear.
# Plot decorations, each in the SAME frame as its plot model (plot_parts.py: pivot it to the wall/arch copy):
#   GateDecor        PlotArch: string lights in swags along the beam's plaza-facing side (Blender +Y; the arch is
#                    pivoted at the plot's front without a turn, so its +Y is the plot's +Z, toward the plaza) and down
#                    the inner edge of both posts, a wreath (holly berries, baubles, snow, a red bow, hung on a ribbon)
#                    on each post's plaza face at 12-17 studs, and a red bow on top of the lintel's snowflake medallion.
#                    Nothing enters the 44 x 20 walkway opening (checked).
#   WallLightsLong   PlotWallLong (100.4 long): string lights in swags between little gold-topped stakes every 9.7
#                    studs on the snow along the wall top (centred, since the side and back walls face both ways).
#   WallLightsShort  PlotWallShort (28.4 long): the same over the middle 13.2 studs, on the plaza side (+Y) of the wall
#                    top: one mesh serves both front walls, whose ends hold the gate's pillar on one side, and the
#                    wire passes in front of the name board's two posts.
# The Present Block:
#   PresentBow       a 9.1-stud red ribbon bow with gold edges (two big loops, two short loops, a knot, two tails lying
#                    0.1 above the block's top and curling 3 studs down over its front and back edges at y = -+8). Origin
#                    at its bottom centre: pivot it to the ice block's top centre (meshes PresentBowRed, PresentBowGold;
#                    keep the crossing ribbon Parts under 0.1 proud of the top, or lift the bow by their thickness).
#   PresentTag       a 2.6 x 1.7 cream gift tag with a gold rim, a punched eyelet and a gold string loop; origin at the
#                    string's top end, the card hanging below it, facing -Y.
#   blender -b --factory-startup --python tools/blender/christmas_decor.py [-- render] [only=ChristmasTree,CandyCane]
# Out: store-assets/christmas/<Model>.fbx, christmas_manifest.json (meshes, triangles, sizes, frames, glow colours),
# render/<Model>_*.png and render/contact_sheet.png. Exported at a tenth (EXPORT_SCALE 0.1), like the plaza and plot
# parts, so build_templates.luau's plot path (PLOT_IMPORT = 10) loads them.
import math, os, sys, json, random
import bpy, bmesh
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

if "REPO" not in globals():
    REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PLAZA_HELPERS_ONLY = True  # plaza_boards.py: load its helpers (box, lump, cone, Part, palette...) without building it
exec(open(os.path.join(REPO, "tools", "blender", "plaza_boards.py"), encoding="utf-8").read())
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
RENDER = "render" in ARGS or globals().get("RENDER", False)
ONLY = set(n for a in ARGS if a.startswith("only=") for n in a[5:].split(",") if n)
OUT = os.path.join(REPO, "store-assets", "christmas")
RENDER_DIR = os.path.join(OUT, "render")
MAX_TRIS = 10000

RED, RED_BRIGHT, GOLD, GOLD_DARK = "WarnRedDark", "WarnRed", "Gold", "Brass"
GREEN, WHITE, SNOW, FROST, CREAM = "PatchGreen", "EyeWhite", "SnowWhite", "FrostLight", "Cream"
ICE, ICE_DEEP, SILVER = "IceBlue", "GlacierBlue", "SteelLight"
WIRE = "PatchGreen"
# The Studio colour of every glow mesh (RGB), by the word before "Glow"; the swatch is only the palette fallback
GLOW = {
    "StarGlow": ((255, 205, 60), "LampYellow"),
    "BulbsWarmGlow": ((255, 226, 160), "Cream"),
    "BulbsRedGlow": ((255, 64, 64), RED_BRIGHT),
    "BulbsGoldGlow": ((255, 190, 40), "LampYellow"),
    "BulbsGreenGlow": ((70, 235, 110), "AuroraGreen"),
    "BulbsBlueGlow": ((70, 160, 255), ICE_DEEP),
}
STRING_COLOURS = ("Red", "Gold", "Green", "Blue")  # the string lights cycle through these


def glow_part(model, kind):
    return Part(model + kind, glow=True)


def glow_swatch(name):
    return next(sw for key, (rgb, sw) in GLOW.items() if name.endswith(key))


# ---------- curves, frames, tubes, bands ----------

def catmull(ctrl, per=6, closed=False):
    """A smooth Catmull-Rom curve through the control points (per samples between each pair)."""
    pts = [Vector(c) for c in ctrl]
    m = len(pts)
    out = []
    for i in range(m if closed else m - 1):
        p0 = pts[(i - 1) % m] if closed else pts[max(i - 1, 0)]
        p1, p2 = pts[i % m], pts[(i + 1) % m]
        p3 = pts[(i + 2) % m] if closed else pts[min(i + 2, m - 1)]
        for k in range(per):
            t = k / per
            out.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t))
    if not closed:
        out.append(pts[-1].copy())
    return out


def tangents(pts, closed):
    n = len(pts)
    out = []
    for i in range(n):
        a = pts[(i - 1) % n] if closed else pts[max(i - 1, 0)]
        b = pts[(i + 1) % n] if closed else pts[min(i + 1, n - 1)]
        out.append((b - a).normalized())
    return out


def band_frames(pts, thick_dir, closed):
    """(tangent, thickness axis n, width axis w) at each point; thick_dir(i, p, t) or a vector."""
    fr = []
    for i, (p, t) in enumerate(zip(pts, tangents(pts, closed))):
        d = Vector(thick_dir(i, p, t)) if callable(thick_dir) else Vector(thick_dir)
        n = d - t * d.dot(t)
        if n.length < 1e-6:
            n = t.orthogonal()
        n.normalize()
        fr.append((t, n, t.cross(n)))
    return fr


def band_profile(W, T, edge, notch):
    """A ribbon's cross-section (u across its width, v through its thickness), each strip's role (0 the ribbon's
    colour, 1 its edge colour: a stripe along each edge of both faces; the thin cut edges stay the ribbon's colour,
    so a bow loop seen end-on is a red ring) and the middle points that a notched end pulls back."""
    h = W / 2
    c = h - edge * W
    if edge > 0 and notch:
        pts = [(-h, -T / 2), (-c, -T / 2), (0, -T / 2), (c, -T / 2), (h, -T / 2), (h, T / 2), (c, T / 2), (0, T / 2), (-c, T / 2), (-h, T / 2)]
        return pts, [1, 0, 0, 1, 0, 1, 0, 0, 1, 0], (2, 7)
    if edge > 0:
        pts = [(-h, -T / 2), (-c, -T / 2), (c, -T / 2), (h, -T / 2), (h, T / 2), (c, T / 2), (-c, T / 2), (-h, T / 2)]
        return pts, [1, 0, 1, 0, 1, 0, 1, 0], ()
    if notch:
        pts = [(-h, -T / 2), (0, -T / 2), (h, -T / 2), (h, T / 2), (0, T / 2), (-h, T / 2)]
        return pts, [0] * 6, (1, 4)
    return [(-h, -T / 2), (h, -T / 2), (h, T / 2), (-h, T / 2)], [0] * 4, ()


def band(points, thick_dir, W, T, closed=False, edge=0.0, notch=0.0, taper=None):
    """A closed solid ribbon along a curve. Faces carry an int layer "sw" (0 ribbon, 1 edge) for put()."""
    pts = [Vector(p) for p in points]
    fr = band_frames(pts, thick_dir, closed)
    prof, roles, mids = band_profile(W, T, edge, notch > 0)
    bm = bmesh.new()
    sw = bm.faces.layers.int.new("sw")
    rings = []
    for i, (p, (t, n, w)) in enumerate(zip(pts, fr)):
        s = taper(i / max(1, len(pts) - 1)) if taper else 1.0
        ring = []
        for k, (u, v) in enumerate(prof):
            q = p + w * (u * s) + n * v
            if notch and not closed and i == len(pts) - 1 and k in mids:
                q -= t * notch
            ring.append(bm.verts.new(q))
        rings.append(ring)
    m = len(prof)
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for ra, rb in pairs:
        for k in range(m):
            j = (k + 1) % m
            bm.faces.new((ra[k], ra[j], rb[j], rb[k]))[sw] = roles[k]
    if not closed:  # end caps as quads across the thickness (no concave n-gons at a notched end)
        half = m // 2
        for ring in (rings[0], rings[-1]):
            lower, upper = ring[:half], ring[half:][::-1]
            for k in range(half - 1):
                bm.faces.new((lower[k], lower[k + 1], upper[k + 1], upper[k]))[sw] = 0
    return bm


def put(piece, roles, matrix=Matrix()):
    """Send a closed piece's faces to Parts by role. roles: {role: (Part, swatch)}. The normals are fixed on the
    whole closed piece first, so faces split into different meshes keep facing out."""
    piece.transform(matrix)
    bmesh.ops.recalc_face_normals(piece, faces=piece.faces[:])
    groups = {}
    for role, (part, swatch) in roles.items():
        groups.setdefault(id(part), (part, {}))[1][role] = swatch
    for part, swatches in groups.values():
        bm = piece.copy()
        layer = bm.faces.layers.int.get("sw")
        drop = [f for f in bm.faces if (f[layer] if layer else 0) not in swatches]
        if drop:
            bmesh.ops.delete(bm, geom=drop, context="FACES")
        if not bm.faces:
            bm.free()
            continue
        uv = bm.loops.layers.uv.verify()
        for f in bm.faces:
            u, v = swatch_uv(swatches[f[layer] if layer else 0])
            for loop in f.loops:
                loop[uv].uv = (u, v)
        if layer:
            bm.faces.layers.int.remove(layer)
        temp = bpy.data.meshes.new("_kit_temp")
        bm.to_mesh(temp)
        bm.free()
        part.bm.from_mesh(temp)
        bpy.data.meshes.remove(temp)
    piece.free()


def tube(points, radius, sides=4, closed=False, twist=0.0, profile=None, radii=None, plane=None, role=None):
    """A tube along a polyline: parallel-transport frames (or, for a closed planar loop, the plane's normal),
    an optional twist (radians per stud) and a star profile (radius factors round the section). role(column) puts
    each side face's role in an "sw" layer for put() (the caps take role 0)."""
    pts = [Vector(p) for p in points]
    if plane is not None:
        ab = [(n, w) for t, n, w in band_frames(pts, lambda i, p, t: Vector(plane).cross(t), closed)]
    else:
        ab = [(n, b) for t, n, b in sweep_frames(pts)]
    bm = bmesh.new()
    sw = bm.faces.layers.int.new("sw") if role else None
    rings, s = [], 0.0
    for i, p in enumerate(pts):
        if i:
            s += (pts[i] - pts[i - 1]).length
        a, b = ab[i]
        r = radii[i] if radii else radius
        ring = []
        for k in range(sides):
            ang = 2 * math.pi * k / sides + twist * s
            rk = r * (profile[k % len(profile)] if profile else 1.0)
            ring.append(bm.verts.new(p + (a * math.cos(ang) + b * math.sin(ang)) * rk))
        rings.append(ring)
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for ra, rb in pairs:
        for k in range(sides):
            j = (k + 1) % sides
            f = bm.faces.new((ra[k], ra[j], rb[j], rb[k]))
            if sw:
                f[sw] = role(k)
    if not closed:
        for ring, p in ((rings[0], pts[0]), (rings[-1], pts[-1])):
            c = bm.verts.new(p)
            for k in range(sides):
                f = bm.faces.new((ring[k], ring[(k + 1) % sides], c))
                if sw:
                    f[sw] = 0
    return bm


def ball(part, at, r, swatch, seg=8, rings=4, squash=1.0, matrix=None):
    """A low-poly ball (a lathed circle): 8 x 4 is 48 triangles, 6 x 3 is 24."""
    prof = [(0.0, -r * squash)] + [(r * math.sin(math.pi * k / rings), -r * squash * math.cos(math.pi * k / rings)) for k in range(1, rings)] + [(0.0, r * squash)]
    bm = bmesh.new()
    lathe(bm, prof, seg)
    part.take(bm, swatch, (matrix or Matrix()) @ Matrix.Translation(Vector(at)))


def bulb(glow, base, axis, length, radius, socket=None, sides=6):
    """A light bulb (a teardrop: 12 triangles) from base along axis; socket = (Part, length, radius, swatch)."""
    ax = Vector(axis).normalized()
    turn = align_z(ax)
    start = Vector(base)
    if socket:  # (a three-sided cup: 12 triangles)
        part, sl, sr, ssw = socket
        bm = bmesh.new()
        lathe(bm, [(0, 0), (sr, 0), (sr * 0.85, sl), (0, sl)], 3)
        part.take(bm, ssw, Matrix.Translation(start) @ turn)
        start = start + ax * (sl * 0.85)
    bm = bmesh.new()
    lathe(bm, [(0, 0), (radius, length * 0.4), (0, length)], sides)
    glow.take(bm, glow_swatch(glow.name), Matrix.Translation(start) @ turn)


def petal(length, height, n):
    """A bow loop's outline: pinched at the knot (0, 0), round at its tip (length, 0)."""
    out = []
    for k in range(n):
        phi = 2 * math.pi * k / n
        c = (1 - math.cos(phi)) / 2
        out.append((length * c, height / 2 * math.sin(phi) * math.sqrt(c)))
    return out


def bow_loop(roles, matrix, side, span, height, width, thick, rise, edge=0.0, samples=10, yaw=0.0, start=0.0):
    a, turn = math.radians(rise), Matrix.Rotation(math.radians(yaw), 3, "Z")
    d = turn @ Vector((side * math.cos(a), 0, math.sin(a)))
    e = turn @ Vector((-side * math.sin(a), 0, math.cos(a)))
    N = turn @ Vector((0, 1, 0))
    origin = turn @ Vector((side * start, 0, 0))
    pts = [origin + d * x + e * y for x, y in petal(span, height, samples)]
    put(band(pts, lambda i, p, t: N.cross(t), width, thick, closed=True, edge=edge), roles, matrix)


def knot(roles, matrix, width, ry, rz, thick, edge=0.0, samples=8):
    """The knot: a short band wrapped round the bow's middle (a loop round the X axis), filled with a squashed ball
    so no hole shows through it from the side."""
    pts = [Vector((0, ry * math.cos(2 * math.pi * k / samples), rz * math.sin(2 * math.pi * k / samples))) for k in range(samples)]
    put(band(pts, lambda i, p, t: Vector((1, 0, 0)).cross(t), width, thick, closed=True, edge=edge), roles, matrix)
    fill = bmesh.new()  # a ball along X (a lathe about Z, turned to lie along X), as wide as the band, its section the loop's
    lathe(fill, [(0, -0.5), (1, -0.25), (1, 0.25), (0, 0.5)], 6)
    put(fill, {0: roles[0]}, matrix @ Matrix.Rotation(math.pi / 2, 4, "Y") @ Matrix.Diagonal((rz, ry, width * 0.96, 1)))


def bow(roles, matrix, span, rise=25.0, loop_h=None, width=None, thick=None, edge=0.0, samples=10,
        tails=None, tail_edge=None, knot_roles=None, knot_samples=8):
    """A ribbon bow in its own frame: knot at the origin, loops along -+X rising `rise` degrees, their band width
    along Y (from the front, -Y, you look through each loop). tails = (length, spread, samples) hang down from the
    knot, flat against a face behind them (their thickness along Y), with notched ends."""
    H = loop_h or span * 0.62
    W = width or span * 0.42
    T = thick or W * 0.16
    for side in (-1, 1):
        bow_loop(roles, matrix, side, span, H, W, T, rise, edge, samples, start=W * 0.2)
    if tails:
        length, spread, n = tails
        for side in (-1, 1):
            ctrl = [(side * W * 0.1, 0.06, -0.05), (side * length * 0.22 * spread, 0.1, -length * 0.45), (side * length * 0.42 * spread, 0.12, -length)]
            pts = catmull(ctrl, max(2, n // 2))
            put(band(pts, (0, 1, 0), W * 0.9, T, edge=edge if tail_edge is None else tail_edge, notch=W * 0.35), roles, matrix)
    knot(knot_roles or roles, matrix, W * 0.78, W * 0.55 + T, H * 0.2 + T, T, edge=edge, samples=knot_samples)


def star_outline(R, r, points=5):
    return [((R if k % 2 == 0 else r) * math.cos(math.pi / 2 + k * math.pi / points),
             (R if k % 2 == 0 else r) * math.sin(math.pi / 2 + k * math.pi / points)) for k in range(2 * points)]


def star(R, r, depth, edge_half, inner=0.55):
    """A chunky pillowed star in the XZ plane facing -Y (and +Y): flat sides, a bevelled ring, a raised centre."""
    out = star_outline(R, r)
    bm = bmesh.new()
    ef = [bm.verts.new((x, -edge_half, z)) for x, z in out]
    eb = [bm.verts.new((x, edge_half, z)) for x, z in out]
    mf = [bm.verts.new((x * inner, -depth * 0.78, z * inner)) for x, z in out]
    mb = [bm.verts.new((x * inner, depth * 0.78, z * inner)) for x, z in out]
    cf, cb = bm.verts.new((0, -depth, 0)), bm.verts.new((0, depth, 0))
    n = len(out)
    for k in range(n):
        j = (k + 1) % n
        bm.faces.new((ef[k], ef[j], eb[j], eb[k]))
        bm.faces.new((ef[k], mf[k], mf[j], ef[j]))
        bm.faces.new((eb[j], mb[j], mb[k], eb[k]))
        bm.faces.new((mf[k], cf, mf[j]))
        bm.faces.new((mb[j], cb, mb[k]))
    return bm


def star_plate(R, r, half):
    """A flat star slab (fanned from its centre, so the concave outline triangulates cleanly)."""
    out = star_outline(R, r)
    bm = bmesh.new()
    f = [bm.verts.new((x, -half, z)) for x, z in out]
    b = [bm.verts.new((x, half, z)) for x, z in out]
    cf, cb = bm.verts.new((0, -half, 0)), bm.verts.new((0, half, 0))
    n = len(out)
    for k in range(n):
        j = (k + 1) % n
        bm.faces.new((f[k], f[j], b[j], b[k]))
        bm.faces.new((f[j], f[k], cf))
        bm.faces.new((b[k], b[j], cb))
    return bm


def swag(a, b, sag, n):
    """Points of a hanging string from a to b, sagging `sag` in the middle (a parabola)."""
    a, b = Vector(a), Vector(b)
    return [a.lerp(b, k / n) - Vector((0, 0, sag * 4 * (k / n) * (1 - k / n))) for k in range(n + 1)]


def along(pts, spacing, offset):
    """(point, tangent) every `spacing` along a polyline, starting `offset` in."""
    out, s, target = [], 0.0, offset
    for p, q in zip(pts, pts[1:]):
        seg = (q - p).length
        while seg > 1e-6 and target <= s + seg:
            u = (target - s) / seg
            out.append((p.lerp(q, u), (q - p).normalized()))
            target += spacing
        s += seg
    return out, s


def polyline_length(pts):
    return sum((q - p).length for p, q in zip(pts, pts[1:]))


def smooth(pts, passes=2):
    pts = [Vector(p) for p in pts]
    for _ in range(passes):
        pts = [pts[0]] + [(pts[i - 1] + pts[i] * 2 + pts[i + 1]) / 4 for i in range(1, len(pts) - 1)] + [pts[-1]]
    return pts


def bvh_of(objects):
    bm = bmesh.new()
    for o in objects:
        bm.from_mesh(o.data)
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    return tree


def cast(tree, origin, direction, far=200.0):
    loc, normal, index, dist = tree.ray_cast(Vector(origin), Vector(direction).normalized(), far)
    return (loc, normal) if loc is not None else (None, None)


# ---------- snowy fir tiers (the scenery pines' look, scalloped) ----------

BIG_PROFILE = [(1.0, 0.0), (0.955, 0.055), (0.78, 0.24), (0.57, 0.45), (0.35, 0.67), (0.14, 0.88)]
BIG_NOTCH = [0.13, 0.12, 0.09, 0.06, 0.035, 0.0]
SMALL_PROFILE = [(1.0, 0.0), (0.92, 0.08), (0.46, 0.54)]
SMALL_NOTCH = [0.12, 0.11, 0.05]


def tier(needles, R, z0, H, lobes, per_lobe, droop, phase, rng, profile, notch, wobble=0.02):
    """One needle tier: a cone with a scalloped hem (lobes droop at their tips, grooves run up between them) and a
    closed underside. Returns its columns [(angle, [(r, z) rim bottom .. top ring, apex])] for the snow and the
    decorations, and a copy of its bmesh for ray casts."""
    cols = lobes * per_lobe
    bm = bmesh.new()
    columns = []
    for i in range(cols):
        a = 2 * math.pi * i / cols + phase
        ph = (i % per_lobe) / per_lobe
        lobe = math.sin(math.pi * ph)
        groove = (1 - lobe) ** (1.5 if per_lobe > 2 else 1.0)
        jit = 1 + rng.uniform(-wobble, wobble)
        prof = []
        for k, ((rf, hf), nf) in enumerate(zip(profile, notch)):
            r = R * rf * (1 - nf * groove) * (jit if k < 2 else 1.0)
            z = z0 + H * hf - droop * lobe * (1.0 if k == 0 else 0.55 if k == 1 else 0.0)
            prof.append((r, z))
        prof.append((0.0, z0 + H))
        columns.append((a, prof))
    rings = []
    under = [bm.verts.new((0.3 * R * math.cos(a), 0.3 * R * math.sin(a), z0 + 0.1 * H)) for a, _ in columns]
    for k in range(len(profile)):
        rings.append([bm.verts.new((prof[k][0] * math.cos(a), prof[k][0] * math.sin(a), prof[k][1])) for a, prof in columns])
    centre, apex = bm.verts.new((0, 0, z0 + 0.13 * H)), bm.verts.new((0, 0, z0 + H))
    seq = [under] + rings
    for ra, rb in zip(seq, seq[1:]):
        for i in range(cols):
            j = (i + 1) % cols
            bm.faces.new((ra[i], ra[j], rb[j], rb[i]))
    for i in range(cols):
        j = (i + 1) % cols
        bm.faces.new((under[j], under[i], centre))
        bm.faces.new((rings[-1][i], rings[-1][j], apex))
    copy = bm.copy()
    needles.take(bm, GREEN)
    return columns, copy


def surf(prof, z):
    """The needles' radius at height z on one column's upper surface (rim top up to the apex)."""
    upper = prof[1:]
    if z <= upper[0][1]:
        return upper[0][0]
    for (r0, z0), (r1, z1) in zip(upper, upper[1:]):
        if z <= z1:
            return r0 + (r1 - r0) * (z - z0) / max(1e-6, z1 - z0)
    return 0.0


def tier_snow(snow, columns, z_low, z_top, off, drip, rng, per_lobe, cap=False, rings=5):
    """Snow resting on a tier's shoulder: a closed shell just outside the needles from a drippy lower edge (lower at
    the lobes) up to z_top (tucked under the next tier), or over the tip (cap). Returns a copy for ray casts."""
    bm = bmesh.new()
    loops = []
    for i, (a, prof) in enumerate(columns):
        ph = (i % per_lobe) / per_lobe
        ze = z_low - drip * (0.35 + 0.65 * math.sin(math.pi * ph) ** 2) * rng.uniform(0.75, 1.15)
        c, s = math.cos(a), math.sin(a)
        if rings == 3 and not cap:
            spec = [(surf(prof, ze) + off, ze), (surf(prof, z_top) + off * 0.6, z_top), (max(0.05, surf(prof, (ze + z_top) / 2) - off * 1.5), (ze + z_top) / 2)]
        elif cap:
            zm = (ze + z_top) / 2
            spec = [(max(0.05, surf(prof, ze + 0.3) - off * 1.4), ze + 0.3), (surf(prof, ze) + off, ze), (surf(prof, zm) + off, zm), (surf(prof, z_top) + off * 0.8, z_top)]
        else:
            zm = ze + (z_top - ze) * 0.45
            spec = [(max(0.05, surf(prof, ze + 0.3) - off * 1.4), ze + 0.3), (surf(prof, ze) + off, ze), (surf(prof, zm) + off, zm),
                    (surf(prof, z_top) + off * 0.6, z_top), (max(0.05, surf(prof, z_top) - off * 1.4), z_top)]
        loops.append([bm.verts.new((r * c, r * s, z)) for r, z in spec])
    n, m = len(loops), len(loops[0])
    for i in range(n):
        j = (i + 1) % n
        for k in range(m - 1 if cap else m):
            l = (k + 1) % m
            bm.faces.new((loops[i][k], loops[j][k], loops[j][l], loops[i][l]))
    if cap:
        top = bm.verts.new((0, 0, z_top + off * 1.3))
        bottom = bm.verts.new((0, 0, z_low + 0.2))
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((loops[i][-1], loops[j][-1], top))
            bm.faces.new((loops[j][0], loops[i][0], bottom))
    copy = bm.copy()
    snow.take(bm, SNOW)
    return copy


def hang_bauble(part, cap_part, column, r, swatch, cap_swatch=GOLD_DARK, seg=8, rings=4, cap=True):
    """A bauble hanging under a lobe tip: its cap tucked into the hem."""
    a, prof = column
    tip_r, tip_z = prof[0]
    c, s = math.cos(a), math.sin(a)
    cr = tip_r - 0.35 - r * 0.25
    top = tip_z - 0.1
    centre = Vector((cr * c, cr * s, top - r * 0.38 - r))
    ball(part, centre, r, swatch, seg, rings)
    if cap:
        bm = bmesh.new()
        lathe(bm, [(0, 0), (r * 0.36, 0), (r * 0.3, r * 0.55), (0, r * 0.55)], 6)
        cap_part.take(bm, cap_swatch, Matrix.Translation(centre + Vector((0, 0, r * 0.82))))
        bm = bmesh.new()  # the hook, up into the needles
        lathe(bm, [(0, 0), (r * 0.08, 0), (r * 0.08, 0.55), (0, 0.55)], 4)
        cap_part.take(bm, cap_swatch, Matrix.Translation(centre + Vector((0, 0, r * 1.3))))
    return centre


# ---------- presents ----------

def present_matrix(at, size, turn, lean, base_z):
    """The box's frame (bottom centre at its origin), tilted by lean (degrees about X, Y) and rested so its lowest
    corner sits 0.04 into whatever is under it (base_z)."""
    w, d, h = size
    m = Matrix.Translation((at[0], at[1], 0)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(lean[0]), 4, "X") @ Matrix.Rotation(math.radians(lean[1]), 4, "Y")
    lowest = min((m @ Vector((x, y, z))).z for x in (-w / 2, w / 2) for y in (-d / 2, d / 2) for z in (0, h))
    return Matrix.Translation((0, 0, base_z - lowest - 0.04)) @ m


def present(part, m, size, box_sw, ribbon_sw, with_bow=True, seg=2, bow_turn=0.0, bow_samples=8):
    """A wrapped gift: a rounded box, a ribbon cross over its top and down its sides, a two-loop bow."""
    w, d, h = size
    bm = bmesh.new()
    rounded_block(bm, (w, d, h), Matrix.Translation((0, 0, h / 2)), corner=min(0.3, w * 0.12, d * 0.12), edge=min(0.2, h * 0.1), corner_seg=seg, edge_seg=1)
    part.take(bm, box_sw, m)
    bw = min(w, d) * 0.2
    for piece in ((w + 0.07, bw, h + 0.06), (bw, d + 0.07, h + 0.06)):
        bm = bmesh.new()
        rounded_block(bm, piece, Matrix.Translation((0, 0, h / 2)), corner=0.05, edge=0.0, corner_seg=1, edge_seg=0)
        part.take(bm, ribbon_sw, m)
    if with_bow:
        span = min(w, d) * 0.4
        bow({0: (part, ribbon_sw)}, m @ Matrix.Translation((0, 0, h + 0.03 + bw * 0.14)) @ Matrix.Rotation(math.radians(bow_turn), 4, "Z"),
            span, rise=34, loop_h=span * 0.74, width=bw * 1.1, thick=bw * 0.14, samples=bow_samples, knot_samples=6)
    return m @ Vector((0, 0, h))


# ---------- the plaza's tree ----------

TREE_TIERS = [  # (rim radius, rim height, height to its tip, lobes)
    (11.4, 7.0, 13.4, 15), (10.3, 13.2, 12.4, 14), (9.0, 19.2, 11.4, 13),
    (7.5, 25.0, 10.4, 11), (5.9, 30.5, 9.4, 9), (4.1, 35.6, 10.4, 8)]
TREE_GIFTS = [  # (angle, distance, size, turn, lean, box, ribbon, sits on, bow)
    (-90, 7.4, (4.6, 4.2, 3.6), 6, (0, 0), RED, GOLD, None, False),
    (-90, 7.5, (2.8, 2.6, 2.2), 30, (0, 5), GOLD, RED, 0, True),
    (-62, 11.7, (2.0, 2.0, 1.8), -24, (7, 0), WHITE, RED, None, True),
    (-122, 11.3, (2.6, 2.4, 2.1), 18, (0, -6), ICE, WHITE, None, True),
    (28, 6.6, (3.2, 3.2, 4.8), -12, (0, 0), GREEN, RED, None, True),
    (52, 10.4, (4.0, 3.4, 1.7), 38, (0, 0), ICE, GOLD, None, False),
    (52, 10.4, (1.9, 1.8, 1.7), 16, (0, 6), RED, WHITE, 5, True),
    (148, 7.6, (3.8, 3.4, 3.0), 24, (0, 0), WHITE, RED, None, False),
    (148, 7.6, (2.8, 2.4, 1.5), -14, (5, 0), RED, GOLD, 7, True),
    (172, 11.8, (1.7, 1.7, 1.7), 30, (0, 0), GOLD, RED, None, True),
    (-158, 9.6, (2.5, 2.4, 2.0), 8, (0, 0), GREEN, GOLD, None, True),
    (98, 10.6, (3.0, 2.6, 2.5), -26, (0, 0), RED, GOLD, None, True),
]


def christmas_tree(seed):
    rng = random.Random(seed)
    name = "ChristmasTree"
    needles, snow, trunk = Part(name + "Needles"), Part(name + "Snow"), Part(name + "Trunk")
    baubles, garland, presents = Part(name + "Baubles"), Part(name + "Garland"), Part(name + "Presents")
    star_rim, star_glow = Part(name + "Star"), glow_part(name, "StarGlow")
    warm, redg = glow_part(name, "BulbsWarmGlow"), glow_part(name, "BulbsRedGlow")
    per_lobe = 4
    tiers = []
    for k, (R, z0, H, lobes) in enumerate(TREE_TIERS):
        columns, copy = tier(needles, R, z0, H, lobes, per_lobe, droop=0.55 + 0.012 * R, phase=k * 0.37, rng=rng, profile=BIG_PROFILE, notch=BIG_NOTCH)
        tiers.append({"R": R, "z0": z0, "H": H, "columns": columns, "needles": copy})
    # snow on each tier's shoulder, up under the next tier's hem (the top tier: a cap over its tip)
    for k, t in enumerate(tiers):
        if k + 1 < len(tiers):
            z_next = tiers[k + 1]["z0"]
            z_low = z_next - 0.36 * (z_next - t["z0"])
            t["snow"] = tier_snow(snow, t["columns"], z_low, z_next + 0.2, 0.3, 0.9, rng, per_lobe)
            t["band"] = (t["z0"] + 0.06 * t["H"], z_low - 0.9)
        else:
            z_low = t["z0"] + 0.52 * t["H"]
            t["snow"] = tier_snow(snow, t["columns"], z_low, t["z0"] + t["H"] - 0.45, 0.3, 0.8, rng, per_lobe, cap=True)
            t["band"] = (t["z0"] + 0.06 * t["H"], z_low - 0.8)
        bm = t["needles"]
        tmp = bpy.data.meshes.new("_tier")
        t["snow"].to_mesh(tmp)
        bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
        t["snow"].free()
        t["bvh"] = BVHTree.FromBMesh(bm)
        bm.free()

    # the trunk on a snowy skirt; root lumps at its foot
    bm = bmesh.new()
    lathe(bm, [(0, 0), (3.0, 0), (2.65, 0.5), (2.35, 1.8), (2.2, 5.0), (2.0, 10.5), (0, 10.5)], 12)
    trunk.take(bm, "Pine", Matrix.Rotation(0.2, 4, "Z"))
    for k in range(5):
        a = 2 * math.pi * k / 5 + 0.4
        lump(trunk, (2.6 * math.cos(a), 2.6 * math.sin(a), 0.35), (1.0, 0.8, 0.55), "PineDark", rot=a, floor=0.0)
    for z in (2.6, 5.6):  # bark bands
        ring = bmesh.new()
        torus(ring, Matrix.Translation((0, 0, z)), 2.18, 0.2, 12, 4)
        trunk.take(ring, "PineDark")
    skirt = bmesh.new()  # a low snow disc with a scalloped edge
    SKIRT, n = 10.2, 48
    def skirt_r(a, f=1.0):
        return SKIRT * f * (1 - 0.05 * (1 - abs(math.sin(5 * a))))
    rings_ = []
    for rf, z in ((0.0, 0.5), (0.75, 0.46), (0.97, 0.3), (1.0, 0.06), (0.97, -0.06)):
        if rf == 0:
            rings_.append([skirt.verts.new((0, 0, z))])
        else:
            rings_.append([skirt.verts.new((skirt_r(2 * math.pi * i / n, rf) * math.cos(2 * math.pi * i / n), skirt_r(2 * math.pi * i / n, rf) * math.sin(2 * math.pi * i / n), z)) for i in range(n)])
    bottom = skirt.verts.new((0, 0, -0.06))
    for i in range(n):
        j = (i + 1) % n
        skirt.faces.new((rings_[0][0], rings_[1][i], rings_[1][j]))
        for ra, rb in zip(rings_[1:], rings_[2:]):
            skirt.faces.new((ra[i], rb[i], rb[j], ra[j]))
        skirt.faces.new((rings_[-1][j], rings_[-1][i], bottom))
    snow.take(skirt, SNOW)

    def skirt_top(dist):
        if dist < 0.75 * SKIRT:
            return 0.46
        if dist < 0.97 * SKIRT:
            return 0.46 - (dist - 0.75 * SKIRT) / (0.22 * SKIRT) * 0.16
        return max(0.0, 0.3 - (dist - 0.97 * SKIRT) / (0.03 * SKIRT) * 0.24)

    # the garland: one twisted gold tinsel arc per tier, each continuing where the last went under a hem
    theta = math.radians(-35)
    sweep_ang = math.radians(200)
    garland_pts = []
    for k in range(len(tiers) - 1, -1, -1):
        t = tiers[k]
        z_hi = tiers[k + 1]["z0"] - 0.35 if k + 1 < len(tiers) else t["z0"] + t["H"] - 1.0  # (the top one starts at the star's stem)
        z_lo = t["z0"] - 0.25
        steps = int((sweep_ang * t["R"] * 0.75 + (z_hi - z_lo)) / 0.75)
        pts = []
        for s in range(steps + 1):
            u = s / steps
            th = theta - sweep_ang * u
            z = z_hi + (z_lo - z_hi) * u
            d = Vector((math.cos(th), math.sin(th), 0))
            loc, nrm = cast(t["bvh"], d * (t["R"] + 4) + Vector((0, 0, z)), -d)
            if loc is not None:
                pts.append(loc + d * 0.42)
        theta -= sweep_ang
        pts = smooth(pts, 2)
        garland_pts.extend(pts)
        garland.take(tube(pts, 0.68, sides=6, twist=2.2, profile=[1.0, 0.58]), GOLD)
    # baubles under every other lobe tip, the colours taking turns
    colours = [RED, GOLD, SILVER, RED, ICE, GOLD, SILVER, ICE_DEEP]
    sizes = [1.1, 1.0, 0.92, 0.84, 0.74, 0.62]
    count = 0
    for k, t in enumerate(tiers):
        lobes = TREE_TIERS[k][3]
        for j in range(0, lobes - (lobes % 2), 2):
            column = t["columns"][j * per_lobe + per_lobe // 2]
            hang_bauble(baubles, baubles, column, sizes[k], colours[(count + k) % len(colours)], seg=10, rings=5)
            count += 1
    # bulbs nestled in the grooves between lobes, on the green below the snow, warm and red by turns
    lit = 0
    for k, t in enumerate(tiers):
        lo, hi = t["band"]
        cols = t["columns"]
        for j, (a, prof) in enumerate(cols[::per_lobe]):
            for frac in ((0.28,) if j % 2 else (0.62,)):
                z = lo + (hi - lo) * frac
                d = Vector((math.cos(a), math.sin(a), 0))
                loc, nrm = cast(t["bvh"], d * (t["R"] + 4) + Vector((0, 0, z)), -d)
                if loc is None or min((loc - g).length for g in garland_pts) < 1.5:
                    continue
                axis = (nrm.normalized() + Vector((0, 0, -0.25))).normalized()
                bulb(warm if lit % 2 == 0 else redg, loc - axis * 0.3, axis, 1.6, 0.55)
                lit += 1
    # the star on a stem over the top tier (the stem is in the baubles' mesh, so both star meshes are centred on
    # the tree's axis and could spin about it)
    top = TREE_TIERS[-1][1] + TREE_TIERS[-1][2]
    sc = Vector((0, 0, top + 3.2))
    stem = bmesh.new()
    lathe(stem, [(0, 0), (0.45, 0), (0.34, 2.75), (0.55, 2.95), (0.55, 3.35), (0, 3.35)], 8)
    baubles.take(stem, GOLD_DARK, Matrix.Translation((0, 0, top - 1.2)))
    star_glow.take(star(3.9, 1.75, 1.3, 0.48), glow_swatch(star_glow.name), Matrix.Translation(sc))
    star_rim.take(star_plate(4.45, 2.05, 0.32), GOLD_DARK, Matrix.Translation(sc))

    # the presents piled round the base, on the skirt or the ground
    tops = {}
    for index, (ang, dist, size, turn, lean, box_sw, rib_sw, on, with_bow) in enumerate(TREE_GIFTS):
        at = (dist * math.cos(math.radians(ang)), dist * math.sin(math.radians(ang)))
        if on is None:
            reach = dist + max(size[0], size[1]) * 0.6
            base = skirt_top(reach)
        else:
            base = tops[on]
        m = present_matrix(at, size, turn, lean, base)
        top_pt = present(presents, m, size, box_sw, rib_sw, with_bow, seg=2, bow_turn=rng.uniform(-20, 20))
        tops[index] = top_pt.z
    print("tree: %d baubles, %d bulbs" % (count, lit))
    return [needles, snow, trunk, baubles, garland, presents, star_rim, star_glow, warm, redg]


# ---------- the little plaza props ----------

def candy_cane(seed):
    rng = random.Random(seed)
    name = "CandyCane"
    stick, bow_part, snow = Part(name + "Stick"), Part(name + "Bow"), Part(name + "Snow")
    R, CR, CZ = 0.56, 1.3, 7.15  # tube radius, crook radius, the crook's centre height
    pts = [Vector((0, 0, z)) for z in [-0.5 + k * (CZ + 0.5) / 19 for k in range(20)]]
    for k in range(1, 17):
        a = math.pi - math.pi * k / 16
        pts.append(Vector((CR + CR * math.cos(a), 0, CZ + CR * math.sin(a))))
    for k in range(1, 4):
        pts.append(Vector((2 * CR + 0.02 * k, 0, CZ - 0.27 * k)))
    # a rounded end on the crook: two smaller rings past its last point
    radii = [R] * len(pts)
    for frac in (0.8, 0.45):
        pts.append(pts[-1] + Vector((0, 0, -R * 0.32)))
        radii.append(R * frac)
    # the side faces in stripes: the columns take red and white by turns, and the twist spirals them
    bm = tube(pts, R, sides=8, twist=2 * math.pi / 6.2, radii=radii, role=lambda k: k % 2)
    put(bm, {0: (stick, RED), 1: (stick, WHITE)})
    # the green bow: a band round the shaft and a bow on its front
    z = 5.6
    ring_pts = [Vector((math.cos(2 * math.pi * k / 10) * (R + 0.07), math.sin(2 * math.pi * k / 10) * (R + 0.07), z)) for k in range(10)]
    put(band(ring_pts, lambda i, p, t: Vector((p.x, p.y, 0)), 0.42, 0.12, closed=True), {0: (bow_part, GREEN)})
    bow({0: (bow_part, GREEN)}, Matrix.Translation((0, -(R + 0.3), z)), 0.95, rise=22, loop_h=0.7, width=0.42, thick=0.1, samples=8, tails=(1.25, 1.0, 4), knot_samples=6)
    # the snow mound it is planted in
    lump(snow, (0, 0, 0.0), (1.9, 1.75, 1.2), subdivisions=2, floor=0.0)
    lump(snow, (1.25, -0.8, 0.0), (1.0, 0.85, 0.6), subdivisions=1, floor=0.0, rot=0.5)
    lump(snow, (-1.15, 0.9, 0.0), (0.9, 0.8, 0.5), subdivisions=1, floor=0.0, rot=1.3)
    return [stick, bow_part, snow]


def snow_patch(part, radius, rng, lumps=2):
    bm = bmesh.new()
    lathe(bm, [(0, -0.05), (radius * 0.97, -0.05), (radius, 0.06), (radius * 0.82, 0.24), (0, 0.27)], 12)
    part.take(bm, SNOW, Matrix.Rotation(rng.uniform(0, 1), 4, "Z") @ Matrix.Diagonal((1.0, 0.82, 1.0, 1.0)))
    for k in range(lumps):
        a = rng.uniform(0, 2 * math.pi)
        lump(part, (radius * 0.85 * math.cos(a), radius * 0.7 * math.sin(a), 0.0), (0.8, 0.6, 0.38), subdivisions=1, floor=0.0, rot=a)


STACKS = {  # (x, y, size, turn, lean, box, ribbon, sits on, bow, box corner segments)
    "PresentStackA": [((-0.3, 0.2), (3.4, 3.1, 2.6), 6, (0, 0), RED, GOLD, None, False, 2),
                      ((-0.2, 0.3), (2.4, 2.2, 1.8), 24, (0, 4), GREEN, RED, 0, True, 2),
                      ((2.15, -1.6), (1.6, 1.6, 1.5), -18, (0, 0), WHITE, RED, None, True, 1)],
    "PresentStackB": [((0.2, 0.3), (2.6, 2.6, 3.4), -8, (0, 0), ICE, WHITE, None, False, 2),
                      ((0.2, 0.35), (2.0, 1.8, 1.45), 28, (0, -5), GOLD, RED, 0, True, 2),
                      ((-2.45, -0.5), (2.9, 2.4, 1.4), 14, (0, 0), RED, WHITE, None, False, 1),
                      ((-2.4, -0.5), (1.4, 1.4, 1.3), -20, (4, 0), GREEN, GOLD, 2, True, 1)],
    "PresentStackC": [((-1.35, 0.4), (2.6, 2.6, 2.6), 4, (0, 0), WHITE, RED, None, False, 1),
                      ((1.45, 0.3), (2.5, 2.3, 2.0), -6, (0, 0), RED, GOLD, None, False, 1),
                      ((0.1, 0.4), (3.2, 2.2, 1.6), 3, (0, -11), GOLD, RED, 0, False, 1),
                      ((0.05, 0.4), (1.6, 1.5, 1.4), 22, (0, 0), GREEN, RED, 2, True, 1),
                      ((0.9, -2.1), (1.5, 1.4, 1.2), -28, (0, 0), ICE, WHITE, None, True, 1)],
}


def present_stack(name, seed):
    rng = random.Random(seed)
    gifts, snow = Part(name + "Gifts"), Part(name + "Snow")
    snow_patch(snow, 3.6, rng)
    tops = {}
    for index, (at, size, turn, lean, box_sw, rib_sw, on, with_bow, seg) in enumerate(STACKS[name]):
        base = 0.22 if on is None else tops[on]
        m = present_matrix(at, size, turn, lean, base)
        tops[index] = present(gifts, m, size, box_sw, rib_sw, with_bow, seg=seg, bow_turn=rng.uniform(-25, 25), bow_samples=7).z
    return [gifts, snow]


DECO_TIERS = [(4.6, 2.7, 4.9, 6), (3.7, 5.3, 4.3, 6), (2.8, 7.5, 3.8, 5), (1.9, 9.5, 3.4, 5)]


def decorated_pine(seed):
    rng = random.Random(seed)
    name = "DecoratedPine"
    needles, snow, trunk, baubles = Part(name + "Needles"), Part(name + "Snow"), Part(name + "Trunk"), Part(name + "Baubles")
    wire, star_rim, star_glow = Part(name + "Wire"), Part(name + "Star"), glow_part(name, "StarGlow")
    warm, redg = glow_part(name, "BulbsWarmGlow"), glow_part(name, "BulbsRedGlow")
    tiers = []
    for k, (R, z0, H, lobes) in enumerate(DECO_TIERS):
        columns, copy = tier(needles, R, z0, H, lobes, 2, droop=0.32, phase=k * 0.45, rng=rng, profile=SMALL_PROFILE, notch=SMALL_NOTCH, wobble=0.04)
        tiers.append({"R": R, "z0": z0, "H": H, "columns": columns, "needles": copy})
    for k, t in enumerate(tiers):
        if k + 1 < len(tiers):
            z_next = tiers[k + 1]["z0"]
            cp = tier_snow(snow, t["columns"], z_next - 0.4 * (z_next - t["z0"]), z_next + 0.12, 0.14, 0.35, rng, 2, rings=3)
        else:
            cp = tier_snow(snow, t["columns"], t["z0"] + 0.5 * t["H"], t["z0"] + t["H"] - 0.3, 0.14, 0.3, rng, 2, cap=True)
        tmp = bpy.data.meshes.new("_tier")
        cp.to_mesh(tmp)
        t["needles"].from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
        cp.free()
        t["bvh"] = BVHTree.FromBMesh(t["needles"])
        t["needles"].free()
    bm = bmesh.new()
    lathe(bm, [(0, 0), (0.7, 0), (0.5, 0.45), (0.42, 3.6), (0, 3.6)], 7)
    trunk.take(bm, "PineDark")
    snow_patch(snow, 2.6, rng, lumps=0)
    # baubles under every other lobe tip
    colours = [RED, GOLD, SILVER, RED, ICE, GOLD]
    count = 0
    for k, t in enumerate(tiers[:3]):
        lobes = DECO_TIERS[k][3]
        for j in range(0, lobes - (lobes % 2), 2):
            hang_bauble(baubles, baubles, t["columns"][j * 2 + 1], (0.44, 0.39, 0.34)[k], colours[count % len(colours)], seg=6, rings=3, cap=False)
            count += 1
    # a short string of bulbs: one wire arc across each of the lower three tiers
    theta, lit = math.radians(-60), 0
    for k in (2, 1, 0):
        t = tiers[k]
        z_hi, z_lo = tiers[k + 1]["z0"] - 0.25, t["z0"] + 0.3
        pts = []
        for s in range(8):
            u = s / 7
            th = theta - math.radians(170) * u
            d = Vector((math.cos(th), math.sin(th), 0))
            loc, nrm = cast(t["bvh"], d * (t["R"] + 3) + Vector((0, 0, z_hi + (z_lo - z_hi) * u)), -d)
            if loc is not None:
                pts.append(loc + d * 0.05)
        theta -= math.radians(170)
        wire.take(tube(pts, 0.06, sides=4), WIRE)
        for p, tg in along(pts, 1.6, 0.7)[0]:
            out = Vector((p.x, p.y, 0)).normalized()
            bulb(warm if lit % 2 == 0 else redg, p, (out * 0.8 + Vector((0, 0, -0.6))).normalized(), 0.62, 0.21)
            lit += 1
    top = DECO_TIERS[-1][1] + DECO_TIERS[-1][2]
    sc = Vector((0, 0, top + 0.72))
    star_glow.take(star(0.95, 0.43, 0.3, 0.12), glow_swatch(star_glow.name), Matrix.Translation(sc))
    star_rim.take(star_plate(1.1, 0.52, 0.08), GOLD_DARK, Matrix.Translation(sc))
    print("pine: %d baubles, %d bulbs" % (count, lit))
    return [needles, snow, trunk, baubles, wire, star_rim, star_glow, warm, redg]


# ---------- ribbons for the plaza models (in their frames) ----------

def board_ribbon(target):
    """LeaderboardBoard (plaza_boards.py): swags along the ice frame's top bar (z 21.45-22.95, above the panel)."""
    name = "BoardRibbon"
    rib, bows = Part(name + "Garland"), Part(name + "Bows")
    roles = {0: (rib, RED), 1: (rib, GOLD)}
    tree = bvh_of(target)
    bar_lo, bar_hi = TOP + LIP, TOP + LIP + FRAME + 0.1
    front = min(cast(tree, (x, -10, (bar_lo + bar_hi) / 2), (0, 1, 0))[0].y for x in [k * 0.25 - 7.5 for k in range(61)])
    W, T = 0.84, 0.12
    y = front - T / 2 - 0.03
    zs = 22.6
    anchors = [-8.25, -4.75, -1.5, 1.5, 4.75, 8.25]
    for a, b in zip(anchors, anchors[1:]):
        if a < 0 < b:
            continue  # the middle: the big bow
        pts = swag((a, y, zs), (b, y, zs), 0.4, 10)
        put(band(pts, (0, 1, 0), W, T, edge=0.15), roles)
    for x in (-4.75, 4.75):  # gold pins where the swags meet
        ball(bows, (x, y - 0.12, zs + 0.02), 0.28, GOLD, seg=6, rings=3, squash=0.7)
    # the big bow in the middle, under the crown medallion; short tails splaying along the bar
    bow({0: (bows, RED), 1: (bows, GOLD)}, Matrix.Translation((0, y - 0.55, 22.3)), 2.35, rise=17, loop_h=1.45,
        width=1.05, thick=0.24, edge=0.14, samples=14, tails=None)
    for side in (-1, 1):
        pts = catmull([(side * 0.25, y - 0.42, 22.12), (side * 1.0, y - 0.36, 21.8), (side * 2.0, y - 0.3, 21.66)], 3)
        put(band(pts, (0, 1, 0), 0.78, 0.12, edge=0.15, notch=0.28), {0: (bows, RED), 1: (bows, GOLD)})
    # small bows at the top corners, their tails outside the panel
    for side in (-1, 1):
        bow({0: (bows, RED)}, Matrix.Translation((side * 8.25, y - 0.32, 22.62)), 0.85, rise=24, loop_h=0.6, width=0.44, thick=0.1,
            samples=8, tails=(1.0, 1.6 * side * side, 4), knot_roles={0: (bows, GOLD)}, knot_samples=6)
    return [rib, bows]


def kiosk_ribbon(target):
    """CodesKiosk (plaza_props.py): ribbon spiralling round both posts (x = -+7.25), a bow on the gable's peak."""
    name = "KioskRibbon"
    rib, bows = Part(name + "Spiral"), Part(name + "Bows")
    roles = {0: (rib, RED), 1: (rib, GOLD)}
    PX, PY = 7.25, 0.05
    z0, z1, turns = 1.15, 9.75, 3
    for side in (-1, 1):
        axis = Vector((side * PX, PY, 0))
        n = int(turns * 10)
        pts = []
        for k in range(n + 1):
            u = k / n
            a = -math.pi / 2 + side * 2 * math.pi * turns * u  # both start and end at the post's front, mirrored
            z = z0 + (z1 - z0) * u
            r = 0.87 + 0.13 * max(math.exp(-((z - 4.39) / 0.45) ** 2), math.exp(-((z - 9.58) / 0.45) ** 2))  # over the bark bands
            pts.append(axis + Vector((r * math.cos(a), r * math.sin(a), z)))
        put(band(pts, lambda i, p, t, axis=axis: Vector((p.x - axis.x, p.y - axis.y, 0)), 0.68, 0.09, edge=0.16), roles)
        # a little bow on the post's front where the ribbon ends (below the golden ticket in the frame's corner)
        bow({0: (bows, RED)}, Matrix.Translation((side * PX, PY - 1.02, z1 + 0.05)), 0.8, rise=22, loop_h=0.58,
            width=0.44, thick=0.08, samples=8, tails=(0.9, 1.2, 4), knot_roles={0: (bows, GOLD)}, knot_samples=6)
    # the big bow on the gable's peak, in front of the ridge beam's end; its tails run down the roof's front edges
    peak = Vector((0, -2.62, 14.6))
    bow({0: (bows, RED), 1: (bows, GOLD)}, Matrix.Translation(peak), 1.6, rise=12, loop_h=1.05, width=0.66, thick=0.19, edge=0.15, samples=12)
    slope = math.atan2(14.1 - 11.2, 8.2)
    for side in (-1, 1):
        d = Vector((side * math.cos(slope), 0, -math.sin(slope)))
        start = peak + Vector((side * 0.2, 0.08, -0.15))
        pts = catmull([start, start + d * 1.2 + Vector((0, 0.3, -0.18)), start + d * 2.5 + Vector((0, 0.38, -0.32))], 3)
        put(band(pts, (0, 1, 0), 0.58, 0.11, edge=0.17, notch=0.22), {0: (bows, RED), 1: (bows, GOLD)})
    return [rib, bows]


def chest_ribbon(target):
    """DailyChestStand (plaza_props.py): a band round the chest body (W 5, D 3.4, z 1.2-3.7) under the lock."""
    name = "ChestRibbon"
    rib = Part(name + "Ribbon")
    roles = {0: (rib, RED), 1: (rib, GOLD)}
    T, W, zc = 0.1, 0.66, 1.84
    ax, ay, cr = 2.575 + T / 2 + 0.03, 1.79 + T / 2 + 0.03, 0.2
    pts = []
    for cx, cy, a0 in ((ax - cr, ay - cr, 0), (-(ax - cr), ay - cr, 90), (-(ax - cr), -(ay - cr), 180), (ax - cr, -(ay - cr), 270)):
        for k in range(5):
            a = math.radians(a0 + 90 * k / 4)
            pts.append(Vector((cx + cr * math.cos(a), cy + cr * math.sin(a), zc)))
    # long sides need a few more points so the frames stay put
    dense = []
    for p, q in zip(pts, pts[1:] + pts[:1]):
        dense.append(p)
        seg = (q - p).length
        for k in range(1, int(seg / 1.3) + 1):
            dense.append(p.lerp(q, k / (int(seg / 1.3) + 1)))
    put(band(dense, lambda i, p, t: t.cross(Vector((0, 0, 1))), W, T, closed=True, edge=0.17), roles)
    # the bow on the front, below the lock; tails falling onto the plinth's top (z 1.2) and out over it a little
    fy = -ay - T / 2
    bow(roles, Matrix.Translation((0, fy - 0.34, zc + 0.02)), 1.25, rise=18, loop_h=0.85, width=0.64, thick=0.17, edge=0.15, samples=12)
    for side in (-1, 1):
        pts = catmull([(side * 0.18, fy - 0.28, zc - 0.1), (side * 0.42, fy - 0.3, 1.45), (side * 0.58, fy - 0.42, 1.27), (side * 0.66, fy - 0.85, 1.26)], 3)
        put(band(pts, lambda i, p, t: Vector((1, 0, 0)).cross(t), 0.56, 0.09, edge=0.17, notch=0.2), roles)
    return [rib]


# ---------- plot decorations (in the plot parts' frames) ----------

def string_lights(model, wire, glows, pts_list, bulb_spacing, axis_fn, skip=None, size=(0.62, 0.24), socket=(0.24, 0.1)):
    """Wires along each polyline and bulbs every `bulb_spacing`, the colours cycling Red, Gold, Green, Blue."""
    count = 0
    for pts in pts_list:
        wire.take(tube(pts, 0.065, sides=4), WIRE)
        L = polyline_length(pts)
        n = max(1, int(round(L / bulb_spacing)))
        spacing = L / n
        for p, t in along(pts, spacing, spacing / 2)[0]:
            if skip and skip(p):
                continue
            axis = axis_fn(p, t)
            bulb(glows[count % 4], p, axis, size[0], size[1], socket=(wire, socket[0], socket[1], WIRE))
            count += 1
    return count


def stake(part, base, height, swatch="PineDark"):
    bm = bmesh.new()
    lathe(bm, [(0, 0), (0.15, 0), (0.12, height), (0, height)], 6)
    part.take(bm, swatch, Matrix.Translation(Vector(base)))
    ball(part, Vector(base) + Vector((0, 0, height + 0.12)), 0.21, GOLD, seg=6, rings=3)


def wall_lights(name, target, xs, y):
    """String lights along a wall's top: stakes standing in its snow (ray cast onto the real wall), the wire in swags."""
    wire = Part(name + "Wire")
    glows = [glow_part(name, "Bulbs%sGlow" % c) for c in STRING_COLOURS]
    tree = bvh_of(target)

    def surface(x, yy=y):
        loc, _ = cast(tree, (x, yy, 20), (0, 0, -1))
        return loc.z

    def top_near(x0, x1):
        return max(surface(x0 + (x1 - x0) * k / 20, yy) for k in range(21) for yy in (y - 0.3, y, y + 0.3))

    H, SAG = 1.95, 0.6
    attach = []
    for x in xs:
        z = surface(x)
        stake(wire, (x, y, z - 0.3), H + 0.3)
        attach.append(Vector((x, y, z + H - 0.08)))
    strands = [swag(a, b, SAG, 8) for a, b in zip(attach, attach[1:])]
    count = string_lights(name, wire, glows, strands, 2.45, lambda p, t: (0, 0, -1), size=(0.72, 0.28))
    # every bulb must hang clear of the snow under it (socket and bulb hang 0.92 below the wire)
    low = []
    for o_pts in strands:
        for p, t in along(o_pts, 0.5, 0.0)[0]:
            gap = p.z - 0.92 - top_near(p.x - 0.3, p.x + 0.3)
            low.append(gap)
    print(name, "bulbs", count, "lowest bulb clearance %.2f" % min(low))
    CLEARANCE[name] = min(low)
    return [wire] + glows, min(low)


CLEARANCE = {}


def gate_decor(target):
    """PlotArch (plot_parts.py): lights along the beam's plaza face (+Y) and down the posts' inner edges, a wreath
    on each post. The walkway (|x| < 22, z < 20) stays empty."""
    name = "GateDecor"
    wire, wreaths = Part(name + "Wire"), Part(name + "Wreaths")
    glows = [glow_part(name, "Bulbs%sGlow" % c) for c in STRING_COLOURS]
    tree = bvh_of(target)
    rng = random.Random(5)

    def face_y(x, z):  # the plaza-facing surface (a ray that slips between two ice blocks tries just above and below)
        hits = [loc.y for loc, _ in (cast(tree, (x, 30, zz), (0, -1, 0)) for zz in (z, z + 0.2, z - 0.2)) if loc is not None]
        return max(hits) if hits else None

    ZA, SAG = 22.75, 0.95
    xs = [3.75, 8.45, 13.15, 17.85, 22.55]
    wreath_c = {}
    strands = []
    for side in (-1, 1):
        beam_y = max(face_y(side * x, z) for x in xs for z in (ZA, ZA - 1.0)) + 0.09
        anchors = [Vector((side * x, beam_y, ZA)) for x in xs]
        for a, b in zip(anchors, anchors[1:]):
            strands.append(swag(a, b, SAG, 8))
        for a in anchors:
            ball(wire, a + Vector((0, 0.06, 0.05)), 0.2, GOLD, seg=6, rings=3)
        # down the post's inner edge, following its face (over its ledges and snow)
        x = side * 22.55
        down = []
        z = ZA
        while z > 0.95:
            yy = face_y(x, z)
            down.append(Vector((x, yy + 0.08, z)))
            z -= 0.6
        strands.append(smooth(down, 1))
        # the wreath: in front of the post's face, clear of the wire behind it
        cx, cz = side * 25.25, 14.6
        back = max(face_y(cx + dx, cz + dz) or 0 for dx in [k * 0.5 - 3 for k in range(13)] for dz in [k * 0.5 - 3 for k in range(13)] if dx * dx + dz * dz < 9.6)
        wreath_c[side] = Vector((cx, back + 0.08 + 0.065 + 0.05 + 0.92, cz))  # its back clear of the wire behind it

    def hidden(p):  # bulbs behind a wreath are left out
        return any((Vector((p.x, 0, p.z)) - Vector((c.x, 0, c.z))).length < 3.35 for c in wreath_c.values())

    def axis(p, t):
        if abs(t.z) > 0.7:  # down a post: out and down
            return (0, 0.75, -0.66)
        return (0, 0.28, -1)

    count = string_lights(name, wire, glows, strands, 2.45, axis, skip=hidden, size=(0.78, 0.3))
    # wreaths (their front, +Y, faces the plaza): a twisted evergreen ring, holly berries, gold baubles, snow on top,
    # a red bow at the bottom, hung on a red ribbon from a gold tack
    face = Matrix.Rotation(math.pi, 4, "Z")  # turns a bow's front (-Y) to +Y
    for side, c in wreath_c.items():
        RW, rw, n = 2.1, 0.8, 28
        pts = [c + Vector((RW * math.cos(2 * math.pi * k / n), 0, RW * math.sin(2 * math.pi * k / n))) for k in range(n)]
        radii = [rw * (1 + 0.1 * math.cos(7 * 2 * math.pi * k / n + 0.5) + rng.uniform(-0.03, 0.03)) for k in range(n)]
        wreaths.take(tube(pts, rw, sides=6, closed=True, radii=radii, plane=(0, 1, 0), twist=1.6, profile=[1.0, 0.7]), GREEN)
        front = rw * 0.72
        for a_deg in (35, 145):
            a = math.radians(a_deg)
            base = c + Vector((RW * math.cos(a), front, RW * math.sin(a)))
            for dx, dz in ((0, 0), (0.42, 0.16), (0.1, -0.4)):
                ball(wreaths, base + Vector((dx * (1 if a_deg < 90 else -1), 0.05, dz)), 0.27, RED_BRIGHT, seg=6, rings=3)
        for a_deg, sw in ((200, GOLD), (338, SILVER), (250, GOLD)):
            a = math.radians(a_deg)
            ball(wreaths, c + Vector((RW * math.cos(a), front, RW * math.sin(a))), 0.34, sw, seg=6, rings=3)
        lump(wreaths, c + Vector((0.2, 0.1, RW + rw * 0.62)), (1.0, rw * 0.85, 0.42), SNOW)
        bow({0: (wreaths, RED)}, Matrix.Translation(c + Vector((0, rw + 0.22, -RW - 0.1))) @ face, 1.15, rise=20, loop_h=0.85, width=0.55,
            thick=0.12, samples=9, tails=(1.5, 1.2, 4), knot_samples=6)
        # the hanger: a ribbon from the wreath's top, behind its snow, up to a gold tack on the post
        tack = Vector((c.x - 0.25, face_y(c.x - 0.25, c.z + RW + 1.7) + 0.1, c.z + RW + 1.7))
        pts = [c + Vector((-0.25, 0.0, RW + rw * 0.4)), tack + Vector((0, 0.06, 0))]
        put(band(catmull(pts, 2), (0, 1, 0), 0.42, 0.1), {0: (wreaths, RED)})
        ball(wreaths, tack + Vector((0, 0.12, 0)), 0.24, GOLD, seg=6, rings=3, squash=0.7)
    # a red bow (gold knot) tied at the top of the lintel's snowflake medallion, the beam's centre
    mz = 26.75
    my = face_y(0, mz)
    bow({0: (wreaths, RED)}, Matrix.Translation((0, my + 0.32, mz)) @ face, 1.55, rise=14, loop_h=1.0, width=0.6, thick=0.16,
        samples=10, tails=(1.6, 1.1, 4), knot_roles={0: (wreaths, GOLD)}, knot_samples=8)
    print(name, "bulbs", count)
    return [wire, wreaths] + glows


# ---------- the Present Block ----------

def present_bow():
    name = "PresentBow"
    red, gold = Part(name + "Red"), Part(name + "Gold")
    roles = {0: (red, RED), 1: (gold, GOLD)}
    kz = 1.0
    # the two big loops along X and the two short loops along Y
    for side in (-1, 1):
        bow_loop(roles, Matrix.Translation((0, 0, kz)), side, 4.45, 3.4, 2.4, 0.46, 33, edge=0.13, samples=15, start=0.45)
        bow_loop(roles, Matrix.Translation((0, 0, kz - 0.1)), side, 2.9, 1.9, 1.6, 0.36, 20, edge=0.13, samples=9, yaw=90, start=0.4)
    knot(roles, Matrix.Translation((0, 0, kz)), 1.7, 1.5, 0.98, 0.4, edge=0.13, samples=8)
    # two tails: from under the knot across the top (lying 0.1 above it, over the crossing ribbon Parts), round the
    # front / back edge (y = -+8, a 16-stud block) and 3 studs down the face, with notched ends
    for s in (-1, 1):
        ctrl = [(0.2 * s, 0.25 * s, 0.32), (1.1 * s, 3.0 * s, 0.24), (2.0 * s, 6.9 * s, 0.24),
                (2.15 * s, 7.9 * s, 0.0), (2.2 * s, 8.18 * s, -0.75), (2.25 * s, 8.22 * s, -1.9), (2.05 * s, 8.18 * s, -3.0)]
        pts = catmull(ctrl, 2)
        wdir = Vector((0, 0, 1)).cross(Vector((0.3 * s, s, 0))).normalized()
        put(band(pts, lambda i, p, t, wdir=wdir: wdir.cross(t), 1.5, 0.24, edge=0.14, notch=0.55), roles)
    return [red, gold]


def present_tag():
    name = "PresentTag"
    card, gold = Part(name + "Card"), Part(name + "Gold")
    W, Hc, top = 2.6, 1.7, -0.95
    cz = top - Hc / 2
    turn = Matrix.Translation((0, 0, cz)) @ Matrix.Rotation(math.pi / 2, 4, "X")  # the card's flat faces toward -+Y
    bm = bmesh.new()
    rounded_block(bm, (W, Hc, 0.12), Matrix(), corner=0.3, edge=0.0, corner_seg=2, edge_seg=0)
    gold.take(bm, GOLD, turn)
    bm = bmesh.new()
    rounded_block(bm, (W - 0.3, Hc - 0.3, 0.16), Matrix(), corner=0.2, edge=0.0, corner_seg=2, edge_seg=0)
    card.take(bm, CREAM, turn)
    hz = top - 0.3
    ring = bmesh.new()  # the eyelet round the punched hole, and the hole's dark inside
    torus(ring, Matrix.Translation((0, 0, hz)) @ Matrix.Rotation(math.pi / 2, 4, "X"), 0.17, 0.075, 8, 3)
    gold.take(ring, GOLD)
    hole = bmesh.new()
    cylinder(hole, (0, -0.095, 0), 0.12, 0.19, 6, direction=(0, 1, 0))
    gold.take(hole, "Gunmetal", Matrix.Translation((0, 0, hz)))
    ctrl = [(0, -0.2, hz), (-0.36, -0.12, hz + 0.32), (-0.16, -0.03, -0.12), (0, 0, 0), (0.16, 0.03, -0.12), (0.36, 0.12, hz + 0.32), (0, 0.2, hz)]
    pts = catmull(ctrl, 2, closed=True)
    gold.take(tube(pts, 0.045, sides=4, closed=True, plane=(0, 1, 0)), GOLD)
    return [card, gold]


# ---------- the targets (built from their own scripts; shown in renders and used for ray casts, never exported) ----------

def load_targets(coll):
    out = {}
    src = open(os.path.join(REPO, "tools", "blender", "plaza_props.py"), encoding="utf-8").read()
    ns = {"REPO": REPO, "__name__": "plaza_props_head"}
    exec(compile(src.split("# ---------- renders (preview only")[0], "plaza_props.py", "exec"), ns)
    for key, build in (("LeaderboardBoard", lambda: ns["leaderboard"](21)), ("DailyChestStand", lambda: ns["daily_chest"](7)),
                       ("CodesKiosk", lambda: ns["codes_kiosk"](11))):
        out[key] = [p.finish(coll, materials) for p in build()]
    src = open(os.path.join(REPO, "tools", "blender", "plot_parts.py"), encoding="utf-8").read()
    ns = {"REPO": REPO, "__name__": "plot_parts_head"}
    exec(compile(src.split("# ---------- build, check, export ----------")[0], "plot_parts.py", "exec"), ns)
    for key, build in (("PlotArch", lambda: ns["arch"](13)), ("PlotWallLong", lambda: ns["wall"]("PlotWallLong", ns["PLOT"], 11)),
                       ("PlotWallShort", lambda: ns["wall"]("PlotWallShort", ns["SHORT"], 12))):
        out[key] = [p.finish(coll, materials) for p in build()]
    for key, objs in out.items():
        lo, hi = bounds(objs)
        print("target", key, "size", tuple(round(c, 2) for c in hi - lo))
    return out


FRAMES = {"BoardRibbon": "LeaderboardBoard", "KioskRibbon": "CodesKiosk", "ChestRibbon": "DailyChestStand",
          "GateDecor": "PlotArch", "WallLightsLong": "PlotWallLong", "WallLightsShort": "PlotWallShort"}
BUDGET = {"ChristmasTree": 24000, "CandyCane": 1500, "PresentStackA": 1500, "PresentStackB": 1500, "PresentStackC": 1500,
          "DecoratedPine": 1500, "BoardRibbon": 2500, "KioskRibbon": 2500, "ChestRibbon": 2500, "GateDecor": 4500,
          "WallLightsLong": 2500, "WallLightsShort": 1000, "PresentBow": 1500, "PresentTag": 300}
ORDER = list(BUDGET)


# ---------- checks ----------

def existing_names():
    """Every name the other models' manifests mention (mesh names must be unique across all the files)."""
    names = set()

    def walk(node):
        if isinstance(node, dict):
            for k, v in node.items():
                names.add(k)
                walk(v)
        elif isinstance(node, list):
            for v in node:
                walk(v)
        elif isinstance(node, str):
            names.add(node)
    for folder, _, files in os.walk(os.path.join(REPO, "store-assets")):
        if os.path.abspath(folder).startswith(os.path.abspath(OUT)):
            continue
        for f in files:
            if f.endswith(".json"):
                try:
                    with open(os.path.join(folder, f), encoding="utf-8") as handle:
                        walk(json.load(handle))
                except Exception:
                    pass
    return names


def model_checks(name, objs):
    problems = []
    verts = [(o.name, o.matrix_world @ v.co) for o in objs for v in o.data.vertices]
    if name == "ChristmasTree":
        far = max(verts, key=lambda q: math.hypot(q[1].x, q[1].y))
        if math.hypot(far[1].x, far[1].y) > 14.0:
            problems.append("%s reaches %.2f from the centre (limit 14)" % (far[0], math.hypot(far[1].x, far[1].y)))
        high = [q for q in verts if q[1].z > 6.0]
        far = max(high, key=lambda q: math.hypot(q[1].x, q[1].y))
        if math.hypot(far[1].x, far[1].y) > 12.0:
            problems.append("%s above 6 studs reaches %.2f from the centre (limit 12) at z %.2f" % (far[0], math.hypot(far[1].x, far[1].y), far[1].z))
        for part in ("Needles", "Trunk", "Presents"):  # numbers for an invisible collider
            pts = [p for n, p in verts if n == "ChristmasTree" + part]
            print("collider %s: radius %.2f, z %.2f..%.2f" % (part, max(math.hypot(p.x, p.y) for p in pts), min(p.z for p in pts), max(p.z for p in pts)))
    if name in ("BoardRibbon", "KioskRibbon"):
        panel = {"BoardRibbon": (PANEL["Width"], PANEL["Bottom"], TOP, PANEL["Front"]), "KioskRibbon": (12, 1.5, 10.5, -0.45)}[name]
        for oname, p in verts:
            if abs(p.x) < panel[0] / 2 - 0.05 and panel[1] + 0.05 < p.z < panel[2] - 0.05 and p.y < panel[3]:
                problems.append("%s covers the panel at %s" % (oname, tuple(round(c, 2) for c in p)))
                break
    if name == "GateDecor":
        for oname, p in verts:
            if abs(p.x) < 22.0 and p.z < 20.0:
                problems.append("%s hangs into the walkway at %s" % (oname, tuple(round(c, 2) for c in p)))
                break
    if name in CLEARANCE and CLEARANCE[name] < 0.05:
        problems.append("%s: a bulb hangs %.2f above the wall's snow" % (name, CLEARANCE[name]))
    if name == "ChestRibbon":
        for oname, p in verts:
            if p.z > 3.0 or (p.x < -2.85 and p.y < -1.2):
                problems.append("%s reaches the lid or the sign post at %s" % (oname, tuple(round(c, 2) for c in p)))
                break
    for o in objs:
        if o.name.endswith("Glow") and not any(o.name.endswith(k) for k in GLOW):
            problems.append("%s has no Studio colour in GLOW" % o.name)
    return problems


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
    ground = Part("PreviewGround")
    gbm = bmesh.new()
    rounded_block(gbm, (260, 260, 0.4), Matrix.Translation((0, 0, -0.22)), corner=1, edge=0.1, corner_seg=1, edge_seg=1)
    ground.take(gbm, SNOW)
    g = ground.finish(scene.collection, materials)
    cam = bpy.data.objects.new("ShotCamera", bpy.data.cameras.new("ShotCamera"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.clip_end = 1000
    scene.render.resolution_x, scene.render.resolution_y, scene.render.resolution_percentage = 900, 900, 100
    for mat in bpy.data.materials:  # Roblox culls back faces: so do the previews, so a flipped face shows as a hole
        mat.use_backface_culling = True
    return cam, [sun, g, cam]


def preview_glow(obj):
    rgb = next(rgb for key, (rgb, sw) in GLOW.items() if obj.name.endswith(key))
    mat = bpy.data.materials.new("Preview" + obj.name)
    if mat.node_tree is None:
        mat.use_nodes = True
    b = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    lin = tuple(srgb_to_linear(c / 255) for c in rgb)
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Emission Color"].default_value = (*lin, 1)
    b.inputs["Emission Strength"].default_value = 1.6
    mat.use_backface_culling = True
    obj.data.materials.clear()
    obj.data.materials.append(mat)


def preview_text(coll, body, size, at, colour=(1, 1, 1), align="CENTER"):
    curve = bpy.data.curves.new("PreviewText", "FONT")
    curve.body = body
    curve.size = size
    curve.align_x = align
    curve.align_y = "CENTER"
    curve.extrude = 0.01
    t = bpy.data.objects.new("PreviewText", curve)
    t.location = at
    t.rotation_euler = (math.pi / 2, 0, 0)
    coll.objects.link(t)
    mat = bpy.data.materials.new("PreviewTextMat")
    if mat.node_tree is None:
        mat.use_nodes = True
    b = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (0, 0, 0, 1)
    b.inputs["Emission Color"].default_value = (*colour, 1)
    b.inputs["Emission Strength"].default_value = 1.0
    curve.materials.append(mat)
    return t


def preview_dummy(coll, at, turn=0.0):
    """A 5-stud player stand-in, for scale."""
    p = Part("PreviewDummy")
    for x in (-0.5, 0.5):
        box(p, (0.9, 0.9, 1.9), (x, 0, 0.95), "Steel", corner=0.2, edge=0.1)
    box(p, (2.0, 1.0, 1.9), (0, 0, 2.85), "GlacierBlue", corner=0.25, edge=0.15)
    for x in (-1.45, 1.45):
        box(p, (0.85, 0.85, 1.8), (x, 0, 2.85), "PineLight", corner=0.2, edge=0.1)
    box(p, (1.15, 1.15, 1.15), (0, 0, 4.4), "PineLight", corner=0.35, edge=0.3)
    obj = p.finish(coll, materials)
    obj.matrix_world = Matrix.Translation(Vector(at)) @ Matrix.Rotation(turn, 4, "Z")
    return obj


def show_only(keep):
    keep = set(keep)
    for o in bpy.context.scene.objects:
        o.hide_render = o not in keep


def render_views(cam, name, views, keep):
    scene = bpy.context.scene
    show_only(keep)
    os.makedirs(RENDER_DIR, exist_ok=True)
    for view, (eye, target, lens) in views.items():
        cam.data.lens = lens
        cam.location = Vector(eye)
        cam.rotation_euler = (Vector(target) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(RENDER_DIR, "%s_%s.png" % (name, view))
        bpy.ops.render.render(write_still=True)
        print("rendered", scene.render.filepath)


STACK_VIEWS = {"front": ((0, -22, 3.6), (0, 0, 2.8), 45), "three_quarter": ((-14, -16, 9), (0, 0, 2.6), 45), "top": ((0, -3, 22), (0, 0, 2), 45)}
VIEWS = {
    "ChristmasTree": {"front": ((0, -92, 26), (0, 0, 26), 50), "three_quarter": ((-58, -70, 34), (0, 0, 23), 50),
                      "top": ((0, -14, 92), (0, 0, 20), 60), "eye": ((6, -36, 5), (0, 0, 20), 24), "base": ((-14, -28, 6), (0, 0, 3), 30)},
    "CandyCane": {"front": ((0, -24, 4.8), (0.6, 0, 4.6), 50), "three_quarter": ((-15, -18, 9), (0.5, 0, 4.4), 50), "top": ((0, -3, 22), (0.6, 0, 3), 50)},
    "PresentStackA": STACK_VIEWS, "PresentStackB": STACK_VIEWS, "PresentStackC": STACK_VIEWS,
    "DecoratedPine": {"front": ((0, -32, 7), (0, 0, 6.8), 50), "three_quarter": ((-20, -24, 12), (0, 0, 6.5), 50), "top": ((0, -4, 34), (0, 0, 6), 45)},
    "BoardRibbon": {"front": ((0, -55, 14), (0, 0, 14), 50), "three_quarter": ((-30, -38, 20), (0, 0, 13), 45),
                    "top": ((0, -14, 46), (0, 0, 20), 40), "closeup": ((-6, -16, 24), (0, 0, 22.5), 40)},
    "KioskRibbon": {"front": ((0, -45, 8), (0, 0, 8), 50), "three_quarter": ((-26, -32, 15), (0, 0, 7.5), 45),
                    "top": ((0, -10, 36), (0, 0, 8), 40), "closeup": ((-3, -12, 15), (0, 0, 13.2), 45)},
    "ChestRibbon": {"front": ((0, -24, 3.6), (0, 0, 3.4), 50), "three_quarter": ((-14, -17, 9), (0, 0, 3.0), 50), "top": ((0, -6, 22), (0, 0, 2.5), 45)},
    "GateDecor": {"front": ((0, 118, 15), (0, 0, 14), 50), "three_quarter": ((-58, 80, 28), (-6, 0, 13), 45),
                  "top": ((0, 40, 95), (0, 0, 10), 40), "eye": ((-10, 46, 5), (-12, 0, 16), 35), "wreath": ((-16, 20, 15), (-25, 3, 14.5), 40)},
    "WallLightsLong": {"front": ((0, -110, 14), (0, 0, 3), 40), "three_quarter": ((-62, -20, 9), (-44, 0, 3.6), 40),
                       "top": ((-40, -5, 24), (-40, 0, 3), 40)},
    "WallLightsShort": {"front": ((0, 48, 8), (0, 0, 5), 45), "three_quarter": ((-26, 26, 12), (0, 0, 4), 45),
                        "top": ((0, 6, 34), (0, 0, 4), 45)},
    "PresentBow": {"front": ((0, -40, 20), (0, 0, 15), 45), "three_quarter": ((-28, -32, 30), (0, 0, 14), 45),
                   "top": ((0, -4, 54), (0, 0, 16), 45), "closeup": ((-9, -15, 23), (0, -1, 16.5), 45)},
    "PresentTag": {"front": ((0, -8, 2.8), (0, 0, 2.8), 45), "three_quarter": ((-5, -6.5, 5.5), (0, 0, 2.7), 45), "top": ((0, -1, 12), (0, 0, 3), 45)},
}
LIFTED = {"PresentBow", "PresentTag"}  # previewed lifted above the snow (they hang below their origins)


def label_strip(text, width, height=56):
    """A dark strip with the model's name (a Workbench render of a text object), as numpy pixels."""
    import numpy as np
    scene = bpy.context.scene
    saved = (scene.render.engine, scene.camera, scene.render.resolution_x, scene.render.resolution_y, scene.render.filepath)
    scene.render.engine = "BLENDER_WORKBENCH"
    shading = scene.display.shading
    shading.light, shading.color_type, shading.single_color = "FLAT", "SINGLE", (1, 1, 1)
    scene.world.color = (0.03, 0.05, 0.1)
    curve = bpy.data.curves.new("LabelText", "FONT")
    curve.body = text
    curve.size = 1.0
    curve.align_x, curve.align_y = "CENTER", "CENTER"
    t = bpy.data.objects.new("LabelText", curve)
    scene.collection.objects.link(t)
    cam = bpy.data.objects.new("LabelCam", bpy.data.cameras.new("LabelCam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = width / height * 1.6
    cam.location = (0, 0, 10)
    scene.collection.objects.link(cam)
    show_only([t, cam])
    scene.camera = cam
    scene.render.resolution_x, scene.render.resolution_y = width, height
    path = os.path.join(RENDER_DIR, "_label.png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(path)
    px = np.empty(width * height * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    bpy.data.images.remove(img)
    os.remove(path)
    bpy.data.objects.remove(t, do_unlink=True)
    bpy.data.objects.remove(cam, do_unlink=True)
    (scene.render.engine, scene.camera, scene.render.resolution_x, scene.render.resolution_y, scene.render.filepath) = saved
    return px.reshape(height, width, 4)


def contact_sheet(names, columns=4, tile=450):
    import numpy as np
    tiles = []
    for name in names:
        path = os.path.join(RENDER_DIR, name + "_three_quarter.png")
        if not os.path.exists(path):
            continue
        img = bpy.data.images.load(path)
        w, h = img.size
        px = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        bpy.data.images.remove(img)
        px = px.reshape(h, w, 4)
        f = w // tile
        px = px[:tile * f, :tile * f].reshape(tile, f, tile, f, 4).mean(axis=(1, 3))
        tiles.append(np.concatenate([label_strip(name, tile), px], axis=0))  # pixel rows run bottom-up: the label goes under
    if not tiles:
        return
    th = tiles[0].shape[0]
    rows = (len(tiles) + columns - 1) // columns
    sheet = np.ones((rows * th, columns * tile, 4), dtype=np.float32)
    sheet[..., :3] = (0.03, 0.05, 0.1)
    for i, t in enumerate(tiles):
        r, c = i // columns, i % columns
        y0 = (rows - 1 - r) * th
        sheet[y0:y0 + th, c * tile:(c + 1) * tile] = t
    out = bpy.data.images.new("ContactSheet", columns * tile, rows * th, alpha=False)
    out.pixels.foreach_set(sheet.ravel())
    out.filepath_raw = os.path.join(RENDER_DIR, "contact_sheet.png")
    out.file_format = "PNG"
    out.save()
    print("contact sheet", out.filepath_raw, len(tiles), "models")


# ---------- build, check, export ----------

for o in list(bpy.data.objects):  # the factory scene's cube, light and camera
    bpy.data.objects.remove(o, do_unlink=True)
image = bpy.data.images.get("BuildingPalette") or bpy.data.images.load(os.path.join(REPO, "assets", "textures", "BuildingPalette.png"))
image.name = "BuildingPalette"
materials = palette_materials(image)
targets_coll = bpy.data.collections.new("ChristmasTargets")
bpy.context.scene.collection.children.link(targets_coll)
targets = load_targets(targets_coll)

BUILDERS = {
    "ChristmasTree": lambda: christmas_tree(25),
    "CandyCane": lambda: candy_cane(3),
    "PresentStackA": lambda: present_stack("PresentStackA", 41),
    "PresentStackB": lambda: present_stack("PresentStackB", 42),
    "PresentStackC": lambda: present_stack("PresentStackC", 43),
    "DecoratedPine": lambda: decorated_pine(8),
    "BoardRibbon": lambda: board_ribbon(targets["LeaderboardBoard"]),
    "KioskRibbon": lambda: kiosk_ribbon(targets["CodesKiosk"]),
    "ChestRibbon": lambda: chest_ribbon(targets["DailyChestStand"]),
    "GateDecor": lambda: gate_decor(targets["PlotArch"]),
    "WallLightsLong": lambda: wall_lights("WallLightsLong", targets["PlotWallLong"], [-48.5 + 9.7 * k for k in range(11)], 0.0)[0],
    "WallLightsShort": lambda: wall_lights("WallLightsShort", targets["PlotWallShort"], [-6.6, 0.0, 6.6], 0.85)[0],
    "PresentBow": present_bow,
    "PresentTag": present_tag,
}

manifest_path = os.path.join(OUT, "christmas_manifest.json")
manifest = {"exportScale": EXPORT_SCALE, "models": {}}
if os.path.exists(manifest_path):
    with open(manifest_path, encoding="utf-8") as handle:
        manifest["models"].update(json.load(handle).get("models", {}))
taken = existing_names()
problems = []
built = {}
os.makedirs(OUT, exist_ok=True)
for name in ORDER:
    if ONLY and name not in ONLY:
        continue
    coll = bpy.data.collections.new("Xmas" + name)
    bpy.context.scene.collection.children.link(coll)
    objs = [p.finish(coll, materials) for p in BUILDERS[name]() if len(p.bm.faces)]
    for o in objs:  # round things keep plain smooth normals: weighted normals facet a low-poly ball
        if o.name.endswith("Baubles"):
            o.modifiers.clear()
    lo, hi = bounds(objs)
    info = {"meshes": {o.name: tris_of(o) for o in objs}, "size": [round(hi.x - lo.x, 2), round(hi.z - lo.z, 2), round(hi.y - lo.y, 2)],
            "top": round(hi.z, 2), "bounds": {"x": [round(lo.x, 2), round(hi.x, 2)], "y": [round(lo.y, 2), round(hi.y, 2)], "z": [round(lo.z, 2), round(hi.z, 2)]}}
    info["triangles"] = sum(info["meshes"].values())
    info["frame"] = FRAMES.get(name, {"PresentBow": "own: its bottom centre (pivot it to the ice block's top centre)",
                                      "PresentTag": "own: the string's top end"}.get(name, "own: the ground under its centre"))
    glows = {o.name: list(next(rgb for key, (rgb, sw) in GLOW.items() if o.name.endswith(key))) for o in objs if o.name.endswith("Glow")}
    if glows:
        info["glow"] = glows
    for o in objs:
        if info["meshes"][o.name] > MAX_TRIS:
            problems.append("%s has %d triangles" % (o.name, info["meshes"][o.name]))
        if o.name in taken:
            problems.append("%s is already a mesh name in another model" % o.name)
    if info["triangles"] > BUDGET[name]:
        problems.append("%s has %d triangles (budget %d)" % (name, info["triangles"], BUDGET[name]))
    problems += model_checks(name, objs)
    problems += check(objs)
    manifest["models"][name] = info
    built[name] = objs
    print(name, json.dumps(info))
    export_fbx(objs, os.path.join(OUT, name + ".fbx"))
with open(manifest_path, "w", encoding="utf-8") as handle:
    json.dump(manifest, handle, indent=1, sort_keys=True)
for name in ORDER:
    if name in manifest["models"]:
        info = manifest["models"][name]
        print("%-16s %6d triangles  size %s  %s" % (name, info["triangles"], info["size"], info["meshes"]))

if RENDER:
    cam, always = preview_setup()
    for objs in built.values():
        for o in objs:
            if o.name.endswith("Glow"):
                preview_glow(o)
    preview = bpy.data.collections.new("ChristmasPreview")
    bpy.context.scene.collection.children.link(preview)

    def copies(objs, offset):
        out = []
        for o in objs:
            c = o.copy()
            c.location = Vector(offset)
            preview.objects.link(c)
            out.append(c)
        return out

    def stand_in_block():
        """A 16-stud ice block with its two crossing ribbon Parts (0.05 proud), the bow on its top (lifted 16)."""
        p = Part("PreviewIceBlock")
        box(p, (16, 16, 16), (0, 0, 8), "IceBlue", corner=0.8, edge=0.6)
        box(p, (16.1, 3.0, 16.1), (0, 0, 8.0), RED, corner=0.1, edge=0.05)
        box(p, (3.0, 16.1, 16.1), (0, 0, 8.0), RED, corner=0.1, edge=0.05)
        return [p.finish(preview, materials)] + copies(built["PresentBow"], (0, 0, 16)) + copies(built.get("PresentTag", []), (3.2, -8.35, 15.0))

    context = {
        "BoardRibbon": lambda: targets["LeaderboardBoard"] + [
            preview_text(preview, "ALL-TIME CRYSTALS", 1.55, (0, -0.5, TOP - 1.9), (1.0, 0.72, 0.1)),
            preview_text(preview, "1. FrostyFox  12.4M\n2. IcePrincess  9.1M\n3. Snowball99  7.7M", 1.15, (0, -0.5, TOP - 5.2))],
        "KioskRibbon": lambda: targets["CodesKiosk"] + [preview_text(preview, "CODES", 3.6, (0, -0.5, 5.6))],
        "ChestRibbon": lambda: targets["DailyChestStand"],
        "GateDecor": lambda: targets["PlotArch"] + copies(targets["PlotWallShort"], (-36, 0, 0)) + copies(targets["PlotWallShort"], (36, 0, 0))
        + (copies(built["WallLightsShort"], (-36, 0, 0)) + copies(built["WallLightsShort"], (36, 0, 0)) if "WallLightsShort" in built else [])
        + [preview_dummy(preview, (-8, 6, 0), math.pi)],
        "WallLightsLong": lambda: targets["PlotWallLong"],
        "WallLightsShort": lambda: targets["PlotWallShort"] + copies(targets["PlotArch"], (36, 0, 0)),
        "PresentBow": stand_in_block,
        "PresentTag": lambda: copies(built["PresentTag"], (0, 0, 4)),
        "ChristmasTree": lambda: [preview_dummy(preview, (-6, -17, 0), 0.4)],
        "CandyCane": lambda: [preview_dummy(preview, (-3.2, 1.0, 0), 0.3)],
        "DecoratedPine": lambda: [preview_dummy(preview, (-5.5, -1.5, 0), 0.3)],
    }
    for name, objs in built.items():
        extra = context[name]() if name in context else []
        render_views(cam, name, VIEWS[name], ([] if name in LIFTED else objs) + extra + always)
    contact_sheet(ORDER)

for p in problems:
    print("PROBLEM:", p)
print("CHRISTMAS_DECOR_DONE", "problems:", len(problems))
