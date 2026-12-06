"""compose.py - the "1 in X" store thumbnails (STORE_PASS_REPORT.md, part B), 1920x1080, from:
  scene_<name>.png   a native 1920x1080 Studio capture of the grand reveal's moment: the real Glacier Titan in its real
                     variant look risen out of its pillar of light, god rays behind it, the Frozen Core block's pieces
                     bursting round it (stage_reveal.py)
  hand_pick.png      the game's Iron Pick held up in a blocky Roblox hand, rendered full size in Blender (hand_pick.py,
                     hand_pick_post.py)
Composition after the reference thumbnail (its layout and energy, not its art): the creature big in the middle, the
huge rainbow "1 in X" across the top, the hand and pick in the bottom-right foreground, white speed lines from the
edges, the background softly blurred and brightened.
The number is the real odds, worked out with the game's own rules (RevealRules.ResultChance, VariantRules.OneIn) and
written in full with commas (VariantRules.FormatFull): see TITLES_REPORT.md.

    python store-assets/launch/thumb_parts/compose.py
Writes store-assets/launch/thumb_odds_titan_celestial.png and its 384x216 preview. (thumb_odds_titan.png is now "the Titan
and the player", compose_titan_player.py; its scene_divine.png entry is kept below, commented out, so this never
overwrites it.) compose_titan_player.py and compose_tiers.py use this module's title() and font.
"""
import glob, math, os, random
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
LAUNCH = os.path.dirname(HERE)
W, H = 1920, 1080

THUMBS = [
    # (scene, output, the real odds in full: a Divine Absolute Zero Glacier Titan / a Royal Celestial one, a normal
    # Frozen Core block, no luck)
    # ("scene_divine.png", "thumb_odds_titan", "1 in 2,000,000,000,000,000,000,000"),  (replaced: compose_titan_player.py)
    ("scene_celestial.png", "thumb_odds_titan_celestial", "1 in 2,000,000,000,000"),
]

FONT = (glob.glob(os.path.join(os.environ.get("LOCALAPPDATA", ""), "Roblox", "Versions", "*", "content", "fonts", "FredokaOne-Regular.ttf"))
        or [r"C:\Windows\Fonts\seguibl.ttf"])[0]
HAND_OFFSET = (110, 40)  # px: the hand render nudged right and down, off the Titan's raised arm
SUBJECT = (0.17 * W, 0.14 * H, 0.83 * W, 1.12 * H)  # the sharp ellipse round the Titan
RAINBOW = [(255, 70, 90), (255, 160, 40), (255, 235, 60), (90, 230, 90), (60, 200, 255), (110, 110, 255), (210, 90, 255)]
OUTLINE = (20, 24, 52)


def scene_layer(path):
    scene = Image.open(os.path.join(HERE, path)).convert("RGB")
    big = scene.resize((W, H), Image.LANCZOS)
    big = big.filter(ImageFilter.UnsharpMask(radius=2.2, percent=90, threshold=2))
    # the Titan and the shards round it stay sharp; the rest is a softly blurred, brighter icy scene
    blurred = big.filter(ImageFilter.GaussianBlur(10))
    blurred = Image.blend(blurred, Image.new("RGB", (W, H), (215, 238, 255)), 0.18)
    mask = Image.new("L", (W, H), 0)
    draw = ImageDraw.Draw(mask)
    # (the Titan's box in the capture: about x 27-70%, y 24-97%; a margin, feathered)
    draw.ellipse(SUBJECT, fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(60))
    cx, cy = (SUBJECT[0] + SUBJECT[2]) / 2, (SUBJECT[1] + SUBJECT[3]) / 2
    # (the shadows lifted a little, so a dark Titan still reads at 384x216)
    lifted = big.point(lambda v: int(255 * (v / 255) ** 0.82))
    return Image.composite(lifted, blurred, mask), (cx, cy)


