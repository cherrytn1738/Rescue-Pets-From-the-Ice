"""codes_window_shots.py - review shots of the Codes window (its redesign: store-assets/visual-review/codes-redesign/figma/)
in every state, and the comparison sheet: the old window, the Figma target and the build.

    python tools/codes_window_shots.py                                   # PC (Device Simulator hd_1080 set in Edit)
    python tools/codes_window_shots.py --tag phone_844x390 --screen 844x390
    python tools/codes_window_shots.py --tag phone_667x375 --screen 667x375
    python tools/codes_window_shots.py --sheet                           # the sheet only, from the pictures taken

Needs a solo Play running (no window open), Studio in front. It forgets the save's redeemed codes (debug ResetCodes),
then for each state opens the window from the HUD's CODES button, types the code into the box and presses REDEEM the way
a gamepad does (selected, Return), waits for the tiles to land and captures:

    empty         nothing typed
    success       THAWED (a real code: its tile shows what it really gives)
    notfound      WINTR2026 (no such code)
    expired       LIKES1K (switched off until its likes milestone: reads as expired)
    alreadyused   THAWED again
    refused       WINTR2026 pressed twice inside the server's 1 s spacing: the second is refused (amber, "Try again
                  in a moment")

Each shot also says whether the whole window (the ticket hanging over its corner included) is inside the screen below
Roblox's top bar: the red rectangle a phone capture shows (UIKit's StudioScreenEdge).

Codes are rate-limited (1 s apart, 6 a minute), so it waits between them. Pictures: <tag>_<state>.jpg (the whole
screen, or the phone's part of it) and <tag>_<state>_window.png (the window alone, for the sheet), in
store-assets/visual-review/codes-redesign/. The sheet: CODES_REDESIGN.png.
"""
import argparse, base64, io, json, os, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402
from PIL import Image, ImageDraw, ImageFont  # noqa: E402
from titles_shots import PRELUDE  # noqa: E402

ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "store-assets", "visual-review", "codes-redesign")
FIGMA = os.path.join(OUT, "figma")
OLD = os.path.join(ROOT, "store-assets", "visual-review", "behind-windows", "codes_far_day.jpg")
CODES_BUTTON = "PlayerGui.HUD.Root.Menu.Grid.CodesButton"
WINDOW = "PlayerGui.CodesWindow.Root.Panel"
ROW = WINDOW + ".Box.Body.InputRow"
STATES = [("empty", None), ("success", "THAWED"), ("notfound", "WINTR2026"), ("expired", "LIKES1K"), ("alreadyused", "THAWED"),
          ("refused", "WINTR2026")]

# The window's bounds on the screen (the panel with the ticket and close button hanging over it), in viewport pixels.
BOUNDS = r'''
local panel = find("%WINDOW%")
if not panel then return "{}" end
local inset = GuiService:GetGuiInset().Y
local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
for _, item in { panel.Box, panel:FindFirstChild("CornerIcon"), panel.Close, panel:FindFirstChild("BoxLip") } do
	if item then
		local at, size = item.AbsolutePosition, item.AbsoluteSize
		if item.Rotation ~= 0 then -- (a turned picture's corners reach past its box)
			local turn = math.rad(math.abs(item.Rotation))
			local grown = size * (math.cos(turn) + math.sin(turn))
			at, size = at + size / 2 - grown / 2, grown
		end
		x0, y0 = math.min(x0, at.X), math.min(y0, at.Y)
		x1, y1 = math.max(x1, at.X + size.X), math.max(y1, at.Y + size.Y)
	end
end
local root = panel.Parent
local inside = x0 >= root.AbsolutePosition.X - 0.5 and y0 >= root.AbsolutePosition.Y - 0.5
	and x1 <= root.AbsolutePosition.X + root.AbsoluteSize.X + 0.5 and y1 <= root.AbsolutePosition.Y + root.AbsoluteSize.Y + 0.5
local view = workspace.CurrentCamera.ViewportSize
return game:GetService("HttpService"):JSONEncode({ x0 = x0, y0 = y0 + inset, x1 = x1, y1 = y1 + inset, vw = view.X, vh = view.Y,
	scale = panel.WindowScale.Scale, inside = inside })
'''.replace("%WINDOW%", WINDOW)


