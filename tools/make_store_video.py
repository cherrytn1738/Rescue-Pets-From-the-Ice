"""make_store_video.py - edits the 30-second store video from the recorded storyboard takes into
store-assets/launch/video/store_video_christmas_v4.mp4 (H.264 High, 1920x1080, 60 fps, CRF 18, AAC 192 kbps, under
30.0 s) and VIDEO_FRAMES_v4.png (6 frames per shot). Shots 1-6 are v4's takes (tools/record_video_shots.py 1 3 4 5 6 2
--raw store-assets/launch/video/raw/v4: today's game, building attacks, the roulette's titles, the ladder climb); shots
7 and 8 are still v2's (raw/v2: nothing in them changed). The earlier versions (v2, the v3 beds, the Dec 5 one) and their
takes are kept; the script's history has their edits.
Re-runnable: the edit is all in the tables below.

    python tools/make_store_video.py            (the best take of each shot: where the game ran smoothest)
    python tools/make_store_video.py --take 6=2 --take 1=3
    python tools/make_store_video.py --music cozyB   (another bed from BEDS; the default is cozyA, "Winter Hearth")

What it does:
  - Lines each take up with its sound log: the white sync flash at VideoShots.FlashAt is found in the picture, and the log
    has the clock time it went on, so every logged sound and every reveal timeline point lands on its frame.
  - Cuts on a 126 bpm grid (v2's "Jingle Bells"). Shot 6 (the real roulette) keeps its result whole: jump cuts only
    in the build-up (the tremble, the first roulette steps), never in the ladder's climb or after the landing.
  - The soundtrack is rebuilt from the game's own ogg files (store-assets/audio): every logged sound at its logged
    volume and speed (3D sounds by their distance, as Roblox's inverse roll-off), the hook's riser into shot 2 (the
    grand reveal's own riser), and the music bed (BEDS: "Winter Hearth" by default, as v3_cozyA) mixed exactly as v3
    did: its level set against "Jingle Bells" laid on this edit as v2 laid it (so music and game sounds sit as in v2),
    the game's own duck under the roulette (the music's volume logged every frame), more under the Rhythm Streak, in
    over the first second and out over the end card. The dark tower's eruption boom lands on a beat. Peaks under -1 dBFS.
  - v4's takes carry the recorder's frame code (bottom left, 13 squares): covered with ffmpeg's delogo.
  - Text: three overlays in the game's UI font (Fredoka One), white with a thick dark outline, in the bottom third, in on
    a beat; the end card's title over a still of a glowing ice block. A light grade only (contrast and saturation).
  - Self-checks: the length, the audio peak, and every 10th frame for the sync flash and the DEBUG/ADMIN buttons'
    colours at the right edge.
"""
import argparse, glob, json, os, re, shutil, subprocess, sys
import numpy as np
import soundfile
from scipy import signal
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
VIDEO = os.path.join(ROOT, "store-assets", "launch", "video")
RAW = os.path.join(VIDEO, "raw", "v4")  # (tools/record_video_shots.py 1 3 4 5 6 2 --raw store-assets/launch/video/raw/v4)
RAW_V2 = os.path.join(VIDEO, "raw", "v2")
RAW_FOR = {7: RAW_V2, 8: RAW_V2}  # (the shots kept from v2)
WORK = os.path.join(RAW, "work")
AUDIO = os.path.join(ROOT, "store-assets", "audio")
OUT = os.path.join(VIDEO, "store_video_christmas_v4.mp4")
SHEET = os.path.join(VIDEO, "VIDEO_FRAMES_v4.png")
# the recorder's frame code (record_video_shots.py CODE: 13 squares of 6 px every 8 px, 2 px from the left and bottom)
DELOGO = "delogo=x=1:y=1064:w=113:h=15"
FPS = 60
W, H = 1920, 1080
RATE = 48000

BPM = 126
BEAT = 60 / BPM
BAR = 4 * BEAT
# the reference for the bed's level (v2's music): "Jingle Bells" from bar 35 (the last chorus) from shot 2 on, then its
# final bar 50 ("sleigh", G) for the end card, as v2 laid it
MUSIC = os.path.join(AUDIO, "music", "ChristmasPlaza.ogg")
MUSIC_VOLUME = 0.35  # (AudioConfig.EventMusic.Christmas.Plaza)
MUSIC_IN_BEAT = 5  # (shot 2's first beat: the hook's riser ends there)
MUSIC_FROM_BAR, MUSIC_END_BAR = 35, 50
END_BEATS = 62.9  # 29.95 s

