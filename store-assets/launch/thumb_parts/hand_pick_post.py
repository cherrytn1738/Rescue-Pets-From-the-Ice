# hand_pick_post.py - after hand_pick.py: the Iron Pick's faint ice-blue magic glow (round its head), a slight motion
# blur trailing the swing (a few copies turned back round the elbow, under the sharp picture) and a dark outline.
# Writes hand_pick.png (1920x1080, transparent) and hand_pick_preview.png (over mid-grey).
import os
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
GLOW = (120, 225, 255)
GLOW_RADIUS = 26          # px: the halo's softness
GLOW_GROW = 10            # px: how far it reaches out before softening
GLOW_STRENGTH = 0.62
TRAIL_ANGLES = tuple(-0.35 * (i + 1) for i in range(14))   # degrees, clockwise: where the swing came from
TRAIL_ALPHA = tuple(0.16 * (1 - i / 14) for i in range(14))
TRAIL_SOFTEN = 2.2        # px: blurs the copies together
OUTLINE = (18, 28, 48)
OUTLINE_PX = 4

full = Image.open(os.path.join(HERE, "_render_full.png")).convert("RGBA")
head = Image.open(os.path.join(HERE, "_render_head.png")).convert("RGBA")
W, H = full.size
alpha = np.asarray(full)[:, :, 3].astype(np.float32) / 255

# the pivot: the elbow, off the bottom-right corner (the swing turns round it)
pivot = (float(W) + 120, float(H) + 160)

# 1. the motion trail: copies turned back round the pivot, faded, the head's end moving most
trail = np.zeros((H, W, 4), np.float32)
for angle, a in zip(TRAIL_ANGLES, TRAIL_ALPHA):
    turned = full.rotate(angle, resample=Image.BICUBIC, center=pivot)
    arr = np.asarray(turned).astype(np.float32) / 255
    arr[:, :, 3] *= a
    # over: accumulate
    out_a = arr[:, :, 3] + trail[:, :, 3] * (1 - arr[:, :, 3])
    for c in range(3):
        trail[:, :, c] = np.where(out_a > 0, (arr[:, :, c] * arr[:, :, 3] + trail[:, :, c] * trail[:, :, 3] * (1 - arr[:, :, 3])) / np.maximum(out_a, 1e-6), 0)
    trail[:, :, 3] = out_a
for c in range(4):
    trail[:, :, c] = ndimage.gaussian_filter(trail[:, :, c] if c == 3 else trail[:, :, c] * trail[:, :, 3], TRAIL_SOFTEN)
trail[:, :, :3] = np.where(trail[:, :, 3:4] > 1e-4, trail[:, :, :3] / np.maximum(trail[:, :, 3:4], 1e-4), 0)
trail[:, :, 3] = np.clip(trail[:, :, 3] * 1.6, 0, 0.5)
# the trail only where the image isn't already (it shows behind)
trail_img = Image.fromarray((trail * 255).clip(0, 255).astype(np.uint8), "RGBA")

# 2. the glow round the head (and a little along the trail of the head)
head_a = np.asarray(head)[:, :, 3].astype(np.float32) / 255
grown = ndimage.grey_dilation(head_a, size=(GLOW_GROW * 2 + 1, GLOW_GROW * 2 + 1))
soft = ndimage.gaussian_filter(grown, GLOW_RADIUS)
soft = np.clip(soft / max(soft.max(), 1e-6), 0, 1) ** 0.8 * GLOW_STRENGTH
glow = np.zeros((H, W, 4), np.uint8)
glow[:, :, 0], glow[:, :, 1], glow[:, :, 2] = GLOW
glow[:, :, 3] = (soft * 255).astype(np.uint8)
glow_img = Image.fromarray(glow, "RGBA")

# 3. the outline: the silhouette grown by OUTLINE_PX, in a dark navy
yy, xx = np.mgrid[-OUTLINE_PX:OUTLINE_PX + 1, -OUTLINE_PX:OUTLINE_PX + 1]
disk = (xx * xx + yy * yy) <= OUTLINE_PX * OUTLINE_PX
grown_a = ndimage.binary_dilation(alpha > 0.4, structure=disk).astype(np.float32)
grown_a = ndimage.gaussian_filter(grown_a, 0.8)
outline = np.zeros((H, W, 4), np.uint8)
outline[:, :, 0], outline[:, :, 1], outline[:, :, 2] = OUTLINE
outline[:, :, 3] = (np.clip(grown_a, 0, 1) * 255).astype(np.uint8)
outline_img = Image.fromarray(outline, "RGBA")

result = Image.new("RGBA", (W, H), (0, 0, 0, 0))
result.alpha_composite(glow_img)
result.alpha_composite(trail_img)
result.alpha_composite(outline_img)
result.alpha_composite(full)
# a faint glow over the head too, so the halo reads against bright snow
over = glow.copy()
over[:, :, 3] = (soft * 0.25 * 255).astype(np.uint8)
result.alpha_composite(Image.fromarray(over, "RGBA"))
result.save(os.path.join(HERE, "hand_pick.png"))

grey = Image.new("RGBA", (W, H), (128, 128, 128, 255))
grey.alpha_composite(result)
grey.convert("RGB").save(os.path.join(HERE, "hand_pick_preview.png"))
print("bbox", result.getchannel("A").getbbox())
