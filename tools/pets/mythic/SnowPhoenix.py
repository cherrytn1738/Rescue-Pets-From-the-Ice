# Blizzard Phoenix (Legendary; the saved creature id is SnowPhoenix): a huge bird of icy flame, hovering. A full, round
# body with a big white breast of layered feathers and a glowing flame emblem; a big round head with large glowing eyes,
# a hooked gold beak and a tall crest of flame plumes; two wings spread wide and curving forward in three layered rows
# of thick feathers (coverts, secondaries, long primaries), every feather white at its base burning out to blue with a
# glowing flame tip; a bold tail of seven long blazing plumes fanning out behind and below.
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

cr = Creature(ID, (-58, -1, -30), (58, 72, 48), PAL, {"Eye": "5ff4ff", "Flame": "aef4ff", "Blaze": "5fd2ff"}, seed=9, res=1.5)
cr.face_bones = ("head",)
X, Y, Z, AX = cr.X, cr.Y, cr.Z, cr.AX
B = cr.bone_
B("body", None, (0, 28, 2))
B("head", "body", (0, 40, -2))
B("wingL", "body", (7.5, 36, 2))
B("wingL2", "wingL", (20, 44, 1))
B("wingR", "body", (-7.5, 36, 2))
B("wingR2", "wingR", (-20, 44, 1))
B("tail1", "body", (0, 21, 8))
B("tail2", "tail1", (0, 13, 17))


def ramp(t):
    """A feather's colour at t (0 base .. 1 tip)."""
    return np.array(RAMP)[np.clip((t * (len(RAMP) - .01)).astype(int), 0, len(RAMP) - 1)]


def feather(base, tip, width, thick, plane_n, bone_l, bone_r, glow_from=.8, mirror=True):
    """One thick feather from base to tip (a long diamond in the wing's plane), white to blue, a glowing tip, a dark
    shaft line down its middle."""
    b = np.array(base, float)
    t = np.array(tip, float)
    ax = t - b
    side = np.cross(ax, np.array(plane_n, float))
    side = side / np.linalg.norm(side) * width
    m1, tt1, aa = cr.tri(tuple(t), tuple(b + side), tuple(b - side), thick=thick, mirror=mirror)
    m2, _, _ = cr.tri(tuple(b + side), tuple(b - side), tuple(b - ax * .15), thick=thick, mirror=mirror)
    m = (m1 | m2) & (cr.kind == 0)
    along = 1 - np.clip(tt1, 0, 1)  # 0 at the base edge .. 1 at the tip
    cols = ramp(along)
    if mirror:
        cr.put2(m, W2, bone_l, bone_r, p=cr.newpid(), l=1)
    else:
        cr.put(m, W2, bone_l, p=cr.newpid(), l=1)
    cr.col[m] = cols[m]
    cr.col[m & (np.abs(aa - .5) < .09) & (along < .75)] *= .8  # the shaft
    if mirror:
        cr.glow2(m & (along > glow_from), "Flame", bone_l, bone_r)
    else:
        cr.glow(m & (along > glow_from), "Flame", bone_l)


# ---- the body: full and round; a deep breast, a round back, a short thick neck up to a big round head
d = cr.ell((0, 30, -1), (9.5, 11, 10))
d = smin(d, cr.ell((0, 23, 3), (8, 8, 9)), 4)
d = smin(d, cr.ell((0, 33, 5), (8.5, 8, 8.5)), 4)
d = smin(d, cr.ell((0, 39, -2), (6.5, 5, 6)), 3)
BODY = d < 0
cr.put(BODY, W3, "body")
HEAD = (cr.ell((0, 45.5, -4), (8, 7.5, 7.6)) < 0) & ~BODY
HEAD &= ~cr.box(-9, 9, 37, 56, -20, -9.2, mirror=False)  # (a flat face: the eyes sit on it)
cr.put(HEAD, W1, "head")
# the breast: white layered feathers (scallop rows), the back blue flame feathers
BREAST = BODY & (Z < -1) & (AX < 7.5)
cr.paint(BREAST, W0)
rows = np.floor((Y - Z * .3) / 3.2)
cr.paint(BREAST & (rows % 2 == 0), W1)
sh = cr.shell(2) & (cr.kind == 1) & (cr.bone == cr.b("body")) & ~BREAST
cr.paint(sh & (np.floor((Y + Z * .4) / 2.4) % 3 == 0), W5, p=cr.newpid(), l=1)
cr.paint(sh & (np.floor((Y + Z * .4) / 2.4) % 3 == 1), W4)
cr.paint(sh & (np.floor((Y + Z * .4) / 2.4) % 3 == 2), W3)
# a glowing flame emblem on the breast: a V of icy fire
EMB = cr.surface() & BREAST & (Z < -6) & (np.abs(AX * 1.1 - (Y - 22) * .55) < 1.1) & (Y > 22) & (Y < 33)
cr.glow(EMB, "Blaze")
cr.glow(cr.surface() & BREAST & (Z < -6) & (AX < 1.3) & (Y > 24) & (Y < 29), "Blaze")

# ---- the face: large glowing eyes (slanted, outer corner high) in dark rims, a hooked gold beak, white cheeks
FACE = (cr.bone == cr.b("head")) & (cr.kind == 1) & (np.roll(cr.kind, 1, axis=2) == 0) & (Z < -6)  # front-facing bricks
EYE = FACE & (AX > 1.9) & (AX < 6.2) & (Y > 45.4) & (Y < 49.6) & ((Y < 47.8) | (AX > 3.6))
SOCK = EYE.copy()
for ax_, s_ in ((0, 1), (0, -1), (1, 1), (1, -1)):
    SOCK |= np.roll(EYE, s_, axis=ax_)
