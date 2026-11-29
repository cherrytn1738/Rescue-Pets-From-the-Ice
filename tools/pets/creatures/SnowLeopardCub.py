# Snow Leopard Cub (Rare): a fluffy spotted cub with a big curly tail.
# Copied from the Polar Bear Cub (chibi quadruped). Traits: a pale grey-white cub on big fluffy paws, a big round
# head with small round dark-backed ears, fluffy cream cheeks, pale aqua eyes and a pink nose, dark rosettes
# (broken dark rings) over its flanks and haunches, spots on the crown, and a HUGE thick tail that sweeps back and
# curls up over itself behind (dark bands and a dark tip).
import math
S, TAU = math.sin, math.tau
EASE = lambda u: u * u * (3 - 2 * u)

NAME = 'SnowLeopardCub'
RARITY = 'Rare'
STUDS = 5.0
# pale smoky fur in 4 tones (C2 tops, C1 main, C3 sides, C4 underside) + cream cheeks/muzzle/bib (CR), dark rosettes
# and spots (RD), pink nose (NS) and ear insides (IN), dark ear backs (ER), toe grooves (PD)
PALETTE = dict(C1='e8e5df', C2='f8f6f1', C3='d0cbc2', C4='aaa398', CR='fbf5e8', RD='3d3a42', RC='bdb6aa',
               NS='ec8a9c', ND='3a2f38', IN='f4b4c2', ER='4c5263', PD='6a7184',
               EY='191c26', IR='7fd0bc', WH='ffffff', PK='ffa6b8')
GLOW = set()
HP = (0, -0.40, 0.80)   # head pivot (neck)
BONES = [('root', (0, 0, 0), (0, 0, 0.3), None),
         ('body', (0, 0.05, 0.5), (0, 0.05, 0.8), 'root'),
         ('head', HP, (0, -0.40, 1.2), 'body'),
         ('tail1', (0, 0.36, 0.58), (0.02, 0.60, 0.62), 'body'),
         ('tail2', (0.02, 0.60, 0.62), (0.06, 0.80, 0.80), 'tail1'),
         ('tail3', (0.06, 0.80, 0.80), (0.10, 0.85, 1.04), 'tail2'),
         ('tail4', (0.10, 0.85, 1.04), (0.13, 0.74, 1.22), 'tail3'),
         ('tail5', (0.13, 0.74, 1.22), (0.15, 0.56, 1.12), 'tail4')]
for s, sx in (('L', 1), ('R', -1)):
    BONES += [(f'ear.{s}', (0.24 * sx, -0.52, 1.18), (0.24 * sx, -0.52, 1.34), 'head'),
              (f'leg.{s}', (0.22 * sx, -0.21, 0.30), (0.22 * sx, -0.21, 0.0), 'body'),
              (f'hind.{s}', (0.22 * sx, 0.25, 0.30), (0.22 * sx, 0.25, 0.0), 'body')]
HEAD = dict(scale=1.38, pivot=HP, bones=('head', 'ear.L', 'ear.R'))
TAIL = [((0, 0.34, 0.58), (0.02, 0.60, 0.62)), ((0.02, 0.60, 0.62), (0.06, 0.80, 0.80)),
        ((0.06, 0.80, 0.80), (0.10, 0.85, 1.04)), ((0.10, 0.85, 1.04), (0.13, 0.74, 1.22)),
        ((0.13, 0.74, 1.22), (0.15, 0.56, 1.12))]


