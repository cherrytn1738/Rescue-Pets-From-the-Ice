"""compose_free_me.py - the "Free me!" store thumbnail from its Blender render.

    python store-assets/launch/thumb_parts/compose_free_me.py
    python store-assets/launch/thumb_parts/compose_free_me.py --sheet   (the sheet again from the saved thumbnail)

Reads store-assets/launch/thumb_parts/free_me_raw.png (1920x1080, rendered by stage_free_me.py in Blender), lays the
avatar over its left edge (free_me_avatar_colour.png and free_me_avatar_alpha.png, shot in Studio by
stage_free_me_avatar.py: AVATAR_SCALE times his size there, the point where his hammer meets the ice put on the strike
the render marks, free_me_strike.json: the chipped dent at the block's lower-left front corner) and writes:
  store-assets/launch/thumb_free_me.png          the thumbnail: a light grade (a touch more saturation and contrast, a
                                                 soft vignette at the corners), under 3 MB
  store-assets/launch/thumb_free_me_preview.png  the size of a phone's game tile (400x225), to check it still reads
  store-assets/launch/thumb_free_me_sheet.png    the earlier passes (thumb_free_me_v1.png, thumb_free_me_v2.png), this
                                                 one, the AI versions (thumb_free_me_ai.png, thumb_odds_titan_ai.png, thumb_scrappy_to_tower_ai.png,
                                                 thumb_tiers.png: upscale_ai.py) side by side, next to
                                                 thumb_odds_titan.png, thumb_tiers_v1.png and thumb_scrappy_to_tower.png
                                                 (compose_scrappy_to_tower.py), full size above, the phone-tile size below
"""
import json, os, sys

import numpy as np

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
LAUNCH = os.path.dirname(HERE)
SHEET_ONLY = "--sheet" in sys.argv[1:]
RAW = next((a for a in sys.argv[1:] if a != "--sheet"), None) or os.path.join(HERE, "free_me_raw.png")
AVATAR = os.path.join(HERE, "free_me_avatar_colour.png"), os.path.join(HERE, "free_me_avatar_alpha.png")
AVATAR_INFO = os.path.join(HERE, "free_me_avatar.json")  # (where his hammer's head landed in the Studio shot)
STRIKE = os.path.join(HERE, "free_me_strike.json")  # (where the strike landed in the render)
AVATAR_SCALE = 1.8
CLEAN_EDGE = (0.2, 0.7)  # his matte's soft edge tightened to this alpha range (left of the hammer's head only: a faint warm
                         # glow from the Studio lights hung round his hair and hands; the comet tail keeps its soft glow)
OUT = os.path.join(LAUNCH, "thumb_free_me.png")
PREVIEW = os.path.join(LAUNCH, "thumb_free_me_preview.png")
SHEET = os.path.join(LAUNCH, "thumb_free_me_sheet.png")
EARLIER = [("thumb_free_me_v1", os.path.join(LAUNCH, "thumb_free_me_v1.png")),
           ("thumb_free_me_v2", os.path.join(LAUNCH, "thumb_free_me_v2.png"))]
AFTER = [("thumb_free_me_ai", os.path.join(LAUNCH, "thumb_free_me_ai.png")),
         ("thumb_odds_titan_ai", os.path.join(LAUNCH, "thumb_odds_titan_ai.png")),
         ("thumb_scrappy_to_tower_ai", os.path.join(LAUNCH, "thumb_scrappy_to_tower_ai.png")),
         ("thumb_tiers (AI, v2)", os.path.join(LAUNCH, "thumb_tiers.png"))]
OTHERS = [("thumb_odds_titan", os.path.join(LAUNCH, "thumb_odds_titan.png")), ("thumb_tiers_v1", os.path.join(LAUNCH, "thumb_tiers_v1.png")),
          ("thumb_scrappy_to_tower", os.path.join(LAUNCH, "thumb_scrappy_to_tower.png"))]

SATURATION, CONTRAST = 1.12, 1.05
VIGNETTE = 0.16          # how much the far corners darken
MAX_BYTES = 3 * 1024 * 1024
PREVIEW_SIZE = (400, 225)


