# Narwhal Calf (Rare): a round baby narwhal with a swirly ice horn, that floats along.
# Built on the Spirit Whale's floating box rig (the Rare pets set the bar). Traits: a chubby blue-grey calf that
# hovers (lowest point about 0.25 m up), a big round melon head with a pale chin and belly, dark speckles over its
# back, a long spiral ice horn pointing forward and up (twisted bands of light and blue ice, each band turned a
# little more than the last), round flippers and a tail that sweeps up into wide flukes.
import math
S, TAU = math.sin, math.tau
EASE = lambda u: u * u * (3 - 2 * u)

NAME = 'NarwhalCalf'
RARITY = 'Rare'
STUDS = 5.0
# blue-grey skin in 4 tones (C2 tops, C1 main, C3 sides, C4 dark under-edges) + pale belly (BL, BD shade),
# dark speckles (SP), the ice horn (HA pale ice, HB blue ice, HC deep ice, HT tip), face
PALETTE = dict(C1='a3b6d0', C2='c6d4e8', C3='889cba', C4='6b7f9f', BL='f1f6fc', BD='cfdcee', SP='3d4b69',
               HA='f5fcff', HB='9fdcf7', HC='4ea6dc', HT='ffffff',
               EY='161b2a', IR='3d82d6', WH='ffffff', MO='2a2440', PK='ff9fbe')
GLOW = set()
HP = (0, -0.12, 0.64)   # neck (where the head meets the body)
BONES = [('root', (0, 0, 0), (0, 0, 0.3), None),
         ('body', (0, 0.05, 0.64), (0, 0.05, 0.94), 'root'),
         ('head', HP, (0, -0.40, 0.64), 'body'),
         ('tail1', (0, 0.14, 0.62), (0, 0.36, 0.64), 'body'),
         ('tail2', (0, 0.36, 0.64), (0, 0.54, 0.72), 'tail1'),
         ('tail3', (0, 0.54, 0.72), (0, 0.78, 0.86), 'tail2')]
for _s, _sx in (('L', 1), ('R', -1)):
    BONES += [(f'fin.{_s}', (0.40 * _sx, -0.24, 0.46), (0.66 * _sx, -0.22, 0.38), 'body')]
HEAD = None
HORN_BASE = (0, -0.60, 0.84)
HORN_DIR = (0, -0.64, 0.77)
HORN_LEN = 0.70


