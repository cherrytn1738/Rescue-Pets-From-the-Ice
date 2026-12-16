"""The shared particle textures (docs/GAME_DESIGN.md, "Effects and auras"): white on transparent, so the
emitters give them their colour (ParticleEmitter.Color). 256 x 256 PNGs in assets/textures/particles/.

    python tools/make_particle_textures.py

soft_glow, sparkle, snowflake, ember, smoke_puff, star, water_droplet, rune_1..rune_4 (rune glyphs), corona, and the
building attacks' ice_chip, flame and beam_glow (AttackConfig). Names on the command line make only those.

The Flamethrower Turret's cartoon fire (AttackConfig.Fire) has two more makers, not 256 x 256:
    flame_band     512 x 128, white: the stream's band with flame-licked edges, wrapping along its length (its beams
                   tint it: the rim, the body, the core)
    flame_tongues  a 4 x 4 flipbook (1024 px) of one flame tongue growing, flickering and shrinking, its colours baked
                   in (a dark-red rim, orange, yellow, a white-hot core: TONGUE_PALETTES), one file per palette:
                   flame_tongue_fire, flame_tongue_plasma, flame_tongue_dark (the emitters leave them white)
"""
import math
import os
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "textures", "particles")
SIZE = 256
C = SIZE / 2


def canvas():
    return Image.new("L", (SIZE, SIZE), 0)


def save(alpha, name):
    """White everywhere; the shape lives in the alpha channel."""
    image = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
    image.putalpha(alpha)
    image.save(os.path.join(OUT, name + ".png"))
    print("wrote", name)


def radial(falloff=2.0, radius=1.0):
    a = canvas()
    px = a.load()
    for y in range(SIZE):
        for x in range(SIZE):
            d = math.hypot(x - C + 0.5, y - C + 0.5) / (C * radius)
            px[x, y] = int(255 * max(0.0, 1 - d) ** falloff)
    return a


def soft_glow():
    save(radial(2.2), "soft_glow")


def sparkle():
    a = canvas()
    d = ImageDraw.Draw(a)
    for angle, length, width in ((0, 0.95, 9), (90, 0.95, 9), (45, 0.55, 5), (135, 0.55, 5)):
        r = math.radians(angle)
        dx, dy = math.cos(r) * C * length, math.sin(r) * C * length
        d.polygon([(C - dx, C - dy), (C - dy / 10 * width / 9, C + dx / 10 * width / 9), (C + dx, C + dy), (C + dy / 10 * width / 9, C - dx / 10 * width / 9)], fill=255)
    a = a.filter(ImageFilter.GaussianBlur(2))
    save(ImageChops.lighter(a, radial(2.5, 0.4)), "sparkle")


def snowflake():
    a = canvas()
    d = ImageDraw.Draw(a)
    for k in range(6):
        r = math.radians(k * 60)
        ux, uy = math.cos(r), math.sin(r)
        end = (C + ux * C * 0.9, C + uy * C * 0.9)
        d.line([(C, C), end], fill=255, width=12)
        for t, branch in ((0.45, 0.28), (0.7, 0.2)):
            bx, by = C + ux * C * 0.9 * t, C + uy * C * 0.9 * t
            for side in (-1, 1):
                rr = r + side * math.radians(45)
                d.line([(bx, by), (bx + math.cos(rr) * C * branch, by + math.sin(rr) * C * branch)], fill=255, width=9)
    d.ellipse([C - 18, C - 18, C + 18, C + 18], fill=255)
    save(a.filter(ImageFilter.GaussianBlur(1.5)), "snowflake")


def ember():
    streak = canvas()
    ImageDraw.Draw(streak).ellipse([C - 22, C - 90, C + 22, C + 40], fill=200)
    save(ImageChops.lighter(radial(1.4, 0.55), streak.filter(ImageFilter.GaussianBlur(14))), "ember")


