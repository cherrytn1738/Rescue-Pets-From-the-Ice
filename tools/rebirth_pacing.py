"""rebirth_pacing.py - the rebirth's pacing, from the economy sim's rescue log (tools/economy_sim.py --odds).

    python tools/rebirth_pacing.py                     4 taps a second for 10 hours, then 7 and 10 taps a second and
                                                       4 + Auto Pick for 1 hour (3 seeds each)
    python tools/rebirth_pacing.py --rebirth=pull      the rebirth rule from before the fast rebirth (to compare: past
                                                       the rebirth level, the player rebirths once a block takes over 4
                                                       minutes); by default the player rebirths as soon as it's ready
    python tools/rebirth_pacing.py --hours=2 --seeds=2 --only=4   shorter; --only=4,7,10,auto picks the players
    python tools/rebirth_pacing.py --save=DIR          also keeps each player's log (JSON) in DIR
    python tools/rebirth_pacing.py --from=DIR          the report again from logs kept with --save (no Studio)
    --levels=JSON --later-levels=N --cores-per-rebirth=N --head-start=off|JSON   another curve or head start (passed to
                                                       the sim, to compare without editing RebirthConfig)

It prints, per player and seed: the first rescue, the first Rare or better (its rescue number, and whether it came in
run 1), the first rebirth ready and done, each run's length and rebirth level, the Frost Cores each rebirth gives and
the crystal bonus after the first, the first Epic and Legendary or better (the minute and the run), when the Frozen Core
is reached (the first block at level 51 arrives: rank 3 opens it), and the Creature Book's share after 1, 2 and 10
hours (creatures rescued at least once, the 22 of the roster; the sim has no Present Blocks). For every run after a
rebirth: when the head start ends (back on new ground: the level the last rebirth needed), the first thing new to the
player (a building, station tier, tool, upgrade, layer or creature never had before) and the longest stretch of the run
without one.

Needs Studio open in Edit mode with "Enable Studio as MCP server" on, like tools/run_specs.py: it runs
tools/economy_sim.py once per player (the sim runs one at a time in Studio).
"""
import json
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
RARITIES = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic"]
PLAYERS = {  # name: (taps a second, Auto Pick's taps a second, hours)
    "4": (4, 0, 10),
    "7": (7, 0, 1),
    "10": (10, 0, 1),
    "auto": (4, 2, 1),
}
FROZEN_CORE_LAYER = 6


def roster():
    """The 22 creatures of the Creature Book (CreatureConfig.Creatures, not the holiday ones)."""
    text = (ROOT / "src" / "replicated" / "CreatureConfig.luau").read_text(encoding="utf-8")
    block = text[text.index("CreatureConfig.Creatures = {"):text.index("CreatureConfig.HolidayCreatures")]
    return re.findall(r'\{ Id = "(\w+)"', block)


def arg(name, default=None):
    return next((a.split("=", 1)[1] for a in sys.argv[1:] if a.startswith(f"--{name}=")), default)


PASSED = ("--levels=", "--later-levels=", "--cores-per-rebirth=", "--head-start=")
NEW_KINDS = ("NewBuilding", "StationTier", "Tool", "Upgrade", "Layer", "NewCreature")


def run_sim(taps, auto, hours, seeds, rule):
    out = pathlib.Path(tempfile.gettempdir()) / f"rebirth_pacing_{taps}_{auto}_{rule}.json"
    command = [sys.executable, str(ROOT / "tools" / "economy_sim.py"), "--odds", f"--hours={hours}", f"--seeds={seeds}",
               f"--taps={taps}", f"--auto={auto}", f"--rebirth={rule}", f"--out={out}"]
    command += [a for a in sys.argv[1:] if a.startswith(PASSED)]
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode != 0 or not out.exists():
        raise SystemExit(f"the sim failed: {result.stdout[-2000:]} {result.stderr[-2000:]}")
    return json.loads(out.read_text(encoding="utf-8"))


