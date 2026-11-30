# Gingerbread Penguin (Rare): a penguin baked from gingerbread.
# Copied from PenguinChick (the skill's penguin box rig). Traits: a round gingerbread-brown cookie body, a lighter
# dough face mask and belly outlined in white piped icing, icing eyebrows, icing chevrons on the flippers and icing
# cuffs on the feet, three gumdrop buttons (red, green, yellow) down the belly, a candy-cane striped scarf with a
# striped tail hanging down the front, an orange candy beak and a dollop of icing with a gumdrop on top of the head.
import math
S, TAU = math.sin, math.tau
EASE = lambda u: u * u * (3 - 2 * u)

NAME = 'GingerbreadPenguin'
RARITY = 'Rare'
STUDS = 5.0
# gingerbread in 4 tones (G2 light baked tops, G1 main, G3 sides, G4 dark underside/edges) + light dough mask/belly
# (BL, BS shade), icing (W1), candy-cane scarf (SR red, SW white), gumdrops (R/N/Y: 1 base, 2 sugary top),
# candy beak (OR, OD), eyes, blush
PALETTE = dict(G1='d98f4a', G2='eeb06c', G3='bd7636', G4='8d4f22', BL='f6d4a0', BS='e6b77c',
               W1='fffdf7', SR='e3243a', SW='fff4ef',
               R1='ee2f45', R2='ff7d8c', N1='28b852', N2='86e8a0', Y1='ffe03a', Y2='fff6a8',
               OR='ff8a1f', OD='e0640e', EY='1b1d2b', IR='3d6fd1', WH='ffffff', PK='ff8fa8')
GLOW = set()
HP = (0, -0.04, 0.82)   # head pivot (neck)
BONES = [('root', (0, 0, 0), (0, 0, 0.3), None),
         ('body', (0, 0, 0.40), (0, 0, 0.80), 'root'),
         ('head', HP, (0, -0.04, 1.30), 'body'),
         ('swirl', (0, -0.03, 1.45), (0, -0.03, 1.62), 'head'),
         ('scarf', (0.26, -0.50, 0.76), (0.26, -0.53, 0.42), 'body'),
         ('tail', (0, 0.46, 0.24), (0, 0.60, 0.20), 'body')]
for s, sx in (('L', 1), ('R', -1)):
    BONES += [(f'flipper.{s}', (0.50 * sx, -0.04, 0.66), (0.62 * sx, -0.04, 0.34), 'body'),
              (f'leg.{s}', (0.20 * sx, -0.10, 0.14), (0.20 * sx, -0.10, 0.0), 'root')]
HEAD = dict(scale=1.35, pivot=HP, bones=('head', 'swirl'))


def _lerp(a, c, t):
    return tuple(a[i] + (c[i] - a[i]) * t for i in range(3))


