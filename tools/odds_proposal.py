"""The rarer-tiers odds proposal's numbers (docs/ODDS_PROPOSAL.md).

    python tools/odds_proposal.py tables          per-creature odds for today's tables and every proposal, at luck x1 and
                                                  x2.5, and the 3x check (no Studio)
    python tools/odds_proposal.py sim [NAMES]     runs the economy sim (tools/economy_sim.py --odds, Studio in Edit mode)
                                                  for each scenario, 30 hours of play, 4 seeds; the JSON goes to
                                                  --dir=DIR (default: the system's temp folder, odds_proposal/)
    python tools/odds_proposal.py report [NAMES]  reads those JSON files and prints every number the proposal uses
                                                  (no Studio): the economy (first rescue, first rebirth, run lengths,
                                                  depth, pet power), and from 1,000 replays of each rescue log with the
                                                  scenario's odds: the first Rare/Epic/Legendary/Mythic, rarities per
                                                  hour by stage, the Book at 2, 10 and 30 hours, the first run's
                                                  guaranteed Rare, the reveals (full, ladder rung, seconds) and the
                                                  server announcements

The replays keep each simulated player's timeline (when each rescue happened, on which layer, with what luck, which
blocks were Mythic Blocks) and roll every block again with the scenario's odds, the first run's guarantee and the pity
counter, as IceBlockService does; the economy itself (pet power, run lengths) is the sim's own, from its own rolls.
"""
import json
import math
import os
import pathlib
import random
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
RARITIES = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic"]
ORDER = {name: i for i, name in enumerate(RARITIES)}
RARE_UP = RARITIES[2:]

# Each proposal: the layers' rarity odds in percent (LayerConfig.Layers[n].Odds); Common takes the rest.
def _with_common(table):
    out = {}
    for layer, odds in table.items():
        odds = dict(odds)
        odds["Common"] = round(100 - sum(odds.values()), 6)
        out[layer] = {name: odds[name] for name in RARITIES if name in odds}
    return out


PROPOSALS = {
    # A: the targets at the Frozen Core; every tier above Rare a little better each layer down (depth is luck)
    "A": _with_common({
        1: {"Uncommon": 25},
        2: {"Uncommon": 20, "Rare": 4.8},
        3: {"Uncommon": 20, "Rare": 8, "Epic": 0.75},
        4: {"Uncommon": 20, "Rare": 8, "Epic": 1.25, "Legendary": 0.02},
        5: {"Uncommon": 20, "Rare": 8, "Epic": 2, "Legendary": 0.05, "Mythic": 0.004},
        6: {"Uncommon": 20, "Rare": 8, "Epic": 2.5, "Legendary": 0.1, "Mythic": 0.008},
    }),
    # B: flat, every creature the same chance on every layer it lives in (the targets everywhere); the Frozen Core
    # no better than Primordial Ice
    "B": _with_common({
        1: {"Uncommon": 25},
        2: {"Uncommon": 20, "Rare": 4.8},
        3: {"Uncommon": 20, "Rare": 8, "Epic": 1.5},
        4: {"Uncommon": 20, "Rare": 8, "Epic": 2.5, "Legendary": 0.05},
        5: {"Uncommon": 20, "Rare": 8, "Epic": 2.5, "Legendary": 0.1, "Mythic": 0.008},
        6: {"Uncommon": 20, "Rare": 8, "Epic": 2.5, "Legendary": 0.1, "Mythic": 0.008},
    }),
    # C: steep, A's shape with every tier above Uncommon rarer (Legendary 1 in 5,000 and Mythic 1 in 100,000 at the
    # Frozen Core): Legendaries and Mythics a real chase
    "C": _with_common({
        1: {"Uncommon": 25},
        2: {"Uncommon": 20, "Rare": 3.75},
        3: {"Uncommon": 20, "Rare": 6.25, "Epic": 0.5},
        4: {"Uncommon": 20, "Rare": 6.25, "Epic": 1, "Legendary": 0.01},
        5: {"Uncommon": 20, "Rare": 6.25, "Epic": 1.25, "Legendary": 0.025, "Mythic": 0.001},
        6: {"Uncommon": 20, "Rare": 6.25, "Epic": 2, "Legendary": 0.04, "Mythic": 0.002},
    }),
}

