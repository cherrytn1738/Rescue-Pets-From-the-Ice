# Jingle Reindeer (Epic): a reindeer fawn with fairy lights on its antlers and a jingle-bell collar.
# Copied from CrystalStag (a fawn box rig). Traits: warm reindeer brown with a cream belly, chest bib and muzzle,
# a fluffy cream chest ruff, a few pale spots, cream socks above dark hooves, perky ears, a short white-tipped tail,
# a dark nose, small velvet-brown branching antlers wound with a dark green wire of tiny coloured fairy lights
# (GLOW = the bulb keys only) and a red collar with gold trim, a big gold jingle bell at the front and two small ones.
import math
S, TAU = math.sin, math.tau
EASE = lambda u: u * u * (3 - 2 * u)

NAME = 'JingleReindeer'
RARITY = 'Epic'
STUDS = 5.0
# reindeer brown in 4 tones (F2 tops, F1 main, F3 sides, F4 dark underside/ear rims) + cream (CR belly/bib/muzzle/ruff,
# CS ruff shade), pale spots (SP), hooves, nose, blush; antlers (AN velvet brown, AL lighter tines), fairy-light wire (WR)
# and bulbs (LW warm white, LR red, LG green, LY gold, LB blue: the glow keys); collar (CO red, GD gold trim) and bells
# (BG gold, BH light gold shine, BD dark slot)
PALETTE = dict(F1='d4a077', F2='e8bd92', F3='b98559', F4='8e6040', CR='f6e8cf', CS='e3cfac', SP='f5e3c4',
               HF='35251d', NS='231817', PK='ffa3b3',
               AN='a87a50', AL='c39668', WR='17633a',
               LW='fff1c4', LR='ff4a4a', LG='59ff7c', LY='ffc93a', LB='5cb6ff',
               CO='e8283c', GD='ffd54a', BG='ffdc4a', BH='fff8c8', BD='6b4310',
               EY='1e1820', IR='7a4a2a', WH='ffffff')
GLOW = {'LW', 'LR', 'LG', 'LY', 'LB'}
HP = (0, -0.40, 1.02)   # head pivot (top of the neck)
BONES = [('root', (0, 0, 0), (0, 0, 0.3), None),
         ('body', (0, 0.05, 0.55), (0, 0.05, 0.85), 'root'),
         ('head', HP, (0, -0.40, 1.30), 'body'),
         ('bell', (0, -0.55, 0.76), (0, -0.57, 0.61), 'body'),
         ('tail', (0, 0.42, 0.80), (0, 0.52, 0.90), 'body')]
for _s, _sx in (('L', 1), ('R', -1)):
    BONES += [(f'ear.{_s}', (0.18 * _sx, -0.50, 1.26), (0.46 * _sx, -0.50, 1.34), 'head'),
              (f'leg.{_s}', (0.155 * _sx, -0.24, 0.54), (0.155 * _sx, -0.24, 0.0), 'body'),
              (f'hind.{_s}', (0.155 * _sx, 0.28, 0.56), (0.155 * _sx, 0.28, 0.0), 'body')]
HEAD = dict(scale=1.35, pivot=HP, bones=('head', 'ear.L', 'ear.R'))
BULBS = ('LR', 'LY', 'LG', 'LW', 'LB', 'LR', 'LG', 'LY', 'LB', 'LW', 'LY', 'LG')


def along(K, A, B):
    """Points round the limb A->B: P(t, f, s) = t of the way along, f towards its front face (-Y), s towards its side."""
    A, B = K.Vector(A), K.Vector(B)
    D = B - A; R = K.frame(A, B)
    x, side = R.col[0].to_3d(), R.col[1].to_3d()
    front = x if x.y < 0 else -x
    return lambda t, f, s: A + D * t + front * f + side * s


def antler_wire(K, P, h):
    """A dark green wire wound once round an antler beam (half width h): a diagonal across its front face, then back
    up across its back face."""
    e = h + 0.012
    K.limb(P(0.12, e, -h), P(0.55, e, h), 0.03, 0.03, 'WR', 'head')
    K.limb(P(0.55, -e, h), P(0.95, -e, -h), 0.03, 0.03, 'WR', 'head')


