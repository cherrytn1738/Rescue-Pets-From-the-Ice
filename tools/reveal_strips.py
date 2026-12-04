"""reveal_strips.py - frame strips of the roulette reveal (RescueReveal, RouletteView) for review: for each case it
replays the reveal on your block (debug "RevealReplay": nothing is rescued), pins its clock frame by frame (the client's
Workspace attribute StudioRevealAt, Studio only) at the moments that matter (RouletteRules.Timeline: the bars, the
build-up, the break, the roulette, the landing, each rung, the reveal, the bars leaving) and saves a picture of each,
then one strip per case.

    python tools/reveal_strips.py                       # every case below
    python tools/reveal_strips.py common_quick aurora_rare --tag phone_844x390

Needs a solo Play running at your plot (no window open), Studio in front. Pictures go to
store-assets/visual-review/roulette/<case>[_tag]_<n>.jpg and the strip <case>[_tag].jpg.
"""
import argparse, base64, io, json, os, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402
from PIL import Image  # noqa: E402

OUT = os.path.join(os.path.dirname(HERE), "store-assets", "visual-review", "roulette")
# case: (creature, variant, ladder rung ("Real" = its own odds), version)
CASES = {
    "common_quick": ("SnowBunny", "Normal", "0", "Quick"),
    "common_full": ("SnowBunny", "Normal", "0", "Full"),
    "crystal_common": ("SnowBunny", "Crystal", "3", "Full"),  # "Super Lucky!"
    "epic": ("MiniYeti", "Normal", "Real", "Full"),
    "aurora_rare": ("PolarBearCub", "Aurora", "4", "Full"),  # "Ultra Lucky!"
    "absolute_zero_titan": ("SpiritWhale", "AbsoluteZero", "Real", "Full"),  # "ABSOLUTE ZERO!"
}

START = r'''
local RS = game:GetService("ReplicatedStorage")
local me = game.Players.LocalPlayer
workspace:SetAttribute("StudioRevealAt", 0)
local r = RS.DebugRequest:InvokeServer("Run", { Action = "RevealReplay", Target = me.UserId,
	Args = { Creature = "%CREATURE%", Variant = "%VARIANT%", Rung = "%RUNG%", Mode = "%MODE%", Luck = "On" }, Confirmed = true })
task.wait(0.8)
-- the moments to show, from the same rules the reveal uses (the result's 1 in X is in the debug reply)
local RouletteRules = require(RS.RouletteRules)
local RouletteConfig = require(RS.RouletteConfig)
local number, word = string.match(r and r.message or "", "1 in ([%d,%.]+)%s*(%a*)%)$")
local scale = ({ million = 1e6, billion = 1e9, trillion = 1e12, quadrillion = 1e15 })[word or ""] or 1
local oneIn = number and tonumber((string.gsub(number, ",", ""))) * scale
local times = {}
if "%MODE%" == "Quick" then
	local q = RouletteConfig.Quick
	times = { 0.04, q.Pop, q.Pop + q.Fill * 0.5, q.Pop + q.Fill + 0.05, q.Pop + q.Fill + q.Hold + q.Fade * 0.5 }
else
	local tier = RouletteRules.LadderTier(oneIn)
	local line = RouletteRules.Timeline(tier)
	times = { 0.2, line.Break - 0.05, line.Break + 0.12, line.Steps[math.floor(#line.Steps / 2)] + 0.02, line.Landed + 0.05 }
	for rung, at in line.Rungs do
		if rung == 1 or rung == #line.Rungs or rung == math.floor((#line.Rungs + 1) / 2) then
			table.insert(times, at + 0.15)
		end
	end
	table.insert(times, line.Reveal + RouletteConfig.Timing.Fill + 0.2)
	table.insert(times, line.Leave + 0.17)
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
        creature, variant, rung, mode = CASES[case]
        name = case + (f"_{args.tag}" if args.tag else "")
        reply = luau(START.replace("%CREATURE%", creature).replace("%VARIANT%", variant).replace("%RUNG%", rung).replace("%MODE%", mode))
        message, _, times = str(reply).strip('"').rpartition("|")
        print(f"{name}: {message}", flush=True)
        frames = []
        for t in [float(x) for x in times.split(",") if x]:
            luau(PIN.replace("%T%", f"{t:.3f}").replace("%WAIT%", "0.35"))
            frames.append(capture(f"{name}_{len(frames)}"))
        luau(END.replace("%WAIT%", "1.5"))
        frames = [f for f in frames if f]
        for i, frame in enumerate(frames):
            frame.save(os.path.join(OUT, f"{name}_{i}.jpg"), quality=88)
        if frames:
            width = 420
            thumbs = [f.resize((width, int(f.height * width / f.width))) for f in frames]
            strip = Image.new("RGB", (width * len(thumbs), thumbs[0].height), "black")
            for i, thumb in enumerate(thumbs):
                strip.paste(thumb, (i * width, 0))
            strip.save(os.path.join(OUT, name + ".jpg"), quality=88)
        print(f"{name}: {len(frames)} frames", flush=True)
        time.sleep(1.0)
    luau('workspace:SetAttribute("StudioRevealAt", nil) return "clean"')


if __name__ == "__main__":
    main()
