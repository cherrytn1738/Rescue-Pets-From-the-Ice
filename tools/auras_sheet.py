"""auras_sheet.py - the building auras on one sheet: store-assets/visual-review/auras/AURAS.png.

    python tools/auras_sheet.py

From the pictures in store-assets/visual-review/auras/: each building at every tier by day and at night (the
<Id>_tiers.jpg strips), the hit pulse, the upgrade steps, reduced effects, and the maxed plot (all eight dark towers in
their colours) by day, at pink dusk and at night. A missing picture leaves a grey cell with its name.
"""
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.path.join(ROOT, "store-assets", "visual-review", "auras")
ORDER = ["IcePickPost", "HeatLamp", "ChiselMill", "IceDrill", "WreckingCrane", "FlamethrowerTurret", "LavaPump", "SunMirrorTower"]
NAMES = {"IcePickPost": "Ice Pick Post, icy cyan", "HeatLamp": "Heat Lamp, violet", "ChiselMill": "Chisel Mill, toxic green",
         "IceDrill": "Ice Drill, deep electric blue", "WreckingCrane": "Wrecking Crane, electric yellow",
         "FlamethrowerTurret": "Flamethrower Turret, crimson red", "LavaPump": "Lava Pump, molten orange",
         "SunMirrorTower": "Sun Mirror Tower, gold and orange fire"}
WIDTH = 2400
BG, FG = (22, 30, 44), (235, 242, 255)


def font(size):
    for name in ("arialbd.ttf", "arial.ttf", "DejaVuSans-Bold.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            continue
    return ImageFont.load_default()


def picture(path, width):
    full = os.path.join(DIR, path)
    if not os.path.exists(full):
        im = Image.new("RGB", (width, width * 9 // 16), (70, 70, 80))
        ImageDraw.Draw(im).text((10, 10), "missing: " + path, fill=FG, font=font(22))
        return im
    im = Image.open(full).convert("RGB")
    return im.resize((width, round(im.height * width / im.width)))


def main():
    rows = []  # (label, image)
    for bid in ORDER:
        rows.append(("%s: tiers 1-5 (1, 10, 25, 50, 100 owned), by day (top) and at night" % NAMES[bid], picture(bid + "_tiers.jpg", WIDTH)))
    pairs = [
        ("The hit pulse: the aura as it is (left) and at its flare on a hit (right; Sun Mirror Tower, tier 4)", ["hitpulse_off.jpg", "hitpulse_on.jpg"]),
        ("Upgrades: tier 4 with none and with 4; tier 5 with 4 and with all 5, the Masterwork (night)", ["upgrades/SunMirrorTower_tiers.jpg"]),
        ("Reduced effects: a maxed plot at night as it is and with reduced effects (no particles; the ring and glow stay)", ["maxed_plot_night.jpg", "maxed_plot_night_reduced.jpg"]),
        ("Reduced effects: tier 4 with 4 upgrades at night as it is and with reduced effects", ["tier4_upgraded_night.jpg", "tier4_upgraded_night_reduced.jpg"]),
        ("All eight dark towers in their colours on a maxed plot: day, pink dusk, night", ["maxed_plot_day.jpg", "maxed_plot_dusk.jpg", "maxed_plot_night.jpg"]),
        ("Faded stations keep half their glow (a mid-game plot): at night before (none) and now; by day now", ["midgame_plot_night_before.jpg", "midgame_plot_night.jpg", "midgame_plot_day.jpg"]),
    ]
    for label, files in pairs:
        width = WIDTH // len(files)
        ims = [picture(f, width) for f in files]
        row = Image.new("RGB", (WIDTH, max(i.height for i in ims)), BG)
        for k, im in enumerate(ims):
            row.paste(im, (k * width, 0))
        rows.append((label, row))
    title_h, label_h, gap = 70, 44, 14
    height = title_h + sum(label_h + im.height + gap for _, im in rows)
    sheet = Image.new("RGB", (WIDTH, height), BG)
    draw = ImageDraw.Draw(sheet)
    draw.text((16, 14), "Rescue Pets From the Ice - building auras by tier, in each building's colour", fill=FG, font=font(40))
    y = title_h
    for label, im in rows:
        draw.text((16, y + 8), label, fill=FG, font=font(26))
        y += label_h
        sheet.paste(im, (0, y))
        y += im.height + gap
    out = os.path.join(DIR, "AURAS.png")
    sheet.save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main()
