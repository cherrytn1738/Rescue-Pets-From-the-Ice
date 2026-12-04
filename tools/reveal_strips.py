"""reveal_strips.py - frame strips of the rescue reveal (RescueReveal) for review: for each rarity, it replays the
cutscene on your block (debug "RevealReplay": nothing is rescued), pins its clock frame by frame (the client's
Workspace attribute StudioRevealAt, Studio only) and saves a picture of each, then one strip per reveal.

    python tools/reveal_strips.py                         # Common, Rare, Epic, Mythic; without and with luck
    python tools/reveal_strips.py Mythic --luck On --tag phone_844x390

Needs a solo Play running at your plot (no window open), Studio in front. Pictures go to
store-assets/visual-review/rescue-reveal/<rarity>_<luck>[_tag]_<n>.jpg and the strip <rarity>_<luck>[_tag].jpg.
After the burst the pieces, the creature and the "1 in X" run on their own clocks, so those frames are a few tenths of
a second apart in real time.
"""
import argparse, base64, io, json, os, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402
from PIL import Image  # noqa: E402

OUT = os.path.join(os.path.dirname(HERE), "store-assets", "visual-review", "rescue-reveal")
# the cutscene's times to show (RevealConfig: Break, Seconds), as shares of the time to the break, then after it
SCENES = {"Common": (1.45, 2.6), "Uncommon": (1.6, 2.8), "Rare": (2.4, 4.0), "Epic": (3.1, 5.0), "Legendary": (4.6, 7.5), "Mythic": (4.9, 8.0)}

START = r'''
local RS = game:GetService("ReplicatedStorage")
local me = game.Players.LocalPlayer
workspace:SetAttribute("StudioRevealAt", 0)
RS.DebugRequest:InvokeServer("Run", { Action = "RevealReplay", Target = me.UserId, Args = { Rarity = "%RARITY%", Luck = "%LUCK%" }, Confirmed = true })
task.wait(0.5)
return "started"
'''
PIN = 'workspace:SetAttribute("StudioRevealAt", %T%) task.wait(%WAIT%) return "pinned"'
END = 'workspace:SetAttribute("StudioRevealAt", nil) task.wait(%WAIT%) return "free"'


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("rarities", nargs="*", default=["Common", "Rare", "Epic", "Mythic"])
    parser.add_argument("--luck", choices=["On", "Off", "Both"], default="Both")
    parser.add_argument("--tag", default="")
    args = parser.parse_args()
    os.makedirs(OUT, exist_ok=True)
    mcp = StudioMcp()
    studios = json.loads(mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
    sid = next(s["id"] for s in studios if s.get("mode") == "Play")

    def luau(code):
        return mcp.call("execute_luau", {"code": code, "datamodel_type": "Client", "studio_id": sid}, 120)

    def capture(name):
        result = mcp.request("tools/call", {"name": "screen_capture", "arguments": {"capture_id": name, "studio_id": sid}}, 120)
        png = next((base64.b64decode(i["data"]) for i in result.get("content", []) if i.get("type") == "image"), None)
        return Image.open(io.BytesIO(png)).convert("RGB") if png else None

    lucks = ["Off", "On"] if args.luck == "Both" else [args.luck]
    for rarity in args.rarities:
        brk, total = SCENES[rarity]
        for luck in lucks:
            name = f"{rarity.lower()}_{'luck' if luck == 'On' else 'noluck'}" + (f"_{args.tag}" if args.tag else "")
            luau(START.replace("%RARITY%", rarity).replace("%LUCK%", luck))
            frames = []
            # before the break: the cracks spreading, the camera in, the still beat; then the burst and the reveal
            for t in (0.1, brk * 0.45, brk * 0.85, brk - 0.05):
                luau(PIN.replace("%T%", f"{t:.2f}").replace("%WAIT%", "0.3"))
                frames.append(capture(f"{name}_{len(frames)}"))
            luau(PIN.replace("%T%", f"{brk + 0.05:.2f}").replace("%WAIT%", "0.25"))
            frames.append(capture(f"{name}_{len(frames)}"))
            luau(END.replace("%WAIT%", "0.6"))
            frames.append(capture(f"{name}_{len(frames)}"))
            frames.append(capture(f"{name}_{len(frames)}"))
            luau('task.wait(%s) return "done"' % max(0.5, total - brk))
            frames = [f for f in frames if f]
            for i, frame in enumerate(frames):
                frame.save(os.path.join(OUT, f"{name}_{i}.jpg"), quality=88)
            width = 480
            thumbs = [f.resize((width, int(f.height * width / f.width))) for f in frames]
            strip = Image.new("RGB", (width * len(thumbs), thumbs[0].height), "black")
            for i, thumb in enumerate(thumbs):
                strip.paste(thumb, (i * width, 0))
            strip.save(os.path.join(OUT, name + ".jpg"), quality=88)
            print(f"{name}: {len(frames)} frames", flush=True)
            time.sleep(1.5)
    luau('workspace:SetAttribute("StudioRevealAt", nil) return "clean"')


if __name__ == "__main__":
    main()