def build(K):
    span, sym = K.span, K.sym

    def rosette(y, z, x, bone, r=0.075, oy=0.012, oz=-0.01):
        """a rosette on a side face at x (both sides): a dark square with a lighter, slightly off-centre middle,
        so it reads as an uneven ring"""
        for sx in (1, -1):
            span(y - r, y + r, x * sx, (x + 0.008) * sx, z - r, z + r, 'RD', bone)
            span(y + oy - r * 0.5, y + oy + r * 0.5, (x + 0.008) * sx, (x + 0.014) * sx, z + oz - r * 0.5, z + oz + r * 0.5, 'RC', bone)

    # body: short chubby stepped loaf, light back, darker belly, cream bib
    span(-0.28, 0.32, -0.28, 0.28, 0.20, 0.28, 'C4', 'body')        # belly
    span(-0.36, 0.38, -0.40, 0.40, 0.28, 0.72, 'C1', 'body')        # core
    sym(-0.28, 0.32, 0.40, 0.44, 0.34, 0.64, 'C3', 'body')          # side step
    span(-0.30, 0.34, -0.34, 0.34, 0.72, 0.78, 'C2', 'body')        # back
    span(-0.18, 0.24, -0.22, 0.22, 0.78, 0.81, 'C2', 'body')        # back cap
    span(-0.42, -0.36, -0.30, 0.30, 0.32, 0.66, 'C1', 'body')       # chest
    span(-0.44, -0.42, -0.18, 0.18, 0.34, 0.60, 'CR', 'body')       # cream bib
    # rosettes on the flanks, solid spots along the back
    rosette(-0.17, 0.52, 0.44, 'body', r=0.07)
    rosette(0.02, 0.42, 0.44, 'body', r=0.06, oy=-0.01, oz=0.008)
    for y, z in ((-0.24, 0.38), (0.04, 0.59), (-0.09, 0.37)):
        sym(y - 0.025, y + 0.025, 0.44, 0.448, z - 0.025, z + 0.025, 'RD', 'body')
    for y, x in ((-0.20, 0.13), (-0.04, -0.12), (0.12, 0.10), (0.20, -0.08)):
        span(y - 0.035, y + 0.035, x - 0.035, x + 0.035, 0.81, 0.82, 'RD', 'body')
    for y, z in ((-0.24, 0.68), (0.20, 0.68)):
        sym(y - 0.03, y + 0.03, 0.40, 0.405, z - 0.025, z + 0.025, 'RD', 'body')
    # thick short legs, big fluffy paws, toe grooves, a spot on each leg
    for sx, s in K.sides():
        for b, y0, y1 in ((f'leg.{s}', -0.30, -0.12), (f'hind.{s}', 0.16, 0.34)):
            span(y0, y1, 0.12 * sx, 0.33 * sx, 0.08, 0.30, 'C1', b)
            span(y0 - 0.05, y1 + 0.02, 0.10 * sx, 0.35 * sx, 0.0, 0.08, 'C2', b)     # big paw
            span(y0 - 0.045, y1 + 0.015, 0.105 * sx, 0.345 * sx, 0.0, 0.02, 'C3', b)
            for dx in (0.19, 0.26):                                                  # toe grooves
                span(y0 - 0.06, y0 - 0.05, (dx - 0.008) * sx, (dx + 0.008) * sx, 0.02, 0.07, 'PD', b)
            span((y0 + y1) / 2 - 0.03, (y0 + y1) / 2 + 0.03, 0.33 * sx, 0.335 * sx, 0.16, 0.22, 'RD', b)
        span(0.08, 0.38, 0.44 * sx, 0.47 * sx, 0.32, 0.58, 'C3', f'hind.{s}')        # round haunch
        span(0.12, 0.34, 0.44 * sx, 0.46 * sx, 0.58, 0.62, 'C2', f'hind.{s}')
    for s_ in ('L', 'R'):
        sx = 1 if s_ == 'L' else -1
        span(0.15, 0.31, 0.47 * sx, 0.478 * sx, 0.37, 0.53, 'RD', f'hind.{s_}')
        span(0.195, 0.265, 0.478 * sx, 0.484 * sx, 0.415, 0.485, 'RC', f'hind.{s_}')
    # the huge tail: thick fluffy segments sweeping back, up and hooking over like a '?'; dark bands, a dark tip
    for i, (a, c) in enumerate(TAIL):
        b = f'tail{i + 1}'
        w = (0.27, 0.30, 0.31, 0.29, 0.25)[i]
        A, Cc = K.Vector(a), K.Vector(c); F = K.frame(A, Cc)
        K.limb(a, c, w, w, 'C1', b, extend=0.10)
        if i < 4:
            K.box(A.lerp(Cc, 0.5), (w + 0.05, w - 0.06, (Cc - A).length * 0.55), 'C2', b, R=F)   # fluff
        if i in (1, 2, 3):
            K.box(Cc, (w + 0.02, w + 0.02, 0.05), 'RD', b, R=F)                              # dark band at a bend
    A, Cc = K.Vector(TAIL[4][0]), K.Vector(TAIL[4][1])
    d = (Cc - A).normalized(); L = (Cc - A).length
    K.box(Cc - d * (L * 0.18), (0.255, 0.255, L * 0.42), 'RD', 'tail5', R=K.frame(A, Cc))     # dark tip
    # head (scaled around the neck): big and round, fluffy cream cheeks
    span(-0.52, -0.36, -0.22, 0.22, 0.74, 0.86, 'C1', 'head')       # neck
    span(-0.76, -0.34, -0.32, 0.32, 0.80, 1.18, 'C1', 'head')       # skull
    span(-0.72, -0.38, -0.26, 0.26, 1.18, 1.24, 'C2', 'head')       # crown
    sym(-0.70, -0.42, 0.32, 0.35, 0.94, 1.12, 'C3', 'head')          # side step
    sym(-0.70, -0.46, 0.32, 0.37, 0.80, 0.94, 'C2', 'head')          # fluffy cheeks
    sym(-0.66, -0.52, 0.37, 0.40, 0.80, 0.87, 'C2', 'head')          # cheek tuft
    span(-0.72, -0.40, -0.26, 0.26, 0.77, 0.80, 'C4', 'head')       # chin underside
    # crown spots and side spots
    for y, x in ((-0.66, 0.0), (-0.58, -0.14), (-0.56, 0.13), (-0.46, -0.04), (-0.46, 0.16)):
        span(y - 0.025, y + 0.025, x - 0.025, x + 0.025, 1.24, 1.25, 'RD', 'head')
    sym(-0.56, -0.50, 0.35, 0.355, 1.04, 1.09, 'RD', 'head')
    sym(-0.47, -0.42, 0.35, 0.355, 1.00, 1.04, 'RD', 'head')
    for x, z in ((-0.06, 1.155), (0.03, 1.165), (0.13, 1.15)):           # forehead dots above the eyes
        span(-0.765, -0.76, x - 0.018, x + 0.018, z - 0.016, z + 0.016, 'RD', 'head')
    # muzzle: short cream block, pink nose, little cat mouth, whisker dots
    span(-0.86, -0.76, -0.13, 0.13, 0.81, 0.95, 'CR', 'head')
    span(-0.84, -0.76, -0.08, 0.08, 0.95, 0.98, 'CR', 'head')
    span(-0.875, -0.86, -0.055, 0.055, 0.91, 0.955, 'NS', 'head')
    span(-0.875, -0.86, -0.025, 0.025, 0.89, 0.91, 'NS', 'head')
    span(-0.88, -0.875, -0.035, -0.01, 0.935, 0.948, 'WH', 'head')
    span(-0.865, -0.86, -0.008, 0.008, 0.855, 0.89, 'ND', 'head')
    sym(-0.865, -0.86, 0.008, 0.05, 0.845, 0.86, 'ND', 'head')
    for sx in (1, -1):
        for x, z in ((0.085, 0.90), (0.11, 0.87), (0.11, 0.93)):
            span(-0.865, -0.86, (x - 0.008) * sx, (x + 0.008) * sx, z - 0.008, z + 0.008, 'ND', 'head')
    for sx in (1, -1):   # big eyes: dark block, aqua iris, 2 shines; blush
        span(-0.775, -0.76, 0.08 * sx, 0.23 * sx, 0.97, 1.13, 'EY', 'head')
        span(-0.78, -0.775, 0.10 * sx, 0.18 * sx, 0.98, 1.05, 'IR', 'head')
        span(-0.785, -0.775, 0.145 * sx, 0.20 * sx, 1.075, 1.115, 'WH', 'head')
        span(-0.785, -0.775, 0.10 * sx, 0.12 * sx, 0.99, 1.01, 'WH', 'head')
        span(-0.77, -0.76, 0.24 * sx, 0.31 * sx, 0.89, 0.935, 'PK', 'head')
    # small round ears: dark backs, pink inside
    for sx, s in K.sides():
        b = f'ear.{s}'
        span(-0.58, -0.46, 0.15 * sx, 0.31 * sx, 1.18, 1.30, 'C1', b)
        span(-0.57, -0.47, 0.18 * sx, 0.28 * sx, 1.30, 1.34, 'C2', b)
        span(-0.585, -0.58, 0.18 * sx, 0.28 * sx, 1.21, 1.29, 'IN', b)
        span(-0.46, -0.45, 0.16 * sx, 0.30 * sx, 1.19, 1.31, 'ER', b)


