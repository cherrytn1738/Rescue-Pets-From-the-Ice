"""bar_chip_strips.py - proof pictures of the block bar chipping: 8 frames, 0.03 s apart, after one tap.

    python tools/bar_chip_strips.py                 # the fill at about 80, 50 and 10%
    python tools/bar_chip_strips.py 80              # one

Before running: a solo Play running, Studio in front with a viewport of at least 1920x1080 for full-size pictures
(Studio's Device Simulator on HD 1080, Actual Resolution), "Enable Studio as MCP server" on.

A screen capture takes about a second, so the bar's own clock is frozen (the Studio switch StudioBarFreeze) and moved
on 0.03 s at a time (StudioBarStep) between captures. For each fill level it sets the block's HP (debug SetBlockHp on a
level 40 block), taps once (gamepad R2), and for each frame logs the screen position of every chunk and flake next to
the fill's edge and the two ends, then crops the bar from each capture into store-assets/visual-review/ui/
bar_chip_<percent>.jpg (the frames top to bottom). The switches are cleared at the end.
"""
import base64, io, json, os, re, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402

OUT = os.path.join(REPO, "store-assets", "visual-review", "ui")
FRAMES, STEP = 8, 0.03

SETUP = r'''
local me = game.Players.LocalPlayer
local RS = game:GetService("ReplicatedStorage")
local function dbg(a, args) task.wait(0.3) return RS.DebugRequest:InvokeServer("Run", { Action = a, Target = me.UserId, Args = args or {}, Confirmed = true }) end
workspace:SetAttribute("StudioBarFreeze", nil)
workspace:SetAttribute("StudioBarStep", nil)
if me:GetAttribute("BarStripsReady") ~= true then
	me:SetAttribute("BarStripsReady", true)
	dbg("SetTutorialStep", { Step = 5 })
	dbg("RemovePass", { Pass = "AutoPick" })
	dbg("SetBlockLevel", { Level = 40 })
	task.wait(3)
	dbg("SendHome")
	task.wait(2)
end
dbg("SetBlockHp", { Percent = %PCT% })
task.wait(2.5) -- (the fill catches up)
workspace:SetAttribute("StudioBarFreeze", true)
task.wait(0.2)
return "frozen"
'''

# Where everything is now, in capture pixels (the GUI inset added back).
PROBE = r'''
local GuiService = game:GetService("GuiService")
local me = game.Players.LocalPlayer
local bar = me.PlayerGui.HUD.Root.BlockBar
local inset = GuiService:GetGuiInset().Y
local fill = bar.Bar.Track.Fill
local function centre(g) return { math.floor(g.AbsolutePosition.X + g.AbsoluteSize.X / 2 + 0.5), math.floor(g.AbsolutePosition.Y + g.AbsoluteSize.Y / 2 + inset + 0.5) } end
local result = {
	Bar = { bar.AbsolutePosition.X, bar.AbsolutePosition.Y + inset, bar.AbsoluteSize.X, bar.AbsoluteSize.Y },
	Edge = math.floor(fill.AbsolutePosition.X + fill.AbsoluteSize.X + 0.5),
	BarBottom = math.floor(bar.Bar.Track.AbsolutePosition.Y + bar.Bar.Track.AbsoluteSize.Y + inset + 0.5),
	BadgeRight = math.floor(bar.LevelBadge.AbsolutePosition.X + bar.LevelBadge.AbsoluteSize.X + 0.5),
	IconLeft = math.floor(bar.Creature.AbsolutePosition.X + 0.5),
	Chunks = {}, Flakes = {},
}
for _, c in bar.Bar.Chips:GetChildren() do
	if c:IsA("Frame") and c.Visible and c.BackgroundTransparency < 0.98 then
		table.insert(if string.sub(c.Name, 1, 5) == "Chunk" then result.Chunks else result.Flakes, centre(c))
	end
end
local step = %STEP%
if step > 0 then
	workspace:SetAttribute("StudioBarStep", step)
	task.wait(0.15) -- (the bar takes the step on its next frame)
end
return game:GetService("HttpService"):JSONEncode(result)
'''

CLEAR = r'''
workspace:SetAttribute("StudioBarFreeze", nil)
workspace:SetAttribute("StudioBarStep", nil)
return "cleared"
'''


def main():
    percents = [int(a) for a in sys.argv[1:]] or [80, 50, 10]
    mcp = StudioMcp()
    studios = json.loads(mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
    playing = [s for s in studios if s.get("mode") == "Play"]
    if not playing:
        sys.exit("No Studio in Play: start a solo Play first.")
    sid = playing[0]["id"]
    luau = lambda code: mcp.call("execute_luau", {"code": code, "datamodel_type": "Client", "studio_id": sid}, 120)
    from PIL import Image, ImageDraw
    try:
        for pct in percents:
            print(f"== fill {pct}%: {luau(SETUP.replace('%PCT%', str(pct)))}")
            mcp.call("user_keyboard_input", {"actions": [{"action": "keyPress", "key_code": "ButtonR2"}, {"action": "wait", "wait_time_ms": 300}],
                                             "datamodel_type": "Client", "studio_id": sid}, 60)
            crops, region = [], None
            for frame in range(FRAMES):
                # the positions now, the picture now, then the next step
                info = json.loads(re.search(r"\{.*\}", luau(PROBE.replace("%STEP%", "0")), re.S).group(0))
                result = mcp.request("tools/call", {"name": "screen_capture", "arguments": {"capture_id": f"strip{pct}_{frame}", "studio_id": sid}}, 120)
                png = next((base64.b64decode(i["data"]) for i in result.get("content", []) if i.get("type") == "image"), None)
                luau(PROBE.replace("%STEP%", str(STEP)))
                chunks = " ".join(f"({x},{y})" for x, y in info["Chunks"]) or "-"
                flakes = " ".join(f"({x},{y})" for x, y in info["Flakes"]) or "-"
                print(f"  t={frame * STEP:.2f}s edge x={info['Edge']} (badge ends x={info['BadgeRight']}, icon starts x={info['IconLeft']}, "
                      f"bar bottom y={info['BarBottom']}) chunks {chunks} flakes {flakes}", flush=True)
                if not png:
                    continue
                image = Image.open(io.BytesIO(png)).convert("RGB")
                if region is None:
                    x, y, w, h = (int(round(v)) for v in info["Bar"])
                    region = (x - 10, max(0, y - 20), x + w + 10, y + h + 45)
                crop = image.crop(region).resize(((region[2] - region[0]) * 2, (region[3] - region[1]) * 2), Image.LANCZOS)
                ImageDraw.Draw(crop).text((8, 6), f"t = {frame * STEP:.2f} s", fill=(255, 255, 255))
                crops.append(crop)
            if crops:
                strip = Image.new("RGB", (crops[0].width, sum(c.height for c in crops)), "black")
                y = 0
                for c in crops:
                    strip.paste(c, (0, y))
                    y += c.height
                path = os.path.join(OUT, f"bar_chip_{pct}.jpg")
                strip.save(path, "JPEG", quality=92)
                print(f"  saved {os.path.relpath(path, REPO)}")
            luau(CLEAR)
            time.sleep(0.5)
    finally:
        print(luau(CLEAR))


if __name__ == "__main__":
    main()