# The scenarios the sim plays: a table (None: today's), and the compensations.
SCENARIOS = {
    "today": {"table": None},
    "A": {"table": "A"},
    "B": {"table": "B"},
    "C": {"table": "C"},
    "A+pity": {"table": "A", "pity": {"Rarity": "Epic", "After": 50}},
    "A+pity+rank": {"table": "A", "pity": {"Rarity": "Epic", "After": 50}, "rankLuck": 0.1},
    "A+pity+bonus": {"table": "A", "pity": {"Rarity": "Epic", "After": 50},
                     "bonuses": {"Epic": 1.0, "Legendary": 3.0, "Mythic": 6.0}},
    "A+pity+epic": {"table": "A", "pity": {"Rarity": "Epic", "After": 50}, "bonuses": {"Epic": 1.0}},
}
HOURS, SEEDS, REPLAYS = 30, 4, 1000
for _arg in sys.argv:  # (--hours=N --seeds=N: a shorter sim, e.g. the first runs only: --hours=1 --seeds=8)
    if _arg.startswith("--hours="):
        HOURS = float(_arg.split("=", 1)[1])
    if _arg.startswith("--seeds="):
        SEEDS = int(_arg.split("=", 1)[1])
STAGES = [(0, 2), (2, 10), (10, 30)]
MYTHIC_BLOCK = {"Rare": 0.5, "Epic": 0.3, "Legendary": 0.15, "Mythic": 0.05}
GUARANTEE = {"Rarity": "Rare", "ByRescue": 12}
SERVER_PLAYERS = 8  # (the plots in a server)


def read(path):
    return (ROOT / path).read_text(encoding="utf-8")


def creatures():
    """The main roster (CreatureConfig.Creatures, not the holiday ones): [(id, rarity, firstLayer)]."""
    text = read("src/replicated/CreatureConfig.luau")
    block = text[text.index("CreatureConfig.Creatures = {"):text.index("CreatureConfig.HolidayCreatures")]
    return [(m[0], m[1], int(m[2])) for m in re.findall(r'Id = "(\w+)", Name = "[^"]+", Rarity = "(\w+)", FirstLayer = (\d+)', block)]


ROSTER = creatures()


def pool(layer):
    counts = {}
    for _, rarity, first in ROSTER:
        if first <= layer:
            counts[rarity] = counts.get(rarity, 0) + 1
    return counts


# "today": the tables before the rarer tiers (LayerConfig until 2026-12-16; the game now has table A), with the Epic
# bonus then (+75%; now +100%), so every scenario plays as it did for docs/ODDS_PROPOSAL.md.
TODAY = {
    1: {"Common": 75, "Uncommon": 25},
    2: {"Common": 60, "Uncommon": 30, "Rare": 10},
    3: {"Common": 50, "Uncommon": 30, "Rare": 15, "Epic": 5},
    4: {"Common": 45, "Uncommon": 30, "Rare": 16, "Epic": 7, "Legendary": 2},
    5: {"Common": 40, "Uncommon": 30, "Rare": 18, "Epic": 8.5, "Legendary": 3, "Mythic": 0.5},
    6: {"Common": 35, "Uncommon": 28, "Rare": 20, "Epic": 11, "Legendary": 5, "Mythic": 1},
}
BEFORE_BONUSES = {"Epic": 0.75}


def today_table():
    return TODAY


def variants():
    text = read("src/replicated/VariantConfig.luau")
    return [(m[0], float(m[1])) for m in re.findall(r'Id = "(\w+)", Name = "[^"]+", OneIn = (\d+)', text)]


VARIANTS = variants()


def table_for(name):
    return today_table() if name in (None, "today") else PROPOSALS[name]


def with_luck(odds, luck):
    """LuckRules.ApplyOdds with RarityLuck: Rare and up x sqrt(L), the extra from Common then Uncommon."""
    out = dict(odds)
    k = math.sqrt(min(max(luck, 1), 10))
    if k <= 1:
        return out
    extra = 0.0
    for name in RARE_UP:
        if name in out:
            extra += out[name] * (k - 1)
            out[name] *= k
    for name in ("Common", "Uncommon"):
        if name in out and extra > 0:
            take = min(out[name], extra)
            out[name] -= take
            extra -= take
    if extra > 1e-12:  # (Common and Uncommon gone: the lucky rarities share 100% in their own proportions)
        lucky = sum(out[n] for n in RARE_UP if n in out)
        for n in RARE_UP:
            if n in out:
                out[n] = out[n] * 100 / lucky
    return out


