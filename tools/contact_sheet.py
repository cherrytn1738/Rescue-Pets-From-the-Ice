"""contact_sheet.py - many review pictures on one sheet, each with its name under it, to check a lot at a glance.

    python tools/contact_sheet.py OUT.png PICTURE... [--columns 6] [--width 480] [--title "..."]
    python tools/contact_sheet.py store-assets/visual-review/FINAL_REVIEW.png store-assets/visual-review/ui/*.jpg

A picture's label is its file name without the extension (or "label=path" to name it yourself). Pictures keep their
shape (each cell is --width wide, as tall as the picture needs); a row is as tall as its tallest picture. A missing
picture leaves a grey cell with its name, so a sheet never silently skips one.
"""
import argparse, os, sys

from PIL import Image, ImageDraw, ImageFont

BACKGROUND = (22, 30, 44)
LABEL = (235, 242, 255)
MISSING = (70, 70, 80)


def font(size):
    for name in ("arialbd.ttf", "arial.ttf", "DejaVuSans-Bold.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default()


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("out")
    parser.add_argument("pictures", nargs="+")
    parser.add_argument("--columns", type=int, default=6)
    parser.add_argument("--width", type=int, default=480, help="each picture's width on the sheet")
    parser.add_argument("--title", default="")
    args = parser.parse_args()

    label_font, title_font = font(max(12, args.width // 26)), font(max(20, args.width // 12))
    label_height = label_font.size + 10
    cells = []
    for item in args.pictures:
        label, path = (item.split("=", 1) if "=" in item and not os.path.exists(item) else (None, item))
        label = label or os.path.splitext(os.path.basename(path))[0]
        if os.path.exists(path):
            image = Image.open(path).convert("RGB")
            image = image.resize((args.width, max(1, round(image.height * args.width / image.width))), Image.LANCZOS)
        else:
            image = Image.new("RGB", (args.width, args.width * 9 // 16), MISSING)
            label += " (missing)"
        cells.append((label, image))

    gap = 8
    rows = [cells[i:i + args.columns] for i in range(0, len(cells), args.columns)]
    row_heights = [max(image.height for _, image in row) + label_height for row in rows]
    title_height = title_font.size + 20 if args.title else 0
    width = args.columns * args.width + (args.columns + 1) * gap
    height = title_height + sum(row_heights) + (len(rows) + 1) * gap
    sheet = Image.new("RGB", (width, height), BACKGROUND)
    draw = ImageDraw.Draw(sheet)
    if args.title:
        draw.text((gap * 2, 10), args.title, fill=LABEL, font=title_font)
    y = title_height + gap
    for row, row_height in zip(rows, row_heights):
        x = gap
        for label, image in row:
            sheet.paste(image, (x, y))
            draw.text((x + 4, y + image.height + 3), label, fill=LABEL, font=label_font)
            x += args.width + gap
        y += row_height + gap
    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    if args.out.lower().endswith((".jpg", ".jpeg")):
        sheet.save(args.out, "JPEG", quality=88)
    else:
        sheet.save(args.out, optimize=True)
    print(f"{args.out}: {len(cells)} pictures, {width}x{height}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
