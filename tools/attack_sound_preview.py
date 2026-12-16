#!/usr/bin/env python3
"""attack_sound_preview.py - the building attacks' sounds, mixed the way the game mixes them (BUILDING_ATTACKS_REPORT,
rollout step 2).

  python tools/attack_sound_preview.py [OUTDIR]     # default store-assets/visual-review/building-attacks/sound/

Renders WAV files (44.1 kHz, 16-bit mono) from store-assets/audio's files (the game's own .ogg files) and writes
README.md with each scene's numbers:

  1_each_building.wav          each building's attack alone at tier 3, one after the other: its whoosh as the move
                               that carries the strike starts, its impact at contact, its later strikes, its thump
  2_all_eight_tier3.wav        all eight attacking on one plot at tier 3 (25 copies each), 20 s
  3_all_eight_dark_towers.wav  all eight as dark towers (100 copies each: their fastest rhythm), 20 s
  4_taps_only.wav              your taps at 10 a second with the Rhythm Streak (an Axe, tier 9), 20 s
  5_taps_and_tier3.wav         4 with 2 under it, as you hear them together
  6_taps_and_dark_towers.wav   4 with 3 under it
  (each with a _phone version: a phone speaker, nothing under about 200 Hz)

The numbers come from the game's files, never copied here: AttackConfig.Buildings (Kind, Strikes, Interval, Sound,
Db, RepeatDb, Whoosh, WhooshDb, Thump, Tuned), AttackConfig.Rules (the rhythm's SpeedCap, MaxSpeed and Jitter; the
sound gate's caps; TierSpeed, TunedSpeed, ThumpDb, DuckDb, QuietAfterTap), AttackConfig.Timings (each kind's timeline,
re-done here as AttackMotion.Timeline does it; tests/BuildingAttacks.spec.luau checks the Luau), AudioConfig.Swing (the
taps, through tools/swing_sound_preview.py's own rules). The game's volume is Sound.Volume: 0.63 x 10^(dB/20).

The README's measures: each scene's loudest 400 ms (LUFS, BS.1770 momentary), the attacks' level under the taps, the
most attack sounds playing at once (the gate's MaxAtOnce), how many sounds the gate let through or held back, and the
share of energy at 3-6 kHz (the harshness measure of the swing sounds).

Sounds under store-assets/visual-review/ stay out of Git (.gitignore); README.md is committed.
"""
import os, re, sys
import numpy as np
import soundfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
sys.path.insert(0, HERE)
import swing_sound_preview as SP  # noqa: E402

RATE = SP.RATE
OUT = os.path.join(ROOT, "store-assets", "visual-review", "building-attacks", "sound")
CONFIG = os.path.join(ROOT, "src", "replicated", "AttackConfig.luau")
REFERENCE = 0.63  # (AttackRules: the Sound.Volume of 0 dB, AudioConfig.Swing.Reference)
ORDER = ("IcePickPost", "HeatLamp", "ChiselMill", "IceDrill", "WreckingCrane", "FlamethrowerTurret", "LavaPump", "SunMirrorTower")
TAP_FAMILY, TAP_TIER = "Axe", 9

TIMINGS = SP.luau_table(CONFIG, "AttackConfig.Timings")
RULES = SP.luau_table(CONFIG, "AttackConfig.Rules")
SOUND = RULES["Sound"]


