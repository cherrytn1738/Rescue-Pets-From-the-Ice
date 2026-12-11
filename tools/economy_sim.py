"""Economy simulation runner: plays tools/economy/EconomySim.luau in Roblox Studio (Edit mode) with
the game's real config modules, and prints the report (time to the first building, first rescue,
each layer, and the first rebirth), checked against the design doc's targets.

    python tools/economy_sim.py            every tap speed's first run, then the 4 taps/s player for 8 runs (3 seeds)
    python tools/economy_sim.py --first    the first runs only (quicker)
    python tools/economy_sim.py --runs=12  more runs for the 4 taps/s player
    python tools/economy_sim.py --tiers    only when each building tier (and the first dark tower) is reached,
                                           run after run, for a 4 and a 7 taps/s player (--tier-runs=N, 6 by default;
                                           --tier-taps=4 or 7: one player only, for long runs)
    python tools/economy_sim.py --no-rank-blocks   without the rebirth ranks' free Mythic Blocks (to compare)
    python tools/economy_sim.py --no-final-blow    the old rule: buildings rescue too (to compare; by default the
                                           player's own tap or Auto Pick deals the final blow, and an AFK profile, the
                                           buildings only, shows the depth stopping while crystals keep coming)
    python tools/economy_sim.py --luck     the normal player run after run with no luck, the free luck (ranks, the
                                           Golden page), Lucky Ice, and Lucky Ice + a Luck Potion every run: run
                                           times, depth and rescues by rarity (--runs=N, 8 by default)
    python tools/economy_sim.py --first2h --out=PATH   the first 2 hours at 4, 6 and 10 taps/s, without and with
                                           Auto Pick, the streak on and off (JSON for tools/economy_charts.py)
    python tools/economy_sim.py --streak  the Rhythm Streak: a 5 and a 10 taps/s player run after run, without and
                                           with it (run times, depth, rescues, time between rescues by layer;
                                           --runs=N, 6 by default; --streak-taps=N: one tap rate only)

The sim can take longer than one Studio MCP call may (about 5 minutes), so it starts in the background in Studio
(it pauses a moment every half second of work; its result in _G.EconomySimResult) and the result is collected
with short calls afterwards.

Needs Studio open with "Enable Studio as MCP server" on, like tools/run_specs.py (it reuses its
MCP client and source collection).
"""
import json
import pathlib
import re
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from run_specs import StudioMcp, collect_sources, long_string  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent


def main():
    sources = collect_sources()
    if "--first" in sys.argv:
        sources["SimOnly"] = "first"
    if "--tiers" in sys.argv:
        sources["SimOnly"] = "tiers"
    if "--luck" in sys.argv:
        sources["SimOnly"] = "luck"
    if "--streak" in sys.argv:
        sources["SimOnly"] = "streak"
    if "--first2h" in sys.argv:
        sources["SimOnly"] = "first2h"
    if "--no-rank-blocks" in sys.argv:
        sources["SimNoRankBlocks"] = "1"
    if "--no-final-blow" in sys.argv:
        sources["SimNoFinalBlow"] = "1"
    for arg in sys.argv[1:]:
        if arg.startswith("--runs="):
            sources["SimRuns"] = arg.split("=", 1)[1]
        if arg.startswith("--tier-runs="):
            sources["SimTierRuns"] = arg.split("=", 1)[1]
        if arg.startswith("--tier-taps="):
            sources["SimTierTaps"] = arg.split("=", 1)[1]
        if arg.startswith("--streak-taps="):
            sources["SimStreakTaps"] = arg.split("=", 1)[1]
    sources["SimYield"] = "1"
    sim = (ROOT / "tools" / "economy" / "EconomySim.luau").read_text(encoding="utf-8")
    lines = ["local sources = {}"]
    for name, text in sources.items():
        lines.append(f"sources[{json.dumps(name)}] = {long_string(text)}")
    lines.append(f"local sim = {long_string(sim)}")
    lines.append("""
_G.EconomySimResult = nil
task.spawn(function() -- (it pauses as it goes: sources.SimYield)
	local chunk = assert(loadstring(sim, "=EconomySim"))
	local ok, result = xpcall(function() return chunk()(sources) end, function(m) return tostring(m) .. "\\n" .. debug.traceback() end)
	_G.EconomySimResult = (if ok then "SIM_OK\\n" else "SIM_FAIL\\n") .. tostring(result)
end)
return "STARTED"
""")
    client = StudioMcp()
    try:
        for _ in range(15):
            studios = json.loads(client.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
            if studios:
                break
            time.sleep(2)
        started = client.call("execute_luau", {"datamodel_type": "Edit", "code": "\n".join(lines)}, 600)
        if "STARTED" not in (started or ""):
            raise SystemExit(f"the sim didn't start: {started}")
        # (a call that times out, Studio being busy, is asked again)
        output, deadline = "", time.time() + 3600
        while time.time() < deadline:
            try:
                output = client.call("execute_luau", {"datamodel_type": "Edit",
                                                      "code": 'return if _G.EconomySimResult then "DONE " .. #_G.EconomySimResult else "RUNNING"'}, 600) or ""
            except SystemExit as error:
                output = "RUNNING (" + str(error) + ")"
            if not output.lstrip('"').startswith("RUNNING"):
                break
            time.sleep(10)
        # (the result in pieces of 60,000 characters: MCP cuts a long answer off)
        done = re.match(r'"?DONE (\d+)', output)
        if done:
            total, pieces = int(done.group(1)), []
            for start in range(1, total + 1, 60000):
                piece = client.call("execute_luau", {"datamodel_type": "Edit", "code":
                    f'return "<<" .. string.sub(_G.EconomySimResult, {start}, {start + 59999}) .. ">>"'}, 600) or ""
                pieces.append(piece[piece.index("<<") + 2:piece.rindex(">>")])
            output = "".join(pieces)
    finally:
        client.close()
    text = output.strip().strip('"').replace("\\n", "\n")
    out = next((arg.split("=", 1)[1] for arg in sys.argv[1:] if arg.startswith("--out=")), None)
    if out and text.startswith("SIM_OK"):
        # (--out=PATH: the result alone, written to a file: --first2h's JSON for tools/economy_charts.py)
        pathlib.Path(out).write_text(text[len("SIM_OK"):].strip(), encoding="utf-8")
        print(f"SIM_OK: {len(text)} characters written to {out}")
        return 0
    print(text)
    return 0 if "SIM_OK" in text else 1


if __name__ == "__main__":
    sys.exit(main())
