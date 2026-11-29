# Frost Wyrm (Legendary; the saved creature id is FrostDragonHatchling): a full-grown armoured ice dragon, hovering. A
# long body of deep blue scales under silver armour plates with gold trim, a segmented pale belly, a long neck, a horned
# head with glowing blue eyes and frost in its jaws, a ridge of crystal spikes down its back and tail, clawed legs tucked
# under it, and two huge wings of crystal membrane on dark finger veins, edged with glowing frost.
# Run: python tools/pets/build_mythic.py FrostDragonHatchling     (design units: x right, y up, z back; it faces -z)
import math
ID = "FrostDragonHatchling"
SC = ["0e1f45", "17306a", "1f4590", "2a5bb0", "3b78cc", "5b98e0"]
PL = ["f4f9ff", "d6e6f8", "b2c8e6", "8aa3c8"]
BEL = ["dff2ff", "b8ddf6", "8fc2ea"]
CRY = ["e4fdff", "b0f5ff", "78e4fb", "44c9ef", "28a6d9"]
GOLD = ["ffe08a", "f2b947", "b8801f"]
PAL = SC + PL + BEL + CRY + GOLD + ["0a1024", "f6fbff"]
S0, S1, S2, S3, S4, S5 = [hx(h) for h in SC]
P0, P1, P2, P3 = [hx(h) for h in PL]
BE0, BE1, BE2 = [hx(h) for h in BEL]
C0, C1, C2, C3, C4 = [hx(h) for h in CRY]
G0, G1, G2 = [hx(h) for h in GOLD]
DARK, IVORY = hx("0a1024"), hx("f6fbff")
CT = [C0, C2, C1, C3, P0]

cr = Creature(ID, (-52, 8, -46), (52, 66, 54), PAL, {"Eye": "62dcff", "Frost": "9ff0ff", "Edge": "c6f8ff"}, seed=3, res=1.2)
X, Y, Z, AX = cr.X, cr.Y, cr.Z, cr.AX
B = cr.bone_
B("body", None, (0, 24, 2))
B("neck", "body", (0, 28, -11))
B("head", "neck", (0, 39, -22))
B("jaw", "head", (0, 38.5, -25))
B("tail1", "body", (0, 23, 17))
B("tail2", "tail1", (0, 21.5, 29))
B("tail3", "tail2", (2.5, 19, 38))
B("legFL", "body", (6, 20, -6))
B("legFR", "body", (-6, 20, -6))
B("legBL", "body", (6, 20, 12))
B("legBR", "body", (-6, 20, 12))
B("wingL", "body", (7, 30, -3))
B("wingL2", "wingL", (17, 40, -1))
B("wingR", "body", (-7, 30, -3))
B("wingR2", "wingR", (-17, 40, -1))

# ---- body: a deep chest, belly and hips
d = cr.ell((0, 25, -5), (8.8, 8.6, 9.2))
d = smin(d, cr.ell((0, 23, 5), (7.4, 7.4, 9.5)), 4)
d = smin(d, cr.ell((0, 23.5, 14), (6.4, 6.4, 6.5)), 3)
BODY = d < 0
cr.put(BODY, S3, "body")
# neck and head
NECK = cr.chain([(0, 28, -11), (0, 33, -16), (0, 38, -20), (0, 40, -23)], [5.4, 4.5, 3.9, 3.6], mirror=False) & ~BODY
cr.put(NECK, S3, "neck")
HEAD = (cr.ell((0, 41, -26), (4.4, 3.9, 5.2)) < 0) | cr.chain([(0, 40.5, -29), (0, 39.6, -35.5)], [3.1, 2.3], mirror=False)
cr.put(HEAD, S3, "head")
JAW = cr.chain([(0, 37.6, -26), (0, 37.0, -34.5)], [2.3, 1.6], mirror=False) & ~HEAD
cr.put(JAW, S2, "jaw")
# tail: back and curling down to the side, a crystal spade at the end
TP = [(0, 23, 17), (0, 22, 24), (0, 21.5, 29), (1, 20, 34), (2.5, 19, 38), (5, 17, 43), (8, 15, 46.5)]
TR = [5.6, 4.9, 4.4, 3.8, 3.2, 2.4, 1.6]
for k in range(len(TP) - 1):
    seg = (cr.cap(TP[k], TP[k + 1], TR[k], TR[k + 1], mirror=False) <= 0) & ~BODY
    cr.put(seg, S3, "tail1" if k < 2 else "tail2" if k < 4 else "tail3")
