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
import hashlib, json, os, re, sys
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



# ------------------------------------------------------------------------------------------ the ladder climb
# The luck ladder's climb (RouletteConfig.Climb; docs/GAME_DESIGN.md "The rescue reveal: the roulette"): every jump up a
# rung is one file: a short whoosh-up riser, the landing hit CLIMB_LEAD seconds in (RescueReveal starts the file that
# much before the rung lands; read from RouletteConfig.Climb.Lead), and the rung's sting on the hit, stepping up C major
# (do re mi fa sol la, then high do: CLIMB_NOTES; tuned like the Rhythm Streak's notes, so nothing clashes with the music
# or the swing's notes), one layer fuller per rung. ClimbStep<set><rung> passes a rung mid-climb: short, so it has
# mostly died before the next jump (0.35-0.45 s later). ClimbFinal<set><rung> is the result's own rung: the full sting,
# the rung's note over a diatonic chord (CLIMB_CHORDS), longer; the top two keep their flourish (a quick run up inside
# the riser, into the note) and the deep boom. Two candidate sets: A icy bells with a snowy whoosh and a soft snow
# thump; B warm mallets and plucks with a reversed-bell swell and a tuned tom. Everything is low-passed so under 1% of
# the energy is above 6 kHz (tools/ladder_climb.py --analyse measures it).

def _climb_lead():
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "replicated", "RouletteConfig.luau")
    text = open(path, encoding="utf-8").read()
    block = text[text.index("RouletteConfig.Climb = {"):]
    return float(re.search(r"\bLead = ([\d.]+)", block).group(1))


CLIMB_LEAD = _climb_lead()
CLIMB_NOTES = ["C5", "D5", "E5", "F5", "G5", "A5", "C6"]
CLIMB_CHORDS = {1: ["C4", "E4", "G4"], 2: ["G3", "B3", "D4"], 3: ["C4", "G4", "C5"], 4: ["F3", "A3", "C4"],
                5: ["C4", "E4", "G4", "C5"], 6: ["F3", "C4", "F4", "A4"], 7: ["C3", "G3", "C4", "E4", "G4", "C5"]}
CLIMB_ROOTS = {1: "C3", 2: "G2", 3: "C3", 4: "F2", 5: "C3", 6: "F2", 7: "C2"}
CLIMB_FIFTHS = {1: "G5", 2: "A5", 3: "B5", 4: "C6", 5: "D6", 6: "E6", 7: "G6"}  # (a fifth above each note: still C major)
CLIMB_RUNS = {6: ["F4", "A4", "C5", "F5"], 7: ["E5", "G5", "A5", "B5"]}  # the flourish, up into the rung's note
CLIMB_TOP = 4800  # the low-pass over each file (keeps the energy above 6 kHz under 1%)


def climb_riser(style, rung, final):
    """The whoosh-up into the landing: CLIMB_LEAD long (a hair more, cut at the hit), rising with the rung."""
    rng = np.random.default_rng(3100 + rung * 7 + (50 if final else 0) + (0 if style == "A" else 500))
    root = note(CLIMB_NOTES[rung - 1])
    lead = CLIMB_LEAD
    t = t_axis(lead)
    k = (rung - 1) / 6
    rise = raised_attack(t, lead * 0.9) ** 1.5
    if style == "A":
        # an airy band of noise sweeping up into the note, and a soft sine gliding up an octave into it
        air = sweep_band(rng, lead, root * 0.7, min(root * 4, 4200), q=2.4) * rise * (0.55 + 0.25 * k)
        glide = np.sin(TAU * np.cumsum(root * 2 ** (t / lead - 1)) / RATE) * rise * (0.22 + 0.1 * k)
        out = air + glide
    else:
        # a reversed bell of the note swelling into the hit, under a soft breath of noise
        ring = mix((marimba(root, lead * 2.2) * 0.8, 0), (glass(root * 2, lead * 2.2, rng, partials=(1.0, 2.0), bright=0.5) * 0.3, 0))
        ring = ring[: len(t)][::-1] * raised_attack(t, lead * 0.6)
        breath = lowpass(noise(rng, lead), 1800 + 1200 * k) * rise * (0.18 + 0.1 * k)
        out = ring * (0.75 + 0.2 * k) + breath
    if final and rung in CLIMB_RUNS:
        # the flourish: a quick run up inside the riser, its last note just before the hit
        run = CLIMB_RUNS[rung]
        step = lead / (len(run) + 0.5)
        maker = (lambda f: bell(f, 0.35, index=1.1) * 0.45) if style == "A" else (lambda f: mix((marimba(f, 0.35) * 0.5, 0), (pluck(f, 0.3) * 0.3, 0)))
        for i, name in enumerate(run):
            out = place(out, maker(note(name)), i * step)
        out = out[: len(t)]
    return out * np.clip((lead - t) / 0.004, 0, 1)  # (cut at the hit: the hit takes over)


def climb_hit(style, rung, final):
    """The landing: A a soft snow thump with a muted crunch; B a tuned tom with a low clap. A touch heavier each rung."""
    rng = np.random.default_rng(3300 + rung * 7 + (50 if final else 0) + (0 if style == "A" else 500))
    k = (rung - 1) / 6
    weight = (0.8 + 0.3 * k) * (1.15 if final else 1.0)
    if style == "A":
        body = thump(0.22 + 0.06 * k, 200, 70, 1.0)
        snow = lowpass(crunch(rng, 0.05, 700, 2600), 2400) * 0.45
        knock = marimba(note("C4"), 0.12) * 0.25
        return mix((body, 0), (snow, 0.001), (knock, 0)) * weight
    root = note(CLIMB_ROOTS[rung]) * 2
    t = t_axis(0.3)
    freq = root * (1 + 0.5 * decay(t, 0.05))
    tom = np.sin(TAU * np.cumsum(freq) / RATE) * decay(t, 0.22 + 0.05 * k) * raised_attack(t, 0.002)
    clap = band(noise(rng, 0.04), 700, 2200) * decay(t_axis(0.04), 0.025) * 0.5
    return mix((tom, 0), (clap, 0.002)) * weight


def climb_voice(style, freq, seconds, rng):
    """The sting's main voice: A an icy bell with a glassy shine; B a warm mallet with a soft pluck."""
    if style == "A":
        return mix((bell(freq, seconds, index=1.2, ratio=3.5) * 0.6, 0),
                   (glass(freq, seconds * 0.6, rng, partials=(1.0, 2.0, 3.0), bright=0.45) * 0.25, 0))
    return mix((marimba(freq, seconds) * 0.6, 0), (pluck(freq, seconds * 0.8) * 0.45, 0))


def climb_sting(style, rung, final):
    """The rung's sting, one layer fuller per rung; the final one over its chord, longer, and the top two's boom."""
    rng = np.random.default_rng(3500 + rung * 7 + (50 if final else 0) + (0 if style == "A" else 500))
    root = note(CLIMB_NOTES[rung - 1])
    length = (1.1 + 0.12 * rung) if final else (0.45 + 0.03 * rung)
    parts = [(climb_voice(style, root, length, rng), 0)]
    if rung >= 2:  # the octave below
        low = bell(root / 2, length * 0.8, index=0.7) if style == "A" else pluck(root / 2, length * 0.8)
        parts.append((low * 0.35, 0))
    if rung >= 3:  # a fifth above (still C major)
        fifth = note(CLIMB_FIFTHS[rung])
        parts.append(((glass(fifth, length * 0.5, rng, partials=(1.0, 2.0), bright=0.4) if style == "A" else marimba(fifth, length * 0.5)) * 0.2, 0.01))
    if rung >= 4:  # the chord's root, low and warm
        parts.append((marimba(note(CLIMB_ROOTS[rung]), length * 0.9) * 0.4, 0))
    if rung >= 5:  # a soft pad of the chord
        parts.append((pad([note(n) for n in CLIMB_CHORDS[rung]], length * 1.1, rng, brightness=2.2 if style == "A" else 2.8) * 0.28, 0.0))
    if rung >= 6:  # the octave above
        parts.append(((bell(root * 2, length * 0.5, index=0.8) if style == "A" else marimba(root * 2, length * 0.5)) * 0.22, 0.015))
    if rung >= 7:  # a shimmer of the chord's top
        for i, name in enumerate(["C6", "E6", "G6"]):
            parts.append(((bell(note(name), 0.4, index=0.7) if style == "A" else marimba(note(name), 0.35)) * 0.14, 0.03 + 0.03 * i))
    if final:
        # the full sting: the rung's chord rung out under the note, warmer and longer
        chord = CLIMB_CHORDS[rung]
        for i, name in enumerate(chord):
            f = note(name)
            voice = bell(f, length, index=0.9) if style == "A" else mix((marimba(f, length) * 0.7, 0), (pluck(f, length * 0.7) * 0.3, 0))
            parts.append((voice * (0.5 / len(chord) * 2.2), 0.012 * i))
        parts.append((pad([note(n) for n in chord], length * 1.2, rng, brightness=2.0) * (0.22 + 0.03 * rung), 0.02))
        if rung >= 6:  # the boom under it, deeper for the top
            parts.append((thump(0.9 if rung == 6 else 1.3, 90, 32, 1.0), 0))
            parts.append((pad([note("C3"), note("G3"), note("C4")] if rung == 7 else [note("F2"), note("C3"), note("F3")], 1.8, rng, brightness=2.0) * 0.35, 0.05))
    return mix(*parts)


