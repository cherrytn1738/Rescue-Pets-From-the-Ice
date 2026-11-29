# Aurora Kitsune (Mythic; the saved creature id is AuroraFox): a nine-tailed spirit fox. A snow-white fox on long slender
# legs, a fluffy ruff, a big head with tall ears, large glowing eyes, a dark nose and a glowing crest on its brow;
# northern-lights markings (a band down the back, cheek and ear marks, rings round the legs, some of them glowing); nine
# thick fluffy tails sweeping up and back behind it in a flowing arc, each running from white at the root through the
# northern lights' colours (every tail in its own order) to a glowing white tip.
# Run: python tools/pets/build_mythic.py AuroraFox        (design units: x right, y up, z back; it faces -z)
import math
ID = "AuroraFox"
FUR = ["ffffff", "eef5ff", "d9e6fb", "bcc9ee", "8f9bd6"]
INK = ["6a55c8", "4b3aa0", "33277a", "21184f"]
AUR = ["c07bff", "9a5cff", "6d6bff", "4b8dff", "33b7ff", "2fd9d9", "36eab0", "5cf59a"]
PAL = FUR + INK + AUR + ["ff8fd8", "151033"]
F0, F1, F2, F3, F4 = [hx(h) for h in FUR]
K0, K1, K2, K3 = [hx(h) for h in INK]
A = [hx(h) for h in AUR]
PINK, DARK = hx("ff8fd8"), hx("151033")

cr = Creature(ID, (-40, -1, -34), (40, 66, 54), PAL,
              {"Eye": "4dffe0", "Crest": "ff7ae0", "Tip": "f2fffb", "Aurora": "6fffc8", "Mark": "8fb6ff"}, seed=5, res=1.4)
cr.face_bones = ("head",)
X, Y, Z, AX = cr.X, cr.Y, cr.Z, cr.AX
B = cr.bone_
B("body", None, (0, 25, 2))
B("head", "body", (0, 35, -12))
B("legFL", "body", (4.6, 22, -8))
B("legFR", "body", (-4.6, 22, -8))
B("legBL", "body", (5.6, 23, 10))
B("legBR", "body", (-5.6, 23, 10))

# ---- the body: a deep chest, a slim waist, a round rump, a big fluffy ruff round the neck
d = cr.ell((0, 27.5, -6), (7.6, 7.6, 7.6))
d = smin(d, cr.ell((0, 26, 2), (6.6, 6.4, 12)), 3)
d = smin(d, cr.ell((0, 26.5, 10.5), (7.2, 7, 6.6)), 3)
BODY = d < 0
cr.put(BODY, F0, "body")
RUFF = (cr.ell((0, 32, -9.5), (9.8, 7.6, 6.4)) < 0) & ~BODY
cr.put(RUFF, F0, "body")
for ang in range(-150, 151, 30):  # the ruff's fluffy points
    a = math.radians(ang + 90)
    base = (7 * math.cos(a), 32 + 6 * math.sin(a), -11)
    tip = (11.8 * math.cos(a), 32 + 9.6 * math.sin(a), -8.5)
    cr.put(cr.spike(base, tip, 2.2, mirror=False), F0, "body")
# the neck, up and forward to the head
cr.put(cr.chain([(0, 31, -8), (0, 36, -12)], [5.4, 4.8], mirror=False) & (cr.kind == 0), F0, "body")

# ---- legs: long and slender, on dark paws
cr.put2(cr.chain([(4.6, 23, -8), (4.9, 13, -9.5), (4.6, 3.5, -9.5)], [3.1, 2.5, 2.3]), F0, "legFL", "legFR")
cr.put2((cr.ell((5.6, 24, 10), (4.8, 7.2, 6.4)) < 0) & ~BODY, F0, "legBL", "legBR")
cr.put2(cr.chain([(5.6, 19, 12), (6, 11, 14.5), (5.6, 3.5, 12.5)], [3.2, 2.5, 2.3]), F0, "legBL", "legBR")
cr.put2(cr.ell((4.6, 1.6, -10.4), (2.9, 1.9, 3.3)) < 0, K2, "legFL", "legFR")
cr.put2(cr.ell((5.6, 1.6, 11.6), (2.9, 1.9, 3.3)) < 0, K2, "legBL", "legBR")

# ---- the head: big, a flat-ish face for the eyes, a fox snout, tall ears, cheek tufts
HEAD = (cr.ell((0, 40.5, -15), (7.8, 7, 7.4)) < 0) & ~cr.box(-9, 9, 39, 50, -30, -20.6, mirror=False)
HEAD |= cr.chain([(0, 38.2, -20), (0, 37, -27.5)], [4.2, 2.5], mirror=False)
cr.put(HEAD & (cr.kind == 0) | (HEAD & ~BODY), F0, "head")
EAR = cr.facet((4.4, 45, -14), (8.4, 57.5, -11.5), 3.9)
cr.put(EAR, F0, "head")
for base, tip in (((6.4, 38.5, -15), (12, 35.5, -13)), ((6.2, 36.5, -14), (11, 33, -10.5))):
    cr.put(cr.spike(base, tip, 2.1), F0, "head")
FURM = cr.kind == 1

# ---- nine tails: out of the rump, up and back in a flowing arc, the ends falling away behind; thick and fluffy
def bez(P, u):
    return P[0] * (1 - u) ** 3 + P[1] * 3 * u * (1 - u) ** 2 + P[2] * 3 * u * u * (1 - u) + P[3] * u ** 3


