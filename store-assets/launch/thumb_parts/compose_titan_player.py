"""compose_titan_player.py - thumbnail 1, "the Titan and the player" (store-assets/launch/thumb_odds_titan.png, 1920x1080,
and thumb_odds_titan_preview.png, 384x216), from stage_titan_player.py's native Studio captures:
  scene_titan.png         the Divine Absolute Zero Glacier Titan bursting out of a huge Frozen Core block (left half)
  avatar_fg_colour.png    the default avatar on a black Neon wall (his colours; black is exactly zero there)
  avatar_fg_black/white, avatar_bg_black/white   the same camera with and without him on a black Neon and a white
                          plastic wall (his shadows off): an exact matte by triangulation, alpha = 1 - (Fw - Fb)/(Bw - Bb),
                          kept as avatar_alpha.png (the four shots themselves aren't committed)
  avatar.json             where his face is on screen (the head's front corners)
Composition after the reference thumbnail (its layout, mirrored, and its energy; nothing of its art): the avatar big and
sharp in the right third, the Titan towering on the left, the rainbow "1 in X" across the top. Drawn here: the avatar's
face (original: one brow high, one low, half-lidded eyes on the viewer, a lopsided closed grin with a row of teeth, flat
black like the default face), a rim light and a soft shadow so he pops, a faint glow on the pick, a slight saturation
boost. No upscaling: every picture is used at its native size.

The number is the real odds (RevealRules.ResultChance in Studio, no luck, a normal Frozen Core block):
  Glacier Titan  Mythic 1% of a Frozen Core block, 2 Mythic creatures in its pool   = 1 in 200
  Absolute Zero  1 in 10,000,000,000,000 (VariantConfig)                          = 1 in 10,000,000,000,000
  Divine         a Mythic title, 1 in 1,000,000 (TitleConfig)                     = 1 in 1,000,000
  200 x 10^13 x 10^6 = 2 x 10^21 -> VariantRules.FormatFull: "1 in 2,000,000,000,000,000,000,000"

    python store-assets/launch/thumb_parts/compose_titan_player.py
"""
import json, math, os, random, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
LAUNCH = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import compose  # noqa: E402  (the rainbow title, shared with the earlier odds thumbnails)

W, H = 1920, 1080
TEXT = "1 in 2,000,000,000,000,000,000,000"
AVATAR_SHIFT = (0, 52)  # px: the avatar's layer moved down, so the title never touches his hat (his knees go to the edge)
AVATAR_FROM_X = 980  # (the walls covered only the avatar's side: everything left of this is never him)
INK = (22, 22, 28)


def load(name):
    return np.asarray(Image.open(os.path.join(HERE, name)).convert("RGB")).astype(np.float32)


def matte():
    # the matte from the four wall shots when they're here (then kept as avatar_alpha.png, which is committed)
    alpha_path = os.path.join(HERE, "avatar_alpha.png")
    if os.path.exists(os.path.join(HERE, "avatar_fg_black.png")):
        fb, fw, bb, bw = load("avatar_fg_black.png"), load("avatar_fg_white.png"), load("avatar_bg_black.png"), load("avatar_bg_white.png")
        spread = np.maximum((bw - bb).mean(2), 1)
        alpha = np.clip(1 - (fw - fb).mean(2) / spread, 0, 1)
        alpha[:, :AVATAR_FROM_X] = 0
        alpha[alpha < 0.02] = 0
        Image.fromarray((alpha * 255 + 0.5).astype(np.uint8)).save(alpha_path)
    alpha = np.asarray(Image.open(alpha_path)).astype(np.float32) / 255
    colour = load("avatar_fg_colour.png")  # (on black: the premultiplied colour)
    straight = np.where(alpha[..., None] > 0.004, colour / np.maximum(alpha[..., None], 0.004), 0)
    return np.clip(straight, 0, 255), alpha