def bulb(K, p, key):
    K.box(p, (0.046, 0.046, 0.046), key, 'head')


def build(K):
    span, sym = K.span, K.sym
    # body: a compact stepped loaf on long legs
    span(-0.30, 0.36, -0.19, 0.19, 0.48, 0.54, 'CR', 'body')        # pale belly
    span(-0.36, 0.42, -0.26, 0.26, 0.54, 0.82, 'F1', 'body')        # core
    sym(-0.30, 0.36, 0.26, 0.30, 0.58, 0.78, 'F3', 'body')           # side step
    span(-0.30, 0.38, -0.20, 0.20, 0.82, 0.87, 'F2', 'body')        # back
    # a few pale spots on the back and flanks
    for y in (-0.12, 0.14):
        sym(y, y + 0.07, 0.07, 0.14, 0.87, 0.885, 'SP', 'body')
    for y, z in ((-0.18, 0.70), (0.04, 0.71), (0.20, 0.64)):
        sym(y, y + 0.07, 0.30, 0.31, z, z + 0.06, 'SP', 'body')
    # neck rising to the head
    span(-0.46, -0.28, -0.12, 0.12, 0.80, 1.06, 'F1', 'body')
    # fluffy cream chest ruff (the chest bib) under the collar, shaggy tufts at the bottom
    span(-0.53, -0.34, -0.17, 0.17, 0.60, 0.765, 'CR', 'body')
    span(-0.52, -0.36, -0.055, 0.055, 0.53, 0.60, 'CR', 'body')
    sym(-0.51, -0.35, 0.075, 0.16, 0.56, 0.60, 'CS', 'body')
    # red collar with gold trim, tilted round the neck (low at the throat, high at the nape); small bells at its sides
    K.box((0, -0.38, 0.85), (0.31, 0.29, 0.11), 'GD', 'body', rot=(28, 0, 0))   # the trim peeks out above and below
    K.box((0, -0.38, 0.85), (0.322, 0.302, 0.075), 'CO', 'body', rot=(28, 0, 0))
    for sx in (1, -1):
        span(-0.465, -0.395, 0.165 * sx, 0.235 * sx, 0.705, 0.775, 'BG', 'body')
        span(-0.47, -0.39, 0.21 * sx, 0.24 * sx, 0.72, 0.735, 'BD', 'body')
    # big round gold jingle bell at the front (own bone: it swings), a dark slot and a shine
    span(-0.57, -0.50, -0.02, 0.02, 0.75, 0.79, 'GD', 'bell')       # hanger
    span(-0.64, -0.54, -0.08, 0.08, 0.64, 0.73, 'BG', 'bell')
    span(-0.635, -0.545, -0.05, 0.05, 0.615, 0.755, 'BG', 'bell')
    span(-0.65, -0.63, -0.06, 0.06, 0.65, 0.665, 'BD', 'bell')
    span(-0.65, -0.635, 0.025, 0.05, 0.705, 0.725, 'BH', 'bell')
    # long thin legs: cream socks above dark hooves; a haunch on the hind legs
    for sx, s in K.sides():
        for b, y0, y1, top in ((f'leg.{s}', -0.30, -0.18, 0.56), (f'hind.{s}', 0.22, 0.34, 0.58)):
            span(y0, y1, 0.10 * sx, 0.21 * sx, 0.12, top, 'F1', b)
            span(y0 + 0.01, y1 - 0.01, 0.21 * sx, 0.22 * sx, 0.14, 0.36, 'F3', b)   # outer shade
            span(y0 - 0.005, y1 + 0.005, 0.098 * sx, 0.212 * sx, 0.075, 0.12, 'CR', b)   # sock
            span(y0 - 0.01, y1 + 0.01, 0.095 * sx, 0.215 * sx, 0.0, 0.08, 'HF', b)
        span(0.16, 0.40, 0.21 * sx, 0.29 * sx, 0.46, 0.76, 'F3', f'hind.{s}')        # haunch
    # tail: short, flicked up, white tip and underside
    span(0.42, 0.50, -0.06, 0.06, 0.72, 0.86, 'F1', 'tail')
    span(0.43, 0.51, -0.055, 0.055, 0.86, 0.92, 'CR', 'tail')
    span(0.50, 0.52, -0.05, 0.05, 0.73, 0.86, 'CR', 'tail')
    # head (scaled 1.35 round the top of the neck)
    span(-0.68, -0.36, -0.22, 0.22, 0.97, 1.26, 'F1', 'head')       # skull
    span(-0.64, -0.40, -0.17, 0.17, 1.26, 1.30, 'F2', 'head')       # crown
    sym(-0.64, -0.42, 0.22, 0.25, 1.00, 1.20, 'F3', 'head')          # cheek step
    span(-0.66, -0.40, -0.16, 0.16, 0.94, 0.97, 'CR', 'head')       # chin
    span(-0.78, -0.68, -0.11, 0.11, 0.95, 1.11, 'CR', 'head')       # cream muzzle
    span(-0.76, -0.68, -0.08, 0.08, 1.11, 1.14, 'F2', 'head')
    span(-0.81, -0.78, -0.06, 0.06, 1.03, 1.10, 'NS', 'head')       # dark nose
    span(-0.815, -0.81, 0.015, 0.04, 1.075, 1.09, 'WH', 'head')
    for sx in (1, -1):   # big dark deer eyes
        span(-0.70, -0.68, 0.08 * sx, 0.21 * sx, 1.12, 1.25, 'EY', 'head')
        span(-0.705, -0.70, 0.10 * sx, 0.17 * sx, 1.13, 1.19, 'IR', 'head')
        span(-0.71, -0.70, 0.145 * sx, 0.195 * sx, 1.20, 1.24, 'WH', 'head')
        span(-0.71, -0.70, 0.10 * sx, 0.12 * sx, 1.14, 1.16, 'WH', 'head')
        span(-0.695, -0.68, 0.16 * sx, 0.22 * sx, 1.03, 1.08, 'PK', 'head')   # blush
    # perky ears sticking out sideways and up, pink inside, dark rim at the tip
    for sx, s in K.sides():
        b = f'ear.{s}'
        span(-0.54, -0.46, 0.18 * sx, 0.31 * sx, 1.18, 1.31, 'F1', b)
        span(-0.54, -0.46, 0.31 * sx, 0.42 * sx, 1.24, 1.40, 'F1', b)
        span(-0.535, -0.465, 0.42 * sx, 0.49 * sx, 1.31, 1.45, 'F4', b)
        span(-0.55, -0.54, 0.24 * sx, 0.40 * sx, 1.25, 1.35, 'PK', b)
    # small velvet antlers: a two-part beam and three nubby tines per side, fairy lights wound round the beam
    for i, sx in enumerate((1, -1)):
        a0, a1, a2 = (0.08 * sx, -0.49, 1.27), (0.15 * sx, -0.48, 1.41), (0.30 * sx, -0.46, 1.52)
        K.limb(a0, a1, 0.10, 0.10, 'AN', 'head', extend=0.04)
        K.limb(a1, a2, 0.09, 0.09, 'AN', 'head', extend=0.04)
        K.limb((0.25 * sx, -0.47, 1.49), (0.28 * sx, -0.35, 1.58), 0.065, 0.065, 'AL', 'head', extend=0.03)  # back tine
        K.limb((0.19 * sx, -0.47, 1.46), (0.18 * sx, -0.47, 1.63), 0.075, 0.075, 'AL', 'head', extend=0.03)  # top tine
        K.limb(a2, (0.38 * sx, -0.47, 1.68), 0.075, 0.075, 'AL', 'head', extend=0.03)                     # tip
        # fairy lights: the wire wound up both beams, bulbs along it and on up the tines
        k = BULBS[6 * i:6 * i + 6]
        P1, P2 = along(K, a0, a1), along(K, a1, a2)
        Pt, Pp = along(K, (0.19 * sx, -0.47, 1.46), (0.18 * sx, -0.47, 1.63)), along(K, a2, (0.38 * sx, -0.47, 1.68))
        antler_wire(K, P1, 0.05)
        antler_wire(K, P2, 0.045)
        bulb(K, P1(0.25, 0.08, -0.02), k[0])                        # on the front run
        bulb(K, P1(0.55, 0, 0.072), k[1])                           # where it turns round the side
        bulb(K, P2(0.25, 0.075, -0.018), k[2])
        bulb(K, P2(0.79, -0.075, -0.01), k[3])                      # on the back run
        bulb(K, Pt(0.55, 0.058, 0), k[4])                           # up the top tine
        bulb(K, Pp(0.45, 0, -0.058), k[5])                          # and the outside of the tip