def climb_jump(style, rung, final=False):
    riser = climb_riser(style, rung, final)
    out = mix((riser, 0), (climb_hit(style, rung, final), CLIMB_LEAD), (climb_sting(style, rung, final), CLIMB_LEAD))
    out = lowpass(out, CLIMB_TOP, order=4)
    room = (0.22 + 0.02 * rung) if final else 0.12
    out = reverb(out, room, 0.9 + (0.03 * rung if final else 0), (0.8 + 0.12 * rung) if final else 0.4)
    return trim(lowpass(out, CLIMB_TOP + 600, order=2), -54)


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


# ------------------------------------------------------------------------------------------ the grand reveal
# Legendary and Mythic creatures get their own reveal (RouletteConfig.Grand; docs/GAME_DESIGN.md "Sound and effects").
# The build-up's length and ground pulses are read from RouletteConfig.luau (one source of truth), so the riser's
# heartbeat thumps land on the pulses. Everything here keeps the >6 kHz content soft, like the reveal bloom B.

def _grand_config():
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "replicated", "RouletteConfig.luau")
    text = open(path, encoding="utf-8").read()
    out = {}
    for kind in ("Legendary", "Mythic"):
        block = text[text.index("\t" + kind + " = {"):]
        block = block[: block.index("\n\t},")]
        build = float(re.search(r"BuildUp = ([\d.]+)", block).group(1))
        pulses = [float(x) for x in re.search(r"Pulses = \{([^}]*)\}", block).group(1).split(",") if x.strip()]
        out[kind] = {"BuildUp": build, "Pulses": pulses}
    return out


GRAND = _grand_config()
HIT_LEAD = 0.4  # seconds into a landing-hit file its boom lands (the reversed-cymbal swell before it): AudioConfig.Grand.HitLead


def moving_lowpass(sound, cutoffs, chunk=256):
    """A one-pole low-pass whose cutoff follows `cutoffs` (one value per sample), in chunks."""
    y, state = np.zeros(len(sound)), 0.0
    for start in range(0, len(sound), chunk):
        a = np.exp(-TAU * max(20.0, float(cutoffs[min(start, len(cutoffs) - 1)])) / RATE)
        seg = sound[start:start + chunk]
        filtered, zf = signal.lfilter([1 - a], [1, -a], seg, zi=[state * a])
        y[start:start + chunk], state = filtered, zf[0] / a if a else 0.0
    return y


def choir(freqs, seconds, rng, vowel=(700, 1150), rise=None, release=None):
    """A choir-like 'ahh': detuned saws with a little vibrato through two vowel formants."""
    t = t_axis(seconds)
    out = np.zeros(len(t))
    for f in freqs:
        for detune in (-0.005, 0.0, 0.006):
            vib = 1 + 0.004 * np.sin(TAU * 5.2 * t + rng.uniform(0, TAU))
            out += signal.sawtooth(TAU * np.cumsum(f * (1 + detune) * vib) / RATE)
    out /= 3 * len(freqs)
    voiced = band(out, vowel[0] * 0.8, vowel[0] * 1.25) + 0.6 * band(out, vowel[1] * 0.85, vowel[1] * 1.2) + 0.35 * lowpass(out, 550)
    env = attack(t, rise or seconds * 0.3) * np.clip((seconds - t) / (release or seconds * 0.35), 0, 1)
    return voiced * env


def supersaw(freq, seconds, rng, bright=5.0, attack_s=0.03, release=0.25):
    """A synth-brass stack: seven detuned saws, low-passed at `bright` times the note, opening a little as it starts."""
    t = t_axis(seconds)
    out = np.zeros(len(t))
    for detune in (-0.011, -0.007, -0.003, 0.0, 0.004, 0.008, 0.012):
        out += signal.sawtooth(TAU * freq * (1 + detune) * t + rng.uniform(0, TAU))
    cut = freq * bright * (0.6 + 0.4 * attack(t, 0.12))
    out = moving_lowpass(out / 7, np.minimum(cut, 6500))
    env = attack(t, attack_s) * np.clip((seconds - t) / release, 0, 1)
    return out * env


def timpani(freq, seconds=1.2, level=1.0):
    """A timpani-like thump: a tuned membrane (the pitch settling a little) and a soft mallet body."""
    t = t_axis(seconds)
    f = freq * (1 + 0.08 * decay(t, 0.08))
    tone = np.sin(TAU * np.cumsum(f) / RATE) * decay(t, seconds) + 0.45 * np.sin(TAU * np.cumsum(f * 1.5) / RATE) * decay(t, seconds * 0.5)
    rng = np.random.default_rng(int(freq))
    body = band(noise(rng, seconds), 60, 420) * decay(t, 0.12) * 0.8
    return level * (tone + body) * raised_attack(t, 0.003)


def harp(freq, seconds=0.9):
    """A plucked harp string: a few harmonics, the high ones dying first."""
    t = t_axis(seconds)
    out = sum((0.6 ** (k - 1)) * np.sin(TAU * freq * k * t) * decay(t, seconds / (1 + 0.8 * (k - 1))) for k in range(1, 5))
    return out * raised_attack(t, 0.002)


def reversed_cymbal(seconds):
    """A reversed-cymbal swell: bright noise rising (exponentially) into the hit, its top kept soft."""
    rng = np.random.default_rng(7777)
    t = t_axis(seconds)
    shimmer = lowpass(highpass(noise(rng, seconds), 1800, order=2), 6000, order=3)
    return shimmer * (t / seconds) ** 3


def grand_riser(kind):
    """The build-up: a swelling low drone, an orchestral-style swell, a choir 'ahh', heartbeat thumps on the ground
    pulses and a shimmer of icy bells growing on top; it peaks at the break (RouletteConfig.Grand[kind].BuildUp)."""
    g = GRAND[kind]
    mythic = kind == "Mythic"
    rng = np.random.default_rng(8100 + (50 if mythic else 0))
    length = g["BuildUp"]
    t = t_axis(length + 0.1)
    k = np.clip(t / length, 0, 1)
    root = note("C2")
    drone = (np.sin(TAU * root * t) + 0.6 * np.sin(TAU * root * 1.5 * t)
             + 0.5 * lowpass(signal.sawtooth(TAU * root * 2.003 * t), 280)) * (0.3 + 0.7 * k ** 1.4)
    chord = ["C3", "G3", "C4", "E4"] + (["B4", "D5"] if mythic else ["G4"])
    strings = np.zeros(len(t))
    for n in chord:
        for detune in (-0.004, 0.0, 0.005):
            strings += signal.sawtooth(TAU * note(n) * (1 + detune) * t + rng.uniform(0, TAU))
    strings = moving_lowpass(strings / (3 * len(chord)), 250 + 2600 * k ** 1.6) * (0.15 + 0.85 * k ** 2)
    voices = choir([note(n) for n in (["C4", "E4", "G4", "B4", "D5"] if mythic else ["C4", "E4", "G4"])], length + 0.1, rng,
                   rise=length * 0.85, release=0.12) * 0.9
    parts = [(drone * 0.7, 0), (strings * 0.9, 0), (voices, 0)]
    for i, at in enumerate(g["Pulses"]):  # the heartbeat on each ground pulse, stronger towards the break
        level = 0.55 + 0.45 * i / max(1, len(g["Pulses"]) - 1)
        parts.append((thump(0.32, 85, 38, level), at))
        parts.append((thump(0.25, 70, 34, level * 0.55), at + 0.16))
    bells = silence(length + 0.3)
    scale = ["C6", "E6", "G6", "B6", "D7"] if mythic else ["C6", "E6", "G6", "C7"]
    for i in range(34 if mythic else 24):
        at = length * (rng.uniform(0, 1) ** 0.45) * 0.97
        f = note(scale[rng.integers(len(scale))])
        bells = place(bells, bell(f, 0.5, index=0.9) * (0.08 + 0.3 * (at / length) ** 2), at)
    parts.append((lowpass(bells, 6500), 0))
    if mythic:  # an aurora shimmer: a slow rising glass glissando
        gl = t_axis(length)
        gliss = np.sin(TAU * np.cumsum(note("G5") * 2 ** (1.0 * gl / length)) / RATE) * (gl / length) ** 2 * 0.12
        parts.append((gliss, 0))
    out = mix(*parts)
    end = int((length + 0.05) * RATE)
    out = out[: end + int(0.05 * RATE)]
    out[-int(0.05 * RATE):] *= np.linspace(1, 0, int(0.05 * RATE))
    return reverb(lowpass(out, 7000), 0.18, 1.0, 0.3)


def grand_almost():
    """The near miss: a tiny falling 'almost' note (a soft glass ping sliding down a semitone)."""
    t = t_axis(0.45)
    f = note("E6") * 2 ** (-1.2 * np.clip(t / 0.22, 0, 1) / 12)
    tone = (np.sin(TAU * np.cumsum(f) / RATE) + 0.3 * np.sin(TAU * np.cumsum(f * 2.0) / RATE) * decay(t, 0.15)) * decay(t, 0.42)
    return trim(reverb(tone * raised_attack(t, 0.004), 0.15, 0.7, 0.4))


