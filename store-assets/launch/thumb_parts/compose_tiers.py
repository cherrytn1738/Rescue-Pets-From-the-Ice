"""compose_tiers.py - thumbnail 2, "the tier progression" (store-assets/launch/thumb_tiers.png, 1920x1080, and
thumb_tiers_preview.png, 384x216), from stage_tiers.py's native Studio captures (tier_<pet>_full.png and the matte shots,
kept as tier_<pet>_alpha.png).

Composition after the three-panel reference (its layout and energy only): three equal panels split by thin white lines,
one pet big in each on a wall and floor of its layer's real ice blocks, scaled for the picture so the size grows from
panel to panel (each pet's height about 40%, 65% and 90% of its panel's: stage_tiers.py measures and scales it in Studio),
the "1 in X" across the top of each panel and the pet's breaking bonus beside it (placed where it covers the least of the
pet). Each panel's background is colour-graded to its palette; the pet itself is never graded (the matte
from the black and white wall shots keeps it out), so each pet stands out:
  left    soft pale sky blue                      numbers white to sky blue
  middle  vivid aqua-teal                         numbers white to cyan
  right   hot magenta into deep purple, faint aurora streaks, a few stars, a soft glow round the pet, light sparkles;
          numbers a full rainbow

The numbers are the game's own (computed in Studio with its modules; no luck):
The pets: their main colours clearly apart (store-assets/visual-review/pet-colours/PET_COLOURS.png): no Common has a warm
main colour, so the most colourful, the Puffin Pal (navy and white, an orange beak); a Rare in a third colour, the brown
Glacier Otter; the Aurora Kitsune in Frosted, the rarest variant that keeps its own colours (KITSUNE_LOOKS.png: from
Crystal up a giant is rebuilt from its grey twin and tinted one colour). Frosted would turn the Puffin and the Otter
frost-blue, so both are in their Normal look.

The numbers are the game's own (computed in Studio with its modules; no luck):
  Puffy Puffin Pal, Fresh Snow (layer 1: Commons most common there): Common 75% / 4 Commons = 1 in 5.33; Normal 1 in
      1.044 (what the variants leave); Puffy, one of 42 Common titles sharing what the rarer ones leave = 1 in 42.27
      -> 1 in 235.3 = "235"
  Playful Glacier Otter, Frozen Core (layer 6: Rares most common there, 20%): 20% / 5 Rares = 1 in 25; Normal 1 in
      1.044; Playful 1 in 42.27  -> 1 in 1,103 (3 significant digits: 1,100) = "1.1K"
  Royal Frosted Aurora Kitsune (AuroraFox), Frozen Core (layer 6: Mythics most common there, 1% against Primordial Ice's
      0.5%): Mythic 1% / 2 Mythics (the Kitsune and the Glacier Titan) = 1 in 200; Frosted 1 in 25; Royal, a Rare title,
      1 in 1,000  -> 1 in 5,000,000 = "5M"
  (VariantRules.OneIn of RevealRules.ResultChance, written short by NumberFormat.Short: 235, 1.1K, 5M)
  Bonuses, EconomyRules.PetBonusOf: Common 5% x Normal 1 = +5%; Rare 20% x Normal 1 = +20%; Mythic 400% x Frosted 1.5
      = +600%

    python store-assets/launch/thumb_parts/compose_tiers.py
"""
import json, math, os, random, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
LAUNCH = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import compose  # noqa: E402  (the font)

W, H = 1920, 1080
PW = 640
LINE = 10  # px: the white lines between the panels
OUTLINE = (18, 22, 48)

PANELS = [
    dict(name="puffin", text="1 in 235", tag="+5%", grade="sky", fill=[(255, 255, 255), (150, 215, 255)]),
    dict(name="otter", text="1 in 1.1K", tag="+20%", grade="teal", fill=[(255, 255, 255), (60, 235, 255)]),
    dict(name="fox", text="1 in 5M", tag="+600%", grade="magenta", fill="rainbow", headBias=0.85, petFromBlack=True),
]
RAINBOW = compose.RAINBOW


def load(name):
    return np.asarray(Image.open(os.path.join(HERE, name)).convert("RGB")).astype(np.float32)


