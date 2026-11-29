"""build_mythic.py - builds the big Legendary and Mythic pets (tools/pets/mythic/<Id>.py on tools/pets/mythic/mythiclib.py)
in headless Blender: the FBX to upload, the manifest, the icon .blend and the preview renders (store-assets/creatures/<Id>/),
then the far version (<Id>_Far.fbx, <Id>_far.json: the same design on bricks FAR times bigger, for other players' big pets
far away).

    python tools/pets/build_mythic.py SpiritWhale            # one (renders too)
    python tools/pets/build_mythic.py all --no-render        # every one, export only
    python tools/pets/build_mythic.py SpiritWhale --sheet    # just remake the preview sheet

Then: python tools/upload_models.py store-assets/creatures/<Id>/fbx/<Id>.fbx (group 921449746), and
python tools/pets/write_pet_templates.py, then tools/studio/build_pet_templates.luau in Studio (Edit mode).
"""
import glob, os, re, subprocess, sys
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
HERE = os.path.join(ROOT, "tools", "pets", "mythic")
OUT = os.path.join(ROOT, "store-assets", "creatures")
IDS = ["FrostDragonHatchling", "SnowPhoenix", "AuroraFox", "SpiritWhale"]


def blender():
    exe = os.environ.get("BLENDER_EXE")
    return exe or sorted(glob.glob(r"C:\Program Files\Blender Foundation\*\blender.exe"))[-1]


def sheet(cid):
    files = sorted(glob.glob(os.path.join(OUT, cid, "render", cid + "_*.png")))
    order = ["front", "three_quarter", "side", "back", "top"]
    files.sort(key=lambda f: next((i for i, o in enumerate(order) if f.endswith("_%s.png" % o)), 9))
    if not files:
        return
    def on_sky(f):
        im = Image.open(f).convert("RGBA").resize((450, 450))
        bg = Image.new("RGBA", im.size)
        for y in range(450):  # a pale winter sky
            t = y / 449
            bg.paste((int(150 + 70 * t), int(185 + 50 * t), int(230 + 20 * t), 255), (0, y, 450, y + 1))
        return Image.alpha_composite(bg, im).convert("RGB")
    ims = [on_sky(f) for f in files]
    s = Image.new("RGB", (450 * len(ims), 470), "white")
    d = ImageDraw.Draw(s)
    for i, im in enumerate(ims):
        s.paste(im, (450 * i, 20))
        d.text((450 * i + 6, 4), os.path.basename(files[i])[:-4], fill="black")
    s.save(os.path.join(OUT, cid, "sheet.png"))


FAR = "2.2"  # the far version's bricks: this many times bigger


def build(cid, render=True, far=False):
    env = dict(os.environ, MYTHIC_ID=cid, MYTHIC_RENDER="1" if render and not far else "0", RPFI_REPO=ROOT)
    if far:
        env.update(MYTHIC_LOD="1", MYTHIC_RES_MUL=FAR)
    r = subprocess.run([blender(), "-b", "--factory-startup", "--python", os.path.join(HERE, "_run.py")],
                       capture_output=True, text=True, env=env, encoding="utf8", errors="replace")
    text = r.stdout + r.stderr
    for line in text.splitlines():
        if re.search(r"PALETTE|MYTHIC_|Traceback|Error|RENDERED", line) and "Color management" not in line:
            print(" ", line)
    if "MYTHIC_DONE" not in text:
        print(text[-4000:])
        raise SystemExit("build failed: " + cid)
    if render and not far:
        sheet(cid)


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    ids = IDS if args == ["all"] else args
    for cid in ids:
        if "--sheet" in sys.argv:
            sheet(cid)
        else:
            print("==", cid)
            build(cid, "--no-render" not in sys.argv)
            build(cid, False, far=True)  # the far version
