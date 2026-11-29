# Woolly Mammoth Calf (Epic): a shaggy baby mammoth with icy tusks and a snowflake mark on its forehead.
# Copied from the Polar Bear Cub (chibi quadruped) with the Mini Yeti's shag. Traits: a round brown calf on thick
# pillar legs with pale toenails, shaggy fur everywhere (a fringe skirt of hanging tufts round the belly, tufts off
# the cheeks and chest, a wild tuft on the high domed head), a trunk that hangs and curls forward at the tip, two
# curved pale-ice tusks, small round ears, a short tufted tail, and a small glowing icy-blue snowflake on the
# forehead (the only glow).
import math
S, TAU = math.sin, math.tau
EASE = lambda u: u * u * (3 - 2 * u)

NAME = 'MammothCalf'
RARITY = 'Epic'
STUDS = 5.0
# brown fur in 4 tones (C2 tops, C1 main, C3 sides/tufts, C4 underside/tuft tips) + trunk tip (TP), ear insides
# (EI), toenails (NL), ice tusks (TU pale, TB blue shade, TT tip), glowing snowflake (GL), face
PALETTE = dict(C1='d29a68', C2='ebbd8a', C3='b07a52', C4='845437', TK='e3b083', TP='f0c9a4', NO='4a2a1a', EI='e8a492',
               NL='f1e4cf', TU='eef8ff', TB='b5e1f7', TT='ffffff', GL='9ff0ff',
               EY='1c1410', IR='4fa6ea', WH='ffffff', PK='ff9fae')
GLOW = {'GL'}
HP = (0, -0.36, 0.80)   # head pivot (neck)
BONES = [('root', (0, 0, 0), (0, 0, 0.3), None),
         ('body', (0, 0.02, 0.5), (0, 0.02, 0.8), 'root'),
         ('head', HP, (0, -0.36, 1.2), 'body'),
         ('trunk1', (0, -0.74, 0.92), (0, -0.78, 0.70), 'head'),
         ('trunk2', (0, -0.78, 0.70), (0, -0.80, 0.52), 'trunk1'),
         ('trunk3', (0, -0.80, 0.50), (0, -1.00, 0.56), 'trunk2'),
         ('tail', (0, 0.38, 0.66), (0, 0.44, 0.46), 'body')]
for s, sx in (('L', 1), ('R', -1)):
    BONES += [(f'ear.{s}', (0.30 * sx, -0.46, 1.00), (0.42 * sx, -0.46, 1.00), 'head'),
              (f'leg.{s}', (0.20 * sx, -0.20, 0.30), (0.20 * sx, -0.20, 0.0), 'body'),
              (f'hind.{s}', (0.20 * sx, 0.22, 0.30), (0.20 * sx, 0.22, 0.0), 'body')]
HEAD = dict(scale=1.3, pivot=HP, bones=('head', 'trunk1', 'trunk2', 'trunk3', 'ear.L', 'ear.R'))