def smoke_puff():
    a = canvas()
    d = ImageDraw.Draw(a)
    for cx, cy, r in ((0.5, 0.55, 0.28), (0.35, 0.45, 0.22), (0.65, 0.42, 0.24), (0.5, 0.32, 0.22), (0.38, 0.62, 0.18), (0.63, 0.63, 0.19)):
        d.ellipse([SIZE * (cx - r), SIZE * (cy - r), SIZE * (cx + r), SIZE * (cy + r)], fill=170)
    a = a.filter(ImageFilter.GaussianBlur(16))
    save(a, "smoke_puff")


def star():
    a = canvas()
    points = []
    for k in range(10):
        r = math.radians(-90 + k * 36)
        rad = C * (0.9 if k % 2 == 0 else 0.38)
        points.append((C + math.cos(r) * rad, C + math.sin(r) * rad))
    ImageDraw.Draw(a).polygon(points, fill=255)
    save(a.filter(ImageFilter.GaussianBlur(2)), "star")


def water_droplet():
    a = canvas()
    d = ImageDraw.Draw(a)
    d.ellipse([C - 62, C - 20, C + 62, C + 104], fill=235)
    d.polygon([(C, C - 112), (C - 58, C + 30), (C + 58, C + 30)], fill=235)
    save(a.filter(ImageFilter.GaussianBlur(3)), "water_droplet")


RUNES = [  # simple invented glyphs, strokes in a unit square
    [((0.5, 0.1), (0.5, 0.9)), ((0.2, 0.3), (0.8, 0.3)), ((0.25, 0.75), (0.5, 0.55)), ((0.75, 0.75), (0.5, 0.55))],
    [((0.25, 0.1), (0.25, 0.9)), ((0.25, 0.1), (0.75, 0.35)), ((0.75, 0.35), (0.25, 0.55)), ((0.25, 0.55), (0.75, 0.9))],
    [((0.2, 0.2), (0.8, 0.8)), ((0.8, 0.2), (0.2, 0.8)), ((0.5, 0.05), (0.5, 0.35)), ((0.5, 0.65), (0.5, 0.95))],
    [((0.5, 0.1), (0.15, 0.5)), ((0.15, 0.5), (0.5, 0.9)), ((0.5, 0.9), (0.85, 0.5)), ((0.85, 0.5), (0.5, 0.1)), ((0.5, 0.35), (0.5, 0.65))],
]


def runes():
    for index, strokes in enumerate(RUNES, start=1):
        a = canvas()
        d = ImageDraw.Draw(a)
        for (x0, y0), (x1, y1) in strokes:
            d.line([(x0 * SIZE, y0 * SIZE), (x1 * SIZE, y1 * SIZE)], fill=255, width=18)
        glow = a.filter(ImageFilter.GaussianBlur(10)).point(lambda v: min(255, int(v * 1.6)))
        save(ImageChops.lighter(a, glow), "rune_%d" % index)


def corona():
    """The eclipse's corona (DarkTowers' Coronas, a camera-facing Beam through the black sun): a bright ring at 62% of the
    half-width (the sun's rim) with flame licks reaching out to 96%, 512 px. Premultiplied: its colour is its alpha
    (black where it's clear), so an additive Beam adds nothing outside the fire: white-on-clear textures showed their
    square's edge when a Beam's Brightness lifted them over a bright sky."""
    size = 512
    half = size / 2
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    licks = [(17, 0.0, 1.0), (11, 1.3, 0.7), (29, 2.1, 0.45)]  # (count, phase, weight): flame licks round the ring
    for y in range(size):
        for x in range(size):
            dx, dy = (x + 0.5 - half) / half, (y + 0.5 - half) / half
            r = math.hypot(dx, dy)
            if r < 0.56 or r > 0.97:
                continue
            a = math.atan2(dy, dx)
            lick = sum(w * max(0.0, math.sin(n * a + p)) ** 3 for n, p, w in licks) / 2.15
            reach = 0.7 + 0.26 * lick  # how far the fire reaches at this angle
            if r < 0.62:
                v = ((r - 0.56) / 0.06) ** 2
            elif r < 0.665:
                v = 1.0
            else:
                v = max(0.0, 1 - (r - 0.665) / max(0.01, reach - 0.665)) ** 1.6
            v *= max(0.0, min(1.0, (0.97 - r) / 0.05))  # (nothing near the edge)
            c = int(255 * v)
            px[x, y] = (c, c, c, c)
    img.save(os.path.join(OUT, "corona.png"))
    print("wrote corona")