cr.paint(SOCK & FACE & ~EYE, DARK)
cr.glow(EYE, "Eye")
BEAK = cr.chain([(0, 44.6, -8.5), (0, 43.6, -13.5), (0, 40.8, -15.5)], [2.6, 1.7, .7], mirror=False)
cr.put(BEAK & (cr.kind == 0) | (BEAK & FACE), G1, "head")
cr.paint(BEAK & (Y > 44.6), G0)
cr.paint(BEAK & (Y < 42.6), G2)
cr.paint(FACE & (Y < 44) & (AX > 2), W0)  # white cheeks
# the crest: tall flame plumes sweeping up and back off the head, glowing at their tips
for base, tip, r in (((0, 50, -5), (0, 63, 3), 2.3), ((2.6, 49.5, -4), (6.5, 60, 4.5), 1.9), ((0, 50, -1), (0, 58.5, 9.5), 1.9),
                     ((4, 48.5, -2), (9.5, 54, 6), 1.5), ((1.5, 48, 1), (3.5, 53, 12), 1.5)):
    m = cr.cap(base, tip, r, .4) <= 0
    m &= cr.kind == 0
    cr.put(m, W3, "head")
    P = np.stack([cr.AX - base[0], Y - base[1], Z - base[2]], -1)
    along = np.clip((P @ (np.array(tip) - np.array(base))) / np.sum((np.array(tip) - np.array(base)) ** 2), 0, 1)
    cr.col[m] = ramp(along * .9 + .1)[m]
    cr.glow(m & (along > .66), "Flame", "head")
# talons tucked under the body
for k in (-1, 0, 1):
    cr.put2(cr.chain([(3.5, 15.5, 0), (3.5 + k * 1.3, 12.5, -2)], [1.1, .6]), G2, "body", "body")
cr.put2(cr.chain([(3.5, 19, 1), (3.5, 15.5, 0)], [1.6, 1.3]), G1, "body", "body")

# ---- the wings: spread wide in a V and curving forward; three rows of thick feathers, layered
S_, E_, W_ = (7.5, 36, 2), (20, 44, 1), (31, 51, -2)
PLANE = (0, 0, 1)
ARMB = cr.chain([S_, E_, W_], [3.2, 2.6, 2.1])
cr.put2(ARMB & cr.chain([S_, E_], [3.2, 2.6]), W3, "wingL", "wingR")
cr.put2(ARMB & ~cr.chain([S_, E_], [3.2, 2.6]), W3, "wingL2", "wingR2")
# coverts (short, in front), on the arm
for k in range(5):
    t_ = k / 4
    base = np.array(S_) + (np.array(W_) - np.array(S_)) * t_ + np.array((0, -.5, -1.6))
    tip = base + np.array((2.5 + t_ * 2, -7.5 + t_ * 1.5, -.3))
    feather(tuple(base), tuple(tip), 2.8, 1.8, PLANE, "wingL" if t_ < .45 else "wingL2", "wingR" if t_ < .45 else "wingR2", glow_from=.9)
# secondaries: long feathers hanging down from the arm
for k in range(7):
    t_ = k / 6
    base = np.array(S_) + (np.array(W_) - np.array(S_)) * (.08 + t_ * .9) + np.array((0, -1.5, .3))
    ang = math.radians(-95 + 30 * t_)
    L = 16 - 3 * t_
    tip = base + np.array((math.cos(ang) * L, math.sin(ang) * L, 0))
    feather(tuple(base), tuple(tip), 3.6, 1.9, PLANE, "wingL" if t_ < .45 else "wingL2", "wingR" if t_ < .45 else "wingR2")
# primaries: the longest, fanning out from the hand, behind
for k in range(6):
    t_ = k / 5
    base = np.array(W_) + np.array((-1.5 + t_ * 1.5, -1 + t_, 1.6))
    ang = math.radians(50 - 22 * k)
    L = 22 - 2.2 * abs(k - 1.5)
    tip = base + np.array((math.cos(ang) * L, math.sin(ang) * L, 0))
    feather(tuple(base), tuple(tip), 3.8, 1.9, PLANE, "wingL2", "wingR2")

# ---- the tail: seven long blazing plumes, thick, fanning out behind and down like a flame
for k in range(7):
    s = (k - 3) / 3.0
    pts = [(s * 2, 21, 8), (s * 6, 15, 14), (s * 11 + math.sin(k * 1.7) * 1.5, 9, 20), (s * 16, 4.5, 26 + abs(s) * 2), (s * 20, 1.5, 33 + abs(s) * 3)]
    radii = [2.2, 3.0, 3.3, 2.6, .8]
    for j in range(len(pts) - 1):
        seg = (cr.cap(pts[j], pts[j + 1], radii[j], radii[j + 1], mirror=False) <= 0) & (cr.kind == 0)
        u = (j + .5) / (len(pts) - 1)
        cr.put(seg, RAMP[min(len(RAMP) - 1, int(u * len(RAMP)) + 1)], "tail1" if j < 2 else "tail2", p=cr.newpid(), l=k % 2)
        if j == len(pts) - 2:
            cr.glow(seg, "Flame", "tail2")
        if j == 2:
            cr.glow(seg & cr.shell(1, seg) & (Y > (pts[j][1] + pts[j + 1][1]) / 2 + 1), "Blaze", "tail2")

cr.finish(top_light=(.86, 1.08), seam=.62, highlight=1.1, under=.78)
cr.export(8.4, OUT, flying=True, render=RENDER, size_axes=("y",))
