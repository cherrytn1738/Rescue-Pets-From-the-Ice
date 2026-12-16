"""Render what the player hears at their block from a Play's logged sounds, and measure the building attacks against
the tap.

    python tools/attack_mix_render.py EVENTS.json [OUT.ogg] [--phone PHONE.ogg]

EVENTS.json is tools/studio/attack_sound_probe.luau's answer with EVENTS_OVERRIDE = true (solo Play on the maxed
plot; e.g. TIER_OVERRIDE = 5 TAP_OVERRIDE = 'All' SECONDS_OVERRIDE = 12: tapping about 9 a second, through
Crescendos). Each logged play is mixed from the game's own ogg (store-assets/audio/, found by its SoundId through
store-assets/audio/upload_manifest.json) at its Volume x its SoundGroup's volume, its PlaybackSpeed (pitch and length
together, as Roblox plays it) and, for a 3D sound, Roblox's roll-off at its logged distance from the camera (the
listener): Inverse = Min / distance past Min, Linear = straight down from Min to Max, silent past Max. Mono, the whole
mix scaled by one gain so its peak sits at -1 dBFS (the levels below are relative, so that gain cancels).

It is rendered from the game's own plays, not recorded from the speakers: a loopback would take in everything else the
PC plays and needs Studio in front.

Prints, for every building: each strike's level at the listener (the impact with what plays with it: the thump and the
phone layer; the loudest 50 ms, median and max over its strikes) against the tap impact's median, as heard (full range)
and through a phone speaker (PHONE_CUT: everything under 300 Hz cut, the tap filtered the same way); the share of its
energy under 250 Hz and its spectral centroid (heavy against light); the attacks' hits a second; and at each Crescendo,
the Crescendo's sounds against the attacks in the same 0.9 s.
Default OUT: store-assets/audio/review/building_attacks_mix.ogg. --phone also writes the mix through the phone filter.
"""
import json, os, sys
import numpy as np
import soundfile
from scipy import signal

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO = os.path.join(ROOT, "store-assets", "audio")
RATE = 44100
WINDOW = 0.05  # seconds: the loudness window
PHONE_CUT = 300  # Hz: a phone speaker's low end (everything under it cut, 8th-order Butterworth high-pass)
_PHONE = signal.butter(8, PHONE_CUT / (RATE / 2), btype="high", output="sos")


def phone(samples):
    return signal.sosfilt(_PHONE, samples)

PHONE_OF = {"AttackPhoneDrill": "AttackIceDrillErupt", "AttackPhoneCrane": "AttackWreckingCrane", "AttackPhoneLava": "AttackLavaPump",
            "AttackPhoneMirror": "AttackSunMirrorTower"}  # a phone layer -> its building's impact
BUILDINGS = {  # impact cue -> (building, heavy?)
    "AttackIcePickPost": ("Ice Pick Post", False),
    "AttackHeatLamp": ("Heat Lamp", False),
    "AttackChiselMill": ("Chisel Mill", False),
    "AttackIceDrillErupt": ("Ice Drill", True),
    "AttackWreckingCrane": ("Wrecking Crane", True),
    "AttackFlamethrowerTurretHit": ("Flamethrower Turret", False),
    "AttackLavaPump": ("Lava Pump", True),
    "AttackSunMirrorTower": ("Sun Mirror Tower", True),
}


def files_by_id():
    manifest = json.load(open(os.path.join(AUDIO, "upload_manifest.json"), encoding="utf-8"))
    return {"rbxassetid://" + entry["assetId"]: name for name, entry in manifest["assets"].items() if entry.get("assetId")}


_cache = {}
def load(name):
    if name not in _cache:
        data, rate = soundfile.read(os.path.join(AUDIO, name), dtype="float64", always_2d=True)
        mono = data.mean(axis=1)
        if rate != RATE:
            positions = np.arange(0, len(mono) - 1, rate / RATE)
            mono = np.interp(positions, np.arange(len(mono)), mono)
        _cache[name] = mono
    return _cache[name]


def at_speed(samples, speed):
    if abs(speed - 1) < 1e-6:
        return samples
    positions = np.arange(0, len(samples) - 1, speed)
    return np.interp(positions, np.arange(len(samples)), samples)


