# Glacier Titan (Mythic; the saved creature id is SpiritWhale): a towering ice golem. A broad barrel chest of packed ice
# plates with a glowing crystal core and glowing cracks running out of it; a big blocky head held up above the shoulders
# with a heavy angry brow, big fierce glowing eyes in dark sockets and a roaring jaw full of ice teeth; boulder shoulders
# bursting with faceted crystals; arms that hang beside the body (thick forearms, knuckled fists at hip height); short
# pillar legs on toed feet; a ridge of crystals down the back.
# Run: python tools/pets/build_mythic.py SpiritWhale        (design units: x right, y up, z back; it faces -z)
ID = "SpiritWhale"
ICE = ["f2fbff", "d6f1ff", "b4e2fb", "93d0f5", "72b9ec", "5aa0de", "4785c8", "3769ad", "2a5190", "1f3c72", "152a52", "0d1b38"]
CRY = ["e4fdff", "b0f5ff", "78e4fb", "44c9ef", "28a6d9"]
PAL = ICE + CRY + ["081226"]
SNOW, I1, I2, I3, I4, I5, I6, I7, I8, I9, I10, I11 = [hx(h) for h in ICE]
C0, C1, C2, C3, C4 = [hx(h) for h in CRY]
MOUTH = hx("081226")
CT = [C0, C2, C1, C3, SNOW]  # crystal faces: lit, side, side, shadow, tip

cr = Creature(ID, (-46, -1.5, -34), (46, 80, 30), PAL, {"Eye": "4ff0ff", "Core": "6af0ff", "Crack": "3cc8ff"}, seed=11, res=1.5)
cr.face_bones = ("head", "jaw")
X, Y, Z, AX = cr.X, cr.Y, cr.Z, cr.AX
B = cr.bone_
B("body", None, (0, 24, 2))
B("legL", "body", (11, 22, 2))
B("legR", "body", (-11, 22, 2))
B("armL", "body", (25, 50, 1))
B("foreL", "armL", (31, 37, 0))
B("armR", "body", (-25, 50, 1))
B("foreR", "armR", (-31, 37, 0))
B("head", "body", (0, 54, -2))
B("jaw", "head", (0, 53, -5))

# ---- the body: a broad barrel chest with pecs and traps, a hump behind the head, a narrower waist and hips
d = cr.ell((0, 38, 0), (20.5, 13.5, 12.5))
d = smin(d, cr.ell((0, 26, 2), (13, 8, 10)), 5)
d = smin(d, cr.ell((0, 48, 1.5), (23, 7, 12)), 5)
d = smin(d, cr.ell((0, 52, 6), (12, 5, 8)), 3)
d = smin(d, cr.ell((9, 40.5, -8), (9.5, 8, 5.5)), 2.5)
d = smin(d, cr.ell((0, 30, -7), (9, 6, 5)), 2)
BODY = d < 0
cr.put(BODY, I4, "body")

# ---- legs: short pillars, wide apart, on blocky feet with three toes
LEG = cr.chain([(11, 22, 2), (12, 13, 0), (12.5, 6, -1)], [7.6, 7, 7.2])
cr.put2(LEG & ~BODY, I5, "legL", "legR")
FOOT = cr.box(4, 21, 0, 6.5, -12, 6) & (cr.ell((12.5, 2, -3), (9.5, 7.5, 11)) < 0)
cr.put2(FOOT, I6, "legL", "legR")
for k in range(3):
    xa = 5.4 + 4.8 * k
    cr.put2(cr.box(xa, xa + 4.2, 0, 4.4, -15.5, -9), I5, "legL", "legR", p=cr.newpid(), l=2)

# ---- arms: hanging beside the body; an upper arm, a thicker forearm, a knuckled fist at hip height
ARM = cr.chain([(25, 50, 1), (29, 43, .5), (31, 37, 0)], [6.4, 5.4, 5.0])
cr.put2(ARM, I4, "armL", "armR")
FORE = cr.chain([(31, 37, 0), (32, 31, -2), (32.5, 26, -4)], [5.2, 5.9, 6.4])
cr.put2(FORE, I5, "foreL", "foreR")
FIST = (cr.ell((32.5, 20.5, -5), (8, 7.4, 8)) < 0) & cr.box(24.6, 40.6, 13.4, 28, -13, 3)
cr.put2(FIST, I5, "foreL", "foreR")

# ---- shoulders: boulders of dark old ice
PAUL = cr.ell((26, 51.5, 1), (9.5, 7.5, 10.5)) < 0
cr.put2(PAUL, I7, "armL", "armR")

