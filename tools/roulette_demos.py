#!/usr/bin/env python3
"""roulette_demos.py - listening demos of the roulette reveal's sounds (tools/make_sfx.py's key presses and ladder
stings), written to store-assets/audio/candidates/roulette/ (never uploaded):

  roulette_A.ogg, roulette_B.ogg, roulette_C.ogg   each key-press style: a full roulette at real speed (12 steps, fast
                                                   to slow, ease-out), each press shuffled among the style's variants and
                                                   a touch fuller and lower as it slows, ending on the landing press
  ladder_A.ogg, ladder_B.ogg                       each ladder style: the full climb, "Lucky!" to "ABSOLUTE ZERO!"
  complete_demo.ogg                                the chosen pair at the game's mix (AudioConfig volumes): the plot
                                                   music ducking 8 dB, the rising crackle, the burst, the roulette and
                                                   the ladder up to "Ultra Lucky!"
  bloom_levels_A.ogg, bloom_levels_B.ogg           each reveal-bloom candidate, levels 1 (Common) to 7 (a miracle)
  reveal_full_A.ogg, reveal_full_B.ogg             a whole full reveal at the game's mix, music on: the crackle, the
                                                   burst, the presses, the ladder to "Super Lucky!", the bloom with the
                                                   jingle on its pop (an Epic Crystal: level 4), the music back up after
  reveal_legendary_A.ogg, reveal_legendary_B.ogg   the same for a Legendary (level 5: the deep swell under it)
  reveal_quick_A.ogg, reveal_quick_B.ogg           three quick reveals (Common, Uncommon, Rare): the landing press, the
                                                   short bloom and the jingle
  ready_chime.ogg                                  the final-blow cue (a block waiting for your tap)
  grand_legendary_A.ogg, grand_legendary_B.ogg     a whole grand Legendary reveal (a Frost Wyrm) at the game's mix, music
                                                   on: the riser and ground pulses, the tease, the silence, the landing
                                                   hit, two rungs, the fanfare, the Wyrm's roar, the jingle and sleigh
                                                   bells under the fanfare's end, the music back after; A orchestral
                                                   brass and timpani, B synth-heavy epic with choir
  grand_mythic_A.ogg, grand_mythic_B.ogg           the same for a Mythic (an Aurora Kitsune, three rungs)

    python tools/roulette_demos.py            (the chosen styles: CHOSEN below, the same as AudioConfig.Roulette)
    python tools/roulette_demos.py --analyse  the listening analysis of the bloom and grand candidates only (no files)
"""
import os, sys
import numpy as np
import soundfile
from scipy import signal

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_sfx as S  # noqa: E402

OUT = os.path.join(HERE, "..", "store-assets", "audio", "candidates", "roulette")
RATE = S.RATE
CHOSEN = {"Key": "C", "Ladder": "A", "Bloom": "B", "Grand": "A", "Climb": "B"}
# the game's mix (AudioConfig.Roulette and Music): volumes at the default sliders
MIX = {"Press": 0.36, "Land": 0.55, "Burst": 0.55, "Crackle": 0.45, "Music": 0.35, "Duck": 10 ** (-8 / 20),
       "Ladder": [0.62, 0.7, 0.78, 0.85, 0.9, 0.95, 1.0],
       "Bloom": [0.4, 0.43, 0.46, 0.5, 0.55, 0.6, 0.65], "Quick": [0.36, 0.38, 0.4, 0.43, 0.46, 0.5, 0.54],
       "Jingle": {"Common": 0.45, "Uncommon": 0.48, "Rare": 0.5, "Epic": 0.55, "Legendary": 0.6, "Mythic": 0.65}, "Ready": 0.3,
       "Riser": 0.75, "Almost": 0.5, "Hit": 1.0, "Fanfare": 0.85, "Voice": 0.8, "Bells": 0.4}
# the roulette's steps: 12, ease-out (RouletteConfig.Timing: FirstGap, LastGap at rung 4, Ease)
STEPS, FIRST_GAP, LAST_GAP = 12, 0.06, 0.38


def mastered(sound):
    return S.master(sound)


def at_speed(sound, speed):
    """Plays a sound at `speed` (1 = as is; 0.95 = a little lower and longer), as Roblox's PlaybackSpeed does."""
    if abs(speed - 1) < 1e-6:
        return sound
    return signal.resample(sound, int(len(sound) / speed))


