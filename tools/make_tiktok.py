"""make_tiktok.py - edits the three vertical TikTok clips from the TikTok shots' takes.

v2 (2026-12-17, today's game: the ladder climb, the rarer tiers, building attacks, the fast first rebirth): the takes
come from `python tools/record_video_shots.py --tiktok --raw store-assets/social/tiktok/raw/v2` (src/replicated/
VideoShots.luau shots 9-13; not in Git, like every .mp4; the first version's takes stay in raw/). Each clip is
1080x1920, 30 fps, H.264 + AAC, exported twice: <name>_v2_music.mp4 (the game's own music, its arrangements of
public-domain carols, and its sounds: never a catalog track) and <name>_v2_sfx.mp4 (the game's sounds only). Both
soundtracks are rebuilt from the take's own sound log (every Play the game made, with its volume, speed and distance,
and the music's volume each frame), from the game's own ogg files, as tools/make_store_video.py does. Each clip uses
the smoothest take of its shot (the game's frame rate during it) unless named (--take SHOT=N). The takes carry the
recorder's frame code (bottom left): covered with ffmpeg's delogo before scaling.

    python tools/make_tiktok.py            all three, then the frame sheet
    python tools/make_tiktok.py 2          one clip (and the sheet again)
    python tools/make_tiktok.py --take 9=3 1
    python tools/make_tiktok.py --sheet    the sheet only, from the clips on disk

Every caption is drawn inside TikTok's safe area (SAFE: not the top 10%, the bottom 20% or the right 15%) and the
script stops if one isn't. Every number in a caption comes from the game: the "1 in X" the reveal really showed (read
from the take's log), the Luck window's odds, the economy sim's save states (src/server/VideoStates.luau).
"""

import glob
import json
import os
import re
import subprocess
import sys

import numpy as np
import soundfile
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_store_video as store  # noqa: E402  (the takes, sync flash, sound files and placing)

ROOT = os.path.dirname(HERE)
OUT = os.path.join(ROOT, "store-assets", "social", "tiktok")
RAW = os.path.join(OUT, "raw", "v2")
WORK = os.path.join(RAW, "work")
SHEET = os.path.join(OUT, "TIKTOK_FRAMES_v2.png")
VERSION = "_v2"
AUDIO = os.path.join(ROOT, "store-assets", "audio")
ICON = os.path.join(ROOT, "store-assets", "launch", "icon_snow_bunny_ai.png")

W, H, FPS = 1080, 1920, 30
RATE = store.RATE
SAFE = (60, 192, 918, 1536)  # x0, y0, x1, y1: TikTok's buttons and text cover the rest
CX = (SAFE[0] + SAFE[2]) // 2
CARD_SECONDS = 2.0
SEARCH, CODE = "Rescue Pets From the Ice", "ICELAUNCH"

FONT = (glob.glob(os.path.join(os.environ.get("LOCALAPPDATA", ""), "Roblox", "Versions", "*", "content", "fonts", "LuckiestGuy-Regular.ttf"))
        or sys.exit("Luckiest Guy isn't installed with Roblox"))[0]
EMOJI = r"C:\Windows\Fonts\seguiemj.ttf"
INK = (255, 255, 255)
OUTLINE = (14, 24, 48)

# sounds of UI the takes hide (the HUD is off): the Book's "New!" card and its page turn
HIDDEN_UI_SOUNDS = {"BookNew", "BookPage"}


# ------------------------------------------------------------------------------------------------- the takes

CHOSEN = {}  # (--take SHOT=N)


def take(shot):
    """The take of a shot: the one named with --take, else the one where the game ran smoothest."""
    found = []
    for video in sorted(glob.glob(os.path.join(RAW, f"shot{shot}_take*.mp4"))):
        number = int(re.search(r"take(\d+)", video).group(1))
        if shot in CHOSEN and number != CHOSEN[shot]:
            continue
        try:
            found.append((number, store.Take(video)))
        except (ValueError, OSError, json.JSONDecodeError) as problem:
            print("  skipped:", problem)
    if not found:
        sys.exit(f"no usable take of shot {shot} in {RAW}")
    number, chosen = max(found, key=lambda pair: (round(pair[1].game_fps, 1), -pair[0]))
    print(f"  shot {shot}: take {number} (the game at {chosen.game_fps:.1f} fps; of {len(found)})")
    return chosen