# ---- the head: a big rounded block held up above the shoulders, a flat face; the jaw under it, jutting forward
HEAD = (cr.ell((0, 61.5, -5), (12.8, 11, 11.5)) < 0) & cr.box(-10.6, 10.6, 53.5, 71, -16, 3.5, mirror=False)
cr.put(HEAD, I3, "head")
JAW = (cr.ell((0, 49, -8), (10.5, 7.5, 10.5)) < 0) & cr.box(-9.2, 9.2, 43.5, 52.5, -18, -1, mirror=False)
cr.put(JAW, I4, "jaw")

# ---- shading: plates of ice in several tones over every part
sh = cr.shell(2) & (cr.kind == 1)
arms = np.isin(cr.bone, [cr.b("armL"), cr.b("armR"), cr.b("foreL"), cr.b("foreR")])
cr.plates(sh & (cr.bone == cr.b("body")), [I2, I3, I3, I4, I5], count=60)
cr.plates(sh & arms & ~PAUL, [I3, I4, I4, I5], count=40)
cr.plates(sh & PAUL, [I5, I6, I6, I7], count=26, lift=1)
cr.plates(sh & np.isin(cr.bone, [cr.b("legL"), cr.b("legR")]), [I4, I5, I5, I6], count=24)
cr.plates(sh & (cr.bone == cr.b("head")), [I2, I2, I3], count=14)
cr.plates(sh & (cr.bone == cr.b("jaw")), [I5, I6], count=10)
# frost on every upward ledge (a light rim that draws the shapes), snow caps up high
TOP = (cr.kind == 1) & (np.roll(cr.kind, -1, axis=1) == 0) & ~cr.keep
cr.paint(TOP & (Y > 56) & (cr.bone != cr.b("head")), SNOW)
cr.paint(TOP & (cr.bone == cr.b("head")), I1)
cr.paint(TOP & arms & (Y < 30), I1)

# knuckles: four raised blocks across each fist's front with dark gaps, frost on top
for k in range(4):
    xa = 25.2 + 3.7 * k
    cr.put2(cr.box(xa, xa + 3.1, 15, 24.5, -14.6, -9), I2, "foreL", "foreR", p=cr.newpid(), l=4)
    cr.paint(cr.box(xa, xa + 3.1, 23, 24.5, -14.6, -9), SNOW)
    cr.paint(cr.box(xa + 3.1, xa + 3.7, 14, 24.5, -14.6, -8), I10, p=0)
# a glowing crack across the back of each hand
cr.glow2(cr.box(26, 39, 26.5, 27.5, -9, -4) & cr.surface(), "Crack", "foreL", "foreR")

# ---- the face: an angry brow (the inner ends lower), big glowing eyes in dark sockets, a nose ridge
cr.put(cr.box(4.2, 9.8, 63.2, 66.2, -17.6, -12), I5, "head", p=cr.newpid(), l=3)
cr.put(cr.box(.6, 4.4, 62, 65, -17.6, -12), I5, "head", p=cr.newpid(), l=3)
cr.paint(cr.box(0, 10, 65, 66.5, -18, -12), SNOW)
# the eyes: big slanted wedges (inner corner low, outer corner high), glowing, in dark sockets that follow their shape
EYE = (AX > 1.5) & (AX < 9) & (Y > 57) & (Y < 62) & (Y < 58.5 + (AX - 1.5) * .75) & (Y > 57 + (AX - 6.5)) & (Z < -14.5) & (Z > -17)
SOCK = EYE.copy()
for ax_, s_ in ((0, 1), (0, -1), (1, 1), (1, -1)):
    SOCK |= np.roll(EYE, s_, axis=ax_)
cr.put(SOCK & ~EYE, I11, "head")
cr.put(EYE, I11, "head")
cr.glow(EYE, "Eye", "head")
cr.put(cr.box(-1.4, 1.4, 56, 62.6, -17.4, -14, mirror=False), I2, "head")              # the nose ridge between them
# crown crystals on the head, swept back
for base, tip, r in (((0, 68, -6), (0, 78, -1), 2.5), ((5.5, 67, -5), (9.5, 74.5, 0), 2.0), ((7.5, 64, -1), (12.5, 69, 4), 1.6)):
    m = cr.facet(base, tip, r)
    cr.put(m, C2, "head")
    cr.crystal_tones(m, base, tip, CT)
cr.glow(cr.facet((0, 74.5, -2.8), (0, 78, -1), 1.2, mirror=False) & (cr.kind > 0), "Core", "head")

# ---- the roar: the mouth cut open between the upper lip and the jaw, a dark inside, a glowing throat, ice teeth
CAV = cr.box(-7.4, 7.4, 49, 56.2, -19.5, -9, mirror=False)
cr.cut(CAV)
cr.put(cr.box(-7.4, 7.4, 49, 56.2, -10, -7, mirror=False), MOUTH, "head")
cr.glow(cr.box(-2.6, 2.6, 49, 50.6, -11.2, -9.2, mirror=False), "Crack", "head")  # a faint cold light deep in the throat
for x in (-5.4, -1.8, 1.8, 5.4):                                                        # upper fangs
    cr.put(cr.spike((x, 56.4, -16.2), (x, 52.4, -16.2), 1.4, mirror=False), SNOW, "head")
