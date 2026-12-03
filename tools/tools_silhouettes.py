"""tools_silhouettes.py - store-assets/tools/Tools_silhouettes.png: the 18 tools grouped by family, each family's tools
side by side as black silhouettes (left) and in colour (right), all at one scale, so the shapes can be compared.

    python tools/tools_silhouettes.py

Reads the side views tools/blender/tools_tiers.py renders (store-assets/tools/views/<Family>.png and layout.json).
"""
import json, os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOLS = os.path.join(ROOT, "store-assets", "tools")
VIEWS = os.path.join(TOOLS, "views")
BACK = (236, 242, 248, 255)
PANEL = (255, 255, 255, 255)
INK = (24, 32, 48, 255)
SOFT = (110, 122, 140, 255)
PAD, LABEL, GAP, HEAD = 40, 44, 60, 70


def font(size, bold=False):
    for name in (("arialbd.ttf" if bold else "arial.ttf"), "DejaVuSans.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default()


def main():
    layout = json.load(open(os.path.join(VIEWS, "layout.json"), encoding="utf-8"))
    px = layout["px_per_stud"]
    families = []
    for fam in layout["families"]:
        view = Image.open(os.path.join(VIEWS, fam["file"])).convert("RGBA")
        alpha = view.getchannel("A").point(lambda a: 255 if a > 40 else 0)
        silhouette = Image.new("RGBA", view.size, (0, 0, 0, 0))
        silhouette.paste(Image.new("RGBA", view.size, (0, 0, 0, 255)), mask=alpha)
        families.append((fam, silhouette, view))
    column = max(s.width for _, s, _ in families)
    width = column * 2 + PAD * 3 + 160
    height = HEAD + sum(s.height + LABEL + GAP for _, s, _ in families) + PAD
    sheet = Image.new("RGBA", (width, height), BACK)
    draw = ImageDraw.Draw(sheet)
    draw.text((PAD, 18), "The 18 tools by family: silhouettes (left) and colour (right), one scale (grid: 1 stud)", font=font(30, True), fill=INK)
    y = HEAD
    for fam, silhouette, colour in families:
        draw.text((PAD, y + silhouette.height // 2 - 18), fam["family"], font=font(34, True), fill=INK)
        for i, picture in enumerate((silhouette, colour)):
            x = 160 + PAD + i * (column + PAD)
            panel = Image.new("RGBA", (picture.width, picture.height + LABEL), PANEL)
            grid = ImageDraw.Draw(panel)
            for gy in range(picture.height, 0, -px):  # a faint stud grid up from the floor
                grid.line([(0, gy), (picture.width, gy)], fill=(232, 236, 242, 255))
            panel.alpha_composite(picture, (0, 0))
            sheet.alpha_composite(panel, (x, y))
            for tool in fam["tools"]:
                cx = x + int((tool["x0"] + tool["x1"]) / 2 * px)
                text = "%d %s" % (tool["tier"], tool["name"])
                f = font(22, True)
                w = draw.textlength(text, font=f)
                draw.text((cx - w / 2, y + picture.height + 10), text, font=f, fill=INK if i else SOFT)
        y += silhouette.height + LABEL + GAP
    out = os.path.join(TOOLS, "Tools_silhouettes.png")
    sheet.convert("RGB").save(out)
    print("wrote", out, sheet.size)


if __name__ == "__main__":
    main()