def gaps(steps=STEPS):
    out = []
    for i in range(steps - 1):
        k = i / max(1, steps - 2)
        out.append(FIRST_GAP + (LAST_GAP - FIRST_GAP) * k ** 2.2)  # (ease-out: quick at first, slowing at the end)
    return out


def roulette(style, rng):
    presses = [mastered(S.key_press(style, v)) for v in range(1, S.KEY_VARIANTS + 1)]
    land = mastered(S.key_press(style, 1, land=True))
    order, last = [], None
    track, at = np.zeros(1), 0.0
    for i, gap in enumerate(gaps() + [None]):
        k = i / (STEPS - 1)
        if gap is None:
            track = S.place(track, land * MIX["Land"], at)
            break
        # a shuffled variant (never the same twice running), a touch fuller and lower as the wheel slows
        if not order:
            order = list(rng.permutation(len(presses)))
            if order[0] == last:
                order.append(order.pop(0))
        index = order.pop(0)
        last = index
        sound = at_speed(presses[index], 1.0 - 0.07 * k) * MIX["Press"] * (1 + 0.25 * k)
        track = S.place(track, sound, at)
        at += gap
    return track, at


def ladder_climb(style, upto=7, start=0.0, gap=0.62):
    track, at = np.zeros(1), start
    for tier in range(1, upto + 1):
        track = S.place(track, mastered(S.ladder(style, tier)) * MIX["Ladder"][tier - 1], at)
        at += gap + 0.05 * tier
    return track, at


def write(name, sound):
    os.makedirs(OUT, exist_ok=True)
    peak = np.max(np.abs(sound))
    if peak > 0.97:
        sound = sound * (0.97 / peak)
    path = os.path.join(OUT, name)
    # (in blocks: libsndfile's Vorbis encoder overflows its stack on a long buffer written at once, on Windows)
    data = sound.astype(np.float32)
    with soundfile.SoundFile(path, "w", RATE, 1, format="OGG", subtype="VORBIS") as handle:
        for start in range(0, len(data), 4096):
            handle.write(data[start:start + 4096])
    print("%-20s %5.2f s  peak %.2f" % (name, len(sound) / RATE, min(peak, 0.97)))