# shot -> (first beat, beats, the take's time at the cut in (s from the shot's t = 0), or "auto")
SHOTS = {
    1: (0, 5, -0.2),
    2: (5, 8, "auto"),  # the Rhythm Streak: its Crescendo on the shot's 6th beat, ~1.4 s left for the x3 and the big number
    3: (13, 8, "auto"),  # the final tap, the roulette's steps with their titles, the result and its "1 in X" (shot3_in)
    4: (21, 8, "auto"),  # the post rising, then four pecks, one per tier (shot4_in)
    5: (29, 7, "auto"),  # the eruption's boom on the second beat (the strikes just before), the banner, the sunbeam
    6: (36, 20, "auto"),  # segments from the reveal's timeline (shot6_segments)
    7: (56, 3, 0.4),
    8: (59, END_BEATS - 59, 1.2),  # a still
}
CRESCENDO_SOUND, CRESCENDO_BEAT = "CrescendoBloom", 5  # (shot 2: the Crescendo's sound, on this beat of the shot)
OVERLAYS = {1: "Break the ice", 3: "Rescue the creatures inside", 4: "Build and evolve"}
# an overlay's last second in its shot (default: to the cut); shot 3's goes before the reveal's name comes up beneath it
OVERLAY_UNTIL = {3: "Reveal"}
TITLE = "Rescue Pets From the Ice"
FONT = (glob.glob(os.path.join(os.environ.get("LOCALAPPDATA", ""), "Roblox", "Versions", "*", "content", "fonts", "FredokaOne-Regular.ttf"))
        or [r"C:\Windows\Fonts\seguibl.ttf"])[0]
RISER = ("GrandRiserMythic", 0.75)
# the dark tower erupting (BuildMoments plays its boom, CometLand, at EffectsConfig.DarkTower.Rise.EruptAt): found in
# the take's log, else the server's "Built" at 0 + BuildMoments' 0.1 s + EruptAt 1.35
ERUPT_SOUND, ERUPT_AT = "CometLand", 1.45
GRADE = "eq=contrast=1.04:saturation=1.06"
# shot 5 a little brighter: the tower's rise darkens the sky for its first 3.6 s (EffectsConfig.DarkTower.Rise.Darken),
# which v2 showed far too dark; a lift of the mid-tones only, nothing on screen changed
GRADE_FOR = {5: "eq=contrast=1.04:saturation=1.12:gamma=1.25:brightness=0.03"}

# The music bed (--music NAME, default cozyA: v3_cozyA's). Every game sound is normalised as v2 did (against "Jingle
# Bells" laid on this edit), so the bed sits `Level` dB under where v2's music would be (measured over the same stretch),
# comes in over the first second and goes out over the end card, takes the game's own duck under the roulette (shot 6)
# and `Shot2` dB more under the Rhythm Streak (shot 2: the hammer's marimba climbs C4..C5 in C major and the Crescendo is
# a C major chord; tools/music_key.py measures a bed's key, "off C major" its share of notes outside the scale).
# Creator Store tracks have no file to read: they are recorded from Studio's playback (tools/record_loopback.py with
# tools/studio/music_take.luau: two takes that must match, so nothing else on the PC gets in) into raw/music/.
MUSIC_RAW = os.path.join(VIDEO, "raw", "music")
BEDS = {
    # "Winter Hearth (Cozy Piano & Strings)", Creator Store (DistroKid), from 20 s in: G/C pitches, in tune (+1 cent),
    # 12% off C major
    "cozyA": dict(Title="Winter Hearth (Cozy Piano & Strings)", AssetId=100446674729390,
                  File=os.path.join(MUSIC_RAW, "cand_100446674729390.wav"), From=0.0, Level=-1.0, Shot2=-3.0),
    # "O Christmas Tree", the game's own plot carol (AudioConfig.EventMusic.Christmas.Plot: music box and felt piano),
    # from its first bar: G major, A440, 10% off C major
    "cozyB": dict(Title="O Christmas Tree (the game's own: ChristmasPlot)", AssetId=139543942528193,
                  File=os.path.join(AUDIO, "music", "ChristmasPlot.ogg"), From=0.0, Level=-1.0, Shot2=-3.0),
    # "Merry Christmas 30", Creator Store (APM, Juice Music: a minimal orchestral "We Wish You a Merry Christmas"), from
    # its start: G major, +2 cents, 19% off C major (its F# against the streak's F): further under the streak
    "cozyC": dict(Title="Merry Christmas 30", AssetId=1840028974,
                  File=os.path.join(MUSIC_RAW, "cand_1840028974.wav"), From=0.0, Level=-1.0, Shot2=-7.0),
}
BED_FADE_IN = 1.0


