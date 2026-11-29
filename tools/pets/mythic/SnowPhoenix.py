# Blizzard Phoenix (Legendary; the saved creature id is SnowPhoenix): a huge bird of icy flame, hovering. A white
# breast, a body of blue flame feathers, a crest of flame plumes, a hooked gold beak and glowing eyes; two wings spread
# wide in a V of three layered feather rows (short coverts in front, secondaries, then long primaries), every feather
# white at its base burning out to blue with a glowing flame tip; a long blazing tail of five plumes hanging behind.
# Run: python tools/pets/build_mythic.py SnowPhoenix     (design units: x right, y up, z back; it faces -z)
import math
ID = "SnowPhoenix"
FL = ["ffffff", "e8fbff", "c6f2ff", "9be6ff", "6ad2ff", "3eaaf5", "2b80e0", "245ab8", "1c3c88"]
GOLD = ["ffe9a6", "f6c457", "c58b23"]
PAL = FL + GOLD + ["0a1024"]
W0, W1, W2, W3, W4, W5, W6, W7, W8 = [hx(h) for h in FL]
G0, G1, G2 = [hx(h) for h in GOLD]
DARK = hx("0a1024")
RAMP = [W0, W1, W2, W3, W4, W5, W6]   # a feather's colours from its base to its tip

cr = Creature(ID, (-56, 0, -26), (56, 66, 44), PAL, {"Eye": "b8f8ff", "Flame": "aef4ff", "Blaze": "5fd2ff"}, seed=9, res=1.15)
X, Y, Z, AX = cr.X, cr.Y, cr.Z, cr.AX
B = cr.bone_
B("body", None, (0, 27, 1))
B("head", "body", (0, 37, -3))
B("wingL", "body", (5.5, 34, 2))
B("wingL2", "wingL", (17, 41, 3))
B("wingR", "body", (-5.5, 34, 2))
B("wingR2", "wingR", (-17, 41, 3))
B("tail1", "body", (0, 21, 6))
B("tail2", "tail1", (0, 13, 15))


def ramp(t):
    """A feather's colour at t (0 base .. 1 tip)."""
    return np.array(RAMP)[np.clip((t * (len(RAMP) - .01)).astype(int), 0, len(RAMP) - 1)]


def feather(base, tip, width, thick, plane_n, bone_l, bone_r, glow_from=.82, mirror=True):
    """One flat feather from base to tip (a long diamond in the wing's plane), white to blue, a glowing tip."""
    b = np.array(base, float)
    t = np.array(tip, float)
    ax = t - b
    side = np.cross(ax, np.array(plane_n, float))
    side = side / np.linalg.norm(side) * width
    m1, tt1, _ = cr.tri(tuple(t), tuple(b + side), tuple(b - side), thick=thick, mirror=mirror)
    m2, _, _ = cr.tri(tuple(b + side), tuple(b - side), tuple(b - ax * .15), thick=thick, mirror=mirror)
    m = (m1 | m2) & (cr.kind == 0)
    along = 1 - np.clip(tt1, 0, 1)  # 0 at the base edge .. 1 at the tip
    cols = ramp(along)
    if mirror:
        cr.put2(m, W2, bone_l, bone_r)
    else:
        cr.put(m, W2, bone_l)
    cr.col[m] = cols[m]
    if mirror:
        cr.glow2(m & (along > glow_from), "Flame", bone_l, bone_r)
    else:
        cr.glow(m & (along > glow_from), "Flame", bone_l)


# ---- the body: a round white breast, a back of flame feathers, a neck up to a proud head
d = cr.ell((0, 28, 1), (6.4, 8.4, 7.4))
d = smin(d, cr.ell((0, 31, -3), (6.6, 7, 6)), 3)
d = smin(d, cr.ell((0, 36.5, -2.5), (4.4, 4.5, 4.4)), 2)
BODY = d < 0
cr.put(BODY, W3, "body")
cr.paint(BODY & (Z < -2) & (AX < 5), W0)                     # the white breast
cr.paint(BODY & (Z < -2) & (AX < 5) & (np.floor(Y / 1.8) % 2 == 0) & (Y < 33), W1)
HEAD = (cr.ell((0, 39.5, -4), (4.2, 4.2, 4.4)) < 0) & ~BODY
cr.put(HEAD, W1, "head")
BEAK = cr.chain([(0, 39.2, -7.5), (0, 38.6, -11.5), (0, 36.8, -13)], [1.8, 1.2, .5], mirror=False)
cr.put(BEAK, G1, "head")
cr.paint(BEAK & (Y > 39), G0)
cr.put(cr.box(1.8, 3.8, 39.6, 41.2, -7.6, -6), DARK, "head")
cr.glow(cr.box(2.2, 3.9, 40.0, 41.0, -7.9, -6.6), "Eye", "head")
# the crest: flame plumes sweeping back off the head
for base, tip, r in (((0, 43, -4), (0, 52, 4), 1.7), ((1.8, 42.5, -3), (4.5, 50, 5), 1.4), ((0, 42, -1), (0, 48, 7.5), 1.3), ((2.6, 41.5, -1.5), (6.5, 45.5, 5), 1.1)):
    m = cr.cap(base, tip, r, .3) <= 0
    m &= cr.kind == 0
    cr.put(m, W3, "head")
    P = np.stack([cr.AX - base[0], Y - base[1], Z - base[2]], -1)
    along = np.clip((P @ (np.array(tip) - np.array(base))) / np.sum((np.array(tip) - np.array(base)) ** 2), 0, 1)
    cr.col[m] = ramp(along)[m]
    cr.glow(m & (along > .7), "Flame", "head")