def per_creature(odds, layer, luck=1.0):
    """{rarity: one creature's chance (0-1)} on that layer."""
    counts = pool(layer)
    lucky = with_luck(odds, luck)
    return {name: lucky[name] / 100 / counts[name] for name in RARITIES if lucky.get(name) and counts.get(name)}


def one_in(p):
    x = 1 / p
    if x < 100:
        return f"{x:.3g}"
    digits = 3 - int(math.floor(math.log10(x))) - 1
    return f"{round(x, digits):,.0f}"


def check_3x(table, ratio=3.0):
    """[(layer, lower, higher, ratio)] for every pair of neighbouring tiers closer than `ratio` at luck x1."""
    bad = []
    for layer, odds in table.items():
        p = per_creature(odds, layer)
        names = [n for n in RARITIES if n in p]
        for lower, higher in zip(names, names[1:]):
            r = p[lower] / p[higher]
            if r < ratio - 1e-9:
                bad.append((layer, lower, higher, r))
    return bad


def tables_report():
    lines = []
    for name in ["today"] + list(PROPOSALS):
        table = table_for(name)
        lines.append(f"## {name}\n")
        lines.append("| Layer | " + " | ".join(RARITIES) + " |")
        lines.append("|---|" + "---|" * len(RARITIES))
        for layer in sorted(table):
            cells = []
            p1 = per_creature(table[layer], layer, 1)
            p25 = per_creature(table[layer], layer, 2.5)
            for rarity in RARITIES:
                if rarity in p1:
                    cells.append(f"{table[layer][rarity]:g}%: 1 in {one_in(p1[rarity])} / {one_in(p25[rarity])}")
                else:
                    cells.append("–")
            lines.append(f"| {layer} | " + " | ".join(cells) + " |")
        bad = check_3x(table)
        lines.append("")
        lines.append("3x rule: " + ("holds at every layer" if not bad else "; ".join(
            f"L{l} {lo}->{hi} only {r:.2f}x" for l, lo, hi, r in bad)))
        lines.append("")
    return "\n".join(lines)


# ---- the sim --------------------------------------------------------------------------------------------------------

def out_dir():
    for arg in sys.argv:
        if arg.startswith("--dir="):
            return pathlib.Path(arg.split("=", 1)[1])
    return pathlib.Path(tempfile.gettempdir()) / "odds_proposal"


def run_sim(name):
    scenario = SCENARIOS[name]
    folder = out_dir()
    folder.mkdir(parents=True, exist_ok=True)
    out = folder / f"{name}.json"
    args = [sys.executable, str(ROOT / "tools" / "economy_sim.py"), "--odds", f"--hours={HOURS:g}", f"--seeds={SEEDS}", f"--out={out}"]
    table = PROPOSALS[scenario["table"]] if scenario.get("table") else TODAY
    args.append("--odds-tables=" + json.dumps({str(k): v for k, v in table.items()}))
    args.append("--pity=" + json.dumps(scenario.get("pity") or {}))  # ({}: no pity, whatever LayerConfig has)
    if scenario.get("rankLuck") is not None:
        args.append(f"--rank-luck={scenario['rankLuck']}")
    args.append("--bonuses=" + json.dumps({**BEFORE_BONUSES, **(scenario.get("bonuses") or {})}))
    print(f"[{name}] running the sim ...", flush=True)
    done = subprocess.run(args, cwd=ROOT)
    if done.returncode != 0:
        raise SystemExit(f"[{name}] the sim failed")
    print(f"[{name}] -> {out}", flush=True)


# ---- the replays ----------------------------------------------------------------------------------------------------

def roll_rarity(rng, odds, luck, at_least=None):
    lucky = with_luck(odds, luck)
    at = rng.random() * sum(lucky.values())
    rarity = None
    for name in RARITIES:
        if name in lucky:
            if at < lucky[name]:
                rarity = name
                break
            at -= lucky[name]
    rarity = rarity or [n for n in RARITIES if n in lucky][-1]
    if at_least and ORDER[rarity] < ORDER[at_least]:
        rarity = at_least
    return rarity


