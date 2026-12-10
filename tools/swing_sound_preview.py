#!/usr/bin/env python3
"""swing_sound_preview.py - the swing sounds' preview pack (SWING_SPEC sections 13 and 14), before anything is uploaded.

  python tools/swing_sound_preview.py [OUTDIR]     # default store-assets/visual-review/swings-sound-preview/

Renders WAV files (44.1 kHz, 16-bit mono) from tools/make_sfx.py's swing generators, mixed the way the game mixes them:
the levels, jitter, bag, voice cap and fast-rate rules of AudioConfig.Swing (SoundRules' swing rules), the tier's pitch
and body level of SwingConfig.Weight (SwingRules.Curve), the accent of SwingConfig.Rhythm.Fast, the Rhythm Streak of
SwingConfig.Streak, and each family's timing at tier 1 from store-assets/visual-review/swings/poses.json (python
tools/swing_poses.py export). The numbers are read from those files, never copied here; the rules are re-done in
Python (the game's own are in Luau, checked by tests/SoundRules.spec.luau and tests/SwingRules.spec.luau). The game's
own volume is Sound.Volume (0 dB = AudioConfig.Swing.Reference); the pack plays every file at its game level, so the
files compare. It also writes README.md: what each file is, and its level, its peak and its share of energy above
6 kHz (the harshness measure tools/roulette_demos.py used).

Videos and sounds under store-assets/visual-review/ stay out of Git (.gitignore); README.md is committed.
"""
import json, os, re, sys
import numpy as np
import soundfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
sys.path.insert(0, HERE)
import make_sfx as SFX  # noqa: E402

RATE = SFX.RATE
OUT = os.path.join(ROOT, "store-assets", "visual-review", "swings-sound-preview")
FAMILIES = ("Pick", "Hammer", "Axe", "Sword", "Spear")
TIER_OF = {"Pick": 1, "Hammer": 2, "Axe": 3, "Sword": 5, "Spear": 6}  # each family's first tier
HEAVY_OF = {"Pick": 17, "Hammer": 16, "Axe": 14, "Sword": 18, "Spear": 15}  # its heaviest


# ------------------------------------------------------------------------------------- the game's numbers

def luau_table(path, name):
    """The table literal assigned to `name` (e.g. "AudioConfig.Swing") in a Luau file, as Python dicts and lists."""
    text = open(path, encoding="utf-8").read()
    start = text.index(name + " = {") + len(name) + 3
    tokens = re.findall(r'--[^\n]*|"[^"]*"|\[\d+\]|[A-Za-z_]\w*|-?\d+(?:\.\d+)?(?:e-?\d+)?|[{}=,;]', text[start:])
    tokens = [t for t in tokens if not t.startswith("--")]
    pos = 0

    def value():
        nonlocal pos
        tok = tokens[pos]
        pos += 1
        if tok == "{":
            keyed, listed = {}, []
            while tokens[pos] != "}":
                if pos + 1 < len(tokens) and tokens[pos + 1] == "=":
                    key = tokens[pos]
                    key = int(key[1:-1]) if key.startswith("[") else key
                    pos += 2
                    keyed[key] = value()
                else:
                    listed.append(value())
                if tokens[pos] in (",", ";"):
                    pos += 1
            pos += 1
            return keyed if keyed or not listed else listed
        if tok in ("true", "false"):
            return tok == "true"
        if tok == "nil":
            return None
        if tok.startswith('"'):
            return tok[1:-1]
        try:
            return float(tok)
        except ValueError:
            return tok  # (an expression we don't evaluate: e.g. a reference)
    return value()