def matte(name):
    """The pet's alpha and its colour on black (premultiplied), from the wall shots when they're here (then kept as
    tier_<name>_alpha.png, tier_<name>_colour.png and tier_<name>_glow.png (what the pet adds on black), committed). The soft glow round its Neon parts (the
    Kitsune's tail tips) has a partial alpha: its colour comes from the shot on black, not from the full shot (where the
    dark wall behind it would come along)."""
    alpha_path = os.path.join(HERE, f"tier_{name}_alpha.png")
    colour_path = os.path.join(HERE, f"tier_{name}_colour.png")
    if not os.path.exists(os.path.join(HERE, f"tier_{name}_fg_black.png")):
        return (np.asarray(Image.open(alpha_path)).astype(np.float32) / 255, load(f"tier_{name}_colour.png"),
                load(f"tier_{name}_glow.png"))
    fb = load(f"tier_{name}_fg_black.png")
    flat = load(f"tier_{name}_fg_flat.png")
    bb, bw = load(f"tier_{name}_bg_black.png"), load(f"tier_{name}_bg_white.png")
    # the outline: the pet turned flat black on the white wall (its Neon glow and particles left out, so they aren't
    # read as solid); alpha = how much of the wall it hides
    spread = (bw - bb).mean(2)
    alpha = np.clip(1 - flat.mean(2) / np.maximum(bw.mean(2), 1), 0, 1)
    # where the wall doesn't show (the floor in front of it), the pet is what differs with and without it
    differ = np.clip(np.abs(flat - bw).max(2) / 30, 0, 1)
    low = spread < 60
    alpha[low] = differ[low]
    alpha[alpha < 0.03] = 0
    Image.fromarray((alpha * 255 + 0.5).astype(np.uint8)).save(alpha_path)
    Image.fromarray(fb.astype(np.uint8)).save(colour_path)
    added = np.clip(fb - bb, 0, 255)  # (what the pet adds on black: its glow and particles, not the floor)
    Image.fromarray(added.astype(np.uint8)).save(os.path.join(HERE, f"tier_{name}_glow.png"))
    return alpha, fb, added


def lum(a):
    return (a[..., 0] * 0.299 + a[..., 1] * 0.587 + a[..., 2] * 0.114) / 255


def grade(img, kind):
    """The background in its palette: its own light and shade, recoloured."""
    L = lum(img)[..., None]
    if kind == "sky":
        # (deep enough that a white pet stands out on it)
        dark, light = np.array([58, 128, 205]), np.array([168, 214, 250])
        out = dark + (light - dark) * np.clip((L - 0.35) * 1.5, 0, 1)
        return 0.9 * out + 0.1 * img
    if kind == "teal":
        L2 = np.clip((L - 0.05) * 1.6, 0, 1)
        dark, light = np.array([0, 92, 112]), np.array([140, 255, 236])
        out = dark + (light - dark) * L2
        return 0.9 * out + 0.1 * img
    # magenta into deep purple, top to bottom
    yy = np.linspace(0, 1, img.shape[0])[:, None, None]
    top, bottom = np.array([255, 70, 190]), np.array([78, 22, 150])
    base = top + (bottom - top) * yy
    L2 = np.clip((L - 0.03) * 1.7, 0, 1)
    out = base * (0.45 + 0.75 * L2)
    return np.clip(out, 0, 255)


def aurora_and_stars(panel, seed):
    rnd = random.Random(seed)
    w, h = panel.size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    # faint aurora streaks: soft wavy bands across the top half
    for k, colour in enumerate([(90, 255, 200), (120, 200, 255), (200, 140, 255)]):
        pts = []
        y0 = 150 + k * 70
        for x in range(-20, w + 40, 20):
            pts.append((x, y0 + 35 * math.sin(x / 90 + k * 1.7) + 20 * math.sin(x / 37 + k)))
        for width, alpha in ((60, 40), (26, 60)):
            d.line(pts, fill=colour + (alpha,), width=width, joint="curve")
    layer = layer.filter(ImageFilter.GaussianBlur(18))
    stars = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sd = ImageDraw.Draw(stars)
    for _ in range(26):
        x, y, r = rnd.uniform(10, w - 10), rnd.uniform(160, h * 0.75), rnd.uniform(1.5, 3.5)
        sd.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 255, rnd.randint(150, 230)))
    return layer, stars


def sparkle(d, x, y, r, colour=(255, 255, 255, 255)):
    # a four-point sparkle
    t = r * 0.22
    d.polygon([(x, y - r), (x + t, y - t), (x + r, y), (x + t, y + t), (x, y + r), (x - t, y + t), (x - r, y), (x - t, y - t)], fill=colour)


