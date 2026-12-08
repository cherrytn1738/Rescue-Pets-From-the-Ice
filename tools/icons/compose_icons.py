"""compose_icons.py - the 2D half of the store and game icons (Python 3, Pillow, numpy).

Takes the transparent 3D layers rendered by tools/icons/render_icons.py (headless Blender) and makes the
finished 512x512 PNGs: a saturated radial background themed per item, a soft glow, a thick dark outline
round the subject (from its alpha), a drop shadow, sparkles, small 2D extras (crown, motion arcs, swirl,
snowflakes) and a chunky outlined text badge. Composited at 1024 and downscaled to 512.

    python tools/icons/compose_icons.py --render              # render every icon in Blender, then compose
    python tools/icons/compose_icons.py --render VIP AutoPick # just these
    python tools/icons/compose_icons.py                       # compose again from the last renders
    options: --work <dir> (render layers; default: <system temp>/rpfi_icons_work), --jobs N (Blender
             processes at once, default 3), --sheet-only (just rebuild the contact sheet)

    python tools/icons/compose_icons.py --ui --render         # the UI icons instead (store-assets/ui-icons/)
    python tools/icons/compose_icons.py --ui --render Pets Home
    python tools/icons/compose_icons.py --ui Sunburst Tick ArrowRight   # the 2D-only ones (UI_FLAT: drawn here, no Blender)

Writes store-assets/icons/<Name>.png (the 14 Robux items), store-assets/launch/icon_concept_<n>.png (the
three game icon concepts, no text) and store-assets/icons/contact_sheet.png; with --ui, the in-game button and
window icons (256x256, transparent, no text but the pick tiers' numeral badge) to store-assets/ui-icons/<Key>.png and their contact_sheet.png
(each icon on its card colour at 96 and 48 px). Nothing is uploaded.
Blender: the newest C:\\Program Files\\Blender Foundation\\*\\blender.exe, or set BLENDER_EXE.
Fonts: Arial Black (C:\\Windows\\Fonts\\ariblk.ttf) for badges, Segoe UI Bold for the sheet labels.
Game pass icons show as circles on the Roblox site: keep badges inside the circle (they are).
"""
import os, sys, json, math, random, glob, subprocess, tempfile
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
OUT_ICONS = os.path.join(REPO, 'store-assets', 'icons')
OUT_LAUNCH = os.path.join(REPO, 'store-assets', 'launch')
FONT = r'C:\Windows\Fonts\ariblk.ttf'
LABEL_FONT = r'C:\Windows\Fonts\segoeuib.ttf'
S = 1024                    # compose size (the output is S / 2)
INK = (22, 24, 52)          # outline colour: a very dark navy

# ------------------------------------------------------------------ the icons
# bg: (inner, outer) colours; box: where the subject goes (x0, y0, x1, y1 on the 1024 canvas);
# glow: halo colour behind the subject ('rainbow' = hue round the subject), or None;
# badges: (text, centre x, centre y, cap height, top colour, bottom colour, angle);
# extras: 2D extras by name (drawn in compose()).
CYAN_TXT = ((255, 255, 255), (130, 235, 255))
GOLD_TXT = ((255, 250, 190), (255, 190, 40))
WHITE_TXT = ((255, 255, 255), (215, 235, 255))
SPECS = {
    'DoubleCrystals': dict(title='2x Crystals', kind='pass', bg=((70, 170, 255), (25, 30, 150)), rays=(200, 250, 255),
                           box=(150, 90, 880, 800), glow=(140, 245, 255),
                           badges=[('2X', 700, 790, 190, CYAN_TXT, -8)], sparkles=7, glints=3),
    'AutoPick': dict(title='Auto Pick', kind='pass', bg=((110, 245, 190), (8, 120, 120)), rays=(220, 255, 240),
                     box=(110, 80, 920, 790), glow=(200, 255, 245), extras=['arcs'],
                     badges=[('AUTO', 512, 830, 150, WHITE_TXT, -5)], sparkles=5),
    'VIP': dict(title='VIP', kind='pass', bg=((200, 110, 255), (60, 14, 120)), rays=(255, 215, 110),
                box=(210, 230, 810, 860), glow=(255, 205, 70), extras=['crown'],
                badges=[('VIP', 512, 815, 170, GOLD_TXT, 0)], sparkles=7, sparkle_colour=(255, 236, 150)),
    'ExtraPetSlot': dict(title='Extra Pet Slot', kind='pass', bg=((140, 220, 255), (30, 110, 220)), rays=(235, 250, 255),
                         box=(170, 110, 790, 860), glow=(230, 248, 255), extras=['platform'],
                         badges=[('+1', 760, 700, 220, ((255, 255, 255), (170, 255, 170)), -8)], sparkles=5),
    'PetSquad': dict(title='Pet Squad', kind='pass', bg=((255, 190, 120), (230, 60, 130)), rays=(255, 240, 200),
                     box=(80, 120, 944, 800), glow=(255, 240, 220),
                     badges=[('+2', 512, 835, 190, ((255, 255, 255), (255, 230, 120)), -6)], sparkles=5),
    'LuckyIce': dict(title='Lucky Ice', kind='pass', bg=((180, 245, 110), (20, 120, 50)), rays=(255, 240, 150),
                     box=(200, 80, 830, 760), glow=(255, 214, 60), glow_radius=70,
                     badges=[('LUCK', 512, 790, 120, GOLD_TXT, -6), ('x2', 790, 640, 150, GOLD_TXT, -10)],
                     sparkles=9, sparkle_colour=(255, 240, 160)),
    'CrystalPouch': dict(title='Crystal Pouch', kind='product', bg=((120, 240, 220), (10, 120, 140)), rays=(220, 255, 250),
                         box=(140, 70, 884, 760), fixed=(1.3, 0, -90), glints=2, glow=(140, 245, 255),
                         badges=[('10 MIN', 512, 830, 125, WHITE_TXT, -4)], sparkles=3),
    'CrystalSack': dict(title='Crystal Sack', kind='product', bg=((110, 200, 255), (20, 60, 190)), rays=(220, 240, 255),
                        box=(140, 70, 884, 760), fixed=(1.15, 0, -70), glints=3, glow=(140, 245, 255),
                        badges=[('1 HOUR', 512, 830, 125, WHITE_TXT, -4)], sparkles=5),
    'CrystalChest': dict(title='Crystal Chest', kind='product', bg=((255, 215, 110), (215, 90, 20)), rays=(255, 245, 200),
                         box=(140, 70, 884, 760), fixed=(1.0, 0, -40), glints=4, glow=(160, 250, 255),
                         badges=[('6 HOURS', 512, 830, 125, WHITE_TXT, -4)], sparkles=8),
    'GiantCrystalChest': dict(title='Giant Crystal Chest', kind='product', bg=((255, 120, 150), (150, 20, 90)), rays=(255, 230, 240),
                              box=(120, 60, 904, 760), fixed=(0.95, 0, -30), glints=5, glow=(160, 250, 255),
                              badges=[('24 HOURS', 512, 830, 120, GOLD_TXT, -4)], sparkles=10, sparkle_colour=(255, 240, 160)),
    'ShatterNow': dict(title='Shatter Now', kind='product', bg=((255, 180, 70), (205, 30, 30)), rays=(255, 240, 160),
                       box=(70, 60, 954, 780), glow=(255, 250, 210),
                       badges=[('SHATTER!', 512, 845, 125, ((255, 255, 255), (255, 225, 90)), -5)], sparkles=4),
    'ServerFrostRush': dict(title='Server Frost Rush', kind='product', bg=((80, 220, 255), (10, 40, 200)), rays=(200, 240, 255),
                            box=(90, 260, 934, 770), glow=(200, 245, 255), extras=['swirl', 'snowflakes'],
                            badges=[('x2', 512, 170, 170, CYAN_TXT, -6), ('SERVER', 512, 860, 105, WHITE_TXT, -4)],
                            sparkles=4),
    'LuckPotion': dict(title='Luck Potion', kind='product', bg=((150, 255, 130), (15, 110, 55)), rays=(230, 255, 200),
                       box=(170, 60, 854, 800), glow=(140, 255, 150), glow_radius=70,
                       badges=[('x2', 780, 700, 190, GOLD_TXT, -10), ('15 MIN', 512, 850, 115, WHITE_TXT, -4)],
                       sparkles=8, sparkle_colour=(220, 255, 200)),
    'ServerLuck': dict(title='Server Luck', kind='product', bg=((150, 255, 130), (10, 90, 120)), rays=(230, 255, 210),
                       box=(90, 60, 934, 780), glow=(150, 255, 150), glow_radius=60,
                       badges=[('x2', 820, 240, 160, GOLD_TXT, -8), ('SERVER', 512, 860, 105, WHITE_TXT, -4)],
                       sparkles=9, sparkle_colour=(230, 255, 190)),
    'MythicBlock': dict(title='Mythic Block', kind='product', bg=((150, 70, 230), (35, 8, 80)), rays=(255, 200, 255),
                        box=(200, 70, 830, 780), glow='rainbow', glow_radius=80,
                        badges=[('?', 790, 690, 230, ((255, 255, 255), (255, 170, 255)), 10)], sparkles=8),
    'MythicBlock3': dict(title='Mythic Block x3', kind='product', bg=((150, 70, 230), (35, 8, 80)), rays=(255, 200, 255),
                         box=(90, 90, 934, 760), glow='rainbow', glow_radius=70,
                         badges=[('x3', 512, 835, 200, ((255, 255, 255), (255, 170, 255)), -6)], sparkles=9),
    'DoubleWelcomeBack': dict(title='Double Welcome Back', kind='product', bg=((255, 220, 110), (150, 60, 215)), rays=(255, 245, 200),
                              box=(80, 60, 930, 810), glow=(255, 240, 190), glow_radius=56, glints=0,
                              badges=[('x2', 765, 790, 230, GOLD_TXT, -8)], sparkles=6, sparkle_colour=(255, 245, 190)),
    'icon_concept_1': dict(title='Game icon concept 1', kind='launch', bg=((255, 225, 110), (240, 90, 60)), rays=(255, 250, 210),
                           box=(40, 40, 984, 1024), anchor='bottom', glow=(255, 255, 230), sparkles=7),
    # the Christmas event's game icon: concept 1 in a Santa hat, fairy lights and falling snow, on a festive red
    'icon_concept_1_christmas': dict(title='Christmas game icon', kind='launch', bg=((255, 120, 110), (150, 14, 44)), rays=(255, 235, 215),
                                     box=(40, 40, 984, 1024), anchor='bottom', glow=(255, 250, 235), sparkles=6, extras=['snowflakes', 'snowfall']),
    # a Christmas icon option: the same, with the Eclipse Tower glowing gold behind the bunny
    'icon_concept_1_christmas_tower': dict(title='Christmas game icon, dark tower', kind='launch', bg=((255, 120, 110), (150, 14, 44)),
                                           rays=(255, 235, 215), box=(40, 40, 984, 1024), anchor='bottom', glow=(255, 214, 90),
                                           glow_layer='tower', glow_radius=90, sparkles=6, extras=['snowflakes', 'snowfall']),
    'icon_concept_2': dict(title='Game icon concept 2', kind='launch', bg=((255, 150, 230), (70, 30, 170)), rays=(255, 230, 255),
                           box=(30, 60, 994, 1024), anchor='bottom', glow='rainbow', glow_radius=70, sparkles=8,
                           no_outline=['back']),
    'icon_concept_3': dict(title='Game icon concept 3', kind='launch', bg=((120, 225, 255), (15, 80, 200)), rays=(255, 245, 200),
                           box=(50, 50, 974, 974), glow=(255, 225, 120), glow_layer='block', sparkles=7),
}
ORDER = list(SPECS)


# ------------------------------------------------------------------ helpers

def radial_bg(inner, outer, rays=None, centre=(0.5, 0.42)):
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / S
    d = np.sqrt((xx - centre[0]) ** 2 + (yy - centre[1]) ** 2) / 0.78
    t = np.clip(d, 0, 1) ** 1.15
    a, b = np.array(inner, np.float32), np.array(outer, np.float32)
    img = a[None, None, :] * (1 - t[..., None]) + b[None, None, :] * t[..., None]
    if rays:     # a soft sunburst
        ang = np.arctan2(yy - centre[1], xx - centre[0])
        wedge = (np.sin(ang * 9) > 0.15).astype(np.float32)
        wedge = np.array(Image.fromarray((wedge * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)), np.float32) / 255
        fade = np.clip(1 - d * 1.05, 0, 1) ** 0.8 * 0.22
        k = (wedge * fade)[..., None]
        img = img * (1 - k) + np.array(rays, np.float32)[None, None, :] * k
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), 'RGB').convert('RGBA')


