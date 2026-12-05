#!/usr/bin/env python3
"""make_sfx.py - makes every sound effect of Rescue Pets From the Ice from code (original, made for this game).

  python tools/make_sfx.py            # writes store-assets/audio/<Name>.ogg (Ogg Vorbis, 44.1 kHz mono)
  python tools/make_sfx.py TapIce1    # only these sounds

Needs numpy, scipy and soundfile (pip install numpy scipy soundfile; soundfile's wheel brings libsndfile with
Vorbis). Every sound is synthesised here, with fixed random seeds. An Ogg file gets a random stream serial
number each time it is written, so a sound whose samples haven't changed is NOT written again
(store-assets/audio/sources.json keeps a hash of each sound's samples), and the uploader
(tools/upload_models.py) then skips it. The look of the sound: bright, cartoony and
icy: glassy bell partials, crisp crunches, celesta-like FM bells in a major key, a touch of reverb.

The names are the cue names in src/replicated/AudioConfig.luau (which gives each its volume). Loudness:
each file is normalised to the same short-term loudness (the loudest 100 ms at LOUDNESS_DB), then kept
under PEAK, so AudioConfig's volumes alone set the mix.
"""
import hashlib, json, os, sys
import numpy as np
from scipy import signal
import soundfile

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "store-assets", "audio")
LOUDNESS_DB = -14.0
PEAK = 0.93
TAU = 2 * np.pi

# ------------------------------------------------------------------------------------------------ basics