def bloom_metrics(sound):
    """What the listening analysis measures on a (mastered) bloom."""
    spectrum = np.abs(np.fft.rfft(sound * np.hanning(len(sound))))
    freqs = np.fft.rfftfreq(len(sound), 1 / RATE)
    power = spectrum ** 2
    total = power.sum() + 1e-12
    window = int(0.01 * RATE)
    env = np.sqrt(np.convolve(sound ** 2, np.ones(window) / window, mode="same"))
    peak_at = np.argmax(env) / RATE
    rise = np.max(np.diff(env[:: window // 2])) / (env.max() + 1e-9)  # the sharpest 5 ms step up (1 = a click)
    return {
        "length": len(sound) / RATE,
        "centroid": float((freqs * power).sum() / total),
        "low": float(power[freqs < 250].sum() / total),
        "harsh": float(power[freqs > 6000].sum() / total),
        "peak_at": float(peak_at),
        "rise": float(rise),
        "spectrum": (freqs, power / total),
    }


def overlap(a, b):
    """How much two sounds sit in the same bands (0 = apart, 1 = the same spectrum): cosine of their 1/3-octave powers."""
    edges = 100 * 2 ** (np.arange(0, 22) / 3)
    def bands(m):
        f, p = m["spectrum"]
        return np.array([p[(f >= lo) & (f < hi)].sum() for lo, hi in zip(edges[:-1], edges[1:])])
    x, y = bands(a), bands(b)
    return float(np.dot(x, y) / (np.linalg.norm(x) * np.linalg.norm(y) + 1e-12))


def analyse():
    """The bloom candidates side by side: each level's length, brightness (spectral centroid), low share (the swell),
    harsh share above 6 kHz, where its loudest moment lands (it should be the pop, BLOOM_POP) and how sharp its onset
    is (no clicks); how much it masks the rescue jingle it plays under (a lower overlap leaves the jingle clear); and
    whether the levels grow (brightness, lows from Legendary, length). Prints a score per candidate."""
    rarities = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Mythic"]
    scores = {}
    for style in ("A", "B"):
        print(f"== Bloom {style} ==")
        print("level  length  centroid  low<250  harsh>6k  peak at  onset  overlap with jingle")
        rows = []
        for level in range(1, 8):
            m = bloom_metrics(mastered(S.reveal_bloom(style, level)))
            jingle = bloom_metrics(mastered(S.rescue(rarities[level - 1])))
            m["overlap"] = overlap(m, jingle)
            rows.append(m)
            print("%5d  %5.2fs  %6.0f Hz  %6.1f%%  %7.1f%%  %5.2fs  %5.2f  %5.2f" % (level, m["length"], m["centroid"], 100 * m["low"],
                  100 * m["harsh"], m["peak_at"], m["rise"], m["overlap"]))
        quick = [bloom_metrics(mastered(S.reveal_bloom(style, lv, short=True))) for lv in range(1, 8)]
        grows = sum(1 for a, b in zip(rows, rows[1:]) if b["length"] >= a["length"] - 0.05) / 6
        swell = np.mean([r["low"] for r in rows[4:]]) / max(1e-6, np.mean([r["low"] for r in rows[:4]]))
        harsh = np.mean([r["harsh"] for r in rows])
        mask = np.mean([r["overlap"] for r in rows])
        on_pop = np.mean([1.0 if abs(r["peak_at"] - S.BLOOM_POP) < 0.12 else 0.0 for r in rows])
        clicks = max(r["rise"] for r in rows + quick)
        score = 2 * grows + min(3, swell) + 2 * on_pop + 3 * (1 - mask) - 10 * harsh - (2 if clicks > 0.9 else 0)
        scores[style] = score
        print(f"quick lengths {', '.join('%.2f' % q['length'] for q in quick)} s")
        print(f"levels grow {grows:.2f}  swell (lows L5-7 / L1-4) x{swell:.1f}  harsh {100 * harsh:.1f}%  jingle overlap {mask:.2f}"
              f"  loudest on the pop {on_pop:.2f}  sharpest onset {clicks:.2f}  ->  score {score:.2f}")
    best = max(scores, key=scores.get)
    print(f"chosen by the analysis: {best}")
    return best


def music_bed(total):
    music, rate = soundfile.read(os.path.join(HERE, "..", "store-assets", "audio", "music", "WinterPlot.ogg"))
    if music.ndim > 1:
        music = music.mean(axis=1)
    if rate != RATE:
        music = signal.resample(music, int(len(music) * RATE / rate))
    return np.tile(music, int(np.ceil(total * RATE / len(music))) + 1)[: int(total * RATE)] * MIX["Music"]


def duck(music, duck_in, duck_out):
    t = np.arange(len(music)) / RATE
    gain = np.ones(len(t))
    gain = np.where(t >= duck_in, 1 - (1 - MIX["Duck"]) * np.clip((t - duck_in) / 0.4, 0, 1), gain)
    gain = np.where(t >= duck_out, MIX["Duck"] + (1 - MIX["Duck"]) * np.clip((t - duck_out) / 0.8, 0, 1), gain)
    return music * gain


def full_reveal(style, level, rarity, rungs):
    """A whole full reveal at the game's mix: the bars and duck at 0.3 s, the crackle build-up, the burst, the roulette,
    the ladder, then the bloom starting BLOOM_POP before the fill with the jingle on its pop; the music comes back up
    once the bloom has finished (RescueReveal: max(the bars leaving, the bloom's end))."""
    crackle = S.mix(*[(mastered(S.crack(min(4, 1 + i // 2))) * MIX["Crackle"] * (0.5 + 0.1 * i), 0.18 * i ** 0.8) for i in range(8)])
    burst = mastered(S.reveal_burst()) * MIX["Burst"]
    press_track, press_end = roulette(CHOSEN["Key"], np.random.default_rng(3))
    ladder_track, ladder_end = ladder_climb(CHOSEN["Ladder"], upto=rungs) if rungs > 0 else (np.zeros(1), 0.0)
    build = 1.0
    start = 0.3 + build + 0.25 + 0.25
    ladder_at = start + press_end + 0.35
    fill_at = ladder_at + (ladder_end + 0.1 if rungs > 0 else 0)
    bloom = mastered(S.reveal_bloom(style, level)) * MIX["Bloom"][level - 1]
    jingle = mastered(S.rescue(rarity)) * MIX["Jingle"][rarity]
    timeline = S.mix((crackle, 0.3), (burst, 0.3 + build), (press_track, start), (ladder_track, ladder_at),
                     (bloom, fill_at - S.BLOOM_POP), (jingle, fill_at))
    total = len(timeline) / RATE + 1.2
    leave = fill_at + 1.25
    back = max(leave, fill_at - S.BLOOM_POP + len(bloom) / RATE)
    return S.place(duck(music_bed(total), 0.3, back), timeline, 0)


def quick_reveals(style):
    land = mastered(S.key_press(CHOSEN["Key"], 1, land=True)) * MIX["Land"]
    parts, at = [], 0.6
    for level, rarity in ((1, "Common"), (2, "Uncommon"), (3, "Rare")):
        quick = mastered(S.reveal_bloom(style, level, short=True)) * MIX["Quick"][level - 1]
        jingle = mastered(S.rescue(rarity)) * MIX["Jingle"][rarity]
        parts += [(land, at), (quick, at), (jingle, at + S.QUICK_POP)]
        at += 2.6
    timeline = S.mix(*parts)
    return S.place(music_bed(len(timeline) / RATE + 0.5), timeline, 0)


def grand_config():
    """RouletteConfig.Grand's numbers for each kind (read from the Luau file: one source of truth)."""
    import re
    text = open(os.path.join(HERE, "..", "src", "replicated", "RouletteConfig.luau"), encoding="utf-8").read()
    out = {}
    for kind in ("Legendary", "Mythic"):
        block = text[text.index("\t" + kind + " = {"):]
        block = block[: block.index("\n\t},")]
        values = {k: float(v) for k, v in re.findall(r"(\w+) = (-?[\d.]+)(?=[,\s])", block)}
        values["Pulses"] = [float(x) for x in re.search(r"Pulses = \{([^}]*)\}", block).group(1).split(",") if x.strip()]
        out[kind] = values
    timing = text[text.index("RouletteConfig.Timing"):]
    out["FirstGap"] = float(re.search(r"FirstGap = ([\d.]+)", timing).group(1))
    out["Ease"] = float(re.search(r"Ease = ([\d.]+)", timing).group(1))
    out["Pop"] = float(re.search(r"Pop = ([\d.]+)", timing).group(1))
    return out


def grand_timeline(kind, tier):
    """RouletteRules.GrandTimeline, in Python (the demos play the game's own timings)."""
    c = grand_config()
    g = c[kind]
    line = {"Break": g["BuildUp"], "Pulses": g["Pulses"]}
    steps = [g["BuildUp"] + c["Pop"]]
    eased = int(g["Steps"]) - 2
    for i in range(1, eased):
        k = (i - 1) / max(1, eased - 2)
        steps.append(steps[-1] + c["FirstGap"] + (g["LastGap"] - c["FirstGap"]) * k ** c["Ease"])
    line["Tease"] = steps[-1]
    line["NearMiss"] = steps[-1] + g["TeaseGap"]
    line["Landed"] = line["NearMiss"] + g["Silence"]
    line["Steps"] = steps + [line["NearMiss"], line["Landed"]]
    line["Slam"] = line["Landed"] + g["HitAt"]
    import ladder_climb as L  # (the climb's own timings: RouletteRules.Climb in Python)
    rungs = tier if tier >= g["LadderFrom"] else 0
    line["Climb"], ends = L.climb(L.roulette_config(), rungs, line["Slam"] + g["RungsAfter"], grand=True)
    line["Rungs"] = [at for _, at, _, _ in line["Climb"]]
    line["Reveal"] = max(ends if rungs else 0, line["Slam"] + g["RevealAfter"])
    line["Leave"] = line["Reveal"] + g["RevealHold"]
    line["VoiceAt"] = g["VoiceAt"]
    line["JingleLead"] = g["JingleLead"]
    return line


def analyse_grand():
    """The landing-hit and fanfare candidates side by side: harsh share above 6 kHz (keep it soft, like bloom B), the
    hit's punch (crest factor: peak over loudness) and weight (lows under 120 Hz), clicks, each fanfare's length, and how
    much the fanfare's end masks the rescue jingle layered under it. Prints a score per candidate."""
    scores = {}
    for style in ("A", "B"):
        print(f"== Grand {style} ==")
        harsh, weight, punch, clicks, overlaps, lengths = [], [], [], [], [], []
        for kind in ("Legendary", "Mythic"):
            hit = mastered(S.grand_hit(style, kind))
            fan = mastered(S.grand_fanfare(style, kind))
            hm, fm = bloom_metrics(hit), bloom_metrics(fan)
            f, p = hm["spectrum"]
            low = float(p[f < 120].sum())
            rms = np.sqrt(np.mean(hit[int(S.HIT_LEAD * RATE): int((S.HIT_LEAD + 0.5) * RATE)] ** 2)) + 1e-9
            crest = float(np.max(np.abs(hit)) / rms)
            jingle = bloom_metrics(mastered(S.rescue(kind)))
            end = bloom_metrics(fan[-int(2.0 * RATE):])
            ov = overlap(end, jingle)
            harsh += [hm["harsh"], fm["harsh"]]
            weight.append(low)
            punch.append(crest)
            clicks += [hm["rise"], fm["rise"]]
            overlaps.append(ov)
            lengths.append(len(fan) / RATE)
            print(f"{kind:9s} hit: harsh>6k {100 * hm['harsh']:.1f}%  lows<120 {100 * low:.1f}%  crest {crest:.1f}  onset {hm['rise']:.2f}"
                  f" | fanfare: {len(fan) / RATE:.2f} s  harsh>6k {100 * fm['harsh']:.1f}%  centroid {fm['centroid']:.0f} Hz  end-vs-jingle overlap {ov:.2f}")
        h, w, c, o = np.mean(harsh), np.mean(weight), np.mean(punch), np.mean(overlaps)
        within = np.mean([1.0 if 4.0 <= L <= 6.5 else 0.0 for L in lengths])
        score = 3 * min(1, w / 0.3) + 0.4 * min(c, 6) + 3 * (1 - o) + 2 * within - 20 * h - (2 if max(clicks) > 0.9 else 0)
        scores[style] = score
        print(f"harsh {100 * h:.1f}%  lows {100 * w:.1f}%  crest {c:.1f}  jingle overlap {o:.2f}  lengths ok {within:.2f}  sharpest onset {max(clicks):.2f}"
              f"  ->  score {score:.2f}")
    best = max(scores, key=scores.get)
    print(f"chosen by the analysis: {best}")
    return best


def grand_demo(style, kind, creature_voice, tier):
    """A whole grand reveal at the game's mix (AudioConfig volumes), music on: ducked 8 dB with the bars, fully from the
    near miss (the silence) to the fanfare's end, then back up."""
    line = grand_timeline(kind, tier)
    riser = mastered(S.grand_riser(kind)) * MIX["Riser"]
    crackle = S.mix(*[(mastered(S.crack(min(4, 1 + i // 2))) * MIX["Crackle"] * 0.5 * (0.5 + 0.1 * i), line["Break"] * (i / 8) ** 0.8) for i in range(8)])
    burst = mastered(S.reveal_burst()) * MIX["Burst"]
    presses = [mastered(S.key_press(CHOSEN["Key"], v)) for v in range(1, S.KEY_VARIANTS + 1)]
    parts = [(riser, 0), (crackle, 0.2), (burst, line["Break"])]
    steps = line["Steps"]
    for i, at in enumerate(steps[1:-1]):
        k = i / max(1, len(steps) - 3)
        parts.append((at_speed(presses[i % len(presses)], 1.0 - 0.07 * k) * MIX["Press"] * (1 + 0.25 * k), at))
    parts.append((mastered(S.grand_almost()) * MIX["Almost"], line["NearMiss"]))
    parts.append((mastered(S.key_press(CHOSEN["Key"], 1, land=True)) * MIX["Land"], line["Landed"]))
    parts.append((mastered(S.grand_hit(style, kind)) * MIX["Hit"], line["Slam"] - S.HIT_LEAD))
    import ladder_climb as L  # (the climb's jumps, each started Climb.Lead before its rung lands)
    vol = L.volumes()
    lead = L.roulette_config()["Climb"]["Lead"]
    for rung, at, _, final in line["Climb"]:
        kind = "Final" if final else "Step"
        parts.append((L.load(f"Climb{kind}{CHOSEN['Climb']}{rung}") * vol[kind][rung - 1], at - lead))
    fanfare = mastered(S.grand_fanfare(style, kind)) * MIX["Fanfare"]
    parts.append((fanfare, line["Reveal"]))
    parts.append((mastered(creature_voice()) * MIX["Voice"], line["Reveal"] + line["VoiceAt"]))
    fanfare_end = line["Reveal"] + len(fanfare) / RATE
    jingle_at = fanfare_end - line["JingleLead"]
    parts.append((mastered(S.rescue(kind)) * MIX["Jingle"][kind], jingle_at))
    parts.append((mastered(S.sleigh_bells()) * MIX["Bells"], jingle_at))
    timeline = S.mix(*parts)
    total = len(timeline) / RATE + 1.5
    music = music_bed(total)
    t = np.arange(len(music)) / RATE
    gain = np.ones(len(t))
    gain = np.where(t >= 0.3, 1 - (1 - MIX["Duck"]) * np.clip((t - 0.3) / 0.4, 0, 1), gain)
    gain = np.where(t >= line["NearMiss"], MIX["Duck"] * (1 - np.clip((t - line["NearMiss"]) / 0.15, 0, 1)), gain)
    gain = np.where(t >= fanfare_end, np.clip((t - fanfare_end) / 0.8, 0, 1), gain)
    print(f"  {kind} {style}: break {line['Break']:.2f}, near miss {line['NearMiss']:.2f}, slam {line['Slam']:.2f}, reveal {line['Reveal']:.2f}, "
          f"bars leave {line['Leave']:.2f}, fanfare ends {fanfare_end:.2f}")
    return S.place(music * gain, timeline, 0)


def main():
    if "--analyse" in sys.argv:
        analyse()
        analyse_grand()
        return
    if "--grand" in sys.argv:  # (only the grand reveal's demos)
        best = analyse_grand()
        if best != CHOSEN["Grand"]:
            print(f"(note: CHOSEN['Grand'] is {CHOSEN['Grand']}, the analysis prefers {best})")
        for style in ("A", "B"):
            write(f"grand_legendary_{style}.ogg", grand_demo(style, "Legendary", S.voice_wyrm, 2))
            write(f"grand_mythic_{style}.ogg", grand_demo(style, "Mythic", S.voice_kitsune, 3))
        return
    best = analyse()
    if best != CHOSEN["Bloom"]:
        print(f"(note: CHOSEN['Bloom'] is {CHOSEN['Bloom']}, the analysis prefers {best})")
    for style in ("A", "B"):
        levels = S.mix(*[(mastered(S.reveal_bloom(style, lv)) * MIX["Bloom"][lv - 1], (lv - 1) * 2.2) for lv in range(1, 8)])
        write(f"bloom_levels_{style}.ogg", levels)
        write(f"reveal_full_{style}.ogg", full_reveal(style, 4, "Epic", 3))
        write(f"reveal_legendary_{style}.ogg", full_reveal(style, 5, "Legendary", 2))
        write(f"reveal_quick_{style}.ogg", quick_reveals(style))
    write("ready_chime.ogg", S.mix((mastered(S.ready_chime()) * MIX["Ready"], 0.2), (mastered(S.ready_chime()) * MIX["Ready"], 2.2)))
    rng = np.random.default_rng(12)
    for style in S.KEY_STYLES:
        track, _ = roulette(style, rng)
        write(f"roulette_{style}.ogg", track)
    for style in ("A", "B"):
        track, _ = ladder_climb(style)
        write(f"ladder_{style}.ogg", track)
    # the complete demo at the game's mix
    crackle = S.mix(*[(mastered(S.crack(min(4, 1 + i // 2))) * MIX["Crackle"] * (0.5 + 0.1 * i), 0.18 * i ** 0.8) for i in range(8)])
    burst = mastered(S.reveal_burst()) * MIX["Burst"]
    press_track, press_end = roulette(CHOSEN["Key"], np.random.default_rng(3))
    ladder_track, ladder_end = ladder_climb(CHOSEN["Ladder"], upto=4)
    build = 1.6
    timeline = S.mix((crackle, 0.3), (burst, 0.3 + build + 0.25), (press_track, 0.3 + build + 0.6), (ladder_track, 0.3 + build + 0.6 + press_end + 0.35))
    total = len(timeline) / RATE + 1.0
    music, rate = soundfile.read(os.path.join(HERE, "..", "store-assets", "audio", "music", "WinterPlot.ogg"))
    if music.ndim > 1:
        music = music.mean(axis=1)
    if rate != RATE:
        music = signal.resample(music, int(len(music) * RATE / rate))
    music = np.tile(music, int(np.ceil(total * RATE / len(music))) + 1)[: int(total * RATE)] * MIX["Music"]
    # the duck: down 8 dB over 0.4 s as the bars come in (0.3 s), back up over 0.8 s after the ladder
    t = np.arange(len(music)) / RATE
    duck_in, duck_out = 0.3, 0.3 + build + 0.6 + press_end + 0.35 + ladder_end + 0.2
    gain = np.ones(len(t))
    gain = np.where(t >= duck_in, 1 - (1 - MIX["Duck"]) * np.clip((t - duck_in) / 0.4, 0, 1), gain)
    gain = np.where(t >= duck_out, MIX["Duck"] + (1 - MIX["Duck"]) * np.clip((t - duck_out) / 0.8, 0, 1), gain)
    demo = S.place(music * gain, timeline, 0)
    write("complete_demo.ogg", demo)


if __name__ == "__main__":
    main()