SWING_CONFIG = os.path.join(ROOT, "src", "replicated", "SwingConfig.luau")
AUDIO_CONFIG = os.path.join(ROOT, "src", "replicated", "AudioConfig.luau")
MIX = luau_table(AUDIO_CONFIG, "AudioConfig.Swing")
WEIGHT = luau_table(SWING_CONFIG, "SwingConfig.Weight")
RHYTHM = luau_table(SWING_CONFIG, "SwingConfig.Rhythm")
WEIGHT_TIER = float(re.search(r"SwingConfig.WeightTier = (\d+)", open(SWING_CONFIG, encoding="utf-8").read()).group(1))
try:
    STREAK = luau_table(SWING_CONFIG, "SwingConfig.Streak")
except ValueError:
    STREAK = None
POSES = json.load(open(os.path.join(ROOT, "store-assets", "visual-review", "swings", "poses.json"), encoding="utf-8"))
TIMING = {f: (POSES["Families"][f]["WindUpEnd"], POSES["Families"][f]["ImpactAt"]) for f in FAMILIES}


def curve(tier):
    w = max(0.0, (tier - 1) / (WEIGHT_TIER - 1))
    body = WEIGHT["Body"]
    body_db = None
    if w >= body["From"]:
        body_db = body["FromDb"] + (body["ToDb"] - body["FromDb"]) * min(1, (w - body["From"]) / (1 - body["From"]))
    return dict(w=w, playback=1 + WEIGHT["Playback"] * w, impact_pitch=1 - WEIGHT["ImpactPitch"] * w,
                whoosh_pitch=1 - WEIGHT["WhooshPitch"] * w, body_db=body_db)


# ------------------------------------------------------------------------------------------- the mixer

CACHE = {}


def sound(name):
    """A make_sfx sound, mastered as it is written to its .ogg (the game's files)."""
    if name not in CACHE:
        CACHE[name] = SFX.master(SFX.SOUNDS[name]())
    return CACHE[name]


def ogg(name):
    data, rate = soundfile.read(os.path.join(ROOT, "store-assets", "audio", name + ".ogg"), dtype="float64")
    assert rate == RATE
    return data if data.ndim == 1 else data.mean(axis=1)


def at_speed(samples, speed):
    """PlaybackSpeed: pitch and length together, as Roblox plays it."""
    if abs(speed - 1) < 1e-6:
        return samples
    positions = np.arange(0, len(samples) - 1, speed)
    return np.interp(positions, np.arange(len(samples)), samples)


