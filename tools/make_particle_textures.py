"""The shared particle textures (docs/GAME_DESIGN.md, "Effects and auras"): white on transparent, so the
emitters give them their colour (ParticleEmitter.Color). 256 x 256 PNGs in assets/textures/particles/.

    python tools/make_particle_textures.py

soft_glow, sparkle, snowflake, ember, smoke_puff, star, water_droplet, rune_1..rune_4 (rune glyphs), corona, and the
building attacks' ice_chip, flame and beam_glow (AttackConfig). Names on the command line make only those.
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


MAKERS = {"soft_glow": soft_glow, "sparkle": sparkle, "snowflake": snowflake, "ember": ember, "smoke_puff": smoke_puff,
          "star": star, "water_droplet": water_droplet, "runes": runes, "corona": corona, "ice_chip": ice_chip, "flame": flame,
          "beam_glow": beam_glow}

if __name__ == "__main__":
    import sys
    os.makedirs(OUT, exist_ok=True)
    # (names to make only those: python tools/make_particle_textures.py ice_chip flame)
    for name in sys.argv[1:] or list(MAKERS):
        MAKERS[name]()