def ice_chip():
    """A chip of ice knocked off the block by a building's hit (AttackConfig): an angular shard with a brighter edge
    facet, so a burst of them reads as broken ice, not snow or dust."""
    a = canvas()
    d = ImageDraw.Draw(a)
    shard = [(C - 70, C + 58), (C - 30, C - 92), (C + 46, C - 70), (C + 82, C + 18), (C + 18, C + 86)]
    d.polygon(shard, fill=200)
    d.polygon([(C - 30, C - 92), (C + 46, C - 70), (C + 6, C - 8)], fill=255)  # the lit facet
    d.line([(C - 30, C - 92), (C + 6, C - 8), (C + 18, C + 86)], fill=150, width=6)  # a crease between facets
    save(a.filter(ImageFilter.GaussianBlur(1.2)), "ice_chip")


def flame():
    """A tongue of flame for a building's fire (the Flamethrower Turret's stream, AttackConfig): a soft teardrop,
    brightest low in its body, fading to a pointed top."""
    a = canvas()
    px = a.load()
    for y in range(SIZE):
        for x in range(SIZE):
            v = (y - C) / C  # -1 at the top, +1 at the bottom
            half = 0.62 * (1 - ((v - 0.35) / 1.35) ** 2) if v < 0.35 else 0.62 * math.sqrt(max(0.0, 1 - ((v - 0.35) / 0.6) ** 2))
            if half <= 0:
                continue
            dx = abs(x - C + 0.5) / (C * half)
            if dx >= 1:
                continue
            core = (1 - dx) ** 1.2 * (0.55 + 0.45 * max(0.0, 1 - abs(v - 0.25)))
            px[x, y] = int(255 * min(1.0, core))
    save(a.filter(ImageFilter.GaussianBlur(4)), "flame")


def beam_glow():
    """A Beam's soft light (the building attacks' lamp glow, flame jet and sunbeam, BuildingAttacks): even along the
    beam (the image's x, so its brightness along it is the Beam's own Transparency) and soft across it (the image's y):
    a bright core in a wide halo, fading to nothing at the edges. A stretched soft_glow was brightest halfway along."""
    a = canvas()
    px = a.load()
    for y in range(SIZE):
        v = (y - C + 0.5) / C  # -1 .. 1 across the beam
        value = 0.62 * math.exp(-(v / 0.2) ** 2) + 0.38 * math.exp(-(v / 0.5) ** 2)
        value *= max(0.0, 1 - abs(v) ** 6)  # (to nothing at the very edges)
        for x in range(SIZE):
            px[x, y] = int(255 * min(1.0, value))
    save(a, "beam_glow")


def flame_band():
    """The Flamethrower Turret's stream (BuildingAttacks, AttackConfig.Fire): a white band with flame licks along both
    edges, drawn three times nested (the rim, the body and the core, each in its own colour and width), so the stream
    reads as cartoon fire with a darker outline. Along the beam is the image's x (it wraps: TextureMode Wrap), across it
    the y. The licks lean back towards the nozzle (the image's left) and differ on the two edges. Crisp edges (a cartoon
    shape, not a glow); 512 x 128."""
    import numpy as np
    width, height, ss = 512, 128, 4
    W, H = width * ss, height * ss
    x = (np.arange(W) + 0.5) / W  # 0..1 along the beam (wraps)
    def licks(phase, count, lean):
        # shark-fin licks pointing outwards, leaning back: each rises slowly and falls fast (sawtooth-like)
        u = (x * count + phase) % 1.0
        fin = np.where(u < lean, u / lean, (1 - u) / (1 - lean))
        return fin ** 2.2
    top = 0.5 + 0.42 * (0.65 * licks(0.0, 7, 0.78) + 0.35 * licks(0.37, 11, 0.7))
    bottom = 0.5 + 0.42 * (0.65 * licks(0.52, 6, 0.8) + 0.35 * licks(0.11, 13, 0.72))
    y = (np.arange(H) + 0.5) / H * 2 - 1  # -1 (top) .. 1 (bottom)
    inside = np.where(y[:, None] < 0, -y[:, None] <= top[None, :], y[:, None] <= bottom[None, :])
    alpha = Image.fromarray((inside * 255).astype("uint8"), "L").resize((width, height), Image.LANCZOS)
    image = Image.new("RGBA", (width, height), (255, 255, 255, 0))
    image.putalpha(alpha)
    image.save(os.path.join(OUT, "flame_band.png"))
    print("wrote flame_band")


