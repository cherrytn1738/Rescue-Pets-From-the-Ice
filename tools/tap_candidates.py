#!/usr/bin/env python3
"""tap_candidates.py - candidate recipes for a softer ice tap (TapIce1-4), to listen to before one goes into make_sfx.py.

  python tools/tap_candidates.py

Writes store-assets/audio/candidates/tap/:
  tap_<A|B|C>_<1-4>.ogg   each style's four variants, mastered like the game's sounds (make_sfx.master)
  tap_<A|B|C>_demo.ogg    the taps as a player hears them (see demo())
  tap_CURRENT_demo.ogg    the same demo with today's TapIce1-4.ogg

  A "snow"          soft packed-snow crunch with a gentle thud
  B "wood-ice"      a muted knock on thick ice, like a soft wooden tok, a hint of crunch
  C "crystal-soft"  today's icy character, heavily softened and lowpassed, a faint quiet glassy tail

All three: the top rolled off (nothing much above 3-4 kHz), a 3-5 ms attack instead of a click, a low-mid body,
very short and dry, and four variants a few percent apart. It also prints each sound's brightness, so the change
can be measured as well as heard.
"""
import os, sys
import numpy as np
import soundfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_sfx import (RATE, TAU, t_axis, silence, place, mix, decay, attack, band, lowpass, noise, reverb, trim,
                      glass, thump, crunch, master)

HERE = os.path.dirname(os.path.abspath(__file__))
AUDIO = os.path.join(HERE, "..", "store-assets", "audio")
OUT = os.path.join(AUDIO, "candidates", "tap")

# ------------------------------------------------------------------------------------------- pieces

def grains(rng, seconds, count, width=(0.0004, 0.0016), shape=(1.3, 3.2)):
    """`count` tiny noise grains, denser at the start (a fine granular crunch: packed snow giving way)."""
    out = silence(seconds)
    for _ in range(count):
        at = int(len(out) * rng.beta(*shape))
        n = int(rng.uniform(*width) * RATE)
        end = min(len(out), at + n)
        out[at:end] += rng.uniform(-1, 1, end - at) * np.hanning(end - at + 2)[1:-1] * rng.uniform(0.25, 1.0)
    return out


def knock(freq, seconds, rng):
    """A muted wooden 'tok': a few damped modes, the upper ones dying fast, the pitch settling a little."""
    t = t_axis(seconds)
    glide = 1 + 0.06 * decay(t, seconds * 0.3)  # starts a touch sharp, like a struck block
    phase = TAU * np.cumsum(freq * glide) / RATE
    out = (np.sin(phase) * decay(t, seconds)
           + 0.30 * np.sin(2.71 * phase + rng.uniform(0, TAU)) * decay(t, seconds * 0.45)
           + 0.10 * np.sin(4.93 * phase + rng.uniform(0, TAU)) * decay(t, seconds * 0.25))
    return out * attack(t, 0.0025)

# ------------------------------------------------------------------------------------------- the styles

def snow(variant):
    rng = np.random.default_rng(900 + variant)
    k = (1.0, 1.06, 0.95, 1.11)[variant - 1]
    t = t_axis(0.09)
    fine = lowpass(band(grains(rng, 0.09, 70), 500 * k, 3200 * k), 3400) * attack(t, 0.004) * 1.15
    puff = band(noise(rng, 0.06), 260 * k, 900 * k) * decay(t_axis(0.06), 0.06) * attack(t_axis(0.06), 0.004) * 0.9
    thud = thump(0.08, 230 * k, 140 * k, 0.45)
    out = lowpass(mix((thud, 0), (puff, 0), (fine, 0.003)), 4200)
    return trim(reverb(out, 0.03, 0.35, 0.12))


def wood_ice(variant):
    rng = np.random.default_rng(950 + variant)
    k = (1.0, 1.07, 0.94, 1.13)[variant - 1]
    tok = knock(640 * k, 0.065, rng) * 0.6
    thud = thump(0.07, 280 * k, 190 * k, 0.3)
    tap = lowpass(band(noise(rng, 0.008), 700, 2400) * decay(t_axis(0.008), 0.008), 2600) * 0.6  # the contact
    hint = lowpass(band(grains(rng, 0.05, 22), 900, 3000), 3000) * 0.8  # a hint of crunch
    out = lowpass(mix((thud, 0), (tok, 0.001), (tap, 0), (hint, 0.004)), 3800)
    return trim(reverb(out, 0.04, 0.4, 0.12))


def crystal_soft(variant):
    rng = np.random.default_rng(1000 + variant)
    pitch = (2150, 2480, 1930, 2730)[variant - 1]  # today's pitches
    t = t_axis(0.04)
    crisp = lowpass(crunch(rng, 0.04, 1200, 4000), 3000) * attack(t, 0.003) * 0.8
    body = lowpass(glass(pitch * 0.8, 0.10, rng, partials=(1.0, 1.73), bright=0.5), 3200) * 0.22
    tock = thump(0.06, 520, 320, 0.55)
    tail = lowpass(glass(pitch, 0.22, rng, partials=(1.0, 2.32), bright=0.4), 5000) * 0.06  # faint, quiet
    out = mix((tock, 0), (crisp, 0), (body, 0.004), (tail, 0.01))
    return trim(reverb(out, 0.06, 0.5, 0.2))


