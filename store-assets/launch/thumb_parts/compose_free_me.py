"""compose_free_me.py - the "Free me!" store thumbnail from its Blender render.

    python store-assets/launch/thumb_parts/compose_free_me.py

Reads store-assets/launch/thumb_parts/free_me_raw.png (1920x1080, rendered by stage_free_me.py in Blender) and writes:
  store-assets/launch/thumb_free_me.png          the thumbnail: a light grade (a touch more saturation and contrast, a
                                                 soft vignette at the corners), under 3 MB
  store-assets/launch/thumb_free_me_preview.png  the size of a phone's game tile (400x225), to check it still reads
  store-assets/launch/thumb_free_me_sheet.png    the new thumbnail beside thumb_odds_titan.png and thumb_tiers.png,
                                                 full size above, the phone-tile size below
"""
import os, sys

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
LAUNCH = os.path.dirname(HERE)
RAW = os.path.join(HERE, "free_me_raw.png")
OUT = os.path.join(LAUNCH, "thumb_free_me.png")
PREVIEW = os.path.join(LAUNCH, "thumb_free_me_preview.png")
SHEET = os.path.join(LAUNCH, "thumb_free_me_sheet.png")
OTHERS = [("thumb_odds_titan", os.path.join(LAUNCH, "thumb_odds_titan.png")), ("thumb_tiers", os.path.join(LAUNCH, "thumb_tiers.png"))]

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


def main():
    if not os.path.exists(RAW):
        sys.exit(f"missing {RAW}: render stage_free_me.py with QUICK = False first")
    image = Image.open(RAW).convert("RGB")
    assert image.size == (1920, 1080), image.size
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

    pictures = [("thumb_free_me (new)", image)] + [(name, Image.open(path).convert("RGB")) for name, path in OTHERS]
    big_w, gap, label_h = 640, 24, 40
    big_h = big_w * 9 // 16
    small_h = PREVIEW_SIZE[1]
    width = gap + len(pictures) * (big_w + gap)
    height = gap + label_h + big_h + gap + label_h + small_h + gap
    sheet = Image.new("RGB", (width, height), (22, 30, 44))
    draw = ImageDraw.Draw(sheet)
    label = font(24)
    for i, (name, picture) in enumerate(pictures):
        x = gap + i * (big_w + gap)
        draw.text((x, gap), name, fill=(235, 242, 255), font=label)
        sheet.paste(picture.resize((big_w, big_h), Image.LANCZOS), (x, gap + label_h))
        y = gap + label_h + big_h + gap
        draw.text((x, y), "phone tile, 400 px", fill=(170, 185, 210), font=label)
        sheet.paste(picture.resize(PREVIEW_SIZE, Image.LANCZOS), (x, y + label_h))
    sheet.save(SHEET, optimize=True)
    print(f"{SHEET}: {width}x{height}")


if __name__ == "__main__":
    main()
