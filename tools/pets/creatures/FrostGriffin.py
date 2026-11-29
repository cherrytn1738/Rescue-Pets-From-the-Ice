# Frost Griffin (Epic): half snowy owl, half lion cub, with crystal-tipped wings.
# Built from the Snowy Owlet's head on the Ice Wolf Pup's quadruped body. Traits: the front half a snowy owl (a big
# round white feathered head with dark speckles, golden eyes, a small dark hooked beak, little feathered ear tufts,
# a puffed white chest with dark bars, feathered front legs with dark talons), the back half a tawny lion cub
# (cream-gold body, round lion paws, a long tail ending in a brown tuft), white feather tips spilling over where
# they meet, and two raised feathered wings, frost-blue below, each long feather tipped with an ice crystal whose
# point glows (GLOW = the crystal points only).
import math
S, TAU = math.sin, math.tau
EASE = lambda u: u * u * (3 - 2 * u)

NAME = 'FrostGriffin'
RARITY = 'Epic'
STUDS = 5.0
# owl white in 4 tones (W2 tops, W1 main, W3 sides, W4 underside) + dark speckles (SP); lion tawny in 4 tones
# (L2 tops, L1 main, L3 sides, L4 underside) + tail tuft (TU, TL); frost feathers (FR, FD), ice crystals (IC) with
# glowing points (GC); beak (BK, BD), talons (CL), toe grooves (PD); eyes
PALETTE = dict(W1='f2f5fa', W2='ffffff', W3='d6e0ec', W4='aebdcf', SP='3a4256',
               L1='ffcb78', L2='ffe0a0', L3='e9aa52', L4='b67a3a', TU='bf7436', TL='dc9a55',
               FR='a6dbff', FD='70bdf0', IC='c9f3ff', GC='86eeff',
               BK='ecb43e', BD='b97c22', CL='3a3f4c', PD='8a6238',
               EY='1a1b26', IR='ffd84a', WH='ffffff', PK='ffa6b8')
GLOW = {'GC'}
HP = (0, -0.36, 0.80)   # head pivot (neck)
SH = (0.27, -0.06, 0.74)  # left wing shoulder
TILT = 42                 # wings lean out this many degrees from upright
BONES = [('root', (0, 0, 0), (0, 0, 0.3), None),
         ('body', (0, 0.02, 0.5), (0, 0.02, 0.8), 'root'),
         ('head', HP, (0, -0.36, 1.2), 'body'),
         ('tail1', (0, 0.50, 0.60), (0, 0.70, 0.66), 'body'),
         ('tail2', (0, 0.70, 0.66), (0, 0.88, 0.78), 'tail1'),
         ('tail3', (0, 0.88, 0.78), (0, 0.94, 0.94), 'tail2')]
for s, sx in (('L', 1), ('R', -1)):
    BONES += [(f'wing.{s}', (SH[0] * sx, SH[1], SH[2]), (SH[0] * sx + 0.3 * sx, SH[1] + 0.1, SH[2] + 0.5), 'body'),
              (f'leg.{s}', (0.17 * sx, -0.24, 0.30), (0.17 * sx, -0.24, 0.0), 'body'),
              (f'hind.{s}', (0.17 * sx, 0.32, 0.30), (0.17 * sx, 0.32, 0.0), 'body')]
HEAD = dict(scale=1.35, pivot=HP, bones=('head',))


