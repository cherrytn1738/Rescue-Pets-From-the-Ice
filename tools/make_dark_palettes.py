"""make_dark_palettes.py - each dark tower's own palette: assets/textures/dark-palettes/<Id>.png.

    python tools/make_dark_palettes.py

A copy of assets/textures/BuildingPalette.png (same 8 x 6 swatch layout, tools/blender/building_kit.py) with the
glow swatches a dark tower's glow meshes use recoloured to the tower's accent (EffectsConfig.DarkTower.Accents, read
from src/replicated/EffectsConfig.luau, so the game's effects and the glow never drift apart):

    RuneViolet -> Main      WarnRed -> Deep      AuroraViolet, MagicPink, FlameOrange -> Light
    Moonstone -> Rim (or Light)                  everything else (the Masterwork's gold included) unchanged

build_templates.luau gives a tower's tier-5 glow meshes (station, upgrade sets, far version) its palette as the
emissive SurfaceAppearance's ColorMap (BuildingConfig.DarkPaletteIds, from tools/write_asset_ids.py), and the Blender
pipeline renders them with it (framework.py: dark_glow_material). Upload the PNGs as the group:
    python tools/upload_models.py --manifest assets/textures/upload_manifest.json assets/textures/dark-palettes/*.png
"""
import os, re, sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KIT = os.path.join(ROOT, "tools", "blender", "building_kit.py")
CONFIG = os.path.join(ROOT, "src", "replicated", "EffectsConfig.luau")
PALETTE = os.path.join(ROOT, "assets", "textures", "BuildingPalette.png")
OUT = os.path.join(ROOT, "assets", "textures", "dark-palettes")
MAP = {"RuneViolet": "Main", "WarnRed": "Deep", "AuroraViolet": "Light", "MagicPink": "Light", "FlameOrange": "Light",
       "Moonstone": "Rim"}


def swatches():
    text = open(KIT, encoding="utf-8").read()
    block = text[text.index("SWATCHES = ["):text.index("]\nSWATCH_INDEX")]
    names = re.findall(r'\("(\w+)", "[0-9A-Fa-f]{6}"\)', block)
    cols, rows, px = (int(v) for v in re.search(r"PALETTE_COLUMNS, PALETTE_ROWS, SWATCH_PIXELS = (\d+), (\d+), (\d+)", text).groups())
    return names, cols, rows, px


def accents():
    text = open(CONFIG, encoding="utf-8").read()
    block = text[text.index("Accents = {"):]
    block = block[:block.index("\n\t},")]
    out = {}
    for line in re.finditer(r"\n\t\t(\w+) = \{ Name = \"([^\"]+)\",(.*?)\},?\s*(?=\n\t\t[\w-]|\Z)", block + "\n", re.S):
        tones = {k: tuple(int(c) for c in v) for k, *v in re.findall(r"(\w+) = rgb\((\d+), (\d+), (\d+)\)", line.group(3))}
        out[line.group(1)] = (line.group(2), tones)
    return out


def main():
    names, cols, rows, px = swatches()
    base = Image.open(PALETTE).convert("RGB")
    if base.size != (cols * px, rows * px):
        sys.exit("BuildingPalette.png is %s, the kit says %dx%d" % (base.size, cols * px, rows * px))
    found = accents()
    if len(found) != 8:
        sys.exit("expected 8 accents in EffectsConfig.DarkTower.Accents, found %d: %s" % (len(found), ", ".join(found)))
    os.makedirs(OUT, exist_ok=True)
    for bid, (label, tones) in found.items():
        image = base.copy()
        for swatch, tone in MAP.items():
            colour = tones.get(tone) or tones["Light"]
            i = names.index(swatch)
            x, y = (i % cols) * px, (i // cols) * px  # row 0 is the image's top row
            image.paste(colour, (x, y, x + px, y + px))
        path = os.path.join(OUT, bid + ".png")
        image.save(path)
        print("wrote", os.path.relpath(path, ROOT), "(%s)" % label)


if __name__ == "__main__":
    main()
