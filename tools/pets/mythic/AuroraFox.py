# Aurora Kitsune (Mythic; the saved creature id is AuroraFox): a nine-tailed spirit fox. A snow-white fox on long slender
# legs, a fluffy ruff, a big head with tall ears, large glowing eyes, a dark nose and a glowing crest on its brow; soft
# northern-lights markings on its body and face (green, teal and purple); nine full, fluffy tails sweeping up and back
# behind it in a flowing arc, each running from white at the root through the northern lights' green, teal and purple
# (every tail in its own order) to a glowing white tip.
# The fur is pure white on purpose: Roblox's light tints it (pink at dusk, blue at night), so any grey or blue-grey tone
# reads as grey in game. The shading comes from the shapes and a few near-white tones only.
# Run: python tools/pets/build_mythic.py AuroraFox        (design units: x right, y up, z back; it faces -z)
import math
ID = "AuroraFox"
FUR = ["ffffff", "f4f8ff", "e6eefc"]
INK = ["6a55c8", "4b3aa0", "33277a", "21184f"]
AUR = ["5cf59a", "36eab0", "2fd9d9", "35b9e6", "9a5cff", "c07bff"]   # green, mint, teal, sky, purple, violet
SOFT = ["9ef0c0", "8fe8e6", "c9b0ff"]                                   # soft green, teal and purple markings
PAL = FUR + INK + AUR + SOFT + ["ff8fd8", "151033"]
F0, F1, F2 = [hx(h) for h in FUR]
K0, K1, K2, K3 = [hx(h) for h in INK]
A = [hx(h) for h in AUR]
SG, ST, SP = [hx(h) for h in SOFT]
PINK, DARK = hx("ff8fd8"), hx("151033")

cr = Creature(ID, (-40, -1, -34), (40, 66, 54), PAL,
              {"Eye": "4dffe0", "Crest": "ff7ae0", "Tip": "f2fffb", "Aurora": "6fffc8", "Mark": "a8fff0"}, seed=5, res=1.4)
cr.face_bones = ("head",)
cr.fur_glow = 0.7   # (the white fur glows a little in game, so it stays white at dusk and at night: build_pet_templates)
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

# ---- nine tails: out of the rump, up and back in a flowing arc (a plume behind it, not a fan to the sides), the ends
# curling up; full and fluffy, with fur locks along each one
def bez(P, u):
    return P[0] * (1 - u) ** 3 + P[1] * 3 * u * (1 - u) ** 2 + P[2] * 3 * u * u * (1 - u) + P[3] * u ** 3


RADII = [2.8, 3.6, 4.3, 4.7, 4.8, 4.6, 4.2, 3.5, 2.7]
N = len(RADII)
RUNS = [(0, 2, 4), (2, 4, 0), (4, 0, 2), (1, 3, 5), (3, 5, 1), (5, 1, 3), (0, 3, 4), (2, 5, 0), (4, 1, 2)]  # colours per tail
order = [0, 8, 1, 7, 2, 6, 3, 5, 4]   # (the outer tails first, the middle ones last: they lie on top)
ROOT = Vector((0, 28, 13))
for i in order:
    s = (i - 4) / 4.0                    # -1 .. 1 across the plume
    v = ((i * 5) % 9) / 8.0 - .5         # each tail's height in the plume (neighbours differ)
    # every tail its own way out of one bundle: spread across a cone behind and above the fox (side tails lower and
    # wider, the middle ones high), so all nine read from the side, the back and the front
    side = math.radians(48) * s
    rise = math.radians(44 + 46 * v - 8 * abs(s))
    d = Vector((math.sin(side), math.cos(side) * math.sin(rise), math.cos(side) * math.cos(rise))).normalized()
    reach = 29 - 7 * (v + .5) - 2 * abs(s)    # (the high ones shorter: the ears stay the top of the fox)
    end = ROOT + d * reach
    P = [ROOT + Vector((s * 1.6, 0, 0)), ROOT + Vector((s * 2.5, 8, 2)), end - d * 7 + Vector((0, 1.5, 0)),
         end + Vector((0, 3.5, 0))]     # (up out of the rump first, out along its way, the tip curling up)
    pts = [bez(P, k / (N - 1)) for k in range(N)]
    na, nb = "tail%da" % (i + 1), "tail%db" % (i + 1)
    B(na, "body", tuple(pts[0]))
    B(nb, na, tuple(pts[4]))
    run = RUNS[i]
    for k in range(N - 1):
        seg = (cr.cap(tuple(pts[k]), tuple(pts[k + 1]), RADII[k], RADII[k + 1], mirror=False) <= 0) & ~BODY & (cr.kind == 0)
        u = (k + .5) / (N - 1)
        # white at the root, then the tail's own run of three northern-lights colours, then the glowing white tip
        col = F0 if u < .25 else A[run[min(2, int((u - .25) / .5 * 3))]]
        cr.put(seg, col, na if k < 4 else nb, p=cr.newpid(), l=int((v + .5) * 4))
        if k >= N - 2:
            cr.paint(seg, F0)
            cr.glow(seg, "Tip", nb)
    # the tip: a fluffy flame of light, curling up and out
    d = (pts[-1] - pts[-2]).normalized()
    tip = pts[-1] + d * 3.2 + Vector((s * 1.2, 1.6, 0))
    cr.glow((cr.cap(tuple(pts[-1]), tuple(tip), 2.6, .5, mirror=False) <= 0) & (cr.kind == 0), "Tip", nb)
    # fur locks along the tail, alternating sides, in the colour of the fur there
    for k, sgn in ((2, 1), (3, -1), (5, 1), (6, -1)):
        c0 = pts[k]
        d = (pts[k + 1] - pts[k - 1]).normalized()
        side = d.cross(Vector((0, 1, 0)))
        side = (side.normalized() if side.length > 1e-3 else Vector((1, 0, 0))) * sgn
        lock = (cr.cap(tuple(c0), tuple(c0 + side * (RADII[k] + 2.4) - d * 1.8 + Vector((0, 1.2, 0))), 2.0, .3, mirror=False) <= 0) & (cr.kind == 0)
        u = k / (N - 1)
        cr.put(lock, F0 if u < .25 else A[run[min(2, int((u - .25) / .5 * 3))]], na if k < 4 else nb)

