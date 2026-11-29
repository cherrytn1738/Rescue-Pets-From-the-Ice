# Glacier Titan (Mythic; the saved creature id is SpiritWhale): a towering ice golem. A hunched, plated body of packed
# ice (a V-shaped chest on a narrow waist), boulder shoulders bursting with faceted crystals angled outward, a ridge of
# crystal spikes down its back, long arms ending in huge knuckled fists near the ground, a heavy brow over fierce
# glowing eyes, a roaring jaw with ice teeth, and a glowing crystal core in its chest with glowing cracks running out.
# Run: python tools/pets/build_mythic.py SpiritWhale        (design units: x right, y up, z back; it faces -z)
ID = "SpiritWhale"
ICE = ["f2fbff", "d6f1ff", "b4e2fb", "93d0f5", "72b9ec", "5aa0de", "4785c8", "3769ad", "2a5190", "1f3c72", "152a52", "0d1b38"]
CRY = ["e4fdff", "b0f5ff", "78e4fb", "44c9ef", "28a6d9"]
PAL = ICE + CRY + ["081226"]
SNOW, I1, I2, I3, I4, I5, I6, I7, I8, I9, I10, I11 = [hx(h) for h in ICE]
C0, C1, C2, C3, C4 = [hx(h) for h in CRY]
MOUTH = hx("081226")
CT = [C0, C2, C1, C3, SNOW]  # crystal faces: lit, side, side, shadow, tip

cr = Creature(ID, (-46, -1.5, -34), (46, 74, 30), PAL, {"Eye": "8ff4ff", "Core": "6af0ff", "Crack": "3cc8ff"}, seed=11, res=1.5)
X, Y, Z, AX = cr.X, cr.Y, cr.Z, cr.AX
B = cr.bone_
B("body", None, (0, 22, 1))
B("legL", "body", (11, 21, 1))
B("legR", "body", (-11, 21, 1))
B("armL", "body", (24, 46, 0))
B("foreL", "armL", (32, 33, -3))
B("armR", "body", (-24, 46, 0))
B("foreR", "armR", (-32, 33, -3))
B("head", "body", (0, 42, -7))
B("jaw", "head", (0, 40, -11))

# ---- the body: a V-shaped barrel chest with pecs, broad traps, a neck hump, a narrow waist
d = cr.ell((0, 35, 0), (20, 13.5, 12))
d = smin(d, cr.ell((0, 23, 2), (11.5, 8, 9)), 5)
d = smin(d, cr.ell((0, 43.5, 1.5), (24, 7.5, 11.5)), 5)
d = smin(d, cr.ell((0, 46, 5), (11, 5, 8)), 3)
d = smin(d, cr.ell((9, 36, -8), (9, 7, 5)), 2)
BODY = d < 0
cr.put(BODY, I4, "body")

# ---- legs: short pillars, wide apart, on blocky feet with three toes
LEG = cr.chain([(11, 21, 1), (12, 12, 0), (12.5, 6, -1)], [7.6, 6.8, 7])
cr.put2(LEG & ~BODY, I5, "legL", "legR")
FOOT = cr.box(4, 21, 0, 6.5, -12, 6) & (cr.ell((12.5, 2, -3), (9.5, 7.5, 11)) < 0)
cr.put2(FOOT, I6, "legL", "legR")
for k in range(3):
    xa = 5.4 + 4.8 * k
    cr.put2(cr.box(xa, xa + 4.2, 0, 4.4, -15.5, -9), I5, "legL", "legR", p=cr.newpid(), l=2)

# ---- arms: hanging out and forward, a thick forearm, a huge blocky fist near the ground
ARM = cr.chain([(24, 46, 0), (29, 39, -1.5), (32, 33, -3)], [7.6, 6.2, 5.8])
cr.put2(ARM, I4, "armL", "armR")
FORE = cr.chain([(32, 33, -3), (32, 25, -6), (31, 18, -9)], [6.2, 8, 8.8])
cr.put2(FORE, I5, "foreL", "foreR")
FIST = cr.box(21, 41.5, 1.5, 17.5, -21, 1) & (cr.ell((31, 9.5, -10), (11, 9, 11.5)) < 0)
cr.put2(FIST, I5, "foreL", "foreR")