SPADE, _, _ = cr.tri((8, 15, 46.5), (13, 18.5, 52), (14, 11.5, 49), thick=1.4, mirror=False)
cr.put(SPADE, C2, "tail3")
# legs, tucked under, with ivory claws
cr.put2(cr.chain([(6, 20, -6), (8, 16.5, -10), (7.6, 15, -14)], [3.4, 2.6, 2.2]), S2, "legFL", "legFR")
cr.put2(cr.chain([(6, 21, 12), (8.5, 16.5, 15.5), (8.2, 15, 11.5)], [4.0, 2.8, 2.3]), S2, "legBL", "legBR")
for zc, yc, fwd in ((-14, 15, -1), (11.5, 15, -1)):
    for k in (-1, 0, 1):
        tip = (7.8 + k * 1.3, yc - 2.8, zc - 2.2)
        cr.put2(cr.spike((7.7 + k * 1.1, yc - .4, zc - .6), tip, .95), IVORY, "legFL" if zc < 0 else "legBL", "legFR" if zc < 0 else "legBR")

# ---- shading: scale plates on the body, neck, tail and legs
sh = cr.shell(2) & (cr.kind == 1)
cr.plates(sh & ~SPADE, [S2, S3, S3, S4], count=230)
# the belly: pale segmented plates down the underside of the neck, chest, belly and tail
belly_y = np.interp(Z, [-34, -22, -12, 0, 14, 26, 40], [36, 33, 20.5, 16.5, 18, 18.5, 16])
BELLY = sh & (Y < belly_y + 2.2) & (AX < 4.6) & ~np.isin(cr.bone, [cr.b(n) for n in ("legFL", "legFR", "legBL", "legBR", "jaw")])
cr.paint(BELLY, BE0, keep=True)
cr.paint(BELLY & (np.floor(Z / 2.6) % 2 == 0), BE1)
cr.paint(BELLY & (AX > 3.4), BE2)

# ---- armour: silver plates with gold trim over the back, shoulders and hips; plates down the neck and tail
ARM_SH = sh & (Y > belly_y + 5.5) & ~BELLY
for zc, w in ((-6, 9.2), (1.5, 8.6), (9, 8.2), (15.5, 7.2)):
    plate = ARM_SH & (np.abs(Z - zc) < 3.3) & (AX < w) & (np.isin(cr.bone, [cr.b("body")]))
    cr.paint(plate, P1, p=cr.newpid(), l=2, keep=True)
    cr.paint(plate & (np.abs(Z - zc) > 2.5), G1)
    cr.paint(plate & (AX < 1.4), P0)
for k in range(7):  # neck plates
    zc = -12 - k * 1.9
    cr.paint(ARM_SH & (cr.bone == cr.b("neck")) & (np.abs(Z - zc) < .8), P2, p=cr.newpid(), l=2, keep=True)
TOP = sh & (np.roll(cr.kind, -1, axis=1) == 0)
cr.paint(TOP & np.isin(cr.bone, [cr.b("tail1"), cr.b("tail2"), cr.b("tail3")]) & (AX < 2), P2)
# a gold collar where the neck meets the chest
cr.paint(sh & (cr.bone == cr.b("neck")) & (Z > -13) & (Z < -11.4), G1)

# ---- the head: brow plates, glowing eyes, frost horns, cheek spikes, frost in the jaws
cr.paint(sh & (cr.bone == cr.b("head")) & (Y > 43), P1)
cr.put(cr.box(2.4, 4.8, 40.4, 41.8, -30.4, -28.2), DARK, "head")
cr.glow(cr.box(2.9, 4.9, 40.7, 41.6, -30.6, -29.0), "Eye", "head")
cr.put(cr.box(1.6, 4.6, 42.0, 43.3, -31, -27), P0, "head", p=cr.newpid(), l=3)  # brow ridge
for base, tip, r in (((2.6, 43.5, -25), (5.5, 50.5, -16.5), 1.9), ((3.6, 42, -22.5), (8.5, 45, -15.5), 1.3), ((1.2, 44, -27.5), (2.2, 47.5, -24), .9)):
    m = cr.spike(base, tip, r)
    cr.put(m, C1, "head")
    cr.paint(m & (Z > -19.5), P0)
for z0 in (-24, -21.5):
    cr.put(cr.spike((3.8, 39.5, z0), (7, 39, z0 + 2.5), .8), P1, "head")