def grand_hit(style, kind):
    """The landing: a reversed-cymbal swell into a huge cinematic hit (HIT_LEAD s in): a deep boom and a sub drop, a
    timpani-like thump, a bright fanfare chord stab (A: brass; B: supersaw synth and choir) and a long sparkling tail."""
    mythic = kind == "Mythic"
    rng = np.random.default_rng(8300 + (5 if style == "B" else 0) + (50 if mythic else 0))
    st = t_axis(2.2)
    sub = np.sin(TAU * np.cumsum(66 * 2 ** (-1.3 * np.clip(st / 1.6, 0, 1))) / RATE) * decay(st, 2.0) * raised_attack(st, 0.004)
    chord = ["C3", "G3", "C4", "E4", "G4", "C5"] + (["D5", "E5"] if mythic else [])
    if style == "A":
        stab = mix(*[(brass(note(n), 1.3, rng) * 0.5, 0) for n in chord]) / 2.2
        stab = mix((stab, 0), *[(bell(note(n), 1.6, index=1.2) * 0.12, 0.01) for n in ("C6", "E6", "G6")])
    else:
        stab = mix(*[(supersaw(note(n), 1.4, rng, bright=4.0, attack_s=0.01, release=0.9) * 0.55, 0) for n in chord]) / 2.0
        stab = mix((stab, 0), (choir([note(n) for n in ("C4", "E4", "G4", "C5")], 1.8, rng, rise=0.05, release=1.2) * 0.8, 0))
    hit = mix((thump(1.6, 120, 28, 1.2), 0), (sub * 0.9, 0), (timpani(note("C2"), 1.4, 0.9), 0.0), (stab, 0.005),
              (lowpass(crunch(rng, 0.12, 300, 2500), 2500) * 0.5, 0))
    tail = sparkle(rng, 2.4 if mythic else 1.8, 40 if mythic else 26, 2800, 6800, 0.22)
    parts = [(reversed_cymbal(HIT_LEAD) * 0.55, 0), (hit, HIT_LEAD), (tail, HIT_LEAD + 0.1)]
    if mythic:  # a rainbow sweep: a glass glissando up over the stab
        g = t_axis(0.8)
        gliss = np.sin(TAU * np.cumsum(note("C5") * 2 ** (2 * g / 0.8)) / RATE) * decay(g, 0.9) * attack(g, 0.05) * 0.15
        parts.append((gliss, HIT_LEAD + 0.05))
    out = mix(*parts)
    return trim(reverb(lowpass(out, 7000, order=3), 0.4, 1.3, 2.4), -54)


def _transpose(name, semitones):
    return note(name) * 2 ** (semitones / 12)


FANFARE = [  # (start, note, length): da-da-da DAA, up the C major chord, through F and G, home on a big C
    (0.0, "G4", 0.14), (0.16, "C5", 0.14), (0.32, "E5", 0.14), (0.48, "G5", 0.55),
    (1.05, "F5", 0.14), (1.2, "A5", 0.14), (1.36, "C6", 0.5),
    (1.9, "B5", 0.14), (2.06, "D6", 0.14), (2.22, "G5", 0.25), (2.5, "C6", 1.9),
]
FANFARE_CHORDS = [(0.0, ["C3", "G3", "C4", "E4"], 1.0), (1.05, ["F3", "C4", "F4", "A4"], 0.8),
                  (1.9, ["G3", "D4", "G4", "B4"], 0.6), (2.5, ["C3", "G3", "C4", "E4", "G4", "C5"], 2.0)]


def grand_fanfare(style, kind):
    """The reveal fanfare: triumphant, icy and golden; bright brass (A) or synth brass and choir (B), bells, ending on a
    big major chord. The Mythic: a harp glissando into choir and shimmering chimes, then the tune again a whole step up."""
    mythic = kind == "Mythic"
    rng = np.random.default_rng(8500 + (5 if style == "B" else 0) + (50 if mythic else 0))
    lead = (lambda f, d: brass(f, d + 0.08, rng) * 0.55) if style == "A" else (lambda f, d: supersaw(f, d + 0.1, rng, bright=4.5, release=0.12) * 0.6)
    pad_of = (lambda fs, d: mix(*[(brass(f, d, rng) * 0.3, 0) for f in fs]) / 1.6) if style == "A" else \
        (lambda fs, d: mix((mix(*[(supersaw(f, d, rng, bright=2.5, attack_s=0.05, release=0.3) * 0.3, 0) for f in fs]) / 1.6, 0),
                           (choir(fs[1:], d, rng, rise=0.08, release=0.4) * 0.7, 0)))
    parts = []

    def phrase(at, shift, final_hold):
        for start, name, length in FANFARE:
            hold = final_hold if (start, name) == FANFARE[-1][:2] else length
            f = _transpose(name, shift)
            parts.append((lead(f, hold), at + start))
            parts.append((lead(f / 2, hold) * 0.45, at + start))
            parts.append((bell(f * 2, 0.5 + hold * 0.4, index=1.0) * 0.14, at + start))
        for start, names, length in FANFARE_CHORDS:
            last = names == FANFARE_CHORDS[-1][1]
            parts.append((pad_of([_transpose(n, shift) for n in names], final_hold + 0.4 if last else length), at + start))
            parts.append((timpani(_transpose("C2", shift) * (1.5 if start in (1.05,) else 1.0), 1.0, 0.6 if style == "A" else 0.35), at + start))
        end = at + 2.5
        if style == "A":  # a timpani roll into the last chord
            for i in range(10):
                parts.append((timpani(_transpose("G2", shift), 0.3, 0.12 + 0.03 * i), end - 0.4 + i * 0.04))
        else:
            parts.append((thump(1.0, 70, 30, 0.6), end))
        parts.append((choir([_transpose(n, shift) for n in ("C4", "E4", "G4", "C5")], final_hold + 0.6, rng, rise=0.15, release=0.8) * 0.8, end))
        parts.append((sparkle(rng, final_hold, 18, 2800, 6500, 0.16), end + 0.05))
        return end + final_hold

    if mythic:
        gliss = mix(*[(harp(_transpose(n, 0), 1.0) * 0.32, i * 0.035) for i, n in enumerate(
            ["C4", "D4", "E4", "G4", "A4", "C5", "D5", "E5", "G5", "A5", "C6", "D6", "E6"])])
        parts.append((gliss, 0))
        parts.append((choir([note(n) for n in ("C4", "G4", "E5")], 0.9, rng, rise=0.3, release=0.4) * 0.5, 0.25))
        first = 0.55
        # the tune's opening in C, then a whole step up (D) to the end
        for start, name, length in FANFARE[:4]:
            f = note(name)
            parts.append((lead(f, length), first + start))
            parts.append((lead(f / 2, length) * 0.45, first + start))
        for start, names, length in FANFARE_CHORDS[:1]:
            parts.append((pad_of([note(n) for n in names], length), first + start))
        parts.append((timpani(note("C2"), 1.0, 0.5), first))
        up = first + 1.1
        parts.append((mix(*[(bell(_transpose(n, 2), 0.5, index=1.2) * 0.2, i * 0.05) for i, n in enumerate(["C6", "E6", "G6", "C7"])]), up - 0.22))
        total = phrase(up, 2, 1.4)
        chimes = silence(1.6)
        for i in range(20):
            at = rng.uniform(0, 1.2)
            chimes = place(chimes, bell(_transpose(["C6", "E6", "G6", "D7", "C7"][rng.integers(5)], 2), 0.6, index=0.8) * 0.12, at)
        parts.append((lowpass(chimes, 6500), up + 2.5))
        parts = [(sound, at) for sound, at in parts]
    else:
        total = phrase(0.0, 0, 1.6)
    out = mix(*parts)
    return trim(reverb(lowpass(out, 6800, order=3), 0.32, 1.2, 1.2), -48)


def daily_stamp():
    """The daily calendar's checkmark stamping on (the roulette's soft family): the landing key press's round thud under
    a two-note glassy chime (G5, C6) and a few sparkles. About 0.7 s."""
    rng = np.random.default_rng(7100)
    thud = key_press("B", 1, land=True) * 0.9
    chime = mix((glass(note("G5"), 0.55, rng, bright=0.8) * 0.32, 0.03), (glass(note("C6"), 0.6, rng, bright=0.8) * 0.36, 0.1))
    shine = sparkle(rng, 0.45, 7, 3200, 7000, 0.16)
    out = mix((thud, 0), (chime, 0), (shine, 0.12))
    return trim(reverb(lowpass(out, 7500, order=3), 0.18, 0.7, 0.6), -48)


def daily_fanfare():
    """The daily calendar's big moment (days 6 and 7: an exclusive tool, Mythic Blocks): the grand reveal's fanfare,
    shorter: a brass pickup G4 C5 E5 into a held G5 over a C major chord, timpani, bells up an arpeggio, a choir and
    sparkles. About 2.6 s."""
    rng = np.random.default_rng(7200)
    parts = []
    for start, name, length in ((0.0, "G4", 0.13), (0.14, "C5", 0.13), (0.28, "E5", 0.13), (0.42, "G5", 1.3)):
        f = note(name)
        parts.append((brass(f, length + 0.08, rng) * 0.55, start))
        parts.append((brass(f / 2, length + 0.08, rng) * 0.25, start))
    parts.append((mix(*[(brass(note(n), 1.5, rng) * 0.28, 0) for n in ("C4", "E4", "G4", "C5")]) / 1.6, 0.42))
    parts.append((timpani(note("C2"), 1.0, 0.55), 0.0))
    parts.append((timpani(note("C2"), 1.2, 0.7), 0.42))
    parts.append((mix(*[(bell(note(n), 0.6, index=1.1) * 0.16, i * 0.06) for i, n in enumerate(["C6", "E6", "G6", "C7"])]), 0.45))
    parts.append((choir([note(n) for n in ("C4", "E4", "G4", "C5")], 1.7, rng, rise=0.15, release=0.7) * 0.6, 0.42))
    parts.append((sparkle(rng, 1.4, 14, 2800, 6500, 0.15), 0.5))
    out = mix(*parts)
    return trim(reverb(lowpass(out, 6800, order=3), 0.3, 1.0, 1.0), -48)