# ---- shoulders: boulders of dark old ice, broader than tall
PAUL = cr.ell((27, 49.5, 1), (12, 8, 12)) < 0
cr.put2(PAUL, I7, "armL", "armR")

# ---- the head: thrust forward and low between the shoulders; a roaring jaw
HEAD = (cr.ell((0, 43.5, -13), (8.2, 7, 7.5)) < 0) & cr.box(-9.5, 9.5, 37, 51.5, -22, -5, mirror=False)
cr.put(HEAD, I3, "head")
JAW = cr.box(-6.8, 6.8, 33.5, 38.4, -22.5, -8, mirror=False) & (cr.ell((0, 36, -14.5), (8.2, 5, 9.5)) < 0)
cr.put(JAW, I4, "jaw")

# ---- shading: plates of ice in several tones over every part
sh = cr.shell(2) & (cr.kind == 1)
arms = np.isin(cr.bone, [cr.b("armL"), cr.b("armR"), cr.b("foreL"), cr.b("foreR")])
cr.plates(sh & (cr.bone == cr.b("body")), [I2, I3, I3, I4], count=110)
cr.plates(sh & arms & ~PAUL, [I3, I4, I4, I5], count=80)
cr.plates(sh & PAUL, [I4, I5, I5, I6], count=30, lift=1)
cr.plates(sh & np.isin(cr.bone, [cr.b("legL"), cr.b("legR")]), [I4, I5, I5, I6], count=40)
cr.plates(sh & (cr.bone == cr.b("head")), [I2, I3], count=18)
cr.plates(sh & (cr.bone == cr.b("jaw")), [I3, I4], count=8)
# frost on every upward ledge (a light rim that draws the shapes), snow caps up high
TOP = (cr.kind == 1) & (np.roll(cr.kind, -1, axis=1) == 0) & ~cr.keep
cr.paint(TOP & (Y > 44), SNOW)
cr.paint(TOP & (Y > 12) & (Y < 19) & arms, I1)

# knuckles: four raised blocks on each fist's front with dark gaps, snow on top
for k in range(4):
    xa = 21.8 + 4.9 * k
    cr.put2(cr.box(xa, xa + 4.1, 10, 16, -23, -16), I2, "foreL", "foreR", p=cr.newpid(), l=4)
    cr.paint(cr.box(xa, xa + 4.1, 14.8, 16, -23, -16), SNOW)
    cr.paint(cr.box(xa + 4.1, xa + 4.9, 3, 16, -23, -14), I10, p=0)
cr.paint(cr.box(21, 42, 6.4, 7.6, -23, -14), I10, p=0)

# the brow: a heavy ledge, the inner end lower (an angry V), small crown crystals, snow on top
cr.put(cr.box(2.5, 9, 46.5, 50, -23.5, -15) & ~cr.box(0, 4, 48.6, 51, -24, -14), I5, "head", p=cr.newpid(), l=3)
cr.put(cr.box(0, 4, 46.5, 48.6, -23.2, -15), I5, "head", p=cr.newpid(), l=3)
cr.paint(HEAD & (Y > 49.5), SNOW)
for base, tip, r in (((3.5, 49.5, -12), (6, 56, -9), 1.8), ((7, 48, -9), (11.5, 53, -6), 1.6), ((0, 50.5, -9), (0, 57, -6), 1.9)):
    m = cr.facet(base, tip, r)
    cr.put(m, C2, "head")
    cr.crystal_tones(m, base, tip, CT)

# eyes: dark sockets with slanted glowing slits (outer corner high)
cr.put(cr.box(1.4, 7.6, 42.6, 46.4, -23.3, -19), I11, "head")
for xa, xb, y in ((2.2, 4.8, 43.6), (3.8, 6.8, 44.9)):
    cr.glow(cr.box(xa, xb, y - .65, y + .65, -23.7, -21), "Eye", "head")

