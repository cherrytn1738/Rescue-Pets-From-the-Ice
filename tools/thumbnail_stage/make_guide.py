"""make_guide.py - STAGE_GUIDE.png: one picture of the props shelf (captured from the open stage, every row labelled)
and the plugin's toolbar and panel with each button explained, so the stage can be learnt at a glance.

    python tools/thumbnail_stage/make_guide.py            # the stage open in Studio, in front
    -> store-assets/visual-review/thumbnail-stage/STAGE_GUIDE.png (and the shelf_*.png and set_overview.png shots)
"""
import json, os, sys

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
from build_stage import Studio, stage_studio, capture  # noqa: E402

OUT = os.path.join(ROOT, "store-assets", "visual-review", "thumbnail-stage")
FONT = "C:/Windows/Fonts/segoeui.ttf"
BOLD = "C:/Windows/Fonts/segoeuib.ttf"

# the panel, as plugin/init.server.luau lays it out: (section, hint, buttons, what they do)
PANEL = [
    ("POSE", "select an avatar", ["Standing", "Pick on shoulder", "Pick at side", "Swinging", "Cheering", "Pointing", "Shocked", "Look back"],
     "The body's pose. Look back turns the head to the camera\n(move the camera first) and keeps the body's pose."),
    ("FACE", "select an avatar", ["Smile", "Smug"], "Roblox's default Smile, or the smug face\nfrom the Titan thumbnail."),
    ("VARIANT", "select a pet", ["Normal", "Frosted", "Crystal", "Aurora", "Prismatic", "Celestial", "Eternal", "Absolute Zero"],
     "The game's own variant look: colours, particles,\nhalo, rays. Size, spot and ice are kept."),
    ("ICE", "select a pet", ["Clear ice", "Real ice", "Mid-shatter", "Remove ice"],
     "Freezes the pet in a block sized to it (its own\nlayer's block); the ice moves with the pet."),
    ("HAND PICKAXE", "avatar + tool (Ctrl-click)", ["Give tool", "Empty hands"],
     "Puts the selected tool from the TOOLS row in the\navatar's right hand, with the game's grip."),
    ("LIGHTING", "the whole scene", ["Bright day", "Golden sunset", "Aurora night", "Studio"],
     "Studio: dark background, key light, cyan and pink\nrim lights aimed at the selection."),
    ("SCENE", "", ["Frame guide", "Reset scene"],
     "Frame guide: the 16:9 frame, the top band for\n\"1 in X\", the small-tile area (off for the shot).\nReset: everything back on the shelf."),
]

SIM_ON = r'''
local svc = game:GetService("StudioDeviceSimulatorService")
pcall(function()
	if svc:GetDeviceAsync() ~= "hd_1080" then svc:SetDeviceAsync("hd_1080") task.wait(0.3) end
	svc:SetScalingModeAsync(Enum.DeviceSimulatorScalingMode.ActualResolution)
	task.wait(0.8)
end)
game:GetService("Selection"):Set({})
'''

# a view of the shelf: the camera placed from a row's sign (`anchor`, a row name; offsets in studs), every row sign's
# place on screen returned for the labels. anchor nil: the whole shelf (every row's floor).
VIEW = SIM_ON + r"""
local anchor, eyeOffset, atOffset, fov = ARGS
local cam = workspace.CurrentCamera
local shelf = workspace.ThumbnailStage.Shelf
local eye, at
if anchor then
	local sign = shelf[anchor].RowSign.Position * Vector3.new(1, 0, 1)
	eye, at = sign + eyeOffset, sign + atOffset
else
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, row in shelf:GetChildren() do
		local floor = row:FindFirstChild("RowFloor")
		if floor then
			lo, hi = lo:Min(floor.Position - floor.Size / 2), hi:Max(floor.Position + floor.Size / 2)
		end
	end
	local centre, span = (lo + hi) / 2 * Vector3.new(1, 0, 1), hi - lo
	at = centre
	eye = centre + Vector3.new(0, math.max(span.X, span.Z) * 0.75, math.max(span.X, span.Z) * 0.3)
end
cam.FieldOfView = fov
cam.CFrame = CFrame.lookAt(eye, at)
cam.Focus = CFrame.new(at)
task.wait(1.5)
local signs = {}
for _, row in shelf:GetChildren() do
	local sign = row:FindFirstChild("RowSign")
	if sign then
		local v, on = cam:WorldToViewportPoint(sign.Position)
		table.insert(signs, { row.Name, math.floor(v.X), math.floor(v.Y), on and v.X > -150 and v.X < 1800 and v.Y > 0 and v.Y < 1060 })
	end
end
return game:GetService("HttpService"):JSONEncode({ signs = signs })
"""