def minutes(seconds):
    return "-" if seconds is None else f"{seconds / 60:.1f}"


def analyse(seeds, hours, book):
    """One player's seeds -> a dict of per-seed values (lists, one entry per seed)."""
    rows = []
    for entry in seeds:
        rescues, runs = entry["rescues"], entry["runs"]
        # (rescue: t, layer, kind, luck, rarity, id, ...; run: start, length, level, rank, cores, petBonus, readyAt,
        # required level, crystals, Frost Cores before it)
        ends = [run[0] + run[1] for run in runs]

        def run_of(t):
            return next((i + 1 for i, end in enumerate(ends) if t <= end + 0.5), len(runs))

        def first(rarity):
            index = RARITIES.index(rarity)
            return next((r[0] for r in rescues if RARITIES.index(r[4]) >= index), None)

        rare_at = next((i for i, r in enumerate(rescues, 1) if RARITIES.index(r[4]) >= RARITIES.index("Rare")), None)
        rare_t = rescues[rare_at - 1][0] if rare_at else None
        core_index = next((i for i, r in enumerate(rescues) if r[1] == FROZEN_CORE_LAYER), None)
        core_t = rescues[core_index - 1][0] if core_index else None
        epic, legendary = first("Epic"), first("Legendary")
        shares = {}
        for at in (1, 2, 10):
            if at <= hours:
                seen = {r[5] for r in rescues if r[0] <= at * 3600}
                shares[at] = len(seen & set(book)) / len(book)
        rebirths = [run for run in runs if run is not runs[-1] or run[0] + run[1] < hours * 3600 - 1]
        # the runs after a rebirth: new ground, the first thing never had before, the longest stretch without one
        seen, news = set(), []
        for t, kind, detail, run_number in entry.get("events", []):
            if kind in NEW_KINDS and (kind, detail) not in seen:
                seen.add((kind, detail))
                news.append((t, kind, detail, run_number))
        fresh = []
        for index, run in enumerate(runs[1:], 2):
            start, end = run[0], run[0] + run[1]
            ground = next((t for t, kind, _, n in entry.get("events", []) if kind == "NewGround" and n == index), None)
            inside = [(t, kind, detail) for t, kind, detail, n in news if n == index]
            marks = [start] + [t for t, _, _ in inside] + [end]
            gaps = [(b - a, a) for a, b in zip(marks, marks[1:])]
            longest = max(gaps) if gaps else (0, start)
            fresh.append({"run": index, "ground": None if ground is None else ground - start,
                          "first": (inside[0][0] - start, f"{inside[0][1]} {inside[0][2]}") if inside else None,
                          "longest": longest[0], "longest_at": longest[1] - start, "complete": end < hours * 3600 - 1})
        rows.append({
            "first_rescue": rescues[0][0],
            "rare_rescue": rare_at, "rare_t": rare_t, "rare_run": run_of(rare_t) if rare_t is not None else None,
            "ready1": runs[0][6] if runs[0][6] >= 0 else None,
            "runs": [(run[1], run[7] if len(run) > 7 else None, run[4], run[2]) for run in rebirths],
            "rebirth_ends": ends[:len(rebirths)],
            "epic": epic, "epic_run": run_of(epic) if epic is not None else None,
            "legendary": legendary, "legendary_run": run_of(legendary) if legendary is not None else None,
            "core": core_t, "core_run": run_of(core_t) if core_t is not None else None,
            "book": shares, "fresh": fresh,
        })
    return rows