def roll_off(event):
    distance, rolloff = event.get("Distance"), event.get("RollOff")
    if distance is None or not rolloff:
        return 1.0
    mode, low, high = rolloff[0], float(rolloff[1]), float(rolloff[2])
    if distance >= high:
        return 0.0
    if distance <= low:
        return 1.0
    if "Linear" in mode:
        return 1 - (distance - low) / (high - low)
    return low / distance  # Inverse (and InverseTapered close enough inside Max)


def cue(name):
    base = name.rsplit("_", 1)
    return base[0] if len(base) == 2 and base[1].isdigit() else name


def loudest(samples):
    """The loudest 50 ms window's RMS, in dB (relative)."""
    n = int(WINDOW * RATE)
    if len(samples) < n:
        samples = np.pad(samples, (0, n - len(samples)))
    power = np.convolve(samples ** 2, np.ones(n) / n, mode="valid")
    return 10 * np.log10(max(power.max(), 1e-12))


def low_share(samples):
    spectrum = np.abs(np.fft.rfft(samples)) ** 2
    freqs = np.fft.rfftfreq(len(samples), 1 / RATE)
    return spectrum[freqs < 250].sum() / max(spectrum.sum(), 1e-12)


def centroid(samples):
    spectrum = np.abs(np.fft.rfft(samples)) ** 2
    freqs = np.fft.rfftfreq(len(samples), 1 / RATE)
    return (spectrum * freqs).sum() / max(spectrum.sum(), 1e-12)


def write(path, mix, gain):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    # in blocks: libsndfile's Vorbis encoder overflows its stack on one big write
    with soundfile.SoundFile(path, "w", RATE, 1, format="OGG", subtype="VORBIS") as f:
        scaled = (mix * gain).astype(np.float32)
        for i in range(0, len(scaled), 4096):
            f.write(scaled[i:i + 4096])


