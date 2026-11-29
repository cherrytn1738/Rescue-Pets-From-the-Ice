# Frost Wyrm (Legendary; the saved creature id is FrostDragonHatchling): a full-grown armoured ice dragon rearing up as
# it hovers. A bulky upright body of deep blue scales, its chest and belly covered in layered gold armour plates; a thick
# neck rising high to a big horned head with large glowing eyes under an armoured brow and frost in its jaws; clawed
# arms held up in front; strong hind legs hanging below with big ivory claws; silver armour plates with gold trim on the
# shoulders and hips; a ridge of crystal spikes from the head down the back and tail; two huge raised wings of thick
# crystal membrane on armoured finger bones, edged with glowing frost.
# Run: python tools/pets/build_mythic.py FrostDragonHatchling     (design units: x right, y up, z back; it faces -z)
import math
ID = "FrostDragonHatchling"
SC = ["0e1f45", "17306a", "1f4590", "2a5bb0", "3b78cc", "5b98e0"]
PL = ["f4f9ff", "d6e6f8", "b2c8e6", "8aa3c8"]
CRY = ["e4fdff", "b0f5ff", "78e4fb", "44c9ef", "28a6d9"]
GOLD = ["fff0b0", "ffd25e", "f2b947", "c98c24", "8a5a12"]
PAL = SC + PL + CRY + GOLD + ["0a1024", "f6fbff"]
S0, S1, S2, S3, S4, S5 = [hx(h) for h in SC]
P0, P1, P2, P3 = [hx(h) for h in PL]
C0, C1, C2, C3, C4 = [hx(h) for h in CRY]
G0, G1, G2, G3, G4 = [hx(h) for h in GOLD]
DARK, IVORY = hx("0a1024"), hx("f6fbff")
CT = [C0, C2, C1, C3, P0]

cr = Creature(ID, (-58, -1.2, -38), (58, 80, 52), PAL, {"Eye": "3fe6ff", "Frost": "9ff0ff", "Edge": "c6f8ff"}, seed=3, res=1.45)
cr.face_bones = ("head", "jaw")
X, Y, Z, AX = cr.X, cr.Y, cr.Z, cr.AX
B = cr.bone_
B("body", None, (0, 26, 4))
B("neck", "body", (0, 45, -4))
B("head", "neck", (0, 59, -13))
B("jaw", "head", (0, 57.5, -19))
B("tail1", "body", (0, 19, 12))
B("tail2", "tail1", (0, 12, 24))
B("tail3", "tail2", (5, 7, 35))
B("legFL", "body", (9, 39, -6))
B("legFR", "body", (-9, 39, -6))
B("legBL", "body", (8, 22, 3))
B("legBR", "body", (-8, 22, 3))
B("wingL", "body", (8, 44, 6))
B("wingL2", "wingL", (21, 55, 10))
B("wingR", "body", (-8, 44, 6))
B("wingR2", "wingR", (-21, 55, 10))

# ---- body: upright, a deep chest over a round belly, broad shoulders, heavy hips
d = cr.ell((0, 38, -2), (13, 11, 10.5))
d = smin(d, cr.ell((0, 28, 2), (12, 10.5, 10)), 5)
d = smin(d, cr.ell((0, 20, 6), (10, 7, 9)), 4)
d = smin(d, cr.ell((8.5, 42.5, 2), (6.5, 5.5, 7)), 3)          # shoulders
BODY = d < 0
cr.put(BODY, S3, "body")
# the neck: thick, rising up and forward from the chest
NPTS = [(0, 44, -4), (0, 50, -6), (0, 55, -9), (0, 59, -13)]
NECK = cr.chain(NPTS, [7, 6, 5.2, 4.8], mirror=False) & ~BODY
cr.put(NECK, S3, "neck")
# the head: a big blocky skull with a flat face (the eyes sit on it, facing forward), a strong snout below them, the
# lower jaw open a little
SKULL = (cr.ell((0, 64, -17.5), (8.8, 7.4, 8.8)) < 0) & cr.box(-7.8, 7.8, 57, 72, -25.4, -8, mirror=False)
SNOUT = cr.chain([(0, 60.6, -23), (0, 60.2, -34)], [3.9, 3], mirror=False)
HEAD = (SKULL | SNOUT) & ~NECK
cr.put(HEAD, S3, "head")
JAW = cr.chain([(0, 56.8, -20), (0, 56.4, -32.5)], [3.4, 2.5], mirror=False) & ~HEAD
cr.put(JAW, S2, "jaw")
# the tail: down behind, curling out to the side, a crystal spade at the end
TP = [(0, 19, 12), (0, 15, 18), (0, 12, 24), (1.5, 9, 30), (5, 7, 35), (9.5, 6, 40), (14, 7, 44)]
TR = [6.6, 5.8, 5, 4.2, 3.4, 2.6, 1.6]
for k in range(len(TP) - 1):
    seg = (cr.cap(TP[k], TP[k + 1], TR[k], TR[k + 1], mirror=False) <= 0) & ~BODY
    cr.put(seg, S3, "tail1" if k < 2 else "tail2" if k < 4 else "tail3")