def perspective_coeffs(dest, src):
    # PIL's PERSPECTIVE maps an output pixel (dest) to an input one (src)
    rows = []
    for (x, y), (u, v) in zip(dest, src):
        rows.append([x, y, 1, 0, 0, 0, -u * x, -u * y])
        rows.append([0, 0, 0, x, y, 1, -v * x, -v * y])
    a = np.array(rows, dtype=np.float64)
    b = np.array([c for p in src for c in p], dtype=np.float64)
    return np.linalg.solve(a, b).tolist()


def draw_face(size=1000):
    """The original face on a square that maps onto the head's front: one brow high, one low, half-lidded eyes looking
    straight out, a wide lopsided closed grin with a row of teeth. Flat ink like the default face, bold enough for 384 px."""
    s = size
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def p(u, v):
        return (u * s, v * s)

    stroke = int(0.068 * s)
    # brows: the viewer's left one low and flat, slanting down to the nose; the right one raised high in an arch
    d.line([p(0.22, 0.255), p(0.43, 0.285)], fill=INK, width=stroke, joint="curve")
    arch = [p(0.56, 0.17), p(0.63, 0.125), p(0.71, 0.115), p(0.79, 0.14)]
    d.line(arch, fill=INK, width=stroke, joint="curve")
    for q in (p(0.22, 0.255), p(0.43, 0.285), arch[0], arch[-1]):
        r = stroke / 2
        d.ellipse([q[0] - r, q[1] - r, q[0] + r, q[1] + r], fill=INK)
    # half-lidded eyes: an oval with its top cut off by a straight, heavy lid (the lid on the low-brow side lower still)
    for cx, lid in ((0.335, 0.395), (0.665, 0.37)):
        eye = Image.new("L", (s, s), 0)
        ImageDraw.Draw(eye).ellipse([p(cx - 0.095, 0.3)[0], p(0, 0.3)[1], p(cx + 0.095, 0.48)[0], p(0, 0.48)[1]], fill=255)
        cut = Image.new("L", (s, s), 0)
        ImageDraw.Draw(cut).rectangle([0, lid * s, s, s], fill=255)
        eye = ImageChops.multiply(eye, cut)
        img.paste(INK + (255,), (0, 0), eye)
        d.line([p(cx - 0.1, lid + 0.004), p(cx + 0.1, lid - 0.004)], fill=INK, width=int(0.035 * s))
        # a glint low in each eye: looking straight at you
        g = 0.022 * s
        gx, gy = p(cx + 0.03, lid + 0.035)
        d.ellipse([gx - g, gy - g, gx + g, gy + g], fill=(255, 255, 255, 255))
    # the grin: wide, closed, lopsided (the right corner higher), a row of teeth
    top = [p(0.25, 0.585), p(0.4, 0.6), p(0.6, 0.59), p(0.8, 0.53)]
    bottom = [p(0.8, 0.53), p(0.7, 0.66), p(0.5, 0.715), p(0.33, 0.68), p(0.25, 0.585)]
    outline = top + bottom[1:]
    d.polygon(outline, fill=(255, 255, 255, 255))
    d.line(outline + [outline[0]], fill=INK, width=int(0.05 * s), joint="curve")
    # the teeth: a bite line and the gaps between them
    d.line([p(0.27, 0.6), p(0.45, 0.645), p(0.62, 0.635), p(0.78, 0.55)], fill=INK, width=int(0.026 * s), joint="curve")
    for u in (0.35, 0.44, 0.53, 0.62, 0.7):
        upper = 0.59 + (0.0 if u < 0.6 else -0.03 * (u - 0.6) / 0.2)
        d.line([p(u, upper), p(u + 0.005, upper + 0.1)], fill=INK, width=int(0.022 * s))
    # the smirk's dimple at the high corner
    d.arc([p(0.77, 0.49)[0], p(0, 0.49)[1], p(0.86, 0.58)[0], p(0, 0.58)[1]], 300, 60, fill=INK, width=int(0.02 * s))
    return img


