"""grand_strips.py - frame strips of the grand reveal (Legendary and Mythic: RescueReveal, GrandReveal, RouletteView) for
review: for each case it replays the reveal on your block (debug "RevealReplay": nothing is rescued), pins its clock
(the client's Workspace attribute StudioRevealAt, Studio only) at the moments that matter (RouletteRules.GrandTimeline:
the build-up with its beams, the break, the tease, the silence, the slam, the title, a rung, the creature rising, its
flourish, the tilt-up, the bars leaving) and saves a picture of each, then one strip per case.

    python tools/grand_strips.py                       # every case below
    python tools/grand_strips.py wyrm kitsune --tag phone_844x390
    python tools/grand_strips.py --last 2          # retake only each strip's last 2 frames (the rest from disk)

Needs a solo Play running at your plot (no window open), Studio in front. Pictures go to
store-assets/visual-review/roulette/legendary/<case>[_tag]_<n>.jpg and the strip <case>[_tag].jpg. (The world's
particles and the giants' flourish run on real time while the clock is pinned: a still shows them a moment later.)
"""
import argparse, base64, io, json, os, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402
from PIL import Image  # noqa: E402

OUT = os.path.join(os.path.dirname(HERE), "store-assets", "visual-review", "roulette", "legendary")
# case: (creature, variant, ladder rung ("Real" = its own odds))
CASES = {
    "wyrm": ("FrostDragonHatchling", "Normal", "Real"),  # Legendary
    "phoenix": ("SnowPhoenix", "Normal", "Real"),  # Legendary
    "kitsune": ("AuroraFox", "Normal", "Real"),  # Mythic
    "titan": ("SpiritWhale", "Normal", "Real"),  # Mythic
}

START = r'''
local RS = game:GetService("ReplicatedStorage")
local me = game.Players.LocalPlayer
workspace:SetAttribute("StudioRevealAt", 0)
local r = RS.DebugRequest:InvokeServer("Run", { Action = "RevealReplay", Target = me.UserId,
	Args = { Creature = "%CREATURE%", Variant = "%VARIANT%", Rung = "%RUNG%", Mode = "Full", Luck = "Off" }, Confirmed = true })
task.wait(0.8)
local RouletteRules = require(RS.RouletteRules)
local CreatureConfig = require(RS.CreatureConfig)
local number, word = string.match(r and r.message or "", "1 in ([%d,%.]+)%s*(%a*)%)$")
local scale = ({ million = 1e6, billion = 1e9, trillion = 1e12 })[word or ""] or 1
local oneIn = number and tonumber((string.gsub(number, ",", ""))) * scale
local kind = CreatureConfig.Get("%CREATURE%").Rarity
local line = RouletteRules.GrandTimeline(kind, RouletteRules.LadderTier(oneIn))
local times = { 0.4, line.Pulses[3] + 0.2, line.Break - 0.1, line.Break + 0.2, line.Tease + 0.1, line.NearMiss + 0.3,
	line.Slam + 0.06, line.Slam + 0.45, line.Slam + 1.0 }
if line.Rungs[1] then table.insert(times, line.Rungs[1] + 0.15) end
for _, extra in { 0.35, 0.9, 1.6, line.Leave - line.Reveal - 0.1, line.Leave - line.Reveal + 0.2 } do
	table.insert(times, line.Reveal + extra)
end
local out = {}
for _, t in times do table.insert(out, string.format("%.3f", t)) end
return (r and r.message or "?") .. "|" .. table.concat(out, ",")
'''
PIN = 'workspace:SetAttribute("StudioRevealAt", %T%) task.wait(%WAIT%) return "pinned"'
END = 'workspace:SetAttribute("StudioRevealAt", nil) task.wait(%WAIT%) return "free"'


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("cases", nargs="*", default=list(CASES))
    parser.add_argument("--tag", default="")
    parser.add_argument("--last", type=int, default=0, help="retake only the last N frames, keep the others on disk")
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

    for case in args.cases:
        creature, variant, rung = CASES[case]
        name = case + (f"_{args.tag}" if args.tag else "")
        reply = luau(START.replace("%CREATURE%", creature).replace("%VARIANT%", variant).replace("%RUNG%", rung))
        message, _, times = str(reply).strip('"').rpartition("|")
        print(f"{name}: {message}", flush=True)
        moments = [float(x) for x in times.split(",") if x]
        first = len(moments) - args.last if args.last else 0
        for i, t in enumerate(moments):
            if i < first:
                continue
            luau(PIN.replace("%T%", f"{t:.3f}").replace("%WAIT%", "0.3"))
            frame = capture(f"{name}_{i}")
            if frame:
                frame.save(os.path.join(OUT, f"{name}_{i}.jpg"), quality=88)
        luau(END.replace("%WAIT%", "3"))
        frames = [Image.open(os.path.join(OUT, f"{name}_{i}.jpg")) for i in range(len(moments)) if os.path.exists(os.path.join(OUT, f"{name}_{i}.jpg"))]
        if frames:
            width, columns = 420, 5
            thumbs = [f.resize((width, int(f.height * width / f.width))) for f in frames]
            rows = (len(thumbs) + columns - 1) // columns
            strip = Image.new("RGB", (width * columns, thumbs[0].height * rows), "black")
            for i, thumb in enumerate(thumbs):
                strip.paste(thumb, ((i % columns) * width, (i // columns) * thumbs[0].height))
            strip.save(os.path.join(OUT, name + ".jpg"), quality=88)
        print(f"{name}: {len(frames)} frames", flush=True)
        time.sleep(1.0)
    luau('workspace:SetAttribute("StudioRevealAt", nil) return "clean"')


if __name__ == "__main__":
    main()