def alpha_of(img):
    return img.getchannel('A')


def solid(mask, thr=24):
    return mask.point(lambda v: 255 if v > thr else 0)


def dilate(mask, r):
    """round dilation by about r px (a blur, then a steep threshold, keeps it anti-aliased)"""
    sigma = max(r / 1.15, 0.5)
    b = mask.filter(ImageFilter.GaussianBlur(sigma))
    return b.point(lambda v: min(255, v * 8))


def crisp_dilate(mask, r):
    """dilate() with a sharp (about 2 px at 1024) outer edge instead of a soft one"""
    b = mask.filter(ImageFilter.GaussianBlur(max(r / 1.15, 0.5)))
    return b.point(lambda v: max(0, min(255, (v - 26) * 40)))


def outline_ring(mask, r, crisp=False):
    """the outline only (not under the subject, so see-through ice shows the background, not ink)"""
    inner = solid(mask).filter(ImageFilter.MinFilter(3))
    return ImageChops.subtract((crisp_dilate if crisp else dilate)(solid(mask), r), inner)


def colour_layer(mask, colour, opacity=1.0):
    layer = Image.new('RGBA', mask.size, tuple(colour) + (255,))
    layer.putalpha(mask.point(lambda v: int(v * opacity)))
    return layer


def rainbow_layer(mask, centre):
    w, h = mask.size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    hue = (np.arctan2(yy - centre[1], xx - centre[0]) / (2 * np.pi) + 0.5) * 6
    k = lambda n: np.clip(np.abs(((hue + n) % 6) - 3) - 1, 0, 1)
    rgb = np.stack([k(0), k(4), k(2)], -1)          # hue -> rgb
    rgb = 0.25 + 0.75 * rgb
    layer = Image.fromarray((rgb * 255).astype(np.uint8), 'RGB').convert('RGBA')
    layer.putalpha(mask)
    return layer


def star_points(cx, cy, r, w=0.2, rot=0.0):
    pts = []
    for i in range(8):
        a = rot + i * math.pi / 4
        rr = r if i % 2 == 0 else r * w * 1.4
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    return pts


def sparkle(canvas, cx, cy, r, colour=(255, 255, 255)):
    layer = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.polygon(star_points(cx, cy, r, 0.18), fill=colour + (255,))
    glow = layer.filter(ImageFilter.GaussianBlur(r * 0.25))
    canvas.alpha_composite(glow)
    canvas.alpha_composite(layer)
    d2 = ImageDraw.Draw(canvas)
    d2.ellipse((cx - r * 0.16, cy - r * 0.16, cx + r * 0.16, cy + r * 0.16), fill=(255, 255, 255, 255))


def gradient(size, top, bottom, y0=0, y1=None):
    w, h = size
    y1 = h if y1 is None else y1
    t = np.clip((np.arange(h, dtype=np.float32) - y0) / max(1, y1 - y0), 0, 1)[:, None, None]
    a, b = np.array(top, np.float32), np.array(bottom, np.float32)
    g = a * (1 - t) + b * t
    g = np.repeat(g, w, axis=1)
    return Image.fromarray(g.astype(np.uint8), 'RGB').convert('RGBA')


def text_badge(canvas, text, cx, cy, cap, colours, angle=0, stroke=None, ink=INK):
    """chunky text: vertical gradient fill, a heavy dark outline and a dark extrusion under it"""
    size = int(cap * 1.38)
    font = ImageFont.truetype(FONT, size)
    l, t, r, b = font.getbbox(text)
    stroke = stroke or max(8, int(cap * 0.13))
    ext = max(5, int(cap * 0.09))
    pad = stroke + ext + 10
    W, H = r - l + pad * 2, b - t + pad * 2
    layer = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    x, y = pad - l, pad - t
    for k in range(ext, 0, -1):
        d.text((x, y + k), text, font=font, fill=ink, stroke_width=stroke, stroke_fill=ink)
    d.text((x, y), text, font=font, fill=ink, stroke_width=stroke, stroke_fill=ink)
    m = Image.new('L', (W, H), 0)
    ImageDraw.Draw(m).text((x, y), text, font=font, fill=255)
    g = gradient((W, H), colours[0], colours[1], pad, H - pad)
    layer.paste(g, (0, 0), m)
    # a glossy band on the upper half of the letters
    gloss = Image.new('L', (W, H), 0)
    ImageDraw.Draw(gloss).rectangle((0, 0, W, pad + (b - t) * 0.42), fill=70)
    gl = Image.new('RGBA', (W, H), (255, 255, 255, 0))
    gl.putalpha(ImageChops.multiply(gloss, m))
    layer.alpha_composite(gl)
    if angle:
        layer = layer.rotate(angle, resample=Image.BICUBIC, expand=True)
    canvas.alpha_composite(layer, (int(cx - layer.width / 2), int(cy - layer.height / 2)))
    return layer


def ink_shape(canvas, mask, fill_img, ring=12, ink=INK):
    """paste a 2D shape (mask) filled with fill_img, with a dark outline ring"""
    canvas.alpha_composite(colour_layer(dilate(mask, ring), ink))
    f = fill_img.copy()
    f.putalpha(ImageChops.multiply(mask, alpha_of(fill_img)))
    canvas.alpha_composite(f)


# ------------------------------------------------------------------ 2D extras

def draw_crown(canvas, cx, base_y, width, angle=-8):
    w, h = int(width), int(width * 0.78)
    pad = 30
    m = Image.new('L', (w + pad * 2, h + pad * 2), 0)
    d = ImageDraw.Draw(m)
    x0, x1 = pad, pad + w
    yb, yt = pad + h, pad + h * 0.25
    band = h * 0.3
    pts = [(x0, yb), (x0 - w * 0.02, yt + h * 0.12), (x0 + w * 0.27, yt + h * 0.4), (x0 + w * 0.5, yt),
           (x0 + w * 0.73, yt + h * 0.4), (x1 + w * 0.02, yt + h * 0.12), (x1, yb)]
    d.polygon(pts, fill=255)
    for (px, py) in (pts[1], pts[3], pts[5]):
        rr = w * 0.085
        d.ellipse((px - rr, py - rr, px + rr, py + rr), fill=255)
    fill = gradient(m.size, (255, 246, 170), (235, 145, 10), int(yt - w * 0.1), int(yb))
    fd = ImageDraw.Draw(fill)
    fd.rectangle((x0, yb - band, x1, yb), fill=(245, 175, 30, 255))
    fd.line((x0, yb - band, x1, yb - band), fill=(170, 90, 10, 255), width=6)
    for gx, col in ((0.5, (230, 40, 80)), (0.2, (60, 160, 255)), (0.8, (60, 160, 255))):
        rr = w * (0.075 if gx == 0.5 else 0.055)
        px, py = x0 + w * gx, yb - band / 2
        fd.ellipse((px - rr, py - rr, px + rr, py + rr), fill=col + (255,))
        fd.ellipse((px - rr * 0.45, py - rr * 0.6, px, py - rr * 0.15), fill=(255, 255, 255, 200))
    layer = Image.new('RGBA', m.size, (0, 0, 0, 0))
    ink_shape(layer, m, fill, ring=11)
    layer = layer.rotate(angle, resample=Image.BICUBIC, expand=True)
    canvas.alpha_composite(layer, (int(cx - layer.width / 2), int(base_y - layer.height * 0.78)))


def draw_arcs(canvas, pivot, head, colour=(255, 255, 255)):
    """swing trails behind the pick head, centred on the hand"""
    px, py = pivot
    hx, hy = head
    r = math.hypot(hx - px, hy - py)
    a0 = math.atan2(hy - py, hx - px)
    side = 1 if (py + math.sin(a0 + 0.5) * r) < (py + math.sin(a0 - 0.5) * r) else -1   # trail on the upper side
    layer = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for rf, wmax, amax, sweep in ((1.0, 54, 255, 0.8), (0.8, 40, 240, 0.7), (1.17, 30, 215, 0.6)):
        steps = 40
        prev = None
        for i in range(steps + 1):
            t = i / steps
            a = a0 + side * (0.22 + sweep * t)
            p = (px + math.cos(a) * r * rf, py + math.sin(a) * r * rf)
            if prev:
                w = max(2, int(wmax * (1 - t) ** 0.45))
                d.line((prev, p), fill=colour + (int(amax * (1 - t)),), width=w)
                d.ellipse((p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2), fill=colour + (int(amax * (1 - t)),))
            prev = p
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(1.0)))


def draw_swirl(canvas, centre, colour=(255, 255, 255)):
    cx, cy = centre
    layer = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for k, (r0, r1, a_start, wmax, amax) in enumerate(((120, 480, 0.4, 54, 230), (90, 430, 0.4 + math.pi, 46, 210),
                                                      (60, 340, 1.9, 30, 170))):
        prev = None
        steps = 90
        for i in range(steps + 1):
            t = i / steps
            a = a_start + t * 4.2
            r = r0 + (r1 - r0) * t
            p = (cx + math.cos(a) * r, cy + math.sin(a) * r * 0.62)
            if prev:
                w = max(3, int(wmax * math.sin(math.pi * t) ** 0.7))
                al = int(amax * math.sin(math.pi * t) ** 0.6)
                d.line((prev, p), fill=colour + (al,), width=w)
                d.ellipse((p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2), fill=colour + (al,))
            prev = p
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(2.5)))


def draw_snowflake(canvas, cx, cy, r, rot=0.0, colour=(255, 255, 255)):
    pad = 20
    size = int(r * 2 + pad * 2)
    m = Image.new('L', (size, size), 0)
    d = ImageDraw.Draw(m)
    c = size / 2
    w = max(4, int(r * 0.16))
    for i in range(6):
        a = rot + i * math.pi / 3
        ex, ey = c + math.cos(a) * r, c + math.sin(a) * r
        d.line((c, c, ex, ey), fill=255, width=w)
        d.ellipse((ex - w / 2, ey - w / 2, ex + w / 2, ey + w / 2), fill=255)
        for f in (0.55,):
            bx, by = c + math.cos(a) * r * f, c + math.sin(a) * r * f
            for s in (-1, 1):
                b = a + s * 0.8
                d.line((bx, by, bx + math.cos(b) * r * 0.32, by + math.sin(b) * r * 0.32), fill=255, width=int(w * 0.85))
    d.ellipse((c - w, c - w, c + w, c + w), fill=255)
    layer = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    ink_shape(layer, m, Image.new('RGBA', (size, size), colour + (255,)), ring=max(5, int(r * 0.09)))
    canvas.alpha_composite(layer, (int(cx - c), int(cy - c)))


def draw_platform(canvas, cx, cy, w):
    """a glowing slot ring on the ground under the pet"""
    layer = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    h = w * 0.28
    d.ellipse((cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2), fill=(255, 255, 255, 110))
    d.ellipse((cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2), outline=(255, 255, 255, 235), width=14)
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(2)))


# ------------------------------------------------------------------ compose one icon

def load(work, name):
    meta = json.load(open(os.path.join(work, name, 'meta.json')))
    layers = [(n, Image.open(os.path.join(work, name, n + '.png')).convert('RGBA')) for n in meta['layers']]
    return meta, layers


def place(layers, box, anchor='centre', fixed=None):
    """scale + move every layer the same way so the subject fills `box`; fixed = (scale, dx, dy) keeps the
    render's own framing instead (the crystal piles share one camera, so their sizes compare)"""
    union = Image.new('L', (S, S), 0)
    for _, im in layers:
        union = ImageChops.lighter(union, solid(alpha_of(im), 10))
    l, t, r, b = union.getbbox()
    bw, bh = r - l, b - t
    x0, y0, x1, y1 = box
    if fixed:
        k, dx, dy = fixed
        ox, oy = S / 2 + (l - S / 2) * k + dx, S / 2 + (t - S / 2) * k + dy
    else:
        k = min((x1 - x0) / bw, (y1 - y0) / bh)
        nw, nh = bw * k, bh * k
        ox = x0 + ((x1 - x0) - nw) / 2
        oy = y1 - nh if anchor == 'bottom' else y0 + ((y1 - y0) - nh) / 2
    out = []
    for n, im in layers:
        big = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.LANCZOS)
        c = Image.new('RGBA', (S, S), (0, 0, 0, 0))
        c.paste(big, (int(round(ox - l * k)), int(round(oy - t * k))))     # onto an empty canvas: a plain copy keeps the alpha
        out.append((n, c))
    xf = lambda p: (ox + (p[0] - l) * k, oy + (p[1] - t) * k)
    return out, xf, k