class Mix:
    def __init__(self, seconds, seed=1):
        self.track = np.zeros(int(seconds * RATE))
        self.rng = np.random.default_rng(seed)
        self.voices = []  # the impacts sounding: [start sample, end sample]
        self.bags = {}
        self.events = []

    def level(self, db, jitter=True):
        j = (self.rng.uniform() * 2 - 1) * MIX["VolumeJitterDb"] if jitter else 0
        return MIX["Reference"] * 10 ** ((db + j) / 20)

    def pitch(self, speed, jitter):
        return speed * (1 + (self.rng.uniform() * 2 - 1) * jitter)

    def bag(self, cue, count):
        """SoundRules.BagNext: never among the last (2 from 4 variants up, else 1)."""
        recent = self.bags.setdefault(cue, [])
        memory = 2 if count >= 4 else 1
        choices = [i for i in range(1, count + 1) if i not in recent]
        pick = int(self.rng.choice(choices))
        recent.insert(0, pick)
        del recent[memory:]
        return pick

    def play(self, samples, at, volume, speed=1.0, cut=None, label=None):
        s = at_speed(samples, speed) * volume
        if cut is not None:
            n = int(cut * RATE)
            if n < len(s):
                fade = int(0.015 * RATE)
                s = s[: n + fade].copy()
                s[n:] *= np.linspace(1, 0, len(s) - n)
        start = int(at * RATE)
        if start + len(s) > len(self.track):
            self.track = np.concatenate([self.track, np.zeros(start + len(s) - len(self.track))])
        self.track[start:start + len(s)] += s
        if label:
            self.events.append((at, label))
        return start, start + len(s)

    def steal(self, start, end):
        """At most AudioConfig.Swing.Impact.Voices impacts at once: the oldest still sounding fades out over VoiceFade."""
        self.voices = [v for v in self.voices if v[1] > start]
        if len(self.voices) >= MIX["Impact"]["Voices"]:
            old = self.voices.pop(0)
            fade = int(MIX["Impact"]["VoiceFade"] * RATE)
            seg_end = min(old[1], start + fade)
            self.track[start:seg_end] -= self.track_part(old, start, seg_end) * (1 - np.linspace(1, 0, seg_end - start))
            if seg_end < old[1]:
                self.track[seg_end:old[1]] -= self.track_part(old, seg_end, old[1])
        self.voices.append([start, end, None])

    def track_part(self, voice, a, b):
        return voice[2][a - voice[0]:b - voice[0]] if voice[2] is not None else np.zeros(b - a)

    # --- the game's swing sounds (SwingSounds) ---

    def whoosh(self, family, tier, at, rate=None, chop=False, gate=None):
        c = curve(tier)
        db = MIX["Whoosh"]["Db"]
        if gate is not None:
            plays, extra = gate(at, rate)
            if not plays:
                return
            db += extra
        if chop:
            db -= 4
        speed = self.pitch(c["whoosh_pitch"] * (1.15 if chop else 1), MIX["Whoosh"]["Jitter"])
        self.play(sound("Whoosh" + family), at, self.level(db), speed, label="whoosh")

    def contact(self, family, tier, at, rate=None, accent=False, note=None, top=False):
        c = curve(tier)
        fast = rate is not None and rate >= MIX["Fast"]["FromRate"]
        accent_db = RHYTHM["Fast"]["AccentDb"] if accent else 0
        note_speed = 2 ** (note / 12) if note is not None else 1
        jitter = MIX["Impact"]["StreakJitter"] if note is not None else MIX["Impact"]["Jitter"]
        speed = c["impact_pitch"] * note_speed
        variant = self.bag("Impact" + family, 3)
        samples = at_speed(sound("Impact%s%d" % (family, variant)), self.pitch(speed, jitter)) * self.level(MIX["Impact"]["Db"] + accent_db)
        if fast:
            n = int(MIX["Fast"]["ImpactLength"] * RATE)
            fade = int(0.015 * RATE)
            samples = samples[: n + fade].copy()
            if len(samples) > n:
                samples[n:] *= np.linspace(1, 0, len(samples) - n)
        start, end = self.play(samples, at, 1.0, label="impact%s" % (" note %+d" % note if note is not None else ""))
        self.steal(start, end)
        self.voices[-1][2] = samples
        if c["body_db"] is not None:
            self.play(sound("SwingBody"), at, self.level(c["body_db"]), self.pitch(1, MIX["Body"]["Jitter"]))
        self.play(sound("CrystalTink"), at, self.level(MIX["Tink"]["Db"] + accent_db), speed)
        if top and STREAK:
            self.play(sound("StreakSparkle"), at, self.level(MIX["Streak"]["SparkleDb"] + STREAK["Volume"]),
                      c["impact_pitch"] * 2 ** (STREAK["BaseNote"] / 12), label="sparkle")
        delay = MIX["Crackle"]["DelayMin"] + self.rng.uniform() * (MIX["Crackle"]["DelayMax"] - MIX["Crackle"]["DelayMin"])
        crackle = self.bag("IceCrackle", 3)
        self.play(sound("IceCrackle%d" % crackle), at + delay,
                  self.level(MIX["Crackle"]["Db"] + (MIX["Fast"]["CrackleDb"] if fast else 0)), self.pitch(1, MIX["Crackle"]["Jitter"]))

    def finisher(self, tier, at, chord_note=None):
        """The final blow (section 10): the finisher's whoosh, its impact at contact, the shatter and the jingle; during a
        streak, the resolving chord with the finisher."""
        c = curve(tier)
        jit = MIX["Finisher"]["Jitter"]
        self.play(sound("FinisherWhoosh"), at, self.level(MIX["Whoosh"]["Db"] + 4), self.pitch(c["whoosh_pitch"], jit), label="finisher whoosh")
        hit = at + 0.11
        self.play(sound("FinisherImpact"), hit, self.level(MIX["Finisher"]["Db"]), self.pitch(c["impact_pitch"], jit), label="finisher impact")
        if chord_note is not None and STREAK:
            self.play(sound("StreakChord"), hit, self.level(MIX["Streak"]["ChordDb"] + STREAK["Volume"], False),
                      c["impact_pitch"] * 2 ** (STREAK["BaseNote"] / 12), label="chord")
        # the game's own: the shatter (AudioConfig.Sfx.Shatter, 0.55) at the break, the jingle 0.15 s after (Rules.JingleDelay)
        self.play(ogg("Shatter"), hit + 0.03, 0.55, label="shatter")
        self.play(ogg("RescueCommon"), hit + 0.18, 0.45, label="jingle")

    def fizzle(self, tier, note, at):
        c = curve(tier)
        self.play(sound("StreakFizzle"), at, self.level(MIX["Streak"]["FizzleDb"] + STREAK["Volume"], False),
                  c["impact_pitch"] * 2 ** ((STREAK["BaseNote"] + note) / 12), label="fizzle")

    def write(self, path):
        track = self.track
        peak = float(np.max(np.abs(track))) if len(track) else 0
        if peak > 0.98:  # (only if a mix would clip: said in the README)
            track = track * (0.98 / peak)
        soundfile.write(path, track.astype(np.float32), RATE, subtype="PCM_16")
        return peak