def buildings():
    """Each building's sound fields, read from its block in AttackConfig.Buildings."""
    text = open(CONFIG, encoding="utf-8").read()
    body = text[text.index("AttackConfig.Buildings = {"):]
    out = {}
    for index, name in enumerate(ORDER):
        start = body.index("\n\t" + name + " = {")
        later = [body.find("\n\t" + other + " = {") for other in ORDER[index + 1:]]
        later = [at for at in later if at > start] + [body.index("\n}", start)]
        block = body[start:min(later)]

        def field(key, kind=float):
            found = re.search(r"\b" + key + r" = (\"[^\"]*\"|-?\d+(?:\.\d+)?|true|false)", block)
            if not found:
                return None
            value = found.group(1)
            if kind is str:
                return value.strip('"')
            if kind is bool:
                return value == "true"
            return float(value)
        interval = re.search(r"Interval = \{ (-?\d+(?:\.\d+)?), (-?\d+(?:\.\d+)?) \}", block)
        out[name] = {
            "Kind": field("Kind", str), "Strikes": int(field("Strikes")), "Interval": (float(interval.group(1)), float(interval.group(2))),
            "Sound": field("Sound", str), "Db": field("Db"), "RepeatDb": field("RepeatDb"), "Whoosh": field("Whoosh", str),
            "WhooshDb": field("WhooshDb"), "Thump": bool(field("Thump", bool)), "Tuned": bool(field("Tuned", bool)),
            "WhooshSpeed": TIMINGS["Swing"].get("WhooshSpeed") if name == "WreckingCrane" else None,
        }
    return out


def timeline(kind, strikes):
    """(whoosh time, strike times, end): AttackMotion.Timeline, re-done."""
    m = TIMINGS[kind]
    if kind == "Swing":
        drop = m["WindUp"] + m["Hang"]
        contact = drop + m["Drop"]
        return drop, [contact], contact + m["HitStop"] + m.get("Recoil", 0.4) + m.get("Settle", 0.6)
    if kind == "Stream":
        fire = m["Aim"] + m["Charge"]
        contact = fire + m["Travel"]
        hits = [contact] + [contact + m["HitStop"] + m["Blast"] * (i - 1) / max(strikes - 1, 1) for i in range(2, strikes + 1)]
        return fire, hits, contact + m["HitStop"] + m["Blast"] + max(m["Cut"], m["Return"])
    if kind == "Peck":
        snap = m["WindUp"] + m["Hang"]
        contact = snap + m["Snap"]
        return snap, [contact], contact + m["HitStop"] + m["Recoil"] + m["Settle"]
    if kind == "Glow":
        aimed = m["Aim"]
        contact = aimed + m["Heat"] + m["Travel"]
        return aimed, [contact], contact + m["HitStop"] + m["Hold"] + max(m["Fade"], m["Return"])
    if kind == "Chisel":
        launches = [m["SpinUp"] + m["Gap"] * i for i in range(strikes)]
        hits = [at + m["Flight"] for at in launches]
        return launches[0], hits, max(hits[-1] + m["HitStop"] + m["Stick"] + m["Fall"], launches[-1] + m["SpinDown"])
    if kind == "Drill":
        plunge = m["SpinUp"]
        contact = plunge + m["Plunge"] + m["Race"] + m["Erupt"]
        free = contact + m["HitStop"]
        hits = [contact] + [free + m["Grind"] * (i - 1) / strikes for i in range(2, strikes + 1)]
        return plunge, hits, free + m["Grind"] + m["Sink"] + m["Rise"]
    if kind == "Arc":
        launch = m["WindUp"] + m["Hang"] + m["Stroke"]
        contact = launch + m["Flight"]
        return launch, [contact], max(contact + m["HitStop"] + m["Splash"], launch + m["Settle"])
    tilted = m["Tilt"]
    contact = tilted + m["Charge"] + m["Snap"]
    free = contact + m["HitStop"]
    hits = [contact] + [free + m["Burn"] * (i - 1) / strikes for i in range(2, strikes + 1)]
    return tilted, hits, free + m["Burn"] + max(m["Cut"], m["Return"])


def interval(spec, owned):
    slow, fast = spec["Interval"]
    t = min(max(np.log(max(1, owned)) / np.log(RULES["SpeedCap"]), 0), 1)
    return slow + (fast - slow) * t


def speed(spec, owned):
    return min(max(spec["Interval"][0] / interval(spec, owned), 1), RULES["MaxSpeed"])


def sound_speed(spec, tier):
    speeds = SOUND["TunedSpeed"] if spec["Tuned"] else SOUND["TierSpeed"]
    return speeds[min(max(tier, 1), 5) - 1]


def volume(db):
    return REFERENCE * 10 ** (db / 20)