def cover(t):
    """ffmpeg's delogo over the recorder's frame code (13 squares, 2 px from the left and bottom), or nothing."""
    if not t.coded:
        return ""
    height = getattr(t, "height", None)
    if height is None:
        info = json.loads(store.run([store.FFPROBE, "-v", "error", "-select_streams", "v:0", "-show_entries", "stream=height",
                                     "-of", "json", t.video]).stdout)
        height = t.height = int(info["streams"][0]["height"])
    return f"delogo=x=1:y={height - 16}:w=113:h=15,"


def texts(t, name=None):
    """The reveal's texts as the game showed them (VideoTools logs every TextLabel of the reveal)."""
    return [(e["Data"]["T"], e["Data"]["Text"]) for e in t.marks("Text") if name is None or e["Data"]["Name"] == name]


def frames(t, start, seconds, size):
    """The take's frames from shot time `start`, at 30 fps, scaled to `size` (w, h)."""
    w, h = size
    proc = subprocess.run([store.FFMPEG, "-v", "error", "-ss", f"{t.v(start):.3f}", "-t", f"{seconds + 0.2:.3f}", "-i", t.video,
                           "-vf", f"{cover(t)}fps={FPS},scale={w}:{h}:flags=lanczos", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                          capture_output=True)
    data = np.frombuffer(proc.stdout, dtype=np.uint8)
    count = len(data) // (w * h * 3)
    if count < round(seconds * FPS):
        sys.exit(f"{os.path.basename(t.video)}: only {count} frames from {start:.2f} s")
    return [Image.fromarray(data[i * w * h * 3:(i + 1) * w * h * 3].reshape(h, w, 3)) for i in range(round(seconds * FPS))]


# ------------------------------------------------------------------------------------------------- captions

def font(size):
    return ImageFont.truetype(FONT, size)


def emoji_image(char, size):
    """A colour emoji (Segoe UI Emoji), drawn on its own and scaled to `size` px tall."""
    f = ImageFont.truetype(EMOJI, 109)
    box = f.getbbox(char)
    im = Image.new("RGBA", (box[2] + 20, box[3] + 20))
    ImageDraw.Draw(im).text((10, 10), char, font=f, embedded_color=True)
    im = im.crop(im.getbbox())
    return im.resize((round(im.width * size / im.height), size), Image.LANCZOS)


def caption(lines, size, top, colour=INK, emoji=None, max_width=None, stroke=None, shadow=True):
    """A layer with centred lines of Luckiest Guy, white with a dark outline, the first line's top at `top`;
    `emoji` goes after the last line. Returns (layer, box)."""
    layer = Image.new("RGBA", (W, H))
    draw = ImageDraw.Draw(layer)
    stroke = stroke or max(4, size // 9)
    max_width = max_width or (SAFE[2] - SAFE[0])
    y = top
    box = [W, H, 0, 0]
    lines = [line.replace(" ", "  ") for line in lines]  # (Luckiest Guy's own space is narrow)
    for i, line in enumerate(lines):
        f = font(size)
        while draw.textlength(line, font=f) + 2 * stroke + (size * 1.3 if (emoji and i == len(lines) - 1) else 0) > max_width:
            size -= 2
            f = font(size)
        width = draw.textlength(line, font=f)
        icon = emoji_image(emoji, round(size * 0.95)) if (emoji and i == len(lines) - 1) else None
        total = width + (icon.width + size * 0.2 if icon else 0)
        x = CX - total / 2
        if shadow:
            draw.text((x + size * 0.05, y + size * 0.07), line, font=f, fill=(0, 0, 0, 110), stroke_width=stroke, stroke_fill=(0, 0, 0, 110))
        draw.text((x, y), line, font=f, fill=colour, stroke_width=stroke, stroke_fill=OUTLINE)
        b = draw.textbbox((x, y), line, font=f, stroke_width=stroke)
        if icon:
            ix, iy = round(x + width + size * 0.2), round(y + (b[3] - y) / 2 - icon.height / 2 - size * 0.05)
            layer.alpha_composite(icon, (ix, iy))
            b = (b[0], min(b[1], iy), ix + icon.width, max(b[3], iy + icon.height))
        box = [min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3])]
        y += round(size * 1.12)
    check_safe(box, lines)
    return layer, tuple(box)


