#!/usr/bin/env python3
"""ladder_climb.py - the luck ladder's climb sounds (tools/make_sfx.py's ClimbStep<set><rung> and ClimbFinal<set><rung>,
sets A and B; RouletteConfig.Climb; AudioConfig.Roulette.Climb): the listening analysis, the review recordings and the
reveal's length by rung.

    python tools/ladder_climb.py --analyse   each set's numbers and a score; prints the set the analysis prefers
    python tools/ladder_climb.py --times     the full reveal's length by rung: before the climb (b662352) and now
    python tools/ladder_climb.py             the analysis, then store-assets/audio/review/ladder_climb_A.ogg and _B.ogg:
                                             a whole full reveal climbing to ABSOLUTE ZERO! (an Epic: bloom level 7),
                                             at the game's timings (RouletteConfig, read from the Luau) and mix
                                             (AudioConfig's volumes), the plot music on and ducked as in the game

What the analysis measures, on the uploaded files (store-assets/audio/Climb*.ogg) at the game's volumes:
  harsh    the share of energy above 6 kHz (the brief: under 1% on every file)
  peak     the loudest sample of the climb mixed as the game plays it (overlapping jumps, the bloom and the music): no clip
  on time  the landing hit's sharpest rise within 30 ms of Climb.Lead (the jump lands with the rung)
  punch    how far the hit stands over the riser before it (dB): each jump reads as a landing
  in key   the share of the sting's spectral peaks within 35 cents of a C major note (nothing clashes)
  note     the sting's strongest pitch class is the rung's own note (do re mi fa sol la do)
  grows    each rung louder and fuller than the one below (loudness and the count of strong partials)
  clear    how much of a step has died away by the next jump (the beats stay apart at 0.35-0.45 s)
  over     the climb's loudest moment over the bloom's and the roulette's (dB): the reveal's loudest sounds
"""
import os, re, subprocess, sys
import numpy as np
import soundfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
sys.path.insert(0, HERE)
import make_sfx as S  # noqa: E402
import roulette_demos as R  # noqa: E402

RATE = S.RATE
AUDIO = os.path.join(ROOT, "store-assets", "audio")
REVIEW = os.path.join(AUDIO, "review")
RUNGS = 7
NOTES = S.CLIMB_NOTES
C_MAJOR = {0, 2, 4, 5, 7, 9, 11}
BEFORE = "b662352"  # (main before the climb: the old ladder's timings)


# ---------------------------------------------------------------------------------------------------- the configs
def luau(path, rev=None):
    if rev:
        return subprocess.run(["git", "show", f"{rev}:{path}"], cwd=ROOT, capture_output=True, text=True, check=True).stdout
    return open(os.path.join(ROOT, path), encoding="utf-8").read()


def numbers(block, key):
    match = re.search(r"\b" + key + r" = \{([^}]*)\}", block)
    return [float(x) for x in match.group(1).split(",") if x.strip()]


def number(block, key):
    return float(re.search(r"\b" + key + r" = (-?[\d.]+)", block).group(1))


def roulette_config(rev=None):
    """RouletteConfig's Timing, Climb (absent before the climb: its Rung and TopRung instead) and Grand numbers."""
    text = luau("src/replicated/RouletteConfig.luau", rev)
    timing = text[text.index("RouletteConfig.Timing = {"):]
    timing = timing[: timing.index("\n}")]
    c = {"BuildUp": numbers(timing, "BuildUp"), "Pop": number(timing, "Pop"), "FirstGap": number(timing, "FirstGap"),
         "LastGap": numbers(timing, "LastGap"), "Ease": number(timing, "Ease"), "Land": number(timing, "Land"),
         "Fill": number(timing, "Fill"), "RevealHold": numbers(timing, "RevealHold"),
         "StepsMin": number(timing, "Min"), "StepsMax": number(timing, "Max"), "BarsOut": number(timing, r"Out")}
    if "RouletteConfig.Climb = {" in text:
        block = text[text.index("RouletteConfig.Climb = {"):]
        block = block[: block.index("\tLook = {")]
        c["Climb"] = {k: number(block, k) for k in ("Hold", "SpeedUp", "MinHold", "GrandFinalHold", "Lead")}
        c["Climb"]["FinalHold"] = numbers(block, "FinalHold")
    else:
        c["Rung"], c["TopRung"] = number(timing, "Rung"), number(timing, "TopRung")
    c["Grand"] = {}
    for kind in ("Legendary", "Mythic"):
        block = text[text.index("\t" + kind + " = {"):]
        block = block[: block.index("\n\t},")]
        c["Grand"][kind] = {k: float(v) for k, v in re.findall(r"(\w+) = (-?[\d.]+)(?=[,\s])", block)}
    return c