# ---- shading: soft plates on the fur (white, never grey)
sh = cr.shell(2) & (cr.kind == 1)
cr.plates(sh & FURM, [F0, F0, F0, F1], count=40)
cr.paint(FURM & BODY & (Y < 21.5), F1)          # the belly, a touch in shadow
cr.paint(EAR & (Y > 53), A[4])                  # ear tips, aurora purple
cr.paint(cr.facet((4.6, 45.8, -14.6), (8, 55, -12.2), 2.2) & (Z < -13.4), PINK)  # inner ear
cr.put(cr.ell((0, 38.4, -28.2), (1.6, 1.3, 1.0)) < 0, DARK, "head")              # the nose
LEGS = np.isin(cr.bone, [cr.b(n) for n in ("legFL", "legFR", "legBL", "legBR")])
cr.paint(LEGS & (Y < 3.4), SP)                  # soft lilac paws

# soft northern-lights markings: a wave along each flank, a band down the back, swirls on the shoulders and hips,
# marks under the eyes and up the brow to the crest
SURF = cr.surface()
BODYS = SURF & (cr.bone == cr.b("body"))
wave = 27 + 2.0 * np.sin(Z * .38 + 1)
FLANK = BODYS & (AX > 4.5) & (np.abs(Y - wave) < .9)
cr.paint(FLANK & (Z < -2), ST)
cr.paint(FLANK & (Z >= -2) & (Z < 7), SG)
cr.paint(FLANK & (Z >= 7), SP)
BACK = BODYS & (AX < 1.6) & (Y > 31) & (Z > -5) & (Z < 14)
cr.paint(BACK, SP)
cr.paint(BACK & (AX < .8), A[4])
for cz, col in ((-6, ST), (10.5, SG)):           # a swirl (a ring) on each shoulder and hip
    r = np.sqrt((Y - 27.5) ** 2 + (Z - cz) ** 2)
    cr.paint(BODYS & (AX > 5) & (np.abs(r - 3.1) < .6), col)
HEADS = SURF & (cr.bone == cr.b("head"))
cr.paint(HEADS & (AX > 4.6) & (AX < 7.6) & (Y > 35.6) & (Y < 39.4) & (Z < -14) & (Y > 35.6 + (AX - 4.6) * .6), ST)  # cheeks
cr.paint(HEADS & (AX > 5.6) & (Y > 37.2) & (Y < 38.6) & (Z < -16), SG)

# ---- the face: large glowing eyes (slanted, outer corner high) in dark rims, a soft lilac stripe down the snout,
# the glowing crest on the brow
FACE = (cr.bone == cr.b("head")) & (cr.kind == 1) & (np.roll(cr.kind, 1, axis=2) == 0) & (Z < -17) & (Y > 37)  # the front-facing bricks
EYE = FACE & (AX > 1.9) & (AX < 6.4) & (Y > 40) & (Y < 44.4) & ((Y < 42.6) | (AX > 3.6))
SOCK = EYE.copy()
for ax_, s_ in ((0, 1), (0, -1), (1, 1), (1, -1)):
    SOCK |= np.roll(EYE, s_, axis=ax_)
cr.paint(SOCK & FACE & ~EYE, K3)
cr.glow(EYE, "Eye")
cr.glow(FACE & (np.abs(AX - 3.4) < 1.0) & (np.abs(Y - 46.2) < .8), "Mark")   # a glowing dot over each eye
cr.paint(cr.box(-.66, .66, 39, 41, -30, -21, mirror=False), SP)
CREST = ((AX * 2.0 + np.abs(Y - 47) * .45) < 2.6) & (Z < -14) & (Z > -23)
cr.glow(CREST & (cr.kind > 0) & cr.surface(), "Crest")
cr.glow(cr.chain([(0, 45, -19), (0, 47.5, -15), (0, 48, -11)], [1.0, .9, .8], mirror=False) & cr.surface(), "Crest")

cr.finish(top_light=(.99, 1.01), seam=.95, highlight=None, under=.93)
cr.export(10.5, OUT, flying=True, render=RENDER, size_axes=("y",))