def build(K):
    span, sym = K.span, K.sym
    # body: a round barrel, the back sloping down from a shoulder hump to the rump
    span(-0.28, 0.30, -0.28, 0.28, 0.26, 0.32, 'C4', 'body')        # belly
    span(-0.34, 0.36, -0.36, 0.36, 0.32, 0.74, 'C1', 'body')        # core
    span(-0.30, 0.32, -0.30, 0.30, 0.74, 0.80, 'C2', 'body')        # back
    span(-0.28, 0.10, -0.26, 0.26, 0.80, 0.87, 'C1', 'body')        # shoulder hump
    span(-0.24, 0.04, -0.19, 0.19, 0.87, 0.92, 'C2', 'body')
    sym(-0.26, 0.08, 0.26, 0.31, 0.80, 0.85, 'C3', 'body')           # shaggy hump sides
    # long hair: a coat hanging down each side below the belly, strand grooves, a jagged hem of tufts
    sym(-0.33, 0.35, 0.36, 0.42, 0.20, 0.62, 'C1', 'body')
    sym(-0.31, 0.33, 0.36, 0.41, 0.62, 0.66, 'C2', 'body')
    for y in (-0.20, 0.0, 0.20):
        sym(y - 0.012, y + 0.012, 0.42, 0.426, 0.26, 0.56, 'C3', 'body')
    for i, y in enumerate((-0.27, -0.135, 0.0, 0.135, 0.27)):
        sym(y - 0.0675, y + 0.0675, 0.37, 0.425, 0.10 if i % 2 == 0 else 0.14, 0.20, 'C1' if i % 2 == 0 else 'C3', 'body')
    span(-0.42, -0.34, -0.27, 0.27, 0.30, 0.66, 'C1', 'body')       # long-haired chest bib
    span(-0.40, -0.34, -0.22, 0.22, 0.66, 0.70, 'C2', 'body')
    for i, x in enumerate((-0.18, 0.0, 0.18)):
        span(-0.42, -0.35, x - 0.09, x + 0.09, 0.20 if i == 1 else 0.24, 0.30, 'C3' if i == 1 else 'C1', 'body')
    span(0.36, 0.42, -0.28, 0.28, 0.28, 0.66, 'C1', 'body')         # shaggy rump
    for i, x in enumerate((-0.18, 0.0, 0.18)):
        span(0.37, 0.43, x - 0.09, x + 0.09, 0.18 if i == 1 else 0.22, 0.28, 'C3' if i == 1 else 'C1', 'body')
    # pillar legs (darker under the coat), round feet, pale toenails
    for sx, s in K.sides():
        for b, y0, y1 in ((f'leg.{s}', -0.30, -0.10), (f'hind.{s}', 0.12, 0.32)):
            span(y0, y1, 0.09 * sx, 0.31 * sx, 0.07, 0.30, 'C3', b)
            span(y0 - 0.02, y1 + 0.02, 0.08 * sx, 0.32 * sx, 0.0, 0.07, 'C4', b)
            for dx in (0.14, 0.25):
                span(y0 - 0.035, y0 - 0.02, (dx - 0.035) * sx, (dx + 0.035) * sx, 0.0, 0.05, 'NL', b)
    # short tail with a dark tuft
    span(0.40, 0.47, -0.045, 0.045, 0.48, 0.68, 'C1', 'tail')
    span(0.39, 0.49, -0.07, 0.07, 0.36, 0.48, 'C3', 'tail')
    span(0.40, 0.48, -0.05, 0.05, 0.32, 0.36, 'C4', 'tail')
    # head (scaled 1.3 round the neck): high round dome, shaggy cheeks
    span(-0.52, -0.34, -0.22, 0.22, 0.74, 0.86, 'C1', 'head')       # neck
    span(-0.70, -0.30, -0.30, 0.30, 0.76, 1.18, 'C1', 'head')       # skull
    span(-0.68, -0.32, -0.26, 0.26, 1.18, 1.26, 'C1', 'head')       # dome
    span(-0.62, -0.38, -0.20, 0.20, 1.26, 1.31, 'C2', 'head')       # dome top
    sym(-0.66, -0.34, 0.30, 0.33, 0.84, 1.12, 'C3', 'head')          # cheek step
    span(-0.66, -0.34, -0.26, 0.26, 0.73, 0.76, 'C4', 'head')       # chin
    sym(-0.64, -0.40, 0.28, 0.35, 0.68, 0.80, 'C3', 'head')          # shaggy cheek fringe
    sym(-0.60, -0.44, 0.30, 0.36, 0.62, 0.68, 'C4', 'head')
    span(-0.30, -0.26, -0.24, 0.24, 0.80, 1.16, 'C3', 'head')       # shag down the back of the head
    # a mop of light baby hair on the dome, flopping every way
    for (x, y), d, L, k in (((0, -0.56), (0, -0.9, 0.6), 0.15, 'C2'), ((0.10, -0.50), (0.8, -0.5, 0.6), 0.13, 'C2'),
                            ((-0.10, -0.50), (-0.8, -0.5, 0.6), 0.13, 'C2'), ((0.04, -0.44), (0.3, 0.1, 1), 0.15, 'C1'),
                            ((-0.06, -0.42), (-0.4, 0.3, 1), 0.12, 'C1')):
        a = K.Vector((x, y, 1.30)); dv = K.Vector(d).normalized()
        K.limb(a, a + dv * L, 0.10, 0.09, k, 'head', extend=0.04)
    # face (front y -0.70): eyes either side of the trunk, the glowing snowflake above
    for sx in (1, -1):
        span(-0.715, -0.70, 0.10 * sx, 0.24 * sx, 0.96, 1.10, 'EY', 'head')
        span(-0.72, -0.715, 0.12 * sx, 0.20 * sx, 0.97, 1.03, 'IR', 'head')
        span(-0.725, -0.715, 0.16 * sx, 0.215 * sx, 1.055, 1.09, 'WH', 'head')
        span(-0.725, -0.715, 0.12 * sx, 0.14 * sx, 0.98, 1.00, 'WH', 'head')
        span(-0.71, -0.70, 0.22 * sx, 0.29 * sx, 0.88, 0.93, 'PK', 'head')
    c = K.Vector((0, -0.705, 1.15))
    for a in (0, 60, 120):
        K.box(c, (0.15, 0.014, 0.028), 'GL', 'head', rot=(0, a, 0))
    # ears: small, round, flat, out at the sides
    for sx, s in K.sides():
        b = f'ear.{s}'
        span(-0.54, -0.42, 0.30 * sx, 0.40 * sx, 0.88, 1.10, 'C1', b)
        span(-0.52, -0.44, 0.40 * sx, 0.44 * sx, 0.92, 1.06, 'C3', b)
        span(-0.52, -0.44, 0.30 * sx, 0.40 * sx, 1.10, 1.13, 'C2', b)
        span(-0.545, -0.54, 0.32 * sx, 0.39 * sx, 0.91, 1.07, 'EI', b)
    # trunk: thick and lighter than the face, hangs down, the tip curls forward and up; ring grooves; pale tip
    span(-0.82, -0.66, -0.11, 0.11, 0.70, 0.94, 'TK', 'trunk1')
    span(-0.825, -0.81, -0.115, 0.115, 0.76, 0.785, 'C3', 'trunk1')
    span(-0.86, -0.70, -0.095, 0.095, 0.52, 0.70, 'TK', 'trunk2')
    span(-0.865, -0.85, -0.10, 0.10, 0.60, 0.625, 'C3', 'trunk2')
    span(-0.98, -0.74, -0.085, 0.085, 0.42, 0.53, 'TK', 'trunk3')
    span(-0.94, -0.93, -0.09, 0.09, 0.42, 0.535, 'C3', 'trunk3')
    span(-1.06, -0.95, -0.07, 0.07, 0.46, 0.62, 'TK', 'trunk3')
    span(-1.10, -1.00, -0.06, 0.06, 0.62, 0.72, 'TK', 'trunk3')
    span(-1.105, -0.995, -0.055, 0.055, 0.72, 0.76, 'TP', 'trunk3')
    sym(-1.08, -1.02, 0.012, 0.038, 0.76, 0.765, 'NO', 'trunk3')
    # tusks: pale ice, out and down from beside the trunk, then forward and curving up and in
    for sx in (1, -1):
        pts = [(0.17 * sx, -0.68, 0.80), (0.26 * sx, -0.80, 0.67), (0.30 * sx, -0.96, 0.67), (0.26 * sx, -1.07, 0.83)]
        span(-0.72, -0.64, 0.12 * sx, 0.23 * sx, 0.74, 0.86, 'C3', 'head')     # fur collar
        K.limb(pts[0], pts[1], 0.085, 0.085, 'TU', 'head', extend=0.04)
        K.limb(pts[1], pts[2], 0.075, 0.075, 'TB', 'head', extend=0.04)
        K.limb(pts[2], pts[3], 0.062, 0.062, 'TU', 'head', extend=0.03)
        d = K.Vector(pts[3]) - K.Vector(pts[2])
        K.box(K.Vector(pts[3]) + d.normalized() * 0.04, (0.04, 0.04, 0.08), 'TT', 'head', R=K.frame(pts[2], pts[3]))