def tail(rz, rx=(0, 0, 0, 0, 0)):
    return {f'tail{i + 1}': (rx[i], 0, rz[i]) for i in range(5)}


def idle(f):     # breathing, a curious head tilt, an ear flick, the big tail curl sways and its tip flicks
    ph = TAU * f / 90
    tw = max(0, S(TAU * f / 45) - 0.8) * 5
    flick = max(0, S(ph - 1.0) - 0.7) * 3.3
    p = {'body': (1.5 * S(ph), 0, 0), 'head': (-2 * S(ph + 0.6), 9 * S(ph + 1), 6 * S(ph)),
         'ear.L': (-12 * tw, 0, 0), 'ear.R': (3 * S(ph * 2), 0, 0)}
    p.update(tail((6 * S(ph), 7 * S(ph - 0.6), 8 * S(ph - 1.2), 9 * S(ph - 1.8), 10 * S(ph - 2.4)),
                  (2 * S(ph), 3 * S(ph - 0.6), 3 * S(ph - 1.2), -8 * flick, -18 * flick)))
    return p


def hop(f):      # bouncy bound: front pair then back pair, body rocks, the tail curl bobs behind
    ph = TAU * f / 24; c = math.cos(ph)
    a = 30 * S(ph)
    p = {'leg.L': (-a, 0, 0), 'leg.R': (-a, 0, 0), 'hind.L': (a, 0, 0), 'hind.R': (a, 0, 0),
         'body': (5 * c, 0, 0), 'head': (-4 * c, 0, 0),
         'ear.L': (6 * abs(c), 0, 0), 'ear.R': (6 * abs(c), 0, 0),
         'root_loc': (0, 0, 0.12 * abs(S(ph)))}
    p.update(tail((4 * S(ph), 5 * S(ph - 0.5), 6 * S(ph - 1.0), 7 * S(ph - 1.5), 8 * S(ph - 2.0)),
                  (-5 * S(ph - 0.4), -5 * S(ph - 0.8), -5 * S(ph - 1.2), -7 * S(ph - 1.6), -9 * S(ph - 2.0))))
    return p