def build(K):
    span, sym = K.span, K.sym
    # head: a big round melon, wider and taller than the body behind it (the chibi look)
    span(-0.46, -0.14, -0.24, 0.24, 0.28, 0.34, 'BD', 'head')       # chin underside
    span(-0.56, -0.08, -0.36, 0.36, 0.34, 0.42, 'BL', 'head')       # pale chin
    span(-0.60, -0.06, -0.42, 0.42, 0.42, 0.84, 'C1', 'head')       # core
    span(-0.56, -0.08, -0.37, 0.37, 0.84, 0.92, 'C1', 'head')       # upper step
    span(-0.48, -0.12, -0.29, 0.29, 0.92, 0.98, 'C1', 'head')       # dome
    span(-0.40, -0.18, -0.20, 0.20, 0.98, 1.01, 'C2', 'head')       # dome top
    sym(-0.54, -0.12, 0.42, 0.45, 0.48, 0.80, 'C3', 'head')          # side step
    sym(-0.50, -0.14, 0.37, 0.40, 0.84, 0.89, 'C2', 'head')          # light shoulder of the dome
    span(-0.63, -0.60, -0.34, 0.34, 0.47, 0.81, 'C1', 'head')       # rounded front plate
    span(-0.62, -0.56, -0.30, 0.30, 0.37, 0.47, 'BL', 'head')       # pale mouth
    # body: much narrower and lower, stepping down toward the tail (a round bean, not a log)
    span(-0.10, 0.16, -0.33, 0.33, 0.40, 0.82, 'C1', 'body')
    span(-0.10, 0.14, -0.27, 0.27, 0.82, 0.88, 'C1', 'body')
    span(-0.06, 0.10, -0.18, 0.18, 0.88, 0.91, 'C2', 'body')
    span(-0.10, 0.14, -0.27, 0.27, 0.35, 0.40, 'BL', 'body')        # pale belly
    sym(-0.06, 0.14, 0.33, 0.36, 0.46, 0.76, 'C3', 'body')
    # dark speckles over the back and the upper sides
    for y, x in ((-0.42, 0.13), (-0.34, -0.15), (-0.25, 0.05), (-0.18, -0.07)):
        span(y - 0.035, y + 0.035, x - 0.035, x + 0.035, 1.01, 1.02, 'SP', 'head')
    for y, x in ((-0.02, 0.10), (0.06, -0.11)):
        span(y - 0.035, y + 0.035, x - 0.035, x + 0.035, 0.91, 0.92, 'SP', 'body')
    for y, z in ((-0.46, 0.76), (-0.30, 0.82), (-0.38, 0.66)):
        sym(y - 0.03, y + 0.03, 0.45, 0.455, z - 0.025, z + 0.025, 'SP', 'head')
    for y, z in ((-0.02, 0.84), (0.08, 0.79)):
        sym(y - 0.03, y + 0.03, 0.33, 0.335, z - 0.025, z + 0.025, 'SP', 'body')
    # tail: tapering stalk sweeping up into wide flukes held high
    span(0.14, 0.38, -0.24, 0.24, 0.46, 0.78, 'C1', 'tail1')
    span(0.16, 0.34, -0.17, 0.17, 0.78, 0.82, 'C2', 'tail1')
    span(0.16, 0.36, -0.17, 0.17, 0.42, 0.46, 'BL', 'tail1')
    sym(0.16, 0.34, 0.24, 0.26, 0.52, 0.72, 'C3', 'tail1')
    span(0.22, 0.28, -0.03, 0.03, 0.82, 0.83, 'SP', 'tail1')
    span(0.36, 0.56, -0.15, 0.15, 0.58, 0.82, 'C1', 'tail2')
    span(0.38, 0.54, -0.10, 0.10, 0.82, 0.85, 'C2', 'tail2')
    span(0.38, 0.54, -0.10, 0.10, 0.55, 0.58, 'BL', 'tail2')
    span(0.54, 0.68, -0.12, 0.12, 0.76, 0.90, 'C3', 'tail3')        # hub
    for sx in (1, -1):
        span(0.56, 0.72, 0.10 * sx, 0.27 * sx, 0.80, 0.90, 'C1', 'tail3')
        span(0.62, 0.78, 0.25 * sx, 0.40 * sx, 0.83, 0.92, 'C1', 'tail3')
        span(0.70, 0.82, 0.38 * sx, 0.47 * sx, 0.86, 0.94, 'C3', 'tail3')     # fluke tips curl back and up
        span(0.58, 0.70, 0.12 * sx, 0.36 * sx, 0.90, 0.92, 'C2', 'tail3')     # light top
        span(0.72, 0.76, 0.10 * sx, 0.22 * sx, 0.80, 0.88, 'C4', 'tail3')     # notch edge
    # round flippers, out and a little down
    for sx, s in K.sides():
        b = f'fin.{s}'
        span(-0.36, -0.10, 0.42 * sx, 0.56 * sx, 0.40, 0.49, 'C3', b)
        span(-0.34, -0.12, 0.56 * sx, 0.67 * sx, 0.36, 0.45, 'C3', b)
        span(-0.30, -0.14, 0.67 * sx, 0.73 * sx, 0.34, 0.42, 'C4', b)
        span(-0.32, -0.12, 0.44 * sx, 0.62 * sx, 0.49, 0.51, 'C2', b)
    # face on the front plate (y -0.63): big eyes, little smile, blush
    span(-0.645, -0.63, -0.15, 0.15, 0.44, 0.56, 'BL', 'head')     # pale snout round the smile
    span(-0.64, -0.63, -0.11, 0.11, 0.56, 0.58, 'BL', 'head')
    span(-0.65, -0.645, -0.07, 0.07, 0.49, 0.505, 'MO', 'head')
    sym(-0.65, -0.645, 0.07, 0.10, 0.505, 0.525, 'MO', 'head')
    for sx in (1, -1):
        span(-0.64, -0.63, 0.08 * sx, 0.24 * sx, 0.58, 0.75, 'EY', 'head')
        span(-0.645, -0.64, 0.10 * sx, 0.19 * sx, 0.59, 0.66, 'IR', 'head')
        span(-0.65, -0.64, 0.155 * sx, 0.22 * sx, 0.69, 0.735, 'WH', 'head')
        span(-0.65, -0.64, 0.10 * sx, 0.125 * sx, 0.605, 0.63, 'WH', 'head')
        span(-0.635, -0.63, 0.23 * sx, 0.31 * sx, 0.53, 0.58, 'PK', 'head')
    # the spiral ice horn: a collar, then bands of pale and blue ice, each turned a little more than the last,
    # with a deep-blue ridge winding round them (the swirl)
    a = K.Vector(HORN_BASE); d = K.Vector(HORN_DIR).normalized()
    F = K.frame(a, a + d)
    K.box(a + d * 0.01, (0.22, 0.22, 0.07), 'BD', 'head', R=F)
    n = 7; seg = HORN_LEN / n
    for i in range(n):
        w = 0.17 - 0.115 * i / (n - 1)
        th = math.radians(20 * i)
        R = F @ K.Euler((0, 0, th)).to_matrix()
        c = a + d * (0.04 + seg * (i + 0.5))
        K.box(c, (w, w, seg + 0.012), 'HB' if i % 2 else 'HA', 'head', R=R)
        ph = math.radians(70 * i)
        off = F @ K.Vector((math.cos(ph), math.sin(ph), 0)) * (w * 0.5)
        K.box(c + off, (0.04, 0.04, seg * 0.9), 'HC', 'head', R=R)
    K.box(a + d * (0.04 + HORN_LEN + 0.03), (0.04, 0.04, 0.07), 'HT', 'head', R=F)