def font(size):
    for name in ("arialbd.ttf", "arial.ttf", "DejaVuSans-Bold.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default()


def vignette(size, amount):
    w, h = size
    small = Image.new("L", (64, 36))
    for y in range(36):
        for x in range(64):
            dx, dy = (x - 31.5) / 31.5, (y - 17.5) / 17.5
            d = min(1.0, (dx * dx + dy * dy) / 2) ** 1.5
            small.putpixel((x, y), int(255 * (1 - amount * d)))
    return small.resize(size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(20))


def add_avatar(image):
    """The avatar over the render: the colour shot on black is the avatar times its alpha, so it is added over the
    picture darkened by his alpha."""
    colour, alpha = Image.open(AVATAR[0]).convert("RGB"), Image.open(AVATAR[1]).convert("L")
    info = json.load(open(AVATAR_INFO, encoding="utf-8"))
    size = (round(colour.width * AVATAR_SCALE), round(colour.height * AVATAR_SCALE))
    colour, alpha = colour.resize(size, Image.LANCZOS), alpha.resize(size, Image.LANCZOS)
    hx, hy = info["strike"]
    tx, ty = json.load(open(STRIKE, encoding="utf-8"))["strike"]
    at = (round(tx - hx * AVATAR_SCALE), round(ty - hy * AVATAR_SCALE))
    # the edge: the colour is premultiplied (shot on black), so tightening alpha scales the colour with it
    a0 = np.asarray(alpha).astype(np.float32) / 255
    tight = np.clip((a0 - CLEAN_EDGE[0]) / (CLEAN_EDGE[1] - CLEAN_EDGE[0]), 0, 1)
    head_x = round(info["headMid"][0] * AVATAR_SCALE)
    tight[:, head_x:] = a0[:, head_x:]
    rgb = np.asarray(colour).astype(np.float32) * (tight / np.maximum(a0, 1e-3))[..., None]
    colour = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8))
    alpha = Image.fromarray((tight * 255 + 0.5).astype(np.uint8))
    layer_c, layer_a = Image.new("RGB", image.size), Image.new("L", image.size)
    layer_c.paste(colour, at)
    layer_a.paste(alpha, at)
    base = np.asarray(image).astype(np.float32)
    c = np.asarray(layer_c).astype(np.float32)
    a = np.asarray(layer_a).astype(np.float32)[..., None] / 255
    out = np.clip(base * (1 - a) + c, 0, 255)
    return Image.fromarray(out.astype(np.uint8))


def main():
    if SHEET_ONLY:
        return sheet(Image.open(OUT).convert("RGB"))
    if not os.path.exists(RAW):
        sys.exit(f"missing {RAW}: render stage_free_me.py with QUICK = False first")
    image = Image.open(RAW).convert("RGB")
    if image.size != (1920, 1080):  # (a quick render, for trying the layout)
        image = image.resize((1920, 1080), Image.LANCZOS)
    image = add_avatar(image)
    image = ImageEnhance.Color(image).enhance(SATURATION)
    image = ImageEnhance.Contrast(image).enhance(CONTRAST)
    image = Image.composite(image, Image.new("RGB", image.size, (0, 0, 0)), vignette(image.size, VIGNETTE))
    image.save(OUT, optimize=True)
    size = os.path.getsize(OUT)
    if size > MAX_BYTES:  # (a smooth render compresses well; never seen, but keep the store's limit)
        image.quantize(256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.FLOYDSTEINBERG).convert("RGB").save(OUT, optimize=True)
        size = os.path.getsize(OUT)
    print(f"{OUT}: {image.size[0]}x{image.size[1]}, {size / 1024 / 1024:.2f} MB")
    assert size <= MAX_BYTES

    preview = image.resize(PREVIEW_SIZE, Image.LANCZOS)
    preview.save(PREVIEW, optimize=True)
    print(f"{PREVIEW}: {PREVIEW_SIZE[0]}x{PREVIEW_SIZE[1]}")
    sheet(image)


def sheet(image):
    load = lambda entries: [(name, Image.open(path).convert("RGB")) for name, path in entries if os.path.exists(path)]
    pictures = load(EARLIER) + [("thumb_free_me (v3)", image)] + load(AFTER) + load(OTHERS)
    big_w, gap, label_h = 640, 24, 40
    big_h = big_w * 9 // 16
    small_h = PREVIEW_SIZE[1]
    width = gap + len(pictures) * (big_w + gap)
    height = gap + label_h + big_h + gap + label_h + small_h + gap
    out = Image.new("RGB", (width, height), (22, 30, 44))
    draw = ImageDraw.Draw(out)
    label = font(24)
    for i, (name, picture) in enumerate(pictures):
        x = gap + i * (big_w + gap)
        draw.text((x, gap), name, fill=(235, 242, 255), font=label)
        out.paste(picture.resize((big_w, big_h), Image.LANCZOS), (x, gap + label_h))
        y = gap + label_h + big_h + gap
        draw.text((x, y), "phone tile, 400 px", fill=(170, 185, 210), font=label)
        out.paste(picture.resize(PREVIEW_SIZE, Image.LANCZOS), (x, y + label_h))
    out.save(SHEET, optimize=True)
    print(f"{SHEET}: {width}x{height}")


if __name__ == "__main__":
    main()