def report(name, rows, hours, rule):
    taps, auto, _ = PLAYERS[name]
    who = f"{taps} taps/s" + (f" + Auto Pick {auto}/s" if auto else "")
    print(f"== {who}, {hours} h, seeds 1-{len(rows)}, rebirth rule: {rule} ==")

    def avg(values):
        values = [v for v in values if v is not None]
        return sum(values) / len(values) if values else None

    def cells(key, fmt=minutes):
        return " | ".join(fmt(row[key]) for row in rows)

    print(f"first rescue (s): {cells('first_rescue', lambda v: f'{v:.0f}')}")
    print(f"first Rare or better: rescue {cells('rare_rescue', str)} at {cells('rare_t')} min, in run "
          f"{cells('rare_run', str)}")
    print(f"first rebirth ready (min): {cells('ready1')}  average {minutes(avg([r['ready1'] for r in rows]))}")
    print(f"first rebirth done (min): {' | '.join(minutes(r['runs'][0][0]) if r['runs'] else '-' for r in rows)}")
    count = max(len(r["runs"]) for r in rows)
    for index in range(count):
        lengths = [r["runs"][index][0] if index < len(r["runs"]) else None for r in rows]
        level = next((r["runs"][index][1] for r in rows if index < len(r["runs"])), None)
        deepest = [r["runs"][index][3] if index < len(r["runs"]) else None for r in rows]
        cores = [r["runs"][index][2] if index < len(r["runs"]) else None for r in rows]
        ends = [r["rebirth_ends"][index] if index < len(r["rebirth_ends"]) else None for r in rows]
        print(f"  run {index + 1}: {' | '.join(minutes(v) for v in lengths)} min (average {minutes(avg(lengths))}), "
              f"rebirth level {level}, deepest {' | '.join('-' if v is None else str(v) for v in deepest)}, "
              f"Frost Cores {' | '.join('-' if v is None else str(v) for v in cores)}, rebirth {index + 1} at "
              f"{minutes(avg(ends))} min")
    first_cores = [r["runs"][0][2] for r in rows if r["runs"]]
    if first_cores:
        print(f"the first rebirth's crystal bonus: {' | '.join(f'+{c * 5}%' for c in first_cores)}")
    for key, label in (("epic", "Epic"), ("legendary", "Legendary"), ("core", "the Frozen Core (level 51)")):
        print(f"first {label}: {cells(key)} min, in run {cells(key + '_run', lambda v: '-' if v is None else str(v))}")
    for at in (1, 2, 10):
        if at <= hours:
            print(f"Creature Book after {at} h: {' | '.join(f'{r['book'][at] * 100:.0f}%' for r in rows)}")
    count = max(len(r["fresh"]) for r in rows)
    for index in range(count):
        parts = []
        for r in rows:
            if index >= len(r["fresh"]):
                parts.append("-")
                continue
            f = r["fresh"][index]
            first = f"{minutes(f['first'][0])} ({f['first'][1]})" if f["first"] else "none"
            parts.append(f"new ground {minutes(f['ground'])}, first new {first}, longest without {minutes(f['longest'])} "
                         f"from {minutes(f['longest_at'])}" + ("" if f["complete"] else " (cut off)"))
        print(f"  run {index + 2} (min into the run): " + " | ".join(parts))
    print()


def main():
    rule = arg("rebirth", "ready")
    seeds = int(arg("seeds", "3"))
    only = arg("only", ",".join(PLAYERS)).split(",")
    save, source = arg("save"), arg("from")
    book = roster()
    for name in only:
        taps, auto, hours = PLAYERS[name]
        hours = float(arg("hours", hours)) if name == "4" else min(hours, float(arg("hours", hours)))
        if source:
            path = pathlib.Path(source) / f"{name}_{rule}.json"
            if not path.exists():
                continue
            data = json.loads(path.read_text(encoding="utf-8"))
        else:
            data = run_sim(taps, auto, hours, seeds, rule)
            if save:
                pathlib.Path(save).mkdir(parents=True, exist_ok=True)
                (pathlib.Path(save) / f"{name}_{rule}.json").write_text(json.dumps(data), encoding="utf-8")
        report(name, analyse(data, hours, book), hours, rule)


if __name__ == "__main__":
    main()