def whoosh_gate():
    """SoundRules.WhooshGate."""
    state = dict(count=0, last=-1e9)
    fast = MIX["Fast"]

    def allow(now, rate):
        state["count"] += 1
        if rate is not None and rate >= fast["FromRate"]:
            if state["count"] % fast["WhooshEvery"] != 0 or now - state["last"] < fast["WhooshMinGap"]:
                return False, 0
            state["last"] = now
            return True, fast["WhooshDb"]
        state["last"] = now
        return True, 0
    return allow


# ---------------------------------------------------------------------------------------- the clicks

def taps(mix, family, tier, clicks, streak=None, gate=None):
    """Swings for clicks (seconds) as PickSwing plays them: single swings (whoosh at the strike's start, contact at the
    family's contact, x the tier's playback, hurried to fit the gap), and from Fast.EnterRate the fast chops (whoosh at
    their wind-up's end, contact 55 ms in, slower by tier but fitting the gap; every third the accent). streak: a dict the
    Rhythm Streak keeps (strikes, last), or None. Returns the contacts' times."""
    c = curve(tier)
    fast = RHYTHM["Fast"]
    wind, hit = TIMING[family]
    gate = gate or whoosh_gate()
    gap, mode, slow, chops, last = None, "Single", 0, 0, None
    contacts = []
    free_at = 0.0
    for click in clicks:
        g = click - last if last is not None else None
        last = click
        if g is None or g >= RHYTHM["ResetGap"]:
            gap, mode, slow, chops = None, "Single", 0, 0
        else:
            gap = g if gap is None else gap + RHYTHM["RateSmoothing"] * (g - gap)
            rate = 1 / max(gap, 1e-3)
            if mode == "Single" and rate >= fast["EnterRate"]:
                mode, slow, chops = "Fast", 0, 0
            elif mode == "Fast" and rate < fast["LeaveRate"]:
                slow += 1
                if slow >= fast["LeaveAfter"]:
                    mode, slow, chops = "Single", 0, 0
            else:
                slow = 0
        rate = 1 / gap if gap else None
        start = max(click, free_at)  # (a click waits in the buffer for the cancel window)
        if mode == "Fast":
            chops += 1
            accent = chops % fast["AccentEvery"] == 0
            own = 1 / (1 + fast["TierSlow"] * c["w"])
            left = (gap or 0.1) - (fast["AccentStop"] if accent else fast["HitStop"]) - RHYTHM["CancelAfter"]
            need = (fast["WindUp"] + fast["Strike"]) / max(left, 1e-3)
            speed = min(max(own, need), fast["MaxSpeed"])
            whoosh_at = start + fast["WindUp"] / speed
            contact_at = start + (fast["WindUp"] + fast["Strike"]) / speed
            stop = fast["AccentStop"] if accent else fast["HitStop"]
            chop = True
        else:
            accent = False
            natural = 1 / c["playback"]
            speed = natural
            if gap and 1 / gap >= RHYTHM["HurryFrom"]:
                need = hit / max(gap - 0.035 - RHYTHM["CancelAfter"], 1e-3)
                speed = natural * min(max(need / natural, 1), RHYTHM["MaxSpeed"])
            whoosh_at = start + wind / speed
            contact_at = start + hit / speed
            stop = 0.035 * (1 + WEIGHT["HitStop"] * c["w"])
            chop = False
        free_at = contact_at + stop + RHYTHM["CancelAfter"]
        mix.whoosh(family, tier, whoosh_at, rate, chop, gate)
        note, top = None, False
        if streak is not None:
            if streak["last"] is not None and contact_at - streak["last"] > STREAK["BreakGap"]:
                if streak_step(streak["strikes"]) >= 1:
                    mix.fizzle(tier, NOTES[streak_step(streak["strikes"]) - 1], streak["last"] + STREAK["BreakGap"])
                streak["strikes"] = 0
            streak["strikes"] += 1
            streak["last"] = contact_at
            step = streak_step(streak["strikes"])
            note = (STREAK["BaseNote"] + NOTES[step - 1]) if step >= 1 else None
            top = step >= STREAK["Steps"]
        mix.contact(family, tier, contact_at, rate, accent, note, top)
        contacts.append(contact_at)
    return contacts