def free_spots(mask, count, seed, avoid=(), radius=0.46):
    """sparkle positions inside the central circle, away from the subject and the badges"""
    rng = random.Random(seed)
    big = dilate(solid(mask), 40)
    px = big.load()
    spots = []
    tries = 0
    while len(spots) < count and tries < 4000:
        tries += 1
        x, y = rng.uniform(60, S - 60), rng.uniform(60, S - 60)
        if math.hypot(x - S / 2, y - S / 2) > S * radius:
            continue
        if px[int(x), int(y)] > 0:
            continue
        if any(abs(x - ax) < aw and abs(y - ay) < ah for ax, ay, aw, ah in avoid):
            continue
        if any(math.hypot(x - sx, y - sy) < 120 for sx, sy, _ in spots):
            continue
        spots.append((x, y, rng.uniform(22, 46)))
    return spots


def glint_spots(mask, count, seed):
    """sparkles on the subject itself (crystals catching the light)"""
    rng = random.Random(seed)
    inside = solid(mask).filter(ImageFilter.MinFilter(31)).load()
    box = solid(mask).getbbox()
    spots, tries = [], 0
    while len(spots) < count and tries < 4000:
        tries += 1
        x, y = rng.uniform(box[0], box[2]), rng.uniform(box[1], box[1] + (box[3] - box[1]) * 0.75)
        if inside[int(x), int(y)] and all(math.hypot(x - sx, y - sy) > 110 for sx, sy, _ in spots):
            spots.append((x, y, rng.uniform(20, 32)))
    return spots