def by_tier(values, tier):
    return values[min(max(tier, 0), len(values) - 1)]


def climb(c, tier, start, grand=False, reduced=False):
    """RouletteRules.Climb in Python: the visits (rung, at, hold, final) and when the last one ends."""
    k = c["Climb"]
    if tier <= 0:
        return [], start
    final = k["GrandFinalHold"] if grand else k["FinalHold"][min(tier, len(k["FinalHold"])) - 1]
    if reduced:
        return [(tier, start, final, True)], start + final
    out, at, hold = [], start, k["Hold"]
    for rung in range(1, tier + 1):
        last = rung == tier
        h = final if last else max(k["MinHold"], hold)
        out.append((rung, at, h, last))
        at += h
        hold *= k["SpeedUp"]
    return out, at


def timeline(c, tier):
    """RouletteRules.Timeline in Python (before the climb: its old rungs; now: the climb)."""
    count = int(c["StepsMin"] + int((c["StepsMax"] - c["StepsMin"]) * min(1, tier / RUNGS) + 0.5))
    line = {"Break": by_tier(c["BuildUp"], tier)}
    steps = [line["Break"] + c["Pop"]]
    last = by_tier(c["LastGap"], tier)
    for i in range(1, count):
        k = (i - 1) / max(1, count - 2)
        steps.append(steps[-1] + c["FirstGap"] + (last - c["FirstGap"]) * k ** c["Ease"])
    line["Steps"], line["Landed"] = steps, steps[-1]
    if "Climb" in c:
        line["Climb"], line["Reveal"] = climb(c, tier, line["Landed"] + c["Land"])
    else:
        line["Climb"] = [(r, line["Landed"] + c["Land"] + (r - 1) * c["Rung"], c["Rung"], r == tier) for r in range(1, tier + 1)]
        line["Reveal"] = line["Landed"] + c["Land"] + tier * c["Rung"] + (c["TopRung"] if tier > 0 else 0)
    line["Leave"] = line["Reveal"] + c["Fill"] + by_tier(c["RevealHold"], tier)
    line["End"] = line["Leave"] + c["BarsOut"]
    return line


def grand_end(c, kind, tier):
    """RouletteRules.GrandTimeline's end in Python (before: its old rungs; now: the climb from "Lucky!")."""
    g, t = c["Grand"][kind], c
    steps = [g["BuildUp"] + t["Pop"]]
    eased = int(g["Steps"]) - 2
    for i in range(1, eased):
        k = (i - 1) / max(1, eased - 2)
        steps.append(steps[-1] + t["FirstGap"] + (g["LastGap"] - t["FirstGap"]) * k ** t["Ease"])
    slam = steps[-1] + g["TeaseGap"] + g["Silence"] + g["HitAt"]
    rungs = tier if tier >= g["LadderFrom"] else 0
    if "Climb" in c:
        _, ends = climb(c, rungs, slam + g["RungsAfter"], grand=True)
        reveal = max(ends if rungs else 0, slam + g["RevealAfter"])
    else:
        reveal = max(slam + g["RungsAfter"] + rungs * g["Rung"] + 0.15 if rungs else 0, slam + g["RevealAfter"])
    return reveal + g["RevealHold"] + t["BarsOut"]


def volumes():
    text = luau("src/replicated/AudioConfig.luau")
    block = text[text.index("local CLIMB_VOLUMES"):]
    return {"Step": numbers(block, "Step"), "Final": numbers(block, "Final")}


# ---------------------------------------------------------------------------------------------------- the files
def load(name):
    sound, rate = soundfile.read(os.path.join(AUDIO, name + ".ogg"))
    assert rate == RATE, name
    return sound if sound.ndim == 1 else sound.mean(axis=1)


