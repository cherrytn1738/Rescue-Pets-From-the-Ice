"""music_key.py - the key of a music recording and how well it sits under the Rhythm Streak (shot 2 of the store video:
the hammer's marimba climbing C4..C5 in C major, the Crescendo a C major chord).

    python tools/music_key.py FILE.wav [FILE.wav ...]

Prints the best key (Krumhansl-Schmuckler on a chroma from the spectrum, 55 Hz..2 kHz), its tuning against A440, and
"off C major": the share of the pitch energy on the five notes outside C major (C#, D#, F#, G#, A#). Under about 12%
the bed and the streak agree; a G or F major piece is ~15-25%, a D or E major one more.
"""
import sys
import numpy as np
import soundfile
from scipy import signal

NAMES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
MAJOR = np.array([6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88])
MINOR = np.array([6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17])
OUTSIDE_C = [1, 3, 6, 8, 10]


def analyse(data, rate):
    mono = data.mean(axis=1) if data.ndim > 1 else data
    f, t, z = signal.stft(mono, rate, nperseg=8192, noverlap=6144)
    power = np.abs(z) ** 2
    keep = (f > 55) & (f < 2000)
    f, power = f[keep], power[keep].sum(axis=1)
    midi = 69 + 12 * np.log2(f / 440)
    # tuning: where the energy sits between the semitones
    offsets = (midi - np.round(midi)) * 100
    weights = power / power.sum()
    angle = np.angle(np.sum(weights * np.exp(2j * np.pi * offsets / 100)))
    tuning = angle / (2 * np.pi) * 100
    chroma = np.zeros(12)
    for m, p in zip(np.round(midi - tuning / 100).astype(int), power):
        chroma[m % 12] += p
    chroma /= chroma.sum()
    best = None
    for root in range(12):
        for mode, profile in (("major", MAJOR), ("minor", MINOR)):
            score = np.corrcoef(chroma, np.roll(profile, root))[0, 1]
            if best is None or score > best[0]:
                best = (score, f"{NAMES[root]} {mode}")
    return best[1], best[0], tuning, chroma[OUTSIDE_C].sum(), chroma


def main():
    for path in sys.argv[1:]:
        data, rate = soundfile.read(path)
        key, score, tuning, off, chroma = analyse(data, rate)
        top = ", ".join(f"{NAMES[i]} {chroma[i] * 100:.0f}" for i in np.argsort(chroma)[::-1][:7])
        print(f"{path}: {key} (fit {score:.2f}), tuning {tuning:+.0f} cents, off C major {off * 100:.0f}%  [{top}]")


if __name__ == "__main__":
    main()
