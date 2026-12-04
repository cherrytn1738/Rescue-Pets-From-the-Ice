"""tool_aura_perf.py - what the tools' held auras (ToolAura) cost on a busy server: tools/studio/busy_server_perf.luau with
and without them, everything else the same.

    python tools/tool_aura_perf.py              # 10 stand-ins (tiers 14-18), you holding the Starbreaker
    python tools/tool_aura_perf.py --crowd 7 --tier 16

Before running: the Device Simulator on the phone (a custom "Phone 844x390", Fit to Window) set in Edit, then a solo
Play, Studio in front. The script sets night for the server, lends the stand-in crowd the tool templates 14-18 (debug
"CrowdTools"), and for each of "without" (the client's Workspace attribute StudioNoToolAura: Studio only) and "with"
builds the crowd (StudioCrowd) round the plaza and then at the other plots, and measures the views. Prints a table and
leaves the scene as it was (the crowd gone, the cycle running).
"""
import argparse, json, os, re, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402

SETUP = r'''
local RS = game:GetService("ReplicatedStorage")
local me = game.Players.LocalPlayer
local function dbg(action, args)
	return RS.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
end
workspace:SetAttribute("StudioCrowd", nil)
workspace:SetAttribute("StudioNoToolAura", %NOAURA%)
dbg("SetDayLook", { Look = "%LOOK%" })
dbg("CrowdTools")
dbg("SetToolTier", { Tier = %TIER% - 1 })
task.wait(1.5)
dbg("SetToolTier", { Tier = %TIER% }) -- (dressed again: with or without the aura)
task.wait(1.5)
dbg("SendHome")
task.wait(2)
workspace:SetAttribute("StudioCrowdAt", "%AT%")
workspace:SetAttribute("StudioCrowd", %CROWD%)
task.wait(4)
local auras = 0
for _, d in workspace:GetDescendants() do
	if d:IsA("ParticleEmitter") and d.Name == "ToolAura" then
		auras += 1
	end
end
return "emitters " .. auras
'''

CLEANUP = r'''
workspace:SetAttribute("StudioCrowd", nil)
workspace:SetAttribute("StudioCrowdAt", nil)
workspace:SetAttribute("StudioNoToolAura", nil)
game:GetService("ReplicatedStorage").DebugRequest:InvokeServer("Run", { Action = "SetDayLook", Target = game.Players.LocalPlayer.UserId, Args = { Look = "Cycle" }, Confirmed = true })
return "clean"
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--crowd", type=int, default=10)
    parser.add_argument("--tier", type=int, default=18)
    parser.add_argument("--look", default="Night")
    args = parser.parse_args()
    mcp = StudioMcp()
    studios = json.loads(mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
    playing = [s for s in studios if s.get("mode") == "Play"]
    if not playing:
        sys.exit("No Studio in Play: start a solo Play first.")
    sid = playing[0]["id"]
    perf = open(os.path.join(HERE, "studio", "busy_server_perf.luau"), encoding="utf-8").read()

    def luau(code, timeout=300):
        return mcp.call("execute_luau", {"code": code, "datamodel_type": "Client", "studio_id": sid}, timeout)

    rows = []
    try:
        for label, noaura in (("without", "true"), ("with", "nil")):
            for at, views in (("Plaza", "Plaza"), ("Plots", "Plots")):
                setup = (SETUP.replace("%NOAURA%", noaura).replace("%LOOK%", args.look).replace("%TIER%", str(args.tier))
                         .replace("%AT%", at).replace("%CROWD%", str(args.crowd)))
                emitters = (luau(setup) or "").strip()
                text = luau(perf.replace("%VIEWS%", views), 600)
                data = json.loads(re.search(r"\{.*\}", text, re.S).group(0))
                for view in data["Views"]:
                    rows.append((label, view["Name"], view["Triangles"], view["Drawcalls"], view["FrameMs"],
                                 view.get("RenderCpuMs", 0), view.get("RenderGpuMs", 0), emitters))
                    print("%-8s %-16s tris %8d  draws %5d  frame %5.1f ms  cpu %5.1f  gpu %5.1f  (%s)" % rows[-1], flush=True)
    finally:
        print(luau(CLEANUP))
    print("\nview              draw calls without -> with      triangles without -> with   frame ms")
    for name in sorted({r[1] for r in rows}):
        a = next(r for r in rows if r[0] == "without" and r[1] == name)
        b = next(r for r in rows if r[0] == "with" and r[1] == name)
        print("%-16s  %5d -> %5d (%+.1f%%)   %8d -> %8d   %.1f -> %.1f" % (name, a[3], b[3], (b[3] - a[3]) / max(1, a[3]) * 100,
                                                                     a[2], b[2], a[4], b[4]))


if __name__ == "__main__":
    main()