class Gate:
    """AttackRules' sound gate on your own plot: at most MaxAtOnce sounds started within Length, and one key never again
    within MinGap; a whoosh (lead) never takes the last place. Counts what it lets through and what it holds back,
    the impacts held back, and the most at once."""

    def __init__(self):
        self.started, self.last = [], {}
        self.passed = self.held = self.most = self.impacts_held = 0

    def take(self, now, key, lead=False):
        if key in self.last and now - self.last[key] < SOUND["MinGap"]:
            self.held += 1
            return False
        self.started = [at for at in self.started if now - at < SOUND["Length"]]
        if len(self.started) >= SOUND["MaxAtOnce"] - (1 if lead else 0):
            self.held += 1
            return False
        self.started.append(now)
        self.last[key] = now
        self.passed += 1
        self.most = max(self.most, len(self.started))
        return True


def attack(mix, gate, name, spec, tier, owned, start, taps):
    """One attack from `start`: its whoosh and impacts through the gate (ducked just after your own tap)."""
    kind = spec["Kind"]
    whoosh_at, hits, end = timeline(kind, spec["Strikes"])
    pace = speed(spec, owned)
    tier_db = 0.5 * (tier - 1)

    def ducked(at):
        return any(0 <= at - tap < SOUND["QuietAfterTap"] for tap in taps)

    if spec["Whoosh"] and spec["WhooshDb"] is not None:
        at = start + whoosh_at / pace
        if gate.take(at, name + ":Whoosh", lead=True):
            db = spec["WhooshDb"] + tier_db + (SOUND["DuckDb"] if ducked(at) else 0)
            mix.play(SP.ogg(spec["Whoosh"] if spec["Whoosh"] in SOUND_FILES else "WhooshHammer"), at, volume(db),
                     spec["WhooshSpeed"] or sound_speed(spec, tier), label=name + " whoosh")
    for index, hit in enumerate(hits):
        at = start + hit / pace
        db = spec["Db"] if index == 0 else spec["RepeatDb"]
        if db is None:
            continue
        if not gate.take(at, name):
            gate.impacts_held += 1
            continue
        db += tier_db + (SOUND["DuckDb"] if ducked(at) else 0)
        mix.play(SP.ogg(spec["Sound"]), at, volume(db), sound_speed(spec, tier), label=name + " impact")
        if spec["Thump"] and index == 0:
            thump_db = SOUND["ThumpDb"] + 0.5 * (tier - 1) + (SOUND["DuckDb"] if ducked(at) else 0)
            mix.play(SP.ogg(SOUND["Thump"]), at, volume(thump_db), SOUND["TierSpeed"][tier - 1], label=name + " thump")
    return start + end / pace


# The whoosh cues the game names (AudioConfig.Sfx) and their files: the crane's is the hammer's whoosh.
SOUND_FILES = {"AttackFlamethrowerTurret", "AttackWhooshIcePickPost", "AttackWhooshHeatLamp", "AttackWhooshChiselMill",
               "AttackWhooshIceDrill", "AttackWhooshLavaPump", "AttackWhooshSunMirrorTower"}


def plot(mix, gate, specs, tier, owned, seconds, taps, seed):
    """All eight on their rhythms for `seconds`: each starts at a random point of its interval, then every interval
    (AttackRules.Interval by copies) a little early or late (Rules.Jitter)."""
    rng = np.random.default_rng(seed)
    nexts = {name: rng.uniform(0.1, interval(spec, owned)) for name, spec in specs.items()}
    busy = {name: 0.0 for name in specs}
    events = sorted((at, name) for name, at in nexts.items())
    while events:
        at, name = events.pop(0)
        if at > seconds - 1.5:
            continue
        spec = specs[name]
        if at >= busy[name]:
            busy[name] = attack(mix, gate, name, spec, tier, owned, at, taps)
        gap = interval(spec, owned) * (1 + rng.uniform(-1, 1) * RULES["Jitter"])
        events.append((max(at + gap, busy[name]), name))
        events.sort()


def save(path, x):
    peak = np.max(np.abs(x))
    if peak > 0.98:
        x = x * 0.98 / peak
    soundfile.write(path, x.astype(np.float32), RATE, subtype="PCM_16")