def idle(f):     # breathing, the trunk curls and sways, an ear flap, tail swish
    ph = TAU * f / 90
    fl = max(0, S(TAU * f / 45) - 0.75) * 4
    cu = S(ph)
    return {'body': (1.5 * S(ph), 0, 0), 'head': (-2 * S(ph + 0.6), 4 * S(ph + 1), 5 * S(ph)),
            'trunk1': (-6 * cu, 0, 5 * S(ph + 0.5)), 'trunk2': (-10 * cu, 0, 6 * S(ph)), 'trunk3': (-16 * cu, 0, 6 * S(ph - 0.5)),
            'ear.L': (0, 0, -20 * fl), 'ear.R': (0, 0, 4 * S(ph * 2)),
            'tail': (0, 0, 14 * S(ph * 2))}


def hop(f):      # stompy trot: diagonal pairs, body rolls, the trunk swings and bounces
    ph = TAU * f / 24; c = math.cos(ph); a = 26 * S(ph)
    return {'leg.L': (-a, 0, 0), 'hind.R': (-a, 0, 0), 'leg.R': (a, 0, 0), 'hind.L': (a, 0, 0),
            'body': (0, 4 * c, 3 * S(ph)), 'head': (-3 * abs(S(ph)), -3 * c, -3 * S(ph)),
            'trunk1': (6 * abs(c), 0, 8 * S(ph - 0.6)), 'trunk2': (8 * abs(c), 0, 10 * S(ph - 1.0)),
            'trunk3': (-10 * abs(c), 0, 10 * S(ph - 1.4)),
            'ear.L': (0, 0, -8 * abs(c)), 'ear.R': (0, 0, 8 * abs(c)),
            'tail': (0, 0, 16 * S(ph - 0.8)), 'root_loc': (0, 0, 0.06 * abs(S(ph)))}