def ffmpeg_exe(name="ffmpeg"):
    found = shutil.which(name)
    if found:
        return found
    for folder, _, files in os.walk(os.path.join(os.environ.get("LOCALAPPDATA", ""), "ffmpeg")):
        if name + ".exe" in files:
            return os.path.join(folder, name + ".exe")
    sys.exit("ffmpeg isn't installed: winget install --id Gyan.FFmpeg -e")


FFMPEG, FFPROBE = ffmpeg_exe(), ffmpeg_exe("ffprobe")


def run(command):
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode != 0:
        print(result.stderr[-3000:])
        sys.exit("ffmpeg failed")
    return result


# ------------------------------------------------------------------------------------------------- the takes

def sound_files():
    """rbxassetid -> the ogg, from AudioConfig.Files."""
    text = open(os.path.join(ROOT, "src", "replicated", "AudioConfig.luau"), encoding="utf-8").read()
    files = {}
    for name, number in re.findall(r"^\s*(\w+) = id\((\d+)\),", text, re.M):
        path = os.path.join(AUDIO, name + ".ogg")
        if os.path.exists(path):
            files["rbxassetid://" + number] = path
    return files


def find_flash(video):
    proc = subprocess.run([FFMPEG, "-v", "error", "-t", "2.5", "-i", video, "-vf", f"fps={FPS},scale=64:36,format=gray", "-f", "rawvideo", "-"],
                          capture_output=True)
    frames = np.frombuffer(proc.stdout, dtype=np.uint8).reshape(-1, 36 * 64)
    means = frames.mean(axis=1)
    white = np.where(means > 235)[0]
    return (int(white[0]), int(white[-1])) if len(white) else (None, None)


class Take:
    def __init__(self, video):
        self.video = video
        meta = json.load(open(video[:-4] + ".json", encoding="utf-8"))
        self.log = meta["log"] or {}
        self.zero = self.log.get("Zero", 0)
        self.events = self.log.get("Events", [])
        first, last = find_flash(video)
        flash = next((e for e in self.events if e.get("Kind") == "Mark" and e.get("Name") == "Flash"), None)
        if first is None or flash is None:
            raise ValueError(f"{os.path.basename(video)}: no sync flash")
        self.flash_last = last
        self.coded = "frame_codes" in meta  # (a v4 take: the recorder's frame code in its bottom-left corner)
        # video seconds = shot seconds + offset
        self.offset = first / FPS - (flash["At"] - self.zero)
        # the game's own frame rate during the take (the music's volume is logged every frame): the smoothest take wins
        samples = self.log.get("Music", [])
        span = samples[-1]["At"] - samples[0]["At"] if len(samples) > 1 else 0
        self.game_fps = (len(samples) - 1) / span if span > 0 else 0

    def v(self, t):
        return t + self.offset

    def t_of(self, clock):
        return clock - self.zero

    def marks(self, name):
        return [e for e in self.events if e.get("Kind") == "Mark" and e.get("Name") == name]

    def plays(self):
        return [e for e in self.events if e.get("Kind") == "Play"]


def pick_takes(overrides):
    takes = {}
    for shot in SHOTS:
        found = []
        for video in sorted(glob.glob(os.path.join(RAW_FOR.get(shot, RAW), f"shot{shot}_take*.mp4"))):
            try:
                take = Take(video)
            except (ValueError, OSError, json.JSONDecodeError) as problem:
                print("  skipped:", problem)
                continue
            number = int(re.search(r"take(\d+)", video).group(1))
            found.append((number, take))
        if not found:
            sys.exit(f"no usable take of shot {shot}")
        if shot in overrides:
            chosen = next(t for n, t in found if n == overrides[shot])
        else:
            chosen = max(found, key=lambda pair: (round(pair[1].game_fps, 1), -pair[0]))[1]
        print(f"  shot {shot}: {os.path.basename(chosen.video)} (the game at {chosen.game_fps:.1f} fps; of {len(found)} takes)")
        takes[shot] = chosen
    return takes


# ------------------------------------------------------------------------------------------------- the edit

