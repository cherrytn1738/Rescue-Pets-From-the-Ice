"""record_loopback.py - records what the PC is playing (WASAPI loopback of the default output) into a WAV, for music
played from Studio (a Creator Store track has no file to read: tools/make_store_video.py --music).

    python tools/record_loopback.py OUT.wav --seconds 40

Start it, then play the sound in Studio (Edit mode: a Sound in SoundService, :Play()). Everything the PC plays is
recorded, so keep every other app quiet; the script prints the level of its first half second (should be silence).
Needs PyAudioWPatch (pip install PyAudioWPatch) and soundfile.
"""
import argparse
import subprocess
import sys
import numpy as np
from scipy import signal
import pyaudiowpatch as pyaudio
import soundfile


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("out")
    parser.add_argument("--seconds", type=float, default=40)
    parser.add_argument("--takes", type=int, default=0, help="music_take.luau's TAKES: keep take 1 only if all match")
    parser.add_argument("--keep-raw", action="store_true", help="also save the whole recording (checking the takes)")
    parser.add_argument("--take-seconds", type=float, default=10, help="music_take.luau's SECONDS")
    args = parser.parse_args()
    # Studio plays no sound while it isn't the front window: keep it in front for the whole recording
    front = subprocess.Popen(["powershell", "-NoProfile", "-Command",
                              "$w = New-Object -ComObject WScript.Shell; $end = (Get-Date).AddSeconds(%d); "
                              "while ((Get-Date) -lt $end) { $p = Get-Process RobloxStudioBeta | Where-Object MainWindowHandle -ne 0 | "
                              "Select-Object -First 1; if ($p) { [void]$w.AppActivate($p.Id) }; Start-Sleep -Milliseconds 400 }"
                              % (args.seconds + 1)])
    audio = pyaudio.PyAudio()
    device = audio.get_default_wasapi_loopback()
    rate, channels = int(device["defaultSampleRate"]), device["maxInputChannels"]
    stream = audio.open(format=pyaudio.paFloat32, channels=channels, rate=rate, input=True,
                        input_device_index=device["index"], frames_per_buffer=1024)
    print(f"recording {args.seconds:.0f} s from {device['name']} ({rate} Hz)", flush=True)
    chunks, wanted = [], int(args.seconds * rate)
    got = 0
    while got < wanted:
        data = np.frombuffer(stream.read(1024, exception_on_overflow=False), dtype=np.float32).reshape(-1, channels)
        chunks.append(data)
        got += len(data)
    stream.stop_stream()
    stream.close()
    audio.terminate()
    recording = np.concatenate(chunks)[:wanted]
    front.terminate()
    if args.keep_raw:
        soundfile.write(args.out[:-4] + "_raw.wav", recording, rate, subtype="FLOAT")
    if args.takes:
        keep_matching_take(recording, rate, args.out, args.takes, args.take_seconds)
        return
    soundfile.write(args.out, recording, rate, subtype="FLOAT")
    lead = recording[: rate // 2]
    peak = 20 * np.log10(max(1e-9, np.abs(recording).max()))
    print(f"{args.out}: {len(recording) / rate:.1f} s, peak {peak:.1f} dBFS, first 0.5 s peak "
          f"{20 * np.log10(max(1e-9, np.abs(lead).max())):.1f} dBFS")


def runs(recording, rate, gap=1.0):
    """The stretches of sound between at least `gap` s of silence (under -100 dBFS: nothing plays)."""
    loud = np.abs(recording).max(axis=1) > 1e-5  # (-100 dBFS: the mixer's own idle output is about -190)
    found, start, quiet = [], None, 0
    for i in range(0, len(loud), rate // 100):
        if loud[i: i + rate // 100].any():
            if start is None:
                start = i
            quiet = i + rate // 100
        elif start is not None and i - quiet >= gap * rate:
            found.append((start, quiet))
            start = None
    if start is not None:
        found.append((start, len(loud)))
    return found


def keep_matching_take(recording, rate, out, takes, take_seconds):
    """music_take.luau plays the same audio `takes` times with silence between: keep the first take only if the others
    match it (once aligned, the difference at least 30 dB under the music). Anything else the PC played makes them
    differ, and then nothing is kept."""
    everything = runs(recording, rate)
    # the takes are the stretches as long as music_take.luau's SECONDS; the game's own sound before it holds the game
    # silent, and after it lets go, may come before the first take and after the last, never between them
    found = [run for run in everything if abs((run[1] - run[0]) / rate - take_seconds) < 1.0]
    inside = [run for run in everything if found and found[0][0] <= run[0] <= found[-1][0] and run not in found]
    if len(found) != takes or inside:
        m = recording.mean(axis=1)
        print("levels (dB, every 0.5 s):", [round(10 * np.log10(np.mean(m[i: i + rate // 2] ** 2) + 1e-20))
                                            for i in range(0, len(m), rate // 2)])
        sys.exit(f"REJECTED: {len(found)} stretches of sound, not {takes} takes (something else played?); nothing kept")
    # Roblox's seek isn't sample-exact and its clock drifts a little against the sound card's, so the takes are compared
    # in half-second windows, each aligned on its own (to an eighth of a sample, gain matched), the difference measured
    # in turn: the median window at least 20 dB under the music, every window at least 14 (measured on clean takes:
    # medians -26 to -29, the worst windows -17 to -24; another track mixed in 15 dB under gives windows near -10 and is refused; 20 dB under, barely
    # audible, passes)
    first = recording[found[0][0]: found[0][1]].mean(axis=1)
    worst = -999
    for a, b in found[1:]:
        other = recording[a:b].mean(axis=1)
        c = signal.correlate(other[: 4 * rate], first[rate: 3 * rate], mode="valid", method="fft")
        lag = int(np.argmax(c)) - rate
        window, slack, results, times = rate // 2, rate // 50, [], []
        for i in range(rate // 4, len(first) - rate // 2 - window, window):
            x = first[i: i + window]
            lo = i + lag - slack
            seg = other[max(0, lo): lo + window + 2 * slack]
            if np.mean(x ** 2) < 1e-8 or len(seg) < window + 2 * slack or lo < 0:
                continue
            k = int(np.argmax(signal.correlate(seg, x, mode="valid", method="fft")))
            lag += k - slack  # (follow the drift)
            if k < 4 or k + window + 4 > len(seg):
                continue
            # to a fraction of a sample (8x): Roblox's resampling lands each take at its own sub-sample phase
            big_x = signal.resample_poly(x, 8, 1)
            big_y = signal.resample_poly(seg[k - 4: k + window + 4], 8, 1)
            j = int(np.argmax(signal.correlate(big_y, big_x, mode="valid", method="fft")))
            y = big_y[j: j + len(big_x)]
            gain = np.dot(big_x, y) / np.dot(big_x, big_x)
            results.append(10 * np.log10(np.mean((y - gain * big_x) ** 2) / np.mean(y ** 2)))
            times.append(i / rate)
        if not results:
            sys.exit("REJECTED: nothing to compare; nothing kept")
        median, top = float(np.median(results)), max(results)
        worst = max(worst, top, median + 6)  # (both rules in one number: the median under -20, every window under -14)
        print(f"  take compared ({len(results)} windows, offset {lag / rate * 1000:.0f} ms): difference "
              f"{median:.1f} dB under the music (worst window {top:.1f}, at {times[int(np.argmax(results))]:.1f} s)")
    if worst > -14:
        sys.exit("REJECTED: the takes differ (something else played on the PC?); nothing kept")
    a, b = found[0]
    soundfile.write(out, recording[a:b], rate, subtype="FLOAT")
    print(f"{out}: {(b - a) / rate:.2f} s kept (take 1), peak {20 * np.log10(np.abs(recording[a:b]).max()):.1f} dBFS")


if __name__ == "__main__":
    main()