def build(K):
    span, sym = K.span, K.sym
    # ---- back half: tawny lion cub (as big as the owl half, so it shows from the front too) ----
    span(0.0, 0.44, -0.24, 0.24, 0.24, 0.30, 'L4', 'body')          # belly
    span(-0.06, 0.50, -0.31, 0.31, 0.28, 0.72, 'L1', 'body')        # core
    sym(0.02, 0.46, 0.31, 0.34, 0.34, 0.66, 'L3', 'body')           # side step
    span(-0.02, 0.46, -0.25, 0.25, 0.72, 0.77, 'L2', 'body')        # back
    span(0.50, 0.54, -0.22, 0.22, 0.34, 0.64, 'L3', 'body')         # round rump
    # ---- front half: snowy owl chest, puffed out, dark bars (a little narrower than the lion half behind) ----
    span(-0.36, 0.0, -0.22, 0.22, 0.24, 0.30, 'W4', 'body')         # underside
    span(-0.40, 0.02, -0.28, 0.28, 0.28, 0.76, 'W1', 'body')        # core
    sym(-0.36, -0.02, 0.28, 0.30, 0.34, 0.70, 'W3', 'body')         # side step
    span(-0.34, 0.0, -0.23, 0.23, 0.76, 0.81, 'W2', 'body')         # shoulders top
    span(-0.46, -0.40, -0.24, 0.24, 0.32, 0.72, 'W2', 'body')       # puffed chest
    span(-0.50, -0.46, -0.16, 0.16, 0.38, 0.64, 'W2', 'body')
    for x, z in ((-0.08, 0.56), (0.07, 0.58), (0.0, 0.47), (-0.09, 0.41), (0.09, 0.40)):   # bars on the chest
        span(-0.505, -0.50, x - 0.04, x + 0.04, z, z + 0.028, 'SP', 'body')
    for x, z in ((-0.20, 0.62), (0.20, 0.56), (-0.20, 0.44)):
        span(-0.465, -0.46, x - 0.035, x + 0.035, z, z + 0.028, 'SP', 'body')
    # white feather tips spilling back over the lion half (a jagged seam)
    for i, (z0, z1) in enumerate(((0.62, 0.74), (0.46, 0.58), (0.34, 0.44))):
        sym(0.02, 0.10 if i != 1 else 0.14, 0.28, 0.345, z0, z1, 'W1', 'body')
    span(0.02, 0.12, -0.18, 0.18, 0.76, 0.80, 'W1', 'body')
    # front legs: feathered owl legs with dark talons
    for sx, s in K.sides():
        b = f'leg.{s}'
        span(-0.32, -0.16, 0.09 * sx, 0.26 * sx, 0.10, 0.30, 'W1', b)
        span(-0.34, -0.14, 0.08 * sx, 0.27 * sx, 0.03, 0.10, 'W2', b)              # fluffy feathered foot
        for dx in (0.12, 0.175, 0.23):
            span(-0.39, -0.34, (dx - 0.018) * sx, (dx + 0.018) * sx, 0.0, 0.035, 'CL', b)
    # hind legs: lion legs, a big round haunch, big paws with toe grooves
    for sx, s in K.sides():
        b = f'hind.{s}'
        span(0.24, 0.40, 0.09 * sx, 0.26 * sx, 0.07, 0.30, 'L1', b)
        span(0.20, 0.42, 0.08 * sx, 0.27 * sx, 0.0, 0.07, 'L2', b)
        for dx in (0.14, 0.21):
            span(0.195, 0.205, (dx - 0.007) * sx, (dx + 0.007) * sx, 0.0, 0.05, 'PD', b)
        span(0.16, 0.48, 0.34 * sx, 0.38 * sx, 0.30, 0.60, 'L3', b)               # haunch
        span(0.20, 0.44, 0.34 * sx, 0.37 * sx, 0.60, 0.64, 'L2', b)
    # lion tail: thick, sweeps back and up, ends in a big fluffy brown tuft
    span(0.50, 0.72, -0.06, 0.06, 0.56, 0.68, 'L1', 'tail1')
    span(0.52, 0.70, -0.04, 0.04, 0.68, 0.70, 'L2', 'tail1')
    K.limb((0, 0.70, 0.62), (0, 0.88, 0.78), 0.11, 0.11, 'L1', 'tail2', extend=0.08)
    span(0.84, 1.02, -0.10, 0.10, 0.80, 0.94, 'TU', 'tail3')        # tuft: a stepped flame of brown fur
    span(0.86, 1.00, -0.075, 0.075, 0.74, 0.80, 'TU', 'tail3')
    span(0.86, 1.00, -0.075, 0.075, 0.94, 1.01, 'TL', 'tail3')
    span(0.89, 0.97, -0.04, 0.04, 1.01, 1.06, 'TL', 'tail3')
    sym(0.87, 0.99, 0.10, 0.12, 0.83, 0.92, 'TL', 'tail3')
    # ---- wings: raised and leaning out; coverts white with dark bars, frost-blue feathers, crystal tips ----
    for sx, s in K.sides():
        b = f'wing.{s}'
        Rw = K.Euler((0, math.radians(TILT * sx), 0)).to_matrix()
        O = K.Vector((SH[0] * sx, SH[1], SH[2]))

        def wbox(v0, v1, u0, u1, k, t=0.07, dx=0.0):
            """a box in the wing's plane: v back along the body, u up the leaning wing, t thick"""
            c = O + Rw @ K.Vector((dx * sx, (v0 + v1) / 2, (u0 + u1) / 2))
            K.box(c, (t, v1 - v0, u1 - u0), k, b, R=Rw)

        wbox(-0.12, 0.22, -0.02, 0.20, 'W1', 0.09)                    # shoulder coverts
        wbox(-0.08, 0.30, 0.20, 0.34, 'W2', 0.08)                     # second covert row
        wbox(0.02, 0.09, 0.09, 0.12, 'SP', 0.02, 0.045)               # dark bars on the coverts
        wbox(0.14, 0.21, 0.25, 0.28, 'SP', 0.02, 0.04)
        wbox(-0.02, 0.40, 0.34, 0.43, 'FD', 0.07)                     # frost row
        for i, (v0, top, k) in enumerate(((-0.06, 0.76, 'FR'), (0.03, 0.70, 'W2'), (0.12, 0.64, 'FR'),
                                          (0.21, 0.57, 'W2'), (0.30, 0.50, 'FR'))):
            wbox(v0, v0 + 0.09, 0.34, top, k, 0.06)                   # long feathers, fanning shorter to the back
            wbox(v0 + 0.01, v0 + 0.08, top, top + 0.08, 'IC', 0.05)   # ice crystal tip
            wbox(v0 + 0.025, v0 + 0.065, top + 0.08, top + 0.125, 'GC', 0.035)   # its glowing point
    # ---- head (scaled 1.35 round the neck): snowy owl ----
    span(-0.46, -0.30, -0.22, 0.22, 0.70, 0.86, 'W1', 'head')       # neck
    span(-0.66, -0.30, -0.32, 0.32, 0.80, 1.14, 'W1', 'head')       # skull
    span(-0.62, -0.32, -0.28, 0.28, 1.14, 1.20, 'W1', 'head')       # rounded top
    span(-0.56, -0.38, -0.20, 0.20, 1.20, 1.23, 'W2', 'head')       # crown
    sym(-0.60, -0.36, 0.32, 0.35, 0.86, 1.08, 'W3', 'head')          # cheek step
    span(-0.62, -0.34, -0.26, 0.26, 0.77, 0.80, 'W4', 'head')       # chin underside
    span(-0.30, -0.27, -0.26, 0.26, 0.86, 1.10, 'W3', 'head')       # back of the head
    for y, x in ((-0.52, -0.12), (-0.48, 0.10), (-0.42, -0.02), (-0.40, 0.18)):     # crown speckles
        span(y - 0.025, y + 0.025, x - 0.03, x + 0.03, 1.23, 1.24, 'SP', 'head')
    sym(-0.50, -0.44, 0.35, 0.355, 1.00, 1.03, 'SP', 'head')
    sym(-0.42, -0.36, 0.35, 0.355, 0.94, 0.97, 'SP', 'head')
    # short feathered ear tufts sweeping up and back like a crest, frost tips
    for sx in (1, -1):
        K.limb((0.18 * sx, -0.50, 1.17), (0.24 * sx, -0.42, 1.29), 0.11, 0.09, 'W1', 'head', extend=0.06)
        K.limb((0.24 * sx, -0.42, 1.29), (0.28 * sx, -0.33, 1.35), 0.075, 0.065, 'FR', 'head', extend=0.04)
    # facial disc and the face (front y -0.66)
    span(-0.67, -0.66, -0.32, 0.32, 0.82, 1.14, 'FR', 'head')       # frosty rim round the facial disc
    span(-0.675, -0.66, -0.30, 0.30, 0.84, 1.12, 'W2', 'head')
    for sx in (1, -1):   # big round owl eyes on the white disc: golden iris ring, big dark pupil, 2 shines; blush
        span(-0.68, -0.675, 0.08 * sx, 0.24 * sx, 0.89, 1.09, 'IR', 'head')
        span(-0.68, -0.675, 0.06 * sx, 0.26 * sx, 0.91, 1.07, 'IR', 'head')
        span(-0.69, -0.68, 0.11 * sx, 0.21 * sx, 0.92, 1.06, 'EY', 'head')
        span(-0.69, -0.68, 0.095 * sx, 0.225 * sx, 0.935, 1.045, 'EY', 'head')
        span(-0.70, -0.69, 0.15 * sx, 0.20 * sx, 0.995, 1.04, 'WH', 'head')
        span(-0.70, -0.69, 0.11 * sx, 0.13 * sx, 0.94, 0.96, 'WH', 'head')
        span(-0.68, -0.675, 0.25 * sx, 0.30 * sx, 0.84, 0.88, 'PK', 'head')
    # small golden hooked beak between the eyes
    span(-0.72, -0.675, -0.045, 0.045, 0.90, 0.99, 'BK', 'head')
    span(-0.75, -0.72, -0.035, 0.035, 0.87, 0.96, 'BK', 'head')
    span(-0.76, -0.735, -0.025, 0.025, 0.84, 0.88, 'BD', 'head')