# talons tucked under the body
for k in (-1, 0, 1):
    cr.put2(cr.chain([(3, 21.5, -1), (3 + k * 1.1, 19, -2.5)], [.9, .5]), G2, "body", "body")

# ---- shading: feather rows on the body (scale-like, a lighter edge on each row)
sh = cr.shell(2) & (cr.kind == 1) & (cr.bone == cr.b("body")) & ~((Z < -2) & (AX < 5))
cr.paint(sh & (np.floor((Y + Z * .4) / 2.2) % 3 == 0), W5)
cr.paint(sh & (np.floor((Y + Z * .4) / 2.2) % 3 == 1), W3)

# ---- the wings: spread wide in a V; three rows of feathers, layered (coverts in front, primaries behind)
S_, E_, W_ = (5.5, 34, 2), (17, 41, 3), (28, 47, 4)
PLANE = (0, 0, 1)
ARMB = cr.chain([S_, E_, W_], [2.3, 1.9, 1.5])
cr.put2(ARMB & cr.chain([S_, E_], [2.3, 1.9]), W3, "wingL", "wingR")
cr.put2(ARMB & ~cr.chain([S_, E_], [2.3, 1.9]), W3, "wingL2", "wingR2")
# coverts (short, in front), on the arm
for k in range(7):
    t_ = k / 6
    base = np.array(S_) + (np.array(W_) - np.array(S_)) * t_ + np.array((0, -.5, -1.2))
    tip = base + np.array((2.5 + t_ * 2, -7.5 + t_ * 1.5, -.3))
    feather(tuple(base), tuple(tip), 2.6, 1.15, PLANE, "wingL" if t_ < .45 else "wingL2", "wingR" if t_ < .45 else "wingR2", glow_from=.9)
# secondaries: long feathers hanging down from the arm
for k in range(7):
    t_ = k / 6
    base = np.array(S_) + (np.array(W_) - np.array(S_)) * (.08 + t_ * .9) + np.array((0, -1.5, 0))
    ang = math.radians(-95 + 30 * t_)
    L = 15 - 3 * t_
    tip = base + np.array((math.cos(ang) * L, math.sin(ang) * L, .6))
    feather(tuple(base), tuple(tip), 3.4, 1.15, PLANE, "wingL" if t_ < .45 else "wingL2", "wingR" if t_ < .45 else "wingR2")
# primaries: the longest, fanning out from the hand, behind
for k in range(6):
    t_ = k / 5
    base = np.array(W_) + np.array((-1.5 + t_ * 1.5, -1 + t_, 1.3))
    ang = math.radians(48 - 22 * k)
    L = 21 - 2.2 * abs(k - 1.5)
    tip = base + np.array((math.cos(ang) * L, math.sin(ang) * L, 1.0))
    feather(tuple(base), tuple(tip), 3.6, 1.15, PLANE, "wingL2", "wingR2")

# ---- the tail: five long blazing plumes hanging down behind, waving like flame
for k in range(5):
    s = (k - 2) / 2.0
    pts = [(s * 1.5, 21, 6), (s * 5, 15, 12), (s * 9 + math.sin(k) * 1.5, 9, 17), (s * 13, 4, 22 + abs(s) * 2), (s * 16, 1.5, 28 + abs(s) * 2)]
    radii = [1.5, 2.1, 2.3, 1.7, .5]
    for j in range(len(pts) - 1):
        seg = (cr.cap(pts[j], pts[j + 1], radii[j], radii[j + 1], mirror=False) <= 0) & (cr.kind == 0)
        u = (j + .5) / (len(pts) - 1)
        cr.put(seg, RAMP[min(len(RAMP) - 1, int(u * len(RAMP)) + 1)], "tail1" if j < 2 else "tail2")
        if j == len(pts) - 2:
            cr.glow(seg, "Flame", "tail2")
        if j == 2:
            cr.glow(seg & cr.shell(1, seg) & (Y < (pts[j][1] + pts[j + 1][1]) / 2 - 1), "Blaze", "tail2")

cr.finish(top_light=(.92, 1.06), seam=.8, highlight=None)
cr.export(8.4, OUT, flying=True, render=RENDER, size_axes=("y",))