def face_layer(info):
    pts = [tuple(c) for c in info["face"]]
    # (the head's own right is the viewer's left: put the corners in screen order TL, TR, BR, BL)
    pts.sort(key=lambda q: q[1])
    top, bottom = sorted(pts[:2]), sorted(pts[2:])
    quad = [top[0], top[1], bottom[1], bottom[0]]
    face = draw_face()
    s = face.size[0]
    coeffs = perspective_coeffs(quad, [(0, 0), (s, 0), (s, s), (0, s)])
    return face.transform((W, H), Image.PERSPECTIVE, coeffs, Image.BICUBIC), quad


def main():
    info = json.load(open(os.path.join(HERE, "avatar.json")))
    scene = Image.open(os.path.join(HERE, "scene_titan.png")).convert("RGB")
    # the scene: a little more colour and punch, the cyan crack light spilling out of the block
    scene = ImageEnhance.Color(scene).enhance(1.18)
    scene = ImageEnhance.Contrast(scene).enhance(1.05)
    scene = compose.crack_glow(scene, (520, 760))

    colour, alpha = matte()
    avatar = Image.fromarray(colour.astype(np.uint8))
    a_img = Image.fromarray((alpha * 255).astype(np.uint8))
    # the face, only on the head (inside the matte)
    face, quad = face_layer(info)
    head_mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(head_mask).polygon([tuple(q) for q in quad], fill=255)
    face_alpha = ImageChops.multiply(face.split()[3], ImageChops.multiply(head_mask, a_img))
    avatar.paste(face.convert("RGB"), (0, 0), face_alpha)
    avatar = ImageEnhance.Color(avatar).enhance(1.12)

    # rim light: cyan on the edges facing the Titan (the left), white on the top edges (the sky)
    a = np.asarray(a_img).astype(np.float32) / 255
    def edge(dx, dy, blur):
        shifted = np.roll(np.roll(a, dy, axis=0), dx, axis=1)
        e = np.clip(a - shifted, 0, 1)
        return np.asarray(Image.fromarray((e * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(blur))).astype(np.float32) / 255 * a
    left = edge(9, 0, 3.5)
    up = edge(0, 7, 3.0)
    av = np.asarray(avatar).astype(np.float32)
    av = av + left[..., None] * np.array([90, 235, 255]) * 0.9 + up[..., None] * np.array([255, 255, 255]) * 0.55
    avatar = Image.fromarray(np.clip(av, 0, 255).astype(np.uint8))

    # the faint magic glow on the pick's head: a soft cyan halo round the avatar's shape near it, behind him
    px, py = info["pickHead"]
    near = Image.new("L", (W, H), 0)
    ImageDraw.Draw(near).ellipse([px - 300, py - 120, px + 170, py + 110], fill=255)
    pick_shape = ImageChops.multiply(a_img, near)
    halo = pick_shape.filter(ImageFilter.GaussianBlur(16)).point(lambda v: min(255, int(v * 1.6)))

    # the soft shadow behind him, down and to the left, so he stands off the scene
    shadow = a_img.filter(ImageFilter.GaussianBlur(26)).point(lambda v: int(v * 0.5))

    out = scene.convert("RGBA")
    dx, dy = AVATAR_SHIFT
    shadow_layer = Image.new("RGBA", (W, H), (8, 16, 40, 0))
    shadow_layer.putalpha(shadow)
    out.alpha_composite(shadow_layer, (dx - 26, dy + 18))
    halo_layer = Image.new("RGBA", (W, H), (110, 235, 255, 0))
    halo_layer.putalpha(halo)
    out.alpha_composite(halo_layer, (dx, dy))
    avatar_layer = avatar.convert("RGBA")
    avatar_layer.putalpha(a_img)
    out.alpha_composite(avatar_layer, (dx, dy))

    out, size, tracking = compose.title(out, TEXT)
    path = os.path.join(LAUNCH, "thumb_odds_titan.png")
    out.convert("RGB").save(path)
    out.convert("RGB").resize((384, 216), Image.LANCZOS).save(os.path.join(LAUNCH, "thumb_odds_titan_preview.png"))
    print(f"{path}: {TEXT} (font {size}px, tracking -{tracking:.2f} em)")


if __name__ == "__main__":
    main()