def idle(f):   # breathing, head sway, an ear flick now and then, the tail and the big bell jiggle
    ph = TAU * f / 90
    tw = max(0, S(TAU * f / 45) - 0.8) * 5               # quick ear flick now and then
    jig = max(0, S(TAU * f / 30) - 0.5) * 2
    return {'body': (1.2 * S(ph), 0, 0), 'head': (-3 * S(ph + 0.6), 7 * S(TAU * f / 90 + 0.4), 8 * S(TAU * f / 90)),
            'ear.L': (0, -14 * tw, 0), 'ear.R': (0, -4 * S(ph * 2), 0),
            'bell': (-4 * S(ph + 1.0), 7 * S(2 * ph + 0.3), 0),
            'tail': (-10 * jig, 0, 6 * jig * S(TAU * f / 6))}


def hop(f):    # springy prance: front legs then hind, bounce at the root, the bell swinging
    ph = TAU * f / 24; c = math.cos(ph)
    a = 30 * S(ph)
    return {'leg.L': (-a, 0, 0), 'leg.R': (-a * 0.8, 0, 0), 'hind.L': (a, 0, 0), 'hind.R': (a * 0.8, 0, 0),
            'body': (4 * c, 0, 0), 'head': (-4 * c, 0, 0),
            'ear.L': (0, 8 * abs(c), 0), 'ear.R': (0, -8 * abs(c), 0),
            'bell': (-14 * abs(S(ph - 0.6)), 6 * S(ph), 0),
            'tail': (-12 * abs(S(ph)), 0, 0),
            'root_loc': (0, 0, 0.12 * abs(S(ph)))}