STYLES = {"A": snow, "B": wood_ice, "C": crystal_soft}

# ------------------------------------------------------------------------------------------- the demo

TAP_VOLUME = 0.4     # AudioConfig.Sfx.Tap.Volume
PITCH_JITTER = 0.06  # AudioConfig.Sfx.Tap.PitchJitter
VOICES = 3           # AudioConfig.Sfx.Tap.Voices (round-robin: a new play takes the oldest copy)
RULES = dict(MaxOverlap=3, Length=0.22, MinGap=0.06, StreakPitch=0.08, StreakMax=20)  # AudioConfig.Rules.Tap


def at_speed(sound, speed):
    """A Sound's PlaybackSpeed: faster = higher and shorter."""
    positions = np.arange(0, len(sound) - 1, speed)
    return np.interp(positions, np.arange(len(sound)), sound)


def demo(variants, seed=7):
    """6 s at 4 taps a second, then 2 s at 8 a second, through the game's rules: TapFeedback's streak (a tap within
    0.35 s of the last adds one, up to 20) lifting the pitch (SoundRules.TapSpeed), the tap limiter
    (SoundRules.TapLimiter), Audio's variant pick (never the same twice running), its +-6% jitter and its three
    round-robin voices, at the game's volume."""
    rng = np.random.default_rng(seed)
    lead = 0.3
    times = [i * 0.25 for i in range(24)] + [6.0 + i * 0.125 for i in range(16)]
    slots = [silence(9.0) for _ in range(VOICES)]
    slot, last_variant, streak, last_tap = 0, None, 0, -1e9
    playing, last_allowed = [], -1e9
    for now in times:
        streak = min(streak + 1, 20) if now - last_tap < 0.35 else 0
        last_tap = now
        # SoundRules.TapLimiter
        if now - last_allowed < RULES["MinGap"]:
            continue
        playing = [s for s in playing if now - s < RULES["Length"]]
        if len(playing) >= RULES["MaxOverlap"]:
            continue
        playing.append(now)
        last_allowed = now
        # SoundRules.PickVariant
        if last_variant is None:
            index = int(rng.integers(len(variants)))
        else:
            index = int(rng.integers(len(variants) - 1))
            index = index + 1 if index >= last_variant else index
        last_variant = index
        speed = 1 + RULES["StreakPitch"] * min(streak / RULES["StreakMax"], 1)
        speed *= 1 + (rng.uniform() * 2 - 1) * PITCH_JITTER
        sound = at_speed(variants[index], speed) * TAP_VOLUME
        # the copy this play takes stops whatever it was still playing
        start = int((lead + now) * RATE)
        cut = slots[slot][start:start + int(0.003 * RATE)]
        cut *= np.linspace(1, 0, len(cut))
        slots[slot][start + len(cut):] = 0
        slots[slot] = place(slots[slot], sound, lead + now)
        slot = (slot + 1) % VOICES
    length = max(len(s) for s in slots)
    return sum(np.pad(s, (0, length - len(s))) for s in slots)

# ------------------------------------------------------------------------------------------- measuring

def brightness(sound):
    """(share of the energy above 2 kHz, above 4 kHz, in 300 Hz-3 kHz (what a phone speaker plays), the spectral
    centroid in Hz, length in ms)."""
    spectrum = np.abs(np.fft.rfft(sound)) ** 2
    freqs = np.fft.rfftfreq(len(sound), 1 / RATE)
    total = spectrum.sum() + 1e-12
    return (spectrum[freqs > 2000].sum() / total, spectrum[freqs > 4000].sum() / total,
            spectrum[(freqs > 300) & (freqs < 3000)].sum() / total,
            (spectrum * freqs).sum() / total, 1000 * len(sound) / RATE)


def write(name, sound):
    # in small blocks: libsndfile's Vorbis encoder overflows the stack on a long file written in one call
    with soundfile.SoundFile(os.path.join(OUT, name + ".ogg"), "w", RATE, 1, format="OGG", subtype="VORBIS") as f:
        data = sound.astype(np.float32)
        for start in range(0, len(data), 4096):
            f.write(data[start:start + 4096])


def main():
    os.makedirs(OUT, exist_ok=True)
    print("%-16s %8s %8s %9s %9s %7s" % ("", ">2 kHz", ">4 kHz", "0.3-3k", "centroid", "length"))

    def report(label, sounds):
        rows = np.array([brightness(s) for s in sounds])
        mean = rows.mean(axis=0)
        print("%-16s %7.0f%% %7.0f%% %8.0f%% %6.0f Hz %4.0f ms" % (label, 100 * mean[0], 100 * mean[1], 100 * mean[2],
                                                                  mean[3], mean[4]))

    current = [soundfile.read(os.path.join(AUDIO, "TapIce%d.ogg" % v))[0] for v in (1, 2, 3, 4)]
    report("CURRENT", current)
    write("tap_CURRENT_demo", demo(current))
    for letter, recipe in STYLES.items():
        sounds = [master(recipe(v)) for v in (1, 2, 3, 4)]
        for v, sound in enumerate(sounds, 1):
            write("tap_%s_%d" % (letter, v), sound)
        write("tap_%s_demo" % letter, demo(sounds))
        report(letter + " " + recipe.__name__, sounds)
    print("written to", os.path.relpath(OUT))


if __name__ == "__main__":
    main()