def voice_wyrm():
    """The Frost Wyrm: a deep icy roar (a growl gliding down through two formants, roughness, an icy breath and
    glassy shimmer on its tail)."""
    rng = np.random.default_rng(8700)
    t = t_axis(1.7)
    f = 95 + 40 * np.sin(np.pi * np.clip(t / 1.4, 0, 1)) - 25 * np.clip(t / 1.7, 0, 1)
    rough = 1 + 0.35 * np.sin(TAU * 31 * t) * (0.5 + 0.5 * np.sin(TAU * 7 * t))
    source = signal.sawtooth(TAU * np.cumsum(f) / RATE) * rough
    growl = band(source, 180, 520) + 0.8 * band(source, 700, 1400) + 0.6 * lowpass(source, 160)
    breath = band(noise(rng, 1.7), 900, 3800) * 0.25
    env = attack(t, 0.12) * np.clip((1.7 - t) / 0.6, 0, 1)
    shimmer = mix(*[(glass(rng.uniform(1800, 3600), 0.5, rng, bright=0.5) * 0.12, 0.3 + i * 0.1) for i in range(8)])
    out = mix(((growl + breath) * env, 0), (shimmer, 0), (thump(0.6, 90, 40, 0.5), 0.05))
    return trim(reverb(lowpass(out, 6000), 0.3, 1.1, 1.0))


def voice_phoenix():
    """The Blizzard Phoenix: a bright ringing cry (a bird-like FM call rising and falling, with a bell ring after)."""
    t = t_axis(1.3)
    f = 850 + 600 * np.sin(np.pi * np.clip(t / 0.55, 0, 1)) * (t < 0.55) + (1150 - 300 * np.clip((t - 0.55) / 0.7, 0, 1)) * (t >= 0.55)
    vib = 1 + 0.015 * np.sin(TAU * 9 * t)
    phase = TAU * np.cumsum(f * vib) / RATE
    cry = np.sin(phase + 1.2 * np.sin(phase * 2.0) * decay(t, 0.8)) * attack(t, 0.03) * np.clip((1.3 - t) / 0.4, 0, 1)
    ring = mix(*[(bell(note(n), 1.0, index=1.2) * 0.25, 0.55 + i * 0.06) for i, n in enumerate(["G5", "C6", "E6"])])
    out = mix((lowpass(cry, 5500) * 0.8, 0), (ring, 0))
    return trim(reverb(out, 0.32, 1.1, 1.0))


def voice_kitsune():
    """The Aurora Kitsune: an ethereal chime-howl (a soft sung 'oo' gliding up and back, with chimes around it)."""
    rng = np.random.default_rng(8800)
    t = t_axis(1.9)
    f = 440 * 2 ** ((7 * np.sin(np.pi * np.clip(t / 1.5, 0, 1))) / 12)
    vib = 1 + 0.01 * np.sin(TAU * 5.5 * t) * attack(t, 0.4)
    src = signal.sawtooth(TAU * np.cumsum(f * vib) / RATE)
    howl = band(src, 280, 520) + 0.5 * band(src, 700, 1000) + 0.6 * np.sin(TAU * np.cumsum(f * vib) / RATE)
    howl *= attack(t, 0.25) * np.clip((1.9 - t) / 0.6, 0, 1)
    chimes = mix(*[(bell(note(n), 0.9, index=0.8) * 0.18, 0.1 + i * 0.16) for i, n in enumerate(["E6", "G6", "B6", "D7", "G6", "E7"])])
    out = mix((howl * 0.5, 0), (lowpass(chimes, 6500), 0), (choir([note("E4"), note("B4")], 1.6, rng, vowel=(400, 900)) * 0.25, 0.1))
    return trim(reverb(out, 0.4, 1.2, 1.2))


TITAN_SLAM_AT = 1.0  # seconds into the Titan's voice its fists hit the ground (PetMotion's flourish slam)


def voice_titan():
    """The Glacier Titan: a rumbling grind of ice (a low growl and grinding crackle) and a boom with its fist slam."""
    rng = np.random.default_rng(8900)
    t = t_axis(2.2)
    grind = lowpass(noise(rng, 2.2), 260, order=3) * (1 + 0.6 * np.sin(TAU * 9 * t)) * attack(t, 0.2) * np.clip((TITAN_SLAM_AT + 0.1 - t) / 0.2, 0, 1)
    f = 55 + 10 * np.sin(TAU * 0.7 * t)
    growl = band(signal.sawtooth(TAU * np.cumsum(f) / RATE), 90, 420) * attack(t, 0.3) * np.clip((TITAN_SLAM_AT + 0.05 - t) / 0.3, 0, 1)
    crack = crackle(rng, TITAN_SLAM_AT, 40, 600, 3000, 0.5)
    slam = mix((thump(1.1, 100, 28, 1.3), 0), (lowpass(crunch(rng, 0.2, 300, 2800), 2800) * 0.9, 0),
               (band(noise(rng, 0.6), 150, 1200) * decay(t_axis(0.6), 0.4) * 0.6, 0))
    out = mix((grind * 0.9, 0), (growl * 0.8, 0), (crack, 0.05), (slam, TITAN_SLAM_AT))
    return trim(reverb(lowpass(out, 6000), 0.3, 1.2, 1.2))


# ------------------------------------------------------------------------------------- swings (SWING_SPEC section 13)
# The layers of a swing's contact, per tool family: the whoosh (at the strike's start, soft and airy), the impact (the
# thock and a short crunch, at contact, never pitched by the streak), the family's marimba note (its do: the Rhythm
# Streak plays it at 2^(semitones/12), and the Crescendo's chord is that note at a voicing's semitones), the low-mid body
# thump (heavier tools), the tiny-bell sparkle (just after) and the final blow's finisher; the Crescendo's bloom and the
# big one's shimmer (section 14). Every tonal part is tuned to C (do). 32 files: the game varies them with pitch,
# volume and a bag that never repeats the last ones.

SWING_FAMILIES = ("Pick", "Hammer", "Axe", "Sword", "Spear")


def swell(t, peak_at, length):
    """Rises to 1 at peak_at, then falls to 0 at length (a whoosh: loudest at the contact)."""
    rise = np.clip(t / peak_at, 0, 1) ** 2
    fall = np.clip((length - t) / max(length - peak_at, 1e-3), 0, 1) ** 1.5
    return np.where(t < peak_at, rise, fall)


# family: seconds, loudest at, the band's centre from, to, its q, a low "whoom" (level), a ring (note, level)
WHOOSHES = {
    "Pick": (0.10, 0.032, 900, 2800, 2.2, 0.0, None),  # a short airy swish
    "Hammer": (0.19, 0.045, 260, 950, 1.6, 0.55, None),  # low and slow: "whoom"
    "Axe": (0.13, 0.036, 520, 2000, 2.0, 0.2, None),  # a chopping swish
    "Sword": (0.12, 0.032, 1800, 5400, 3.5, 0.0, ("C7", 0.1)),  # thin and bright, with a ring
    "Spear": (0.07, 0.024, 1300, 3800, 3.0, 0.0, None),  # a short dart
}


def whoosh(family):
    seconds, peak, f_from, f_to, q, whoom, ring = WHOOSHES[family]
    rng = np.random.default_rng(4000 + SWING_FAMILIES.index(family))
    t = t_axis(seconds)
    env = swell(t, peak, seconds)
    out = sweep_band(rng, seconds, f_from, f_to, q) * env
    if whoom:
        freq = 65 + 55 * np.clip(t / seconds, 0, 1)
        out = out + whoom * 0.3 * np.sin(TAU * np.cumsum(freq) / RATE) * env
    if ring:
        out = place(out, glass(note(ring[0]), 0.16, rng, partials=(1.0, 2.0, 3.01), bright=0.4) * ring[1], peak * 0.7)
    return trim(out)


# --- style A (chosen 2026-12-10 from store-assets/visual-review/swings-preview/sound-palette/): every layer is made from
# tones (damped resonances, glides, tiny bell pings), never from noise, so nothing rasps in 3-6 kHz. Each family has its
# own timbre inside the style (SWING_LOOK). Any layer can be a recording instead (recorded(): a WAV dropped into
# store-assets/audio/recordings/<layer>/; see the README there): the generator then loads it in place of its synthesis.

RECORDINGS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "store-assets", "audio", "recordings")


def recorded(layer, variant, seconds, low=None, high=None, like=None):
    """A recording of `layer` (store-assets/audio/recordings/<layer>/*.wav, taken in name order, the variant-th one,
    cycling), made to fit: mono, 44.1 kHz, its silent head cut, at most `seconds` long with a short fade, band-limited
    to low..high Hz, at the level of `like` (the synthesised layer it replaces). None if there's no recording."""
    folder = os.path.join(RECORDINGS, layer)
    if not os.path.isdir(folder):
        return None
    files = sorted(f for f in os.listdir(folder) if f.lower().endswith(".wav"))
    if not files:
        return None
    data, rate = soundfile.read(os.path.join(folder, files[(variant - 1) % len(files)]), always_2d=True)
    sound = data.mean(axis=1)
    if rate != RATE:
        sound = signal.resample_poly(sound, RATE, rate)
    loud = np.nonzero(np.abs(sound) > np.abs(sound).max() * 0.05)[0]
    sound = sound[max(0, loud[0] - int(0.002 * RATE)):] if len(loud) else sound
    sound = sound[: int(seconds * RATE)]
    if low:
        sound = highpass(sound, low)
    if high:
        sound = lowpass(sound, high)
    sound = fade_out(sound, 0.012)
    if like is not None and np.abs(sound).max() > 0:
        sound = sound * (np.sqrt(np.mean(like ** 2)) / max(np.sqrt(np.mean(sound ** 2)), 1e-9))
    return sound