def gradient_text(text, fill, max_width, start_size, min_track=0.0, max_track=0.07):
    """Outlined text, as big as fits max_width: tightened before shrinking (never wrapped). fill: [top, bottom] or
    "rainbow" (across the letters). Returns an RGBA image."""
    size, tracking = start_size, min_track
    while True:
        font = ImageFont.truetype(compose.FONT, size)
        stroke = max(6, size // 10)
        widths = [font.getlength(c) for c in text]
        spacing = -tracking * size
        total = sum(widths) + spacing * (len(text) - 1) + 2 * stroke
        if total <= max_width or size < 30:
            break
        if tracking < max_track:
            tracking += 0.01
        else:
            size -= 2
    ascent, descent = font.getmetrics()
    th = ascent + descent + 2 * stroke
    tw = int(total) + 4
    mask = Image.new("L", (tw, th), 0)
    outline = Image.new("L", (tw, th), 0)
    md, od = ImageDraw.Draw(mask), ImageDraw.Draw(outline)
    x = stroke
    for c, w in zip(text, widths):
        od.text((x, stroke), c, font=font, fill=255, stroke_width=stroke, stroke_fill=255)
        md.text((x, stroke), c, font=font, fill=255)
        x += w + spacing
    if fill == "rainbow":
        xs = np.linspace(0, len(RAINBOW) - 1, tw)
        grad = np.zeros((th, tw, 3), np.float32)
        for ch in range(3):
            grad[..., ch] = np.interp(xs, range(len(RAINBOW)), [c[ch] for c in RAINBOW])[None, :]
        shine = np.clip(1 - np.linspace(0, 1, th) / 0.55, 0, 1)[:, None, None] * 0.35
        grad = grad * (1 - shine) + 255 * shine
    else:
        ys = np.clip((np.linspace(0, 1, th) - 0.2) / 0.65, 0, 1)[:, None, None]
        top, bottom = np.array(fill[0]), np.array(fill[1])
        grad = np.broadcast_to(top + (bottom - top) * ys, (th, tw, 3)).copy()
    block = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    block.paste(OUTLINE + (255,), (0, 0), outline)
    block.paste(Image.fromarray(grad.astype(np.uint8)), (0, 0), mask)
    shadow = Image.new("RGBA", (tw + 16, th + 16), (0, 0, 0, 0))
    shadow.paste((10, 12, 36, 150), (8, 10), outline.filter(ImageFilter.GaussianBlur(5)))
    shadow.alpha_composite(block, (0, 0))
    return shadow, size


def place_tag(alpha, size):
    """Where the bonus tag covers the least of the pet, close beside it, under the number, inside the panel."""
    tw, th = size
    rows = np.where((alpha > 0.5).sum(1) > 3)[0]
    cols = np.where((alpha > 0.5).sum(0) > 3)[0]
    top, bottom = rows.min(), rows.max()
    cx = (cols.min() + cols.max()) / 2
    solid = (alpha > 0.3).astype(np.float32)
    integral = np.pad(solid.cumsum(0).cumsum(1), ((1, 0), (1, 0)))
    best = None
    for ty in range(230, H - th - 20, 10):
        for tx in range(6, PW - tw - 6, 8):
            covered = integral[ty + th, tx + tw] - integral[ty, tx + tw] - integral[ty + th, tx] + integral[ty, tx]
            share = covered / (tw * th)
            # (beside the pet's middle, not far off in a corner)
            mid = (top + bottom) / 2
            off = abs(ty + th / 2 - mid) / H + 0.25 * abs(tx + tw / 2 - cx) / PW
            cost = share * 3 + off
            if best is None or cost < best[0]:
                best = (cost, tx, ty, share)
    print(f"  tag at {best[1]},{best[2]} covering {best[3] * 100:.0f}% of its box")
    return best[1], best[2]


def main():
    info = json.load(open(os.path.join(HERE, "tiers.json")))
    out = Image.new("RGB", (W, H), (255, 255, 255))
    for index, spec in enumerate(PANELS):
        name = spec["name"]
        data = info[name]
        full = load(f"tier_{name}_full.png")
        alpha, on_black, added = matte(name)
        # (the solid pet from the full shot, with its shading and bloom, where it agrees with the shot on black; its soft
        # glow from the shot on black: in the full shot the dark wall behind the glow comes along)
        straight = np.clip(on_black / np.maximum(alpha[..., None], 0.004), 0, 255)
        solid = (alpha > 0.97) & (np.abs(full - on_black).max(2) < 45)
        pet_colour = np.where(solid[..., None], full, straight)
        if spec.get("petFromBlack"):
            # (a white pet: the full shot's bloom washes its fur out; the shot on black has the same light, without bloom)
            pet_colour = straight
        # (the pet itself is what lies within a few pixels of its solid body; everything else the matte caught, the soft
        # glow round Neon parts and the particles, is light: added on top, as Roblox draws it)
        body = np.asarray(Image.fromarray(((alpha > 0.9) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))
                          .filter(ImageFilter.GaussianBlur(1.5))).astype(np.float32) / 255
        glow_light = added * (1 - body[..., None])
        alpha = alpha * body
        cols = np.where((alpha > 0.5).sum(0) > 3)[0]
        cx = (cols.min() + cols.max()) / 2
        if spec.get("headBias"):  # (a wide pet: centred more on its head, so its face isn't at the panel's edge)
            cx = cx + (data["head"][0] - cx) * spec["headBias"]
        left = int(min(max(cx - PW / 2, 0), W - PW))
        crop = (slice(None), slice(left, left + PW))
        img, a, petc, light = full[crop], alpha[crop], pet_colour[crop], glow_light[crop]
        bg = grade(img, spec["grade"])
        panel = Image.fromarray(np.clip(bg, 0, 255).astype(np.uint8)).convert("RGBA")
        a_img = Image.fromarray((a * 255).astype(np.uint8))
        if spec["grade"] == "magenta":
            aur, stars = aurora_and_stars(panel, 3)
            panel.alpha_composite(aur)
            panel.alpha_composite(stars)
            # (the glow round the pet kept off its edges: a white pet's outline must stay readable)
            glow = a_img.filter(ImageFilter.GaussianBlur(70)).point(lambda v: min(255, int(v * 1.3)))
            gl = Image.new("RGBA", panel.size, (255, 150, 235, 0))
            gl.putalpha(glow)
            panel.alpha_composite(gl)
        # a soft dark halo round the pet, so it stands off its background
        halo = a_img.filter(ImageFilter.GaussianBlur(14)).point(lambda v: int(min(255, v * 1.2) * 0.5))
        dark = Image.new("RGBA", panel.size, (12, 18, 50, 0))
        dark.putalpha(halo)
        panel.alpha_composite(dark)
        pet = Image.fromarray(petc.astype(np.uint8)).convert("RGBA")
        pet.putalpha(a_img)
        panel.alpha_composite(pet)
        lit = np.asarray(panel.convert("RGB")).astype(np.float32)
        lit = 255 - (255 - lit) * (255 - light) / 255
        panel = Image.fromarray(lit.astype(np.uint8)).convert("RGBA")
        if spec["grade"] == "magenta":
            d = ImageDraw.Draw(panel)
            rnd = random.Random(11)
            for _ in range(9):
                sparkle(d, rnd.uniform(30, PW - 30), rnd.uniform(220, 1000), rnd.uniform(9, 20), (255, 255, 255, 235))
        # the number across the top
        num, size = gradient_text(spec["text"], spec["fill"], PW - 40, 170)
        panel.alpha_composite(num, ((PW - num.width) // 2 + 8, 16))
        # the bonus tag beside the pet
        tag, tsize = gradient_text(spec["tag"], spec["fill"], PW * 0.62, 118 if name != "fox" else 104)
        tx, ty = place_tag(a, tag.size)
        panel.alpha_composite(tag, (tx, ty))
        out.paste(panel.convert("RGB"), (index * PW, 0))
        print(f"{name}: {spec['text']} ({size}px), {spec['tag']} ({tsize}px), crop x {left}")
    d = ImageDraw.Draw(out)
    for k in (1, 2):
        x = k * PW
        d.rectangle([x - LINE // 2, 0, x + LINE // 2 - 1, H], fill=(255, 255, 255))
    path = os.path.join(LAUNCH, "thumb_tiers.png")
    out.save(path)
    out.resize((384, 216), Image.LANCZOS).save(os.path.join(LAUNCH, "thumb_tiers_preview.png"))
    print(path)


if __name__ == "__main__":
    main()