def shot6_segments(take, beats):
    """The roulette in beats: the tap and the tremble (1.5 beats), the burst and the first steps (2), then from the
    last steps before the tease through the slam, the ladder's climb, the rise and the 1 in X (the rest), unbroken."""
    line_mark = take.marks("RevealLine")[0]
    begin = take.t_of(line_mark["At"])
    line = line_mark["Data"]["Line"]
    tap = take.t_of(take.marks("Tap")[0]["At"])
    a = (tap - 0.12, 1.5 * BEAT)
    b = (begin + line["Break"] - 0.35, 2 * BEAT)
    rest = beats * BEAT - a[1] - b[1]
    c = (begin + line["NearMiss"] - 0.35, rest)
    slam = begin + line["Slam"]
    leave = begin + line["Leave"]
    print(f"  shot 6: tap {tap:.2f}, break {begin + line['Break']:.2f}, tease {begin + line['Tease']:.2f}, slam {slam:.2f}, "
          f"reveal {begin + line['Reveal']:.2f}, leave {leave:.2f}; the result kept {c[0]:.2f}-{c[0] + c[1]:.2f}")
    if c[0] + c[1] > leave + 0.3:
        print("  (the last segment runs past the bars leaving)")
    if c[0] + c[1] < begin + line["Reveal"] + 1.2:
        sys.exit("shot 6: the cut would leave before the result has shown for 1.2 s")
    return [a, b, c]


def shot3_in(take):
    """The final tap a moment after the cut; the rest is the reveal as the game plays it."""
    taps = take.marks("Tap")
    if not taps:
        sys.exit(f"shot 3: no tap in {os.path.basename(take.video)}")
    return take.t_of(taps[0]["At"]) - 0.15


def shot4_in(take, beats):
    """The cut ends 0.55 s after the last peck's launch (its contact about 0.34 s after it, then the chips); every peck
    in the cut, the first post still rising."""
    attacks = [take.t_of(m["At"]) for m in take.marks("Attack") if (m.get("Data") or {}).get("Started")]
    if len(attacks) < 4:
        sys.exit(f"shot 4: {len(attacks)} pecks started in {os.path.basename(take.video)} (4 wanted)")
    t_in = max(0.2, attacks[-1] + 0.55 - beats * BEAT)
    print(f"  shot 4: pecks launched at {', '.join(f'{a:.2f}' for a in attacks)}; cut {t_in:.2f}-{t_in + beats * BEAT:.2f}")
    if attacks[0] < t_in:
        sys.exit("shot 4: the first peck would be cut")
    return t_in


def plan(takes):
    """[(shot, take, t_in, seconds, at)] in the video's order; at = where it lands (s)."""
    pieces = []
    for shot, (first, beats, t_in) in SHOTS.items():
        take = takes[shot]
        at = first * BEAT
        if shot == 6:
            for t0, seconds in shot6_segments(take, beats):
                pieces.append((shot, take, t0, seconds, at))
                at += seconds
            continue
        if t_in == "auto" and shot == 3:
            t_in = shot3_in(take)
        if t_in == "auto" and shot == 4:
            t_in = shot4_in(take, beats)
        if t_in == "auto" and shot == 2:  # the Crescendo on its beat (its taps on the music's grid, so every contact is)
            blooms = [take.t_of(e["At"]) for e in take.plays() if e.get("Name") == CRESCENDO_SOUND]
            if not blooms:
                sys.exit(f"shot 2: no Crescendo in {os.path.basename(take.video)}")
            t_in = blooms[0] - CRESCENDO_BEAT * BEAT
        if t_in == "auto":  # shot 5: the eruption's boom lands on the second beat
            booms = [take.t_of(e["At"]) for e in take.plays() if e.get("Name") == ERUPT_SOUND and take.t_of(e["At"]) > 0.5]
            t_in = (booms[0] if booms else ERUPT_AT) - BEAT
        pieces.append((shot, take, t_in, beats * BEAT, at))
    return pieces


# ------------------------------------------------------------------------------------------------- pictures

