# Aurora Kitsune (Mythic; the saved creature id is AuroraFox): a nine-tailed spirit fox. A slender white fox with
# deep indigo markings, tall pointed ears, cheek tufts, glowing teal eyes and a glowing crest on its brow, floating with
# its paws tucked; nine big fluffy tails rising behind it in a layered bouquet like flames, each white at the root and
# running through the northern lights' colours (every tail in its own order, so they shimmer differently) to a
# glowing tip, with glowing markings along its legs.
# Run: python tools/pets/build_mythic.py AuroraFox        (design units: x right, y up, z back; it faces -z)
import math
ID = "AuroraFox"
FUR = ["fdfcff", "f0edff", "ddd7fa", "c4bbf0", "a59ae0"]
INK = ["6a55c8", "4b3aa0", "33277a", "21184f"]
AUR = ["c07bff", "9a5cff", "6d6bff", "4b8dff", "33b7ff", "2fd9d9", "36eab0", "5cf59a"]
PAL = FUR + INK + AUR + ["ff8fd8", "151033"]
F0, F1, F2, F3, F4 = [hx(h) for h in FUR]
K0, K1, K2, K3 = [hx(h) for h in INK]
A = [hx(h) for h in AUR]
PINK, DARK = hx("ff8fd8"), hx("151033")

cr = Creature(ID, (-40, 1, -36), (40, 76, 36), PAL,
              {"Eye": "8dfff0", "Crest": "ff7ae0", "Tip": "b8ffe0", "Aurora": "6fffc8", "Mark": "8fb6ff"}, seed=5, res=1.25)
X, Y, Z, AX = cr.X, cr.Y, cr.Z, cr.AX
B = cr.bone_
B("body", None, (0, 22, 2))
B("head", "body", (0, 31, -12))
B("legFL", "body", (4.3, 18, -9))
B("legFR", "body", (-4.3, 18, -9))
B("legBL", "body", (5.4, 19, 10))
B("legBR", "body", (-5.4, 19, 10))

# ---- the body: a slender chest and belly, a fluffy ruff round the neck
d = cr.ell((0, 22, 2), (6.8, 7, 13))
d = smin(d, cr.ell((0, 25.5, -7.5), (7.4, 8, 7.4)), 3)
d = smin(d, cr.ell((0, 23.5, 10.5), (7.2, 7.2, 6.6)), 3)
BODY = d < 0
cr.put(BODY, F1, "body")
cr.put((cr.ell((0, 28.5, -10), (9.5, 7.5, 6)) < 0) & ~BODY, F0, "body")
for ang in range(-150, 151, 30):  # the ruff's fluffy points
    a = math.radians(ang + 90)
    base = (7 * math.cos(a), 28.5 + 6 * math.sin(a), -11)
    tip = (11.5 * math.cos(a), 28.5 + 9.5 * math.sin(a), -8.5)
    cr.put(cr.spike(base, tip, 2.1, mirror=False), F0, "body")

# ---- legs: slim, paws tucked (it floats)
cr.put2(cr.chain([(4.3, 19, -9), (4.6, 12, -11), (4.3, 7.5, -14)], [2.9, 2.4, 2.3]), F1, "legFL", "legFR")
cr.put2((cr.ell((5.4, 20, 10), (4.6, 6.8, 6)) < 0) & ~BODY, F1, "legBL", "legBR")
cr.put2(cr.chain([(5.4, 17, 11.5), (5.7, 11, 14.5), (5.3, 7.5, 11)], [3.1, 2.4, 2.3]), F1, "legBL", "legBR")

# ---- the head: a fox skull, a long snout, tall ears, cheek tufts
HEAD = (cr.ell((0, 33, -14), (6.8, 6.3, 6.8)) < 0)
HEAD |= cr.chain([(0, 31.6, -17.5), (0, 30.4, -24.5)], [4.0, 2.5], mirror=False)
cr.put(HEAD, F0, "head")
EAR = cr.facet((4.2, 37, -13), (8, 48.5, -10), 3.5)
cr.put(EAR, F1, "head")
for base, tip in (((6, 31, -14), (11.5, 28, -12)), ((6, 29, -13), (10.5, 25.5, -9.5))):
    cr.put(cr.spike(base, tip, 1.9), F0, "head")
FURM = cr.kind == 1

# ---- nine tails: each out of the rump, back, then up and out in a curve that curls forward at a pointed tip; fat and
# fluffy in the middle; white at the root, then the northern lights (each tail starting its colours somewhere else)
def bez(P, u):
    return P[0] * (1 - u) ** 3 + P[1] * 3 * u * (1 - u) ** 2 + P[2] * 3 * u * u * (1 - u) + P[3] * u ** 3


