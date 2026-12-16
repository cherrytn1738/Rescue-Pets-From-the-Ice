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
    python tools/economy_sim.py --states=60,7200   one player's whole save at those seconds of play (the streak on;
                                           --state-taps=4, --state-seed=1, --state-auto=0), written as the generated
                                           module src/server/VideoStates.luau (the TikTok before/after, VideoShots' State)
    python tools/economy_sim.py --odds --out=PATH   the normal player (4 taps/s, free luck) for --hours=30 of play,
                                           --seeds=2, run after run, the first run's guaranteed Rare included, with
                                           --odds-tables=JSON ({ "layer": { "Rarity": percent } }: none, today's),
                                           --pity=JSON ({"Rarity": "Epic", "After": 50}), --rank-luck=0.05,
                                           --bonuses=JSON ({"Epic": 1.0}): every rescue, run and half-hour sample as
                                           JSON (tools/odds_proposal.py runs it per proposal and reads it);
                                           without --odds-tables or --pity, the configs' own tables and pity
    python tools/economy_sim.py --pacing   the design's pacing targets on the configs as they are (the odds mode,
                                           --hours=1, --seeds=3): the first rescue within 60 s, the first run's
                                           guaranteed Rare by rescue 12, the rebirth level 30-40 minutes into the
                                           first run, every pity block an Epic or better, no
                                           more than the pity's limit of counted rescues (from Ancient Ice) without
                                           one, and every count the Luck window showed kept; exits non-zero on a miss
                                           (--hours=N for a longer run)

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
    if "--odds" in sys.argv or "--pacing" in sys.argv:
        sources["SimOnly"] = "odds"
    if "--pacing" in sys.argv:
        sources.setdefault("SimHours", "1")
        sources.setdefault("SimSeeds", "3")
    states = next((arg.split("=", 1)[1] for arg in sys.argv[1:] if arg.startswith("--states=")), None)
    if states:
        sources["SimOnly"] = "states"
        sources["SimStateTimes"] = states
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
        for flag, key in (("--odds-tables=", "SimOddsTables"), ("--pity=", "SimPity"), ("--hours=", "SimHours"),
                          ("--seeds=", "SimSeeds"), ("--rank-luck=", "SimRankLuck"), ("--bonuses=", "SimBonuses")):
            if arg.startswith(flag):
                sources[key] = arg.split("=", 1)[1]
        for flag, key in (("--state-taps=", "SimStateTaps"), ("--state-seed=", "SimStateSeed"), ("--state-auto=", "SimStateAuto")):
            if arg.startswith(flag):
                sources[key] = arg.split("=", 1)[1]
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
        output, deadline = "", time.time() + (4 * 3600 if sources.get("SimOnly") == "odds" else 3600)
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
    if states and text.startswith("SIM_OK"):
        write_states(json.loads(text[len("SIM_OK"):].strip()), sources)
        return 0
    if "--pacing" in sys.argv:
        if not text.startswith("SIM_OK"):
            print(text)
            return 1
        return check_pacing(json.loads(text[len("SIM_OK"):].strip()))
    out = next((arg.split("=", 1)[1] for arg in sys.argv[1:] if arg.startswith("--out=")), None)
    if out and text.startswith("SIM_OK"):
        # (--out=PATH: the result alone, written to a file: --first2h's JSON for tools/economy_charts.py, --odds's)
        pathlib.Path(out).write_text(text[len("SIM_OK"):].strip(), encoding="utf-8")
        print(f"SIM_OK: {len(text)} characters written to {out}")
        return 0
    print(text)
    return 0 if "SIM_OK" in text else 1


# The pacing targets (docs/GAME_DESIGN.md, the economy simulation's targets under the balance numbers, and
# CreatureConfig.FirstRunGuarantee.ByRescue): the first rescue within 60 s, the first run's Rare by rescue 12 and the
# first rebirth after 30-40 minutes (this player: 4 taps a second).
FIRST_RESCUE_SECONDS = 60
GUARANTEE_BY_RESCUE = 12
FIRST_REBIRTH_MINUTES = (30, 40)
PITY_AFTER = 50  # (LayerConfig.Pity.After: the most counted rescues in a row without an Epic or better is one less)
RARITY_ORDER = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic"]


def check_pity(rescues):
    """The pity's promise over a whole log: (the longest stretch of counted rescues without an Epic or better, the
    shown counts checked, the counts broken). Each rescue's PityLeft N (what the Luck window showed for that block)
    promises an Epic or better before the Nth counted rescue from the block's start passes without one."""
    epic = RARITY_ORDER.index("Epic")
    counted, gap, longest, promises, checked, broken = 0, 0, 0, [], 0, 0
    for r in rescues:
        shown, counts = (r[6], r[7]) if len(r) > 7 else (-1, False)
        if shown >= 0:
            promises.append(counted + shown)
        if RARITY_ORDER.index(r[4]) >= epic:
            checked += len(promises)
            promises, gap = [], 0
            if counts:
                counted += 1
            continue
        if counts:
            counted += 1
            gap += 1
            longest = max(longest, gap)
            kept = [deadline for deadline in promises if counted < deadline]
            broken += len(promises) - len(kept)
            checked += len(promises) - len(kept)
            promises = kept
    return longest, checked, broken


def check_pacing(seeds):
    """--pacing: the odds mode's log (one entry per seed: rescues { t, layer, kind, luck, rarity, id, shown PityLeft,
    counts for the pity }, runs { start, length, level, rank, cores, petBonus, rebirth level at }) against the pacing
    targets and the pity's promise. 0 when every target holds."""
    failures, rebirths, firstEpics = [], [], []
    for entry in seeds:
        seed, rescues, runs = entry["seed"], entry["rescues"], entry["runs"]
        first = rescues[0][0]
        rare = next(i for i, r in enumerate(rescues, 1) if RARITY_ORDER.index(r[4]) >= RARITY_ORDER.index("Rare"))
        rebirth = runs[0][6] / 60 if runs and runs[0][6] >= 0 else None
        epic = next((r[0] for r in rescues if RARITY_ORDER.index(r[4]) >= RARITY_ORDER.index("Epic")), None)
        pity = [r for r in rescues if r[2] == "Pity"]
        low = [r for r in pity if RARITY_ORDER.index(r[4]) < RARITY_ORDER.index("Epic")]
        longest, checked, broken = check_pity(rescues)
        firstEpics.append(epic if epic is not None else float("inf"))
        print(f"seed {seed}: first rescue {first:.0f} s, first Rare or better at rescue {rare}, rebirth level at "
              f"{'never' if rebirth is None else f'{rebirth:.1f} min'}, first Epic or better "
              f"{'none' if epic is None else f'{epic / 60:.1f} min'}, {len(pity)} pity blocks; at most {longest} counted "
              f"rescues without an Epic or better, {checked} shown counts checked, {broken} broken")
        limit = PITY_AFTER
        if longest > limit - 1:
            failures.append(f"seed {seed}: {longest} counted rescues in a row without an Epic or better (limit {limit})")
        if broken:
            failures.append(f"seed {seed}: {broken} shown pity counts broken")
        if first > FIRST_RESCUE_SECONDS:
            failures.append(f"seed {seed}: the first rescue at {first:.0f} s (target <= {FIRST_RESCUE_SECONDS})")
        if rare > GUARANTEE_BY_RESCUE:
            failures.append(f"seed {seed}: the first Rare at rescue {rare} (target <= {GUARANTEE_BY_RESCUE})")
        rebirths.append(rebirth if rebirth is not None else float("inf"))
        if rebirth is None or not FIRST_REBIRTH_MINUTES[0] <= rebirth <= FIRST_REBIRTH_MINUTES[1]:
            failures.append(f"seed {seed}: the rebirth level at {rebirth} min (target {FIRST_REBIRTH_MINUTES[0]}-{FIRST_REBIRTH_MINUTES[1]})")
        if low:
            failures.append(f"seed {seed}: {len(low)} pity blocks below Epic")
    average = sum(rebirths) / len(rebirths)
    print(f"the first Epic or better on average at {sum(firstEpics) / len(firstEpics) / 60:.1f} min")
    print(f"the rebirth level on average at {average:.1f} min")
    for failure in failures:
        print("MISS  " + failure)
    print("PACING OK" if not failures else f"PACING: {len(failures)} targets missed")
    return 0 if not failures else 1


def luau_value(value, indent=1):
    """A JSON value as Luau source (tables with string keys as ["key"] = ..., lists as lists)."""
    pad = "\t" * indent
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return repr(value) if isinstance(value, int) or value != int(value) else str(int(value))
    if isinstance(value, str):
        return json.dumps(value)
    close = "\t" * (indent - 1) + "}"
    if isinstance(value, list):
        if not value:
            return "{}"
        return "{\n" + "".join(f"{pad}{luau_value(v, indent + 1)},\n" for v in value) + close
    if isinstance(value, dict):
        if not value:
            return "{}"
        return "{\n" + "".join(f"{pad}[{json.dumps(str(k))}] = {luau_value(v, indent + 1)},\n" for k, v in sorted(value.items())) + close
    return "nil"


def write_states(states, sources):
    """src/server/VideoStates.luau: the sim player's save at each asked time (Studio's Video shots load them)."""
    path = ROOT / "src" / "server" / "VideoStates.luau"
    taps, seed, auto = sources.get("SimStateTaps", "4"), sources.get("SimStateSeed", "1"), sources.get("SimStateAuto", "0")
    header = "\n".join([
        f"-- Generated by python tools/economy_sim.py --states={sources['SimStateTimes']} --state-taps={taps} --state-seed={seed} "
        f"--state-auto={auto}: never edit by hand.",
        "-- The economy sim's player (tools/economy/EconomySim.luau: the game's real config and rules, the Rhythm Streak on,",
        f"-- {taps} taps a second, Auto Pick {auto} a second, seed {seed}, no passes, in the group) at each time: [seconds of play",
        "-- from a fresh save] = { Save (its whole save), HpShare (the block's HP left, 0-1), Run (1 = the first), RunSeconds }.",
        "-- VideoService loads one into the save for a shot with a State (VideoShots: the TikTok before/after); Studio only.",
        "",
    ])
    path.write_text(header + "return " + luau_value(states) + "\n", encoding="utf-8")
    for at, state in sorted(states.items(), key=lambda pair: float(pair[0])):
        save = state["Save"]
        print(f"  {int(float(at)) // 60}:{int(float(at)) % 60:02d}: run {state['Run']} ({state['RunSeconds'] // 60} min in), level {save['BlockLevel']}, "
              f"rebirths {save['Rebirths']}, buildings {save.get('Buildings')}, {len(save.get('Pets') or [])} pets "
              f"({len(save.get('Equipped') or [])} equipped), tools {[u for u in save.get('Upgrades') or [] if u.startswith('Tool')][-1:]}")
    print(f"written {path.relative_to(ROOT)}")


if __name__ == "__main__":
    sys.exit(main())
