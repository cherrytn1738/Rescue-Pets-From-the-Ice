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
OUT = os.path.join(ROOT, "store-assets", "visual-review", "swings-preview", "sound-final")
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

    def note(self, family, semitones, at, db):
        """The family's marimba note at `semitones`: at most Note.Voices at once (the oldest fades out)."""
        samples = at_speed(sound("Note" + family), 2 ** (semitones / 12)) * self.level(db)
        start, end = self.play(samples, at, 1.0, label="note %+d" % semitones)
        self.note_voices = [v for v in getattr(self, "note_voices", []) if v[1] > start]
        if len(self.note_voices) >= MIX["Note"]["Voices"]:
            old = self.note_voices.pop(0)
            fade = int(MIX["Note"]["VoiceFade"] * RATE)
            seg_end = min(old[1], start + fade)
            part = old[2][start - old[0]:seg_end - old[0]]
            self.track[start:seg_end] -= part * (1 - np.linspace(1, 0, seg_end - start))
            if seg_end < old[1]:
                self.track[seg_end:old[1]] -= old[2][seg_end - old[0]:old[1] - old[0]]
        self.note_voices.append([start, end, samples])

    def chord(self, family, notes, at, big=False):
        """SwingSounds.Chord: the family's note at each of `notes`, strummed from the lowest, over the bloom (and the
        big one's shimmer)."""
        db = MIX["Chord"]["Db"] + STREAK["Volume"] - 10 * np.log10(max(len(notes), 1) / 4)
        for i, semitones in enumerate(sorted(notes)):
            self.play(at_speed(sound("Note" + family), 2 ** (semitones / 12)), at + i * STREAK["Strum"], self.level(db), label="chord %+d" % semitones)
        base = 2 ** (STREAK["BaseNote"] / 12)
        self.play(sound("CrescendoBloom"), at, self.level(MIX["Chord"]["BloomDb"] + STREAK["Volume"]), base, label="bloom")
        if big:
            self.play(sound("CrescendoShimmer"), at, self.level(MIX["Chord"]["ShimmerDb"] + STREAK["Volume"]), base, label="shimmer")

    def contact(self, family, tier, at, rate=None, accent=False, note=None, crescendo=None, big=False, chord=None, finisher=False):
        c = curve(tier)
        fast = rate is not None and rate >= MIX["Fast"]["FromRate"]
        accent_db = RHYTHM["Fast"]["AccentDb"] if accent else 0
        variant = self.bag("Impact" + family, 3)
        samples = at_speed(sound("Impact%s%d" % (family, variant)), self.pitch(c["impact_pitch"], MIX["Impact"]["Jitter"])) * self.level(MIX["Impact"]["Db"] + accent_db)
        if fast:
            n = int(MIX["Fast"]["ImpactLength"] * RATE)
            fade = int(0.015 * RATE)
            samples = samples[: n + fade].copy()
            if len(samples) > n:
                samples[n:] *= np.linspace(1, 0, len(samples) - n)
        start, end = self.play(samples, at, 1.0, label="impact")
        self.steal(start, end)
        self.voices[-1][2] = samples
        if c["body_db"] is not None:
            self.play(sound("SwingBody"), at, self.level(c["body_db"]), self.pitch(1, MIX["Body"]["Jitter"]))
        if finisher:
            self.play(sound("FinisherImpact"), at, self.level(MIX["Finisher"]["Db"]), self.pitch(c["impact_pitch"], MIX["Finisher"]["Jitter"]), label="finisher impact")
        if crescendo:
            self.chord(family, voicing(crescendo, big), at, big)
            self.events.append((at, "CRESCENDO %d%s" % (crescendo, " (big)" if big else "")))
        elif chord is not None:
            self.chord(family, chord, at, False)
        else:
            self.note(family, note if note is not None else STREAK["BaseNote"], at, MIX["Note"]["Db"] + accent_db)
        delay = MIX["Sparkle"]["DelayMin"] + self.rng.uniform() * (MIX["Sparkle"]["DelayMax"] - MIX["Sparkle"]["DelayMin"])
        sparkle = self.bag("SwingSparkle", 2)
        self.play(sound("SwingSparkle%d" % sparkle), at + delay, self.level(MIX["Sparkle"]["Db"] + (MIX["Fast"]["SparkleDb"] if fast else 0)))

    def fizzle(self, family, note, at):
        """SwingSounds.Fizzle: the family's note falling from the one it had."""
        fz = MIX["Fizzle"]
        for i, fall in enumerate(fz["Fall"]):
            self.play(at_speed(sound("Note" + family), 2 ** ((note + fall) / 12)), at + i * fz["Gap"],
                      self.level(fz["Db"] + STREAK["Volume"] + i * fz["Step"], False), label="fizzle %+d" % (note + fall))

    def rescue(self, at):
        # the game's own: the shatter (AudioConfig.Sfx.Shatter, 0.55) at the break, the jingle 0.15 s after (Rules.JingleDelay)
        self.play(ogg("Shatter"), at + 0.03, 0.55, label="shatter")
        self.play(ogg("RescueCommon"), at + 0.18, 0.45, label="jingle")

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