def compose(work, name):
    spec = SPECS[name]
    meta, layers = load(work, name)
    layers, xf, k = place(layers, spec['box'], spec.get('anchor', 'centre'), spec.get('fixed'))
    pts = {n: xf(p) for n, p in meta.get('points', {}).items()}
    canvas = radial_bg(*spec['bg'], rays=spec.get('rays'))
    union = Image.new('L', (S, S), 0)
    for _, im in layers:
        union = ImageChops.lighter(union, alpha_of(im))
    l, t, r, b = solid(union).getbbox()
    centre = ((l + r) / 2, (t + b) / 2)
    extras = spec.get('extras', [])

    # behind the subject: swirl, glow, shadow
    if 'swirl' in extras:
        draw_swirl(canvas, (centre[0], centre[1] + 20))
    glow_src = dict(layers)[spec['glow_layer']] if spec.get('glow_layer') else None
    gmask = alpha_of(glow_src) if glow_src else union
    if spec.get('glow'):
        gr = spec.get('glow_radius', 46)
        halo = dilate(solid(gmask), gr).filter(ImageFilter.GaussianBlur(gr * 0.9))
        if spec['glow'] == 'rainbow':
            canvas.alpha_composite(rainbow_layer(halo.point(lambda v: int(v * 0.95)), centre))
            canvas.alpha_composite(rainbow_layer(halo.point(lambda v: int(v * 0.6)), centre))
        else:
            canvas.alpha_composite(colour_layer(halo, spec['glow'], 0.85))
    if 'platform' in extras:
        draw_platform(canvas, centre[0], b - 18, (r - l) * 1.0)
    if 'arcs' in extras and 'pivot' in pts:
        draw_arcs(canvas, pts['pivot'], pts['head'])
    shadow = dilate(solid(union), 12).filter(ImageFilter.GaussianBlur(16))
    moved = Image.new('L', (S, S), 0)
    moved.paste(shadow, (10, 22))          # (ImageChops.offset would wrap the bottom edge round to the top)
    shadow = moved
    shadow = ImageChops.subtract(shadow, solid(union))
    canvas.alpha_composite(colour_layer(shadow, (10, 10, 40), 0.45))

    # the layers, back to front, each with its own outline
    ring = spec.get('ring', 15)
    for i, (n, im) in enumerate(layers):
        if n not in spec.get('no_outline', ()):
            canvas.alpha_composite(colour_layer(outline_ring(alpha_of(im), ring if i == 0 else ring - 3), INK))
        canvas.alpha_composite(im)

    for x, y, rr in glint_spots(union, spec.get('glints', 0), sum(map(ord, name)) + 7):
        sparkle(canvas, x, y, rr)

    # in front: crown, snowflakes, sparkles, badges
    if 'crown' in extras and 'head_top' in pts:
        hx, hy = pts['head_top']
        draw_crown(canvas, hx + 10, hy + 40, 250, -10)
    if 'snowflakes' in extras:
        for (x, y, rr, rot) in ((150, 300, 62, 0.2), (880, 330, 52, 0.5), (845, 640, 40, 0.1), (190, 650, 44, 0.4)):
            draw_snowflake(canvas, x, y, rr, rot)
    if 'snowfall' in extras:
        # falling snow: soft white flakes of a few sizes, a dark rim so they read on the light parts too
        rng = random.Random(1225)
        flakes = Image.new('RGBA', canvas.size, (0, 0, 0, 0))
        fd = ImageDraw.Draw(flakes)
        for _ in range(70):
            x, y, rr = rng.uniform(20, S - 20), rng.uniform(20, S - 20), rng.choice((5, 6, 8, 9, 11, 14))
            if union.getpixel((int(x), int(y))) > 0:
                continue  # (not over the subject: its face stays clean)
            fd.ellipse((x - rr - 2, y - rr - 2, x + rr + 2, y + rr + 2), fill=INK + (70,))
            fd.ellipse((x - rr, y - rr, x + rr, y + rr), fill=(255, 255, 255, 235))
        canvas.alpha_composite(flakes.filter(ImageFilter.GaussianBlur(0.8)))
    avoid = [(bx, by, cap * len(txt) * 0.55 + 60, cap * 0.8 + 40) for txt, bx, by, cap, _, _ in spec.get('badges', [])]
    for x, y, rr in free_spots(union, spec.get('sparkles', 5), sum(map(ord, name)), avoid):
        sparkle(canvas, x, y, rr, spec.get('sparkle_colour', (255, 255, 255)))
    for txt, bx, by, cap, cols, ang in spec.get('badges', []):
        text_badge(canvas, txt, bx, by, cap, cols, ang)

    out_dir = OUT_LAUNCH if spec['kind'] == 'launch' else OUT_ICONS
    os.makedirs(out_dir, exist_ok=True)
    final = canvas.convert('RGB').resize((S // 2, S // 2), Image.LANCZOS)
    path = os.path.join(out_dir, name + '.png')
    final.save(path, optimize=True)
    return path


# ------------------------------------------------------------------ contact sheet

def contact_sheet():
    cols, tile, lab, gap = 5, 300, 78, 18
    rows = math.ceil(len(ORDER) / cols)
    W = cols * tile + (cols + 1) * gap
    H = 90 + rows * (tile + lab + gap) + gap
    sheet = Image.new('RGB', (W, H), (26, 30, 48))
    d = ImageDraw.Draw(sheet)
    f_title = ImageFont.truetype(LABEL_FONT, 34)
    f_lab = ImageFont.truetype(LABEL_FONT, 22)
    f_small = ImageFont.truetype(LABEL_FONT, 16)
    d.text((gap, 24), 'Rescue Pets From the Ice - icon drafts (passes, products, game icon concepts)', font=f_title, fill=(235, 242, 255))
    for i, name in enumerate(ORDER):
        spec = SPECS[name]
        folder = OUT_LAUNCH if spec['kind'] == 'launch' else OUT_ICONS
        path = os.path.join(folder, name + '.png')
        if not os.path.exists(path):
            continue
        c, rr = i % cols, i // cols
        x = gap + c * (tile + gap)
        y = 90 + rr * (tile + lab + gap)
        im = Image.open(path).convert('RGB').resize((tile, tile), Image.LANCZOS)
        sheet.paste(im, (x, y))
        small = Image.open(path).convert('RGB').resize((64, 64), Image.LANCZOS)   # how it reads small
        sheet.paste(small, (x + tile - 64, y + tile + 6))
        d.text((x, y + tile + 6), spec['title'], font=f_lab, fill=(235, 242, 255))
        d.text((x, y + tile + 36), '%s  -  %s.png' % (spec['kind'], name), font=f_small, fill=(150, 165, 200))
    path = os.path.join(OUT_ICONS, 'contact_sheet.png')
    sheet.save(path, optimize=True)
    return path


# ------------------------------------------------------------------ UI icons (--ui)
# The in-game button and window icons: 256x256, transparent, no text. Composed at 1024 like the store icons,
# with a much thicker outline (UI_RING px at 1024 = about 7 px at 256) so they read at 48 px on a coloured button.
OUT_UI = os.path.join(REPO, 'store-assets', 'ui-icons')
UI_SIZE = 256
UI_RING = 28
UI_BOX = (80, 80, 944, 944)         # the subject fills about 85% of the frame
CARDS = {'Build': (255, 150, 50), 'Upgrades': (80, 200, 100), 'Pets': (255, 120, 180), 'Book': (40, 190, 190),
         'Rebirth': (150, 90, 230), 'Home': (120, 200, 255), 'Shop': (120, 200, 255), 'Codes': (90, 110, 140),
         'Window': (40, 70, 130), 'Advent': (215, 45, 70), 'Settings': (30, 42, 66)}
UI_BUILDINGS = ['IcePickPost', 'ChiselMill', 'IceDrill', 'HeatLamp', 'WreckingCrane', 'FlamethrowerTurret', 'LavaPump', 'SunMirrorTower']
FROST = (215, 245, 255)
# card: the colour it sits on (CARDS); glow: soft halo colour (or None); sparkles / glints: as for the store icons;
# extras: 2D extras (snowflakes, streaks); box: where the subject goes, if not UI_BOX; inner_ring: the outline width
# round the layers after the first (default UI_RING - 10)
UI_SPECS = {
    'Build': dict(card='Build', what='The tier-1 Ice Pick Post station with a chunky hammer', glow=(255, 240, 210), sparkles=2),
    'Upgrades': dict(card='Upgrades', what='The gold ice pick in front of a big green up-arrow', glow=(220, 255, 220), sparkles=2),
    'Pets': dict(card='Pets', what='Snow Bunny, cheering', glow=(255, 240, 250), sparkles=2),
    'Book': dict(card='Book', what='A chunky icy-blue book with a gold paw on the cover, Penguin Chick peeking over the top',
                 glow=(220, 255, 255), sparkles=2),
    'Rebirth': dict(card='Rebirth', what='A ring of two chunky glossy curved arrows chasing each other clockwise, one red and one white (2D)'),
    'Settings': dict(card='Settings', what='A chunky pale steel-blue gear with eight rounded teeth and a hole in its middle (2D)'),
    'Home': dict(card='Home', what='A cosy ice-brick igloo with a snow cap and a warm glowing doorway', glow=(255, 250, 235), sparkles=2),
    'Shop': dict(card='Shop', what='An open wooden treasure chest heaped with cyan crystals', glow=(200, 250, 255), sparkles=2, glints=2),
    'Codes': dict(card='Codes', what='A gold ticket with a blue snowflake and a tear line', glow=(255, 245, 200), sparkles=2),
    'Advent': dict(card='Advent', what='A red present with a gold ribbon and bow, snow on its lid, a small green present beside it',
                   glow=(255, 235, 200), sparkles=2),
}
for _b in UI_BUILDINGS:
    UI_SPECS['Building_' + _b] = dict(card='Window', what='The tier-1 %s station, three-quarter view' % _b, glow=(220, 240, 255), sparkles=0)
    for _t in range(2, 6):  # the Build card: the owned tier's picture and the next tier's silhouette
        UI_SPECS['Building_%s_T%d' % (_b, _t)] = dict(card='Window', what='The tier-%d %s station, three-quarter view' % (_t, _b),
                                                      glow=(220, 240, 255), sparkles=0)
# the pick tiers: each head pushed to its own colour (render_icons.PICK_HEADS), a glow of that colour behind the
# head, and a round tier-number badge in the bottom-right corner. tier: (what, head glow, badge top, badge bottom)
PICK_TIERS = {
    1: ('warm brown wooden head', (255, 170, 90), (225, 130, 60), (130, 62, 20)),
    2: ('grey stone head', (225, 228, 235), (165, 168, 176), (84, 86, 94)),
    3: ('dark steel-blue iron head', (185, 215, 255), (120, 160, 220), (40, 66, 130)),
    4: ('gold head', (255, 220, 70), (255, 200, 40), (190, 110, 0)),
    5: ('cyan crystal head', (90, 235, 255), (60, 215, 255), (0, 120, 180)),
    6: ('violet cosmic head', (175, 120, 255), (160, 90, 255), (75, 20, 170)),
}
_PICK_NAMES = ['Wooden', 'Stone', 'Iron', 'Gold', 'Diamond', 'Cosmic']
for _t in range(1, 7):
    UI_SPECS['Pick%d' % _t] = dict(card='Window', what='Ice pick tier %d (%s): %s, tier badge %d' % (_t, _PICK_NAMES[_t - 1], PICK_TIERS[_t][0], _t),
                                   glow=(220, 240, 255), sparkles=0, tier=_t, box=(70, 50, 890, 870))
# the 18 tools (Tool1-Tool18): the tier's spark colour (IceLooks.ToolSparks) glowing behind the head and on the badge
TOOL_COLOURS = [(255, 170, 90), (215, 215, 205), (255, 140, 70), (235, 245, 255), (190, 220, 255), (140, 230, 255), (255, 215, 70),
                (110, 245, 255), (150, 205, 255), (90, 200, 255), (255, 120, 40), (255, 238, 90), (90, 255, 170), (255, 75, 30),
                (255, 240, 170), (90, 170, 255), (205, 120, 255), (255, 170, 240)]
TOOL_NAMES = ['Wooden Pick', 'Stone Hammer', 'Copper Axe', 'Iron Pick', 'Steel Sword', 'Frost Spear', 'Gold Hammer', 'Crystal Axe',
              'Ice Drill', 'Diamond Sword', 'Flame Pick', 'Thunder Hammer', 'Aurora Blade', 'Lava Axe', 'Starfall Spear', 'Comet Hammer',
              'Cosmic Pick', 'Starbreaker']
# the exclusive tools (Tool19-Tool20): their colour behind the head, no tier badge (they are not a buyable tier)
TOOL_COLOURS += [(130, 230, 255), (150, 255, 200)]
TOOL_NAMES += ['Frostfang Twinblade', 'Aurora Scythe']
for _t in range(1, 21):
    _c = TOOL_COLOURS[_t - 1]
    UI_SPECS['Tool%d' % _t] = dict(card='Window', what='Tool tier %d: the %s, tier badge %d' % (_t, TOOL_NAMES[_t - 1], _t),
                                   glow=(220, 240, 255), sparkles=1 if _t >= 11 else 0, tier=_t, box=(70, 50, 890, 870),
                                   colours=(_c, tuple(int(v * 0.85) for v in _c), tuple(int(v * 0.42) for v in _c)))
for _t in (19, 20):
    UI_SPECS['Tool%d' % _t].update(what='Exclusive tool: the %s, no badge' % TOOL_NAMES[_t - 1], sparkles=2, badge=False)
UI_SPECS.update({
    'FrostTouch': dict(card='Window', what='The iron pick crusted with ice inside a glowing frost swirl, snowflakes',
                       glow=(170, 230, 255), extras=['snowflakes'], sparkles=0),
    'BiggerBurst': dict(card='Window', what='Cyan crystals bursting up out of a shattered ice block', glow=(170, 240, 255), sparkles=1, glints=2),
    'CrystalYield': dict(card='Window', what='A crystal pile with a green 3D plus', glow=(170, 240, 255), sparkles=1, glints=1),
    'FastSled': dict(card='Window', what='A wooden sled on metal runners carrying an ice block (a pet silhouette inside), speed streaks',
                     glow=(220, 240, 255), extras=['streaks'], box=(190, 110, 950, 914), sparkles=0),
    'UpgradeBadge': dict(card='Window', what='A green up-arrow, to overlay on a building icon for building upgrades', glow=None, sparkles=0),
})
# the Rebirth and Welcome Back screens
UI_SPECS.update({
    'RebirthBadge': dict(card='Rebirth', what='Two ice circular arrows chasing round a glowing faceted Frost Core', glow=(150, 225, 255),
                         glow_layer='core', glow_radius=70, sparkles=2, glints=1),
    'FrostCore': dict(card='Rebirth', what='The faceted glowing Frost Core with three tiny ice shards', glow=(150, 225, 255),
                      glow_layer='core', glow_radius=70, sparkles=0, glints=1),
})
# rank badges: rank -> (what, glow, sparkles)
RANK_BADGES = {0: ('no rank yet: a plain slate shield with a snowflake, no stars', None, 0),
               1: ('a light blue shield, 1 gold star', (200, 235, 255), 0),
               2: ('a teal shield, 2 gold stars', (180, 250, 240), 0),
               3: ('a purple shield, 3 gold stars', (225, 200, 255), 0),
               4: ('a mint shield, 3 gold stars', (200, 255, 225), 0),
               5: ('a rose shield, 3 gold stars', (255, 210, 225), 0),
               6: ('a gold shield, 4 white stars', (255, 240, 170), 1),
               7: ('a cobalt shield, 4 gold stars', (190, 210, 255), 1),
               8: ('a crimson shield, 4 gold stars', (255, 195, 200), 1),
               9: ('an icy platinum shield (white, glowing cyan), 4 white stars', (110, 225, 255), 3, 44),
               10: ('a rainbow shield, 5 white stars', (255, 235, 255), 2)}
# (an optional 4th value: the glow's radius, 30 by default; rank 9's bright cyan glow is wider)
for _r, (_what, _glow, _sp, *_radius) in RANK_BADGES.items():
    UI_SPECS['Rank%d' % _r] = dict(card='Window', what='Rebirth rank %d badge: %s' % (_r, _what), glow=_glow,
                                   glow_radius=_radius[0] if _radius else 30, sparkles=_sp,
                                   inner_ring=11)      # a thin outline round the stars, so they stay apart at 48 px
UI_SPECS.update({
    'UnlockPetSlot': dict(card='Rebirth', what='Arctic Fox Kit on a glowing ice pedestal, a green plus: a new pet slot opens',
                          glow=(220, 245, 255), sparkles=1),
    'UnlockLayer': dict(card='Rebirth', what='A stack of three ice layers (pale, deep blue, black ice with orange veins) and a green down-arrow',
                        glow=(220, 240, 255), sparkles=0),
    'Luck': dict(card='Window', what='A glowing four-leaf clover with a gold rim: luck', glow=(170, 255, 160), sparkles=1),
    'IceBlock': dict(card='Window', what='A rounded ice block with a Snow Bunny silhouette inside: block level', glow=(200, 240, 255), sparkles=1),
    'CrystalPile': dict(card='Window', what='A big heap of cyan crystals with a big one on top', glow=(170, 240, 255), sparkles=2, glints=2),
    'RobuxItems': dict(card='Window', what='A purple gift box with a gold ribbon and bow', glow=(240, 225, 255), sparkles=2),
    'WelcomeClock': dict(card='Window', what='An ice-blue alarm clock at 10:10 with gold bells and a snowflake badge', glow=(220, 245, 255),
                         sparkles=1),
    # 2D only (drawn here, no Blender: UI_FLAT below)
    'Sunburst': dict(card='Window', what='16 white rays, long and short, fading out (512x512; tinted and turned in the game)', flat=True),
    'Tick': dict(card='Window', what='A chunky green tick', flat=True),
    'ArrowRight': dict(card='Window', what='A chunky white-blue arrow pointing right', flat=True),
    # the friend boost, invites and the daily calendar (SocialService, DailyService)
    'Friends': dict(card='Pets', what='Two chunky round friends side by side, pink in front, ice blue behind, a little heart', flat=True),
    'Invite': dict(card='Book', what='An ice-blue envelope with a pink heart seal and a gold plus', flat=True),
    'Calendar': dict(card='Window', what='An icy calendar: a frosty cyan top with two gold rings and a blank white page (the game writes the date)',
                     flat=True),
    'Daily': dict(card='Window', what='The icy calendar with a big gold star on its page: the Daily button', flat=True),
    # the Settings window's rows (SettingsWindow.client)
    'Music': dict(card='Window', what='Two purple eighth notes joined by a thick beam: music volume', flat=True),
    'Sound': dict(card='Window', what='A sky-blue speaker with two sound waves: sound effects volume', flat=True),
    'Effects': dict(card='Window', what='A big gold four-pointed sparkle and a small one: reduced effects', flat=True),
    'AutoEquip': dict(card='Window', what='A pink paw print: auto-equip best pets', flat=True),
    'DayNight': dict(card='Window', what='A gold sun with short rays behind a blue crescent moon: the day-night cycle', flat=True),
    'SantaHat': dict(card='Window', what='A red Santa hat with a white fur band and pompom: Santa hats', flat=True),
    # stand-ins replaced in the UI redesign's review fixes
    'Padlock': dict(card='Pets', what="A gold padlock with a steel shackle and a dark keyhole: a locked pet's card", flat=True),
    'FrostLock': dict(card='Advent', what='An ice-blue padlock with snow on its body and a white snowflake: an Advent door not open yet', flat=True),
    'Megaphone': dict(card='Window', what="A red and white megaphone with a handle and two gold sound waves: an admin's announcement", flat=True),
    'Bin': dict(card='Window', what='A red bin with a lid and handle, three grooves down its front: "Delete all below"', flat=True),
    # the daily calendar's tile pictures (DailyWindow.client): cut-outs that sit on the tile's sunburst
    'LuckPotionCut': dict(card='Window', what="The Luck Potion bottle alone (the shop icon's model, no box or words)", glow=(140, 255, 150),
                          glow_radius=50, sparkles=2, sparkle_colour=(220, 255, 200)),
    'DailyTwinblade': dict(card='Window', what='The Frostfang Twinblade close-up with a dark outline, a drop shadow and a strong cyan glow '
                           '(it read pale on the pale frost tile)', flat=True),
})
# pet cards, the Ice Comet, the six ice layers (round badges, the level number over their lower part), Shatter Now,
# the crystal counter and the empty state. behind: 2D extras drawn behind the subject (draw_impact, draw_comet_tail,
# draw_lightning); fixed: keep the render's own framing (place()); shadow=False: no drop shadow
CARDS.update({'Shatter': (245, 85, 45)})
UI_SPECS.update({
    'Breaking': dict(card='Pets', what='A steel ice pick striking down at an angle, a white-cyan impact star at its point, ice chips flying',
                     glow=None, behind=['impact'], sparkles=0, inner_ring=14, box=(60, 70, 890, 800)),
    'IceComet': dict(card='Window', what='A faceted icy-blue rock with white frost on top and glowing cyan-and-gold cracks, a cyan tail '
                     'trailing to the upper right, sparkles', glow=(140, 230, 255), glow_radius=50, behind=['tail'], box=(60, 440, 580, 960),
                     sparkles=3),
})
LAYER_LOOKS = {1: 'Fresh Snow: a packed white snow block with a soft drift heaped on top',
               2: 'Blue Ice: a clear pale blue block with two white shine streaks',
               3: 'Ancient Ice: a deep blue block with bubbles trapped near its surface',
               4: 'Crystal Ice: a clear cyan block with faceted crystal clusters growing out of its top, a sparkle',
               5: 'Primordial Ice: a dark teal block with glowing green-cyan veins',
               6: 'Frozen Core: a black ice block lit from inside, glowing orange veins'}
for _n, _what in LAYER_LOOKS.items():
    UI_SPECS['Layer%d' % _n] = dict(card='Window', what='Ice layer %d, %s' % (_n, _what), glow=None, fixed=(1.0, 0, -26),
                                    sparkles=0, glints=1 if _n == 4 else 0)
UI_SPECS.update({
    'ShatterBurst': dict(card='Shatter', what='An ice block bursting apart into chunks and shards, a jagged yellow-white lightning burst '
                         'behind and through it', glow=None, behind=['lightning'], sparkles=0, box=(190, 190, 834, 834)),
    'Crystal': dict(card='Window', what='One big faceted cyan crystal, standing up and a little tilted, its top facets bright',
                    glow=(120, 230, 255), glow_radius=55, sparkles=2, glints=1, box=(150, 80, 874, 944)),
    'EmptyBox': dict(card='Window', what='An open, empty wooden crate with snow on its rim, two snowflakes floating above it',
                     glow=(225, 240, 255), sparkles=0),
})
# the 22 creature portraits (CreatureConfig order): each creature's own model in one pose and one camera, full colour,
# no glow and no drop shadow (the game also tints them to a dark silhouette, so only a clean outline edge)
CREATURES = ['SnowBunny', 'PenguinChick', 'FrostMouse', 'PuffinPal', 'ArcticFoxKit', 'SealPup', 'SnowyOwlet', 'IceHedgehog',
             'PolarBearCub', 'GlacierOtter', 'NarwhalCalf', 'FrostTurtle', 'SnowLeopardCub', 'MiniYeti', 'CrystalStag',
             'MammothCalf', 'IceWolfPup', 'FrostGriffin', 'FrostDragonHatchling', 'SnowPhoenix', 'AuroraFox', 'SpiritWhale',
             'GingerbreadPenguin', 'JingleReindeer']  # (the last two: the Christmas event's holiday creatures)
for _c in CREATURES:
    UI_SPECS['Creature_' + _c] = dict(card='Pets', what='%s, its own model, three-quarter front view' % _c, glow=None, shadow=False,
                                      crisp=True, sparkles=0)
UI_ORDER = list(UI_SPECS)


def ui_sparkle(canvas, cx, cy, r, colour=(255, 255, 255)):
    """a four-point sparkle with a dark outline (so it shows on pale cards too)"""
    m = Image.new('L', canvas.size, 0)
    ImageDraw.Draw(m).polygon(star_points(cx, cy, r, 0.22), fill=255)
    canvas.alpha_composite(colour_layer(dilate(m, max(6, r * 0.16)), INK))
    canvas.alpha_composite(colour_layer(m, colour))


def draw_streaks(canvas, union):
    """speed lines trailing off the subject's left side"""
    l, t, r, b = solid(union).getbbox()
    rows = [0.3, 0.52, 0.74]
    lens = [0.8, 1.0, 0.7]
    m = Image.new('L', canvas.size, 0)
    d = ImageDraw.Draw(m)
    w = 34
    for f, k in zip(rows, lens):
        y = t + (b - t) * f
        x1 = l + 40
        x0 = max(40, l - 180 * k)
        d.rounded_rectangle((x0, y - w / 2, x1, y + w / 2), radius=w / 2, fill=255)
    m = ImageChops.subtract(m, dilate(solid(union), UI_RING - 4))
    canvas.alpha_composite(colour_layer(dilate(m, UI_RING * 0.6), INK))
    canvas.alpha_composite(colour_layer(m, (255, 255, 255)))


def radial_fill(centre, r, stops):
    """an RGBA canvas coloured by distance from centre: stops = [(distance as a share of r, colour), ...]"""
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    d = np.sqrt((xx - centre[0]) ** 2 + (yy - centre[1]) ** 2) / r
    out = np.zeros((S, S, 3), np.float32)
    pos = [p for p, _ in stops]
    for ch in range(3):
        out[..., ch] = np.interp(d, pos, [c[ch] for _, c in stops])
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), 'RGB').convert('RGBA')