def cheer(f):    # rear up on the hind legs and trumpet with the trunk thrown up, front feet pedalling; stomp down
    if f < 8: cr, up = EASE(f / 8), 0
    elif f < 28: u = (f - 8) / 20; cr, up = 1 - EASE(min(u * 3, 1)), S(math.pi * u)
    elif f < 36: cr, up = S(math.pi * (f - 28) / 8) * 0.8, 0
    else: cr, up = 0, 0
    pd = 20 * S(TAU * f / 8) * up
    return {'body': (6 * cr - 26 * up, 0, 0), 'head': (-4 * cr - 6 * up, 0, 0),
            'trunk1': (-55 * up, 0, 0), 'trunk2': (-45 * up, 0, 0), 'trunk3': (-35 * up, 0, 0),
            'leg.L': (-30 * up + pd + 8 * cr, 0, 0), 'leg.R': (-30 * up - pd + 8 * cr, 0, 0),
            'hind.L': (26 * up - 8 * cr, 0, 0), 'hind.R': (26 * up - 8 * cr, 0, 0),
            'ear.L': (0, 0, -25 * up), 'ear.R': (0, 0, 25 * up),
            'tail': (-30 * up, 0, 0), 'root_loc': (0, 0.06 * up, 0.28 * up - 0.06 * cr)}


CLIPS = {'Idle': (90, idle), 'Hop': (24, hop), 'Cheer': (40, cheer)}
PREVIEW = dict(target=(0, -0.15, 0.80), ortho=3.1, shots=[('Cheer', 18), ('Hop', 6)], loop='Idle')