def build(K):
    span, sym = K.span, K.sym
    # body: a round stepped cookie ball, wider than tall, darker baked round the bottom
    span(-0.30, 0.30, -0.30, 0.30, 0.10, 0.16, 'G4', 'body')        # underside
    span(-0.40, 0.40, -0.42, 0.42, 0.16, 0.24, 'G3', 'body')        # lower step
    span(-0.46, 0.46, -0.50, 0.50, 0.24, 0.62, 'G1', 'body')        # core
    span(-0.42, 0.42, -0.46, 0.46, 0.62, 0.76, 'G1', 'body')        # upper step
    span(-0.34, 0.34, -0.40, 0.40, 0.76, 0.84, 'G2', 'body')        # shoulders
    sym(-0.34, 0.34, 0.50, 0.55, 0.30, 0.56, 'G3', 'body')          # side round
    span(0.46, 0.51, -0.36, 0.36, 0.30, 0.58, 'G1', 'body')         # back round
    span(0.51, 0.54, -0.22, 0.22, 0.36, 0.52, 'G3', 'body')
    for i, dx in enumerate((-0.13, 0, 0.13)):                       # an icing zigzag across the back
        K.box((dx, 0.545, 0.44), (0.16, 0.03, 0.032), 'W1', 'body', rot=(0, 32 if i % 2 else -32, 0))
    # light dough belly, outlined in piped icing (the white rim sits just behind the dough panel)
    span(-0.49, -0.46, -0.31, 0.31, 0.17, 0.67, 'W1', 'body')       # icing outline (stepped round the corners)
    span(-0.49, -0.46, -0.37, 0.37, 0.23, 0.61, 'W1', 'body')
    span(-0.50, -0.46, -0.28, 0.28, 0.20, 0.64, 'BL', 'body')
    span(-0.50, -0.46, -0.34, 0.34, 0.26, 0.58, 'BL', 'body')
    # three gumdrop buttons down the belly: a wide base and a narrower sugary top (a little dome)
    for z0, kb, kt in ((0.52, 'R1', 'R2'), (0.38, 'N1', 'N2'), (0.24, 'Y1', 'Y2')):
        span(-0.57, -0.49, -0.075, 0.075, z0, z0 + 0.05, kb, 'body')
        span(-0.565, -0.49, -0.048, 0.048, z0 + 0.05, z0 + 0.082, kt, 'body')
    # candy-cane scarf: red / white / red bands round the neck, a knot at the front left
    span(-0.46, 0.39, -0.47, 0.47, 0.76, 0.81, 'SR', 'body')
    span(-0.46, 0.39, -0.47, 0.47, 0.81, 0.86, 'SW', 'body')
    span(-0.46, 0.39, -0.47, 0.47, 0.86, 0.92, 'SR', 'body')
    span(-0.51, -0.45, 0.18, 0.36, 0.74, 0.93, 'SR', 'body')        # knot
    # the striped tail hanging down the front (own bone: it sways)
    for i, k in enumerate(('SW', 'SR', 'SW', 'SR')):
        z1 = 0.74 - 0.08 * i
        span(-0.535 - 0.008 * i, -0.47 - 0.01 * i, 0.20 + 0.01 * i, 0.33 + 0.01 * i, z1 - 0.08, z1, k, 'scarf')
    # tail stub
    span(0.50, 0.60, -0.12, 0.12, 0.16, 0.28, 'G4', 'tail')
    # little flippers held out from the ball, an icing chevron on each
    for sx, s in K.sides():
        b = f'flipper.{s}'
        a, c = (0.46 * sx, -0.04, 0.64), (0.66 * sx, -0.04, 0.38)
        K.limb(a, c, 0.26, 0.09, 'G1', b, extend=0.04)
        K.limb((0.64 * sx, -0.04, 0.40), (0.74 * sx, -0.04, 0.26), 0.18, 0.08, 'G3', b, extend=0.02)
        R = K.frame(a, c)                                          # local x = front-back, z = along the flipper
        for dy in (-1, 1):                                          # a ^ of icing on the flat of the flipper
            tilt = K.Euler((0, math.radians(-38 * dy), 0)).to_matrix()
            p = K.Vector(_lerp(a, c, 0.62)) + K.Vector((0, dy * 0.05, 0))
            K.box(p, (0.15, 0.10, 0.032), 'W1', b, R=R @ tilt)
    # head (scaled 1.35 round the neck): a rounded cookie dome, light baked on top
    span(-0.26, 0.18, -0.26, 0.26, 0.82, 0.90, 'G1', 'head')        # neck (inside the scarf, clear of it as the head turns)
    span(-0.34, 0.26, -0.34, 0.34, 0.90, 0.96, 'G1', 'head')
    span(-0.38, 0.30, -0.38, 0.38, 0.96, 1.28, 'G1', 'head')        # skull core
    span(-0.34, 0.26, -0.34, 0.34, 1.28, 1.36, 'G2', 'head')        # top steps
    span(-0.26, 0.18, -0.26, 0.26, 1.36, 1.42, 'G2', 'head')
    sym(-0.30, 0.22, 0.38, 0.42, 1.00, 1.26, 'G1', 'head')          # cheek step
    span(0.30, 0.34, -0.30, 0.30, 1.00, 1.26, 'G1', 'head')         # back of head
    # light dough face mask (two lobes over the eyes, a notch between), outlined in piped icing
    span(-0.40, -0.38, -0.37, 0.37, 0.93, 1.25, 'W1', 'head')       # icing outline (behind the mask)
    sym(-0.40, -0.38, 0.03, 0.35, 1.22, 1.33, 'W1', 'head')
    sym(-0.40, -0.38, 0.07, 0.27, 1.30, 1.36, 'W1', 'head')
    span(-0.41, -0.38, -0.34, 0.34, 0.96, 1.22, 'BL', 'head')
    sym(-0.41, -0.38, 0.06, 0.32, 1.22, 1.30, 'BL', 'head')
    sym(-0.41, -0.38, 0.10, 0.24, 1.30, 1.33, 'BL', 'head')
    for sx in (1, -1):   # eyes: dark block + blue iris + 2 white shines, proud of the mask
        span(-0.44, -0.41, 0.07 * sx, 0.22 * sx, 1.06, 1.26, 'EY', 'head')
        span(-0.445, -0.44, 0.11 * sx, 0.20 * sx, 1.08, 1.15, 'IR', 'head')
        span(-0.455, -0.44, 0.14 * sx, 0.20 * sx, 1.18, 1.24, 'WH', 'head')
        span(-0.455, -0.445, 0.09 * sx, 0.12 * sx, 1.09, 1.12, 'WH', 'head')
        span(-0.425, -0.41, 0.23 * sx, 0.31 * sx, 0.99, 1.05, 'PK', 'head')   # blush
        K.box((0.15 * sx, -0.42, 1.30), (0.12, 0.02, 0.025), 'W1', 'head', rot=(0, 12 * sx, 0))   # icing eyebrow
    # orange candy beak
    span(-0.49, -0.41, -0.05, 0.05, 1.00, 1.07, 'OR', 'head')
    span(-0.52, -0.49, -0.03, 0.03, 1.01, 1.05, 'OD', 'head')
    # a dollop of icing with a gumdrop on top of the head
    span(-0.12, 0.06, -0.11, 0.11, 1.42, 1.48, 'W1', 'swirl')
    span(-0.09, 0.03, -0.07, 0.07, 1.48, 1.52, 'W1', 'swirl')
    span(-0.085, 0.025, -0.06, 0.06, 1.52, 1.57, 'R1', 'swirl')
    span(-0.07, 0.01, -0.04, 0.04, 1.57, 1.60, 'R2', 'swirl')
    # legs + dark baked feet with icing cuffs
    for sx, s in K.sides():
        b = f'leg.{s}'
        span(-0.14, -0.04, 0.15 * sx, 0.25 * sx, 0.07, 0.12, 'G3', b)
        span(-0.17, -0.01, 0.12 * sx, 0.28 * sx, 0.045, 0.09, 'W1', b)    # icing cuff
        span(-0.30, 0.00, 0.09 * sx, 0.31 * sx, 0.00, 0.05, 'G3', b)
        for dx in (0.11, 0.20, 0.29):
            span(-0.38, -0.30, (dx - 0.035) * sx, (dx + 0.035) * sx, 0.00, 0.05, 'G3', b)