def jumps(style):
    return ({r: load(f"ClimbStep{style}{r}") for r in range(1, RUNGS + 1)},
            {r: load(f"ClimbFinal{style}{r}") for r in range(1, RUNGS + 1)})


def envelope(sound, ms=5):
    window = max(1, int(ms / 1000 * RATE))
    return np.sqrt(np.convolve(sound ** 2, np.ones(window) / window, mode="same"))


def loudness(sound):
    """The loudest 100 ms RMS (make_sfx.master's measure), in dB."""
    window = int(0.1 * RATE)
    power = np.convolve(sound ** 2, np.ones(window) / window, mode="valid") if len(sound) > window else [np.mean(sound ** 2)]
    return 10 * np.log10(np.max(power) + 1e-12)


def harsh(sound):
    power = np.abs(np.fft.rfft(sound)) ** 2
    freqs = np.fft.rfftfreq(len(sound), 1 / RATE)
    return float(power[freqs > 6000].sum() / (power.sum() + 1e-12))


def peaks(sound, floor_db=-30):
    """The sting's spectral peaks above 150 Hz within floor_db of the strongest: (frequency, power) pairs."""
    window = sound * np.hanning(len(sound))
    spectrum = np.abs(np.fft.rfft(window, n=1 << 17)) ** 2
    freqs = np.fft.rfftfreq(1 << 17, 1 / RATE)
    keep = (freqs > 150) & (freqs < 6000)
    f, p = freqs[keep], spectrum[keep]
    local = (p[1:-1] > p[:-2]) & (p[1:-1] > p[2:]) & (p[1:-1] > p.max() * 10 ** (floor_db / 10))
    return f[1:-1][local], p[1:-1][local]


def pitch_class(freq):
    midi = 69 + 12 * np.log2(freq / 440)
    return int(round(midi)) % 12, abs(midi - round(midi)) * 100


def sting_of(sound, lead, seconds=0.35):
    start = int((lead + 0.01) * RATE)
    return sound[start: start + int(seconds * RATE)]


def measure(style, vol, lead):
    steps, finals = jumps(style)
    rows = []
    for kind, files in (("Step", steps), ("Final", finals)):
        for rung in range(1, RUNGS + 1):
            s = files[rung]
            env = envelope(s)
            rise = np.diff(env)
            near = slice(int((lead - 0.05) * RATE), int((lead + 0.05) * RATE))
            hit_at = (near.start + int(np.argmax(rise[near]))) / RATE
            before = env[int((lead - 0.06) * RATE): int((lead - 0.01) * RATE)].mean() + 1e-9
            after = env[int(lead * RATE): int((lead + 0.05) * RATE)].max()
            sting = sting_of(s, lead)
            f, p = peaks(sting)
            classes = [pitch_class(x) for x in f]
            in_key = float(sum(pw for pw, (pc, cents) in zip(p, classes) if pc in C_MAJOR and cents < 35) / (p.sum() + 1e-12))
            strongest = {}
            for pw, (pc, _) in zip(p, classes):
                strongest[pc] = strongest.get(pc, 0) + pw
            target = pitch_class(S.note(NOTES[rung - 1]))[0]
            hold = 0.45 * 0.95 ** (rung - 1)
            tail = s[int((lead + max(0.35, hold)) * RATE):]
            rows.append({
                "kind": kind, "rung": rung, "length": len(s) / RATE, "harsh": harsh(s),
                "late": hit_at - lead, "punch": 20 * np.log10(after / before),
                "in_key": in_key, "note": max(strongest, key=strongest.get) == target if kind == "Step" else target in sorted(strongest, key=strongest.get)[-3:],
                "partials": int(np.sum(p > p.max() * 10 ** (-20 / 10))),
                "loud": loudness(s * vol[kind][rung - 1]),
                "clear": 1 - float(np.sum(tail ** 2) / (np.sum(s[int(lead * RATE):] ** 2) + 1e-12)),
            })
    return rows