# ---------------------------------------------------------------------------------------- the streak

def cycle():
    return int(STREAK["HitsPerStep"] * STREAK["Steps"])


def streak_step(strikes):
    """SwingRules.StreakStep: the note step (1 to Steps), 0 before the first strike."""
    if strikes < 1:
        return 0
    position = (strikes - 1) % cycle() + 1
    return min(int(STREAK["Steps"]), int(np.ceil(position / STREAK["HitsPerStep"])))


def streak_crescendo(strikes):
    return strikes // cycle() if strikes >= cycle() and strikes % cycle() == 0 else None


def voicing(n, big):
    chosen = STREAK["BigVoicing"] if big else STREAK["Voicings"][(max(1, n) - 1) % len(STREAK["Voicings"])]
    return [v + STREAK["BaseNote"] for v in chosen]


def streak_multiplier(strikes):
    if streak_crescendo(strikes):
        return STREAK["Crescendo"]
    return 1 + STREAK["BonusPerStep"] * (streak_step(strikes) - 1)


def shown(strikes):
    return strikes > STREAK["HitsPerStep"]


# ---------------------------------------------------------------------------------------- the clicks

def taps(mix, family, tier, clicks, streak=None, gate=None, final_last=False):
    """Swings for clicks (seconds) as PickSwing plays them: single swings (whoosh at the strike's start, contact at the
    family's contact, x the tier's playback, hurried to fit the gap), and from Fast.EnterRate the fast chops (whoosh at
    their wind-up's end, contact 55 ms in, slower by tier but fitting the gap; every third the accent). streak: a dict the
    Rhythm Streak keeps (strikes, last), or None. final_last: the last click is the final blow (the finisher: its whoosh,
    its impact with the family's, a chord if it resolves a streak, the shatter and the jingle). Returns the contacts'
    times."""
    c = curve(tier)
    fast = RHYTHM["Fast"]
    wind, hit = TIMING[family]
    gate = gate or whoosh_gate()
    gap, mode, slow, chops, last = None, "Single", 0, 0, None
    contacts = []
    free_at = 0.0
    for index, click in enumerate(clicks):
        final = final_last and index == len(clicks) - 1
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
        if final:
            # the finisher (SwingConfig.Finisher): its own whoosh at the strike's start, a slower, bigger contact
            mix.play(sound("FinisherWhoosh"), start, mix.level(MIX["Whoosh"]["Db"] + 4), mix.pitch(c["whoosh_pitch"], MIX["Finisher"]["Jitter"]), label="finisher whoosh")
            contact_at = start + 0.11 * c["playback"]
            stop, chop, accent = 0.1, False, False
        elif mode == "Fast":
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
        if not final:
            mix.whoosh(family, tier, whoosh_at, rate, chop, gate)
        note, crescendo, big, chord = None, None, False, None
        if streak is not None:
            if streak["last"] is not None and contact_at - streak["last"] > STREAK["BreakGap"]:
                if shown(streak["strikes"]):
                    mix.fizzle(family, STREAK["BaseNote"] + NOTES[streak_step(streak["strikes"]) - 1], streak["last"] + STREAK["BreakGap"])
                streak["strikes"] = 0
            streak["strikes"] += 1
            streak["last"] = contact_at
            strikes = streak["strikes"]
            step = streak_step(strikes)
            note = STREAK["BaseNote"] + NOTES[step - 1]
            crescendo = streak_crescendo(strikes)
            big = bool(crescendo) and crescendo % STREAK["BigEvery"] == 0
            streak.setdefault("multipliers", []).append(streak_multiplier(strikes))
            if final and not crescendo and shown(strikes):
                chord = voicing(strikes // cycle() + 1, False)  # (SwingStreak.Resolve: the cycle's voicing, never the big one)
        mix.contact(family, tier, contact_at, rate, accent, note, crescendo, big, chord, finisher=final)
        if final:
            mix.rescue(contact_at)
            if streak is not None:
                streak["strikes"], streak["last"] = 0, None
        contacts.append(contact_at)
    return contacts


NOTES = [0, 2, 4, 5, 7, 9, 11, 12]  # the major scale's octave, steps 1-8 (section 14)


def every(rate, seconds, start=0.15):
    return [start + i / rate for i in range(int(round(seconds * rate)))]


# --------------------------------------------------------------------------------------------- measuring

def analyse(samples):
    spectrum = np.abs(np.fft.rfft(samples)) ** 2
    freqs = np.fft.rfftfreq(len(samples), 1 / RATE)
    total = spectrum.sum() + 1e-12
    return float(spectrum[(freqs >= 3000) & (freqs < 6000)].sum() / total)


def _biquad(fs, kind):
    if kind == "shelf":  # BS.1770's K-weighting: the high shelf
        g, fc, q = 4.0, 1500.0, 1 / np.sqrt(2)
        a = 10 ** (g / 40)
        w0 = 2 * np.pi * fc / fs
        alpha, cw = np.sin(w0) / (2 * q), np.cos(w0)
        b = [a * ((a + 1) + (a - 1) * cw + 2 * np.sqrt(a) * alpha), -2 * a * ((a - 1) + (a + 1) * cw), a * ((a + 1) + (a - 1) * cw - 2 * np.sqrt(a) * alpha)]
        d = [(a + 1) - (a - 1) * cw + 2 * np.sqrt(a) * alpha, 2 * ((a - 1) - (a + 1) * cw), (a + 1) - (a - 1) * cw - 2 * np.sqrt(a) * alpha]
    else:  # ...and its high-pass
        w0 = 2 * np.pi * 38.0 / fs
        alpha, cw = np.sin(w0) / (2 * 0.5), np.cos(w0)
        b = [(1 + cw) / 2, -(1 + cw), (1 + cw) / 2]
        d = [1 + alpha, -2 * cw, 1 - alpha]
    return np.array(b) / d[0], np.array(d) / d[0]


def momentary_max(x):
    """The loudest 400 ms window's K-weighted loudness (LUFS: ITU-R BS.1770 'momentary')."""
    from scipy import signal as sg
    k = sg.lfilter(*_biquad(RATE, "shelf"), x)
    k = sg.lfilter(*_biquad(RATE, "hp"), k)
    win, hop = int(0.4 * RATE), int(0.01 * RATE)
    c = np.concatenate([[0], np.cumsum(np.concatenate([k, np.zeros(win)]) ** 2)])
    best = max((c[i + win] - c[i]) / win for i in range(0, len(k), hop))
    return -0.691 + 10 * np.log10(max(best, 1e-12))


def phone(x):
    """A phone speaker: nothing below about 200 Hz (24 dB an octave)."""
    from scipy import signal as sg
    return sg.sosfilt(sg.butter(4, 200, "high", fs=RATE, output="sos"), x)


# --------------------------------------------------------------------------------------------- scenes

TARGET_LUFS = -20.0


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else OUT
    os.makedirs(out, exist_ok=True)
    scenes = []  # (name, what, mix)

    # 1. each family: three single taps at tier 1's weight and at tier 17's
    for family in FAMILIES:
        for tier in (1, 17):
            mix = Mix(2.6, seed=10 + tier)
            taps(mix, family, tier, [0.15, 0.85, 1.55], dict(strikes=0, last=None))
            scenes.append(("%s_single_tier%d" % (family.lower(), tier), "3 single taps 0.7 s apart (the note: do), tier %d's weight" % tier, mix))

    # 2. each family at 10 taps a second for two full cycles (64 strikes: two Crescendos), at its first tier
    for family in FAMILIES:
        mix = Mix(8.0, seed=20)
        streak = dict(strikes=0, last=None)
        taps(mix, family, TIER_OF[family], every(10, 2 * cycle() / 10), streak)
        scenes.append(("%s_10_per_second_2_cycles" % family.lower(),
                       "%d strikes at 10 a second, tier %d: do to high do twice, a Crescendo at strikes %d and %d" % (2 * cycle(), TIER_OF[family], cycle(), 2 * cycle()), mix))

    # 3. one long run: four Crescendos in a row (the 4th the big one)
    mix = Mix(14.0, seed=30)
    streak = dict(strikes=0, last=None)
    taps(mix, "Pick", 1, every(10, 4 * cycle() / 10), streak)
    scenes.append(("pick_4_crescendos_in_a_row", "%d strikes at 10 a second: four cycles, the 4th Crescendo the big one (wider chord, shimmer)" % (4 * cycle()), mix))

    # 4. a streak break: the axe at 5 a second to its 4th note, then a pause: the fizzle falls from it
    mix = Mix(6.0, seed=40)
    streak = dict(strikes=0, last=None)
    taps(mix, "Axe", 3, every(5, 15 / 5), streak)
    mix.fizzle("Axe", STREAK["BaseNote"] + NOTES[streak_step(streak["strikes"]) - 1], streak["last"] + STREAK["BreakGap"])
    scenes.append(("streak_break", "the axe at 5 a second, 15 strikes (to note %d), then a pause: the fizzle" % streak_step(15), mix))

    # 5. a final blow: three taps, a pause (no streak), then the finisher, the shatter and the jingle
    mix = Mix(4.0, seed=50)
    streak = dict(strikes=0, last=None)
    taps(mix, "Pick", 4, [0.15, 0.85, 1.55, 2.6], streak, final_last=True)
    scenes.append(("final_blow", "three pick taps, a pause, then the final blow (finisher, shatter, rescue jingle): no streak, no chord", mix))

    # 6. a final blow during a streak, not on a Crescendo: the cycle's chord with the finisher
    mix = Mix(5.0, seed=55)
    streak = dict(strikes=0, last=None)
    taps(mix, "Sword", 5, every(10, 2.0), streak, final_last=True)
    scenes.append(("final_blow_mid_streak", "the sword at 10 a second, 20 strikes, the 20th the final blow: the chord resolves the streak", mix))

    # 7. a final blow on a Crescendo: the Crescendo's chord with the finisher (one chord, never two)
    mix = Mix(6.5, seed=60)
    streak = dict(strikes=0, last=None)
    taps(mix, "Pick", 1, every(10, cycle() / 10), streak, final_last=True)
    scenes.append(("final_blow_on_crescendo", "%d strikes at 10 a second, the %dth both the Crescendo and the final blow: its chord with the finisher" % (cycle(), cycle()), mix))

    # every file and its phone version at the same loudness (one trim for all if a peak would pass -1 dBFS)
    renders = {}
    for name, what, mix in scenes:
        renders[name] = (what, mix.track.copy(), mix.events)
        renders[name + "_phone"] = ("the same, as a phone speaker plays it (nothing below about 200 Hz)", phone(mix.track), mix.events)
    gains = {n: 10 ** ((TARGET_LUFS - momentary_max(x)) / 20) for n, (_, x, _) in renders.items()}
    worst = max(np.abs(x).max() * gains[n] for n, (_, x, _) in renders.items())
    trim = min(1.0, 10 ** (-1 / 20) / worst)
    rows = []
    for name, (what, x, events) in renders.items():
        y = x * gains[name] * trim
        soundfile.write(os.path.join(out, name + ".wav"), y.astype(np.float32), RATE, subtype="PCM_16")
        rows.append((name, what, len(y) / RATE, momentary_max(y), 20 * np.log10(np.abs(y).max()), analyse(y)))
        print("%-38s %5.2f s  %6.2f LUFS  peak %6.2f dBFS  3-6 kHz %4.1f%%" % ((rows[-1][0],) + tuple(rows[-1][2:5]) + (100 * rows[-1][5],)))
    with open(os.path.join(out, "levels.json"), "w", encoding="utf-8") as handle:
        json.dump({"target_lufs": TARGET_LUFS + 20 * np.log10(trim), "files": {r[0]: {"seconds": round(r[2], 2), "lufs": round(r[3], 2),
                   "peak_dbfs": round(r[4], 2), "share_3_6_khz_pct": round(100 * r[5], 2)} for r in rows}}, handle, indent=1)
    return rows


if __name__ == "__main__":
    main()