def t_axis(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def silence(seconds):
    return np.zeros(int(seconds * RATE))


def place(track, sound, at):
    """Mixes `sound` into `track` starting `at` seconds in (the track grows if needed)."""
    start = int(at * RATE)
    end = start + len(sound)
    if end > len(track):
        track = np.concatenate([track, np.zeros(end - len(track))])
    track[start:end] += sound
    return track


def mix(*parts):
    """parts: (sound, at) pairs."""
    track = np.zeros(1)
    for sound, at in parts:
        track = place(track, sound, at)
    return track


def note(name):
    """'C5', 'F#4', 'Bb3' -> Hz."""
    names = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
    semitone = names[name[0]]
    rest = name[1:]
    if rest.startswith("#"):
        semitone, rest = semitone + 1, rest[1:]
    elif rest.startswith("b"):
        semitone, rest = semitone - 1, rest[1:]
    midi = 12 * (int(rest) + 1) + semitone
    return 440.0 * 2 ** ((midi - 69) / 12)


def decay(t, seconds):
    """Exponential decay reaching -60 dB at `seconds`."""
    return np.exp(-6.9 * t / seconds)


def attack(t, seconds):
    return np.clip(t / max(seconds, 1e-4), 0, 1)


def fade_out(sound, seconds=0.02):
    n = min(len(sound), int(seconds * RATE))
    if n > 0:
        sound = sound.copy()
        sound[-n:] *= np.linspace(1, 0, n)
    return sound


def band(sound, low, high, order=2):
    nyq = RATE / 2
    low, high = max(low, 20) / nyq, min(high, nyq * 0.95) / nyq
    b, a = signal.butter(order, [low, high], btype="band")
    return signal.lfilter(b, a, sound)


def highpass(sound, cutoff, order=2):
    b, a = signal.butter(order, cutoff / (RATE / 2), btype="high")
    return signal.lfilter(b, a, sound)


def lowpass(sound, cutoff, order=2):
    b, a = signal.butter(order, min(cutoff / (RATE / 2), 0.95), btype="low")
    return signal.lfilter(b, a, sound)


def noise(rng, seconds):
    return rng.uniform(-1, 1, int(seconds * RATE))


def sweep_band(rng, seconds, f_from, f_to, q=2.5, chunk=0.01):
    """Noise through a band-pass whose centre glides from f_from to f_to (a whoosh). Overlap-added chunks."""
    source = noise(rng, seconds + 0.1)
    out = np.zeros(len(source))
    size = int(chunk * RATE)
    window = np.hanning(size * 2)
    for start in range(0, len(source) - size * 2, size):
        k = start / max(1, len(source) - size * 2)
        centre = f_from * (f_to / f_from) ** k
        piece = band(source[start:start + size * 2], centre / (1 + 1 / q), centre * (1 + 1 / q))
        out[start:start + size * 2] += piece * window
    return out[: int(seconds * RATE)]


def reverb(sound, amount=0.25, size=1.0, tail=1.2):
    """A small Schroeder reverb (four combs and two all-passes): an icy room."""
    padded = np.concatenate([sound, np.zeros(int(tail * RATE))])
    wet = np.zeros(len(padded))
    for delay_ms, feedback in ((29.7, 0.80), (37.1, 0.78), (41.1, 0.76), (43.7, 0.74)):
        d = int(delay_ms * size * RATE / 1000)
        a = np.zeros(d + 1)
        a[0], a[d] = 1, -feedback
        wet += signal.lfilter([1], a, padded)
    for delay_ms, gain in ((5.0, 0.7), (1.7, 0.7)):
        d = int(delay_ms * RATE / 1000)
        b = np.zeros(d + 1)
        a = np.zeros(d + 1)
        b[0], b[d] = -gain, 1
        a[0], a[d] = 1, -gain
        wet = signal.lfilter(b, a, wet)
    wet = highpass(wet, 300) / 4
    return fade_out(padded + amount * wet, 0.15)


def trim(sound, floor_db=-60):
    """Cuts the silent end."""
    level = np.abs(sound)
    threshold = level.max() * 10 ** (floor_db / 20)
    loud = np.nonzero(level > threshold)[0]
    end = (loud[-1] + int(0.02 * RATE)) if len(loud) else len(sound)
    return fade_out(sound[: min(end, len(sound))], 0.015)

# ------------------------------------------------------------------------------------------- instruments

def glass(freq, seconds, rng=None, partials=(1.0, 2.32, 4.25, 6.63), bright=1.0):
    """A glassy, inharmonic ping (ice): each higher partial is quieter and dies sooner."""
    t = t_axis(seconds)
    out = np.zeros(len(t))
    for i, ratio in enumerate(partials):
        detune = 1 + (rng.uniform(-0.01, 0.01) if rng is not None else 0)
        out += (bright ** i) * (0.62 ** i) * np.sin(TAU * freq * ratio * detune * t) * decay(t, seconds / (1 + 0.9 * i))
    return out * attack(t, 0.0015)


def bell(freq, seconds, index=2.2, ratio=3.5, attack_s=0.002):
    """A bright FM bell / celesta (the cartoony chime): the brightness dies faster than the tone."""
    t = t_axis(seconds)
    mod = index * decay(t, seconds * 0.35) * np.sin(TAU * freq * ratio * t)
    tone = np.sin(TAU * freq * t + mod) + 0.25 * np.sin(TAU * freq * 2 * t) * decay(t, seconds * 0.4)
    return tone * decay(t, seconds) * attack(t, attack_s)


def marimba(freq, seconds=0.45):
    """A soft mallet: the tone plus a quick 4th harmonic and a wooden knock."""
    t = t_axis(seconds)
    tone = np.sin(TAU * freq * t) * decay(t, seconds) + 0.35 * np.sin(TAU * freq * 3.98 * t) * decay(t, seconds * 0.18)
    return tone * attack(t, 0.002)


def brass(freq, seconds, rng):
    """A soft cartoon brass: detuned saws, low-passed, a little vibrato."""
    t = t_axis(seconds)
    vibrato = 1 + 0.004 * np.sin(TAU * 5.5 * t) * attack(t, 0.25)
    out = np.zeros(len(t))
    for detune in (-0.004, 0.0, 0.005):
        phase = np.cumsum(freq * (1 + detune) * vibrato) / RATE
        out += signal.sawtooth(TAU * phase)
    env = attack(t, 0.04) * np.clip((seconds - t) / 0.12, 0, 1) * (0.85 + 0.15 * decay(t, 0.4))
    return lowpass(out / 3, freq * 4.5) * env


def pad(freqs, seconds, rng, brightness=3.0):
    """A soft choir-ish pad: detuned saws per note, slow attack and release."""
    t = t_axis(seconds)
    out = np.zeros(len(t))
    for freq in freqs:
        for detune in (-0.006, 0.0, 0.007):
            out += signal.sawtooth(TAU * freq * (1 + detune) * t + rng.uniform(0, TAU))
    out = lowpass(out / (3 * len(freqs)), freqs[0] * brightness)
    env = attack(t, seconds * 0.25) * np.clip((seconds - t) / (seconds * 0.45), 0, 1)
    return out * env


def thump(seconds=0.35, f_from=110, f_to=42, level=1.0):
    """A soft low boom: a sine gliding down."""
    t = t_axis(seconds)
    freq = f_to + (f_from - f_to) * decay(t, seconds * 0.5)
    return level * np.sin(TAU * np.cumsum(freq) / RATE) * decay(t, seconds) * attack(t, 0.003)


def crunch(rng, seconds=0.05, low=1800, high=7000):
    """A short crisp noise burst (snow/ice crunch)."""
    t = t_axis(seconds)
    grains = noise(rng, seconds) * (rng.uniform(0, 1, len(t)) > 0.55)
    return band(grains, low, high) * decay(t, seconds) * attack(t, 0.001)


def crackle(rng, seconds, count, low, high, level=1.0):
    """`count` sparse little clicks (ice cracking), denser at the start."""
    t = t_axis(seconds)
    clicks = np.zeros(len(t))
    for _ in range(count):
        at = int(len(t) * rng.beta(1.2, 3.0))
        width = int(rng.uniform(0.0008, 0.003) * RATE)
        end = min(len(t), at + width)
        clicks[at:end] += rng.uniform(-1, 1, end - at) * rng.uniform(0.3, 1.0)
    return level * band(clicks, low, high)


def sparkle(rng, seconds, count, low=2600, high=7200, level=0.35, spread=None):
    """Many tiny high pings scattered in time (magic sparkle)."""
    spread = spread or seconds * 0.8
    out = silence(seconds + 0.3)
    for i in range(count):
        at = rng.uniform(0, spread) * (i / max(1, count - 1)) ** 0.6 if count > 1 else 0
        at = min(at, spread)
        freq = rng.uniform(low, high)
        ping = glass(freq, rng.uniform(0.08, 0.22), rng, partials=(1.0, 2.76), bright=0.6)
        out = place(out, ping * rng.uniform(0.4, 1.0) * level, at)
    return out


def arpeggio(notes, step, maker, **kwargs):
    """notes played `step` seconds apart with maker(freq, ...)."""
    return mix(*[(maker(note(n), **kwargs), i * step) for i, n in enumerate(notes)])

# ---------------------------------------------------------------------------------------------- sounds
# Each returns the finished samples. rng is seeded per sound, so a re-run is identical.

def tap_ice(variant):
    """The tap ("crystal-soft", style C of tools/tap_candidates.py): soft and close, heard thousands of times. A low-mid
    tock, a crunch lowpassed under 3 kHz with a 3 ms attack, a softened glassy body and a faint, quiet glassy tail;
    almost nothing above 4 kHz, short and dry."""
    rng = np.random.default_rng(1000 + variant)
    pitch = (2150, 2480, 1930, 2730)[variant - 1]
    t = t_axis(0.04)
    crisp = lowpass(crunch(rng, 0.04, 1200, 4000), 3000) * attack(t, 0.003) * 0.8
    body = lowpass(glass(pitch * 0.8, 0.10, rng, partials=(1.0, 1.73), bright=0.5), 3200) * 0.22
    tock = thump(0.06, 520, 320, 0.55)
    tail = lowpass(glass(pitch, 0.22, rng, partials=(1.0, 2.32), bright=0.4), 5000) * 0.06
    out = mix((tock, 0), (crisp, 0), (body, 0.004), (tail, 0.01))
    return trim(reverb(out, 0.06, 0.5, 0.2))


def crack(stage):
    """Crack stages 1-4: thin and high at 20%, deep with a creak and a thump at 80%."""
    rng = np.random.default_rng(200 + stage)
    seconds = (0.32, 0.45, 0.62, 0.9)[stage - 1]
    low = (2400, 1400, 800, 450)[stage - 1]
    high = (9000, 7000, 5000, 3800)[stage - 1]
    out = crackle(rng, seconds, 22 + 14 * stage, low, high, 1.0)
    burst = band(noise(rng, 0.12), low * 0.8, high) * decay(t_axis(0.12), 0.12) * 0.5
    out = mix((out, 0), (burst, 0))
    if stage >= 2:
        out = place(out, glass(note(("A6", "E6", "B5", "F#5")[stage - 1]), 0.3, rng) * 0.25, 0.01)
    if stage >= 3:
        out = place(out, thump(0.35 + 0.15 * (stage - 3), 140, 55, 0.7 + 0.2 * (stage - 3)), 0)
    if stage == 4:
        t = t_axis(0.5)  # a groaning creak: a low tone with a rough FM wobble
        creak = np.sin(TAU * 95 * t + 3 * np.sin(TAU * 31 * t)) * decay(t, 0.5) * attack(t, 0.05)
        out = place(out, lowpass(creak, 900) * 0.35, 0.08)
    return trim(reverb(out, 0.15, 0.9, 0.6))


def shatter():
    rng = np.random.default_rng(300)
    t = t_axis(0.35)
    blast = highpass(noise(rng, 0.35), 900) * decay(t, 0.35) * 0.7
    tinkles = silence(1.4)
    for i in range(46):
        at = 0.6 * (rng.uniform(0, 1) ** 1.8)
        ping = glass(rng.uniform(1900, 7000), rng.uniform(0.07, 0.25), rng, bright=0.8)
        tinkles = place(tinkles, ping * rng.uniform(0.25, 0.7), at)
    out = mix((blast, 0), (crackle(rng, 0.4, 120, 1200, 8000, 0.8), 0), (tinkles, 0.01), (thump(0.45, 120, 40, 0.9), 0))
    return trim(reverb(out, 0.25, 1.0, 0.9))


RESCUE = {
    # rarity: (arpeggio, step, extra)
    "Common": (["C5", "E5", "G5"], 0.085),
    "Uncommon": (["C5", "E5", "G5", "C6"], 0.08),
    "Rare": (["D5", "F#5", "A5", "D6", "F#6"], 0.07),
    "Epic": (["C5", "E5", "G5", "C6", "E6", "G6", "C7"], 0.06),
    "Legendary": (["G4", "C5", "E5", "G5", "C6", "E6", "G6"], 0.055),
    "Mythic": (["C5", "D5", "E5", "G5", "A5", "C6", "D6", "E6", "G6", "A6", "C7"], 0.04),
}


def rescue(rarity):
    rng = np.random.default_rng(400 + list(RESCUE).index(rarity))
    notes, step = RESCUE[rarity]
    rank = list(RESCUE).index(rarity)  # 0 Common .. 5 Mythic
    if rank <= 1:
        run = arpeggio(notes, step, marimba, seconds=0.5)
        top = bell(note(notes[-1]) * 2, 0.6) * 0.3
        out = mix((run, 0), (top, step * len(notes)), (sparkle(rng, 0.5, 6 + 4 * rank, level=0.25), 0.15))
        return trim(reverb(out, 0.2, 0.8, 0.7))
    run = arpeggio(notes, step, bell, seconds=0.7)
    end = step * len(notes)
    root = notes[0]
    chord = {"Rare": ["D5", "F#5", "A5"], "Epic": ["C5", "E5", "G5", "B5"],
             "Legendary": ["C5", "E5", "G5", "C6"], "Mythic": ["C5", "E5", "G5", "B5", "D6"]}[rarity]
    hold = 0.9 + 0.35 * (rank - 2)
    chime = mix(*[(bell(note(n), hold + 0.6, index=1.6) * 0.4, 0) for n in chord])
    parts = [(run * 0.8, 0), (chime, end), (sparkle(rng, hold, 10 + 8 * rank, level=0.3), end)]
    if rank >= 3:  # Epic and up: a low boom on the chord
        parts.append((thump(0.6, 100, 45, 0.8), end))
    if rarity in ("Legendary", "Mythic"):  # a cartoon brass fanfare: da-da-daaa
        horn = [("G4", 0.12), ("G4", 0.12), ("C5", hold + 0.4)] if rarity == "Legendary" else [("C5", 0.11), ("E5", 0.11), ("G5", hold + 0.6)]
        at = end - 0.3
        for name, length in horn:
            parts.append((brass(note(name), length, rng) * 0.32, at))
            parts.append((brass(note(name) * 1.5, length, rng) * 0.18, at))
            at += length + 0.02
    if rarity == "Mythic":  # a rising glissando and a choir pad under the chord
        t = t_axis(0.5)
        gliss = np.sin(TAU * np.cumsum(note("C5") * 2 ** (2 * t / 0.5)) / RATE) * attack(t, 0.05) * 0.18
        parts.append((gliss, 0.0))
        parts.append((pad([note("C4"), note("G4"), note("E5")], hold + 1.2, rng) * 0.6, end - 0.1))
        parts.append((sparkle(rng, 1.8, 40, 3000, 8000, level=0.28), end + 0.3))
    out = mix(*parts)
    return trim(reverb(out, 0.3, 1.1, 1.4))


def golden_sparkle():
    rng = np.random.default_rng(500)
    shimmer = sparkle(rng, 1.0, 34, 3200, 8500, level=0.45)
    ching = mix((bell(note("E7"), 0.8, index=3.0) * 0.4, 0), (bell(note("B7"), 0.7, index=2.5) * 0.3, 0.06))
    t = t_axis(0.9)
    rise = highpass(sweep_band(rng, 0.9, 2500, 9000, q=4), 1500) * attack(t, 0.6) * decay(t[::-1], 0.3)[::-1] * 0.25
    out = mix((rise, 0), (shimmer, 0.1), (ching, 0.55))
    return trim(reverb(out, 0.3, 1.0, 1.0))


def crystal_tick():
    rng = np.random.default_rng(600)
    out = mix((glass(note("E7"), 0.12, rng, partials=(1.0, 2.76), bright=0.5), 0), (glass(note("B7"), 0.09, rng, partials=(1.0,)) * 0.4, 0.035))
    return trim(reverb(out, 0.12, 0.6, 0.3))


def buy_building():
    rng = np.random.default_rng(700)
    t = t_axis(0.09)
    knock = lowpass(noise(rng, 0.09), 900) * decay(t, 0.09) * 0.8 + np.sin(TAU * 190 * t) * decay(t, 0.09)
    ching = mix((bell(note("E6"), 0.45, index=3.0) * 0.55, 0), (bell(note("A6"), 0.6, index=3.0) * 0.6, 0.07))
    out = mix((knock, 0), (thump(0.2, 160, 80, 0.5), 0), (ching, 0.09), (sparkle(rng, 0.4, 8, level=0.22), 0.16))
    return trim(reverb(out, 0.18, 0.8, 0.6))


def buy_upgrade():
    rng = np.random.default_rng(800)
    run = arpeggio(["G5", "B5", "D6", "G6"], 0.055, bell, seconds=0.4, index=1.8)
    out = mix((run, 0), (sparkle(rng, 0.45, 12, level=0.25), 0.12))
    return trim(reverb(out, 0.2, 0.8, 0.6))


def nope():
    """A soft low 'nope': two muted notes falling, with a little pitch bend down."""
    def boop(freq, seconds):
        t = t_axis(seconds)
        bend = freq * (1 - 0.06 * t / seconds)
        tone = signal.sawtooth(TAU * np.cumsum(bend) / RATE, 0.5)  # a triangle
        return lowpass(tone, 900) * attack(t, 0.01) * decay(t, seconds * 1.4) * np.clip((seconds - t) / 0.04, 0, 1)
    out = mix((boop(note("E4"), 0.12), 0), (boop(note("C4"), 0.17), 0.13))
    return trim(reverb(out, 0.08, 0.6, 0.2))


def click():
    t = t_axis(0.05)
    freq = 650 + 900 * decay(t, 0.012)
    pop = np.sin(TAU * np.cumsum(freq) / RATE) * decay(t, 0.05) * attack(t, 0.0008)
    return trim(pop)


def hover():
    """The softest tick (the mouse moving onto something clickable): a tiny rounded wooden-glass tap, ~30 ms."""
    t = t_axis(0.035)
    freq = 1900 + 500 * decay(t, 0.006)
    tick = np.sin(TAU * np.cumsum(freq) / RATE) * decay(t, 0.03) * attack(t, 0.0015)
    return trim(lowpass(tick, 4000))


def window_open():
    rng = np.random.default_rng(900)
    t = t_axis(0.18)
    freq = 480 + 700 * (t / 0.18) ** 0.7
    pop = np.sin(TAU * np.cumsum(freq) / RATE) * attack(t, 0.01) * decay(t, 0.2) * 0.8
    swish = sweep_band(rng, 0.18, 1200, 5000, q=2) * attack(t, 0.08) * decay(t, 0.18) * 0.35
    out = mix((swish, 0), (pop, 0.02), (glass(note("E6"), 0.15, rng, partials=(1.0, 2.76)) * 0.25, 0.12))
    return trim(reverb(out, 0.1, 0.6, 0.3))


def window_close():
    rng = np.random.default_rng(901)
    t = t_axis(0.16)
    freq = 1000 - 520 * (t / 0.16) ** 0.7
    pop = np.sin(TAU * np.cumsum(freq) / RATE) * attack(t, 0.006) * decay(t, 0.18) * 0.8
    swish = sweep_band(rng, 0.16, 4500, 1100, q=2) * decay(t, 0.16) * 0.3
    return trim(reverb(mix((swish, 0), (pop, 0)), 0.08, 0.6, 0.25))


def rebirth():
    rng = np.random.default_rng(1000)
    rise_s = 1.15
    t = t_axis(rise_s)
    whoosh = sweep_band(rng, rise_s, 180, 6500, q=1.8) * (t / rise_s) ** 1.6 * 0.9
    gliss = np.sin(TAU * np.cumsum(note("C4") * 2 ** (3 * (t / rise_s) ** 1.5)) / RATE) * (t / rise_s) ** 2 * 0.12
    chord = ["C5", "E5", "G5", "B5", "C6", "E6"]
    chime = mix(*[(bell(note(n), 2.2, index=1.8) * 0.33, i * 0.03) for i, n in enumerate(chord)])
    out = mix((whoosh, 0), (gliss, 0), (thump(0.9, 90, 35, 1.0), rise_s - 0.02), (chime, rise_s),
              (pad([note("C4"), note("G4"), note("E5")], 2.0, rng) * 0.4, rise_s),
              (sparkle(rng, 1.6, 44, 3000, 8500, level=0.3), rise_s + 0.05))
    return trim(reverb(out, 0.35, 1.2, 1.6))


def book_page():
    rng = np.random.default_rng(1100)
    run = arpeggio(["C5", "E5", "G5", "C6", "E6"], 0.07, bell, seconds=0.9, index=1.6)
    hold = mix(*[(bell(note(n), 1.3, index=1.2) * 0.35, 0) for n in ("C5", "E5", "G5", "C6")])
    out = mix((run * 0.8, 0), (hold, 0.38), (pad([note("C4"), note("G4")], 1.4, rng) * 0.35, 0.3),
              (sparkle(rng, 1.0, 22, level=0.28), 0.38))
    return trim(reverb(out, 0.3, 1.0, 1.2))


def book_new():
    rng = np.random.default_rng(1200)
    out = mix((bell(note("G5"), 0.4, index=2.6) * 0.7, 0), (bell(note("D6"), 0.6, index=2.6) * 0.8, 0.1),
              (sparkle(rng, 0.4, 10, level=0.25), 0.12))
    return trim(reverb(out, 0.2, 0.8, 0.6))


def heartbeat():
    """A soft, slow 'lub-dub' (the creature about to break free, at 80%): two low thumps."""
    def beat(freq, seconds, level):
        t = t_axis(seconds)
        glide = freq * (1 + 0.6 * decay(t, 0.03))
        body = np.sin(TAU * np.cumsum(glide) / RATE) * decay(t, seconds) * attack(t, 0.004)
        return lowpass(body, 300) * level
    out = mix((beat(62, 0.22, 1.0), 0), (beat(54, 0.26, 0.75), 0.16))
    return trim(reverb(out, 0.08, 0.7, 0.3))


def comet_boom():
    """The Ice Comet lands: a deep, soft boom with a short rumble, a crunch of snow and ice, then an icy shimmer."""
    rng = np.random.default_rng(1400)
    t = t_axis(1.6)
    rumble = lowpass(noise(rng, 1.6), 180, order=3) * decay(t, 1.1) * attack(t, 0.01) * 1.4
    crunch_burst = band(noise(rng, 0.25), 500, 3500) * decay(t_axis(0.25), 0.18) * 0.45
    shards = silence(1.2)
    for _ in range(18):
        at = 0.05 + 0.5 * rng.uniform(0, 1) ** 1.6
        shards = place(shards, glass(rng.uniform(2200, 6500), rng.uniform(0.08, 0.3), rng, bright=0.7) * rng.uniform(0.12, 0.3), at)
    out = mix((thump(1.1, 95, 28, 1.0), 0), (thump(0.5, 160, 60, 0.5), 0.0), (rumble, 0.02), (crunch_burst, 0.01),
              (shards, 0.05), (sparkle(rng, 1.2, 20, 3000, 8000, level=0.18), 0.35))
    return trim(reverb(out, 0.3, 1.2, 1.4))


def comet_chime():
    """Tapping the Ice Comet: a bright, satisfying crystal hit, a rising two-note chime and a burst of sparkle."""
    rng = np.random.default_rng(1500)
    hit = mix((glass(note("E6"), 0.35, rng, bright=1.1) * 0.6, 0), (crunch(rng, 0.04, 2500, 8000) * 0.5, 0))
    chime = mix((bell(note("B5"), 0.8, index=2.4) * 0.55, 0.03), (bell(note("E6"), 1.2, index=2.0) * 0.6, 0.11),
                (bell(note("B6"), 1.0, index=1.6) * 0.3, 0.11))
    out = mix((hit, 0), (chime, 0), (sparkle(rng, 0.8, 26, 3500, 9000, level=0.3), 0.08), (thump(0.2, 140, 70, 0.35), 0))
    return trim(reverb(out, 0.28, 1.0, 1.0))


def sleigh_bell(rng, seconds=0.2):
    """One little sleigh bell (a crotal): a few bright inharmonic partials, each with its own quick decay."""
    t = t_axis(seconds)
    f0 = rng.uniform(2700, 5000)
    out = np.zeros(len(t))
    for ratio, level in ((1.0, 1.0), (1.47, 0.62), (2.09, 0.45), (2.68, 0.28), (3.37, 0.14)):
        if f0 * ratio < 15000:
            out += level * rng.uniform(0.6, 1.0) * np.sin(TAU * f0 * ratio * t + rng.uniform(0, TAU)) * decay(t, rng.uniform(0.06, 0.2) / ratio ** 0.6)
    return out * attack(t, 0.0006)


def jingle(rng, level, strikes, spread):
    """One shake of a strap of bells: `strikes` bells hit within `spread` seconds (most near the start), and the
    rattle of the strap (filtered noise)."""
    out = silence(spread + 0.25)
    for _ in range(strikes):
        out = place(out, sleigh_bell(rng) * rng.uniform(0.3, 1.0), spread * rng.beta(1.2, 2.6))
    t = t_axis(spread + 0.05)
    rattle = band(noise(rng, spread + 0.05), 4500, 11000) * decay(t, spread + 0.05) * attack(t, 0.002) * 0.3
    return place(out, rattle, 0) * level / strikes ** 0.5


def sleigh_bells():
    """Jingling sleigh bells (for layering on the rescue jingles and Present Blocks): four bouncy shakes, then a
    quick roll of retriggered shakes that fades away."""
    rng = np.random.default_rng(1600)
    shakes = [(0.0, 1.0, 16, 0.05), (0.14, 0.55, 10, 0.03), (0.28, 0.95, 16, 0.05), (0.42, 0.55, 10, 0.03)]
    for i in range(12):  # the roll: a shake every ~40 ms, swelling a little then dying away
        shakes.append((0.56 + 0.04 * i + rng.uniform(0, 0.008), 0.85 * np.sin(np.pi * (i + 1) / 14) ** 0.7 * (1 - i / 13) ** 0.8 + 0.12, 9, 0.025))
    out = mix(*[(jingle(rng, level, strikes, spread), at) for at, level, strikes, spread in shakes])
    return trim(reverb(lowpass(out, 10000), 0.18, 0.7, 0.45), -50)


def present_open():
    """Unwrapping a present: a quick rip of paper and ribbon, a soft pop, then a bright rising chime and sparkle."""
    rng = np.random.default_rng(1700)
    rip_s = 0.2
    t = t_axis(rip_s)
    # tearing paper: a quick run of tiny crackles, denser as the tear speeds up, over a soft rising hiss
    crackles = np.zeros(len(t))
    for _ in range(170):
        at = int(len(t) * rng.beta(2.2, 1.3))
        end = min(len(t), at + int(rng.uniform(0.0005, 0.0025) * RATE))
        crackles[at:end] += rng.uniform(-1, 1, end - at) * rng.uniform(0.2, 1.0)
    bed = sweep_band(rng, rip_s, 1400, 3600, q=1.4) * attack(t, 0.03) * 0.35
    tear = lowpass(band(crackles, 1200, 7000) + bed, 7000) * np.clip((rip_s - t) / 0.03, 0, 1) * 1.4
    rustle = band(noise(rng, 0.14), 500, 2600) * decay(t_axis(0.14), 0.14) * attack(t_axis(0.14), 0.01) * 0.35
    pop_t = t_axis(0.09)
    pop = np.sin(TAU * np.cumsum(150 + 330 * decay(pop_t, 0.025)) / RATE) * decay(pop_t, 0.09) * attack(pop_t, 0.001)
    puff = lowpass(noise(rng, 0.04), 1400) * decay(t_axis(0.04), 0.04) * 0.35
    run = arpeggio(["G5", "C6", "E6", "G6", "C7"], 0.05, bell, seconds=0.55, index=1.7)
    gliss_t = t_axis(0.32)
    gliss = np.sin(TAU * np.cumsum(note("G5") * 2 ** (2 * gliss_t / 0.32)) / RATE) * attack(gliss_t, 0.03) * decay(gliss_t, 0.4) * 0.12
    shine = mix(*[(bell(note(n), 0.9, index=1.3) * 0.32, 0) for n in ("C6", "E6", "G6")])
    out = mix((tear, 0), (rustle, 0.02), (pop * 1.3, 0.17), (puff, 0.17), (gliss, 0.21), (run * 0.75, 0.21),
              (shine, 0.46), (sparkle(rng, 0.55, 18, 3200, 8000, level=0.28), 0.3))
    return trim(reverb(out, 0.22, 0.9, 0.7), -50)


# ------------------------------------------------------------------------------------ the roulette reveal
# The roulette's key press: a "creamy", thocky mechanical keyboard (a lubed linear switch in a dense case with foam):
# a deep, rounded low-mid thock (a body of damped modes round 150-400 Hz, the first gliding down a few % as it
# settles), a soft bottom-out (a low-passed noise touch, 1.5 ms raised-cosine attack: no click), a short soft
# presence round 1-2 kHz, a faint warm case resonance, a 40-70 ms decay and a low-pass over all of it: no click,
# ping, spring or metallic ring. Three styles (KEY_STYLES), each in KEY_VARIANTS variants with tiny differences in
# pitch, body and timing (played shuffled), and a heavier landing press (a stabilised spacebar).

KEY_STYLES = {
    # A: the deepest, most muted thock
    "A": dict(body=205, modes=((2.04, 0.42, 0.55), (3.9, 0.12, 0.3)), mid=520, mid_level=0.30, presence=(1000, 1900), presence_level=4.0,
              touch_lp=1700, touch_level=0.32, lowpass=2600, decay=0.062, glide=0.06),
    # B: a thock with a little more "clack" presence
    "B": dict(body=238, modes=((2.1, 0.38, 0.5), (4.2, 0.16, 0.25)), mid=660, mid_level=0.38, presence=(1300, 2500), presence_level=8.0,
              touch_lp=3000, touch_level=0.46, lowpass=4000, decay=0.055, glide=0.05),
    # C: softer, poppier, "marbly"
    "C": dict(body=300, modes=((1.92, 0.5, 0.5), (3.3, 0.18, 0.3)), mid=840, mid_level=0.55, presence=(1100, 2100), presence_level=4.5,
              touch_lp=2300, touch_level=0.28, lowpass=3300, decay=0.046, glide=0.14),
}
KEY_VARIANTS = 8


def raised_attack(t, seconds):
    """A soft raised-cosine onset (no click)."""
    k = np.clip(t / max(seconds, 1e-4), 0, 1)
    return 0.5 - 0.5 * np.cos(np.pi * k)


def key_press(style, variant, land=False):
    P = KEY_STYLES[style]
    rng = np.random.default_rng((ord(style) * 100 + variant) * (7 if land else 1))
    seconds = 0.34 if land else 0.16
    t = t_axis(seconds)
    pitch = P["body"] * (1 + rng.uniform(-0.035, 0.035)) * (0.74 if land else 1.0)
    tau = P["decay"] * (1 + rng.uniform(-0.1, 0.1)) * (2.1 if land else 1.0)
    # the body: the fundamental settles a few % lower (the round "th-ock"), two damped modes above it
    freq = pitch * (1 + P["glide"] * decay(t, 0.03))
    body = np.sin(TAU * np.cumsum(freq) / RATE) * decay(t, tau)
    for ratio, level, length in P["modes"]:
        body += level * (1 + rng.uniform(-0.15, 0.15)) * np.sin(TAU * pitch * ratio * (1 + rng.uniform(-0.01, 0.01)) * t) * decay(t, tau * length)
    mid = P["mid_level"] * np.sin(TAU * P["mid"] * (1 + rng.uniform(-0.04, 0.04)) * t) * decay(t, tau * 0.32)
    # the presence: a short soft band of noise round 1-2 kHz
    presence = P["presence_level"] * band(noise(rng, seconds), *P["presence"], order=2) * decay(t, 0.022) * raised_attack(t, 0.002)
    # the bottom-out: a low-passed touch of noise, starting a hair later in some variants
    touch = lowpass(noise(rng, seconds) * decay(t, 0.004), P["touch_lp"], order=2) * P["touch_level"]
    touch = np.roll(touch, int(rng.uniform(0, 0.0012) * RATE))
    # the case: a faint warm resonance under it
    case = 0.07 * np.sin(TAU * (108 if not land else 86) * t) * decay(t, 0.09 if not land else 0.2) * raised_attack(t, 0.004)
    out = body + mid + presence + touch + case
    if land:
        # a stabilised spacebar: a second, softer, deeper thud just after (the stabiliser), a soft longer tail
        thud = 0.5 * np.sin(TAU * pitch * 0.62 * t) * decay(t, tau * 1.3) * raised_attack(t, 0.006)
        out = out + np.roll(thud, int(0.006 * RATE))
    out = out * raised_attack(t, 0.0015)
    out = lowpass(out, P["lowpass"], order=4)
    return trim(reverb(out, 0.05 if not land else 0.08, 0.45, 0.25))


# The luck ladder's stings, one per tier: a rising run in C major (each sting's main note the next arpeggio tone), each
# a little louder (AudioConfig volumes) and fuller: a layer per tier (sparkle, then a low warm note, then a choir-like
# shimmer), "Glacier Miracle!" and "ABSOLUTE ZERO!" a short triumphant flourish with a deep boom under it.
LADDER_NOTES = ["C5", "E5", "G5", "C6", "E6", "G6", "C7"]


def pluck(freq, seconds):
    """A warm synth pluck: two detuned saws, a fast-closing low-pass, a soft attack."""
    t = t_axis(seconds)
    out = np.zeros(len(t))
    for detune in (-0.003, 0.004):
        out += signal.sawtooth(TAU * freq * (1 + detune) * t)
    cutoff = freq * (1.5 + 7 * decay(t, seconds * 0.25))
    # (a moving low-pass: chunks of a one-pole filter)
    y, state = np.zeros(len(out)), 0.0
    for start in range(0, len(out), 256):
        a = np.exp(-TAU * cutoff[start] / RATE)
        seg = out[start:start + 256]
        filtered, zf = signal.lfilter([1 - a], [1, -a], seg, zi=[state * a])
        y[start:start + 256], state = filtered, zf[0] / a if a else 0.0
    return y / 2 * decay(t, seconds) * raised_attack(t, 0.003)


def ladder(style, tier):
    rng = np.random.default_rng(900 + tier * 10 + (0 if style == "A" else 5))
    root = note(LADDER_NOTES[tier - 1])
    length = 0.9 + 0.12 * tier
    if style == "A":
        main = mix((bell(root, length, index=1.6, ratio=3.5), 0), (0.35 * glass(root * 2, length * 0.6, rng, partials=(1.0, 2.76), bright=0.5), 0))
    else:
        main = mix((pluck(root, length), 0), (0.4 * pluck(root * 2, length * 0.5), 0), (0.25 * bell(root * 2, length * 0.5, index=0.8), 0))
    parts = [(main, 0)]
    if tier >= 2:
        parts.append((sparkle(rng, 0.5, 4 + 2 * tier, 3000, 8000, 0.22 + 0.03 * tier), 0.02))
    if tier >= 3:
        parts.append(((bell(root / 2, length, index=1.0) if style == "A" else pluck(root / 2, length)) * 0.45, 0))
    if tier >= 4:
        parts.append((marimba(note("C3"), 0.9) * 0.55, 0))
        parts.append((thump(0.5, 140, 120, 0.3), 0))
    if tier >= 5:
        parts.append((pad([note("C4"), note("E4"), note("G4"), note("C5")], 1.4 + 0.2 * (tier - 5), rng, brightness=2.5 if style == "A" else 3.5) * 0.4, 0.03))
    if tier >= 6:
        # the flourish: a quick run up into the chord, a deep boom under it
        run = ["G5", "C6", "E6", "G6"] if tier == 6 else ["C6", "E6", "G6", "C7", "E7"]
        maker = (lambda f, **k: bell(f, 0.45, index=1.4)) if style == "A" else (lambda f, **k: pluck(f, 0.4))
        flourish = arpeggio(run, 0.055, maker)
        parts = [(p, at + 0.06 * len(run)) for p, at in parts]
        parts.append((flourish * 0.6, 0))
        chord = mix(*[(bell(note(n), 1.6, index=1.2), 0) for n in (["C6", "E6", "G6"] if tier == 6 else ["C6", "E6", "G6", "C7"])]) / 3
        parts.append((chord * 0.5, 0.06 * len(run)))
        parts.append((thump(0.9 if tier == 6 else 1.3, 90, 32, 1.1), 0.06 * len(run)))
    if tier == 7:
        parts.append((pad([note("C3"), note("G3"), note("C4"), note("E4"), note("G4")], 2.2, rng, brightness=2.2) * 0.45, 0.1))
        parts.append((sparkle(rng, 1.2, 30, 3500, 9000, 0.35), 0.3))
    out = mix(*parts)
    return trim(reverb(out, 0.3 + 0.02 * tier, 1.1, 1.0 + 0.1 * tier))


def reveal_burst():
    """The reveal's burst: a satisfying soft ice crunch-and-shatter in TapIce's warm, muted family (not a glass smash):
    a soft low thump, crunches low-passed under 3.5 kHz, muted glassy pieces settling, a little room."""
    rng = np.random.default_rng(4242)
    t = t_axis(0.3)
    crunches = silence(0.6)
    for i in range(14):
        at = 0.18 * rng.uniform(0, 1) ** 1.6
        crunches = place(crunches, lowpass(crunch(rng, rng.uniform(0.03, 0.07), 900, 3600), 3200) * rng.uniform(0.4, 1.0), at)
    pieces = silence(1.0)
    for i in range(18):
        at = 0.05 + 0.5 * rng.uniform(0, 1) ** 1.5
        ping = lowpass(glass(rng.uniform(900, 2300), rng.uniform(0.06, 0.16), rng, partials=(1.0, 1.73), bright=0.45), 3000)
        pieces = place(pieces, ping * rng.uniform(0.15, 0.4), at)
    body = thump(0.4, 180, 55, 1.0)
    soft = lowpass(noise(rng, 0.3) * decay(t, 0.18), 2200) * 0.5 # (0.3 s, like t)
    out = mix((body, 0), (soft, 0), (crunches, 0.002), (pieces, 0.02))
    return trim(reverb(lowpass(out, 3200, order=4), 0.18, 0.8, 0.7))


# The reveal's bloom: the instant the silhouette fills in with the real creature (under the rescue jingle). A soft icy
# whoosh rising into a bright, warm sparkle-pop, in the roulette's family (C major, ladder A's bells, the key presses'
# rounded lows). Seven levels (RouletteRules.RevealLevel: Common 1 .. Mythic 6 by rarity, a variant's luck ladder tier
# lifting it, 7 = a Glacier Miracle or ABSOLUTE ZERO): light and quick at 1, fuller at Epic (4), a deep warm swell under
# it from Legendary (5). Two candidates: A (a celesta-and-glass bloom) and B (a rounder bubble-pop with a glass-harp
# shimmer). short: the quick reveal's version (the pop lands sooner, about half as long, no swell).
# The pop lands BLOOM_POP seconds in (QUICK_POP for the short one): RescueReveal starts it that much before the fill.
BLOOM_POP, QUICK_POP = 0.2, 0.12
BLOOM_CHORDS = [["E6", "G6"], ["E6", "G6", "C7"], ["C6", "E6", "G6", "C7"], ["G5", "C6", "E6", "G6", "C7"],
                ["G5", "C6", "E6", "G6", "C7", "E7"], ["C5", "G5", "C6", "E6", "G6", "C7", "E7"], ["C5", "G5", "C6", "E6", "G6", "C7", "E7", "G7"]]


def soft_pop(freq_from, freq_to, seconds=0.09, level=1.0):
    """A round 'bloop': a sine gliding up, a soft attack, a quick decay (no click)."""
    t = t_axis(seconds)
    freq = freq_to + (freq_from - freq_to) * decay(t, seconds * 0.4)
    return level * np.sin(TAU * np.cumsum(freq) / RATE) * decay(t, seconds) * raised_attack(t, 0.004)


def swell(freqs, seconds, rng, peak_at, brightness=2.4):
    """A deep warm swell: a soft pad that rises to `peak_at` seconds and dies away slowly."""
    t = t_axis(seconds)
    out = np.zeros(len(t))
    for freq in freqs:
        for detune in (-0.004, 0.0, 0.005):
            out += np.sin(TAU * freq * (1 + detune) * t + rng.uniform(0, TAU)) + 0.3 * signal.sawtooth(TAU * freq * (1 + detune) * t)
    out = lowpass(out / (3 * len(freqs)), freqs[0] * brightness)
    rise = raised_attack(t, peak_at)
    fall = np.where(t > peak_at, decay(np.maximum(t - peak_at, 0), seconds - peak_at), 1.0)
    return out * rise * fall


def reveal_bloom(style, level, short=False):
    rng = np.random.default_rng(7000 + level * 10 + (0 if style == "A" else 5) + (500 if short else 0))
    pop_at = QUICK_POP if short else BLOOM_POP
    k = (level - 1) / 6  # 0 (Common) .. 1 (a miracle)
    parts = []
    # the whoosh: noise through a band rising into the pop, faded in (B: a narrower, more 'blown glass' band)
    lead = pop_at + 0.03
    whoosh = sweep_band(rng, lead, 500 if style == "A" else 700, 4200 + 1800 * k, q=2.2 if style == "A" else 4.5)
    tw = t_axis(lead)
    whoosh = whoosh * raised_attack(tw, lead * 0.85) * np.clip((lead - tw) / 0.04, 0, 1)
    parts.append((lowpass(whoosh, 6500) * (0.55 + 0.25 * k), 0))
    # the pop
    if style == "A":
        pop = mix((soft_pop(420, 880, 0.08, 0.9), 0), (0.35 * soft_pop(840, 1760, 0.05, 1.0), 0))
    else:
        pop = mix((soft_pop(300, 760, 0.12, 1.0), 0), (0.25 * lowpass(noise(rng, 0.03) * decay(t_axis(0.03), 0.02), 2400), 0))
    parts.append((pop, pop_at - 0.01))
    # the bloom: the chord (A: celesta bells and a glass shine; B: glass-harp partials, rounder)
    chord = BLOOM_CHORDS[level - 1]
    if short:
        chord = chord[-3:]
    ring = (0.7 + 0.5 * k) * (0.55 if short else 1.0)
    spread = 0.012 if style == "A" else 0.018
    for i, name in enumerate(chord):
        f = note(name)
        if style == "A":
            tone = mix((bell(f, ring + 0.2, index=1.3, ratio=3.5) * 0.55, 0), (0.25 * glass(f * 2, ring * 0.5, rng, partials=(1.0, 2.76), bright=0.5), 0))
        else:
            tone = mix((glass(f, ring + 0.3, rng, partials=(1.0, 2.0, 3.01), bright=0.55) * 0.6, 0), (0.2 * bell(f, ring, index=0.6, ratio=2.0), 0))
        parts.append((tone / max(2, len(chord)) * 2.2, pop_at + i * spread))
    # warmth under the pop: a soft low note (the key press's rounded low), fuller with the level
    low = note("C4") if level < 5 else note("C3")
    parts.append((marimba(low, 0.35 + 0.25 * k) * (0.25 + 0.25 * k), pop_at))
    # sparkle: more and longer with the level
    count = int((6 + 26 * k) * (0.5 if short else 1.0))
    parts.append((sparkle(rng, (0.35 + 0.9 * k) * (0.6 if short else 1.0), count, 3200, 8500, 0.2 + 0.08 * k), pop_at + 0.02))
    if not short and level >= 4:
        # Epic and up: a second, higher shimmer (a rising glass run)
        run = ["G6", "C7", "E7"] if level < 6 else ["E6", "G6", "C7", "E7", "G7"]
        maker = (lambda f, **kw: bell(f, 0.4, index=1.0) * 0.3) if style == "A" else (lambda f, **kw: glass(f, 0.45, rng, partials=(1.0, 2.0), bright=0.5) * 0.35)
        parts.append((arpeggio(run, 0.045, maker), pop_at + 0.08))
    if not short and level >= 5:
        # Legendary and up: the deep warm swell under it (and a soft low boom at the pop)
        hold = 1.4 + 0.45 * (level - 5)
        notes = [note("C3"), note("G3"), note("C4")] if level == 5 else [note("C2"), note("C3"), note("G3"), note("C4"), note("E4")]
        parts.append((swell(notes, hold, rng, 0.35) * (0.55 + 0.1 * (level - 5)), pop_at - 0.12))
        parts.append((thump(0.6 + 0.2 * (level - 5), 120, 40, 0.5 + 0.1 * (level - 5)), pop_at))
    if not short and level >= 6:
        # Mythic and up: a rising glissando into the pop
        tg = t_axis(0.3)
        gliss = np.sin(TAU * np.cumsum(note("C5") * 2 ** (2 * tg / 0.3)) / RATE) * raised_attack(tg, 0.25) * 0.12
        parts.append((gliss, pop_at - 0.3 if pop_at > 0.3 else 0))
    if level == 7 and not short:
        parts.append((sparkle(rng, 1.4, 34, 3800, 9500, 0.3), 0.35))
    out = mix(*parts)
    out = lowpass(out, 9000 if style == "A" else 7500, order=2)
    return trim(reverb(out, 0.22 + 0.05 * k, 0.9 + 0.2 * k, 0.6 + 0.8 * k * (0.4 if short else 1.0)), -52)


def ready_chime():
    """The final-blow cue (your block waits for your tap): one gentle two-note glass chime, G5 then C6, a breath of
    sparkle; soft, short, played once per held block."""
    rng = np.random.default_rng(7700)
    a = mix((bell(note("G5"), 0.6, index=0.9, ratio=3.5) * 0.5, 0), (0.2 * glass(note("G6"), 0.3, rng, partials=(1.0, 2.76), bright=0.4), 0))
    b = mix((bell(note("C6"), 0.8, index=0.9, ratio=3.5) * 0.55, 0), (0.2 * glass(note("C7"), 0.35, rng, partials=(1.0, 2.76), bright=0.4), 0))
    out = mix((a, 0), (b, 0.11), (sparkle(rng, 0.35, 5, 3500, 7000, 0.12), 0.14), (marimba(note("C4"), 0.3) * 0.18, 0.11))
    return trim(reverb(lowpass(out, 6500), 0.2, 0.8, 0.6), -52)


SOUNDS = {
    **{f"TapIce{v}": (lambda v=v: tap_ice(v)) for v in (1, 2, 3, 4)},
    **{f"RevealBloom{s}{lv}": (lambda s=s, lv=lv: reveal_bloom(s, lv)) for s in ("A", "B") for lv in range(1, 8)},
    **{f"RevealQuick{s}{lv}": (lambda s=s, lv=lv: reveal_bloom(s, lv, short=True)) for s in ("A", "B") for lv in range(1, 8)},
    "ReadyChime": ready_chime,
    **{f"Key{s}{v}": (lambda s=s, v=v: key_press(s, v)) for s in KEY_STYLES for v in range(1, KEY_VARIANTS + 1)},
    **{f"KeyLand{s}": (lambda s=s: key_press(s, 1, land=True)) for s in KEY_STYLES},
    **{f"Ladder{s}{t}": (lambda s=s, t=t: ladder(s, t)) for s in ("A", "B") for t in range(1, 8)},
    "RevealBurst": reveal_burst,
    **{f"Crack{s}": (lambda s=s: crack(s)) for s in (1, 2, 3, 4)},
    "Shatter": shatter,
    **{f"Rescue{r}": (lambda r=r: rescue(r)) for r in RESCUE},
    "GoldenSparkle": golden_sparkle,
    "CrystalTick": crystal_tick,
    "BuyBuilding": buy_building,
    "BuyUpgrade": buy_upgrade,
    "Nope": nope,
    "Click": click,
    "Hover": hover,
    "WindowOpen": window_open,
    "WindowClose": window_close,
    "Rebirth": rebirth,
    "BookPage": book_page,
    "BookNew": book_new,
    "Heartbeat": heartbeat,
    "CometBoom": comet_boom,
    "CometChime": comet_chime,
    "SleighBells": sleigh_bells,
    "PresentOpen": present_open,
}


def master(sound):
    """Same short-term loudness for every file, then a peak limit."""
    sound = sound - np.mean(sound)
    window = int(0.1 * RATE)
    power = np.convolve(sound ** 2, np.ones(window) / window, mode="valid") if len(sound) > window else [np.mean(sound ** 2)]
    loudest = np.sqrt(np.max(power)) + 1e-9
    sound = sound * (10 ** (LOUDNESS_DB / 20) / loudest)
    peak = np.max(np.abs(sound))
    if peak > PEAK:
        sound *= PEAK / peak
    return sound


def main():
    names = sys.argv[1:] or list(SOUNDS)
    unknown = [n for n in names if n not in SOUNDS]
    if unknown:
        sys.exit("Unknown sound(s): %s. Known: %s" % (", ".join(unknown), ", ".join(SOUNDS)))
    os.makedirs(OUT, exist_ok=True)
    hashes_path = os.path.join(OUT, "sources.json")
    hashes = json.load(open(hashes_path, encoding="utf-8")) if os.path.exists(hashes_path) else {}
    for name in names:
        sound = master(SOUNDS[name]()).astype(np.float32)
        path = os.path.join(OUT, name + ".ogg")
        digest = hashlib.sha256(sound.tobytes()).hexdigest()
        if hashes.get(name) == digest and os.path.exists(path):
            print("%-18s unchanged" % name)
            continue
        soundfile.write(path, sound, RATE, format="OGG", subtype="VORBIS")
        hashes[name] = digest
        print("%-18s %5.2f s  peak %.2f  %s" % (name, len(sound) / RATE, np.max(np.abs(sound)), os.path.relpath(path)))
    with open(hashes_path, "w", encoding="utf-8") as handle:
        json.dump(hashes, handle, indent=1, sort_keys=True)


if __name__ == "__main__":
    main()