# (name, anchor row, eye offset, look-at offset, field of view, the rows labelled: name prefixes, None = all)
SHELF_SHOTS = [
    ("shelf_overview", None, None, None, 55, None),
    ("shelf_avatars_pets", "AVATARS", (60, 32, 20), (26, 0, -34), 42, ("AVATARS", "PETS")),
    ("shelf_ice_tools", "ICE: CLEAR", (70, 74, 66), (70, 0, -33), 58, ("ICE", "TOOLS")),
]

SET_VIEW = SIM_ON + r'''
local cam = workspace.CurrentCamera
cam.FieldOfView = 60
cam.CFrame = CFrame.lookAt(Vector3.new(0, 70, -260), Vector3.new(0, 0, -20))
cam.Focus = CFrame.new(0, 0, 0)
task.wait(1.5)
local v = cam:WorldToViewportPoint(Vector3.new(0, 0, 0))
local s = cam:WorldToViewportPoint(Vector3.new(-60, 0, -120))
return game:GetService("HttpService"):JSONEncode({ set = { math.floor(v.X), math.floor(v.Y) }, shelf = { math.floor(s.X), math.floor(s.Y) } })
'''


def font(size, bold=False):
    return ImageFont.truetype(BOLD if bold else FONT, size)


def tag(d, xy, text, size=26, fill=(255, 214, 80), ink=(20, 24, 34)):
    f = font(size, True)
    x, y = xy
    box = d.textbbox((x, y), text, font=f)
    d.rounded_rectangle([box[0] - 8, box[1] - 5, box[2] + 8, box[3] + 5], 6, fill=fill)
    d.text((x, y), text, font=f, fill=ink)