cr.glow(cr.box(-1.4, 1.4, 38.2, 39.0, -34, -28, mirror=False), "Frost", "head")
for k in range(4):
    zt = -34 + k * 1.6
    cr.put(cr.spike((2.0, 38.3, zt), (1.9, 37.2, zt), .45), IVORY, "head")

# ---- the spine: crystal spikes down the neck, back and tail
for zs in list(range(-18, 44, 3)):
    if zs < -11:
        bone, y0, x0 = "neck", np.interp(zs, [-20, -11], [41.5, 33]), 0
    elif zs < 17:
        bone, y0, x0 = "body", 31.5 - .1 * (zs + 11), 0
    else:
        k = 0 if zs < 24 else 1 if zs < 29 else 2 if zs < 38 else 3
        bone = "tail1" if zs < 29 else "tail2" if zs < 38 else "tail3"
        y0 = np.interp(zs, [p[2] for p in TP], [p[1] + r_ - .5 for p, r_ in zip(TP, TR)])
        x0 = float(np.interp(zs, [p[2] for p in TP], [p[0] for p in TP]))
    L = float(np.interp(zs, [-18, -8, 4, 20, 44], [3.2, 5.2, 6.6, 5.0, 2.6]))
    base, tip = (x0, y0 - .6, zs), (x0, y0 + L, zs + L * .55)
    m = cr.facet(base, tip, max(L * .3, .9), mirror=False)
    cr.put(m, C2, bone)
    cr.crystal_tones(m, base, tip, CT)

# ---- the wings: arm bones, finger veins, crystal membrane panels, a glowing frost edge
S_, E_, W_ = (7, 30, -3), (17, 40, -1), (26, 48, 2)
F = [(41, 59, 8), (47, 45, 14), (41, 32, 18), (28, 25, 17)]
H_ = (6, 27, 11)
MEM = np.zeros(cr.n, bool)
EDGE = np.zeros(cr.n, bool)
PANEL = np.zeros(cr.n, np.int16)
for k, (Pa, Pb, sc) in enumerate(((F[0], F[1], .16), (F[1], F[2], .18), (F[2], F[3], .18))):
    m, tt, aa = cr.tri(W_, Pa, Pb, thick=1.35, scallop=sc)
    MEM |= m
    EDGE |= m & (tt > 1 - sc * np.sin(np.pi * aa) ** 2 - .09)
    PANEL[m] = 1 + (k % 2)
for (Pa, Pb, Pc) in ((W_, F[3], H_), (E_, W_, H_), (S_, E_, H_)):
    m, tt, aa = cr.tri(Pa, Pb, Pc, thick=1.35)
    MEM |= m
    PANEL[m] = 3
MEM &= ~BODY
inner, _, _ = cr.tri(S_, E_, H_, thick=1.35)
cr.put2(MEM & inner, C2, "wingL", "wingR")
cr.put2(MEM & ~inner, C2, "wingL2", "wingR2")
# the membrane's crystal panels: two tones per finger panel, lighter towards the edge
cr.paint(MEM & (PANEL == 1), C1)
cr.paint(MEM & (PANEL == 2), C2)
cr.paint(MEM & (PANEL == 3), C3)
# bones over the membrane: a thick armoured arm, finger veins, a claw at the wrist
ARMB = cr.chain([S_, E_, W_], [2.4, 2.0, 1.7])
cr.put2(ARMB & cr.chain([S_, E_], [2.4, 2.0]), S2, "wingL", "wingR")
cr.put2(ARMB & ~cr.chain([S_, E_], [2.4, 2.0]), S2, "wingL2", "wingR2")
for f in F:
    cr.put2(cr.chain([W_, f], [1.3, .55]), S1, "wingL2", "wingR2")
cr.put2(cr.chain([W_, (W_[0] + 1, W_[1] + 4, W_[2] - 3)], [1.1, .3]), IVORY, "wingL2", "wingR2")
for t_ in np.linspace(.1, .9, 6):  # armour plates along the wing arm
    c = np.array(S_) + (np.array(W_) - np.array(S_)) * t_
    cr.paint(cr.ell(tuple(c + np.array((0, 1.2, 0))), (1.8, 1.4, 1.8)) < 0, P1, p=cr.newpid(), l=3, keep=True)
cr.glow2(EDGE & MEM & ~ARMB, "Edge", "wingL2", "wingR2")

cr.finish(top_light=(.9, 1.08), seam=.7, highlight=None)
cr.export(8.4, OUT, flying=True, render=RENDER, size_axes=("y",))