def crack_glow(image, centre):
    # the cyan crack light spills out: the bright cyan pixels near the block, blurred, screened back on
    a = np.asarray(image).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    cyan = ((g > 200) & (b > 220) & (r < 210) & (b - r > 40)).astype(np.float32)
    yy, xx = np.mgrid[0:H, 0:W]
    near = (((xx - centre[0]) / (0.3 * W)) ** 2 + ((yy - centre[1]) / (0.5 * H)) ** 2) < 1
    cyan *= near
    cyan *= (yy > 0.5 * H)  # (the light pouring out of the broken block, low round the Titan's feet and chest)
    glow = Image.fromarray((cyan * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(14))
    colour = Image.new("RGB", (W, H), (120, 245, 255))
    light = Image.composite(colour, Image.new("RGB", (W, H), 0), glow.point(lambda v: min(255, int(v * 2.2))))
    return ImageChops.screen(image, light)


def speed_lines(image, centre, seed):
    rnd = random.Random(seed)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    cx, cy = centre
    reach = math.hypot(W, H)
    for _ in range(95):
        angle = rnd.uniform(0, 2 * math.pi)
        # (in from the edges only: an ellipse round the middle stays clear)
        inner = math.hypot(math.cos(angle) * 0.36 * W, math.sin(angle) * 0.47 * H) * rnd.uniform(1.0, 1.25)
        width = rnd.uniform(0.006, 0.022)
        tip = (cx + math.cos(angle) * inner, cy + math.sin(angle) * inner)
        a1, a2 = angle - width, angle + width
        far1 = (cx + math.cos(a1) * reach, cy + math.sin(a1) * reach)
        far2 = (cx + math.cos(a2) * reach, cy + math.sin(a2) * reach)
        draw.polygon([tip, far1, far2], fill=(255, 255, 255, rnd.randint(150, 235)))
    layer = layer.filter(ImageFilter.GaussianBlur(1.2))
    out = image.convert("RGBA")
    out.alpha_composite(layer)
    return out


def ice_chips(image, centre, seed):
    # chips of ice flying off the cracking block, in the game's tap-chip colours (EffectsConfig.TapChips)
    rnd = random.Random(seed)
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    cx, cy = centre
    for i in range(22):
        side = -1 if i % 2 == 0 else 1
        x = cx + side * rnd.uniform(0.17, 0.33) * W
        y = cy + rnd.uniform(-0.38, 0.22) * H
        size = rnd.uniform(14, 42)
        rot = rnd.uniform(0, math.pi)
        points = []
        for k in range(rnd.choice([4, 5])):
            a = rot + k * 2 * math.pi / 5 + rnd.uniform(-0.3, 0.3)
            rr = size * rnd.uniform(0.6, 1.0)
            points.append((x + math.cos(a) * rr, y + math.sin(a) * rr * 0.8))
        fill = rnd.choice([(200, 245, 255, 255), (150, 225, 255, 255), (235, 252, 255, 255)])
        draw.polygon(points, fill=fill, outline=(40, 90, 140, 255), width=3)
        hx, hy = points[0]
        draw.line([(hx, hy), ((hx + x) / 2, (hy + y) / 2)], fill=(255, 255, 255, 255), width=3)
    trail = layer.filter(ImageFilter.GaussianBlur(5))
    out = image.copy()
    out.alpha_composite(trail)
    out.alpha_composite(layer)
    return out


def title(image, text):
    # "1 in X": one line, as big as fits with a margin; letters tightened before shrinking (never wrapped)
    margin = 46
    size, tracking = 190, 0.0
    while True:
        font = ImageFont.truetype(FONT, size)
        stroke = max(8, size // 11)
        widths = [font.getlength(c) for c in text]
        spacing = -tracking * size
        total = sum(widths) + spacing * (len(text) - 1) + 2 * stroke
        if total <= W - 2 * margin:
            break
        if tracking < 0.06:
            tracking += 0.01
        else:
            size -= 2
    ascent, descent = font.getmetrics()
    height = ascent + descent + 2 * stroke
    x0 = (W - total) / 2 + stroke
    y0 = 30
    mask = Image.new("L", (W, height + 40), 0)
    outline = Image.new("L", (W, height + 40), 0)
    md, od = ImageDraw.Draw(mask), ImageDraw.Draw(outline)
    x = x0
    for c, w in zip(text, widths):
        od.text((x, stroke), c, font=font, fill=255, stroke_width=stroke, stroke_fill=255)
        md.text((x, stroke), c, font=font, fill=255)
        x += w + spacing
    # the rainbow across the letters, a light top for shine
    grad = np.zeros((height + 40, W, 3), np.float32)
    xs = np.linspace(0, len(RAINBOW) - 1, W)
    for ch in range(3):
        grad[..., ch] = np.interp(xs, range(len(RAINBOW)), [c[ch] for c in RAINBOW])[None, :]
    shine = np.clip(1 - np.linspace(0, 1, height + 40) / 0.55, 0, 1)[:, None, None] * 0.35
    grad = grad * (1 - shine) + 255 * shine
    fill = Image.fromarray(grad.astype(np.uint8))
    block = Image.new("RGBA", (W, height + 40), (0, 0, 0, 0))
    shadow = Image.new("RGBA", (W, height + 40), (0, 0, 0, 0))
    shadow.paste((10, 14, 40, 170), (0, 0), outline.filter(ImageFilter.GaussianBlur(6)))
    block.paste(OUTLINE + (255,), (0, 0), outline)
    block.paste(fill, (0, 0), mask)
    out = image.copy()
    out.alpha_composite(shadow, (8, y0 + 10))
    out.alpha_composite(block, (0, y0))
    return out, size, tracking


def main():
    hand = Image.open(os.path.join(HERE, "hand_pick.png")).convert("RGBA")
    hand = hand.crop((0, 0, W - HAND_OFFSET[0], H - HAND_OFFSET[1]))
    for index, (scene_path, name, text) in enumerate(THUMBS):
        image, centre = scene_layer(scene_path)
        image = crack_glow(image, centre)
        image = speed_lines(image, centre, 7 + index)
        image.alpha_composite(hand, HAND_OFFSET)
        image, size, tracking = title(image, text)
        out = os.path.join(LAUNCH, name + ".png")
        image.convert("RGB").save(out)
        image.convert("RGB").resize((384, 216), Image.LANCZOS).save(os.path.join(LAUNCH, name + "_preview.png"))
        print(f"{name}: {text} (font {size}px, tracking -{tracking:.2f} em)")


if __name__ == "__main__":
    main()