def shoot(args):
    os.makedirs(OUT, exist_ok=True)
    mcp = StudioMcp()
    studios = json.loads(mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
    sid = next(s["id"] for s in studios if s.get("mode") == "Play")

    def luau(code, wait=120):
        return str(mcp.call("execute_luau", {"code": PRELUDE + code, "datamodel_type": "Client", "studio_id": sid}, wait)).strip('"')

    def key(code):
        mcp.call("user_keyboard_input", {"datamodel_type": "Client", "studio_id": sid, "actions": [{"action": "keyPress", "key_code": code}]}, 60)

    def press(path):
        if luau(f'local node = find("{path}") if not node then return "missing" end GuiService.SelectedObject = node task.wait(0.2) return "ok"') != "ok":
            raise SystemExit(f"not found: {path}")
        key("Return")

    def close_windows():
        for _ in range(3):
            if luau('local c = openWindow() if c then GuiService.SelectedObject = c return "close" end return "none"') != "close":
                break
            key("Return")
            time.sleep(0.8)
        luau('GuiService.SelectedObject = nil return ""')

    def capture(name, bounds):
        result = mcp.request("tools/call", {"name": "screen_capture", "arguments": {"capture_id": name, "studio_id": sid}}, 120)
        png = next((base64.b64decode(i["data"]) for i in result.get("content", []) if i.get("type") == "image"), None)
        if not png:
            print("NO IMAGE", name, flush=True)
            return
        image = Image.open(io.BytesIO(png)).convert("RGB")
        k = image.width / bounds["vw"]  # (the capture may not be at the viewport's own resolution)
        screen = image
        if args.screen:  # the pretend phone screen: the viewport's top-left corner
            w, h = (int(v) for v in args.screen.split("x"))
            screen = image.crop((0, 0, round(w * k), round(h * k)))
        screen.save(os.path.join(OUT, name + ".jpg"), quality=90)
        pad = 6
        box = (max(0, round((bounds["x0"] - pad) * k)), max(0, round((bounds["y0"] - pad) * k)),
               min(image.width, round((bounds["x1"] + pad) * k)), min(image.height, round((bounds["y1"] + pad) * k)))
        image.crop(box).save(os.path.join(OUT, name + "_window.png"))
        print("saved", name, f"(window scale {bounds['scale']:.3f}, inside the screen below the top bar: "
              f"{'yes' if bounds['inside'] else 'NO'})", flush=True)

    if args.screen:
        w, h = args.screen.split("x")
        luau(f'workspace:SetAttribute("StudioScreenSize", Vector2.new({w}, {h})) task.wait(1) return "screen"')
    print(luau('return dbg("ResetCodes")'), flush=True)
    time.sleep(1.5)
    for state, code in STATES:
        close_windows()
        press(CODES_BUTTON)
        time.sleep(0.8)
        if code:
            time.sleep(1.2 if state != "refused" else 11)  # (the server takes one attempt a second, six a minute)
            luau(f'find("{ROW}.CodeBox").Text = "{code}" task.wait(0.2) return ""')
            press(ROW + ".RedeemButton")
            if state == "refused":
                time.sleep(0.15)
                press(ROW + ".RedeemButton")  # (inside the 1 s spacing: refused)
            time.sleep(1.6)  # (the tiles pop in, the shake settles)
        luau('GuiService.SelectedObject = nil task.wait(0.3) return ""')
        bounds = json.loads(luau(BOUNDS) or "{}")
        capture(f"{args.tag}_{state}", bounds)
    close_windows()
    luau('workspace:SetAttribute("StudioScreenSize", nil) return "clean"')


def label(draw, xy, text, size=34):
    try:
        font = ImageFont.truetype("arialbd.ttf", size)
    except OSError:
        font = ImageFont.load_default()
    draw.text(xy, text, fill=(235, 242, 255), font=font)


def fit(image, width, height):
    image = image.copy()
    image.thumbnail((width, height), Image.LANCZOS)
    return image


def sheet():
    """Row 1: the old window, the Figma target and the build, each at PC (Empty). Row 2: the Figma states, then the
    build's five states. Row 3: the build on both phones (Success, the tallest)."""
    width, gap, head = 3 * 900 + 4 * 30, 30, 60
    old = Image.open(OLD).convert("RGB")
    target = Image.open(os.path.join(FIGMA, "codes_window_pc.png")).convert("RGB")
    build = Image.open(os.path.join(OUT, "pc_empty.jpg")).convert("RGB")
    states = Image.open(os.path.join(FIGMA, "codes_window_states.png")).convert("RGB")
    mine = [Image.open(os.path.join(OUT, f"pc_{state}_window.png")).convert("RGB") for state, _ in STATES]
    phones = [Image.open(os.path.join(OUT, f"{tag}_success.jpg")).convert("RGB") for tag in ("phone_844x390", "phone_667x375")]

    row1 = [fit(i, 900, 507) for i in (old, target, build)]
    states_fit = fit(states, width - 2 * gap, 600)
    cell = (width - gap * (len(mine) + 1)) // len(mine)
    mine_fit = [fit(i, cell, 520) for i in mine]
    phones_fit = [fit(i, (width - 3 * gap) // 2, 600) for i in phones]
    height = (head + 507 + gap) + (head + states_fit.height + gap) + (head + max(i.height for i in mine_fit) + gap) \
        + (head + max(i.height for i in phones_fit) + gap) + gap
    canvas = Image.new("RGB", (width, height), (14, 20, 34))
    draw = ImageDraw.Draw(canvas)
    y = gap
    for i, (image, name) in enumerate(zip(row1, ("OLD WINDOW", "FIGMA TARGET", "BUILD (PC, 1920x1080)"))):
        x = gap + i * (900 + gap)
        label(draw, (x, y), name)
        canvas.paste(image, (x, y + head))
    y += head + 507 + gap
    label(draw, (gap, y), "FIGMA: EMPTY, SUCCESS (example rewards), NOT FOUND, ALREADY USED")
    canvas.paste(states_fit, (gap, y + head))
    y += head + states_fit.height + gap
    label(draw, (gap, y), "BUILD (PC): EMPTY, SUCCESS (THAWED's one real reward: the big tile), NOT FOUND, EXPIRED, ALREADY USED, REFUSED")
    for i, image in enumerate(mine_fit):
        canvas.paste(image, (gap + i * (cell + gap), y + head))
    y += head + max(i.height for i in mine_fit) + gap
    label(draw, (gap, y), "BUILD ON PHONES: 844x390 AND 667x375 (SUCCESS, THE TALLEST STATE)")
    for i, image in enumerate(phones_fit):
        canvas.paste(image, (gap + i * ((width - 3 * gap) // 2 + gap), y + head))
    path = os.path.join(OUT, "CODES_REDESIGN.png")
    canvas.save(path)
    print("sheet", path)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--tag", default="pc")
    parser.add_argument("--screen", default="", help="WxH: the client's StudioScreenSize (a phone)")
    parser.add_argument("--sheet", action="store_true", help="only build the comparison sheet")
    args = parser.parse_args()
    if not args.sheet:
        shoot(args)
    if args.sheet or all(os.path.exists(os.path.join(OUT, f"{t}_success.jpg")) for t in ("pc", "phone_844x390", "phone_667x375")):
        sheet()


if __name__ == "__main__":
    main()
