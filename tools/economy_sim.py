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
    python tools/economy_sim.py --odds --taps=7 --auto=2 ...   the odds mode for another player: 7 taps a second of their
                                           own and Auto Pick's 2 (tools/rebirth_pacing.py runs it for each player)
    python tools/economy_sim.py --rebirth=pull ...   any mode with the rebirth rule from before the fast rebirth (past
                                           the rebirth level, once a block takes over 4 minutes; to compare): by default
                                           the player rebirths as soon as the rebirth is ready
    python tools/economy_sim.py --pacing   the design's pacing targets on the configs as they are (the odds mode,
                                           --hours=2, --seeds=3): the first rescue within 60 s, the first run's
                                           guaranteed Rare by rescue 12 in run 1, the first rebirth ready 9-11
                                           minutes in, run 2 14-21 minutes (15-20 on the seeds' average), the first
                                           Epic in run 2 at 18-32 minutes, run 2's head start and its new things (see
                                           below), run 3 22-32 minutes and the Frozen Core no sooner than 55 (the
                                           seeds' average), every pity block an Epic or better, no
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
        sources.setdefault("SimHours", "2")  # (the Frozen Core comes at about 1.4 hours)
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
                          ("--seeds=", "SimSeeds"), ("--rank-luck=", "SimRankLuck"), ("--bonuses=", "SimBonuses"),
                          ("--taps=", "SimTaps"), ("--auto=", "SimAuto"), ("--rebirth=", "SimRebirth"),
                          ("--levels=", "SimRequiredLevels"), ("--later-levels=", "SimLaterLevels"),
                          ("--cores-per-rebirth=", "SimCoresPerRebirth"), ("--head-start=", "SimHeadStart")):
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