def outlined_text(text, size, fill_top=(255, 255, 255), fill_bottom=(255, 255, 255), stroke=None, canvas=(W, H), y=0.8):
    font = ImageFont.truetype(FONT, size)
    stroke = stroke or max(4, size // 9)
    layer = Image.new("RGBA", canvas, (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    box = draw.textbbox((0, 0), text, font=font, stroke_width=stroke)
    width, height = box[2] - box[0], box[3] - box[1]
    x0 = (canvas[0] - width) // 2 - box[0]
    y0 = int(canvas[1] * y - height / 2) - box[1]
    # a soft shadow, the dark outline, then the fill (a vertical gradient)
    shadow = Image.new("RGBA", canvas, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).text((x0 + size // 18, y0 + size // 12), text, font=font, fill=(10, 20, 45, 150), stroke_width=stroke,
                                stroke_fill=(10, 20, 45, 150))
    layer.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(size // 16)))
    draw.text((x0, y0), text, font=font, fill=(18, 30, 64, 255), stroke_width=stroke, stroke_fill=(18, 30, 64, 255))
    mask = Image.new("L", canvas, 0)
    ImageDraw.Draw(mask).text((x0, y0), text, font=font, fill=255)
    gradient = Image.new("RGBA", canvas)
    top, bottom = y0 + box[1], y0 + box[3]
    column = np.zeros((canvas[1], 4), dtype=np.uint8)
    for row in range(canvas[1]):
        k = min(1, max(0, (row - top) / max(1, bottom - top)))
        column[row, :3] = [int(fill_top[i] + (fill_bottom[i] - fill_top[i]) * k) for i in range(3)]
        column[row, 3] = 255
    gradient = Image.fromarray(np.repeat(column[:, None, :], canvas[0], axis=1), "RGBA")
    layer.paste(gradient, (0, 0), mask)
    return layer, height


def make_pictures(takes):
    os.makedirs(WORK, exist_ok=True)
    paths = {}
    for shot, text in OVERLAYS.items():
        layer, height = outlined_text(text, 92, y=0.8)
        assert height >= 0.04 * H, "overlay text at least 4% of the frame height"
        path = os.path.join(WORK, f"overlay{shot}.png")
        layer.save(path)
        paths[shot] = path
    # the end card: the still (a glowing ice block, the shot 8 take) under the title, in the UI's icy look
    take = takes[8]
    still = os.path.join(WORK, "endcard_still.png")
    run([FFMPEG, "-v", "error", "-y", "-ss", f"{take.v(SHOTS[8][2]):.3f}", "-i", take.video, "-frames:v", "1", still])
    base = Image.open(still).convert("RGBA")
    base = Image.alpha_composite(base, Image.new("RGBA", base.size, (8, 14, 40, 70)))  # (a touch darker, for the title)
    title, _ = outlined_text(TITLE, 118, fill_top=(255, 255, 255), fill_bottom=(170, 225, 255), y=0.5)
    card = Image.alpha_composite(base, title).convert("RGB")
    path = os.path.join(WORK, "endcard.png")
    card.save(path)
    paths["end"] = path
    return paths


# ------------------------------------------------------------------------------------------------- sound

def load(path, cache={}):
    if path not in cache:
        data, rate = soundfile.read(path, always_2d=True)
        data = data.mean(axis=1) if data.shape[1] > 1 else data[:, 0]
        if rate != RATE:
            data = signal.resample_poly(data, RATE, rate)
        cache[path] = data.astype(np.float64)
    return cache[path]


def at_speed(sound, speed):
    if abs(speed - 1) < 1e-3:
        return sound
    return signal.resample(sound, max(1, int(len(sound) / speed)))


def place(track, sound, at, until=None, fade=0.03):
    start = int(round(at * RATE))
    if start < 0:
        sound = sound[-start:]
        start = 0
    if until is not None:
        stop = int(round(until * RATE)) - start
        if stop <= 0:
            return
        if len(sound) > stop:
            sound = sound[:stop].copy()
            n = min(len(sound), int(fade * RATE))
            if n > 0:
                sound[-n:] *= np.linspace(1, 0, n)
    end = min(len(track), start + len(sound))
    if end > start:
        track[start:end] += sound[: end - start]


def music_track(length, duck):
    music, rate = soundfile.read(MUSIC, always_2d=True)
    music = signal.resample_poly(music, RATE, rate) if rate != RATE else music
    music = music.astype(np.float64)
    track = np.zeros((length, 2))
    t_in = MUSIC_IN_BEAT * BEAT
    end_card = SHOTS[8][0] * BEAT
    first = int((MUSIC_FROM_BAR - 1) * BAR * RATE)
    part = music[first: first + int((end_card - t_in) * RATE)]
    s0 = int(t_in * RATE)
    track[s0: s0 + len(part)] += part
    last = int((MUSIC_END_BAR - 1) * BAR * RATE)
    tail = music[last: last + (length - int(end_card * RATE))].copy()
    x = 12 * RATE // 1000  # (a 12 ms crossfade at the splice)
    e0 = int(end_card * RATE)
    track[e0 - x: e0] *= np.linspace(1, 0, x)[:, None]
    tail[:x] *= np.linspace(0, 1, x)[:, None]
    track[e0: e0 + len(tail)] += tail
    fade = int(0.35 * RATE)
    track[-fade:] *= np.linspace(1, 0, fade)[:, None]
    return track * MUSIC_VOLUME * duck[:, None]


def stretch_ramp(length, a, b, db, ramp=0.3):
    """A gain curve: 1, then `db` from a to b (s), eased in and out over `ramp` s."""
    curve = np.ones(length)
    t = np.arange(length) / RATE
    low = 10 ** (db / 20)
    k = np.clip(np.minimum((t - (a - ramp)) / ramp, ((b + ramp) - t) / ramp), 0, 1)
    k = 0.5 - 0.5 * np.cos(np.pi * k)
    return curve + (low - 1) * k


def bed_track(bed, length, duck, reference):
    """The bed: from its recording, faded in over the first second and out over the end card, at `Level` dB under
    v2's music (RMS over shots 2-7), with the game's reveal duck and its extra duck under the streak."""
    data, rate = soundfile.read(bed["File"], always_2d=True)
    data = data.astype(np.float64)
    if rate != RATE:
        data = signal.resample_poly(data, RATE, rate)
    if data.shape[1] == 1:
        data = np.repeat(data, 2, axis=1)
    part = data[int(bed["From"] * RATE):][:length]
    track = np.zeros((length, 2))
    track[: len(part)] = part
    end = len(part)
    fade_in = int(BED_FADE_IN * RATE)
    track[:fade_in] *= (np.linspace(0, 1, fade_in) ** 2)[:, None]
    card = int(SHOTS[8][0] * BEAT * RATE)
    stop = min(end, length)
    if stop > card:
        track[card:stop] *= np.linspace(1, 0, stop - card)[:, None] ** 1.5
    a, b = int(MUSIC_IN_BEAT * BEAT * RATE), card
    level = np.sqrt(np.mean(track[a:b] ** 2))
    track *= reference / level * 10 ** (bed["Level"] / 20)
    shot2 = SHOTS[2][0] * BEAT, (SHOTS[2][0] + SHOTS[2][1]) * BEAT
    return track * (duck * stretch_ramp(length, shot2[0], shot2[1], bed["Shot2"]))[:, None]


def soundtrack(takes, pieces, length, bed=None):
    files = sound_files()
    sfx = np.zeros(length)
    duck = np.ones(length)
    for shot, take, t0, seconds, at in pieces:
        end = at + seconds
        group = (take.log.get("Groups") or {}).get("SFX", 1)
        last_cut = (shot != 6) or (t0 == max(p[2] for p in pieces if p[0] == 6))
        for event in take.plays():
            t = take.t_of(event["At"])
            if not (t0 - 4 <= t < t0 + seconds):
                continue
            path = files.get(event.get("Id"))
            if not path:
                continue
            sound = load(path)
            start_at = event.get("StartAt") or 0
            sound = sound[int(start_at * RATE):]
            sound = at_speed(sound, event.get("Speed") or 1)
            gain = (event.get("Volume") or 0.5) * group
            if "Distance" in event:  # (a 3D sound: Roblox's inverse roll-off, silent past its max)
                d, near, far = event["Distance"], event.get("RollOffMin") or 12, event.get("RollOffMax") or 160
                gain *= 0 if d > far else min(1, near / max(d, 1e-3))
            # (cut with the picture: a quick fade at a jump cut inside shot 6, a softer one at a shot's end)
            place(sfx, sound * gain, at + (t - t0), until=end, fade=0.03 if shot == 6 and not last_cut else 0.25)
        if shot in (3, 6):  # the full reveals' own duck: the music's volume each frame, against its level before the tap
            samples = [(take.t_of(s["At"]), s["Volume"]) for s in take.log.get("Music", []) if s["Volume"] > 0]
            if samples:
                times = np.array([s[0] for s in samples])
                volumes = np.array([s[1] for s in samples])
                before = volumes[times < (take.t_of(take.marks("Tap")[0]["At"]) - 0.1)]
                full = np.median(before) if len(before) else volumes.max()
                a, b = int(at * RATE), int(end * RATE)
                clock = t0 + (np.arange(a, b) / RATE - at)
                duck[a:b] = np.clip(np.interp(clock, times, volumes / full), 0, 1)
    # the hook: the riser into the music's entry
    riser = load(os.path.join(AUDIO, RISER[0] + ".ogg")) * RISER[1]
    place(sfx, riser, MUSIC_IN_BEAT * BEAT - len(riser) / RATE)
    jingle = music_track(length, duck)
    mix = jingle + sfx[:, None]
    peak = np.max(np.abs(mix))
    target = 10 ** (-1.5 / 20)
    scale = target / peak  # (v2's: a new bed keeps it, so every game sound stays exactly as loud as in v2)
    if bed is None:
        mix *= scale
        return mix, 20 * np.log10(np.max(np.abs(mix)))
    a, b = int(MUSIC_IN_BEAT * BEAT * RATE), int(SHOTS[8][0] * BEAT * RATE)
    undocked = music_track(length, np.ones(length))
    reference = np.sqrt(np.mean(undocked[a:b] ** 2))
    music = bed_track(bed, length, duck, reference)
    mix = (music + sfx[:, None]) * scale
    peak = np.max(np.abs(mix))
    if peak > 10 ** (-1.0 / 20):  # (never louder than v2's ceiling: the bed comes down, the game sounds don't)
        print(f"  (the bed peaks the mix at {20 * np.log10(peak):.2f} dBFS: brought down)")
        for _ in range(40):
            music *= 10 ** (-0.25 / 20)
            mix = (music + sfx[:, None]) * scale
            if np.max(np.abs(mix)) <= 10 ** (-1.0 / 20):
                break
    music_db = 20 * np.log10(np.sqrt(np.mean((music * scale)[a:b] ** 2)) / np.sqrt(np.mean((jingle * scale)[a:b] ** 2)))
    print(f"  bed {bed['Title']}: {music_db:+.1f} dB against v2's music (RMS, shots 2-7, ducks included)")
    return mix, 20 * np.log10(np.max(np.abs(mix)))


# ------------------------------------------------------------------------------------------------- the render

def render(pieces, pictures, wav):
    inputs, filters, labels = [], [], []
    count = 0

    def add(*args):
        nonlocal count
        inputs.extend(args)
        count += 1
        return count - 1

    videos = {}
    for shot, take, t0, seconds, at in pieces:
        if shot != 8 and take.video not in videos:
            videos[take.video] = add("-i", take.video)
    end_input = add("-loop", "1", "-framerate", str(FPS), "-i", pictures["end"])
    overlay_inputs = {shot: add("-loop", "1", "-framerate", str(FPS), "-i", pictures[shot]) for shot in OVERLAYS}
    audio_input = add("-i", wav)
    total_frames = int(round(END_BEATS * BEAT * FPS))
    frame_at = 0
    for n, (shot, take, t0, seconds, at) in enumerate(pieces):
        frames = int(round((at + seconds) * FPS)) - int(round(at * FPS))
        if n == len(pieces) - 1:
            frames = total_frames - frame_at
        if shot == 8:
            filters.append(f"[{end_input}:v]trim=end_frame={frames},setpts=PTS-STARTPTS,format=yuv420p[p{n}]")
        else:
            start = int(round(take.v(t0) * FPS))
            assert start > take.flash_last + 3, f"shot {shot}: the cut would show the sync flash"
            # (fps first: a take's frames on the 60 fps grid by their timestamps, as find_flash counts them)
            cover = DELOGO + "," if take.coded else ""
            chain = (f"[{videos[take.video]}:v]fps={FPS},trim=start_frame={start}:end_frame={start + frames},setpts=PTS-STARTPTS,"
                     f"{cover}{GRADE_FOR.get(shot, GRADE)},format=yuv420p")
            if shot in OVERLAYS:
                o = overlay_inputs[shot]
                fade_out = frames / FPS - 0.2
                if OVERLAY_UNTIL.get(shot) == "Reveal":  # (out 0.35 s before the reveal's name)
                    mark = take.marks("RevealLine")[0]
                    fade_out = min(fade_out, take.t_of(mark["At"]) + mark["Data"]["Line"]["Reveal"] - t0 - 0.35 - 0.18)
                filters.append(f"[{o}:v]trim=end_frame={frames},setpts=PTS-STARTPTS,format=rgba,fade=t=in:st=0.05:d=0.15:alpha=1,"
                               f"fade=t=out:st={fade_out:.3f}:d=0.18:alpha=1[o{n}]")
                filters.append(f"{chain}[b{n}]")
                filters.append(f"[b{n}][o{n}]overlay=0:0:format=auto[p{n}]")
            else:
                filters.append(f"{chain}[p{n}]")
        labels.append(f"[p{n}]")
        frame_at += frames
    filters.append("".join(labels) + f"concat=n={len(labels)}:v=1:a=0,fps={FPS}[v]")
    command = [FFMPEG, "-v", "error", "-y", *inputs, "-filter_complex", ";".join(filters), "-map", "[v]", "-map", f"{audio_input}:a",
               "-c:v", "libx264", "-profile:v", "high", "-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p", "-r", str(FPS),
               "-c:a", "aac", "-b:a", "192k", "-ar", str(RATE), "-t", f"{total_frames / FPS:.4f}", "-movflags", "+faststart", OUT]
    run(command)


# ------------------------------------------------------------------------------------------------- checks

def probe():
    info = json.loads(run([FFPROBE, "-v", "error", "-print_format", "json", "-show_format", "-show_streams", OUT]).stdout)
    video = next(s for s in info["streams"] if s["codec_type"] == "video")
    audio = next(s for s in info["streams"] if s["codec_type"] == "audio")
    return info, video, audio


def frames_of(times, size=(320, 180)):
    out = []
    for t in times:
        raw = subprocess.run([FFMPEG, "-v", "error", "-ss", f"{t:.3f}", "-i", OUT, "-frames:v", "1", "-vf", f"scale={size[0]}:{size[1]}",
                              "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
        out.append(Image.frombytes("RGB", size, raw) if len(raw) == size[0] * size[1] * 3 else Image.new("RGB", size))
    return out


def contact_sheet(pieces):
    shots = {}
    for shot, take, t0, seconds, at in pieces:
        shots.setdefault(shot, [at, at + seconds])
        shots[shot][1] = at + seconds
    tile = (320, 180)
    label_w = 70
    sheet = Image.new("RGB", (label_w + 6 * tile[0], len(shots) * tile[1]), (20, 24, 36))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.truetype(FONT, 26)
    for row, (shot, (a, b)) in enumerate(sorted(shots.items())):
        times = [a + (b - a) * (i + 0.5) / 6 for i in range(6)]
        for col, frame in enumerate(frames_of(times, tile)):
            sheet.paste(frame, (label_w + col * tile[0], row * tile[1]))
        draw.text((12, row * tile[1] + 70), str(shot), font=font, fill=(255, 255, 255))
    sheet.save(SHEET)


def check_frames():
    """Every 10th frame: no sync flash, no DEBUG/ADMIN button colours at the right edge."""
    proc = subprocess.run([FFMPEG, "-v", "error", "-i", OUT, "-vf", f"fps={FPS // 10},scale=480:270",
                           "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True)
    frames = np.frombuffer(proc.stdout, dtype=np.uint8).reshape(-1, 270, 480, 3).astype(int)
    problems = []
    for i, f in enumerate(frames):
        if f.mean() > 235:
            problems.append(f"frame {i * 10}: white (the sync flash?)")
        edge = f[60:130, 440:478]  # (where the DEBUG and ADMIN buttons sit, scaled)
        purple = ((edge[:, :, 0] > 120) & (edge[:, :, 1] < 80) & (edge[:, :, 2] > 190)).sum()
        red = ((edge[:, :, 0] > 190) & (edge[:, :, 1] < 70) & (edge[:, :, 2] < 80)).sum()
        if purple > 150 or red > 150:
            problems.append(f"frame {i * 10}: a DEBUG/ADMIN-coloured patch at the right edge")
    return len(frames), problems


def check_only():
    checked, problems = check_frames()
    print(f"{checked} frames checked (every 10th): {'no problems' if not problems else problems}")


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--take", action="append", default=[], help="SHOT=TAKE: use that take")
    parser.add_argument("--music", choices=sorted(BEDS), default="cozyA", help="the music bed (BEDS)")
    args = parser.parse_args()
    overrides = {int(a): int(b) for a, b in (item.split("=") for item in args.take)}
    print("takes:")
    takes = pick_takes(overrides)
    pieces = plan(takes)
    length = int(round(END_BEATS * BEAT * RATE))
    print("pictures, sound...")
    pictures = make_pictures(takes)
    mix, peak_db = soundtrack(takes, pieces, length, BEDS[args.music])
    wav = os.path.join(WORK, "soundtrack.wav")
    soundfile.write(wav, mix.astype(np.float32), RATE, subtype="FLOAT")
    print("render...")
    render(pieces, pictures, wav)
    info, video, audio = probe()
    duration = float(info["format"]["duration"])
    size = os.path.getsize(OUT)
    contact_sheet(pieces)
    checked, problems = check_frames()
    print(f"\n{os.path.relpath(OUT, ROOT)}: {duration:.3f} s, {size / 1e6:.1f} MB, {video['codec_name']} {video.get('profile')} "
          f"{video['width']}x{video['height']} {video['r_frame_rate']} fps, {audio['codec_name']} {int(audio.get('bit_rate', 0)) // 1000} kbps")
    print(f"audio peak {peak_db:.2f} dBFS; {checked} frames checked (every 10th): {'no problems' if not problems else problems}")
    print(f"{'OK' if duration < 30.0 and peak_db < -1 and not problems else 'CHECK'}: under 30 s, peaks under -1 dBFS, clean frames")


if __name__ == "__main__":
    main()