def climb_track(style, c, vol, tier=RUNGS, start=0.0, line=None):
    """The climb alone at the game's volumes and timings: each jump's file starting Lead before its rung lands."""
    steps, finals = jumps(style)
    visits, ends = (line["Climb"], line["Reveal"]) if line else climb(c, tier, start + c["Climb"]["Lead"])
    parts = []
    for rung, at, _, final in visits:
        sound = (finals if final else steps)[rung] * vol["Final" if final else "Step"][rung - 1]
        parts.append((sound, at - c["Climb"]["Lead"]))
    return S.mix(*parts), visits, ends


def analyse(verbose=True):
    c = roulette_config()
    vol = volumes()
    lead = c["Climb"]["Lead"]
    # the other reveal sounds at the game's volumes (the bloom at its loudest level, the roulette's presses, the burst)
    bloom = load("RevealBloomB7") * 0.65
    press = load("KeyC8") * 0.36 * 1.25
    land = load("KeyLandC") * 0.55
    burst = load("RevealBurst") * 0.55
    others = max(loudness(bloom), loudness(press), loudness(land), loudness(burst))
    scores = {}
    for style in ("A", "B"):
        rows = measure(style, vol, lead)
        track, _, _ = climb_track(style, c, vol)
        music = R.music_bed(len(track) / RATE + 0.5) * R.MIX["Duck"]
        mixed = S.place(music, track, 0)
        bloom_at = len(track) / RATE - 1.0
        mixed = S.place(mixed, bloom, max(0, bloom_at))
        peak = float(np.max(np.abs(mixed)))
        steps = [r for r in rows if r["kind"] == "Step"]
        finals = [r for r in rows if r["kind"] == "Final"]
        grows_loud = sum(b["loud"] >= a["loud"] - 0.3 for a, b in zip(steps, steps[1:])) / (RUNGS - 1)
        grows_full = sum(b["partials"] >= a["partials"] for a, b in zip(steps, steps[1:])) / (RUNGS - 1)
        fin_grows = sum(b["loud"] >= a["loud"] - 0.3 for a, b in zip(finals, finals[1:])) / (RUNGS - 1)
        worst_harsh = max(r["harsh"] for r in rows)
        on_time = np.mean([abs(r["late"]) < 0.03 for r in rows])
        punch = np.mean([r["punch"] for r in rows])
        in_key = np.mean([r["in_key"] for r in rows])
        notes = np.mean([r["note"] for r in rows])
        clear = np.mean([r["clear"] for r in steps])
        over = max(r["loud"] for r in rows) - others
        if verbose:
            print(f"== Climb {style} ==")
            print("kind   rung  length  harsh>6k  hit late  punch  in key  note  partials  loudness  clear by next")
            for r in rows:
                print("%-5s  %4d  %5.2fs  %7.2f%%  %+6.0fms  %4.1fdB  %5.0f%%  %4s  %8d  %6.1fdB  %8.0f%%" % (
                    r["kind"], r["rung"], r["length"], 100 * r["harsh"], 1000 * r["late"], r["punch"], 100 * r["in_key"],
                    "yes" if r["note"] else "no", r["partials"], r["loud"], 100 * r["clear"]))
        ok_harsh = worst_harsh < 0.01
        ok_peak = peak < 1.0
        score = (3 * on_time + 0.25 * min(punch, 12) + 4 * in_key + 2 * notes + 2 * grows_loud + 1.5 * grows_full
                 + 1.5 * fin_grows + 3 * clear + 0.3 * min(over, 6) - (0 if ok_harsh else 10) - (0 if ok_peak else 10)
                 - 200 * worst_harsh)
        scores[style] = score
        if verbose:
            print(f"harsh worst {100 * worst_harsh:.2f}% ({'ok' if ok_harsh else 'OVER 1%'})  mixed peak {peak:.2f} ({'ok' if ok_peak else 'CLIPS'})"
                  f"  hits on time {on_time:.2f}  punch {punch:.1f} dB  in key {100 * in_key:.0f}%  rung's note {notes:.2f}"
                  f"  steps grow louder {grows_loud:.2f} fuller {grows_full:.2f}  finals grow {fin_grows:.2f}"
                  f"  clear by the next jump {100 * clear:.0f}%  over the other reveal sounds {over:+.1f} dB  ->  score {score:.2f}")
    best = max(scores, key=scores.get)
    if verbose:
        print(f"chosen by the analysis: {best}")
    return best, scores