def pick(rng, rarity, layer=None):
    """A creature of that rarity from the layer's pool (the whole roster for a Mythic Block); a rarity nobody in the
    pool has falls back to the next one down (BlockRules.RollCreature)."""
    for index in range(ORDER[rarity], -1, -1):
        wanted = RARITIES[index]
        matching = [c for c, r, first in ROSTER if r == wanted and (layer is None or first <= layer)]
        if matching:
            return matching[int(rng.random() * len(matching))], wanted
    raise ValueError(rarity)


def roll_variant(rng, luck):
    u = rng.random()
    for vid, n in reversed(VARIANTS):
        p = min(1.0, luck / n)
        if u < p:
            return vid, p
        u -= p
    rest = 1 - sum(min(1.0, luck / n) for _, n in VARIANTS)
    return "Normal", rest


def ladder_tier(x):
    tier = 0
    for i, start in enumerate([10, 100, 1000, 10000, 1e6, 1e9, 1e12], 1):
        if x >= start:
            tier = i
    return tier


FULL_SECONDS = [3.70, 4.94, 5.84, 6.83, 7.65, 8.62, 9.83, 10.89]  # RouletteRules.Timeline(tier).End (the ladder climb's: tools/ladder_climb.py --times)
GRAND_SECONDS = {"Legendary": [10.75, 10.75, 10.75, 11.59, 11.92, 12.25, 12.58, 12.91],
                 "Mythic": [12.48, 12.48, 12.48, 13.32, 13.65, 13.98, 14.31, 14.64]}
QUICK_SECONDS = 1.0


def replay(seed_data, table, pity, rng):
    """One replay of a simulated player's rescues: returns the per-rescue results."""
    runs = seed_data["runs"]
    run_starts = [r[0] for r in runs]
    seen, variants_seen = set(), set()
    count = 0
    pity_count = 0
    results = []
    last_full = None
    for t, layer, kind, luck, _, _ in seed_data["rescues"]:
        rank = sum(1 for s in run_starts[1:] if s <= t)
        at_least, rolled_kind = None, "Normal"
        if kind == "MythicBlock":
            u = rng.random()
            rarity = "Mythic"
            for name in RARE_UP:
                if u < MYTHIC_BLOCK[name]:
                    rarity = name
                    break
                u -= MYTHIC_BLOCK[name]
            creature, rarity = pick(rng, rarity)
            p = MYTHIC_BLOCK[rarity] / sum(1 for _, r, _ in ROSTER if r == rarity)
            rolled_kind, roll_luck = "MythicBlock", 1.0
        else:
            odds = table[layer]
            roll_luck = luck
            if rank == 0 and count + 1 >= GUARANTEE["ByRescue"] and not any(
                    ORDER[r] >= ORDER[GUARANTEE["Rarity"]] for _, r in seen):
                at_least, rolled_kind, roll_luck = GUARANTEE["Rarity"], "Guarantee", 1.0
            elif pity and pity_count >= pity["After"] - 1 and odds.get(pity["Rarity"], 0) > 0:
                at_least, rolled_kind = pity["Rarity"], "Pity"
            natural = roll_rarity(rng, odds, roll_luck)
            rarity = natural if not at_least or ORDER[natural] >= ORDER[at_least] else at_least
            creature, rarity = pick(rng, rarity, layer)
            p = per_creature(odds, layer, roll_luck)[rarity]
        variant, vp = roll_variant(rng, roll_luck if rolled_kind == "Normal" or rolled_kind == "Pity" else 1.0)
        guaranteed = at_least is not None and rarity == at_least
        first = (creature, rarity) not in seen
        first_variant = variant != "Normal" and variant not in variants_seen
        excitement = (1 / vp if variant != "Normal" else None) if guaranteed else 1 / (p * vp)
        grand = rarity if rarity in ("Legendary", "Mythic") else None
        full = bool(grand or first or first_variant or (excitement and excitement >= 100)
                    or last_full is None or t - last_full >= 20)
        tier = ladder_tier(excitement or 0)
        seconds = (GRAND_SECONDS[grand][tier] if grand else FULL_SECONDS[tier]) if full else QUICK_SECONDS
        if full:
            last_full = t
        seen.add((creature, rarity))
        if variant != "Normal":
            variants_seen.add(variant)
        count += 1
        if pity:
            pity_count = 0 if ORDER[rarity] >= ORDER[pity["Rarity"]] else pity_count + 1
        results.append((t, layer, rolled_kind, rarity, creature, full, tier, seconds, guaranteed, rank, variant))
    return results