# The flame tongues' palettes (AttackConfig.Fire's Tongues): rim (the cartoon outline), body, inner, core and the tips
# (the body turns this colour towards the top). Fire: a white-yellow core, bright orange, red only at the tips; plasma
# (the 5th upgrade's): violet round a white core; dark (the Darkfire Turret): dark crimson round a bright pink-white core.
TONGUE_PALETTES = {
    "fire": {"rim": (214, 52, 14), "body": (255, 128, 22), "inner": (255, 204, 44), "core": (255, 249, 210), "tip": (238, 64, 20)},
    "plasma": {"rim": (92, 22, 180), "body": (168, 82, 255), "inner": (214, 162, 255), "core": (250, 245, 255), "tip": (124, 40, 222)},
    "dark": {"rim": (30, 0, 10), "body": (138, 0, 28), "inner": (236, 24, 64), "core": (255, 196, 210), "tip": (78, 0, 20)},
}


def _teardrop(cx, cy, r, tx, ty, sway, power=0.95, steps=40):
    """A flame shape's outline: a round base (centre cx, cy, radius r) narrowing to a tip at (tx, ty), its middle bent
    sideways by sway (px). Image coordinates (y down)."""
    ax, ay = tx - cx, ty - cy
    length = math.hypot(ax, ay) or 1.0
    ux, uy = ax / length, ay / length
    nx, ny = -uy, ux  # (to the right of the way up)
    right, left = [], []
    for k in range(steps + 1):
        s = k / steps
        w = r * (1 - s) ** power
        bend = sway * math.sin(math.pi * s) * (0.4 + 0.6 * s)
        px, py = cx + ax * s + nx * bend, cy + ay * s + ny * bend
        right.append((px + nx * w, py + ny * w))
        left.append((px - nx * w, py - ny * w))
    base = []
    start = math.atan2(-ny, -nx)  # from the left side round the bottom (away from the tip) to the right side
    sign = 1 if math.cos(start + math.pi / 2) * -ux + math.sin(start + math.pi / 2) * -uy > 0 else -1
    for k in range(1, steps):
        a = start + sign * math.pi * k / steps
        base.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return right + left[::-1] + base