def cheer(f):  # pronk: crouch, spring straight up with legs tucked, head toss so the bells swing, land and settle
    if f < 8: cr, up = EASE(f / 8), 0
    elif f < 24: u = (f - 8) / 16; cr, up = 1 - EASE(min(u * 3, 1)), S(math.pi * u)
    elif f < 32: cr, up = S(math.pi * (f - 24) / 8) * 0.8, 0
    else: cr, up = 0, 0
    toss = 14 * S(TAU * max(0, f - 8) / 16) * up
    ring = S(TAU * f / 8) * max(up, 0.6 * cr)              # the bell keeps ringing into the landing
    return {'body': (6 * cr - 8 * up, 0, 0), 'head': (-8 * cr + 12 * up, toss, 0),
            'leg.L': (-35 * up + 8 * cr, 0, 0), 'leg.R': (-35 * up + 8 * cr, 0, 0),
            'hind.L': (35 * up - 8 * cr, 0, 0), 'hind.R': (35 * up - 8 * cr, 0, 0),
            'ear.L': (0, 18 * up, 0), 'ear.R': (0, -18 * up, 0),
            'bell': (-28 * up + 10 * cr, 18 * ring, 0),
            'tail': (-30 * up, 0, 0), 'root_loc': (0, 0, 0.60 * up - 0.08 * cr)}


CLIPS = {'Idle': (90, idle), 'Hop': (24, hop), 'Cheer': (36, cheer)}
PREVIEW = dict(target=(0, -0.10, 1.08), ortho=3.4, shots=[('Cheer', 16), ('Hop', 6)], loop='Idle')