def measure(x):
    return SP.momentary_max(x), SP.analyse(x)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else OUT
    os.makedirs(out, exist_ok=True)
    specs = buildings()
    seconds = 20.0
    rows = []

    # 1: each building alone at tier 3
    each = SP.Mix(len(ORDER) * 2.2 + 1)
    gate = Gate()
    at = 0.3
    order_notes = []
    for name in ORDER:
        order_notes.append("%.1f s %s" % (at, name))
        attack(each, gate, name, specs[name], 3, 25, at, [])
        at += 2.2
    scenes = [("1_each_building", each.track, "each building alone, tier 3: " + "; ".join(order_notes), gate)]

    # 4: the taps
    clicks = SP.every(10, seconds)
    taps_mix = SP.Mix(seconds + 1, seed=7)
    contacts = SP.taps(taps_mix, TAP_FAMILY, TAP_TIER, clicks, streak={"strikes": 0, "last": None})
    taps_track = taps_mix.track

    for label, tier, owned, seed in (("2_all_eight_tier3", 3, 25, 11), ("3_all_eight_dark_towers", 5, 100, 12)):
        alone = SP.Mix(seconds + 2)
        gate = Gate()
        plot(alone, gate, specs, tier, owned, seconds, [], seed)
        scenes.append((label, alone.track, "all eight at tier %d (%d copies each), alone" % (tier, owned), gate))
        under = SP.Mix(seconds + 2)
        gate_under = Gate()
        plot(under, gate_under, specs, tier, owned, seconds, contacts, seed)
        both = np.zeros(max(len(under.track), len(taps_track)))
        both[: len(under.track)] += under.track
        both[: len(taps_track)] += taps_track
        name = "5_taps_and_tier3" if tier == 3 else "6_taps_and_dark_towers"
        scenes.append((name, both, "your taps (%s tier %d, 10 a second, the streak) with %s under them" % (TAP_FAMILY, TAP_TIER, label),
                       gate_under, under.track))
    scenes.append(("4_taps_only", taps_track, "your taps alone (%s tier %d, 10 a second, the streak)" % (TAP_FAMILY, TAP_TIER), None))

    taps_lufs = SP.momentary_max(taps_track)
    lines = []
    for scene in sorted(scenes, key=lambda s: s[0]):
        name, track, what, gate = scene[:4]
        bed = scene[4] if len(scene) > 4 else None
        save(os.path.join(out, name + ".wav"), track)
        save(os.path.join(out, name + "_phone.wav"), SP.phone(track))
        lufs, harsh = measure(track)
        row = "| `%s` | %s | %.1f | %.2f%%" % (name, what, lufs, harsh * 100)
        if gate is not None:
            row += " | %d / %d (impacts held: %d; most at once: %d)" % (gate.passed, gate.passed + gate.held, gate.impacts_held, gate.most)
        else:
            row += " | -"
        if bed is not None:
            row += " | %+.1f dB |" % (SP.momentary_max(bed) - taps_lufs)
        else:
            row += " | - |"
        lines.append(row)
        print(row, flush=True)

    readme = os.path.join(out, "README.md")
    with open(readme, "w", encoding="utf-8") as handle:
        handle.write("# The building attacks' sounds: preview\n\n")
        handle.write("Made by `python tools/attack_sound_preview.py` from the game's own `.ogg` files and numbers (AttackConfig, "
                     "AudioConfig.Swing). Every file plays at its game level, so the files compare. The WAVs stay out of Git.\n\n")
        handle.write("| File | What | Loudest 400 ms (LUFS) | Energy at 3-6 kHz | Sounds let through / asked | The attacks under the taps |\n")
        handle.write("| --- | --- | --- | --- | --- | --- |\n")
        handle.write("\n".join(lines) + "\n\n")
        handle.write("\"The attacks under the taps\": the attacks' own loudest 400 ms in that scene against the taps' alone "
                     "(negative: quieter). Each file also has a `_phone` version (nothing under about 200 Hz).\n")
    print("wrote", os.path.relpath(readme, ROOT))


if __name__ == "__main__":
    main()