def draw_impact(canvas, centre, r, seed=3):
    """the hit: a white-cyan star with eight sharp points (long and short in turn), a dark outline"""
    rng = random.Random(seed)
    cx, cy = centre
    pts = []
    for i in range(16):
        a = -math.pi / 2 + i * math.pi / 8 + rng.uniform(-0.06, 0.06)
        rr = r * (1.0 if i % 4 == 0 else 0.7) * rng.uniform(0.92, 1.05) if i % 2 == 0 else r * 0.34
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    m = Image.new('L', (S, S), 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    ink_shape(canvas, m, radial_fill(centre, r, [(0, (255, 255, 255)), (0.35, (255, 255, 255)), (1.0, (120, 225, 255))]), ring=UI_RING - 4)


def _bezier(p0, p1, p2, n=24):
    return [((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0], (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1])
            for t in (i / n for i in range(n + 1))]


def _tail_shape(d, c, R, u, p, off, start, length, width, keep=0.45):
    """one tapering tail: from `start` (x R along u) beside the centre c (off x R across, along p) out to `length`;
    full width for about `keep` of the way, then curving in to a point"""
    bx, by = c[0] + p[0] * off * R + u[0] * start * R, c[1] + p[1] * off * R + u[1] * start * R
    w = width * R / 2
    L = (length - start) * R
    tip = (bx + u[0] * L, by + u[1] * L)
    left, right = (bx + p[0] * w, by + p[1] * w), (bx - p[0] * w, by - p[1] * w)
    ctrl_l = (left[0] + u[0] * L * keep, left[1] + u[1] * L * keep)
    ctrl_r = (right[0] + u[0] * L * keep, right[1] + u[1] * L * keep)
    back = [(bx - u[0] * w * math.cos(a) + p[0] * w * math.sin(a), by - u[1] * w * math.cos(a) + p[1] * w * math.sin(a))
            for a in (math.radians(v) for v in range(-80, 81, 20))]       # a round back end
    d.polygon(_bezier(left, ctrl_l, tip) + list(reversed(_bezier(right, ctrl_r, tip))) + back, fill=255)


def draw_comet_tail(canvas, mask, direction=(1.0, -0.8)):
    """the comet's tail behind the rock: one broad tapering swoosh toward the upper right with a paler inner streak,
    and a thin streak each side; pale near the rock, deeper cyan at the tip, a dark outline and a soft cyan haze.
    Returns its mask (so sparkles keep off it)."""
    l, t, r, b = solid(mask).getbbox()
    c = ((l + r) / 2, (t + b) / 2)
    R = max(r - l, b - t) / 2
    n = math.hypot(*direction)
    u = (direction[0] / n, direction[1] / n)
    p = (-u[1], u[0])
    m = Image.new('L', (S, S), 0)
    d = ImageDraw.Draw(m)
    _tail_shape(d, c, R, u, p, 0.0, 0.0, 2.85, 1.5, keep=0.4)
    for off in (0.62, -0.62):
        _tail_shape(d, c, R, u, p, off, 0.0, 2.2, 0.62, keep=0.35)
    m = m.filter(ImageFilter.GaussianBlur(1.2))
    haze = dilate(m, 30).filter(ImageFilter.GaussianBlur(30))
    canvas.alpha_composite(colour_layer(ImageChops.multiply(haze, edge_fade()), (120, 225, 255), 0.5))
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    along = np.clip(((xx - c[0]) * u[0] + (yy - c[1]) * u[1]) / (2.85 * R), 0, 1)[..., None] ** 0.9
    a, z = np.array((205, 245, 255), np.float32), np.array((40, 170, 250), np.float32)
    fill = Image.fromarray((a * (1 - along) + z * along).astype(np.uint8), 'RGB').convert('RGBA')
    ink_shape(canvas, m, fill, ring=UI_RING - 4)
    core = Image.new('L', (S, S), 0)
    _tail_shape(ImageDraw.Draw(core), c, R, u, p, 0.0, 0.0, 2.2, 0.7, keep=0.35)
    core = core.filter(ImageFilter.GaussianBlur(10))
    canvas.alpha_composite(colour_layer(ImageChops.multiply(core, m), (245, 253, 255), 0.85))
    return m


def draw_lightning(canvas, centre, r, seed=21):
    """a jagged burst behind an exploding block: a lightning-edged star (white in the middle, yellow, orange at the
    tips) with zig-zag bolts shooting out between the pieces, a dark outline"""
    rng = random.Random(seed)
    cx, cy = centre
    pts = []
    n = 13
    for i in range(n):
        a0 = -math.pi / 2 + i * math.tau / n + rng.uniform(-0.08, 0.08)
        tip_r = r * (1.0 if i % 2 == 0 else 0.8) * rng.uniform(0.88, 1.05)
        half = math.tau / n / 2
        pts.append((cx + math.cos(a0 - half * 0.95) * r * 0.6, cy + math.sin(a0 - half * 0.95) * r * 0.6))
        # a lightning notch on the way out to the point
        k = rng.choice((-1, 1))
        pts.append((cx + math.cos(a0 - half * 0.35 + k * 0.05) * tip_r * 0.78, cy + math.sin(a0 - half * 0.35 + k * 0.05) * tip_r * 0.78))
        pts.append((cx + math.cos(a0 - half * 0.1) * tip_r * 0.7, cy + math.sin(a0 - half * 0.1) * tip_r * 0.7))
        pts.append((cx + math.cos(a0) * tip_r, cy + math.sin(a0) * tip_r))
    m = Image.new('L', (S, S), 0)
    d = ImageDraw.Draw(m)
    d.polygon(pts, fill=255)
    for a_deg, length in ((-155, 1.12), (-28, 1.1), (62, 1.08), (138, 1.1)):       # zig-zag bolts beyond the burst
        a = math.radians(a_deg)
        ux, uy = math.cos(a), math.sin(a)
        vx, vy = -uy, ux
        steps = [(0.45, 0), (0.7, 0.11), (0.66, -0.06), (0.95, 0.07), (0.9, -0.05), (length, 0.0)]
        poly_l, poly_r = [], []
        for j, (s, side) in enumerate(steps):
            w = r * 0.075 * (1 - j / (len(steps) - 1)) + 1.5
            x, y = cx + ux * s * r + vx * side * r, cy + uy * s * r + vy * side * r
            poly_l.append((x + vx * w, y + vy * w))
            poly_r.append((x - vx * w, y - vy * w))
        d.polygon(poly_l + list(reversed(poly_r)), fill=255)
    m = m.filter(ImageFilter.GaussianBlur(1.2))
    fill = radial_fill(centre, r, [(0, (255, 255, 255)), (0.45, (255, 255, 225)), (0.75, (255, 240, 90)), (1.0, (255, 205, 40)),
                                   (1.4, (255, 175, 25))])
    canvas.alpha_composite(colour_layer(ImageChops.multiply(dilate(m, 40).filter(ImageFilter.GaussianBlur(30)), edge_fade()),
                                        (255, 235, 120), 0.6))
    ink_shape(canvas, m, fill, ring=UI_RING - 4)


def tier_badge(canvas, tier, r=182, colours=None):
    """a round badge in the tier's colour in the bottom-right corner, a bold white numeral with a dark outline"""
    cx = cy = S - r - 34
    disc = Image.new('L', (S, S), 0)
    ImageDraw.Draw(disc).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    top, bottom = colours or PICK_TIERS[tier][2:]
    canvas.alpha_composite(colour_layer(dilate(disc, 30), INK))
    fill = gradient((S, S), top, bottom, cy - r, cy + r)
    fill.putalpha(disc)
    canvas.alpha_composite(fill)
    shine = Image.new('L', (S, S), 0)                           # a soft highlight on the upper half
    ImageDraw.Draw(shine).ellipse((cx - r * 0.72, cy - r * 0.86, cx + r * 0.72, cy - r * 0.05), fill=60)
    canvas.alpha_composite(colour_layer(shine.filter(ImageFilter.GaussianBlur(8)), (255, 255, 255)))
    text = str(tier)
    font = ImageFont.truetype(FONT, int(r * (1.62 if len(text) == 1 else 1.18)))
    l, t, rr, b = font.getbbox(text)
    x, y = cx - (l + rr) / 2, cy - (t + b) / 2 + 4
    d = ImageDraw.Draw(canvas)
    d.text((x, y + 10), text, font=font, fill=INK, stroke_width=26, stroke_fill=INK)     # a dark drop under it
    d.text((x, y), text, font=font, fill=(255, 255, 255), stroke_width=26, stroke_fill=INK)


def edge_fade(margin=70):
    """1 inside, fading to 0 at the frame's edge: the soft glow never ends in a hard line at the border"""
    ramp = np.clip(np.minimum(np.arange(S), S - 1 - np.arange(S)) / margin, 0, 1).astype(np.float32)
    return Image.fromarray((np.minimum(ramp[:, None], ramp[None, :]) * 255).astype(np.uint8), 'L')


def compose_ui(work, key):
    spec = UI_SPECS[key]
    meta, layers = load(os.path.join(work, 'ui'), key)
    layers, xf, k = place(layers, spec.get('box', UI_BOX), fixed=spec.get('fixed'))
    pts = {n: xf(p) for n, p in meta.get('points', {}).items()}
    canvas = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    union = Image.new('L', (S, S), 0)
    for _, im in layers:
        union = ImageChops.lighter(union, alpha_of(im))
    gmask = alpha_of(dict(layers)[spec['glow_layer']]) if spec.get('glow_layer') else union
    if 'streaks' in spec.get('extras', ()):
        draw_streaks(canvas, union)
    if spec.get('glow'):
        gr = spec.get('glow_radius', 40)
        halo = dilate(solid(gmask), UI_RING + gr * 0.5).filter(ImageFilter.GaussianBlur(gr * 0.6))
        canvas.alpha_composite(colour_layer(ImageChops.multiply(halo, edge_fade()), spec['glow'], 0.45))
    if spec.get('tier'):
        hx, hy = xf(meta['points']['head'])
        blob = Image.new('L', (S, S), 0)
        ImageDraw.Draw(blob).ellipse((hx - 260, hy - 200, hx + 260, hy + 200), fill=255)
        blob = blob.filter(ImageFilter.GaussianBlur(90))
        colour = spec['colours'][0] if spec.get('colours') else PICK_TIERS[spec['tier']][1]
        canvas.alpha_composite(colour_layer(ImageChops.multiply(blob, edge_fade()), colour, 0.95))
    if spec.get('shadow', True):
        shadow = dilate(solid(union), UI_RING).filter(ImageFilter.GaussianBlur(10))
        moved = Image.new('L', (S, S), 0)
        moved.paste(shadow, (0, 14))
        canvas.alpha_composite(colour_layer(moved, (10, 10, 40), 0.35))
    behind = spec.get('behind', ())
    keep_clear = union          # where sparkles may not go
    if 'impact' in behind:
        tx, ty = pts['tip']
        draw_impact(canvas, (tx + 30, ty + 30), 200)
    if 'tail' in behind:
        keep_clear = ImageChops.lighter(union, draw_comet_tail(canvas, union))
    if 'lightning' in behind:
        l, t, r, b = solid(union).getbbox()
        draw_lightning(canvas, pts.get('centre', ((l + r) / 2, (t + b) / 2)), max(r - l, b - t) * 0.68)
    for i, (n, im) in enumerate(layers):
        if n not in spec.get('no_outline', ()):
            canvas.alpha_composite(colour_layer(outline_ring(alpha_of(im), UI_RING if i == 0 else spec.get('inner_ring', UI_RING - 10),
                                                             spec.get('crisp', False)), INK))
        canvas.alpha_composite(im)
    for x, y, rr in glint_spots(union, spec.get('glints', 0), sum(map(ord, key)) + 7):
        sparkle(canvas, x, y, rr * 1.3)
    if 'snowflakes' in spec.get('extras', ()):
        l, t, r, b = solid(union).getbbox()
        for (fx, fy, rr, rot) in ((0.12, 0.2, 70, 0.2), (0.88, 0.62, 58, 0.5), (0.2, 0.85, 46, 0.1)):
            draw_snowflake(canvas, l + (r - l) * fx, t + (b - t) * fy, rr, rot, FROST)
    for x, y, rr in free_spots(keep_clear, spec.get('sparkles', 0), sum(map(ord, key)), radius=0.44):
        ui_sparkle(canvas, x, y, rr * 1.3)
    if spec.get('tier') and spec.get('badge', True):
        tier_badge(canvas, spec['tier'], colours=spec['colours'][1:] if spec.get('colours') else None)
    os.makedirs(OUT_UI, exist_ok=True)
    path = os.path.join(OUT_UI, key + '.png')
    canvas.resize((UI_SIZE, UI_SIZE), Image.LANCZOS).save(path, optimize=True)
    return path


# ------------------------------------------------------------------ 2D-only UI icons (no Blender)

def chunky_flat(key, mask, top, bottom, side, depth=24):
    """a flat chunky shape in the UI icons' style: a darker side under the face (a little 3D depth), a gradient
    face (top -> bottom), a glossy band on its upper part, a heavy INK outline round both and a soft shadow;
    composed at 1024, saved at 256"""
    l, t, r, b = mask.getbbox()
    side_m = Image.new('L', (S, S), 0)
    side_m.paste(mask, (0, depth))
    both = ImageChops.lighter(mask, side_m)
    canvas = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    shadow = dilate(both, UI_RING).filter(ImageFilter.GaussianBlur(10))
    moved = Image.new('L', (S, S), 0)
    moved.paste(shadow, (0, 14))
    canvas.alpha_composite(colour_layer(moved, (10, 10, 40), 0.35))
    canvas.alpha_composite(colour_layer(dilate(both, UI_RING + 4), INK))
    canvas.alpha_composite(colour_layer(side_m, side))
    face = gradient((S, S), top, bottom, t, b)
    face.putalpha(mask)
    canvas.alpha_composite(face)
    band = Image.new('L', (S, S), 0)
    ImageDraw.Draw(band).rectangle((0, 0, S, t + (b - t) * 0.4), fill=80)
    inner = mask.filter(ImageFilter.MinFilter(25)).filter(ImageFilter.GaussianBlur(6))
    canvas.alpha_composite(colour_layer(ImageChops.multiply(band, inner), (255, 255, 255)))
    os.makedirs(OUT_UI, exist_ok=True)
    path = os.path.join(OUT_UI, key + '.png')
    canvas.resize((UI_SIZE, UI_SIZE), Image.LANCZOS).save(path, optimize=True)
    return path


def flat_Tick():
    m = Image.new('L', (S, S), 0)
    d = ImageDraw.Draw(m)
    w = 176
    pts = [(225, 525), (420, 715), (805, 300)]
    d.line(pts, fill=255, width=w, joint='curve')
    for x, y in pts:
        d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=255)
    return chunky_flat('Tick', m, (165, 250, 150), (50, 190, 75), (25, 120, 50))