def flame_tongues():
    """The flame tongues (AttackConfig.Fire: the stream's flames, the splash, the licks up the block's face): a 4 x 4
    flipbook (FlipbookMode OneShot: a tongue's life), 1024 px, one per palette (flame_tongue_<palette>.png). Each frame a
    cartoon flame: a round base, a flickering pointed tip and two side licks, coloured in flat bands from its edge in
    (rim, body, inner, core) and redder towards the top, so it reads on white snow by day without any glow. It grows in
    the first frames, flickers, then shrinks while its tip breaks off. Colours are baked in (white tint keeps them)."""
    import numpy as np
    from scipy import ndimage
    frame, grid, ss = 256, 4, 4
    F = frame * ss
    for name, pal in TONGUE_PALETTES.items():
        sheet = Image.new("RGBA", (frame * grid, frame * grid), (0, 0, 0, 0))
        for index in range(grid * grid):
            t = index / (grid * grid - 1)
            grow = 0.6 + 0.4 * min(1.0, t / 0.15)
            if t > 0.6:
                grow *= 1 - 0.5 * (t - 0.6) / 0.4
            lick = grow * (1.0 if t < 0.7 else max(0.0, 1 - (t - 0.7) / 0.3))
            flicker = math.sin(2.3 * index + 0.4)
            cx, cy, r = 0.5 * F, (0.64 + 0.06 * (1 - grow)) * F, 0.22 * F * grow
            tip_h = (0.56 + 0.06 * math.sin(1.7 * index + 1.1)) * F * grow
            shapes = [_teardrop(cx, cy, r, cx + 0.07 * F * flicker * grow, cy - tip_h, 0.06 * F * math.sin(1.1 * index + 2.0) * grow)]
            if lick > 0.05:
                for side, phase, hx, hy, rr in ((-1, 0.0, 0.11, 0.08, 0.085), (1, 2.0, 0.10, 0.15, 0.075)):
                    lx, ly, lr = cx + side * hx * F * grow, cy - hy * F * grow, rr * F * lick
                    height = (0.26 + 0.08 * math.sin(1.3 * index + phase)) * F * lick
                    shapes.append(_teardrop(lx, ly, lr, lx + side * 0.09 * F * lick, ly - height, -side * 0.03 * F * lick))
            if t > 0.5:
                # the tip breaking off: a small flame above, rising
                k = (t - 0.5) / 0.5
                bx, by, br = cx + 0.07 * F * flicker * grow, cy - tip_h - (0.02 + 0.1 * k) * F, 0.045 * F * (1 - 0.6 * k)
                shapes.append(_teardrop(bx, by, br, bx, by - 0.11 * F * (1 - 0.5 * k), 0.0))
            big = Image.new("L", (F, F), 0)
            draw = ImageDraw.Draw(big)
            for shape in shapes:
                draw.polygon(shape, fill=255)
            alpha = np.asarray(big.resize((frame, frame), Image.LANCZOS)).astype(np.float32) / 255
            inside = alpha > 0.5
            # bands by depth from the edge (px), against the deepest point
            depth = ndimage.distance_transform_edt(inside)
            deep = max(depth.max(), 1.0)
            rim = 0.055 * frame
            def step(edge, value, soft=1.2):
                return np.clip((value - edge) / soft + 0.5, 0, 1)
            d = depth
            ys = np.arange(frame)[:, None].repeat(frame, 1).astype(np.float32)
            rows = np.where(inside.any(axis=1))[0]
            top, bottom = (rows.min(), rows.max()) if len(rows) else (0, frame)
            up = np.clip((bottom - ys) / max(bottom - top, 1), 0, 1)  # 0 at the flame's bottom, 1 at its top
            colour = np.zeros((frame, frame, 3), np.float32)
            body = np.array(pal["body"], np.float32)
            tipc = np.array(pal["tip"], np.float32)
            redden = np.clip((up - 0.55) / 0.3, 0, 1)[..., None]
            colour[:] = body * (1 - redden) + tipc * redden
            for key, edge in (("inner", 0.5 * deep), ("core", 0.78 * deep)):
                share = step(edge, d)[..., None]
                colour = colour * (1 - share) + np.array(pal[key], np.float32) * share
            share = (1 - step(rim, d))[..., None]  # the rim: the outermost band
            colour = colour * (1 - share) + np.array(pal["rim"], np.float32) * share
            rgba = np.dstack([colour, alpha * 255]).clip(0, 255).astype("uint8")
            tile = Image.fromarray(rgba, "RGBA")
            sheet.paste(tile, ((index % grid) * frame, (index // grid) * frame))
        sheet.save(os.path.join(OUT, "flame_tongue_%s.png" % name))
        print("wrote flame_tongue_%s" % name)


MAKERS = {"soft_glow": soft_glow, "sparkle": sparkle, "snowflake": snowflake, "ember": ember, "smoke_puff": smoke_puff,
          "star": star, "water_droplet": water_droplet, "runes": runes, "corona": corona, "ice_chip": ice_chip, "flame": flame,
          "beam_glow": beam_glow, "flame_band": flame_band, "flame_tongues": flame_tongues}

if __name__ == "__main__":
    import sys
    os.makedirs(OUT, exist_ok=True)
    # (names to make only those: python tools/make_particle_textures.py ice_chip flame)
    for name in sys.argv[1:] or list(MAKERS):
        MAKERS[name]()