def main():
    args = sys.argv[1:]
    phone_out = None
    if "--phone" in args:
        at = args.index("--phone")
        phone_out = args[at + 1]
        del args[at:at + 2]
    path = args[0]
    out = args[1] if len(args) > 1 else os.path.join(AUDIO, "review", "building_attacks_mix.ogg")
    text = open(path, encoding="utf-8", errors="replace").read()
    probe = json.loads(text[text.index("{"):])
    events = probe["Events"]
    by_id = files_by_id()
    seconds = max(e["T"] for e in events) + 2
    tracks = {"attacks": np.zeros(int(seconds * RATE)), "crescendo": np.zeros(int(seconds * RATE)),
              "rest": np.zeros(int(seconds * RATE))}
    missing, plays = set(), []
    for event in events:
        name = by_id.get(event["Id"])
        if not name:
            missing.add(cue(event["Name"]))
            continue
        gain = event["Volume"] * event.get("GroupVolume", 1) * roll_off(event)
        samples = at_speed(load(name), event.get("Speed", 1)) * gain
        start = int(event["T"] * RATE)
        c = cue(event["Name"])
        track = "attacks" if c.startswith("Attack") else ("crescendo" if c.startswith("Crescendo") else "rest")
        end = min(start + len(samples), len(tracks[track]))
        tracks[track][start:end] += samples[: end - start]
        plays.append((c, event["T"], samples, event))

    mix = tracks["attacks"] + tracks["crescendo"] + tracks["rest"]
    gain = 10 ** (-1 / 20) / max(np.abs(mix).max(), 1e-9)
    write(out, mix, gain)
    if phone_out:
        write(phone_out, phone(mix), gain)  # the same gain: the phone mix is as loud as a phone makes it
        print(f"wrote {os.path.relpath(phone_out, ROOT)} (everything under {PHONE_CUT} Hz cut)")
    print(f"wrote {os.path.relpath(out, ROOT)}: {seconds - 2:.1f} s, {len(plays)} plays, tier {probe.get('Tier')}, "
          f"{probe.get('Taps')} taps; distances from the camera {probe.get('Distances')}")
    if missing:
        print("no file for:", ", ".join(sorted(missing)))

    taps = [s for c, t, s, e in plays if c.startswith("Impact")]
    tap = float(np.median([loudest(s) for s in taps]))
    tap_phone = float(np.median([loudest(phone(s)) for s in taps]))
    print(f"\ntap impact: median {tap:.1f} dB, through the phone filter {tap_phone:.1f} dB (the references), {len(taps)} plays")
    # a strike: a building's impact and the layers that start with it (the thump, the phone layer: Attack cues that are
    # neither an impact nor a whoosh), each layer given to the nearest heavy impact within 30 ms
    layers = [(c, t, s) for c, t, s, e in plays if c.startswith("Attack") and c not in BUILDINGS and not c.startswith("AttackWhoosh")
              and c != "AttackFlamethrowerTurret"]
    strikes = {c: [] for c in BUILDINGS}
    impacts = [(c, t, s) for c, t, s, e in plays if c in BUILDINGS]
    for c, t, s in impacts:
        strikes[c].append({"t": t, "parts": [(c, s)]})
    for lc, lt, ls in layers:
        best = None
        for c, items in strikes.items():
            if not BUILDINGS[c][1] or (lc in PHONE_OF and PHONE_OF[lc] != c):
                continue
            for item in items:
                if abs(item["t"] - lt) <= 0.03 and (best is None or abs(item["t"] - lt) < abs(best["t"] - lt)):
                    best = item
        if best:
            best["parts"].append((lc, ls))

    def joined(item, start_at=None):
        length = max(len(s) for c, s in item["parts"])
        out = np.zeros(length)
        for c, s in item["parts"]:
            out[: len(s)] += s
        return out

    crescendos = sorted(t for c, t, s, e in plays if c == "CrescendoBloom")
    ducked = lambda t: any(0 <= t - c < 0.9 for c in crescendos)
    print("(each building's median and max over its strikes outside a Crescendo's 0.9 s duck; the others in brackets)")
    print(f"{'building':22} {'kind':6} {'strikes':>7} {'median':>7} {'max':>6} {'phone':>6} {'p.max':>6} {'<250 Hz':>7} {'centroid':>8}  layers")
    for c, (label, heavy) in BUILDINGS.items():
        every = strikes[c]
        # (a strike at the take's first frame was already playing when the probe started: its layers may be missed)
        items = [item for item in every if not ducked(item["t"]) and item["t"] > 0.05]
        if not items:
            print(f"{label:22} {'heavy' if heavy else 'light':6} {0:>7}")
            continue
        sounds = [joined(item) for item in items]
        full = [loudest(s) - tap for s in sounds]
        cut = [loudest(phone(s)) - tap_phone for s in sounds]
        allsound = np.concatenate(sounds)
        names = sorted({lc for item in items for lc, ls in item["parts"] if lc != c})
        print(f"{label:22} {'heavy' if heavy else 'light':6} {len(items):>7} {np.median(full):>+7.1f} {max(full):>+6.1f} "
              f"{np.median(cut):>+6.1f} {max(cut):>+6.1f} {100 * low_share(allsound):>6.0f}% {centroid(allsound):>7.0f}  {', '.join(names)} ({len(every) - len(items)})")
    whooshes = {}
    for c, t, s, e in plays:
        if c.startswith("AttackWhoosh"):
            whooshes.setdefault(c[len("AttackWhoosh"):], []).append((loudest(s) - tap, e.get("Distance") or 0))
    if whooshes:
        print("whooshes (at the listener, from the building):",
              ", ".join(f"{k} {np.median([l for l, d in v]):+.1f} dB at {np.median([d for l, d in v]):.0f} studs"
                        for k, v in sorted(whooshes.items())))
    thumps = [t for c, t, s, e in plays if c == "AttackThump"]
    phones = [t for c, t, s, e in plays if c.startswith("AttackPhone")]
    hits = sum(1 for c, t, s, e in plays if c in BUILDINGS)
    print(f"\nattack impacts: {hits} in {seconds - 2:.1f} s ({hits / (seconds - 2):.1f} a second), "
          f"whooshes {sum(1 for c, *_ in plays if c.startswith('AttackWhoosh'))}, thumps {len(thumps)}, phone layers {len(phones)}")

    def window_db(track, a, b):
        part = track[int(a * RATE): int(b * RATE)]
        return 10 * np.log10(max(np.mean(part ** 2), 1e-12)) if len(part) else -120

    for t in crescendos:
        lead = window_db(tracks["crescendo"] + tracks["rest"], t, t + 0.9)
        attacks = window_db(tracks["attacks"], t, t + 0.9)
        print(f"Crescendo at {t:5.2f} s: its bloom, chord and tap {lead:.1f} dB, the attacks {attacks:.1f} dB in the same "
              f"0.9 s: {lead - attacks:+.1f} dB on top")


if __name__ == "__main__":
    main()