def flat_ArrowRight():
    m = Image.new('L', (S, S), 0)
    ImageDraw.Draw(m).polygon([(140, 405), (520, 405), (520, 185), (885, 500), (520, 815), (520, 595), (140, 595)], fill=255)
    m = m.filter(ImageFilter.GaussianBlur(16)).point(lambda v: 255 if v > 128 else 0)    # rounded corners
    m = m.filter(ImageFilter.GaussianBlur(1.2))
    return chunky_flat('ArrowRight', m, (255, 255, 255), (175, 215, 255), (90, 140, 205))


def flat_Sunburst():
    """16 white wedge rays from the centre, long and short in turn, fading out towards the edges and a little at the
    centre; 512x512, no outline (the game tints it and turns it slowly behind the crystal pile)"""
    n = 1024
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    dx, dy = (xx - n / 2 + 0.5) / (n / 2), (yy - n / 2 + 0.5) / (n / 2)
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)
    step = 2 * np.pi / 16
    k = np.round(ang / step)
    off = np.abs(ang - k * step)                  # angle to the nearest ray's middle
    long_ray = (k.astype(np.int32) % 2) == 0
    half = np.where(long_ray, 0.11, 0.085)        # each wedge's half-width, radians
    reach = np.where(long_ray, 0.99, 0.72)        # how far out it goes (1 = the frame's edge)
    px = 1.5 / (r * n / 2 + 1.0)                  # about a pixel, in radians at this radius (soft edges)
    edge = np.clip((half - off) / px + 0.5, 0, 1)
    fade = np.clip(1 - r / reach, 0, 1) ** 0.85
    centre = 0.5 + 0.5 * np.clip(r / 0.25, 0, 1)
    a = edge * fade * centre
    img = np.zeros((n, n, 4), np.uint8)
    img[..., :3] = 255
    img[..., 3] = np.clip(a * 255, 0, 255).astype(np.uint8)
    os.makedirs(OUT_UI, exist_ok=True)
    path = os.path.join(OUT_UI, 'Sunburst.png')
    Image.fromarray(img, 'RGBA').resize((512, 512), Image.LANCZOS).save(path, optimize=True)
    return path


def chunky_parts(key, parts, depth=24):
    """several flat chunky shapes in one icon (chunky_flat's look): one shared dark side, INK outline and shadow round
    them all, then each part's gradient face and gloss, back to front. parts: [(mask, top, bottom, side)]"""
    union = Image.new('L', (S, S), 0)
    for mask, *_ in parts:
        union = ImageChops.lighter(union, mask)
    side_all = Image.new('L', (S, S), 0)
    side_all.paste(union, (0, depth))
    both = ImageChops.lighter(union, side_all)
    canvas = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    shadow = dilate(both, UI_RING).filter(ImageFilter.GaussianBlur(10))
    moved = Image.new('L', (S, S), 0)
    moved.paste(shadow, (0, 14))
    canvas.alpha_composite(colour_layer(moved, (10, 10, 40), 0.35))
    canvas.alpha_composite(colour_layer(dilate(both, UI_RING + 4), INK))
    for mask, top, bottom, side in parts:
        side_m = Image.new('L', (S, S), 0)
        side_m.paste(mask, (0, depth))
        canvas.alpha_composite(colour_layer(side_m, side))
        # each part is ringed in ink where it covers the parts behind it
        canvas.alpha_composite(colour_layer(dilate(mask, 14), INK))
        l, t, r, b = mask.getbbox()
        face = gradient((S, S), top, bottom, t, b)
        face.putalpha(mask)
        canvas.alpha_composite(face)
        band = Image.new('L', (S, S), 0)
        ImageDraw.Draw(band).rectangle((0, 0, S, t + (b - t) * 0.4), fill=70)
        inner = mask.filter(ImageFilter.MinFilter(25)).filter(ImageFilter.GaussianBlur(6))
        canvas.alpha_composite(colour_layer(ImageChops.multiply(band, inner), (255, 255, 255)))
    os.makedirs(OUT_UI, exist_ok=True)
    path = os.path.join(OUT_UI, key + '.png')
    canvas.resize((UI_SIZE, UI_SIZE), Image.LANCZOS).save(path, optimize=True)
    return path


def _mask(draw_fn):
    m = Image.new('L', (S, S), 0)
    draw_fn(ImageDraw.Draw(m))
    return m


def _heart(d, cx, cy, r):
    d.ellipse((cx - r, cy - r * 0.9, cx + r * 0.1, cy + r * 0.2), fill=255)
    d.ellipse((cx - r * 0.1, cy - r * 0.9, cx + r, cy + r * 0.2), fill=255)
    d.polygon([(cx - r * 0.97, cy - 0.2 * r), (cx + r * 0.97, cy - 0.2 * r), (cx, cy + r * 1.05)], fill=255)


def flat_Friends():
    def person(cx, top, w):
        def draw(d):
            d.ellipse((cx - w * 0.36, top, cx + w * 0.36, top + w * 0.72), fill=255)                     # the head
            d.rounded_rectangle((cx - w / 2, top + w * 0.8, cx + w / 2, top + w * 1.55), radius=w * 0.36, fill=255)  # the body
        return _mask(draw)
    back = person(655, 170, 340)
    front = person(430, 290, 390)
    heart = _mask(lambda d: _heart(d, 830, 180, 90))
    return chunky_parts('Friends', [
        (back, (200, 240, 255), (90, 170, 235), (50, 110, 180)),
        (front, (255, 200, 230), (240, 110, 175), (175, 60, 120)),
        (heart, (255, 140, 170), (225, 40, 90), (150, 20, 60)),
    ])


def flat_Invite():
    body = _mask(lambda d: d.rounded_rectangle((120, 270, 900, 800), radius=70, fill=255))
    flap = _mask(lambda d: d.polygon([(150, 300), (870, 300), (510, 590)], fill=255))
    seal = _mask(lambda d: _heart(d, 510, 560, 120))
    plus = _mask(lambda d: (d.rounded_rectangle((745, 140, 845, 420), radius=40, fill=255),
                            d.rounded_rectangle((655, 230, 935, 330), radius=40, fill=255)))
    return chunky_parts('Invite', [
        (body, (230, 248, 255), (140, 200, 240), (70, 120, 180)),
        (flap, (255, 255, 255), (185, 225, 250), (90, 140, 200)),
        (seal, (255, 150, 185), (225, 45, 100), (150, 20, 60)),
        (plus, (255, 245, 150), (255, 190, 40), (190, 120, 20)),
    ])