RADII = [2.3, 2.9, 3.4, 3.7, 3.8, 3.6, 3.0, 2.0, .7]
N = len(RADII)
for i in range(9):
    s = (i - 4) / 4.0                    # -1 .. 1 across the fan
    up = 1.0 - .28 * abs(s)              # the middle ones tallest
    layer = (i % 2) * 2 - 1              # alternate tails a little in front or behind
    P = [Vector((s * 2, 24, 13)), Vector((s * 4, 31 * up + 4, 24 + layer)), Vector((s * 15, 54 * up, 21 + 2 * layer)), Vector((s * 23, 60 * up - 4, 12 + 2 * layer))]
    pts = [bez(P, k / (N - 1)) for k in range(N)]
    na, nb = "tail%da" % (i + 1), "tail%db" % (i + 1)
    B(na, "body", tuple(pts[0]))
    B(nb, na, tuple(pts[4]))
    for k in range(N - 1):
        seg = (cr.cap(tuple(pts[k]), tuple(pts[k + 1]), RADII[k], RADII[k + 1], mirror=False) <= 0) & ~BODY
        u = (k + .5) / (N - 1)
        col = F0 if u < .2 else F1 if u < .3 else A[(int((u - .3) / .7 * 5) + 2 * i) % len(A)]
        cr.put(seg, col, na if k < 4 else nb)
        if k == N - 2:
            cr.glow(seg, "Tip", nb)
        if k == 5:  # a streak of light along the top of the tail
            cr.glow(seg & cr.shell(1, seg) & (Y > (pts[k].y + pts[k + 1].y) / 2 + 1.5), "Aurora", nb)
    # two fluffy tufts on the sides
    for k, sgn in ((3, 1), (5, -1)):
        c = pts[k]
        nrm = Vector((1, -s * .3, 0)).normalized() * sgn
        tuft = (cr.cap(tuple(c), tuple(c + nrm * 4.4 + Vector((0, 1.2, 0))), 1.9, .3, mirror=False) <= 0) & (cr.kind == 0)
        cr.put(tuft, cr.col[tuple(np.argwhere(cr.bone == cr.b(na if k < 4 else nb))[0])] if False else (F1 if k == 3 else A[(2 * i + 3) % len(A)]), na if k < 4 else nb)

# ---- shading: soft plates on the fur; a frosty light edge on top of the tails
sh = cr.shell(2) & (cr.kind == 1)
cr.plates(sh & FURM, [F0, F1, F1, F2], count=30)
cr.paint(EAR & (Y > 44), K2)
cr.paint(cr.facet((4.4, 37.6, -13.6), (7.6, 46.5, -11), 2.1) & (Z < -12.4), PINK)  # inner ear
cr.put(cr.ell((0, 30.8, -25.7), (1.5, 1.2, 1.0)) < 0, DARK, "head")  # the nose
cr.put2(cr.ell((4.3, 6.6, -15.6), (2.8, 2.1, 3.1)) < 0, K2, "legFL", "legFR")  # paws
cr.put2(cr.ell((5.3, 6.6, 9.4), (2.8, 2.1, 3.1)) < 0, K2, "legBL", "legBR")

# markings: indigo round the eyes and down the snout, glowing marks on the legs, the crest on the brow
cr.paint(cr.box(2.2, 6.6, 32.8, 35, -21, -18), K2)
cr.put(cr.box(2.3, 5.2, 33.3, 34.7, -21.4, -20), K3, "head")
cr.glow(cr.box(2.7, 4.8, 33.4, 34.6, -21.8, -20.6), "Eye", "head")
cr.paint(cr.box(0, 1.5, 31.5, 34.5, -26.5, -21), K1)
CREST = ((AX * 1.5 + np.abs(Y - 38) * .7) < 2.8) & (Z < -16.5) & (Z > -21)
cr.glow(CREST & (cr.kind > 0), "Crest")
cr.glow(cr.chain([(0, 36.5, -19), (0, 39.5, -15), (0, 40.5, -11)], [.9, .8, .7], mirror=False) & cr.surface(), "Crest")
SURF = cr.surface()
for pts in ([(5.5, 15, -11.5), (5.3, 10.5, -12.7)], [(7, 15.5, 14.2), (6.5, 11, 15.5)], [(6.7, 21, -3), (7.2, 24, 4), (7, 22, 11)]):
    cr.glow(cr.chain(pts, [.8] * len(pts)) & SURF, "Mark")
cr.paint(BODY & (Y < 17.5), F2)  # the belly in shadow

cr.finish(top_light=(.94, 1.04), seam=.92, highlight=None)
cr.export(10.5, OUT, flying=True, render=RENDER, size_axes=("y",))