def idle(f):    # float bob; the head looks about, the tail sways and flicks, the flippers paddle in turn
    ph = TAU * f / 90
    fl = max(0, S(ph * 2 - 0.5) - 0.75) * 4             # a happy tail flick twice a loop
    return {'body': (2.5 * S(ph), 0, 1.5 * S(ph + 1.0)),
            'head': (-3 * S(ph + 0.6), 3 * S(ph + 1.4), 7 * S(ph)),
            'tail1': (-5 * S(ph - 0.6) + 6 * fl, 0, 4 * S(ph)), 'tail2': (-7 * S(ph - 1.2) + 10 * fl, 0, 5 * S(ph - 0.6)),
            'tail3': (-9 * S(ph - 1.8) + 14 * fl, 0, 6 * S(ph - 1.2)),
            'fin.L': (6 * S(ph * 2), 14 * S(ph * 2), 0), 'fin.R': (6 * S(ph * 2 + math.pi), -14 * S(ph * 2 + math.pi), 0),
            'root_loc': (0, 0, 0.045 * S(ph))}


def hop(f):     # swim along: an up-and-down wave through the body and tail, flippers stroke, a bob
    ph = TAU * f / 24
    return {'body': (4 * S(ph), 0, 0), 'head': (-3 * S(ph + 0.5), 0, 0),
            'tail1': (-12 * S(ph - 0.8), 0, 0), 'tail2': (-16 * S(ph - 1.6), 0, 0), 'tail3': (-20 * S(ph - 2.4), 0, 0),
            'fin.L': (10 * S(ph), 18 * S(ph), 0), 'fin.R': (10 * S(ph), -18 * S(ph), 0),
            'root_loc': (0, 0, 0.06 * S(ph + 0.6))}


def cheer(f):   # a happy leap: rise nose-up, spin round once, flukes wag, flippers flap; settle back
    L = 36
    t = EASE(max(0, min(f / 6, 1, (L - f) / 6)))
    spin = 360 * EASE(min(f / 26, 1))
    up = S(math.pi * min(f / 30, 1))
    wag = S(TAU * f / 9) * t
    return {'root': (0, 0, spin % 360), 'body': (-12 * t, 0, 0), 'head': (-6 * t, 0, 0),
            'tail1': (10 * t, 0, 14 * wag), 'tail2': (12 * t, 0, 18 * wag), 'tail3': (14 * t, 0, 22 * wag),
            'fin.L': (0, 35 * t * S(TAU * f / 8), 0), 'fin.R': (0, -35 * t * S(TAU * f / 8), 0),
            'root_loc': (0, 0, 0.35 * up)}


CLIPS = {'Idle': (90, idle), 'Hop': (24, hop), 'Cheer': (36, cheer)}
PREVIEW = dict(target=(0, -0.08, 0.72), ortho=2.8, shots=[('Cheer', 24), ('Hop', 6)], loop='Idle')