def percentile(values, q):
    values = sorted(values)
    if not values:
        return None
    i = (len(values) - 1) * q
    lo, hi = math.floor(i), math.ceil(i)
    return values[lo] + (values[hi] - values[lo]) * (i - lo)


def hours(seconds):
    if seconds is None:
        return "-"
    if seconds < 3600:
        return f"{seconds / 60:.0f} min"
    return f"{seconds / 3600:.1f} h"


def analyse(name):
    scenario = SCENARIOS[name]
    data = json.loads((out_dir() / f"{name}.json").read_text(encoding="utf-8"))
    table = table_for(scenario.get("table"))
    pity = scenario.get("pity")
    rng = random.Random(20261216)
    lines = [f"## {name}"]
    # the economy (the sim's own)
    first_rescue = [s["rescues"][0][0] for s in data]
    first_rebirth = [s["runs"][0][1] for s in data if len(s["runs"]) > 1]
    rescues_per_hour = [len(s["rescues"]) / HOURS for s in data]
    lines.append(f"economy ({len(data)} seeds, {HOURS} h): first rescue {sum(first_rescue) / len(data):.0f} s; first rebirth "
                 f"{sum(first_rebirth) / max(1, len(first_rebirth)) / 60:.1f} min ({', '.join(f'{x / 60:.1f}' for x in first_rebirth)}); "
                 f"{sum(rescues_per_hour) / len(data):.0f} rescues an hour; rebirths by {HOURS} h: {[s['rank'] for s in data]}")
    reached = [s["runs"][0][6] for s in data if len(s["runs"][0]) > 6 and s["runs"][0][6] >= 0]
    if reached:
        lines.append(f"  first run: the rebirth level at {', '.join(f'{x / 60:.1f}' for x in reached)} min "
                     f"(average {sum(reached) / len(reached) / 60:.1f}; target 33-37 at 4 taps a second)")
    for lo, hi in STAGES:
        lengths, levels = [], []
        for s in data:
            for start, length, level, *_ in s["runs"]:
                if lo * 3600 <= start < hi * 3600 and start + length < HOURS * 3600 - 1:
                    lengths.append(length)
                    levels.append(level)
        if lengths:
            lines.append(f"  runs started {lo}-{hi} h: {len(lengths) / len(data):.1f} a player, {sum(lengths) / len(lengths) / 60:.0f} min each, "
                         f"deepest level {sum(levels) / len(levels):.0f} (max {max(levels)})")
    for depth in (51, 60, 70):
        reached_at = []
        for s in data:
            for number, (start, length, level, *_) in enumerate(s["runs"], 1):
                if level >= depth:
                    reached_at.append((number, start + length))
                    break
        if reached_at:
            lines.append(f"  level {depth} first reached in run {', '.join(str(n) for n, _ in reached_at)} "
                         f"(after {', '.join(hours(t) for _, t in reached_at)}; {len(reached_at)} of {len(data)} players)")
    for at in (2, 10, 30):
        bonus, dmg = [], []
        for s in data:
            before = [x for x in s["samples"] if x[0] <= at * 3600]
            if before:
                bonus.append(before[-1][3])
                dmg.append(before[-1][4])
        if bonus:
            lines.append(f"  at {at} h: pet bonus +{sum(bonus) / len(bonus) * 100:.0f}% breaking (damage x{sum(dmg) / len(dmg):.2f})")
    # the replays
    per_seed = max(1, REPLAYS // len(data))
    firsts = {r: [] for r in RARE_UP}
    reached = {r: 0 for r in RARE_UP}
    from_block = {r: 0 for r in RARE_UP}
    stage_counts = {stage: {r: 0.0 for r in RARE_UP} for stage in STAGES}
    book = {2: [], 10: [], 30: []}
    complete = {2: 0, 10: 0, 30: 0}
    guarantee_by = []
    full_count = quick_count = 0
    seconds_total = 0.0
    tiers = {}
    pity_raised = 0
    announces = 0
    rescues_total = 0
    gaps = []
    total = 0
    for s in data:
        times = [r[0] for r in s["rescues"]]
        for i in range(1, len(times)):
            gaps.append(times[i] - times[i - 1])
        for _ in range(per_seed):
            total += 1
            results = replay(s, table, pity, rng)
            got = {}
            seen_by = {}
            first_rare_index = None
            for index, (t, layer, kind, rarity, creature, full, tier, seconds, guaranteed, rank, variant) in enumerate(results, 1):
                if rarity in RARE_UP and rarity not in got:
                    got[rarity] = t
                    if kind == "MythicBlock":
                        from_block[rarity] += 1
                if rank == 0 and first_rare_index is None and ORDER[rarity] >= ORDER["Rare"]:
                    first_rare_index = index
                for stage in STAGES:
                    if stage[0] * 3600 <= t < stage[1] * 3600 and rarity in RARE_UP:
                        stage_counts[stage][rarity] += 1
                seen_by.setdefault(creature, t)
                if full:
                    full_count += 1
                    tiers[tier] = tiers.get(tier, 0) + 1
                else:
                    quick_count += 1
                seconds_total += seconds
                if kind == "Pity" and guaranteed:
                    pity_raised += 1
                if rarity in ("Legendary", "Mythic"):
                    announces += 1
                rescues_total += 1
            for rarity in RARE_UP:
                if rarity in got:
                    firsts[rarity].append(got[rarity])
                    reached[rarity] += 1
            if first_rare_index:
                guarantee_by.append(first_rare_index)
            for at in book:
                n = sum(1 for t in seen_by.values() if t <= at * 3600)
                book[at].append(n / len(ROSTER))
                if n == len(ROSTER):
                    complete[at] += 1
    lines.append(f"replays: {total} ({per_seed} per seed)")
    for rarity in RARE_UP:
        f = firsts[rarity]
        lines.append(f"  first {rarity}: median {hours(percentile(f, 0.5)) if len(f) * 2 > total else 'not within ' + str(HOURS) + ' h'}"
                     f" (a quarter by {hours(percentile(f, 0.25)) if len(f) * 4 > total else '-'}); "
                     f"{reached[rarity] / total * 100:.0f}% have one by {HOURS} h; "
                     f"{from_block[rarity] / max(1, reached[rarity]) * 100:.0f}% of those firsts from a Mythic Block")
    for stage in STAGES:
        span = (stage[1] - stage[0]) * total
        cells = ", ".join(f"{r} {stage_counts[stage][r] / span:.2f}" for r in RARE_UP)
        lines.append(f"  per hour, {stage[0]}-{stage[1]} h: {cells}")
    for at in book:
        lines.append(f"  Book at {at} h: {sum(book[at]) / len(book[at]) * 100:.0f}% (all 22: {complete[at] / total * 100:.0f}% of players)")
    lines.append(f"  first run's first Rare or better: by rescue {max(guarantee_by)} at the latest (median {percentile(guarantee_by, 0.5):.0f})")
    lines.append(f"  reveals: {full_count / rescues_total * 100:.0f}% full; {seconds_total / rescues_total:.1f} s of reveal a rescue on average "
                 f"(rescues {sum(gaps) / len(gaps):.0f} s apart); ladder rungs (full reveals): "
                 + ", ".join(f"{k}: {v / max(1, full_count) * 100:.1f}%" for k, v in sorted(tiers.items())))
    if pity:
        lines.append(f"  pity: raised {pity_raised / total / HOURS:.2f} blocks an hour to {pity['Rarity']} ({pity_raised / rescues_total * 100:.1f}% of rescues)")
    lines.append(f"  Legendary/Mythic blocks announced: {announces / total / HOURS:.3f} a player-hour, "
                 f"{announces / total / HOURS * SERVER_PLAYERS:.2f} an hour in a full server of {SERVER_PLAYERS}")
    return "\n".join(lines)


def main():
    command = sys.argv[1] if len(sys.argv) > 1 else "tables"
    names = [a for a in sys.argv[2:] if not a.startswith("--")] or list(SCENARIOS)
    if command == "tables":
        print(tables_report())
    elif command == "sim":
        for name in names:
            run_sim(name)
    elif command == "report":
        for name in names:
            print(analyse(name))
            print()
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
