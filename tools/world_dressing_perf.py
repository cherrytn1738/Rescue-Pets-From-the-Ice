"""world_dressing_perf.py - what the world's dressing costs on a busy server: tools/studio/busy_server_perf.luau on one
scene, run once before the dressing (main) and once after (the world-dressing branch), then compared.

    python tools/world_dressing_perf.py run before      # Studio running main's code
    python tools/world_dressing_perf.py run after       # Studio running the dressing
    python tools/world_dressing_perf.py compare         # the table (store-assets/visual-review/world-dressing/)
    python tools/world_dressing_perf.py ab              # one session, each view with the dressing and without it

`ab` is the fair measure when the save has changed since the "before" run (more buildings on your plot, another
window open): it sets up the same scene, then measures each view twice over with the dressing shown and with it taken
out on this client (Workspace.WorldDressing and the client-built PlotPets, PadDressing, Wildlife, Snowfall, WindGust),
and saves perf_ab.json.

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
dbg("SetTutorialStep", { Step = 6 })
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

AB = r'''
local RunService = game:GetService("RunService")
local SceneAnalysisService = game:GetService("SceneAnalysisService")
local MapConfig = require(game:GetService("ReplicatedStorage").MapConfig)
local HttpService = game:GetService("HttpService")
local me = game.Players.LocalPlayer
local index = me:GetAttribute("PlotIndex") or 1
local tap = MapConfig.PlotPoint(index, MapConfig.TapSpot.X, MapConfig.TapSpot.Z, 4)
local VIEWS = {
	Plaza = {
		{ "plaza_crowd", Vector3.new(0, 4, 40), Vector3.new(-8, 12, 46), Vector3.new(0, 6, 0) },
		{ "plaza_from_rim", Vector3.new(-30, 4, 52), Vector3.new(-56, 22, 74), Vector3.new(0, 10, 0) },
	},
	Plots = {
		{ "plot_tapping", tap, tap + (tap - MapConfig.PlotPoint(index, 0, 0, 4)).Unit * 14 + Vector3.new(0, 7, 0), MapConfig.PlotPoint(index, 0, 0, 6) },
		{ "plots_across", tap, MapConfig.PlotPoint(index, -30, 80, 40), MapConfig.PlotPoint(index, 60, -40, 0) },
	},
}
local camera = workspace.CurrentCamera
local eye, target
local connection = RunService.RenderStepped:Connect(function()
	if eye then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(eye, target)
	end
end)
local function measure()
	local triangles, drawcalls = 0, 0
	for _ = 1, 2 do
		task.wait(1.5)
		local ok, composition = pcall(function()
			return SceneAnalysisService:GetTriangleCompositionAsync()
		end)
		if ok and composition then
			for _, pass in composition.Children or {} do
				if pass.Name ~= "Shadows" and pass.Name ~= "UI" then
					triangles += pass.Sizes.Triangles
					drawcalls += pass.Sizes.Drawcalls
				end
			end
		end
	end
	return math.floor(triangles / 2), math.floor(drawcalls / 2)
end
local function dressing()
	local list = { workspace:FindFirstChild("WorldDressing") }
	local effects = workspace:FindFirstChild("ClientEffects")
	for _, name in { "PlotPets", "PadDressing", "Wildlife", "Snowfall", "WindGust" } do
		local found = effects and effects:FindFirstChild(name)
		if found then
			table.insert(list, found)
		end
	end
	return list
end
local hold = Instance.new("Folder")
hold.Name = "PerfHold"
hold.Parent = game:GetService("ReplicatedStorage")
local results = {}
for _, view in VIEWS["%AT%"] do
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = false
		root.CFrame = CFrame.lookAt(view[2], Vector3.new(view[4].X, view[2].Y, view[4].Z))
		task.wait(0.2)
		root.Anchored = true
	end
	eye, target = view[3], view[4]
	task.wait(2)
	local withT, withD = measure()
	local parents = {}
	for _, group in dressing() do
		parents[group] = group.Parent
		group.Parent = hold
	end
	local withoutT, withoutD = measure()
	for group, parent in parents do
		group.Parent = parent
	end
	table.insert(results, { Name = view[1], With = { Triangles = withT, Drawcalls = withD }, Without = { Triangles = withoutT, Drawcalls = withoutD } })
end
connection:Disconnect()
hold:Destroy()
local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
if root then
	root.Anchored = false
end
camera.CameraType = Enum.CameraType.Custom
return HttpService:JSONEncode(results)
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


def ab():
    mcp = StudioMcp()
    studios = json.loads(mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
    playing = [s for s in studios if s.get("mode") == "Play"]
    if not playing:
        sys.exit("No Studio in Play: start a solo Play first.")
    sid = playing[0]["id"]

    def luau(code, timeout=300):
        return mcp.call("execute_luau", {"code": code, "datamodel_type": "Client", "studio_id": sid}, timeout)

    views = []
    try:
        for at in ("Plaza", "Plots"):
            print(f"{at}: {(luau(SETUP.replace('%AT%', at)) or '').strip()}", flush=True)
            text = luau(AB.replace("%AT%", at), 600)
            views += json.loads(re.search(r"\[.*\]", text, re.S).group(0))
    finally:
        print(luau(CLEANUP))
    lines = ["| View | Draw calls without -> with | Triangles without -> with |", "| --- | --- | --- |"]
    for v in views:
        a, b = v["Without"], v["With"]

        def cell(key):
            x, y = a[key], b[key]
            return f"{x:,} -> {y:,} ({(y - x) / x * 100:+.1f}%)" if x else f"{x} -> {y}"
        lines.append(f"| {v['Name']} | {cell('Drawcalls')} | {cell('Triangles')} |")
    print(chr(10).join(lines))
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, "perf_ab.json"), "w", encoding="utf-8") as f:
        json.dump({"Views": views}, f, indent=1)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("what", choices=["run", "compare", "ab"])
    parser.add_argument("label", nargs="?", default="after")
    args = parser.parse_args()
    if args.what == "run":
        run(args.label)
    elif args.what == "ab":
        ab()
    else:
        compare()


if __name__ == "__main__":
    main()