def idle(f):     # breathing, a big owl head tilt and back, a wing ruffle, the tail swishes
    ph = TAU * f / 96
    t = EASE(min(f / 14, 1)) if f < 48 else 1 - EASE(min((f - 48) / 14, 1))
    ru = max(0, S(TAU * f / 48 - 1.0) - 0.7) * 3.3
    return {'body': (1.5 * S(ph), 0, 0), 'head': (-3 * t, 16 * t, 5 * S(ph)),
            'wing.L': (0, 6 * ru + 2 * S(ph), 0), 'wing.R': (0, -6 * ru - 2 * S(ph), 0),
            'tail1': (0, 0, 10 * S(ph * 2)), 'tail2': (0, 0, 12 * S(ph * 2 - 0.7)), 'tail3': (0, 0, 14 * S(ph * 2 - 1.4))}


def hop(f):      # trot: diagonal pairs, the wings beat lightly, the tail swings late
    ph = TAU * f / 24; c = math.cos(ph)
    a = 28 * S(ph); w = 12 * S(ph * 2)
    return {'leg.L': (-a, 0, 0), 'hind.R': (-a, 0, 0), 'leg.R': (a, 0, 0), 'hind.L': (a, 0, 0),
            'body': (0, 3 * c, 2 * S(ph)), 'head': (-3 * abs(S(ph)), -3 * c, -2 * S(ph)),
            'wing.L': (0, w, 0), 'wing.R': (0, -w, 0),
            'tail1': (-5, 0, 10 * S(ph - 0.8)), 'tail2': (0, 0, 12 * S(ph - 1.4)), 'tail3': (0, 0, 14 * S(ph - 2.0)),
            'root_loc': (0, 0, 0.06 * abs(S(ph)))}


