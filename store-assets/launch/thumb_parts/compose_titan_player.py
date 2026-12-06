"""compose_titan_player.py - thumbnail 1, "the Titan and the player" (store-assets/launch/thumb_odds_titan.png, 1920x1080,
and thumb_odds_titan_preview.png, 384x216), from stage_titan_player.py's native Studio captures (one camera for all):
  plate_titan.png                       the snowy hills, pines and sky, nothing staged
  titan_colour.png, titan_alpha.png     the Divine Absolute Zero Glacier Titan, in its own light (shot in the sky)
  titan_glow.png                        its blue flame wisps and glow outside its outline (added as light)
  block_colour.png, block_alpha.png     the clear Frozen Core block, its frosted edges, glowing cracks, chunks and crystals
  avatar_colour.png, avatar_alpha.png   the default bacon-hair avatar with the Iron Pick and the Santa hat
  block.json, avatar.json               where the block's corners and the avatar's face are on screen
(each *_colour.png is the shot on a black Neon wall, so premultiplied; each *_alpha.png the triangulation matte)
Layers, back to front: the plate, a soft cold glow round the block, the Titan seen through the ice (its glowing eyes and
cores bloomed), the block (glass alpha exact), the crack light, the avatar (his drawn face, a rim light, a faint glow on
the pick), the rainbow "1 in X". Composition after the reference thumbnail (its layout mirrored and its energy, nothing of
its art): the block on the left half, the avatar in the right third, both in the foreground. No upscaling anywhere.

The number is the real odds (RevealRules.ResultChance in Studio, no luck, a normal Frozen Core block):
  Glacier Titan  Mythic 1% of a Frozen Core block, 2 Mythic creatures in its pool   = 1 in 200
  Absolute Zero  1 in 10,000,000,000,000 (VariantConfig)                          = 1 in 10,000,000,000,000
  Divine         a Mythic title, 1 in 1,000,000 (TitleConfig)                     = 1 in 1,000,000
  200 x 10^13 x 10^6 = 2 x 10^21 -> VariantRules.FormatFull: "1 in 2,000,000,000,000,000,000,000"

    python store-assets/launch/thumb_parts/compose_titan_player.py
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
LAUNCH = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import compose  # noqa: E402  (the rainbow title, shared with the earlier odds thumbnails)

W, H = 1920, 1080
TEXT = "1 in 2,000,000,000,000,000,000,000"
INK = (22, 22, 28)
CYAN = np.array([110, 235, 255], np.float32)
SKIN = (234, 184, 146)


def load(name):
    return np.asarray(Image.open(os.path.join(HERE, name)).convert("RGB")).astype(np.float32)


def layer(prefix):
    colour = load(prefix + "_colour.png")
    alpha = np.asarray(Image.open(os.path.join(HERE, prefix + "_alpha.png"))).astype(np.float32) / 255
    straight = np.where(alpha[..., None] > 0.004, colour / np.maximum(alpha[..., None], 0.004), 0)
    return np.clip(straight, 0, 255), alpha


def over(base, colour, alpha):
    return base * (1 - alpha[..., None]) + colour * alpha[..., None]


def blur(mask, radius):
    img = Image.fromarray(np.clip(mask * 255, 0, 255).astype(np.uint8))
    return np.asarray(img.filter(ImageFilter.GaussianBlur(radius))).astype(np.float32) / 255


def screen(base, light):
    return 255 - (255 - base) * (255 - np.clip(light, 0, 255)) / 255


def hull(points):
    pts = sorted(set(map(tuple, points)))
    def half(seq):
        out = []
        for p in seq:
            while len(out) >= 2 and (out[-1][0] - out[-2][0]) * (p[1] - out[-2][1]) - (out[-1][1] - out[-2][1]) * (p[0] - out[-2][0]) <= 0:
                out.pop()
            out.append(p)
        return out
    return half(pts)[:-1] + half(pts[::-1])[:-1]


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
    """The original smug face, on a square that maps onto the Man Head's front. The Pal Hair's fringe covers the top third
    of the head, so the face sits in the lower two thirds: one brow low and flat, the other raised high in an arch,
    half-lidded eyes looking straight out, a wide lopsided closed grin with a row of teeth. Flat ink like a classic face,
    bold enough for 384 px."""
    s = size
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def p(u, v):
        return (u * s, v * s)

    stroke = int(0.06 * s)
    # brows: the viewer's left one low and flat, slanting down to the nose; the right one raised in an arch
    low = [p(0.2, 0.395), p(0.42, 0.425)]
    arch = [p(0.57, 0.36), p(0.64, 0.315), p(0.72, 0.305), p(0.8, 0.33)]
    d.line(low, fill=INK, width=stroke, joint="curve")
    d.line(arch, fill=INK, width=stroke, joint="curve")
    for q in (low[0], low[-1], arch[0], arch[-1]):
        r = stroke / 2
        d.ellipse([q[0] - r, q[1] - r, q[0] + r, q[1] + r], fill=INK)
    # half-lidded eyes: an oval with its top cut off by a straight, heavy lid (lower on the low-brow side)
    for cx, lid in ((0.32, 0.505), (0.68, 0.485)):
        eye = Image.new("L", (s, s), 0)
        ImageDraw.Draw(eye).ellipse([p(cx - 0.09, 0)[0], p(0, 0.43)[1], p(cx + 0.09, 0)[0], p(0, 0.59)[1]], fill=255)
        cut = Image.new("L", (s, s), 0)
        ImageDraw.Draw(cut).rectangle([0, lid * s, s, s], fill=255)
        img.paste(INK + (255,), (0, 0), ImageChops.multiply(eye, cut))
        d.line([p(cx - 0.1, lid + 0.004), p(cx + 0.1, lid - 0.004)], fill=INK, width=int(0.032 * s))
        g = 0.02 * s
        gx, gy = p(cx + 0.03, lid + 0.035)
        d.ellipse([gx - g, gy - g, gx + g, gy + g], fill=(255, 255, 255, 255))
    # the grin: wide, closed, lopsided (the right corner higher), a row of teeth
    top = [p(0.24, 0.66), p(0.4, 0.675), p(0.6, 0.665), p(0.8, 0.615)]
    bottom = [p(0.8, 0.615), p(0.7, 0.735), p(0.5, 0.78), p(0.33, 0.75), p(0.24, 0.66)]
    outline = top + bottom[1:]
    d.polygon(outline, fill=(255, 255, 255, 255))
    d.line(outline + [outline[0]], fill=INK, width=int(0.045 * s), joint="curve")
    d.line([p(0.26, 0.675), p(0.45, 0.715), p(0.62, 0.705), p(0.78, 0.632)], fill=INK, width=int(0.024 * s), joint="curve")
    for u in (0.34, 0.43, 0.52, 0.61, 0.7):
        upper = 0.668 + (0.0 if u < 0.6 else -0.025 * (u - 0.6) / 0.2)
        d.line([p(u, upper), p(u + 0.005, upper + 0.085)], fill=INK, width=int(0.02 * s))
    d.arc([p(0.77, 0.575)[0], p(0, 0.575)[1], p(0.85, 0.655)[0], p(0, 0.655)[1]], 300, 60, fill=INK, width=int(0.018 * s))
    return img


def face_layer(info):
    pts = [tuple(c) for c in info["face"]]
    pts.sort(key=lambda q: q[1])
    top, bottom = sorted(pts[:2]), sorted(pts[2:])
    quad = [top[0], top[1], bottom[1], bottom[0]]
    face = draw_face()
    s = face.size[0]
    coeffs = perspective_coeffs(quad, [(0, 0), (s, 0), (s, s), (0, s)])
    return face.transform((W, H), Image.PERSPECTIVE, coeffs, Image.BICUBIC), quad


def main():
    block_info = json.load(open(os.path.join(HERE, "block.json")))
    info = json.load(open(os.path.join(HERE, "avatar.json")))
    out = load("plate_titan.png")
    titan, ta = layer("titan")
    block, ba = layer("block")
    avatar, aa = layer("avatar")

    # the block's outline on screen (its eight corners), a little grown: the Titan shows only inside it
    region = Image.new("L", (W, H), 0)
    ImageDraw.Draw(region).polygon([tuple(p) for p in hull(block_info["blockCorners"])], fill=255)
    region = np.asarray(region.filter(ImageFilter.MaxFilter(9))).astype(np.float32) / 255

    # a soft cold glow round the block, behind everything
    glow = blur(region, 55) * 0.55
    out = screen(out, glow[..., None] * CYAN)

    # the Titan seen through the ice: a contact shadow, then the Titan, its glowing eyes and cores bloomed
    ta = ta * region
    rows = np.where((ta > 0.6).any(1))[0]
    feet = rows.max() if len(rows) else 900
    cols = np.where(ta[feet - 30:feet].max(0) > 0.6)[0]
    shadow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(shadow).ellipse([cols.min() - 30, feet - 26, cols.max() + 30, feet + 22], fill=150)
    shadow = np.asarray(shadow.filter(ImageFilter.GaussianBlur(18))).astype(np.float32) / 255
    out = out * (1 - shadow[..., None] * 0.55) + np.array([20, 40, 80]) * shadow[..., None] * 0.55
    # (a little more contrast, so its dark ice and bright glow read through the glass)
    titan = np.clip((titan - 128) * 1.12 + 120, 0, 255)
    out = over(out, titan, ta)
    hot = ((titan[..., 1] > 238) & (titan[..., 2] > 245) & (titan[..., 0] < 200)).astype(np.float32) * ta
    out = screen(out, (blur(hot, 6) * 1.1 + blur(hot, 20) * 0.45)[..., None] * CYAN)
    # its Absolute Zero wisps (and the glow round its Neon parts) outside its outline: light, added as Roblox draws it
    if os.path.exists(os.path.join(HERE, "titan_glow.png")):
        out = screen(out, load("titan_glow.png") * region[..., None])

    # the clear block over it (its plain glass thinned a little over the Titan, so the creature reads; the frosted edges,
    # cracks and chunks keep their full strength), then the cracks' light
    ba = np.where(ba < 0.45, ba * (1 - 0.45 * ta), ba)
    out = over(out, block, ba)
    crack = ((block[..., 1] > 205) & (block[..., 2] > 225) & (block[..., 0] < 190)).astype(np.float32) * ba
    out = screen(out, (blur(crack, 7) * 1.3 + blur(crack, 22) * 0.6)[..., None] * CYAN)

    # the avatar: his face (only on his skin: the fringe stays in front), more colour, a rim light, a faint pick glow
    face, quad = face_layer(info)
    face_rgba = np.asarray(face).astype(np.float32)
    skin = (np.abs(avatar - np.array(SKIN, np.float32)).max(2) < 70) & (avatar[..., 0] > 150)
    head = Image.new("L", (W, H), 0)
    ImageDraw.Draw(head).polygon([tuple(q) for q in quad], fill=255)
    fa = face_rgba[..., 3] / 255 * (np.asarray(head) / 255) * skin
    fa = blur(fa, 0.6) * (aa > 0.9)
    avatar = over(avatar, face_rgba[..., :3], fa)
    av_img = ImageEnhance.Color(Image.fromarray(np.clip(avatar, 0, 255).astype(np.uint8))).enhance(1.12)
    avatar = np.asarray(av_img).astype(np.float32)

    def edge(dx, dy, radius):
        shifted = np.roll(np.roll(aa, dy, axis=0), dx, axis=1)
        return blur(np.clip(aa - shifted, 0, 1), radius) * aa
    avatar = avatar + edge(9, 0, 3.5)[..., None] * CYAN * 0.85 + edge(0, 7, 3.0)[..., None] * 255 * 0.5
    px, py = info["pickHead"]
    near = Image.new("L", (W, H), 0)
    ImageDraw.Draw(near).ellipse([px - 200, py - 230, px + 200, py + 200], fill=255)
    pick = aa * np.asarray(near).astype(np.float32) / 255
    out = screen(out, (blur(pick, 16) * 0.9)[..., None] * CYAN * (1 - aa[..., None]))
    out = over(out, np.clip(avatar, 0, 255), aa)

    image = Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))
    image = ImageEnhance.Color(image).enhance(1.1)
    image = ImageEnhance.Contrast(image).enhance(1.04)
    image, size, tracking = compose.title(image.convert("RGBA"), TEXT)
    path = os.path.join(LAUNCH, "thumb_odds_titan.png")
    image.convert("RGB").save(path)
    image.convert("RGB").resize((384, 216), Image.LANCZOS).save(os.path.join(LAUNCH, "thumb_odds_titan_preview.png"))
    print(f"{path}: {TEXT} (font {size}px, tracking -{tracking:.2f} em)")


if __name__ == "__main__":
    main()