for x in (-3.6, 3.6):                                                                # lower teeth
    cr.put(cr.spike((x, 48.6, -16.2), (x, 52.4, -16.2), 1.35, mirror=False), SNOW, "jaw")
cr.paint(cr.box(-9.4, 9.4, 42, 45.5, -18.5, -1, mirror=False) & (cr.bone == cr.b("jaw")), I6)  # the chin's shadow

# ---- shoulders: big faceted crystals bursting up and out, snow on the boulders' tops
cr.paint(PAUL & (Y > 56), SNOW)
for base, tip, r in (((28, 55, 1), (41, 65.5, 2), 4.2), ((22.5, 56, -2), (26, 69.5, -7), 3.3), ((28.5, 55, 7), (36, 63.5, 15), 3.0),
                     ((20.5, 56.5, 5), (19.5, 64, 10.5), 2.4), ((33.5, 52, -5), (41, 55.5, -11), 2.1)):
    m = cr.facet(base, tip, r)
    cr.put2(m, C2, "armL", "armR")
    cr.crystal_tones(m, base, tip, CT)
    b2 = tuple(np.array(base) + (np.array(tip) - np.array(base)) * .62)
    cr.glow(cr.facet(b2, tip, r * .5) & m, "Core")  # the crystal's glowing point
# a ridge of crystals down the back (it shows behind the head from the front)
for base, tip, r in (((0, 52, 9), (0, 66, 17), 3.4), ((9, 49, 9), (13.5, 61, 16), 2.8), ((5, 40, 10.5), (8.5, 51, 19), 2.5),
                     ((0, 33, 10), (0, 43, 19.5), 2.3), ((11, 37, 8.5), (16.5, 44, 15.5), 1.9)):
    m = cr.facet(base, tip, r)
    cr.put(m, C2, "body")
    cr.crystal_tones(m, base, tip, CT)
# small crystals on the forearms and the knees
for base, tip, r in (((36, 30, -3), (42, 34, 0), 1.9), ((34.5, 27, 1), (37.5, 31, 7), 1.6)):
    m = cr.facet(base, tip, r)
    cr.put2(m, C2, "foreL", "foreR")
    cr.crystal_tones(m, base, tip, CT)
for base, tip, r in (((14, 14, -6), (16, 18, -10), 1.6),):
    m = cr.facet(base, tip, r)
    cr.put2(m, C2, "legL", "legR")
    cr.crystal_tones(m, base, tip, CT)

# ---- the core: a glowing diamond standing out of the chest in a crystal frame, glowing cracks running out of it
DIA = AX + np.abs(Y - 38) * .8
BIG = cr.ell((0, 38, -.5), (21.5, 14.5, 13.8)) < 0
FRONT = (Z < -6) & (Z > -18)
cr.put(FRONT & (DIA < 8) & BIG & ((cr.kind == 0) | (cr.bone == cr.b("body"))), C3, "body", p=cr.newpid(), l=4, keep=True)
cr.paint(FRONT & (DIA < 8) & (DIA > 6), C1)
cr.glow(FRONT & (DIA < 5.6) & (cr.kind > 0), "Core")
SURF = cr.surface()
for pts in ([(4, 42, -12), (9, 46, -10), (14, 48.5, -7)], [(4, 33, -12), (9, 29, -9), (12, 24.5, -6)], [(6, 38, -12), (13, 38, -10), (18, 36, -5)],
            [(0, 31, -11), (1.5, 25, -9)], [(-1.5, 45, -11), (-1, 50, -9)]):
    cr.glow(cr.chain(pts, [1.0, .9, .8][:len(pts)], mirror=len(pts) == 3) & SURF & (cr.bone == cr.b("body")) & (cr.kind == 1), "Crack")
# glowing runes down the forearms and shins
cr.glow2(cr.chain([(32.6, 35, -5.6), (33.4, 30, -7.4)], [.9, .8]) & SURF & arms, "Crack", "foreL", "foreR")
cr.glow2(cr.chain([(12.5, 16, -7.6), (13, 9, -8.4)], [.9, .8]) & SURF & np.isin(cr.bone, [cr.b("legL"), cr.b("legR")]), "Crack", "legL", "legR")
# dark cold cracks on the shoulders and thighs
for pts in ([(24, 48, -8), (27, 45, -9)], [(18, 19, -6), (17, 15, -7)]):
    cr.paint(cr.chain(pts, [.8, .7]) & SURF, I9, p=0)

cr.finish(top_light=(.82, 1.1), seam=.55, highlight=1.14, under=.72)
cr.export(10.5, OUT, flying=False, render=RENDER, size_axes=("y",))