# the roar: the mouth cut open, a dark inside, a glowing throat, ice teeth top and bottom
CAV = cr.box(-5.2, 5.2, 37.6, 42, -24, -12, mirror=False)
cr.cut(CAV)
cr.put(cr.box(-5.2, 5.2, 37.6, 42, -13, -10.5, mirror=False), MOUTH, "head")
cr.put(cr.box(-5.2, 5.2, 42, 43.2, -23, -12, mirror=False), MOUTH, "head")
cr.glow(cr.box(-2.8, 2.8, 38.2, 41.2, -13.8, -12.5, mirror=False), "Core", "head")
for x in (-4, -1.4, 1.4, 4):
    cr.put(cr.spike((x, 42.3, -22.6), (x, 39.3, -22.6), 1.15, mirror=False), SNOW, "head")
for x in (-2.8, 0, 2.8):
    cr.put(cr.spike((x, 37.4, -21.8), (x, 40, -21.8), 1.05, mirror=False), I1, "jaw")

# shoulders: big faceted crystals bursting outward, snow on the boulders' tops
cr.paint(PAUL & (Y > 53.5), SNOW)
for base, tip, r in (((29, 53, 1), (43, 61.5, 2), 4.3), ((24, 55, -3), (31, 66.5, -10), 3.5), ((28.5, 54, 7), (36.5, 61.5, 16), 3.1),
                     ((21.5, 56, 4), (20.5, 64, 9.5), 2.5), ((34, 51, -5), (42, 54, -11), 2.2)):
    m = cr.facet(base, tip, r)
    cr.put2(m, C2, "armL", "armR")
    cr.crystal_tones(m, base, tip, CT)
# a ridge of crystals down the back (seen behind the head from the front)
for base, tip, r in (((0, 46, 8), (0, 63, 15), 3.6), ((8, 45, 8), (12.5, 60, 15.5), 3.0), ((5, 37, 10.5), (8.5, 49, 19), 2.6),
                     ((0, 31, 10), (0, 41, 19.5), 2.3), ((10, 35, 8.5), (15.5, 42, 15.5), 1.9), ((15, 44, 5), (19, 55, 9), 2.2)):
    m = cr.facet(base, tip, r)
    cr.put(m, C2, "body")
    cr.crystal_tones(m, base, tip, CT)
# small crystals on the forearms
for base, tip, r in (((37, 27, -4), (43, 31, -1), 1.9), ((35, 21, 0), (38, 25, 6), 1.6)):
    m = cr.facet(base, tip, r)
    cr.put2(m, C2, "foreL", "foreR")
    cr.crystal_tones(m, base, tip, CT)

# the core: a glowing diamond in the chest, a crystal frame round it, glowing cracks running out
DIA = AX + np.abs(Y - 34) * .8
FRONT = (Z < -5) & (Z > -17)
cr.put(FRONT & (DIA < 7) & (cr.ell((0, 35, 0), (18.6, 13.6, 12.4)) < 0) & (cr.kind == 0) | (FRONT & (DIA < 7) & (cr.bone == cr.b("body")) & (cr.kind == 1)), C3, "body", p=cr.newpid(), l=4)
cr.paint(FRONT & (DIA < 7) & (DIA > 5.6), C1)
cr.glow(FRONT & (DIA < 4.6) & (cr.kind > 0), "Core")
SURF = cr.surface()
for pts in ([(3.5, 38, -12), (8, 42, -10), (12.5, 45, -7)], [(4, 30, -12), (9, 26.5, -9), (12, 22.5, -6)], [(5.5, 34, -12), (12, 34, -10), (16.5, 32, -5)],
            [(0, 29, -11), (1.5, 24, -9)]):
    cr.glow(cr.chain(pts, [.9, .8, .7][:len(pts)]) & SURF & (cr.bone == cr.b("body")) & (cr.kind == 1), "Crack")
# cold blue cracks on the arms and legs (dark)
for pts in ([(28, 42, -7), (30.5, 38, -7.5), (31.5, 35, -8)], [(34, 24, -13), (32.5, 20, -15)], [(16, 14, -7), (15, 10, -8)]):
    cr.paint(cr.chain(pts, [.8, .7, .7][:len(pts)]) & SURF, I9, p=0)

cr.finish(top_light=(1.0, 1.0), seam=.66, highlight=1.1)
cr.export(10.5, OUT, flying=False, render=RENDER, size_axes=("y",))
