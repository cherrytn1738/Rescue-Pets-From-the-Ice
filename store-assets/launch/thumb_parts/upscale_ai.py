"""upscale_ai.py - an AI thumbnail original (1344x756) to a store thumbnail: Real-ESRGAN realesrgan-x4plus (x4), then
Lanczos down to exactly 1920x1080, saved as an optimised PNG (must stay under 3 MB) with its 400x225 preview.

    python store-assets/launch/thumb_parts/upscale_ai.py ESRGAN_EXE ORIGINAL.png OUT.png

ESRGAN_EXE is realesrgan-ncnn-vulkan.exe (https://github.com/xinntao/Real-ESRGAN/releases, v0.2.5.0, the
20220424 Windows build) with its models folder beside it. The preview is OUT with _preview before the extension.
"""
import os, subprocess, sys, tempfile

from PIL import Image

SIZE = (1920, 1080)
PREVIEW = (400, 225)
LIMIT = 3 * 1024 * 1024


def main():
    exe, original, out = sys.argv[1:4]
    with tempfile.TemporaryDirectory() as work:
        x4 = os.path.join(work, "x4.png")
        subprocess.run([exe, "-i", os.path.abspath(original), "-o", x4, "-n", "realesrgan-x4plus", "-s", "4"],
                       cwd=os.path.dirname(os.path.abspath(exe)), check=True, capture_output=True)
        big = Image.open(x4).convert("RGB")
        print(f"{original}: {Image.open(original).size} -> Real-ESRGAN {big.size}")
        image = big.resize(SIZE, Image.LANCZOS)
    image.save(out, optimize=True)
    size = os.path.getsize(out)
    print(f"{out}: {image.size}, {size / 1e6:.2f} MB")
    if size >= LIMIT:
        sys.exit(f"{out} is {size} bytes: over 3 MB")
    root, ext = os.path.splitext(out)
    image.resize(PREVIEW, Image.LANCZOS).save(root + "_preview" + ext, optimize=True)
    print(f"{root}_preview{ext}: {PREVIEW}")


if __name__ == "__main__":
    main()