def pill(text, size, top, fill, colour=INK):
    """A rounded label (PREVIEW, MINUTE 1): Luckiest Guy on a coloured pill with a dark rim."""
    layer = Image.new("RGBA", (W, H))
    draw = ImageDraw.Draw(layer)
    f = font(size)
    width = draw.textlength(text, font=f)
    pad_x, pad_y = size * 0.55, size * 0.28
    box = (round(CX - width / 2 - pad_x), round(top), round(CX + width / 2 + pad_x), round(top + size + 2 * pad_y))
    draw.rounded_rectangle(box, radius=(box[3] - box[1]) // 2, fill=fill, outline=OUTLINE, width=max(4, size // 10))
    draw.text((CX - width / 2, top + pad_y + size * 0.06), text, font=f, fill=colour, stroke_width=max(3, size // 14), stroke_fill=OUTLINE)
    check_safe(box, [text])
    return layer, box


def check_safe(box, what):
    if box[0] < SAFE[0] or box[1] < SAFE[1] or box[2] > SAFE[2] or box[3] > SAFE[3]:
        sys.exit(f"outside TikTok's safe area {SAFE}: {what} at {tuple(round(v) for v in box)}")


def fade(window, t):
    """A layer's alpha at clip time t: on from window[0] to window[1], with 0.15 s fades (none in at 0: a hook is
    on screen from the first frame)."""
    a, b = window
    fade_in = 1.0 if a <= 0 else (t - a) / 0.15
    return max(0.0, min(1.0, fade_in, (b - t) / 0.15))


def with_alpha(layer, alpha):
    if alpha >= 0.999:
        return layer
    out = layer.copy()
    out.putalpha(out.getchannel("A").point(lambda v: int(v * alpha)))
    return out


# ------------------------------------------------------------------------------------------------- the end card

def end_card(background):
    """Search: Rescue Pets From the Ice / Code: ICELAUNCH, over the clip's last frame blurred and darkened."""
    base = background.filter(ImageFilter.GaussianBlur(28)).convert("RGBA")
    base.alpha_composite(Image.new("RGBA", (W, H), (10, 20, 45, 170)))
    icon = Image.open(ICON).convert("RGBA").resize((300, 300), Image.LANCZOS)
    mask = Image.new("L", icon.size)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 299, 299), radius=66, fill=255)
    icon.putalpha(mask)
    rim = Image.new("RGBA", (316, 316))
    ImageDraw.Draw(rim).rounded_rectangle((0, 0, 315, 315), radius=74, fill=OUTLINE + (255,))
    base.alpha_composite(rim, (CX - 158, 262))
    base.alpha_composite(icon, (CX - 150, 270))
    layers = [
        caption(["Search:"], 66, 640, colour=(190, 235, 255))[0],
        caption(["Rescue Pets", "From the Ice"], 108, 730)[0],
        pill("Code: " + CODE, 84, 1080, fill=(40, 190, 255))[0],
        caption(["free rewards"], 52, 1250, colour=(255, 230, 120))[0],
    ]
    for layer in layers:
        base.alpha_composite(layer)
    return base.convert("RGB")


# ------------------------------------------------------------------------------------------------- the clips

class Clip:
    """A clip being built: frames (PIL RGB, 1080x1920) and the pieces of takes its sound comes from."""

    def __init__(self, name, music):
        self.name, self.music = name, music
        self.frames = []
        self.pieces = []  # (take, shot time at the piece's start, seconds, clip time at its start)
        self.extra = []   # (sound name, clip time, gain): game sounds placed by the edit (the end card's chime)

    @property
    def length(self):
        return len(self.frames) / FPS

    def add(self, t, start, seconds, size=(W, H), each=None):
        at = self.length
        self.pieces.append((t, start, seconds, at))
        for i, im in enumerate(frames(t, start, seconds, size)):
            self.frames.append(each(im, i / FPS, at + i / FPS) if each else im)

    def card(self):
        at = self.length
        last = self.frames[-1]
        card = end_card(last)
        for i in range(round(CARD_SECONDS * FPS)):
            k = min(1.0, (i + 1) / (0.25 * FPS))  # (a quick dissolve in)
            self.frames.append(card if k >= 1 else Image.blend(last, card, k))
        self.extra.append(("ReadyChime", at, 0.5))


def overlay(im, layers):
    out = im.convert("RGBA")
    for layer in layers:
        if layer is not None:
            out.alpha_composite(layer)
    return out.convert("RGB")


PAYOFF_BY = 11.8  # (clip seconds: the creature revealed with its name by then)


def clip_time(clip_pieces, shot_t):
    """Where a moment of the take (shot time) lands in the clip, or None if it was cut."""
    for start, seconds, at in clip_pieces:
        if start <= shot_t <= start + seconds:
            return at + shot_t - start
    return None


def clip_big_pull():
    """1: a staged Mythic reveal (forced: an Aurora Glacier Titan, a random title), through the game's own reveal and its
    ladder climb."""
    t = take(9)
    mark = t.marks("RevealLine")[0]
    begin, line = t.t_of(mark["At"]), mark["Data"]["Line"]
    tap = t.t_of(t.marks("Tap")[0]["At"])
    one_in = next(text for _, text in texts(t, "OneIn") if text.startswith("1 in") and "," in text and len(text) > 12)
    slam = next(time for time, text in texts(t, "OneIn") if text == one_in)
    name = next((text for time, text in texts(t, "Word") if "Titan" in text), "")
    print(f"  the reveal showed {one_in!r} at {slam:.2f} s and {name!r}; break {begin + line['Break']:.2f}, near miss "
          f"{begin + line['NearMiss']:.2f}, slam {begin + line['Slam']:.2f}, reveal {begin + line['Reveal']:.2f}, leave {begin + line['Leave']:.2f}")
    # the block with the Titan frozen inside, the tap and the first trembling (2.8 s); then from just before the break
    # through the roulette, the slam, the ladder's climb and the reveal, unbroken but for one jump in the roulette's
    # early steps if the reveal would come after PAYOFF_BY; to the reveal's last beat, as its bars start to leave (the
    # game camera's return after them looks messy in a clip)
    first = (tap - 0.7, 2.8)
    from_break = begin + line["Break"] - 0.3
    reveal, end = begin + line["Reveal"], begin + line["Leave"] - 0.05
    excess = first[1] + (reveal - from_break) - PAYOFF_BY
    if excess > 0:
        jump_at = begin + line["RouletteStart"] + 1.0
        if jump_at + excess > begin + line["Tease"] - 0.8:
            sys.exit("clip 1: the jump would reach the tease")
        parts = [first, (from_break, jump_at - from_break), (jump_at + excess, end - jump_at - excess)]
    else:
        parts = [first, (from_break, end - from_break)]
    placed, at = [], 0.0
    for start, seconds in parts:
        placed.append((start, seconds, at))
        at += seconds
    hide_at = clip_time(placed, slam) - 0.25  # (the hook goes as the game's own "1 in X" arrives)
    print(f"  clip 1: the reveal at {clip_time(placed, reveal):.2f} s of the clip, the hook until {hide_at:.2f} s")
    clip = Clip("tiktok_1_big_pull" + VERSION, "ChristmasPlot")
    hook, _ = caption(["This is what a", one_in, "pull looks like"], 92, 214, emoji="\U0001F631")

    def each(im, _, at):
        return overlay(im, [with_alpha(hook, fade((0, hide_at), at))])
    for start, seconds, _ in placed:
        clip.add(t, start, seconds, each=each)
    clip.card()
    return clip, {"one_in": one_in, "name": name, "hook": f"This is what a {one_in} pull looks like",
                  "reveal_at": round(clip_time(placed, reveal), 2)}


def odds_frame(table_crop, highlight):
    """Clip 2's first part: the Luck window's VARIANTS odds, big, over the same frame blurred."""
    def make(im, t, at):
        # (the landscape frame at 1080p; the window's buy buttons and their prices are left out)
        x0, y0, x1, y1 = table_crop
        # (a slow push in, about the ABSOLUTE ZERO row: the crop shrinks towards it and stays inside the table)
        zoom = 1 + 0.025 * min(1, at / 6.0)
        hx, hy = (highlight[0] + highlight[2]) / 2, (highlight[1] + highlight[3]) / 2
        box = (hx - (hx - x0) / zoom, hy - (hy - y0) / zoom, hx + (x1 - hx) / zoom, hy + (y1 - hy) / zoom)
        # (behind it, the same frame filling the portrait picture, blurred and darkened)
        back = im.resize((round(1920 * 1920 / 1080), 1920), Image.LANCZOS)
        left = (back.width - W) // 2
        back = back.crop((left, 0, left + W, H)).filter(ImageFilter.GaussianBlur(22))
        back = Image.blend(back, Image.new("RGB", (W, H), (12, 22, 50)), 0.45).convert("RGBA")
        width = SAFE[2] - SAFE[0]
        table = im.crop(tuple(round(v) for v in box)).resize((width, round(width * (box[3] - box[1]) / (box[2] - box[0]))), Image.LANCZOS)
        top = 500
        rim = Image.new("RGBA", (table.width + 16, table.height + 16))
        ImageDraw.Draw(rim).rounded_rectangle((0, 0, rim.width - 1, rim.height - 1), radius=26, fill=OUTLINE + (255,))
        back.alpha_composite(rim, (SAFE[0] - 8, top - 8))
        back.paste(table, (SAFE[0], top))
        # the ABSOLUTE ZERO row, ringed, pulsing
        if at > 1.0:
            scale = width / (box[2] - box[0])
            hx0, hy0 = SAFE[0] + (highlight[0] - box[0]) * scale, top + (highlight[1] - box[1]) * scale
            hx1, hy1 = SAFE[0] + (highlight[2] - box[0]) * scale, top + (highlight[3] - box[1]) * scale
            ring = Image.new("RGBA", (W, H))
            pulse = 0.65 + 0.35 * np.sin((at - 1.0) * 2 * np.pi * 1.2)
            rect = (max(SAFE[0] + 4, hx0 - 10), hy0 - 8, min(SAFE[2] - 4, hx1 + 10), hy1 + 8)  # (inside the table)
            ImageDraw.Draw(ring).rounded_rectangle(rect, radius=18, outline=(120, 230, 255, int(255 * pulse)), width=8)
            check_safe(rect, ["the ABSOLUTE ZERO ring"])
            back.alpha_composite(ring)
        return back.convert("RGB")
    return make


def clip_impossible_odds():
    """2: the real odds from the Luck window, then an Absolute Zero pet shown as a preview (never a pull)."""
    odds = take(10)
    show = take(11)
    clip = Clip("tiktok_2_impossible_odds" + VERSION, "ChristmasPlaza")
    hook, _ = caption(["Absolute Zero is", "1 in 10 TRILLION"], 98, 230, emoji="\U0001F9CA")
    sub, _ = caption(["the game's own odds, no luck"], 50, 1300, colour=(190, 235, 255))
    # (the Luck window at 1080p: the variant names and the first column, the odds with no luck (a plain player's
    # luck is x1, so its second column is the same), NORMAL to ABSOLUTE ZERO)
    make = odds_frame((912, 436, 1214, 700), (916, 659, 1210, 689))

    def table_part(im, t, at):
        return overlay(make(im, t, at), [hook, sub])
    # (the window is open from 0.1 s; a still table, so its last second is held)
    clip.add(odds, 0.6, 4.4, size=(1920, 1080), each=table_part)
    held = odds.v(5.0)  # (the table is still: its last frame is held, the push in and the ring going on)
    still = frames(odds, 4.95, 1 / FPS, (1920, 1080))[0]
    for i in range(round(1.6 * FPS)):
        clip.frames.append(table_part(still, 0, clip.length))
    preview, _ = pill("PREVIEW", 64, 214, fill=(120, 90, 230))
    label, _ = caption(["What an Absolute Zero", "Glacier Titan looks like"], 60, 320, colour=(190, 235, 255))
    nobody, _ = caption(["Nobody has found one yet.", "Will you be first?"], 76, 1290)

    def show_part(im, t, at):
        start = 6.0
        return overlay(im, [preview, label, with_alpha(nobody, fade((start + 2.0, 99), at))])
    clip.add(show, 0.0, 9.5, each=show_part)
    # (two of the game's own sounds as the edit's punctuation, the window and the showcase being near silent: the
    # ready chime as the ABSOLUTE ZERO row is ringed, the finisher's whoosh at the cut)
    clip.extra += [("ReadyChime", 1.0, 0.45), ("FinisherWhoosh", 5.85, 0.5)]
    clip.card()
    return clip, {"hook": "Absolute Zero is 1 in 10 TRILLION"}


def clip_before_after():
    """3: your plot at minute 1 and at hour 2 (the economy sim's save states), the same camera, a flash wipe."""
    states = sim_states()
    before, after = take(12), take(13)
    clip = Clip("tiktok_3_before_after" + VERSION, "ChristmasPlot")
    a, b = states["60"], states["7200"]
    hours = 7200 // 3600  # (the after state's play time: the economy sim's save at 2:00:00)
    hook, _ = caption([f"Minute 1 vs Hour {hours}"], 104, 214)
    minute, _ = pill("MINUTE 1", 78, 360, fill=(90, 160, 230))
    hour, _ = pill(f"HOUR {hours}", 78, 360, fill=(240, 170, 40))
    stat_a, _ = caption([f"Ice level {a['BlockLevel']}", f"{a['Buildings']} buildings"], 58, 1290, colour=(190, 235, 255))
    stat_b, _ = caption([f"Ice level {b['BlockLevel']}  -  {b['Rebirths']} rebirths",
                         f"{b['DarkTowers']} dark towers, {b['Buildings']} buildings"], 58, 1290, colour=(255, 230, 120))
    note, _ = caption(["the game's economy sim: 4 taps a second, no passes"], 30, 1460, colour=(235, 240, 255), stroke=4)
    seg = 6.9
    wipe = 0.36

    def first(im, t, at):
        return overlay(im, [hook, minute, stat_a, note])
    clip.add(before, -1.6, seg, each=first)
    joint = clip.length
    after_frames = frames(after, -1.6, seg, (W, H))
    # the wipe: the after picture slides in from the left behind a white edge, with a white flash (made from the
    # takes' own frames, the captions drawn once on top)
    count = round(wipe * FPS)
    old_frames = frames(before, -1.6 + seg - wipe, wipe, (W, H))
    for i in range(count):
        k = (i + 1) / count
        e = k * k * (3 - 2 * k)
        edge = round(W * e)
        im = old_frames[i].copy()
        im.paste(after_frames[i].crop((0, 0, edge, H)), (0, 0))
        ImageDraw.Draw(im).rectangle((edge - 10, 0, edge + 10, H), fill=(255, 255, 255))
        flash = 1 - abs(k - 0.5) * 2
        im = Image.blend(im, Image.new("RGB", (W, H), (255, 255, 255)), 0.55 * flash)
        clip.frames[-count + i] = overlay(im, [hook, hour if e > 0.5 else minute, stat_b if e > 0.5 else stat_a, note])
    clip.pieces.append((after, -1.6 + wipe, seg - wipe, joint))
    for i, im in enumerate(after_frames[round(wipe * FPS):]):
        clip.frames.append(overlay(im, [hook, hour, stat_b, note]))
    # (the sound of the "before" stops at the wipe; the "after" piece starts there)
    t0, start, seconds, at = clip.pieces[0]
    clip.pieces[0] = (t0, start, seconds - wipe, at)
    clip.card()
    return clip, {"hook": f"Minute 1 vs Hour {hours}", "before": a, "after": b}


def sim_states():
    """The save states (src/server/VideoStates.luau, from tools/economy_sim.py --states): level, rebirths, buildings."""
    text = open(os.path.join(ROOT, "src", "server", "VideoStates.luau"), encoding="utf-8").read()
    config = open(os.path.join(ROOT, "src", "replicated", "BuildingConfig.luau"), encoding="utf-8").read()
    legendary = int(re.search(r"\{ Tier = 5, Owned = (\d+),", config).group(1))  # (the dark tower's count)
    parts = re.split(r'^	\["(\d+)"\] = \{', text, flags=re.M)
    out = {}
    for key, part in zip(parts[1::2], parts[2::2]):
        build = re.search(r'\["Buildings"\] = \{(.*?)\}', part, re.S).group(1)
        counts = [int(n) for n in re.findall(r"= (\d+)", build)]
        out[key] = {
            "BlockLevel": int(re.search(r'\["BlockLevel"\] = (\d+)', part).group(1)),
            "Rebirths": int(re.search(r'\["Rebirths"\] = (\d+)', part).group(1)),
            "Buildings": sum(counts),
            "DarkTowers": sum(1 for n in counts if n >= legendary),
            "Pets": len(re.findall(r'\["CreatureId"\]', part)),
        }
    return out


# ------------------------------------------------------------------------------------------------- sound

def soundtrack(clip, with_music):
    length = int(round(clip.length * RATE))
    files = store.sound_files()
    names = {v: os.path.splitext(os.path.basename(v))[0] for v in files.values()}
    sfx = np.zeros(length)
    volume = np.zeros(length)
    covered = np.zeros(length, dtype=bool)
    full = 0.0  # (the music's level before any duck)
    for t, start, seconds, at in clip.pieces:
        end = at + seconds
        group = (t.log.get("Groups") or {}).get("SFX", 1)
        for event in t.plays():
            when = t.t_of(event["At"])
            if not (start - 4 <= when < start + seconds):
                continue
            path = files.get(event.get("Id"))
            if not path or names[path] in HIDDEN_UI_SOUNDS:
                continue
            sound = store.load(path)[int((event.get("StartAt") or 0) * RATE):]
            sound = store.at_speed(sound, event.get("Speed") or 1)
            gain = (event.get("Volume") or 0.5) * group
            if "Distance" in event:
                d, near, far = event["Distance"], event.get("RollOffMin") or 12, event.get("RollOffMax") or 160
                gain *= 0 if d > far else min(1, near / max(d, 1e-3))
            store.place(sfx, sound * gain, at + (when - start), until=end, fade=0.06)
        # the music's volume each frame, as the game set it (its reveal duck included)
        samples = [(t.t_of(s["At"]), s["Volume"] * (t.log.get("Groups") or {}).get("Music", 1)) for s in t.log.get("Music", [])]
        if samples:
            times = np.array([s[0] for s in samples])
            values = np.array([s[1] for s in samples])
            a, b = int(at * RATE), min(length, int(end * RATE))
            volume[a:b] = np.interp(start + (np.arange(a, b) / RATE - at), times, values)
            covered[a:b] = True
            full = max(full, float(values.max()))
    # (a held frame has no take under it: the music keeps its level; the end card brings it back up, as the game
    # does after a reveal's duck)
    for i in np.where(~covered)[0]:
        volume[i] = volume[i - 1] if i > 0 else full
    card = int((clip.length - CARD_SECONDS) * RATE)
    ramp = min(length - card, int(0.5 * RATE))
    volume[card:] = full
    volume[card:card + ramp] = np.linspace(volume[card - 1] if card > 0 else full, full, ramp)
    for name, at, gain in clip.extra:
        store.place(sfx, store.load(os.path.join(AUDIO, name + ".ogg")) * gain, at)
    mix = np.repeat(sfx[:, None], 2, axis=1)
    if with_music:
        music, rate = soundfile.read(os.path.join(AUDIO, "music", clip.music + ".ogg"), always_2d=True)
        music = store.signal.resample_poly(music, RATE, rate) if rate != RATE else music
        if music.shape[1] == 1:
            music = np.repeat(music, 2, axis=1)
        music = np.tile(music, (length // len(music) + 1, 1))[:length]
        mix = mix + music * volume[:, None]
    tail = int(0.4 * RATE)
    mix[-tail:] *= np.linspace(1, 0, tail)[:, None]
    return mix


def write_audio(clip):
    """Both mixes at one gain (the music mix's peak at -1.5 dBFS), so every game sound is as loud in each."""
    music = soundtrack(clip, True)
    plain = soundtrack(clip, False)
    scale = 10 ** (-1.5 / 20) / max(np.max(np.abs(music)), 1e-6)
    paths = {}
    for kind, mix in (("music", music), ("sfx", plain)):
        mix = mix * scale
        peak = np.max(np.abs(mix))
        if peak > 10 ** (-1.0 / 20):
            mix *= 10 ** (-1.0 / 20) / peak
        paths[kind] = os.path.join(WORK, f"{clip.name}_{kind}.wav")
        soundfile.write(paths[kind], mix.astype(np.float32), RATE)
    return paths


# ------------------------------------------------------------------------------------------------- the render

def render(clip):
    os.makedirs(WORK, exist_ok=True)
    video = os.path.join(WORK, clip.name + "_video.mp4")
    proc = subprocess.Popen([store.FFMPEG, "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS),
                             "-i", "-", "-c:v", "libx264", "-preset", "slow", "-crf", "17", "-pix_fmt", "yuv420p", "-r", str(FPS),
                             "-profile:v", "high", "-movflags", "+faststart", video], stdin=subprocess.PIPE)
    for im in clip.frames:
        proc.stdin.write(im.tobytes())
    proc.stdin.close()
    if proc.wait() != 0:
        sys.exit("ffmpeg failed encoding " + clip.name)
    audio = write_audio(clip)
    outputs = []
    for kind in ("music", "sfx"):
        path = os.path.join(OUT, f"{clip.name}_{kind}.mp4")
        store.run([store.FFMPEG, "-v", "error", "-y", "-i", video, "-i", audio[kind], "-map", "0:v", "-map", "1:a", "-c:v", "copy",
                   "-c:a", "aac", "-b:a", "192k", "-ar", str(RATE), "-shortest", "-movflags", "+faststart", path])
        outputs.append(path)
    return outputs


def probe(path):
    info = json.loads(store.run([store.FFPROBE, "-v", "error", "-show_streams", "-show_format", "-of", "json", path]).stdout)
    v = next(s for s in info["streams"] if s["codec_type"] == "video")
    a = next(s for s in info["streams"] if s["codec_type"] == "audio")
    seconds = float(info["format"]["duration"])
    ok = (v["width"], v["height"]) == (W, H) and v["codec_name"] == "h264" and a["codec_name"] == "aac" and v["r_frame_rate"] == f"{FPS}/1" \
        and 15 <= seconds <= 25
    print(f"  {os.path.basename(path)}: {v['width']}x{v['height']} {v['codec_name']} {v['r_frame_rate']} fps, {a['codec_name']} {a['sample_rate']} Hz,"
          f" {seconds:.2f} s, {os.path.getsize(path) / 1e6:.1f} MB {'OK' if ok else 'PROBLEM'}")
    return ok


SHEET_TIMES = {
    "tiktok_1_big_pull" + VERSION: (0.0, 2.0, 5.0, 8.6, 11.3, 14.6),
    "tiktok_2_impossible_odds" + VERSION: (0.0, 3.0, 6.5, 9.0, 13.0, 16.8),
    "tiktok_3_before_after" + VERSION: (0.0, 3.5, 6.7, 8.0, 12.0, 15.0),
}


def contact_sheet():
    thumb = (270, 480)
    rows = sorted(SHEET_TIMES)
    pad, label_h = 16, 44
    sheet = Image.new("RGB", (pad + 6 * (thumb[0] + pad), pad + len(rows) * (thumb[1] + label_h + pad)), (18, 24, 38))
    draw = ImageDraw.Draw(sheet)
    small = ImageFont.truetype(FONT, 22)
    for r, name in enumerate(rows):
        path = os.path.join(OUT, name + "_music.mp4")
        if not os.path.exists(path):
            continue
        y = pad + r * (thumb[1] + label_h + pad)
        draw.text((pad, y + 6), name.replace("_", " ").upper(), font=small, fill=(230, 240, 255))
        for c, at in enumerate(SHEET_TIMES[name]):
            proc = subprocess.run([store.FFMPEG, "-v", "error", "-ss", f"{at:.2f}", "-i", path, "-frames:v", "1", "-vf", f"scale={thumb[0]}:{thumb[1]}",
                                   "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True)
            im = Image.frombytes("RGB", thumb, proc.stdout[: thumb[0] * thumb[1] * 3])
            # the safe area, faint, so the sheet shows nothing important outside it
            guide = ImageDraw.Draw(im)
            s = thumb[0] / W
            guide.rectangle((SAFE[0] * s, SAFE[1] * s, SAFE[2] * s, SAFE[3] * s), outline=(255, 80, 120))
            x = pad + c * (thumb[0] + pad)
            sheet.paste(im, (x, y + label_h - 6))
            draw.text((x + 4, y + label_h + thumb[1] - 32), f"{at:.1f} s", font=small, fill=(255, 255, 255), stroke_width=3, stroke_fill=OUTLINE)
    sheet.save(SHEET)
    print("  " + os.path.relpath(SHEET, ROOT))


def main():
    args = [a for a in sys.argv[1:]]
    if "--sheet" in args:
        contact_sheet()
        return
    while "--take" in args:
        i = args.index("--take")
        shot, number = args[i + 1].split("=")
        CHOSEN[int(shot)] = int(number)
        del args[i:i + 2]
    makers = {1: clip_big_pull, 2: clip_impossible_odds, 3: clip_before_after}
    chosen = [int(a) for a in args] or [1, 2, 3]
    notes = {}
    ok = True
    for n in chosen:
        print(f"clip {n}")
        clip, info = makers[n]()
        notes[clip.name] = info
        for path in render(clip):
            ok = probe(path) and ok
    with open(os.path.join(WORK, "notes.json"), "w", encoding="utf-8") as f:
        json.dump(notes, f, indent=1, default=str)
    contact_sheet()
    if not ok:
        sys.exit("a clip isn't to spec")


if __name__ == "__main__":
    main()