RADII = [2.3, 2.9, 3.4, 3.7, 3.8, 3.7, 3.4, 3.0, 2.3]
N = len(RADII)
order = [0, 8, 1, 7, 2, 6, 3, 5, 4]   # (the outer tails first, the middle ones last: they lie on top)
for i in order:
    s = (i - 4) / 4.0                    # -1 .. 1 across the sweep
    v = ((i * 5) % 9) / 8.0 - .5         # each tail's height in the spray (neighbours differ)
    c = 1 - abs(s)
    # a bundle rising out of the rump, arching up and back, then splaying wide so every tail ends on its own
    P = [Vector((s * 2.4, 27, 14)), Vector((s * 4.5, 37, 18)), Vector((s * 12, 48 + 7 * v + 3 * c, 28)),
         Vector((s * 26, 44 + 18 * v + 2 * c, 42 - 8 * abs(s)))]
    pts = [bez(P, k / (N - 1)) for k in range(N)]
    na, nb = "tail%da" % (i + 1), "tail%db" % (i + 1)
    B(na, "body", tuple(pts[0]))
    B(nb, na, tuple(pts[4]))
    for k in range(N - 1):
        seg = (cr.cap(tuple(pts[k]), tuple(pts[k + 1]), RADII[k], RADII[k + 1], mirror=False) <= 0) & ~BODY & (cr.kind == 0)
        u = (k + .5) / (N - 1)
        # white at the root, then the tail's own run of northern-lights colours (the next tail's run starts one on)
        col = F0 if u < .2 else A[(i + int((u - .2) / .55 * 3)) % len(A)]
        cr.put(seg, col, na if k < 4 else nb, p=cr.newpid(), l=int((v + .5) * 4))
        if k >= N - 2:
            cr.paint(seg, F0)
            cr.glow(seg, "Tip", nb)
        if k == 4:  # a streak of light along the top of the tail
            cr.glow(seg & cr.shell(1, seg) & (Y > (pts[k].y + pts[k + 1].y) / 2 + 1.8), "Aurora", nb)
    # a fluffy tuft on each side, mid-tail
    for k, sgn in ((3, 1), (5, -1)):
        c = pts[k]
        nrm = Vector((1, .2, -s * .3)).normalized() * sgn
        tuft = (cr.cap(tuple(c), tuple(c + nrm * 4.6 + Vector((0, 1.4, 0))), 2.1, .3, mirror=False) <= 0) & (cr.kind == 0)
        cr.put(tuft, F0 if k == 3 else A[(2 * i + 3) % len(A)], na if k < 4 else nb)

# ---- shading: soft plates on the fur (white, never grey)
sh = cr.shell(2) & (cr.kind == 1)
cr.plates(sh & FURM, [F0, F0, F1], count=40)
cr.paint(FURM & BODY & (Y < 21.5), F2)          # the belly in shadow
cr.paint(EAR & (Y > 53), K2)                    # ear tips
cr.paint(cr.facet((4.6, 45.8, -14.6), (8, 55, -12.2), 2.2) & (Z < -13.4), PINK)  # inner ear
cr.put(cr.ell((0, 38.4, -28.2), (1.6, 1.3, 1.0)) < 0, DARK, "head")              # the nose

# northern-lights markings: a band down the back, cheek marks, rings round the legs (the lower ones glow)
SURF = cr.surface()
BACKBAND = SURF & (cr.bone == cr.b("body")) & (AX < 2.6) & (Y > 29) & (Z > -4)
cr.paint(BACKBAND, A[1])
cr.paint(BACKBAND & (Z > 4), A[3])
cr.paint(BACKBAND & (Z > 10), A[5])
for yb, col in ((14, A[6]), (10, A[4]), (6.5, A[2])):
    ring = SURF & np.isin(cr.bone, [cr.b(n) for n in ("legFL", "legFR", "legBL", "legBR")]) & (np.abs(Y - yb) < .9)
    cr.paint(ring, col)
cr.glow(SURF & np.isin(cr.bone, [cr.b(n) for n in ("legFL", "legFR", "legBL", "legBR")]) & (np.abs(Y - 6.5) < .9) & (cr.kind == 1), "Mark")
cr.paint(SURF & (cr.bone == cr.b("head")) & (AX > 5.4) & (Y < 39) & (Y > 35.5) & (Z < -15), A[5])   # cheek marks

# ---- the face: large glowing eyes (slanted, outer corner high) in dark rims, an indigo stripe down the snout,
# the glowing crest on the brow
FACE = (cr.bone == cr.b("head")) & (cr.kind == 1) & (np.roll(cr.kind, 1, axis=2) == 0) & (Z < -17) & (Y > 37)  # the front-facing bricks
EYE = FACE & (AX > 1.9) & (AX < 6.4) & (Y > 40) & (Y < 44.4) & ((Y < 42.6) | (AX > 3.6))
SOCK = EYE.copy()
for ax_, s_ in ((0, 1), (0, -1), (1, 1), (1, -1)):
    SOCK |= np.roll(EYE, s_, axis=ax_)
cr.paint(SOCK & FACE & ~EYE, K3)
cr.glow(EYE, "Eye")
cr.paint(cr.box(-.66, .66, 39, 41, -30, -21, mirror=False), K1)
CREST = ((AX * 2.0 + np.abs(Y - 47) * .45) < 2.6) & (Z < -14) & (Z > -23)
cr.glow(CREST & (cr.kind > 0) & cr.surface(), "Crest")
cr.glow(cr.chain([(0, 45, -19), (0, 47.5, -15), (0, 48, -11)], [1.0, .9, .8], mirror=False) & cr.surface(), "Crest")

cr.finish(top_light=(.97, 1.03), seam=.86, highlight=None, under=.86)
cr.export(10.5, OUT, flying=True, render=RENDER, size_axes=("y",))