SPADE, _, _ = cr.tri((14, 7, 44), (20, 11.5, 49), (20.5, 3, 47.5), thick=2.2, mirror=False)
cr.put(SPADE, C2, "tail3")

# ---- arms held up in front of the chest, clawed hands
ARMF = cr.chain([(9, 39, -6), (12.5, 33, -10), (11, 31, -16)], [4.4, 3.6, 3.1])
cr.put2(ARMF & ~BODY, S2, "legFL", "legFR")
cr.put2(cr.ell((10, 30.5, -17.5), (3, 2.4, 3)) < 0, S2, "legFL", "legFR")
for k in (-1, 0, 1):
    cr.put2(cr.spike((10 + k * 1.4, 30, -19.5), (10 + k * 1.8, 27, -21.5), 1.0), IVORY, "legFL", "legFR")
# hind legs: a big thigh, the shin down and back, a long foot with three ivory claws
cr.put2((cr.ell((10, 20, 1), (6.6, 8, 7.6)) < 0) & ~BODY, S3, "legBL", "legBR")
cr.put2(cr.chain([(10.5, 17, -2), (11.5, 10, -4), (11, 5, 1)], [5, 4, 3.2]), S2, "legBL", "legBR")
cr.put2(cr.chain([(10.5, 4.5, 1), (10.5, 2.4, -5)], [2.8, 2.4]), S2, "legBL", "legBR")
for k in (-1, 0, 1):
    cr.put2(cr.spike((10.5 + k * 1.9, 2.2, -6.5), (10.5 + k * 2.4, .4, -10), 1.15), IVORY, "legBL", "legBR")

# ---- shading: scale plates on every part
sh = cr.shell(2) & (cr.kind == 1)
cr.plates(sh & ~SPADE, [S2, S3, S3, S4], count=90)
TOPS = (cr.kind == 1) & (np.roll(cr.kind, -1, axis=1) == 0)

# ---- the front: layered gold armour bands down the throat, chest and belly (each band's lower edge in shadow)
FRONTZ = np.interp(Y, [0, 14, 22, 30, 38, 44, 50, 56], [0, 0, -1, -4, -5, -6, -8, -11])
FRONT = sh & (Z < FRONTZ + 1) & (AX < 8.6) & np.isin(cr.bone, [cr.b("body"), cr.b("neck")])
band = np.floor((Y - 14) / 3.6)
cr.paint(FRONT, G2, keep=True)
for k in range(14):
    bm = FRONT & (band == k)
    cr.paint(bm, G1 if k % 2 == 0 else G2, p=cr.newpid(), l=14 - k)
    cr.paint(bm & (np.abs(Y - (14 + 3.6 * k)) < 1.0), G3)                 # the band's lower edge
cr.paint(FRONT & (AX > 6.8), G3)
cr.paint(FRONT & (AX < 1.2), G0)                                           # a bright centre ridge

# ---- armour: silver plates with gold trim on the shoulders, hips and back; plates down the back of the neck
for c, r in (((8.5, 43.5, 2), (6.2, 4.8, 6.4)), ((9.5, 25, 3.5), (5.8, 5.4, 6.4))):
    m = (cr.ell(c, r) < 0) & ((cr.kind == 0) | (cr.bone == cr.b("body")))
    cr.put(m & ~(cr.ell(c, (r[0] - 1.4, r[1] - 1.4, r[2] - 1.4)) < 0) & (Z > c[2] - r[2] * .6), P1, "body", p=cr.newpid(), l=3, keep=True)
    cr.paint(m & (np.abs(cr.ell(c, r)) < .9) & (Y < c[1] - r[1] * .35), G1)