# The pacing targets (docs/GAME_DESIGN.md, the economy simulation's targets under the balance numbers, "Rebirth", and
# CreatureConfig.FirstRunGuarantee.ByRescue), for this player (4 taps a second, the +10% group bonus): the first rescue
# within 60 s, the first run's Rare by rescue 12 and in run 1, the first rebirth ready 9-11 minutes into the game, run 2
# 14-21 minutes (15-20 on the seeds' average), the first Epic in run 2 at 18-32 minutes, run 2's head start over (back
# on new ground) 0.3-3 minutes into it (the sim's player re-buys at once: a real one is slower), something new (a building, station tier, tool, upgrade, layer or creature never had before) within its first 2
# minutes and never 2 minutes without one in it (each seed); run 3 22-32 minutes and the Frozen Core (level 51's block) no
# sooner than 55 minutes (the seeds' average: a seed whose first Epic or Legendary came early is quicker; with the head
# start, 2026-12-16, it comes about 65 minutes in: the run lengths asked for, 10, 16 and 27 minutes, allow no later).
FIRST_RESCUE_SECONDS = 60
GUARANTEE_BY_RESCUE = 12
FIRST_REBIRTH_MINUTES = (9, 11)
RUN2_MINUTES = (14, 21)  # (each seed; the seeds' average: RUN2_AVERAGE)
RUN2_AVERAGE = (15, 20)
RUN3_MINUTES = (22, 32)  # (the seeds' average)
FIRST_EPIC_MINUTES = (18, 32)
FIRST_EPIC_RUN = 2
FROZEN_CORE_MINUTES = 55  # (the seeds' average, at least)
HEAD_START_MINUTES = (0.3, 3)  # (run 2: back on new ground; the sim's player re-buys at once, a real one takes longer)
NEW_WITHIN_MINUTES = 2  # (run 2: the first thing never had before, and the longest stretch without one)
NEW_KINDS = ("NewBuilding", "StationTier", "Tool", "Upgrade", "Layer", "NewCreature")
FROZEN_CORE_LAYER = 6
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
    counts for the pity, ... }, runs { start, length, level, rank, cores, petBonus, ready at, rebirth level, ... })
    against the pacing targets and the pity's promise. 0 when every target holds."""
    failures, rebirths, firstEpics, run2s, run3s, cores = [], [], [], [], [], []
    for entry in seeds:
        seed, rescues, runs = entry["seed"], entry["rescues"], entry["runs"]
        ends = [run[0] + run[1] for run in runs]

        def run_of(t):
            return next((i + 1 for i, end in enumerate(ends) if t <= end + 0.5), len(runs) + 1)

        first = rescues[0][0]
        rare = next(i for i, r in enumerate(rescues, 1) if RARITY_ORDER.index(r[4]) >= RARITY_ORDER.index("Rare"))
        rare_run = run_of(rescues[rare - 1][0])
        rebirth = runs[0][6] / 60 if runs and runs[0][6] >= 0 else None
        run2 = runs[1][1] / 60 if len(runs) > 1 else None
        run3 = runs[2][1] / 60 if len(runs) > 2 else None
        epic = next((r[0] for r in rescues if RARITY_ORDER.index(r[4]) >= RARITY_ORDER.index("Epic")), None)
        epic_run = run_of(epic) if epic is not None else None
        core_index = next((i for i, r in enumerate(rescues) if r[1] == FROZEN_CORE_LAYER), None)
        core = rescues[core_index - 1][0] / 60 if core_index else None  # (level 51's block arrives with that rescue)
        pity = [r for r in rescues if r[2] == "Pity"]
        low = [r for r in pity if RARITY_ORDER.index(r[4]) < RARITY_ORDER.index("Epic")]
        longest, checked, broken = check_pity(rescues)
        # run 2's head start and what's new in it (events: t, kind, detail, run)
        events = entry.get("events", [])
        seen, news = set(), []
        for t, kind, detail, run_number in events:
            if kind in NEW_KINDS and (kind, detail) not in seen:
                seen.add((kind, detail))
                news.append((t, run_number))
        ground = first_new = longest_new = None
        if len(runs) > 1:
            start, end = runs[1][0], runs[1][0] + runs[1][1]
            ground = next(((t - start) / 60 for t, kind, _, n in events if kind == "NewGround" and n == 2), None)
            marks = [start] + [t for t, n in news if n == 2] + [end]
            first_new = (marks[1] - start) / 60 if len(marks) > 2 else None
            longest_new = max(b - a for a, b in zip(marks, marks[1:])) / 60
        show_min = lambda v: "never" if v is None else f"{v:.1f} min"
        if ground is None or not HEAD_START_MINUTES[0] <= ground <= HEAD_START_MINUTES[1]:
            failures.append(f"seed {seed}: run 2 back on new ground at {'never' if ground is None else f'{ground:.1f} min'} "
                            f"(target {HEAD_START_MINUTES[0]}-{HEAD_START_MINUTES[1]} min)")
        if first_new is None or first_new > NEW_WITHIN_MINUTES or longest_new is None or longest_new > NEW_WITHIN_MINUTES:
            failures.append(f"seed {seed}: run 2's first new thing at {show_min(first_new)}, at most {None if longest_new is None else round(longest_new, 1)} min without one "
                            f"(target within {NEW_WITHIN_MINUTES})")
        firstEpics.append(epic if epic is not None else float("inf"))
        run3s.append(run3 if run3 is not None else float("inf"))
        run2s.append(run2 if run2 is not None else float("inf"))
        cores.append(core if core is not None else float("inf"))
        show = lambda v: "never" if v is None else f"{v:.1f} min"
        print(f"seed {seed}: run 2 back on new ground at {show(ground)}, its first new thing at {show(first_new)}, at most "
              f"{show(longest_new)} without one")
        print(f"seed {seed}: first rescue {first:.0f} s, first Rare or better at rescue {rare} (run {rare_run}), first "
              f"rebirth ready at {show(rebirth)}, run 2 {show(run2)}, run 3 {show(run3)}, first Epic or better "
              f"{'none' if epic is None else f'{epic / 60:.1f} min (run {epic_run})'}, the Frozen Core at {show(core)}, "
              f"{len(pity)} pity blocks; at most {longest} counted rescues without an Epic or better, {checked} shown "
              f"counts checked, {broken} broken")
        limit = PITY_AFTER
        if longest > limit - 1:
            failures.append(f"seed {seed}: {longest} counted rescues in a row without an Epic or better (limit {limit})")
        if broken:
            failures.append(f"seed {seed}: {broken} shown pity counts broken")
        if first > FIRST_RESCUE_SECONDS:
            failures.append(f"seed {seed}: the first rescue at {first:.0f} s (target <= {FIRST_RESCUE_SECONDS})")
        if rare > GUARANTEE_BY_RESCUE or rare_run != 1:
            failures.append(f"seed {seed}: the first Rare at rescue {rare}, run {rare_run} (target <= {GUARANTEE_BY_RESCUE}, run 1)")
        rebirths.append(rebirth if rebirth is not None else float("inf"))
        if rebirth is None or not FIRST_REBIRTH_MINUTES[0] <= rebirth <= FIRST_REBIRTH_MINUTES[1]:
            failures.append(f"seed {seed}: the first rebirth ready at {rebirth} min (target {FIRST_REBIRTH_MINUTES[0]}-{FIRST_REBIRTH_MINUTES[1]})")
        if run2 is None or not RUN2_MINUTES[0] <= run2 <= RUN2_MINUTES[1]:
            failures.append(f"seed {seed}: run 2 {run2} min (target {RUN2_MINUTES[0]}-{RUN2_MINUTES[1]})")
        if epic is None or epic_run != FIRST_EPIC_RUN or not FIRST_EPIC_MINUTES[0] <= epic / 60 <= FIRST_EPIC_MINUTES[1]:
            failures.append(f"seed {seed}: the first Epic at {show(None if epic is None else epic / 60)}, run {epic_run} "
                            f"(target {FIRST_EPIC_MINUTES[0]}-{FIRST_EPIC_MINUTES[1]} min, run {FIRST_EPIC_RUN})")
        if low:
            failures.append(f"seed {seed}: {len(low)} pity blocks below Epic")
    average = lambda values: sum(values) / len(values)
    print(f"the first Epic or better on average at {average(firstEpics) / 60:.1f} min")
    print(f"the first rebirth ready on average at {average(rebirths):.1f} min")
    print(f"run 2 on average {average(run2s):.1f} min, run 3 on average {average(run3s):.1f} min, the Frozen Core on average at {average(cores):.1f} min")
    if not RUN2_AVERAGE[0] <= average(run2s) <= RUN2_AVERAGE[1]:
        failures.append(f"run 2 on average {average(run2s):.1f} min (target {RUN2_AVERAGE[0]}-{RUN2_AVERAGE[1]})")
    if not RUN3_MINUTES[0] <= average(run3s) <= RUN3_MINUTES[1]:
        failures.append(f"run 3 on average {average(run3s):.1f} min (target {RUN3_MINUTES[0]}-{RUN3_MINUTES[1]})")
    if average(cores) < FROZEN_CORE_MINUTES:
        failures.append(f"the Frozen Core on average at {average(cores):.1f} min (target >= {FROZEN_CORE_MINUTES})")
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
