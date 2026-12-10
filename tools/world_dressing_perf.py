"""world_dressing_perf.py - what the world's dressing costs on a busy server: tools/studio/busy_server_perf.luau on one
scene, run once before the dressing (main) and once after (the world-dressing branch), then compared.

    python tools/world_dressing_perf.py run before      # Studio running main's code
    python tools/world_dressing_perf.py run after       # Studio running the dressing
    python tools/world_dressing_perf.py compare         # the table (store-assets/visual-review/world-dressing/)

Before running: the Device Simulator on the phone (a custom "Phone 844x390", Fit to Window) set in Edit, then a solo
Play, Studio in front (in the background Studio draws at 15 fps). The scene: night for the server, the Christmas event
on, your pets the debug sample (one follows you, five wander in your plot after the dressing), every other plot a maxed
dummy plot (their pets wander too), seven stand-in players (StudioCrowd) round the plaza for the plaza views and at
the other plots for the plot views. Each run saves perf_<label>.json; the scene is put back after (the dummy plots
freed, the crowd gone, the cycle running).
"""
import argparse, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402

OUT = os.path.join(REPO, "store-assets", "visual-review", "world-dressing")

SETUP = r'''
local RS = game:GetService("ReplicatedStorage")
local me = game.Players.LocalPlayer
local function dbg(action, args)
	task.wait(0.25)
	return RS.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
end
workspace:SetAttribute("StudioCrowd", nil)
dbg("SetTutorialStep", { Step = 5 })
dbg("ChristmasSwitch", { State = "On" })
dbg("SetDayLook", { Look = "Night" })
dbg("SetBlockLevel", { Level = 400 })
dbg("PetsSample")
dbg("FillDummyPlots")
dbg("SendHome")
task.wait(5) -- (the wandering pets publish every 4 s)
workspace:SetAttribute("StudioCrowdAt", "%AT%")
workspace:SetAttribute("StudioCrowd", 7)
task.wait(5)
local dressing = workspace:FindFirstChild("WorldDressing")
local parts = 0
for _, d in workspace:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
	end
end
return string.format("parts %d, dressing %s", parts, if dressing then "built" else "none")
'''

CLEANUP = r'''
local RS = game:GetService("ReplicatedStorage")
local me = game.Players.LocalPlayer
workspace:SetAttribute("StudioCrowd", nil)
workspace:SetAttribute("StudioCrowdAt", nil)
RS.DebugRequest:InvokeServer("Run", { Action = "ClearDummyPlots", Target = me.UserId, Args = {}, Confirmed = true })
task.wait(0.3)
RS.DebugRequest:InvokeServer("Run", { Action = "SetDayLook", Target = me.UserId, Args = { Look = "Cycle" }, Confirmed = true })
return "clean"
'''


def run(label):
    mcp = StudioMcp()
    studios = json.loads(mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
    playing = [s for s in studios if s.get("mode") == "Play"]
    if not playing:
        sys.exit("No Studio in Play: start a solo Play first.")
    sid = playing[0]["id"]
    perf = open(os.path.join(HERE, "studio", "busy_server_perf.luau"), encoding="utf-8").read()

    def luau(code, timeout=300):
        return mcp.call("execute_luau", {"code": code, "datamodel_type": "Client", "studio_id": sid}, timeout)

    views = []
    try:
        for at in ("Plaza", "Plots"):
            scene = (luau(SETUP.replace("%AT%", at)) or "").strip()
            print(f"{at}: {scene}", flush=True)
            text = luau(perf.replace("%VIEWS%", at), 600)
            data = json.loads(re.search(r"\{.*\}", text, re.S).group(0))
            for view in data["Views"]:
                view["Scene"] = scene
                views.append(view)
                print("%-16s tris %8d  draws %5d  frame %5.1f ms  cpu %5.1f  gpu %5.1f  mem %6.0f MB  instances %d" % (
                    view["Name"], view["Triangles"], view["Drawcalls"], view["FrameMs"], view.get("RenderCpuMs", 0),
                    view.get("RenderGpuMs", 0), view.get("MemoryMb", 0), view.get("Instances", 0)), flush=True)
    finally:
        print(luau(CLEANUP))
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, f"perf_{label}.json"), "w", encoding="utf-8") as f:
        json.dump({"Label": label, "Views": views}, f, indent=1)


def compare():
    def load(label):
        with open(os.path.join(OUT, f"perf_{label}.json"), encoding="utf-8") as f:
            return {v["Name"]: v for v in json.load(f)["Views"]}
    before, after = load("before"), load("after")
    lines = ["| View | Draw calls | Triangles | Frame ms | Render CPU ms | Render GPU ms | Memory MB | Instances |",
             "| --- | --- | --- | --- | --- | --- | --- | --- |"]
    for name in before:
        a, b = before[name], after.get(name)
        if not b:
            continue

        def cell(key, fmt="%d", pct=True):
            x, y = a.get(key, 0), b.get(key, 0)
            text = (fmt % x) + " -> " + (fmt % y)
            if pct and x:
                text += " (%+.1f%%)" % ((y - x) / x * 100)
            return text
        lines.append(f"| {name} | {cell('Drawcalls')} | {cell('Triangles')} | {cell('FrameMs', '%.1f', False)} | "
                     f"{cell('RenderCpuMs', '%.1f', False)} | {cell('RenderGpuMs', '%.1f', False)} | "
                     f"{cell('MemoryMb', '%.0f')} | {cell('Instances')} |")
    text = "\n".join(lines)
    print(text)
    return text


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("what", choices=["run", "compare"])
    parser.add_argument("label", nargs="?", default="after")
    args = parser.parse_args()
    if args.what == "run":
        run(args.label)
    else:
        compare()


if __name__ == "__main__":
    main()