def _calendar(key, star):
    page = _mask(lambda d: d.rounded_rectangle((140, 200, 884, 900), radius=90, fill=255))
    band = _mask(lambda d: (d.rounded_rectangle((140, 200, 884, 420), radius=90, fill=255), d.rectangle((140, 330, 884, 420), fill=255)))
    rings = _mask(lambda d: (d.rounded_rectangle((285, 110, 365, 300), radius=40, fill=255),
                             d.rounded_rectangle((659, 110, 739, 300), radius=40, fill=255)))
    parts = [
        (page, (255, 255, 255), (205, 230, 248), (110, 150, 200)),
        (band, (150, 235, 255), (40, 150, 225), (25, 90, 160)),
        (rings, (255, 245, 160), (240, 175, 40), (170, 110, 20)),
    ]
    if star:
        def draw(d):
            cx, cy, r = 512, 660, 205
            pts = []
            for i in range(10):
                a = -math.pi / 2 + i * math.pi / 5
                rr = r if i % 2 == 0 else r * 0.47
                pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
            d.polygon(pts, fill=255)
        parts.append((_mask(draw).filter(ImageFilter.GaussianBlur(9)).point(lambda v: 255 if v > 128 else 0),
                      (255, 248, 160), (255, 185, 30), (190, 120, 20)))
    return chunky_parts(key, parts)


def flat_Calendar():
    return _calendar('Calendar', False)


def flat_Daily():
    return _calendar('Daily', True)