def struck(freq, tau, amp=1.0, seconds=None, glide=0.0, glide_tau=0.01, attack_s=0.0008, at=0.0):
    """One resonance of a struck object: a damped sine starting `glide` x higher and settling over glide_tau, with a
    soft rounded onset (no click from a hard edge)."""
    seconds = seconds or min(tau * 7, 2.0)
    t = t_axis(seconds)
    f = freq * (1 + glide * np.exp(-t / glide_tau))
    out = amp * np.exp(-t / tau) * np.sin(TAU * np.cumsum(f) / RATE)
    if attack_s > 0:
        out *= np.clip(t / attack_s, 0, 1) ** 2
    return np.concatenate([np.zeros(int(at * RATE)), out]) if at > 0 else out


def summed(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def hard_cut(sound, seconds, fade=0.006):
    n = min(len(sound), int(seconds * RATE))
    sound = sound[:n].copy()
    f = min(int(fade * RATE), n)
    sound[n - f:] *= np.linspace(1, 0, f) ** 2
    return sound


def grains(rng, count, window, low, high, tau_low, tau_high, decay):
    """A crunch of tiny damped resonances (each a 'tick' of something brittle): tonal grains, no noise."""
    parts = []
    for _ in range(count):
        at = rng.uniform(0, window) ** 1.3 / window ** 0.3  # bunched towards the start
        parts.append(struck(rng.uniform(low, high), rng.uniform(tau_low, tau_high), amp=np.exp(-at / decay) * rng.uniform(0.5, 1.0),
                            seconds=0.03, attack_s=0.0002, at=at))
    return summed(*parts)


# Each family's timbre inside style A.
#  thock: [(freq, tau, amp, glide, glide_tau)] modes (the body first), click (freq, tau, amp), cut (s)
#  crunch: (grains, window s, low Hz, high Hz, tau low, tau high, decay, level dB, lowpass Hz)
#  note: the marimba's do (C), its decay, the 4th partial's level, the mallet's thump, the length (s)
#  ring: a hint of glassy ring on C (freq, tau, amp) or None
SWING_LOOK = {
    "Pick": dict(  # bright, as in the palette
        thock=[(300, 0.026, 1.0, 0.4, 0.010), (810, 0.011, 0.45, 0.2, 0.006)], click=(1750, 0.0016, 0.35), cut=0.13,
        crunch=(8, 0.045, 1300, 2800, 0.0010, 0.0024, 0.020, -9, 3200),
        note=("C5", 0.22, 0.22, 0.12, 0.6), ring=None),
    "Hammer": dict(  # a deeper, woodier thock, a lower marimba
        thock=[(185, 0.040, 1.0, 0.35, 0.012), (470, 0.018, 0.55, 0.15, 0.008), (1050, 0.006, 0.22, 0.0, 0.01)], click=(1150, 0.0020, 0.28), cut=0.15,
        crunch=(10, 0.060, 900, 2200, 0.0014, 0.0030, 0.026, -10, 2600),
        note=("C4", 0.32, 0.15, 0.10, 0.8), ring=None),
    "Axe": dict(  # a solid woody chop
        thock=[(235, 0.030, 1.0, 0.3, 0.010), (610, 0.014, 0.6, 0.15, 0.006), (1350, 0.005, 0.3, 0.0, 0.01)], click=(1500, 0.0016, 0.32), cut=0.13,
        crunch=(8, 0.050, 1100, 2500, 0.0012, 0.0026, 0.022, -9, 3000),
        note=("C5", 0.24, 0.12, 0.10, 0.6), ring=None),
    "Sword": dict(  # a glassier thock with a hint of ring
        thock=[(330, 0.022, 1.0, 0.35, 0.008), (920, 0.010, 0.42, 0.15, 0.005)], click=(2000, 0.0012, 0.3), cut=0.13,
        crunch=(6, 0.035, 1500, 3000, 0.0009, 0.0020, 0.016, -11, 3400),
        note=("C6", 0.30, 0.18, 0.06, 0.6), ring=(note("C7"), 0.07, 0.16)),
    "Spear": dict(  # a short, tight tick-thock
        thock=[(360, 0.017, 1.0, 0.3, 0.006), (1000, 0.008, 0.4, 0.1, 0.004)], click=(2100, 0.0011, 0.38), cut=0.09,
        crunch=(5, 0.030, 1400, 2800, 0.0008, 0.0018, 0.014, -11, 3200),
        note=("C5", 0.15, 0.25, 0.10, 0.45), ring=None),
}
VARIANT_SHIFT = (1.0, 0.95, 1.05)  # each impact variant's modes a little apart, its crunch from its own seed


def swing_thock(family, variant):
    look = SWING_LOOK[family]
    k = VARIANT_SHIFT[variant - 1]
    modes = [struck(f * k, tau * (1.0 + 0.08 * (variant - 2)), amp, glide=glide, glide_tau=gtau, attack_s=0.0012 if i == 0 else 0.0008)
             for i, (f, tau, amp, glide, gtau) in enumerate(look["thock"])]
    cf, ctau, camp = look["click"]
    modes.append(struck(cf * k, ctau, camp, attack_s=0.0003))
    if look["ring"]:
        rf, rtau, ramp = look["ring"]
        modes.append(struck(rf, rtau, ramp, attack_s=0.0006))  # (the ring stays on C: no variant shift)
    synth = hard_cut(summed(*modes), look["cut"])
    found = recorded("thock_" + family.lower(), variant, look["cut"], low=80, high=4000, like=synth)
    return synth if found is None else found


def swing_crunch(family, variant):
    count, window, low, high, tl, th, decay, _, lp = SWING_LOOK[family]["crunch"]
    rng = np.random.default_rng(4100 + 10 * SWING_FAMILIES.index(family) + variant)
    synth = hard_cut(lowpass(grains(rng, count, window, low, high, tl, th, decay), lp), 0.09)
    found = recorded("crunch", variant + 3 * SWING_FAMILIES.index(family), 0.09, low=300, high=lp, like=synth)
    return synth if found is None else found


def swing_impact(family, variant):
    """The hit at contact (never pitched by the streak): the family's thock and its short hard-candy crunch."""
    level = 10 ** (SWING_LOOK[family]["crunch"][7] / 20)
    return summed(swing_thock(family, variant), swing_crunch(family, variant) * level)


def swing_note(family):
    """The family's marimba do: the bar's fundamental, its 4th partial and the mallet's soft thump. The streak plays it
    at 2^(semitones/12)."""
    name, tau, fourth, mallet, length = SWING_LOOK[family]["note"]
    f = note(name)
    synth = hard_cut(summed(struck(f, tau, 1.0, seconds=length, attack_s=0.0015),
                            struck(4 * f, tau * 0.22, fourth, seconds=length, attack_s=0.0008),
                            struck(f * 0.5, 0.03, mallet, attack_s=0.002)), length, fade=0.05)
    found = recorded("note_" + family.lower(), 1, length, like=synth)
    return synth if found is None else found


def swing_body():
    """The heavier tiers' body: a soft low-mid thud (180 -> 120 Hz) with its 2nd and 3rd harmonics, so a phone speaker
    still hears it (not sub-bass)."""
    synth = hard_cut(summed(struck(120, 0.05, 1.0, glide=0.5, glide_tau=0.02, attack_s=0.002),
                            struck(240, 0.035, 0.45, glide=0.5, glide_tau=0.02, attack_s=0.002),
                            struck(360, 0.02, 0.15, glide=0.5, glide_tau=0.02, attack_s=0.002)), 0.15)
    found = recorded("thump", 1, 0.15, low=60, high=1200, like=synth)
    return synth if found is None else found


SPARKLE_NOTES = ("C7", "D7", "E7", "G7", "A7")  # C major's pentatonic: a sparkle sits in any note of the scale


def bell_pings(rng, count, spread, tau_low, tau_high, start=0.0, notes=SPARKLE_NOTES, octave_down=True):
    parts = []
    for i in range(count):
        at = start + rng.uniform(0, spread) * (i + 1) / count
        f = note(notes[rng.integers(len(notes))]) * (rng.choice((1.0, 1.0, 0.5)) if octave_down else 1.0)
        parts.append(struck(f, rng.uniform(tau_low, tau_high), amp=0.8 ** i, attack_s=0.0015, at=at))
    return summed(*parts)


def swing_sparkle(variant):
    """A quiet tiny-bell sparkle just after the hit (in place of the old noisy crackle): 2-3 pings, gone in ~0.1 s."""
    rng = np.random.default_rng(4300 + variant)
    synth = hard_cut(bell_pings(rng, 2 + variant % 2, 0.04, 0.02, 0.04), 0.3, fade=0.04)
    found = recorded("sparkle", variant, 0.3, low=1500, like=synth)
    return synth if found is None else found


def finisher_whoosh():
    """The final blow's swing: longer and deeper than any family's."""
    rng = np.random.default_rng(4400)
    seconds, peak = 0.3, 0.12
    t = t_axis(seconds)
    env = swell(t, peak, seconds)
    freq = 55 + 70 * np.clip(t / seconds, 0, 1)
    out = sweep_band(rng, seconds, 300, 2300, 1.8) * env + 0.25 * np.sin(TAU * np.cumsum(freq) / RATE) * env
    return trim(out)


def finisher_impact():
    """The final blow: a big low thock, a longer crunch, a thump and a cascade of tiny bells (no noise), before the
    shatter and the jingle."""
    rng = np.random.default_rng(4401)
    thock = summed(struck(170, 0.06, 1.0, glide=0.45, glide_tau=0.014, attack_s=0.0015),
                   struck(430, 0.025, 0.6, glide=0.2, glide_tau=0.008), struck(980, 0.008, 0.3), struck(1400, 0.002, 0.3, attack_s=0.0003))
    crunch = lowpass(grains(rng, 16, 0.09, 1000, 2600, 0.0012, 0.003, 0.04), 3000) * 0.45
    boom = summed(struck(95, 0.12, 0.8, glide=0.6, glide_tau=0.03, attack_s=0.003), struck(190, 0.07, 0.35, glide=0.6, glide_tau=0.03))
    bells = bell_pings(rng, 12, 0.35, 0.05, 0.12, start=0.02, notes=("C6", "E6", "G6", "C7", "E7", "G7"), octave_down=False) * 0.22
    out = summed(thock, crunch, boom, bells)
    return trim(reverb(out, 0.12, 0.9, 0.5))


def crescendo_bloom():
    """Under the Crescendo's chord: a soft swell of C major (a warm low pad of do and sol) and a rising cascade of tiny
    bells from C6 to C8. On C: the chord always resolves to do."""
    rng = np.random.default_rng(4800)
    t = t_axis(1.1)
    swell_env = np.clip(t / 0.06, 0, 1) * np.exp(-t / 0.45)
    pad_tone = sum(a * np.sin(TAU * note(n) * t) for n, a in (("C4", 0.5), ("G4", 0.35), ("C5", 0.3), ("E5", 0.15))) * swell_env * 0.5
    rising = ("C6", "E6", "G6", "C7", "E7", "G7", "C8")
    bells = summed(*[struck(note(n), 0.12, 0.5 * 0.9 ** i, attack_s=0.0015, at=0.02 + 0.035 * i) for i, n in enumerate(rising)])
    out = summed(pad_tone, bells * 0.6, bell_pings(rng, 6, 0.4, 0.06, 0.12, start=0.1, notes=("C7", "E7", "G7"), octave_down=False) * 0.25)
    return trim(reverb(out, 0.2, 1.0, 0.8))


def crescendo_shimmer():
    """The big Crescendo's extra shimmer (every 4th in a row): a longer, brighter shower of tiny bells and a high glint
    of C and G, under the bloom."""
    rng = np.random.default_rng(4900)
    shower = bell_pings(rng, 22, 0.9, 0.06, 0.16, start=0.03, notes=("C6", "G6", "C7", "E7", "G7", "A7"), octave_down=False)
    t = t_axis(1.2)
    glint = (np.sin(TAU * note("C7") * t) * 0.3 + np.sin(TAU * note("G6") * t) * 0.3) * np.clip(t / 0.15, 0, 1) * np.exp(-t / 0.5) * 0.4
    return trim(reverb(summed(shower * 0.5, glint), 0.25, 1.1, 0.9))


# ------------------------------------------------------------------------------------------------ building attacks
# Each building's hit on the ice (BuildingAttacks; AttackConfig). Style A like the swing: rounded struck resonances and
# low-passed grains, nothing rasping at 3-6 kHz (every part low-passed or a pure tone under 2.5 kHz), short, so a busy
# plot is a cozy machine hum. Mixed far under your taps by AttackConfig's levels. Unpitched (short inharmonic thocks,
# grains, glides), except the Tuned ones (AttackConfig: the chisels, the lamp and the mirror), whose tones are C major's
# notes only and which only ever play at speeds that keep them in C major (AttackConfig.Rules.Sound.TunedSpeed).

def soft_env(t, rise, fall):
    """A soft rise over `rise` seconds and an exponential fall."""
    return np.clip(t / rise, 0, 1) ** 2 * np.exp(-np.maximum(t - rise, 0) / fall)


def attack_pick():
    """The Ice Pick Post's peck: a small woody-metal 'tock' and a tiny crisp crunch."""
    rng = np.random.default_rng(5100)
    tock = summed(struck(430, 0.018, 1.0, glide=0.35, glide_tau=0.006, attack_s=0.001),
                  struck(1180, 0.007, 0.35, glide=0.1, glide_tau=0.004), struck(1650, 0.0015, 0.25, attack_s=0.0003))
    crunch = lowpass(grains(rng, 6, 0.035, 900, 2100, 0.0008, 0.0018, 0.016), 2400) * 0.3
    return hard_cut(summed(tock, crunch), 0.13)


def attack_lamp():
    """The Heat Lamp's warm pulse (Tuned: C4 and G4): a soft swell of warmth, a few quiet crackles of melting and a
    round drip at the end."""
    rng = np.random.default_rng(5200)
    t = t_axis(0.55)
    env = soft_env(t, 0.07, 0.16)
    hum = (np.sin(TAU * note("C4") * t) * 0.6 + np.sin(TAU * note("G4") * t) * 0.35 + np.sin(TAU * note("C5") * t) * 0.12) * env
    crackle = lowpass(grains(rng, 7, 0.25, 700, 1700, 0.0008, 0.0016, 0.2), 2000) * 0.22
    drip = np.concatenate([np.zeros(int(0.24 * RATE)), soft_pop(520, 1040, 0.08, 0.35)])
    return hard_cut(summed(hum, np.concatenate([np.zeros(int(0.04 * RATE)), crackle]), drip), 0.55, fade=0.05)


def attack_chisel():
    """The Chisel Mill's chisel (Tuned: C5 with its 4th partial, C7): a short marimba-like 'tink' and a woody tock."""
    rng = np.random.default_rng(5300)
    f = note("C5")
    tink = summed(struck(f, 0.07, 0.7, attack_s=0.0015), struck(4 * f, 0.012, 0.18, attack_s=0.0008))
    tock = summed(struck(note("G4"), 0.012, 0.8, glide=0.3, glide_tau=0.005, attack_s=0.001), struck(note("C6"), 0.005, 0.3))
    crunch = lowpass(grains(rng, 5, 0.03, 900, 2000, 0.0008, 0.0016, 0.014), 2300) * 0.25
    return hard_cut(summed(tink, tock, crunch), 0.22, fade=0.03)


def attack_drill():
    """The Ice Drill's grind: a dense run of low brittle grains (a soft 'brrrr', no hiss) over a low rumble."""
    rng = np.random.default_rng(5400)
    seconds = 0.38
    run = []
    at = 0.0
    while at < seconds - 0.02:
        level = np.sin(np.pi * at / seconds) ** 0.7
        run.append(struck(rng.uniform(350, 1300), rng.uniform(0.0015, 0.0035), amp=level * rng.uniform(0.6, 1.0), seconds=0.03,
                          attack_s=0.0004, at=at))
        at += rng.uniform(0.010, 0.016)
    grind = lowpass(summed(*run), 1900)
    t = t_axis(seconds)
    rumble = np.sin(TAU * np.cumsum(95 + 15 * np.sin(TAU * 31 * t)) / RATE) * np.sin(np.pi * np.clip(t / seconds, 0, 1)) * 0.35
    return hard_cut(summed(grind * 0.8, rumble), seconds, fade=0.04)


def attack_crane():
    """The Wrecking Crane's slam: a big round 'thunk' and a longer muffled crunch of ice (its low thump is AttackThump)."""
    rng = np.random.default_rng(5500)
    thunk = summed(struck(150, 0.07, 1.0, glide=0.45, glide_tau=0.012, attack_s=0.0015), struck(370, 0.03, 0.55, glide=0.2, glide_tau=0.008),
                   struck(820, 0.01, 0.25), struck(1300, 0.002, 0.2, attack_s=0.0003))
    crunch = lowpass(grains(rng, 16, 0.09, 700, 2000, 0.0012, 0.003, 0.045), 2200) * 0.45
    return hard_cut(reverb(summed(thunk, crunch), 0.08, 0.8, 0.3), 0.4, fade=0.05)


def attack_flame():
    """The Flamethrower Turret's blast: a soft low 'whoomph' of air and flame (band noise under 1.6 kHz) and a few
    warm crackles."""
    rng = np.random.default_rng(5600)
    seconds = 0.5
    t = t_axis(seconds)
    env = soft_env(t, 0.05, 0.14)
    whoomph = lowpass(sweep_band(rng, seconds, 260, 700, 1.4), 1500) * env
    body = np.sin(TAU * np.cumsum(120 - 40 * np.clip(t / 0.2, 0, 1)) / RATE) * soft_env(t, 0.02, 0.08) * 0.5
    crackle = lowpass(grains(rng, 8, 0.3, 600, 1500, 0.0008, 0.0016, 0.25), 1800) * 0.25
    return hard_cut(summed(whoomph * 1.6, body, np.concatenate([np.zeros(int(0.06 * RATE)), crackle])), seconds, fade=0.06)


def attack_flame_hit():
    """The Flamethrower Turret's stream splashing on the ice (the pilot of the weighty attacks: its whoomph,
    AttackFlamethrowerTurret, plays as it fires): a soft 'fwump' as the fire lands, a short steam hiss falling away
    (band noise under 2.8 kHz) and a few warm crackles."""
    rng = np.random.default_rng(5650)
    seconds = 0.42
    t = t_axis(seconds)
    fwump = lowpass(sweep_band(rng, seconds, 420, 220, 1.6), 900) * soft_env(t, 0.006, 0.06) * 1.3
    hiss = lowpass(band(noise(rng, seconds), 1100, 2600), 2800) * soft_env(t, 0.012, 0.16) * 0.42
    crackle = lowpass(grains(rng, 6, 0.22, 700, 1700, 0.0007, 0.0014, 0.16), 2000) * 0.22
    return hard_cut(summed(fwump, hiss, np.concatenate([np.zeros(int(0.03 * RATE)), crackle])), seconds, fade=0.07)


def attack_lava():
    """The Lava Pump's splash: a deep round 'bloop', a soft splatter and a short low steam hiss (all under 2 kHz)."""
    rng = np.random.default_rng(5700)
    bloop = soft_pop(170, 360, 0.14, 1.0)
    splat = lowpass(grains(rng, 12, 0.08, 500, 1500, 0.0012, 0.0028, 0.05), 1900) * 0.5
    t = t_axis(0.4)
    steam = lowpass(band(noise(rng, 0.4), 700, 1800), 2000) * soft_env(t, 0.05, 0.12) * 0.22
    return hard_cut(summed(bloop, np.concatenate([np.zeros(int(0.03 * RATE)), splat]), np.concatenate([np.zeros(int(0.06 * RATE)), steam])),
                    0.48, fade=0.06)


def attack_mirror():
    """The Sun Mirror Tower's focused beam (Tuned): a soft glassy 'shing' of C4, G4 and C5 and a few tiny bells of C
    major's pentatonic, no higher than A6."""
    rng = np.random.default_rng(5800)
    t = t_axis(0.7)
    env = soft_env(t, 0.035, 0.22)
    chord = (np.sin(TAU * note("C4") * t) * 0.45 + np.sin(TAU * note("G4") * t) * 0.35 + np.sin(TAU * note("C5") * t) * 0.3) * env
    pings = bell_pings(rng, 4, 0.18, 0.05, 0.1, start=0.02, notes=("C6", "D6", "E6", "G6", "A6"), octave_down=True) * 0.2
    return hard_cut(reverb(summed(chord, pings), 0.12, 0.9, 0.5), 0.7, fade=0.08)


def attack_drill_erupt():
    """The Ice Drill's eruption (the rollout: the bit bursts up under the block with a spray of ice): a deep round
    'thunk' from below, a dense burst of brittle crunch thrown up, then the grind as it bores on (a soft 'brrr' over a
    low rumble), everything under 2 kHz."""
    rng = np.random.default_rng(5450)
    thunk = summed(struck(120, 0.06, 1.0, glide=0.5, glide_tau=0.012, attack_s=0.0015), struck(300, 0.025, 0.5, glide=0.25, glide_tau=0.008),
                   struck(700, 0.008, 0.25))
    burst = lowpass(grains(rng, 20, 0.07, 600, 1900, 0.001, 0.0025, 0.035), 2100) * 0.6
    grind = np.concatenate([np.zeros(int(0.06 * RATE)), attack_drill()[: int(0.34 * RATE)] * 0.55])
    return hard_cut(reverb(summed(thunk, burst, grind), 0.06, 0.7, 0.25), 0.5, fade=0.06)


# The whooshes (the rollout): each building's lead-in, played as the move that carries its strike starts
# (AttackMotion.Timeline's Whoosh) and shaped to reach its impact at the contact (the lead below, at the attack's own
# speed); quieter than the impact (AttackConfig WhooshDb). Style A: low-passed air and soft struck tones, nothing above
# 2.5 kHz; the Tuned ones (the lamp, the chisels, the mirror) use C major's notes only.

def attack_whoosh_pick():
    """The Ice Pick Post's arm shooting out (0.10 s before contact): its pins clacking open, quicker and quicker (tiny
    woody clicks), over a short soft swish that peaks at the bite."""
    rng = np.random.default_rng(5150)
    lead = 0.1
    clicks = summed(*[struck(rng.uniform(560, 820), rng.uniform(0.0018, 0.003), amp=0.5 + 0.1 * i, seconds=0.02, attack_s=0.0004, at=at)
                      for i, at in enumerate((0.0, 0.03, 0.052, 0.07, 0.084))])
    t = t_axis(0.16)
    swish = lowpass(sweep_band(rng, 0.16, 500, 1400, 1.6)[: len(t)], 1800) * swell(t, lead, 0.16) * 0.6
    return hard_cut(summed(lowpass(clicks, 1900) * 0.7, swish), 0.16, fade=0.03)


def attack_whoosh_lamp():
    """The Heat Lamp heating up and sending its pulse (Tuned: C4, G4, C5; 0.42 s before contact): a warm hum swelling
    as the head glows hotter, a soft low 'vwoom' of air as the heat leaves, gone into the melt."""
    rng = np.random.default_rng(5250)
    seconds, lead = 0.5, 0.42
    t = t_axis(seconds)
    rise = np.clip(t / 0.3, 0, 1) ** 2 * np.clip((seconds - t) / 0.12, 0, 1)
    hum = (np.sin(TAU * note("C4") * t) * 0.55 + np.sin(TAU * note("G4") * t) * 0.3 + np.sin(TAU * note("C5") * t) * 0.1) * rise
    air = lowpass(sweep_band(rng, seconds, 260, 900, 1.4)[: len(t)], 1100) * swell(t, lead - 0.04, seconds) * 0.7
    return hard_cut(summed(hum * 0.8, air), seconds, fade=0.05)


def attack_whoosh_chisel():
    """The Chisel Mill's wheel spinning up and throwing its chisels (Tuned; 0.26 s from the first throw to its stab): a
    rising wooden whirr and a soft 'fft' for each of the three chisels leaving, 0.1 s apart."""
    rng = np.random.default_rng(5350)
    seconds = 0.46
    t = t_axis(seconds)
    rate = 22 + 26 * np.clip(t / 0.3, 0, 1)
    whirr = lowpass(noise(rng, seconds)[: len(t)], 700) * (0.55 + 0.45 * np.sin(TAU * np.cumsum(rate) / RATE)) * np.clip(t / 0.08, 0, 1)
    whirr *= np.clip((seconds - t) / 0.18, 0, 1) * 0.8
    flicks = summed(*[np.concatenate([np.zeros(int(at * RATE)), lowpass(sweep_band(rng, 0.09, 800, 1500, 2.0), 1900)
                                     * swell(t_axis(0.09), 0.035, 0.09) * 0.55])
                      for at in (0.0, 0.1, 0.2)])
    return hard_cut(summed(whirr, flicks), seconds, fade=0.05)


def attack_whoosh_drill():
    """The Ice Drill plunging and racing under the snow (0.58 s from the plunge to the eruption): a soft 'thoomp' as
    the bit feeds into the ground, then a low gritty rumble that runs towards the block and swells into the burst."""
    rng = np.random.default_rng(5450)
    seconds, lead = 0.62, 0.58
    t = t_axis(seconds)
    thoomp = summed(struck(110, 0.05, 0.9, glide=0.4, glide_tau=0.015, attack_s=0.003),
                    lowpass(grains(rng, 8, 0.05, 400, 1100, 0.0012, 0.0025, 0.03), 1300) * 0.4)
    run_level = np.clip((t - 0.18) / (lead - 0.18), 0, 1) ** 1.5 * np.clip((seconds - t) / 0.05, 0, 1)
    rumble = lowpass(noise(rng, seconds)[: len(t)], 220, order=3) * (1 + 0.5 * np.sin(TAU * 17 * t)) * run_level * 2.2
    grit = []
    at = 0.2
    while at < lead:
        grit.append(struck(rng.uniform(220, 650), rng.uniform(0.002, 0.004), amp=0.35 * ((at - 0.18) / (lead - 0.18)) ** 1.2,
                           seconds=0.03, attack_s=0.0006, at=at))
        at += rng.uniform(0.012, 0.022)
    return hard_cut(summed(thoomp, rumble, lowpass(summed(*grit), 1200)), seconds, fade=0.04)


def attack_whoosh_pump():
    """The Lava Pump's stroke launching its blob (0.42 s of flight): a low pneumatic 'chuff', a thick bubbly 'gloop' as
    the lava leaves, and a soft low rush of its flight."""
    rng = np.random.default_rng(5750)
    seconds, lead = 0.48, 0.42
    t = t_axis(seconds)
    chuff = summed(soft_pop(150, 90, 0.1, 0.9), lowpass(band(noise(rng, 0.07), 200, 700), 800) * soft_env(t_axis(0.07), 0.004, 0.02) * 0.6)
    gloop = np.concatenate([np.zeros(int(0.03 * RATE)), soft_pop(210, 430, 0.12, 0.6)])
    rush = lowpass(sweep_band(rng, seconds, 300, 650, 1.4)[: len(t)], 1000) * swell(t, lead * 0.7, seconds) * 0.55
    return hard_cut(summed(chuff, gloop, rush), seconds, fade=0.05)


def attack_whoosh_mirror():
    """The Sun Mirror Tower charging (Tuned: C major only; 0.39 s from the charge to the beam on the block): soft glassy
    notes climbing C5, E5, G5, C6 over a warm C4 and G4 hum that swells into the beam's snap."""
    rng = np.random.default_rng(5850)
    seconds, lead = 0.44, 0.39
    t = t_axis(seconds)
    rise = np.clip(t / lead, 0, 1) ** 2 * np.clip((seconds - t) / 0.05, 0, 1)
    hum = (np.sin(TAU * note("C4") * t) * 0.4 + np.sin(TAU * note("G4") * t) * 0.3) * rise
    notes = summed(*[struck(note(n), 0.12, 0.25 + 0.12 * i, seconds=0.3, attack_s=0.004, at=0.09 * i)
                     for i, n in enumerate(("C5", "E5", "G5", "C6"))])
    shimmer = lowpass(sweep_band(rng, seconds, 600, 1800, 2.2)[: len(t)], 2200) * rise * 0.18
    return hard_cut(reverb(summed(hum, notes * 0.6, shimmer), 0.12, 0.8, 0.3), seconds + 0.12, fade=0.08)


# The heavy buildings' phone layers (AttackConfig Phone/PhoneDb): a crisp top that plays with the impact, so a phone
# speaker (nothing under about 300 Hz) still hears a hit whose body is all low end. Style A: struck resonances and
# tonal grains, mostly 1-4 kHz, every layer low-passed at 4.2 kHz (under 1% of the energy above 6 kHz, no rasp at
# 3-6 kHz: tools/attack_mix_render.py prints each file's bands). Played at speed 1 (the mirror's stays on C).

def phone_top(sound, seconds, fade=0.04):
    return hard_cut(lowpass(sound, 4200, order=4), seconds, fade=fade)


def attack_phone_crane():
    """The Wrecking Crane's clank: the ball's iron ringing as it strikes (inharmonic metal partials), a second, softer
    clank of the chain a moment later, and a short crunch of ice."""
    rng = np.random.default_rng(5510)
    ring = summed(struck(1180, 0.06, 1.0, glide=0.04, glide_tau=0.004, attack_s=0.0006), struck(1735, 0.045, 0.7, attack_s=0.0006),
                  struck(2490, 0.03, 0.45, attack_s=0.0005), struck(3150, 0.014, 0.25, attack_s=0.0005))
    chain = summed(struck(1390, 0.03, 0.45, attack_s=0.0006, at=0.045), struck(2060, 0.02, 0.3, attack_s=0.0005, at=0.045))
    crunch = grains(rng, 14, 0.07, 1100, 2700, 0.0008, 0.0018, 0.035) * 0.35
    return phone_top(summed(ring, chain, crunch), 0.3)


def attack_phone_drill():
    """The Ice Drill's crunch: a dense burst of brittle ice grains thrown up with the bit, and one hard tick."""
    rng = np.random.default_rng(5460)
    burst = grains(rng, 30, 0.12, 1100, 3200, 0.0007, 0.0018, 0.05)
    tick = struck(1650, 0.008, 0.8, glide=0.1, glide_tau=0.003, attack_s=0.0004)
    return phone_top(summed(burst * 0.7, tick), 0.22)


def attack_phone_lava():
    """The Lava Pump's hiss-splat: a wet splat of hot grains as the blob lands and a short, soft steam hiss (band
    noise 1.4-3 kHz, rounded off above)."""
    rng = np.random.default_rng(5710)
    seconds = 0.32
    t = t_axis(seconds)
    splat = grains(rng, 20, 0.05, 900, 2600, 0.001, 0.0024, 0.025)
    hiss = lowpass(band(noise(rng, seconds), 1400, 3000), 3000, order=4) * soft_env(t, 0.02, 0.08) * 0.5
    return phone_top(summed(splat * 0.8, np.concatenate([np.zeros(int(0.015 * RATE)), hiss])), seconds, fade=0.06)


def attack_phone_mirror():
    """The Sun Mirror Tower's sizzle-zap (Tuned): a bright zap falling C7 to C6 with G6 and E7 over it, then a sparse
    sizzle of tiny grains as the beam burns."""
    rng = np.random.default_rng(5810)
    zap = summed(struck(note("C6"), 0.06, 1.0, glide=1.0, glide_tau=0.014, attack_s=0.0008), struck(note("G6"), 0.03, 0.4, attack_s=0.0008),
                 struck(note("E7"), 0.014, 0.18, attack_s=0.0006))
    sizzle = grains(rng, 18, 0.24, 1800, 3400, 0.0006, 0.0014, 0.12) * 0.4
    return phone_top(summed(zap, np.concatenate([np.zeros(int(0.03 * RATE)), sizzle])), 0.32, fade=0.06)


def attack_thump():
    """The soft low thump under a heavy building hit (the crane, the lava, the beam): lower and rounder than the swing's
    body, with its 2nd and 3rd harmonics so a phone still hears it."""
    return hard_cut(summed(struck(85, 0.09, 1.0, glide=0.6, glide_tau=0.025, attack_s=0.003),
                           struck(170, 0.05, 0.45, glide=0.6, glide_tau=0.025, attack_s=0.002),
                           struck(255, 0.03, 0.18, glide=0.6, glide_tau=0.025, attack_s=0.002)), 0.28, fade=0.05)


SOUNDS = {
    **{f"TapIce{v}": (lambda v=v: tap_ice(v)) for v in (1, 2, 3, 4)},
    **{f"Whoosh{f}": (lambda f=f: whoosh(f)) for f in SWING_FAMILIES},
    **{f"Impact{f}{v}": (lambda f=f, v=v: swing_impact(f, v)) for f in SWING_FAMILIES for v in (1, 2, 3)},
    **{f"Note{f}": (lambda f=f: swing_note(f)) for f in SWING_FAMILIES},
    "SwingBody": swing_body,
    **{f"SwingSparkle{v}": (lambda v=v: swing_sparkle(v)) for v in (1, 2)},
    "FinisherWhoosh": finisher_whoosh,
    "FinisherImpact": finisher_impact,
    "CrescendoBloom": crescendo_bloom,
    "CrescendoShimmer": crescendo_shimmer,
    "AttackIcePickPost": attack_pick,
    "AttackHeatLamp": attack_lamp,
    "AttackChiselMill": attack_chisel,
    "AttackIceDrill": attack_drill,
    "AttackWreckingCrane": attack_crane,
    "AttackFlamethrowerTurret": attack_flame,
    "AttackFlamethrowerTurretHit": attack_flame_hit,
    "AttackLavaPump": attack_lava,
    "AttackSunMirrorTower": attack_mirror,
    "AttackThump": attack_thump,
    "AttackPhoneCrane": attack_phone_crane,
    "AttackPhoneDrill": attack_phone_drill,
    "AttackPhoneLava": attack_phone_lava,
    "AttackPhoneMirror": attack_phone_mirror,
    "AttackIceDrillErupt": attack_drill_erupt,
    "AttackWhooshIcePickPost": attack_whoosh_pick,
    "AttackWhooshHeatLamp": attack_whoosh_lamp,
    "AttackWhooshChiselMill": attack_whoosh_chisel,
    "AttackWhooshIceDrill": attack_whoosh_drill,
    "AttackWhooshLavaPump": attack_whoosh_pump,
    "AttackWhooshSunMirrorTower": attack_whoosh_mirror,
    **{f"RevealBloom{s}{lv}": (lambda s=s, lv=lv: reveal_bloom(s, lv)) for s in ("A", "B") for lv in range(1, 8)},
    **{f"RevealQuick{s}{lv}": (lambda s=s, lv=lv: reveal_bloom(s, lv, short=True)) for s in ("A", "B") for lv in range(1, 8)},
    "ReadyChime": ready_chime,
    "GrandRiserLegendary": lambda: grand_riser("Legendary"),
    "GrandRiserMythic": lambda: grand_riser("Mythic"),
    "GrandAlmost": grand_almost,
    **{f"GrandHit{s}{k}": (lambda s=s, k=k: grand_hit(s, k)) for s in ("A", "B") for k in ("Legendary", "Mythic")},
    **{f"GrandFanfare{s}{k}": (lambda s=s, k=k: grand_fanfare(s, k)) for s in ("A", "B") for k in ("Legendary", "Mythic")},
    "VoiceWyrm": voice_wyrm,
    "VoicePhoenix": voice_phoenix,
    "VoiceKitsune": voice_kitsune,
    "VoiceTitan": voice_titan,
    **{f"Key{s}{v}": (lambda s=s, v=v: key_press(s, v)) for s in KEY_STYLES for v in range(1, KEY_VARIANTS + 1)},
    **{f"KeyLand{s}": (lambda s=s: key_press(s, 1, land=True)) for s in KEY_STYLES},
    **{f"Ladder{s}{t}": (lambda s=s, t=t: ladder(s, t)) for s in ("A", "B") for t in range(1, 8)},
    **{f"ClimbStep{s}{r}": (lambda s=s, r=r: climb_jump(s, r)) for s in ("A", "B") for r in range(1, 8)},
    **{f"ClimbFinal{s}{r}": (lambda s=s, r=r: climb_jump(s, r, final=True)) for s in ("A", "B") for r in range(1, 8)},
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
    "DailyStamp": daily_stamp,
    "DailyFanfare": daily_fanfare,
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
        # (in blocks: libsndfile's Vorbis encoder overflows its stack on a long buffer written at once, on Windows)
        with soundfile.SoundFile(path, "w", RATE, 1, format="OGG", subtype="VORBIS") as handle:
            for start in range(0, len(sound), 4096):
                handle.write(sound[start:start + 4096])
        hashes[name] = digest
        print("%-18s %5.2f s  peak %.2f  %s" % (name, len(sound) / RATE, np.max(np.abs(sound)), os.path.relpath(path)))
    with open(hashes_path, "w", encoding="utf-8") as handle:
        json.dump(hashes, handle, indent=1, sort_keys=True)


if __name__ == "__main__":
    main()