def panel_image(width=1010):
    bg, card, btn, text, dim = (46, 46, 46), (37, 37, 37), (64, 64, 64), (230, 230, 230), (150, 160, 175)
    rows = sum(1 + (len(b) + 1) // 2 for _, _, b, _ in PANEL)
    height = 230 + rows * 44 + len(PANEL) * 70
    im = Image.new("RGB", (width, height), bg)
    d = ImageDraw.Draw(im)
    # the toolbar
    d.rectangle([0, 0, width, 120], fill=(34, 34, 34))
    d.text((18, 10), "Plugins tab  >  Thumbnail Stage toolbar", font=font(22, True), fill=text)
    x = 18
    for name, note in [("Panel", "opens the panel below"), ("Frame Guide", "16:9 overlay on/off"), ("Reset Scene", "all back on the shelf")]:
        w = d.textbbox((0, 0), name, font=font(22, True))[2] + 30
        d.rounded_rectangle([x, 46, x + w, 82], 5, fill=btn, outline=(110, 110, 110))
        d.text((x + 15, 50), name, font=font(22, True), fill=text)
        d.text((x, 88), note, font=font(16), fill=dim)
        x += max(w, d.textbbox((0, 0), note, font=font(16))[2]) + 24
    y = 140
    d.text((18, y), "The Thumbnail Stage panel  (every button: one Ctrl+Z)", font=font(22, True), fill=text)
    y += 40
    col_w = 230
    for section, hint, buttons, note in PANEL:
        d.text((18, y), section, font=font(21, True), fill=text)
        hx = 18 + d.textbbox((0, 0), section, font=font(21, True))[2] + 12
        d.text((hx, y + 3), hint, font=font(17), fill=dim)
        y += 34
        top = y
        for i, b in enumerate(buttons):
            bx = 18 + (i % 2) * (col_w + 8)
            by = top + (i // 2) * 40
            d.rounded_rectangle([bx, by, bx + col_w, by + 32], 5, fill=btn)
            tw = d.textbbox((0, 0), b, font=font(18, True))[2]
            d.text((bx + (col_w - tw) / 2, by + 4), b, font=font(18, True), fill=text)
        bottom = top + ((len(buttons) + 1) // 2) * 40
        d.multiline_text((18 + 2 * col_w + 26, top + 2), note, font=font(16), fill=(200, 210, 225), spacing=4)
        y = max(bottom, top + 22 * (note.count("\n") + 1) + 8) + 18
    return im.crop((0, 0, width, y + 10))


def view_code(anchor, eye, at, fov):
    def v3(t):
        return "nil" if t is None else "Vector3.new(%s, %s, %s)" % t
    args = "%s, %s, %s, %s" % ("nil" if anchor is None else json.dumps(anchor), v3(eye), v3(at), fov)
    return VIEW.replace("ARGS", args)


def labelled(st, stage, name, anchor, eye, at, fov, rows):
    info = json.loads(st.luau(stage["id"], view_code(anchor, eye, at, fov)).replace('\\"', '"'))
    path = os.path.join(OUT, name + ".png")
    capture(st, stage, path)
    im = Image.open(path).convert("RGB")
    d = ImageDraw.Draw(im)
    for row, x, y, on in info["signs"]:
        if on and (rows is None or row.startswith(rows)):
            tag(d, (max(x + 10, 12), y - 18), row, 26 if rows is None else 34)
    return im


def main():
    os.makedirs(OUT, exist_ok=True)
    st = Studio()
    stage = stage_studio(st)
    shots = [labelled(st, stage, *shot) for shot in SHELF_SHOTS]
    set_info = json.loads(st.luau(stage["id"], SET_VIEW).replace('\\"', '"'))
    set_path = os.path.join(OUT, "set_overview.png")
    capture(st, stage, set_path)
    setv = Image.open(set_path).convert("RGB")
    d2 = ImageDraw.Draw(setv)
    tag(d2, (set_info["set"][0] - 120, set_info["set"][1] - 60), "THE OPEN SET (snow, hills, pines, mountains)", 30)
    tag(d2, (set_info["shelf"][0] - 60, set_info["shelf"][1] + 10), "PROPS SHELF", 30)

    panel = panel_image()
    # the frame guide as it shows in Studio (frame_guide.png: a screenshot of the viewport with the guide on, taken by
    # hand: the guide lives in Studio's CoreGui, which the viewport capture leaves out)
    guide_path = os.path.join(OUT, "frame_guide.png")
    guide = None
    if os.path.exists(guide_path):
        guide = Image.open(guide_path).convert("RGB")
        guide = guide.resize((panel.width, round(guide.height * panel.width / guide.width)), Image.LANCZOS)
    half = (960, 540)
    left_h = 80 + 1080 + 30 + 540 + 30 + 540 + 40
    right = 80 + panel.height + (60 + guide.height if guide else 0)
    W = 1920 + 40 + 40 + panel.width + 40
    H = max(left_h, right + 40)
    sheet = Image.new("RGB", (W, H), (24, 28, 38))
    sd = ImageDraw.Draw(sheet)
    sd.text((40, 18), "THUMBNAIL STAGE: the props shelf and the plugin", font=font(40, True), fill=(255, 255, 255))
    sheet.paste(shots[0], (40, 80))
    y2 = 80 + 1080 + 30
    sheet.paste(shots[1].resize(half, Image.LANCZOS), (40, y2))
    sheet.paste(shots[2].resize(half, Image.LANCZOS), (40 + 960, y2))
    y3 = y2 + 540 + 30
    sheet.paste(setv.resize(half, Image.LANCZOS), (40, y3))
    sd.multiline_text((40 + 960 + 30, y3 + 20), "\n".join([
        r"Open Documents\RobloxProjects\ThumbnailStage\ThumbnailStage.rbxl in Studio.",
        "Drag props from the shelf onto the set:",
        "    Move Ctrl+2, Rotate Ctrl+3, Scale Ctrl+4, copy Ctrl+D.",
        "Select an avatar or a pet, then press a button in the panel.",
        "Frame Guide on to compose, off for the screenshot.",
        "Ask Claude: \"capture the stage's current view at 1920x1080\".",
        "Reset Scene puts everything back on the shelf.",
        "Rebuild: python tools/thumbnail_stage/build_stage.py",
        "(README: tools/thumbnail_stage/README.md)",
    ]), font=font(25), fill=(225, 232, 245), spacing=14)
    x = 1920 + 80
    sheet.paste(panel, (x, 80))
    if guide:
        top = 80 + panel.height + 20
        sd.text((x, top), "Frame Guide on (turn it off for the screenshot)", font=font(24, True), fill=(255, 255, 255))
        sheet.paste(guide, (x, top + 40))
    path = os.path.join(OUT, "STAGE_GUIDE.png")
    sheet.save(path)
    print(path, sheet.size)


if __name__ == "__main__":
    main()