def flat_DailyTwinblade():
    """the Frostfang Twinblade's close-up (store-assets/tools/views/Exclusive_Tool19.png, tools_tiers.py) for the day-6 tile:
    the blades pushed toward cyan, a strong cyan glow behind, a heavy INK outline and a soft drop shadow, so the pale ice
    weapon pops on the pale frost tile; 512x512"""
    src = Image.open(os.path.join(REPO, 'store-assets', 'tools', 'views', 'Exclusive_Tool19.png')).convert('RGBA')
    mask0 = src.getchannel('A').point(lambda v: 255 if v > 90 else 0)
    l, t, r, b = mask0.getbbox()
    weapon = src.crop((l, t, r, b))
    weapon.putalpha(weapon.getchannel('A').point(lambda v: 255 if v > 90 else 0))
    w, h = weapon.size
    k = 760 / max(w, h)
    weapon = weapon.resize((int(w * k), int(h * k)), Image.LANCZOS)
    # the blades toward a deeper, more saturated cyan (pale pixels lose some red)
    px = np.array(weapon).astype(np.float32)
    rgb = px[..., :3]
    pale = np.clip((rgb.mean(axis=2) - 150) / 105, 0, 1)[..., None]
    rgb = rgb * (1 - 0.32 * pale) + np.array([40, 205, 255], np.float32) * 0.32 * pale
    px[..., :3] = np.clip(rgb, 0, 255)
    weapon = Image.fromarray(px.astype(np.uint8), 'RGBA')
    piece = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    piece.paste(weapon, ((S - weapon.width) // 2, (S - weapon.height) // 2), weapon)
    mask = piece.getchannel('A')
    canvas = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    glow = dilate(solid(mask), 60).filter(ImageFilter.GaussianBlur(46))
    canvas.alpha_composite(colour_layer(ImageChops.multiply(glow, edge_fade()), (60, 215, 255), 0.85))
    shadow = dilate(solid(mask), UI_RING).filter(ImageFilter.GaussianBlur(12))
    moved = Image.new('L', (S, S), 0)
    moved.paste(shadow, (10, 22))
    canvas.alpha_composite(colour_layer(moved, (8, 20, 50), 0.55))
    canvas.alpha_composite(colour_layer(outline_ring(mask, UI_RING), INK))
    canvas.alpha_composite(piece)
    for x, y, rr in free_spots(mask, 3, 1919, radius=0.44):
        ui_sparkle(canvas, x, y, rr * 1.2)
    os.makedirs(OUT_UI, exist_ok=True)
    path = os.path.join(OUT_UI, 'DailyTwinblade.png')
    canvas.resize((512, 512), Image.LANCZOS).save(path, optimize=True)
    return path


def _arc_arrow(start, sweep, r_mid, band, head_band, head_sweep, centre=(512, 512)):
    """a curved arrow on a ring round `centre`, going clockwise on screen (angles in degrees, 0 = right, growing
    downwards): a band `band` px thick from `start` for `sweep` degrees, its tail cut at a slant, then a head
    `head_band` px wide reaching `head_sweep` degrees further to its point; corners rounded"""
    cx, cy = centre
    def at(angle, r):
        a = math.radians(angle)
        return (cx + r * math.cos(a), cy + r * math.sin(a))
    steps = 48
    outer = [at(start + sweep * i / steps, r_mid + band / 2) for i in range(steps + 1)]
    inner = [at(start + sweep * i / steps, r_mid - band / 2) for i in range(steps, -1, -1)]
    tail_in = at(start + 9, r_mid - band / 2)          # (the tail's slanted cut: the inner corner further on)
    body = outer + inner[:-1] + [tail_in]
    end = start + sweep
    # the head: its back edge across the band, curving with the ring to its point
    back_out, back_in = at(end - 2, r_mid + head_band / 2), at(end - 2, r_mid - head_band / 2)
    tip = at(end + head_sweep, r_mid)
    side_out = [at(end - 2 + (head_sweep + 2) * t, r_mid + head_band / 2 * (1 - t) ** 1.15) for t in (0.25, 0.5, 0.75)]
    side_in = [at(end - 2 + (head_sweep + 2) * t, r_mid - head_band / 2 * (1 - t) ** 1.15) for t in (0.75, 0.5, 0.25)]
    head = [back_out] + side_out + [tip] + side_in + [back_in]
    m = Image.new('L', (S, S), 0)
    d = ImageDraw.Draw(m)
    d.polygon(body, fill=255)
    d.polygon(head, fill=255)
    return m.filter(ImageFilter.GaussianBlur(10)).point(lambda v: 255 if v > 128 else 0).filter(ImageFilter.GaussianBlur(1.2))


def flat_Rebirth():
    """the rebirth: two chunky glossy curved arrows chasing each other round a ring, red on top going right, white
    below going left (each arrow's own face, dark side and ink ring; a curved gloss along the outer edge)"""
    r_mid, band = 290, 156
    red = _arc_arrow(196, 100, r_mid, band, 350, 54)
    white = _arc_arrow(16, 100, r_mid, band, 350, 54)
    path = chunky_parts('Rebirth', [
        (white, (255, 255, 255), (196, 218, 240), (104, 134, 176)),
        (red, (255, 120, 112), (214, 28, 44), (132, 14, 30)),
    ], depth=30)
    # a curved gloss along each arrow's outer edge (the light from above), on the saved icon
    icon = Image.open(path).convert('RGBA').resize((S, S), Image.LANCZOS)
    gloss = Image.new('L', (S, S), 0)
    ImageDraw.Draw(gloss).ellipse((512 - r_mid - 52, 512 - r_mid - 52, 512 + r_mid + 52, 512 + r_mid + 52), outline=255, width=34)
    gloss = gloss.filter(ImageFilter.GaussianBlur(7))
    for mask, strength in ((red, 150), (white, 120)):
        inside = mask.filter(ImageFilter.MinFilter(31))
        shine = ImageChops.multiply(gloss, inside).point(lambda v: v * strength // 255)
        icon.alpha_composite(colour_layer(shine, (255, 255, 255)))
    icon.resize((UI_SIZE, UI_SIZE), Image.LANCZOS).save(path, optimize=True)
    return path


def flat_Settings():
    """the settings gear: eight rounded teeth round a thick wheel with a hole in the middle, pale steel blue"""
    cx, cy = 512, 512
    def draw(d):
        d.ellipse((cx - 300, cy - 300, cx + 300, cy + 300), fill=255)
        for i in range(8):
            a = math.radians(i * 45)
            ux, uy = math.cos(a), math.sin(a)
            px, py = -uy, ux
            pts = [(cx + ux * 250 + px * w, cy + uy * 250 + py * w) for w in (-82, 82)]
            pts += [(cx + ux * 405 + px * w, cy + uy * 405 + py * w) for w in (64, -64)]
            d.polygon(pts, fill=255)
    gear = _mask(draw).filter(ImageFilter.GaussianBlur(12)).point(lambda v: 255 if v > 128 else 0)
    hole = _mask(lambda d: d.ellipse((cx - 118, cy - 118, cx + 118, cy + 118), fill=255))
    gear = ImageChops.subtract(gear, hole).filter(ImageFilter.GaussianBlur(1.2))
    return chunky_flat('Settings', gear, (250, 253, 255), (170, 196, 226), (88, 112, 150))


def _smooth(mask, blur=12):
    """rounds a mask's corners (blur and threshold), then a hair of soft edge"""
    return mask.filter(ImageFilter.GaussianBlur(blur)).point(lambda v: 255 if v > 128 else 0).filter(ImageFilter.GaussianBlur(1.2))


def flat_Music():
    """the Settings music row: two eighth notes joined by a thick beam, purple"""
    def draw(d):
        for hx, hy in ((330, 735), (690, 660)):
            d.ellipse((hx - 135, hy - 100, hx + 135, hy + 100), fill=255)                  # the heads
            d.rectangle((hx + 60, hy - 470, hx + 135, hy), fill=255)                         # the stems
        d.polygon([(390, 195), (825, 120), (825, 270), (390, 345)], fill=255)                # the beam
    return chunky_flat('Music', _smooth(_mask(draw)), (215, 170, 255), (130, 70, 230), (70, 34, 140))


def flat_Sound():
    """the Settings sound effects row: a speaker with two sound waves, sky blue"""
    def body(d):
        d.rounded_rectangle((150, 380, 350, 645), radius=40, fill=255)
        d.polygon([(300, 400), (560, 190), (560, 835), (300, 625)], fill=255)
    def waves(d):
        for r, w in ((150, 70), (290, 70)):
            d.arc((560 - r - 60, 512 - r - 60, 560 + r + 60, 512 + r + 60), -50, 50, fill=255, width=w)
    return chunky_parts('Sound', [
        (_smooth(_mask(waves), 8), (190, 240, 255), (60, 160, 235), (25, 85, 150)),
        (_smooth(_mask(body)), (170, 230, 255), (40, 130, 225), (20, 70, 140)),
    ])


def flat_Effects():
    """the Settings reduced effects row: a big four-pointed sparkle and a small one, gold"""
    def star(d, cx, cy, r, w):
        d.polygon([(cx, cy - r), (cx + w, cy - w), (cx + r, cy), (cx + w, cy + w), (cx, cy + r), (cx - w, cy + w), (cx - r, cy), (cx - w, cy - w)], fill=255)
    def draw(d):
        star(d, 440, 560, 360, 95)
        star(d, 790, 250, 170, 48)
    return chunky_flat('Effects', _smooth(_mask(draw), 6), (255, 240, 140), (255, 170, 30), (150, 85, 10))


def flat_AutoEquip():
    """the Settings auto-equip row: a paw print (a pad and four toes), pink"""
    def draw(d):
        d.ellipse((290, 470, 735, 840), fill=255)
        for cx, cy, rx, ry in ((235, 420, 95, 125), (400, 255, 100, 135), (625, 255, 100, 135), (790, 420, 95, 125)):
            d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=255)
    return chunky_flat('AutoEquip', _smooth(_mask(draw), 6), (255, 190, 225), (235, 85, 160), (140, 35, 90))


def flat_DayNight():
    """the Settings day-night row: a sun with short rays behind a crescent moon"""
    def sun(d):
        cx, cy = 600, 420
        d.ellipse((cx - 220, cy - 220, cx + 220, cy + 220), fill=255)
        for i in range(8):
            a = math.radians(i * 45 + 22.5)
            ux, uy = math.cos(a), math.sin(a)
            px, py = -uy, ux
            d.polygon([(cx + ux * 250 + px * 55, cy + uy * 250 + py * 55), (cx + ux * 360, cy + uy * 360), (cx + ux * 250 - px * 55, cy + uy * 250 - py * 55)], fill=255)
    moon = _mask(lambda d: d.ellipse((150, 330, 610, 790), fill=255))
    bite = _mask(lambda d: d.ellipse((330, 250, 760, 680), fill=255))
    moon = ImageChops.subtract(moon, bite)
    return chunky_parts('DayNight', [
        (_smooth(_mask(sun), 8), (255, 236, 120), (255, 160, 40), (150, 80, 10)),
        (_smooth(moon, 8), (190, 215, 255), (90, 120, 230), (40, 52, 130)),
    ])


def flat_SantaHat():
    """the Settings Santa hats row: a red hat bending over, a white fur band and a white pompom"""
    hat = _smooth(_mask(lambda d: d.polygon([(200, 700), (420, 260), (620, 170), (800, 300), (840, 700)], fill=255)))
    band = _smooth(_mask(lambda d: d.rounded_rectangle((130, 650, 900, 850), radius=95, fill=255)))
    pom = _smooth(_mask(lambda d: d.ellipse((760, 210, 950, 400), fill=255)))
    return chunky_parts('SantaHat', [
        (hat, (255, 110, 110), (205, 25, 45), (120, 12, 26)),
        (band, (255, 255, 255), (205, 222, 240), (110, 135, 170)),
        (pom, (255, 255, 255), (205, 222, 240), (110, 135, 170)),
    ])


def _lock_masks(cx=512):
    """a padlock's two masks: the shackle (a thick upside-down U) and the body (a rounded block)"""
    shackle = _mask(lambda d: d.arc((cx - 215, 120, cx + 215, 560), 180, 360, fill=255, width=105))
    legs = _mask(lambda d: (d.rectangle((cx - 215, 330, cx - 110, 520), fill=255), d.rectangle((cx + 110, 330, cx + 215, 520), fill=255)))
    shackle = _smooth(ImageChops.lighter(shackle, legs), 6)
    body = _smooth(_mask(lambda d: d.rounded_rectangle((cx - 315, 430, cx + 315, 900), radius=95, fill=255)))
    return shackle, body


def flat_Padlock():
    """a locked pet's card: a chunky gold padlock, a steel shackle and a dark keyhole"""
    shackle, body = _lock_masks()
    hole = _mask(lambda d: (d.ellipse((452, 560, 572, 680), fill=255), d.polygon([(480, 640), (544, 640), (566, 790), (458, 790)], fill=255)))
    body = ImageChops.subtract(body, _smooth(hole, 4))
    return chunky_parts('Padlock', [
        (shackle, (240, 246, 255), (150, 170, 200), (80, 96, 130)),
        (body, (255, 228, 110), (240, 160, 30), (150, 90, 10)),
    ])


def flat_FrostLock():
    """an Advent door not open yet ("frosted shut"): an ice-blue padlock with snow heaped on its body and a white
    snowflake where the keyhole would be"""
    shackle, body = _lock_masks()
    snow = _smooth(_mask(lambda d: (d.ellipse((180, 380, 420, 520), fill=255), d.ellipse((360, 360, 640, 515), fill=255),
                                     d.ellipse((580, 385, 845, 520), fill=255), d.rectangle((215, 445, 810, 505), fill=255))), 8)
    def flake(d):
        cx, cy = 512, 700
        for i in range(6):
            a = math.radians(i * 60 + 90)
            tip = (cx + math.cos(a) * 150, cy + math.sin(a) * 150)
            d.line([(cx, cy), tip], fill=255, width=44)
            bx, by = cx + math.cos(a) * 95, cy + math.sin(a) * 95
            for t in (-1, 1):
                b = a + math.radians(45 * t)
                d.line([(bx, by), (bx + math.cos(b) * 60, by + math.sin(b) * 60)], fill=255, width=32)
        d.ellipse((cx - 40, cy - 40, cx + 40, cy + 40), fill=255)
    return chunky_parts('FrostLock', [
        (shackle, (235, 250, 255), (140, 200, 235), (60, 110, 160)),
        (body, (175, 235, 255), (60, 160, 230), (25, 80, 150)),
        (snow, (255, 255, 255), (215, 235, 250), (120, 150, 190)),
        (_smooth(_mask(flake), 3), (255, 255, 255), (220, 240, 255), (120, 150, 190)),
    ])


def flat_Megaphone():
    """an admin's announcement: a red and white megaphone pointing right, a handle under it and two gold sound waves"""
    horn = _smooth(_mask(lambda d: d.polygon([(250, 420), (640, 230), (640, 790), (250, 600)], fill=255)))
    back = _smooth(_mask(lambda d: d.rounded_rectangle((130, 405, 290, 615), radius=50, fill=255)), 6)
    rim = _smooth(_mask(lambda d: d.ellipse((585, 215, 715, 805), fill=255)), 6)
    handle = _smooth(_mask(lambda d: d.polygon([(330, 560), (430, 560), (405, 790), (325, 790)], fill=255)), 8)
    def waves(d):
        for r in (110, 215):
            d.arc((700 - r, 510 - r, 700 + r, 510 + r), -45, 45, fill=255, width=58)
    return chunky_parts('Megaphone', [
        (_smooth(_mask(waves), 8), (255, 240, 130), (255, 170, 30), (150, 85, 10)),
        (handle, (90, 100, 130), (50, 58, 85), (25, 30, 50)),
        (back, (240, 246, 255), (160, 180, 210), (80, 96, 130)),
        (horn, (255, 120, 112), (214, 28, 44), (132, 14, 30)),
        (rim, (255, 255, 255), (200, 218, 240), (104, 134, 176)),
    ])


def flat_Bin():
    """Pets' "Delete all below": a red bin with a lid and handle, three grooves down its front"""
    body = _smooth(_mask(lambda d: d.polygon([(235, 330), (790, 330), (730, 905), (295, 905)], fill=255)), 14)
    grooves = _mask(lambda d: [d.rounded_rectangle((x - 26, 420, x + 26, 810), radius=26, fill=255) for x in (390, 512, 634)])
    body = ImageChops.subtract(body, _smooth(grooves, 3))
    lid = _smooth(_mask(lambda d: (d.rounded_rectangle((165, 225, 860, 345), radius=45, fill=255),
                                  d.rounded_rectangle((395, 120, 630, 255), radius=45, fill=255))), 6)
    lid = ImageChops.subtract(lid, _smooth(_mask(lambda d: d.rounded_rectangle((455, 165, 570, 230), radius=20, fill=255)), 3))
    return chunky_parts('Bin', [
        (body, (255, 120, 112), (214, 28, 44), (132, 14, 30)),
        (lid, (255, 140, 130), (225, 50, 60), (132, 14, 30)),
    ])


UI_FLAT = {'Padlock': flat_Padlock, 'FrostLock': flat_FrostLock, 'Megaphone': flat_Megaphone, 'Bin': flat_Bin,
           'DailyTwinblade': flat_DailyTwinblade, 'Sunburst': flat_Sunburst, 'Tick': flat_Tick, 'ArrowRight': flat_ArrowRight, 'Friends': flat_Friends,
           'Invite': flat_Invite, 'Calendar': flat_Calendar, 'Daily': flat_Daily, 'Rebirth': flat_Rebirth, 'Settings': flat_Settings,
           'Music': flat_Music, 'Sound': flat_Sound, 'Effects': flat_Effects, 'AutoEquip': flat_AutoEquip, 'DayNight': flat_DayNight,
           'SantaHat': flat_SantaHat}


def card_tile(colour, size):
    """a rounded colour card like the game's menu buttons: lighter top, darker bottom, a dark rim"""
    big = size * 4
    m = Image.new('L', (big, big), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, big - 1, big - 1), radius=big * 0.22, fill=255)
    top = tuple(min(255, int(c * 1.15 + 20)) for c in colour)
    bottom = tuple(int(c * 0.78) for c in colour)
    tile = Image.new('RGBA', (big, big), INK + (255,))
    inner = Image.new('L', (big, big), 0)
    pad = max(6, big // 26)
    ImageDraw.Draw(inner).rounded_rectangle((pad, pad, big - 1 - pad, big - 1 - pad), radius=big * 0.2, fill=255)
    tile.paste(gradient((big, big), top, bottom), (0, 0), inner)
    tile.putalpha(m)
    return tile.resize((size, size), Image.LANCZOS)


def ui_contact_sheet():
    cols, cell, row = 6, 300, 166
    rows = math.ceil(len(UI_ORDER) / cols)
    W = cols * cell + 30
    H = 80 + rows * row + 10
    sheet = Image.new('RGB', (W, H), (26, 30, 48))
    d = ImageDraw.Draw(sheet)
    f_title = ImageFont.truetype(LABEL_FONT, 30)
    f_lab = ImageFont.truetype(LABEL_FONT, 18)
    d.text((18, 22), 'Rescue Pets From the Ice - UI icons (each at 96 px and 48 px on its card)', font=f_title, fill=(235, 242, 255))
    for i, key in enumerate(UI_ORDER):
        path = os.path.join(OUT_UI, key + '.png')
        if not os.path.exists(path):
            continue
        icon = Image.open(path).convert('RGBA')
        colour = CARDS[UI_SPECS[key]['card']]
        x = 18 + (i % cols) * cell
        y = 80 + (i // cols) * row
        for size, ox, oy in ((96, 0, 0), (48, 116, 48)):
            card = card_tile(colour, int(size * 1.2))
            card.alpha_composite(icon.resize((size, size), Image.LANCZOS), (int(size * 0.1), int(size * 0.1)))
            sheet.paste(card, (x + ox, y + oy), card)
        checker = Image.new('RGBA', (100, 100), (200, 200, 200, 255))
        cd = ImageDraw.Draw(checker)
        for cy in range(0, 100, 10):
            for cx in range(0, 100, 10):
                if (cx + cy) // 10 % 2:
                    cd.rectangle((cx, cy, cx + 9, cy + 9), fill=(160, 160, 160, 255))
        checker.alpha_composite(icon.resize((100, 100), Image.LANCZOS))
        sheet.paste(checker.convert('RGB'), (x + 178, y + 16))
        d.text((x, y + 124 + 8), key, font=f_lab, fill=(235, 242, 255))
    path = os.path.join(OUT_UI, 'contact_sheet.png')
    sheet.save(path, optimize=True)
    return path


# ------------------------------------------------------------------ Blender

def blender_exe():
    exe = os.environ.get('BLENDER_EXE')
    if exe:
        return exe
    found = sorted(glob.glob(r'C:\Program Files\Blender Foundation\*\blender.exe'))
    if not found:
        raise SystemExit('Blender not found: set BLENDER_EXE')
    return found[-1]


def run_blender(args):
    r = subprocess.run([blender_exe(), '-b', '--factory-startup', '--python', os.path.join(HERE, 'render_icons.py'), '--'] + args,
                       capture_output=True, text=True, encoding='utf8', errors='replace')
    text = r.stdout + r.stderr
    if 'Traceback' in text or r.returncode != 0:
        print(text[-3000:])
        raise SystemExit('Blender failed: ' + ' '.join(args))
    return text


def render(work, names, jobs, mode='render'):
    if not os.path.exists(os.path.join(work, 'picks.blend')):
        print('building the ice picks ...')
        run_blender(['picks', work])
    if any(n.startswith('Tool') for n in names) and (not os.path.exists(os.path.join(work, 'tools.blend')) or '--fresh-tools' in sys.argv):
        print('building the tools ...')
        run_blender(['tools', work])
    def one(n):
        run_blender([mode, work, n])
        print('rendered', n)
    with ThreadPoolExecutor(jobs) as pool:
        list(pool.map(one, names))


if __name__ == '__main__':
    args = sys.argv[1:]
    work = os.path.join(tempfile.gettempdir(), 'rpfi_icons_work')
    jobs = 3
    if '--work' in args:
        i = args.index('--work')
        work = os.path.abspath(args[i + 1])
        del args[i:i + 2]
    if '--jobs' in args:
        i = args.index('--jobs')
        jobs = int(args[i + 1])
        del args[i:i + 2]
    flags = {a for a in args if a.startswith('--')}
    if '--ui' in flags:          # the UI icons: store-assets/ui-icons/
        names = [a for a in args if not a.startswith('--')] or UI_ORDER
        for n in names:
            if n not in UI_SPECS:
                raise SystemExit('unknown UI icon: %s (known: %s)' % (n, ', '.join(UI_ORDER)))
        if '--sheet-only' not in flags:
            blender_names = [n for n in names if n not in UI_FLAT]     # the 2D-only ones are drawn here, not rendered
            if '--render' in flags and blender_names:
                render(work, blender_names, jobs, 'ui')
            for n in names:
                print('composed', UI_FLAT[n]() if n in UI_FLAT else compose_ui(work, n))
        print('sheet', ui_contact_sheet())
        raise SystemExit(0)
    names = [a for a in args if not a.startswith('--')] or ORDER
    for n in names:
        if n not in SPECS:
            raise SystemExit('unknown icon: %s (known: %s)' % (n, ', '.join(ORDER)))
    if '--sheet-only' not in flags:
        if '--render' in flags:
            render(work, names, jobs)
        for n in names:
            print('composed', compose(work, n))
    print('sheet', contact_sheet())
