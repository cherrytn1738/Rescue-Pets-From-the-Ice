"""compose_scrappy_to_tower.py - the "Scrappy to dark tower" store thumbnail: a player's plot before and after, split.

    python store-assets/launch/thumb_parts/compose_scrappy_to_tower.py
    python store-assets/launch/thumb_parts/compose_scrappy_to_tower.py --before B.png --after A.png --out DIR   (a trial)

Reads two captures of the same plot from the same camera (stage_scrappy_to_tower.py; 1920x1080 or larger, scaled down):
  thumb_parts/scrappy_before.png   a brand-new plot: the Scrappy buildings at 1 owned, a Fresh Snow block, their
                                   attacks held at the strike, the avatar with the Wooden Pick
  thumb_parts/scrappy_after.png    the maxed plot: every building at 100 owned (Masterwork dark towers), a Frozen Core
                                   block, four attacks held at the strike, the avatar with the Cosmic Pick
and writes:
  store-assets/launch/thumb_scrappy_to_tower.png           1920x1080, under 3 MB: BEFORE on the left, AFTER on the right, each
                                                           slid to centre its own block in its half,
                                                           split by a diagonal with a glowing gold seam; "1", a big
                                                           chunky gold arrow across the seam and "100" over it (the real
                                                           building counts of tier 1 and tier 5), in the game's rainbow
                                                           Luckiest Guy style with a thick dark outline. The right side is
                                                           graded brighter (shadows lifted, colours kept apart), the left a little flat and
                                                           cool, so the eye goes right. Nothing in the bottom 10%.
  store-assets/launch/thumb_scrappy_to_tower_preview.png   the size of a phone's game tile (400x225)
Then run compose_free_me.py --sheet to put it on thumb_free_me_sheet.png beside the others.
"""
import argparse, glob, math, os, random

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
LAUNCH = os.path.dirname(HERE)
W, H = 1920, 1080
NAME = "thumb_scrappy_to_tower"
MAX_BYTES = 3 * 1024 * 1024
PREVIEW_SIZE = (400, 225)

FONT = (glob.glob(os.path.join(os.environ.get("LOCALAPPDATA", ""), "Roblox", "Versions", "*", "content", "fonts", "LuckiestGuy-Regular.ttf"))
        or [r"C:\Windows\Fonts\seguibl.ttf"])[0]
RAINBOW = [(255, 70, 90), (255, 160, 40), (255, 235, 60), (90, 230, 90), (60, 200, 255), (110, 110, 255), (210, 90, 255)]
OUTLINE = (20, 24, 52)  # (compose.py's: the game's dark outline)

# The split: the seam runs from (SEAM_TOP x share, top) to (SEAM_BOTTOM x share, bottom), a "/" between the two blocks.
# Both captures share one camera, the block in the middle of each; each is slid sideways by SHIFT px (the BEFORE left, the
# AFTER right), so each half is framed on its own whole block: the Fresh Snow block in the middle of the left half, the
# Frozen Core in the middle of the right, with the crane's ball (on the block's east face) on the AFTER side.
SEAM_TOP, SEAM_BOTTOM = 0.56, 0.45
SHIFT = 330
SEAM_GOLD, SEAM_CORE = (255, 196, 54), (255, 248, 214)
TITLE_Y = 40            # px: the top of the title's letters (the sky above the block)
LETTER_SIZE = 230       # px: Luckiest Guy's size for "1" and "100"
ARROW = (380, 220)      # px: the arrow's length and its head's height
ARROW_GAP = 26          # px between the arrow and each number
BOTTOM_CLEAR = 0.10     # the bottom share kept free of anything added


def seam_x(y):
    return W * (SEAM_TOP + (SEAM_BOTTOM - SEAM_TOP) * y / H)


def load(path):
    image = Image.open(path).convert("RGB")
    if image.size != (W, H):
        image = image.resize((W, H), Image.LANCZOS)
    return image


