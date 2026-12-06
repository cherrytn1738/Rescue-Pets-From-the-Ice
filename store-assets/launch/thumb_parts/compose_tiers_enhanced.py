"""compose_tiers_enhanced.py - store-assets/launch/thumb_tiers.png from the AI-enhanced picture of our own tier thumbnail
(store-assets/launch/source/thumb_tiers_enhanced.png, a copy of references/geminireference.png, made from the voxel
thumbnail, which is kept as thumb_tiers_voxel.png; compose_tiers.py still makes that one).

The picture (1376x768, a little wider than 16:9, no text on it) is scaled to 1080 high with Lanczos, centre-cropped to
1920 wide (7 px off each side: no pet is touched) and lightly sharpened. Then the same text as the voxel thumbnail, in its
style (compose_tiers.gradient_text: the outlined numbers, white-to-sky-blue, white-to-cyan, the rainbow): each panel's
"1 in X" across its top, as big as fits its width and the band above its pet's head and ears, and the bonus tag in the
same spot in every panel: its bottom-right corner, the same size, the same distance in (over a paw or tail, never a
face). The Kitsune's ears came within 85 px of the top, so its panel's picture is scaled to 88%,
anchored at the bottom, the freed band filled with the same panel blurred (make_room): its number gets the same room. The numbers and bonuses are the voxel thumbnail's
(compose_tiers.py: 1 in 235 +5%, 1 in 1.1K +20%, 1 in 5M +600%).

    python store-assets/launch/thumb_parts/compose_tiers_enhanced.py
"""
import os, sys
import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
LAUNCH = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from compose_tiers import gradient_text  # noqa: E402

W, H = 1920, 1080
SOURCE = os.path.join(LAUNCH, "source", "thumb_tiers_enhanced.png")
TAG_SIZE = 104  # px: every bonus tag's font size
TAG_MARGIN = 22  # px: each tag's ink from its panel's right edge and from the image's bottom
SHRINK = (1290, 0.88)  # the Kitsune's panel (from just right of its divider) and its picture's scale
PANELS = [
    # x range of the panel (between the picture's own white dividers), the number, its fill, the deepest its ink may
    # reach (px: clear of the pet's head and ears), the tag and its spot (its top-left corner)
    dict(x=(0, 633), text="1 in 235", fill=[(255, 255, 255), (150, 215, 255)], bottom=330, tag="+5%", at=(372, 400)),
    dict(x=(641, 1283), text="1 in 1.1K", fill=[(255, 255, 255), (60, 235, 255)], bottom=330, tag="+20%", at=(652, 330)),
    dict(x=(1289, 1920), text="1 in 5M", fill="rainbow", bottom=200, tag="+600%", at=(1294, 930)),
]


def ink_box(image):
    alpha = np.asarray(image.split()[3])
    rows, cols = np.where(alpha > 40)
    return cols.min(), rows.min(), cols.max(), rows.max()


def fitted(text, fill, width, bottom, top=6):
    """The number as big as fits the panel's width and the band from `top` down to `bottom` (its ink, shadow included)."""
    size = 170
    while True:
        image, used = gradient_text(text, fill, width, size)
        x0, y0, x1, y1 = ink_box(image)
        if top + (y1 - y0) <= bottom or size <= 40:
            return image, used, (x0, y0, x1, y1)
        size = used - 4


def make_room(image, x0, scale):
    """The Kitsune's ears come within 85 px of the top: its panel's picture is scaled to `scale`, anchored at the bottom,
    so its number fits above them as big as the others; the band this frees (top and sides) is the same panel, blurred
    soft, and the scaled picture's top and side edges are feathered into it. No pet is cut."""
    panel = image.crop((x0, 0, W, H))
    pw, ph = panel.size
    backdrop = panel.resize((pw // 8, ph // 8), Image.LANCZOS).resize((pw, ph), Image.LANCZOS).filter(ImageFilter.GaussianBlur(14))
    small = panel.resize((round(pw * scale), round(ph * scale)), Image.LANCZOS)
    sw, sh = small.size
    ox, oy = (pw - sw) // 2, ph - sh
    feather = 36
    mask = np.ones((sh, sw), np.float32)
    ramp = np.clip(np.arange(feather) / feather, 0, 1)
    mask[:feather, :] *= ramp[:, None]
    mask[:, :feather] *= ramp[None, :]
    mask[:, -feather:] *= ramp[::-1][None, :]
    backdrop.paste(small, (ox, oy), Image.fromarray((mask * 255).astype(np.uint8)))
    out = image.copy()
    out.paste(backdrop, (x0, 0))
    return out


def main():
    picture = Image.open(SOURCE).convert("RGB")
    print(f"source {picture.size[0]}x{picture.size[1]}")
    scaled_w = round(picture.size[0] * H / picture.size[1])
    big = picture.resize((scaled_w, H), Image.LANCZOS)
    left = (scaled_w - W) // 2
    big = big.crop((left, 0, left + W, H)).filter(ImageFilter.UnsharpMask(radius=1.6, percent=45, threshold=2))
    big = make_room(big, *SHRINK)
    out = big.convert("RGBA")
    for p in PANELS:
        x0, x1 = p["x"]
        number, size, (ix0, iy0, ix1, iy1) = fitted(p["text"], p["fill"], x1 - x0 - 30, p["bottom"])
        nx = x0 + (x1 - x0 - (ix1 - ix0)) // 2 - ix0
        out.alpha_composite(number, (nx, 6 - iy0))
        # the tag: the same size in every panel, in its bottom-right corner, the same distance in from the panel's right
        # edge and the image's bottom (its ink, shadow included)
        tag, tsize = gradient_text(p["tag"], p["fill"], 10000, TAG_SIZE)
        tx0, ty0, tx1, ty1 = ink_box(tag)
        at = (x1 - TAG_MARGIN - tx1, H - TAG_MARGIN - ty1)
        out.alpha_composite(tag, at)
        print(f"{p['text']}: {size}px font, ink {iy1 - iy0}px tall; {p['tag']}: {tsize}px, ink {tx0 + at[0]}-{tx1 + at[0]} x {ty0 + at[1]}-{ty1 + at[1]}")
    path = os.path.join(LAUNCH, "thumb_tiers.png")
    out.convert("RGB").save(path)
    out.convert("RGB").resize((384, 216), Image.LANCZOS).save(os.path.join(LAUNCH, "thumb_tiers_preview.png"))
    print(path)


if __name__ == "__main__":
    main()
