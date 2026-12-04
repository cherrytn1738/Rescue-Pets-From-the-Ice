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

    python tools/roulette_demos.py            (the chosen styles: CHOSEN below, the same as AudioConfig.Roulette)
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
CHOSEN = {"Key": "C", "Ladder": "A"}
# the game's mix (AudioConfig.Roulette and Music): volumes at the default sliders
MIX = {"Press": 0.36, "Land": 0.55, "Burst": 0.55, "Crackle": 0.45, "Music": 0.35, "Duck": 10 ** (-8 / 20),
       "Ladder": [0.62, 0.7, 0.78, 0.85, 0.9, 0.95, 1.0]}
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


def main():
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
