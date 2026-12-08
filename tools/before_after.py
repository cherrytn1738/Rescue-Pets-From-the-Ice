"""before_after.py - a side-by-side sheet of a screen's before and after pictures (the UI redesign's BEFORE_AFTER.png).

    python tools/before_after.py OUT.png --before DIR --after DIR [--sizes desktop,844x390,667x375] NAME [NAME ...]

Each NAME is a picture's name as tools/visual_review.py saves it (ui/<NAME>.jpg, ui/<NAME>_844x390.jpg, ...: DIR is
the folder holding ui/); NAME@desktop,844x390 takes that name at those sizes only. One row per name and size found in both folders: a label, the before on the left, the after on
the right, each scaled to --width. Saved with 256 colours, so a long sheet stays a few MB.

    python tools/before_after.py --index OUT.png SHEET [SHEET ...]

The index: one row per screen, its first before/after row cut from each screen's sheet (SHEET is "Label=path").
"""
import argparse
import os
import sys

from PIL import Image, ImageDraw, ImageFont

BG = (18, 30, 52)
INK = (235, 244, 255)
MUTED = (160, 182, 214)
GAP = 16
LABEL = 40


def font(size):
    for name in ("C:/Windows/Fonts/segoeuib.ttf", "C:/Windows/Fonts/arialbd.ttf"):
        if os.path.exists(name):
            return ImageFont.truetype(name, size)
    return ImageFont.load_default()


def file_for(folder, name, size):
    suffix = "" if size == "desktop" else f"_{size}"
    path = os.path.join(folder, "ui", f"{name}{suffix}.jpg")
    return path if os.path.exists(path) else None


def fit(path, width):
    image = Image.open(path).convert("RGB")
    return image.resize((width, round(image.height * width / image.width)), Image.LANCZOS)


def sheet(out, before, after, names, sizes, width, title):
    rows = []
    for entry in names:
        name, _, only = entry.partition("@")  # ("hud@desktop": that name at those sizes only, comma separated)
        for size in (only.split(",") if only else sizes):
            b, a = file_for(before, name, size), file_for(after, name, size)
            if b and a:
                rows.append((f"{name}  ·  {'1920x1080' if size == 'desktop' else size}", fit(b, width), fit(a, width)))
            elif a or b:
                print(f"  only {'after' if a else 'before'}: {name} {size}")
    if not rows:
        sys.exit("no picture found in both folders")
    head = 70
    height = head + sum(LABEL + max(b.height, a.height) + GAP for _, b, a in rows) + GAP
    canvas = Image.new("RGB", (width * 2 + GAP * 3, height), BG)
    draw = ImageDraw.Draw(canvas)
    big, small = font(30), font(22)
    draw.text((GAP, 18), title, font=big, fill=INK)
    draw.text((GAP + width + GAP, 24), "BEFORE (left) · AFTER (right)", font=small, fill=MUTED)
    y = head
    for label, b, a in rows:
        draw.text((GAP, y + 8), label, font=small, fill=INK)
        y += LABEL
        canvas.paste(b, (GAP, y))
        canvas.paste(a, (GAP * 2 + width, y))
        y += max(b.height, a.height) + GAP
    canvas.quantize(256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).save(out, optimize=True)
    print(f"{out}: {len(rows)} rows, {canvas.width}x{canvas.height}, {os.path.getsize(out) / 1e6:.1f} MB")


def index(out, sheets, width):
    rows = []
    for item in sheets:
        label, path = item.split("=", 1)
        image = Image.open(path).convert("RGB")
        # the sheet's first row: under its 70 px heading and the first row's label, both halves
        top = 70 + LABEL
        first_bottom = top
        # find the row's end: the first fully dark line under it
        pixels = image.load()
        for yy in range(top + 20, image.height):
            if all(pixels[x, yy] == BG for x in range(0, image.width, 37)):
                first_bottom = yy
                break
        crop = image.crop((0, top, image.width, first_bottom))
        scale = width * 2 / crop.width
        rows.append((label, crop.resize((round(crop.width * scale), round(crop.height * scale)), Image.LANCZOS)))
    head = 70
    height = head + sum(LABEL + row.height + GAP for _, row in rows) + GAP
    canvas = Image.new("RGB", (width * 2 + GAP * 2, height), BG)
    draw = ImageDraw.Draw(canvas)
    draw.text((GAP, 18), "UI redesign: every screen, before (left) and after (right)", font=font(30), fill=INK)
    y = head
    for label, row in rows:
        draw.text((GAP, y + 8), label, font=font(24), fill=INK)
        y += LABEL
        canvas.paste(row, (GAP, y))
        y += row.height + GAP
    canvas.quantize(256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).save(out, optimize=True)
    print(f"{out}: {len(rows)} screens, {canvas.width}x{canvas.height}, {os.path.getsize(out) / 1e6:.1f} MB")


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("out")
    parser.add_argument("names", nargs="+")
    parser.add_argument("--before")
    parser.add_argument("--after")
    parser.add_argument("--sizes", default="desktop,844x390,667x375")
    parser.add_argument("--width", type=int, default=860)
    parser.add_argument("--title", default="")
    parser.add_argument("--index", action="store_true", help="make the index from screens' sheets (names: Label=path)")
    args = parser.parse_args()
    if args.index:
        index(args.out, args.names, args.width)
    else:
        sheet(args.out, args.before, args.after, args.names, args.sizes.split(","), args.width,
              args.title or os.path.basename(os.path.dirname(os.path.abspath(args.out))))


if __name__ == "__main__":
    main()