def cheer(f):    # crouch -> playful pounce-jump with both front paws batting -> land, tail swishing
    if f < 8: cr, up = EASE(f / 8), 0
    elif f < 26: u = (f - 8) / 18; cr, up = 1 - EASE(min(u * 3, 1)), S(math.pi * u)
    elif f < 34: cr, up = S(math.pi * (f - 26) / 8) * 0.8, 0
    else: cr, up = 0, 0
    bat = 25 * S(TAU * f / 9) * up
    sw = S(TAU * f / 18) * (up + 0.4 * cr)
    p = {'body': (8 * cr - 22 * up, 0, 0), 'head': (-6 * cr + 14 * up, 0, 8 * S(TAU * f / 18) * up),
         'leg.L': (-60 * up + bat + 10 * cr, 0, 0), 'leg.R': (-60 * up - bat + 10 * cr, 0, 0),
         'hind.L': (30 * up - 10 * cr, 0, 0), 'hind.R': (30 * up - 10 * cr, 0, 0),
         'ear.L': (-10 * cr, 0, 0), 'ear.R': (-10 * cr, 0, 0),
         'root_loc': (0, 0, 0.6 * up - 0.08 * cr)}
    p.update(tail((14 * sw, 16 * sw, 18 * sw, 20 * sw, 22 * sw), (12 * up, 10 * up, 0, -8 * up, -14 * up)))
    return p


CLIPS = {'Idle': (90, idle), 'Hop': (24, hop), 'Cheer': (36, cheer)}
PREVIEW = dict(target=(0, 0.0, 0.85), ortho=3.1, shots=[('Cheer', 17), ('Hop', 6)], loop='Idle')