def cheer(f):    # crouch, leap with big wing beats, land
    if f < 8: cr, up = EASE(f / 8), 0
    elif f < 28: u = (f - 8) / 20; cr, up = 1 - EASE(min(u * 3, 1)), S(math.pi * u)
    elif f < 36: cr, up = S(math.pi * (f - 28) / 8) * 0.8, 0
    else: cr, up = 0, 0
    w = (S(TAU * f / 8) + 1) / 2 * up
    return {'body': (6 * cr - 10 * up, 0, 0), 'head': (-6 * cr + 12 * up, 0, 0),
            'wing.L': (0, 10 * cr + 45 * w - 10 * up, 0), 'wing.R': (0, -10 * cr - 45 * w + 10 * up, 0),
            'leg.L': (-35 * up + 8 * cr, 0, 0), 'leg.R': (-35 * up + 8 * cr, 0, 0),
            'hind.L': (30 * up - 8 * cr, 0, 0), 'hind.R': (30 * up - 8 * cr, 0, 0),
            'tail1': (-20 * up, 0, 10 * S(TAU * f / 10)), 'tail2': (-15 * up, 0, 12 * S(TAU * f / 10 - 0.7)),
            'tail3': (0, 0, 14 * S(TAU * f / 10 - 1.4)),
            'root_loc': (0, 0, 0.7 * up - 0.06 * cr)}


CLIPS = {'Idle': (96, idle), 'Hop': (24, hop), 'Cheer': (40, cheer)}
PREVIEW = dict(target=(0, 0.05, 0.90), ortho=3.4, shots=[('Cheer', 18), ('Hop', 6)], loop='Idle')