# ---- clips: fn(frame) -> {bone: (rx, ry, rz) world degrees, 'root_loc': (x, y, z) metres} ----
def idle(f):   # breathing, a slow head tilt, a little flipper wiggle now and then, the scarf tail swaying
    ph = TAU * f / 90
    wig = max(0, S(TAU * f / 45) - 0.5) * 2
    return {'body': (1.5 * S(ph), 0, 0), 'head': (-2 * S(ph + 0.6), 8 * S(TAU * f / 90), 4 * S(ph)),
            'swirl': (0, 8 * S(2 * ph + 0.5), 0), 'tail': (0, 0, 8 * S(2 * ph)),
            'scarf': (-3 * S(ph + 1.2), 7 * S(ph + 1.6), 0),
            'flipper.L': (0, -10 - 14 * wig * S(TAU * f / 9), 0), 'flipper.R': (0, 10 + 14 * wig * S(TAU * f / 9), 0)}


def hop(f):   # waddle with a little bounce
    ph = TAU * f / 24; c = math.cos(ph)
    return {'root': (0, 10 * S(ph), 5 * c), 'body': (2, 0, 0), 'head': (-4 * abs(S(ph)), -6 * S(ph), -4 * c),
            'swirl': (0, -10 * S(ph), 0), 'scarf': (-6 * abs(S(ph)), -14 * S(ph - 0.8), 0),
            'leg.L': (-22 * S(ph), 0, 0), 'leg.R': (22 * S(ph), 0, 0), 'tail': (6, 0, -16 * S(ph)),
            'flipper.L': (0, -20 - 10 * S(2 * ph), 0), 'flipper.R': (0, 20 + 10 * S(2 * ph), 0),
            'root_loc': (0, 0, 0.08 * abs(S(ph)))}


def cheer(f):   # crouch, jump with flippers flapping fast, land; the scarf tail flicks up
    if f < 8: cr, up = EASE(f / 8), 0
    elif f < 26: u = (f - 8) / 18; cr, up = 1 - EASE(min(u * 3, 1)), S(math.pi * u)
    elif f < 34: cr, up = S(math.pi * (f - 26) / 8) * 0.8, 0
    else: cr, up = 0, 0
    w = (S(TAU * f / 6) + 1) / 2 * up
    return {'body': (6 * cr - 6 * up, 0, 0), 'head': (-6 * cr + 10 * up, 0, 0),
            'swirl': (0, 12 * S(TAU * f / 12) * up, 0), 'tail': (-12 * up, 0, 0),
            'scarf': (-30 * up + 6 * cr, 10 * S(TAU * f / 12) * up, 0),
            'flipper.L': (0, -15 - 75 * w, 0), 'flipper.R': (0, 15 + 75 * w, 0),
            'leg.L': (-20 * up, 0, 0), 'leg.R': (-20 * up, 0, 0),
            'root_loc': (0, 0, 0.75 * up - 0.06 * cr)}


CLIPS = {'Idle': (90, idle), 'Hop': (24, hop), 'Cheer': (36, cheer)}
PREVIEW = dict(target=(0, -0.05, 1.10), ortho=3.3, shots=[('Cheer', 17), ('Hop', 6)], loop='Idle')