BACK = sh & (Z > np.interp(Y, [10, 30, 50, 60], [6, 7, 2, -6])) & np.isin(cr.bone, [cr.b("body"), cr.b("neck")]) & (AX < 5)
for k in range(10):
    cr.paint(BACK & (np.floor((Y - 18) / 3.4) == k), P2 if k % 2 else P1, p=cr.newpid(), l=3, keep=True)
cr.paint(BACK & (AX < 1.3), G1)
# the tail: silver plates along its top
cr.paint(TOPS & np.isin(cr.bone, [cr.b("tail1"), cr.b("tail2"), cr.b("tail3")]) & (AX < 2.6), P2)

# ---- the head: armoured brow, large glowing eyes facing forward, frost horns, cheek spikes, teeth, frost in the jaws
cr.paint(sh & (cr.bone == cr.b("head")) & (Y > 66.5), P1)
cr.paint(sh & (cr.bone == cr.b("head")) & (Y > 66.5) & (AX < 1.6), G1)
FACE = (cr.bone == cr.b("head")) & (cr.kind == 1) & (np.roll(cr.kind, 1, axis=2) == 0) & (Z < -20) & (Y > 61.5)  # front-facing bricks
EYE = FACE & (AX > 2.6) & (AX < 7.4) & (Y > 63) & (Y < 67.4) & ((Y < 65.4) | (AX > 4.2))   # big, slanted (inner corner low)
SOCK = EYE.copy()
for ax_, s_ in ((0, 1), (0, -1), (1, 1), (1, -1)):
    SOCK |= np.roll(EYE, s_, axis=ax_)
cr.paint(SOCK & FACE & ~EYE, DARK, p=0)
cr.glow(EYE, "Eye")
cr.put(cr.box(1.2, 8.2, 67.4, 69.4, -26.6, -22), P0, "head", p=cr.newpid(), l=4)         # the brow plate
cr.paint(cr.box(1.2, 8.2, 67.4, 68.2, -26.6, -22), G1)
cr.put(cr.ell((0, 63.6, -33.5), (2.4, 1.5, 2.2)) < 0, P1, "head", p=cr.newpid(), l=3)      # the nose plate
for base, tip, r in (((3.6, 67, -16), (8.5, 77, -4), 2.8), ((6, 64, -14), (12.5, 67, -5.5), 1.8), ((1.6, 69, -19), (2.6, 73.5, -14), 1.3)):
    m = cr.spike(base, tip, r)
    cr.put(m, C1, "head")
    cr.paint(m & (Z > tip[2] - 4), P0)
for z0 in (-21, -17.5):
    cr.put(cr.spike((6.6, 61, z0), (10.5, 60, z0 + 3), 1.1), P1, "head")
cr.glow(cr.box(-1.8, 1.8, 57.6, 58.8, -31, -22, mirror=False), "Frost", "head")
for k in range(5):
    zt = -31 + k * 1.9
    cr.put(cr.spike((2.4, 58.4, zt), (2.3, 56.6, zt), .65), IVORY, "head")
    cr.put(cr.spike((2.1, 56.4, zt + .9), (2.1, 58.2, zt + .9), .6), IVORY, "jaw")

# ---- the spine: crystal spikes from the back of the head down the neck, back and tail
spine = [(0, 63, -12), (0, 59, -9), (0, 55, -5.5), (0, 51, -2.5), (0, 47, 1), (0, 42.5, 6.5), (0, 37.5, 9), (0, 32, 10.5), (0, 26.5, 12),
         (0, 21, 16.5), (0, 17.5, 20.5), (0, 14.5, 25.5), (1.5, 11.5, 30.5), (5, 10, 35), (9.5, 9, 39.5)]