def bloom(image, threshold, strength, radius):
    # (only coloured light blooms, the towers' glow, the fire, the beams: white snow and sky are left alone)
    a = np.asarray(image).astype(np.float32) / 255
    top, low = a.max(axis=2, keepdims=True), a.min(axis=2, keepdims=True)
    saturation = np.clip((top - low) / np.maximum(top, 1e-3) * 2.2, 0, 1)
    bright = np.clip((top - threshold) / (1 - threshold), 0, 1) * saturation * a
    glow = Image.fromarray((bright * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(radius))
    glow = glow.point(lambda v: min(255, int(v * strength)))
    return ImageChops.screen(image, glow)


def grade_before(image):
    # a brand-new plot: a touch flat, cool and dim beside the maxed one
    image = ImageEnhance.Color(image).enhance(0.82)
    image = ImageEnhance.Brightness(image).enhance(0.93)
    image = ImageEnhance.Contrast(image).enhance(0.96)
    cool = Image.new("RGB", (W, H), (150, 185, 235))
    return Image.blend(image, ImageChops.multiply(image, cool), 0.10)


def lift(image, amount):
    # the shadows raised (the dark towers' stone), the highlights left alone: brighter without washing the colours together
    a = np.asarray(image).astype(np.float32) / 255
    a = a + amount * (1 - a) * (1 - a)
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def grade_after(image):
    # the maxed plot: brighter than the left, its colours kept apart (the fire's red, the lava's yellow, the beam's purple,
    # the towers' cyan), with only a light bloom on the coloured light
    image = lift(image, 0.16)
    image = ImageEnhance.Color(image).enhance(1.08)
    image = ImageEnhance.Brightness(image).enhance(1.06)
    return bloom(image, 0.72, 0.8, 10)


def slide(image, dx):
    # the capture moved dx px sideways (the uncovered strip lies beyond the seam, under the other side)
    out = Image.new("RGB", (W, H), 0)
    out.paste(image, (dx, 0))
    return out


def split(before, after):
    mask = Image.new("L", (W * 2, H * 2), 0)  # (drawn at twice the size for a clean anti-aliased edge)
    ImageDraw.Draw(mask).polygon([(seam_x(0) * 2, 0), (W * 2, 0), (W * 2, H * 2), (seam_x(H) * 2, H * 2)], fill=255)
    mask = mask.resize((W, H), Image.LANCZOS)
    return Image.composite(after, before, mask)


def seam(image):
    # a glowing gold seam: a wide soft glow, a tighter one and a bright core, added as light
    def line(width):
        layer = Image.new("L", (W, H), 0)
        ImageDraw.Draw(layer).line([(seam_x(-20), -20), (seam_x(H + 20), H + 20)], fill=255, width=width)
        return layer

    out = image.convert("RGB")
    for width, blur, colour, gain in ((46, 50, SEAM_GOLD, 1.3), (18, 12, SEAM_GOLD, 1.6), (8, 1.2, SEAM_CORE, 1.0)):
        light = line(width).filter(ImageFilter.GaussianBlur(blur)).point(lambda v: min(255, int(v * gain)))
        out = ImageChops.screen(out, Image.composite(Image.new("RGB", (W, H), colour), Image.new("RGB", (W, H), 0), light))
    # sparkles along it (four-pointed stars), none in the bottom 10%
    rnd = random.Random(5)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    for _ in range(9):
        y = rnd.uniform(0.32, 1 - BOTTOM_CLEAR - 0.04) * H
        x = seam_x(y) + rnd.uniform(-14, 14)
        r = rnd.uniform(9, 22)
        t = r * 0.22
        draw.polygon([(x, y - r), (x + t, y - t), (x + r, y), (x + t, y + t), (x, y + r), (x - t, y + t), (x - r, y), (x - t, y - t)],
                     fill=(255, 250, 225, 255))
    glow = layer.filter(ImageFilter.GaussianBlur(6))
    out = out.convert("RGBA")
    out.alpha_composite(glow)
    out.alpha_composite(layer)
    return out


def arrow_points(x, y, length, head_h):
    # a chunky arrow pointing right, its middle at (x, y): a thick shaft and a big head
    shaft_h, head_l = head_h * 0.48, length * 0.46
    x0, x1, x2 = x - length / 2, x + length / 2 - head_l, x + length / 2
    return [(x0, y - shaft_h / 2), (x1, y - shaft_h / 2), (x1, y - head_h / 2), (x2, y), (x1, y + head_h / 2),
            (x1, y + shaft_h / 2), (x0, y + shaft_h / 2)]


def gradient(size, stops, axis):
    w, h = size
    n = w if axis == "x" else h
    t = np.linspace(0, len(stops) - 1, n)
    out = np.zeros((h, w, 3), np.float32)
    for ch in range(3):
        values = np.interp(t, range(len(stops)), [c[ch] for c in stops])
        out[..., ch] = values[None, :] if axis == "x" else values[:, None]
    return out


def title(image):
    """ "1", the gold arrow on the seam, "100": the group centred so the arrow's middle sits on the seam."""
    font = ImageFont.truetype(FONT, LETTER_SIZE)
    stroke = max(10, LETTER_SIZE // 10)
    one, hundred = "1", "100"
    w_one, w_hundred = font.getlength(one), font.getlength(hundred)
    ascent, descent = font.getmetrics()
    box_one, box_hundred = font.getbbox(one), font.getbbox(hundred)
    letters_top, letters_bottom = min(box_one[1], box_hundred[1]), max(box_one[3], box_hundred[3])
    letter_h = letters_bottom - letters_top
    mid_y = TITLE_Y + stroke + letter_h / 2
    arrow_x = seam_x(mid_y)
    length, head_h = ARROW
    x_one = arrow_x - length / 2 - ARROW_GAP - w_one
    x_hundred = arrow_x + length / 2 + ARROW_GAP
    text_y = TITLE_Y + stroke - letters_top  # (the draw origin, so the letters' tops land at TITLE_Y + stroke)
    pad = 60
    left, right = int(x_one - stroke - pad), int(x_hundred + w_hundred + stroke + pad)
    top, bottom = 0, int(TITLE_Y + letter_h + 2 * stroke + pad)
    size = (right - left, bottom - top)

    letters, letters_outline = Image.new("L", size, 0), Image.new("L", size, 0)
    arrow, arrow_outline = Image.new("L", size, 0), Image.new("L", size, 0)
    for text, x in ((one, x_one), (hundred, x_hundred)):
        ImageDraw.Draw(letters_outline).text((x - left, text_y - top), text, font=font, fill=255, stroke_width=stroke, stroke_fill=255)
        ImageDraw.Draw(letters).text((x - left, text_y - top), text, font=font, fill=255)
    points = [(px - left, py - top) for px, py in arrow_points(arrow_x, mid_y, length, head_h)]
    ImageDraw.Draw(arrow).polygon(points, fill=255)
    ad = ImageDraw.Draw(arrow_outline)
    ad.polygon(points, fill=255)
    ad.line(points + [points[0]], fill=255, width=int(stroke * 2.2), joint="curve")
    for px, py in points:  # (round the outline's corners)
        r = stroke * 1.1
        ad.ellipse((px - r, py - r, px + r, py + r), fill=255)
    outline = ImageChops.lighter(letters_outline, arrow_outline)

    # fills: the rainbow across the whole title with a light top for shine; the arrow gold, lit from above
    shine = np.clip(1 - (np.arange(size[1]) - TITLE_Y) / (letter_h * 0.62), 0, 1)[:, None, None] * 0.32
    rainbow = gradient(size, RAINBOW, "x")
    rainbow = rainbow * (1 - shine) + 255 * shine
    gold = gradient(size, [(255, 246, 170)] * 1 + [(255, 214, 70), (255, 150, 24)], "y")
    gy0, gy1 = int(mid_y - head_h / 2 - top), int(mid_y + head_h / 2 - top)
    gold_band = gradient((size[0], max(2, gy1 - gy0)), [(255, 248, 185), (255, 214, 70), (255, 140, 20)], "y")
    gold[gy0:gy1] = gold_band[: max(0, min(gy1, size[1]) - gy0)]

    block = Image.new("RGBA", size, (0, 0, 0, 0))
    block.paste(OUTLINE + (255,), (0, 0), outline)
    block.paste(Image.fromarray(rainbow.astype(np.uint8)), (0, 0), letters)
    block.paste(Image.fromarray(gold.astype(np.uint8)), (0, 0), arrow)
    # a white highlight along the arrow's top edge
    highlight = Image.new("L", size, 0)
    sx0, sx1 = points[0][0] + stroke * 0.6, points[1][0]
    sy = points[0][1] + stroke * 0.55
    ImageDraw.Draw(highlight).rounded_rectangle((sx0, sy, sx1 - stroke * 0.4, sy + head_h * 0.09), radius=head_h * 0.045, fill=200)
    block.paste((255, 255, 255, 255), (0, 0), ImageChops.multiply(highlight, arrow))

    shadow = Image.new("RGBA", size, (0, 0, 0, 0))
    shadow.paste((10, 14, 40, 180), (0, 0), outline.filter(ImageFilter.GaussianBlur(8)))
    halo = Image.new("RGBA", size, (0, 0, 0, 0))  # (a soft gold glow round the arrow, the seam's light)
    halo.paste(SEAM_GOLD + (150,), (0, 0), arrow_outline.filter(ImageFilter.GaussianBlur(26)))
    out = image.copy()
    out.alpha_composite(halo, (left, top))
    out.alpha_composite(shadow, (left + 9, top + 12))
    out.alpha_composite(block, (left, top))
    return out, (left, top, right, bottom)


def vignette(size, strength):
    w, h = size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.sqrt(((xx - w / 2) / (w / 2)) ** 2 + ((yy - h / 2) / (h / 2)) ** 2) / math.sqrt(2)
    return Image.fromarray((255 * (1 - strength * np.clip(d - 0.45, 0, 1) / 0.55)).astype(np.uint8))


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--before", default=os.path.join(HERE, "scrappy_before.png"))
    parser.add_argument("--after", default=os.path.join(HERE, "scrappy_after.png"))
    parser.add_argument("--out", default=LAUNCH)
    args = parser.parse_args()

    image = split(slide(grade_before(load(args.before)), -SHIFT), slide(grade_after(load(args.after)), SHIFT))
    image = Image.composite(image, Image.new("RGB", (W, H), 0), vignette((W, H), 0.22))
    image = seam(image)
    image, box = title(image)
    assert box[3] <= H * (1 - BOTTOM_CLEAR), "the title reaches into the bottom 10%"
    image = image.convert("RGB")

    out = os.path.join(args.out, NAME + ".png")
    image.save(out, optimize=True)
    size = os.path.getsize(out)
    if size > MAX_BYTES:  # (a busy capture can pass 3 MB as a PNG: 256 colours, dithered, is still far under it)
        image.quantize(256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG).convert("RGB").save(out, optimize=True)
        size = os.path.getsize(out)
    print(f"{out}: {W}x{H}, {size / 1024 / 1024:.2f} MB")
    assert size <= MAX_BYTES
    preview = os.path.join(args.out, NAME + "_preview.png")
    image.resize(PREVIEW_SIZE, Image.LANCZOS).save(preview, optimize=True)
    print(f"{preview}: {PREVIEW_SIZE[0]}x{PREVIEW_SIZE[1]}")


if __name__ == "__main__":
    main()