NOTES = [0, 2, 4, 5, 7, 9, 11, 12]  # the major scale's octave, steps 1-8 (section 14)


def streak_step(strikes):
    return min(int(STREAK["Steps"]), int(strikes // STREAK["HitsPerStep"]))


def every(rate, seconds, start=0.15):
    return [start + i / rate for i in range(int(seconds * rate))]


# --------------------------------------------------------------------------------------------- scenes

def analyse(samples):
    spectrum = np.abs(np.fft.rfft(samples)) ** 2
    freqs = np.fft.rfftfreq(len(samples), 1 / RATE)
    total = spectrum.sum() + 1e-12
    return float(spectrum[freqs > 6000].sum() / total)


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else OUT
    os.makedirs(os.path.join(out, "layers"), exist_ok=True)
    rows = []

    def write(mix, name, what):
        path = os.path.join(out, name)
        peak = mix.write(path)
        data, _ = soundfile.read(path)
        rows.append((name, what, len(data) / RATE, peak, analyse(data)))
        print("%-44s %5.2f s  peak %.2f" % (name, len(data) / RATE, peak))

    # 1. every layer alone, at its game level (no jitter)
    levels = {"Whoosh": MIX["Whoosh"]["Db"], "Impact": MIX["Impact"]["Db"], "SwingBody": WEIGHT["Body"]["ToDb"],
              "IceCrackle": MIX["Crackle"]["Db"], "FinisherWhoosh": MIX["Whoosh"]["Db"] + 4, "FinisherImpact": MIX["Finisher"]["Db"],
              "CrystalTink": MIX["Tink"]["Db"], "StreakSparkle": MIX["Streak"]["SparkleDb"], "StreakFizzle": MIX["Streak"]["FizzleDb"],
              "StreakChord": MIX["Streak"]["ChordDb"]}
    for name in [n for n in SFX.SOUNDS if re.match(r"(Whoosh[A-Z]|Impact[A-Z]|SwingBody|IceCrackle|Finisher|CrystalTink|Streak)", n)]:
        base = next(k for k in levels if name.startswith(k))
        mix = Mix(0.1)
        mix.play(sound(name), 0.05, MIX["Reference"] * 10 ** (levels[base] / 20))
        write(mix, "layers/%s.wav" % name, "the layer alone at its game level (%+d dB)" % levels[base])

    # 2. each family: a few single taps at its first tier and at its heaviest
    for family in FAMILIES:
        for tier in (TIER_OF[family], HEAVY_OF[family]):
            mix = Mix(3.0, seed=10 + tier)
            taps(mix, family, tier, every(1.5, 2.6))
            write(mix, "%s_single_taps_tier%d.wav" % (family.lower(), tier), "4 single taps at 1.5 a second, tier %d" % tier)

    # 3. the 10 taps a second mix, each family at tier 10's weight (its own tier nearest)
    for family in FAMILIES:
        mix = Mix(4.5, seed=20)
        taps(mix, family, 10, every(10, 4.0))
        write(mix, "%s_10_per_second.wav" % family.lower(), "4 s at 10 taps a second (fast chops, accent every third), tier 10")

    # 4. a final blow: five taps, then the finisher, the shatter and the jingle
    mix = Mix(4.0, seed=30)
    contacts = taps(mix, "Pick", 4, every(3, 1.6))
    mix.finisher(4, contacts[-1] + 0.4)
    write(mix, "final_blow.wav", "five pick taps at 3 a second, then the final blow (finisher, shatter, rescue jingle)")

    if STREAK:
        # 5. a full streak climb at 10 taps a second, from the first note to the top, then a second at the top
        mix = Mix(7.0, seed=40)
        streak = dict(strikes=0, last=None)
        clicks = every(10, (STREAK["HitsPerStep"] * STREAK["Steps"]) / 10 + 1.2)
        taps(mix, "Pick", 10, clicks, streak)
        write(mix, "streak_climb_10_per_second.wav",
              "the Rhythm Streak at 10 taps a second: a note up every %d strikes, the top (sparkle) after %.1f s" %
              (STREAK["HitsPerStep"], STREAK["HitsPerStep"] * STREAK["Steps"] / 10))
        # 6. a break: up to step 3 at 5 a second, then a pause: the fizzle
        mix = Mix(6.5, seed=50)
        streak = dict(strikes=0, last=None)
        clicks = every(5, 4.0)
        taps(mix, "Axe", 8, clicks, streak)
        mix.fizzle(8, NOTES[streak_step(streak["strikes"]) - 1], streak["last"] + STREAK["BreakGap"])
        write(mix, "streak_break.wav", "a streak at 5 taps a second to step %d, then a pause: the fizzle" % streak_step(streak["strikes"]))
        # 7. a final blow during a streak: the chord with the finisher
        mix = Mix(8.0, seed=60)
        streak = dict(strikes=0, last=None)
        contacts = taps(mix, "Sword", 13, every(10, 3.0), streak)
        step = streak_step(streak["strikes"])
        mix.finisher(13, contacts[-1] + 0.1, chord_note=STREAK["BaseNote"])
        write(mix, "streak_final_blow.wav", "a streak at 10 taps a second to step %d, then the final blow: the chord resolves it" % step)

    lines = ["# Swing sounds: the preview pack", "",
             "Made by `python tools/swing_sound_preview.py` from `tools/make_sfx.py`'s swing generators, mixed with the game's "
             "own numbers (`AudioConfig.Swing`, `SwingConfig.Weight`, `SwingConfig.Rhythm`, `SwingConfig.Streak`). Nothing "
             "is uploaded. The WAV files stay on disk, out of Git.", "",
             "| File | What | Seconds | Peak | Energy above 6 kHz |", "|---|---|---|---|---|"]
    for name, what, seconds, peak, high in rows:
        lines.append("| `%s` | %s | %.2f | %.2f | %.1f%% |" % (name, what, seconds, peak, 100 * high))
    open(os.path.join(out, "README.md"), "w", encoding="utf-8").write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
