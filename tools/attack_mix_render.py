"""Render what the player hears at their block from a Play's logged sounds, and measure the building attacks against
the tap.

    python tools/attack_mix_render.py EVENTS.json [OUT.ogg]

EVENTS.json is tools/studio/attack_sound_probe.luau's answer with EVENTS_OVERRIDE = true (solo Play on the maxed
plot; e.g. TIER_OVERRIDE = 5 TAP_OVERRIDE = 'All' SECONDS_OVERRIDE = 12: tapping about 9 a second, through
Crescendos). Each logged play is mixed from the game's own ogg (store-assets/audio/, found by its SoundId through
store-assets/audio/upload_manifest.json) at its Volume x its SoundGroup's volume, its PlaybackSpeed (pitch and length
together, as Roblox plays it) and, for a 3D sound, Roblox's roll-off at its logged distance from the camera (the
listener): Inverse = Min / distance past Min, Linear = straight down from Min to Max, silent past Max. Mono, the whole
mix scaled by one gain so its peak sits at -1 dBFS (the levels below are relative, so that gain cancels).

It is rendered from the game's own plays, not recorded from the speakers: a loopback would take in everything else the
PC plays and needs Studio in front.

Prints, for every building: its impacts' level at the listener (the loudest 50 ms of each play, median and max over its
plays) against the tap impact's median, and the share of its energy under 250 Hz (heavy against light); the attacks'
hits a second; and at each Crescendo, the Crescendo's sounds against the attacks in the same 0.9 s.
Default OUT: store-assets/audio/review/building_attacks_mix.ogg
"""
import json, os, sys
import numpy as np
import soundfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO = os.path.join(ROOT, "store-assets", "audio")
RATE = 44100
WINDOW = 0.05  # seconds: the loudness window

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


def main():
    path = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(AUDIO, "review", "building_attacks_mix.ogg")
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
    os.makedirs(os.path.dirname(out), exist_ok=True)
    # in blocks: libsndfile's Vorbis encoder overflows its stack on one big write
    with soundfile.SoundFile(out, "w", RATE, 1, format="OGG", subtype="VORBIS") as f:
        scaled = (mix * gain).astype(np.float32)
        for i in range(0, len(scaled), 4096):
            f.write(scaled[i:i + 4096])
    print(f"wrote {os.path.relpath(out, ROOT)}: {seconds - 2:.1f} s, {len(plays)} plays, tier {probe.get('Tier')}, "
          f"{probe.get('Taps')} taps; distances from the camera {probe.get('Distances')}")
    if missing:
        print("no file for:", ", ".join(sorted(missing)))

    taps = [loudest(s) for c, t, s, e in plays if c.startswith("Impact")]
    tap = float(np.median(taps))
    print(f"\ntap impact: median {tap:.1f} dB (the reference), {len(taps)} plays")
    print(f"{'building':22} {'kind':6} {'plays':>5} {'median':>7} {'max':>6}  {'<250 Hz':>7}  {'+thump <250 Hz':>14}")
    thumps = [(t, s) for c, t, s, e in plays if c == "AttackThump"]
    for c, (label, heavy) in BUILDINGS.items():
        mine = [(t, s) for cc, t, s, e in plays if cc == c]
        if not mine:
            print(f"{label:22} {'heavy' if heavy else 'light':6} {0:>5}")
            continue
        levels = [loudest(s) - tap for t, s in mine]
        joined = np.concatenate([s for t, s in mine])
        with_thump = joined
        if heavy:
            near = [s for t, s in thumps if any(abs(t - tt) < 0.06 for tt, _ in mine)]
            if near:
                with_thump = np.concatenate([joined] + near)
        print(f"{label:22} {'heavy' if heavy else 'light':6} {len(mine):>5} {np.median(levels):>+7.1f} {max(levels):>+6.1f}"
              f"  {100 * low_share(joined):>6.0f}%  {100 * low_share(with_thump):>13.0f}%")
    whooshes = {}
    for c, t, s, e in plays:
        if c.startswith("AttackWhoosh"):
            whooshes.setdefault(c[len("AttackWhoosh"):], []).append((loudest(s) - tap, e.get("Distance") or 0))
    if whooshes:
        print("whooshes (at the listener, from the building):",
              ", ".join(f"{k} {np.median([l for l, d in v]):+.1f} dB at {np.median([d for l, d in v]):.0f} studs"
                        for k, v in sorted(whooshes.items())))
    hits = sum(1 for c, t, s, e in plays if c in BUILDINGS)
    print(f"\nattack impacts: {hits} in {seconds - 2:.1f} s ({hits / (seconds - 2):.1f} a second), "
          f"whooshes {sum(1 for c, *_ in plays if c.startswith('AttackWhoosh'))}, thumps {len(thumps)}")

    def window_db(track, a, b):
        part = track[int(a * RATE): int(b * RATE)]
        return 10 * np.log10(max(np.mean(part ** 2), 1e-12)) if len(part) else -120

    crescendos = sorted(t for c, t, s, e in plays if c == "CrescendoBloom")
    for t in crescendos:
        lead = window_db(tracks["crescendo"] + tracks["rest"], t, t + 0.9)
        attacks = window_db(tracks["attacks"], t, t + 0.9)
        print(f"Crescendo at {t:5.2f} s: its bloom, chord and tap {lead:.1f} dB, the attacks {attacks:.1f} dB in the same "
              f"0.9 s: {lead - attacks:+.1f} dB on top")


if __name__ == "__main__":
    main()