# ---------------------------------------------------------------------------------------------------- the recordings
def review(style, c, vol, tier=RUNGS):
    """A whole full reveal climbing to `tier` at the game's timings and mix: the bars and the 8 dB duck, the crackle,
    the burst at the break, the roulette's presses (shuffled, slowing) and the landing press, the climb, then the bloom
    (level 7: a miracle) BloomPop before the fill with an Epic's jingle on its pop; the music back after the bloom."""
    line = timeline(c, tier)
    rng = np.random.default_rng(5)
    crackle = S.mix(*[(load(f"Crack{min(4, 1 + i // 2)}") * R.MIX["Crackle"] * (0.5 + 0.1 * i), line["Break"] * (i / 8) ** 0.8) for i in range(8)])
    parts = [(crackle, 0.3), (load("RevealBurst") * R.MIX["Burst"], 0.3 + line["Break"])]
    presses = [load(f"KeyC{v}") for v in range(1, 9)]
    order = list(rng.permutation(8))
    for i, at in enumerate(line["Steps"][:-1]):
        k = i / max(1, len(line["Steps"]) - 2)
        parts.append((R.at_speed(presses[order[i % 8]], 1.0 - 0.07 * k) * R.MIX["Press"] * (1 + 0.25 * k), 0.3 + at))
    parts.append((load("KeyLandC") * R.MIX["Land"], 0.3 + line["Landed"]))
    shifted = dict(line, Climb=[(r, 0.3 + at, h, f) for r, at, h, f in line["Climb"]], Reveal=0.3 + line["Reveal"])
    track, _, _ = climb_track(style, c, vol, line=shifted)
    parts.append((track, 0))
    fill = 0.3 + line["Reveal"]
    bloom = load("RevealBloomB7") * R.MIX["Bloom"][6]
    parts.append((bloom, fill - S.BLOOM_POP))
    parts.append((load("RescueEpic") * R.MIX["Jingle"]["Epic"], fill))
    timeline_track = S.mix(*parts)
    total = len(timeline_track) / RATE + 1.5
    back = max(0.3 + line["Leave"], fill - S.BLOOM_POP + len(bloom) / RATE)
    return S.place(R.duck(R.music_bed(total), 0.3, back), timeline_track, 0), line


def write(path, sound):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak = float(np.max(np.abs(sound)))
    if peak > 0.97:
        sound = sound * (0.97 / peak)
    data = sound.astype(np.float32)
    with soundfile.SoundFile(path, "w", RATE, 1, format="OGG", subtype="VORBIS") as handle:
        for start in range(0, len(data), 4096):
            handle.write(data[start:start + 4096])
    print("%-40s %5.2f s  peak %.2f%s" % (os.path.relpath(path, ROOT), len(sound) / RATE, min(peak, 0.97), " (limited from %.2f)" % peak if peak > 0.97 else ""))


def times():
    old, new = roulette_config(BEFORE), roulette_config()
    print("rung  full reveal before  now    added  (bars in to bars out)")
    for tier in range(0, RUNGS + 1):
        a, b = timeline(old, tier)["End"], timeline(new, tier)["End"]
        print("%4d  %13.2f s  %5.2f s  %+5.2f s" % (tier, a, b, b - a))
    print("grand (the ladder from rung %d):" % int(new["Grand"]["Legendary"]["LadderFrom"]))
    for kind in ("Legendary", "Mythic"):
        for tier in (0, 3, 5, 7):
            a, b = grand_end(old, kind, tier), grand_end(new, kind, tier)
            print("  %-9s rung %d  %5.2f s -> %5.2f s  %+5.2f s" % (kind, tier, a, b, b - a))


def main():
    if "--times" in sys.argv:
        times()
        return
    best, _ = analyse()
    if "--analyse" in sys.argv:
        return
    c, vol = roulette_config(), volumes()
    for style in ("A", "B"):
        sound, line = review(style, c, vol)
        write(os.path.join(REVIEW, f"ladder_climb_{style}.ogg"), sound)
    print("the climb: " + ", ".join("%d at %.2f s" % (r, 0.3 + at) for r, at, _, _ in line["Climb"]) + "; the fill at %.2f s" % (0.3 + line["Reveal"]))
    print(f"(the analysis prefers {best})")


if __name__ == "__main__":
    main()