for k, (sx, sy, sz) in enumerate(spine):
    L = float(np.interp(k, [0, 3, 6, 10, 14], [3.6, 5.6, 7, 5, 2.6]))
    bone = "head" if k == 0 else "neck" if k < 5 else "body" if k < 10 else "tail1" if k < 11 else "tail2" if k < 13 else "tail3"
    base, tip = (sx, sy, sz), (sx, sy + L * .55, sz + L * .9)
    m = cr.facet(base, tip, max(L * .3, 1.0), mirror=False)
    cr.put(m, C2, bone)
    cr.crystal_tones(m, base, tip, CT)
    if 2 <= k <= 9:  # the big spikes glow at their points
        b2 = tuple(np.array(base) + (np.array(tip) - np.array(base)) * .6)
        cr.glow(cr.facet(b2, tip, max(L * .3, 1.0) * .6, mirror=False) & m, "Frost")

# ---- the wings: raised high and spread; thick armoured arm bones, finger veins, crystal membrane panels, frost edge
S_, E_, W_ = (8, 44, 6), (21, 55, 9), (31, 66, 11)
F = [(49, 75, 13.5), (54, 56, 15), (47, 39, 15), (33, 29, 14)]
H_ = (8, 31, 11)
MEM = np.zeros(cr.n, bool)
EDGE = np.zeros(cr.n, bool)
PANEL = np.zeros(cr.n, np.int16)
for k, (Pa, Pb, sc) in enumerate(((F[0], F[1], .16), (F[1], F[2], .18), (F[2], F[3], .18))):
    m, tt, aa = cr.tri(W_, Pa, Pb, thick=2.5, scallop=sc)
    MEM |= m
    EDGE |= m & (tt > 1 - sc * np.sin(np.pi * aa) ** 2 - .08)
    PANEL[m] = 1 + (k % 2)
for (Pa, Pb, Pc) in ((W_, F[3], H_), (E_, W_, H_), (S_, E_, H_)):
    m, tt, aa = cr.tri(Pa, Pb, Pc, thick=2.5)
    MEM |= m
    PANEL[m] = 3
MEM &= ~BODY & (cr.kind == 0)
inner, _, _ = cr.tri(S_, E_, H_, thick=2.5)
cr.put2(MEM & inner, C2, "wingL", "wingR")
cr.put2(MEM & ~inner, C2, "wingL2", "wingR2")
# the membrane's crystal panels: two tones per finger panel; a lighter streak across each
cr.paint(MEM & (PANEL == 1), C1)
cr.paint(MEM & (PANEL == 2), C2)
cr.paint(MEM & (PANEL == 3), C3)
# bones over the membrane: a thick armoured arm, finger veins, a claw at the wrist
ARMB = cr.chain([S_, E_, W_], [3.4, 2.8, 2.4])
cr.put2(ARMB & cr.chain([S_, E_], [3.4, 2.8]), S2, "wingL", "wingR")
cr.put2(ARMB & ~cr.chain([S_, E_], [3.4, 2.8]), S2, "wingL2", "wingR2")
for f in F:
    cr.put2(cr.chain([W_, f], [1.9, .8]), S1, "wingL2", "wingR2")
cr.put2(cr.spike(W_, (W_[0] + 1.5, W_[1] + 6, W_[2] - 3.5), 1.5), IVORY, "wingL2", "wingR2")
for t_ in np.linspace(.08, .92, 7):  # silver plates with gold rims along the wing arm
    c = np.array(S_) + (np.array(W_) - np.array(S_)) * t_
    pm = cr.ell(tuple(c + np.array((0, 1.6, -.4))), (2.6, 1.9, 2.6)) < 0
    cr.paint(pm, P1, p=cr.newpid(), l=3, keep=True)
    cr.paint(pm & (Y < c[1] + .8), G2)
cr.glow2(EDGE & MEM & ~ARMB, "Edge", "wingL2", "wingR2")

# glowing frost veins on the chest's sides and the thighs
SURF = cr.surface()
for pts in ([(8.2, 34, -6), (9.6, 30, -3), (9.4, 26, 0)], [(12.8, 22, -1), (13.4, 17, -2)]):
    cr.glow(cr.chain(pts, [.8] * len(pts)) & SURF & (cr.kind == 1), "Frost")

cr.finish(top_light=(.82, 1.1), seam=.55, highlight=1.12, under=.72)
cr.export(8.4, OUT, flying=True, render=RENDER, size_axes=("y",))
