"""record_video_shots.py - records the store video's storyboard shots (src/replicated/VideoShots.luau) from a solo Play in
Studio, in real time, with ffmpeg: 1920x1080 at 60 fps, the 2 s handles included, into
store-assets/launch/video/raw/shot<N>_take<K>.mp4 (ffmpeg's ddagrab: gdigrab couldn't keep 60 fps at 1080p), each with its game sound log (<same>.json: every sound the game
played, its time and volume, the music's volume each frame, the reveal's timeline) and ffmpeg's report (<same>.log).
tools/make_store_video.py edits them.

    python tools/record_video_shots.py                 every shot, 3 takes each
    python tools/record_video_shots.py 6 --takes 2     some shots
    python tools/record_video_shots.py --calibrate     only place the window and check the picture fills the screen
    python tools/record_video_shots.py --tiktok        the TikTok shots (9-13) into store-assets/social/tiktok/raw/,
                                                       each on its own frame (VideoShots' Frame): "Portrait" = Studio's
                                                       viewport 584 x 1102 with its top 64 px (Roblox's top bar) above
                                                       the screen, the 584 x 1038 below them recorded (above the taskbar); "Landscape" =
                                                       1920 x 1080 as for the store video. The reveal's card and texts are
                                                       laid out in TikTok's safe area (StudioRevealArea).

Needs: a solo Play running in Studio, ffmpeg (ddagrab), the monitor at 1920x1080. Native 1080p without upscaling: the
monitor is 1920x1080 and Studio's own bars take room, so the script moves and stretches Studio's window until its game
viewport covers exactly the whole screen (Studio's bars and panels off-screen; checked with the white sync screen), and
puts the window back where it was at the end. Studio is kept in front, the display awake (SetThreadExecutionState), the
mouse pointer hidden (the shots hide Roblox's; the grabber draws no cursor). Each shot is started through the debug menu's
remote ("Video: storyboard shot N", Studio only), which counts down 3 s; the recording starts right away, so the white
sync flash at VideoShots.FlashAt (-2.45 s) is in every take.

The privacy guard (nothing but Studio's viewport is ever kept or looked at, as tools/record_swings.py does):
  * before each take it waits until the PC has had no keyboard or mouse input for IDLE_SECONDS (someone may be using
    it: Studio is never pulled to the front over them);
  * every 20 ms while ffmpeg records, the front window must be Studio's, and every point of a grid over the recorded
    area must belong to Studio's own window (nothing on top of it). The moment either fails, ffmpeg is killed and the
    take is deleted, unviewed, then tried again once Studio is back in front (3 tries, then the run stops);
  * VideoTools draws a 13-bit frame code in the viewport's bottom-left corner on every rendered frame of a take (the
    recorder switches it on). Every recorded frame must carry a valid code (proof that it shows Studio's viewport); a
    take with one that doesn't is deleted, unviewed. The editors cover the code (delogo);
  * the calibration screens are grabbed only from Studio's own window, only while the guard passes, and never saved.
"""
import argparse, ctypes, json, os, re, shutil, subprocess, sys, threading, time
from ctypes import wintypes

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402

RAW = os.path.join(ROOT, "store-assets", "launch", "video", "raw")
SCREEN = (1920, 1080)
FPS = 60
# (VideoShots: kept in step with src/replicated/VideoShots.luau, which the take logs also carry)
COUNTDOWN, TAIL = 3.0, 2.0


def shot_seconds():
    """{shot: Seconds} read from src/replicated/VideoShots.luau's Shots list (in order)."""
    text = open(os.path.join(ROOT, "src", "replicated", "VideoShots.luau"), encoding="utf-8").read()
    body = text[text.index("VideoShots.Shots = {"):]
    return {n + 1: float(v) for n, v in enumerate(re.findall(r"\bSeconds = ([\d.]+)", body))}


SECONDS = shot_seconds()
TIKTOK_RAW = os.path.join(ROOT, "store-assets", "social", "tiktok", "raw")
# The frames (VideoShots' Frame): where Studio's viewport goes on the screen (x, y, w, h; it may run off the screen) and
# the part of the screen recorded (x, y, w, h)
TOP_BAR = 64  # (Roblox's top bar, which no script can hide, is drawn in the viewport's top 58 px)
FRAMES = {
    "Landscape": ((0, 0, 1920, 1080), (0, 0, 1920, 1080)),
    # (584 x 1038, 9:16, above the Windows taskbar's 40 px: a window that doesn't cover the whole screen leaves it on top)
    "Portrait": ((0, -TOP_BAR, 584, 1038 + TOP_BAR), (0, 0, 584, 1038)),
}
SHOT_FRAMES = {n: f for n, f in {9: "Portrait", 10: "Landscape", 11: "Portrait", 12: "Portrait", 13: "Portrait"}.items() if n in SECONDS}
# TikTok's safe area on the 1080 x 1920 picture: nothing that matters in the top 10%, the bottom 20% or the right 15%
SAFE = (60, 192, 918, 1536)
# (the calibration screen's marker lines cross at the viewport's middle, which is on the screen even when its edges aren't)

user32 = ctypes.windll.user32
kernel32 = ctypes.windll.kernel32
user32.SetProcessDPIAware()
user32.WindowFromPoint.argtypes = [wintypes.POINT]
user32.WindowFromPoint.restype = wintypes.HWND
user32.GetAncestor.argtypes = [wintypes.HWND, ctypes.c_uint]
user32.GetAncestor.restype = wintypes.HWND
user32.GetForegroundWindow.restype = wintypes.HWND

# The frame code VideoTools draws (VideoTools.client.luau: CODE_*): 13 squares of SQ px, PITCH px apart, MARGIN px inside
# a black strip whose bottom-left corner is X px from the viewport's left edge and BOTTOM px above its bottom
CODE = dict(bits=13, sq=6, pitch=8, margin=3, x=2, bottom=2)
CODE_CROP = (120, 16)  # (the strip's corner of the picture, w x h, that the check reads)
IDLE_SECONDS = 20  # (no keyboard or mouse input for this long before Studio is brought to the front for a take)


def pid_of(handle):
    pid = wintypes.DWORD()
    user32.GetWindowThreadProcessId(handle, ctypes.byref(pid))
    return pid.value


class Guard:
    """Is Studio the front window, and is nothing over the area being recorded or grabbed?"""

    def __init__(self, pid):
        self.pid = pid
        self.points = []

    @staticmethod
    def grid(x, y, w, h, step=60):
        points = [(x + i, y + j) for i in range(4, w - 3, step) for j in range(4, h - 3, step)]
        return points + [(x + w - 4, y + j) for j in range(4, h - 3, step)] + [(x + i, y + h - 4) for i in range(4, w - 3, step)]

    def watch_area(self, x, y, w, h):
        self.points = Guard.grid(x, y, w, h)

    def problem(self, points=None):
        if pid_of(user32.GetForegroundWindow()) != self.pid:
            return "Studio isn't the front window"
        for x, y in (points if points is not None else self.points):
            top = user32.GetAncestor(user32.WindowFromPoint(wintypes.POINT(x, y)), 2)
            if pid_of(top) != self.pid:
                return "another window covers part of the viewport"
        return None


class LASTINPUTINFO(ctypes.Structure):
    _fields_ = [("cbSize", ctypes.c_uint), ("dwTime", ctypes.c_uint)]


def idle_seconds():
    info = LASTINPUTINFO()
    info.cbSize = ctypes.sizeof(info)
    user32.GetLastInputInfo(ctypes.byref(info))
    return ((kernel32.GetTickCount() - info.dwTime) & 0xFFFFFFFF) / 1000


def wait_idle(seconds=IDLE_SECONDS, longest=1800):
    """Waits until nobody has touched the keyboard or mouse for `seconds` (at most `longest`); False if they kept on."""
    waited, told = 0.0, False
    while idle_seconds() < seconds:
        if not told:
            print(f"  (the PC is in use: waiting for {seconds} s without input before bringing Studio to the front)", flush=True)
            told = True
        if waited >= longest:
            return False
        time.sleep(5)
        waited += 5
    return True


def remove(*paths):
    for path in paths:
        try:
            os.remove(path)
        except FileNotFoundError:
            pass


def decode_code(strip):
    """The frame number in a frame's corner strip (numpy h x w, grey), or None if the code isn't there."""
    h = strip.shape[0]
    cy = h - CODE["bottom"] - CODE["margin"] - CODE["sq"] // 2
    bits = []
    for i in range(CODE["bits"]):
        cx = CODE["x"] + CODE["margin"] + i * CODE["pitch"] + CODE["sq"] // 2
        value = strip[cy - 1:cy + 2, cx - 1:cx + 2].mean()
        if 60 < value < 195:
            return None
        bits.append(value >= 128)
    if not bits[0] or bits[-1]:
        return None
    return sum(1 << (i - 1) for i in range(1, 12) if bits[i])


def check_codes(ffmpeg, video):
    """(frames without a valid frame code, frames) of a recorded take: only its bottom-left corner is read."""
    import numpy as np
    w, h = CODE_CROP
    proc = subprocess.run([ffmpeg, "-v", "error", "-i", video, "-vf", f"crop={w}:{h}:0:ih-{h},format=gray", "-f", "rawvideo", "-"],
                          capture_output=True)
    frames = np.frombuffer(proc.stdout, dtype=np.uint8)
    count = len(frames) // (w * h)
    bad = sum(1 for i in range(count) if decode_code(frames[i * w * h:(i + 1) * w * h].reshape(h, w).astype(float)) is None)
    return bad, count

PRELUDE = r'''
local RS = game:GetService("ReplicatedStorage")
local me = game.Players.LocalPlayer
local function dbg(action, args)
	task.wait(0.3) -- (the debug menu takes one request every 0.1 s per player)
	local r = RS.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
	return r and r.message or "?"
end
'''


def ffmpeg_exe():
    found = shutil.which("ffmpeg")
    if found:
        return found
    base = os.path.join(os.environ.get("LOCALAPPDATA", ""), "ffmpeg")
    for folder, _, files in os.walk(base):
        if "ffmpeg.exe" in files:
            return os.path.join(folder, "ffmpeg.exe")
    sys.exit("ffmpeg isn't installed: winget install --id Gyan.FFmpeg -e")


def studio_window():
    found = []

    @ctypes.WINFUNCTYPE(ctypes.c_bool, wintypes.HWND, wintypes.LPARAM)
    def each(handle, _):
        length = user32.GetWindowTextLengthW(handle)
        if length and user32.IsWindowVisible(handle):
            text = ctypes.create_unicode_buffer(length + 1)
            user32.GetWindowTextW(handle, text, length + 1)
            if text.value.endswith("Roblox Studio"):
                found.append(handle)
        return True
    user32.EnumWindows(each, 0)
    if not found:
        sys.exit("No Roblox Studio window")
    return found[0]


def window_rect(handle):
    rect = wintypes.RECT()
    user32.GetWindowRect(handle, ctypes.byref(rect))
    return rect.left, rect.top, rect.right - rect.left, rect.bottom - rect.top


def move_window(handle, x, y, w, h):
    user32.ShowWindow(handle, 1)  # (restored, not maximised: a maximised window can't be bigger than the screen)
    # (no z-order change, no activation, and no WM_WINDOWPOSCHANGING: through it Windows sometimes clamps the window to
    # the screen's maximum track size, 1940x1100 here, too small for the portrait frame's 1102-tall viewport)
    user32.SetWindowPos(handle, 0, x, y, w, h, 0x0004 | 0x0010 | 0x0400)


def to_front():
    subprocess.run(["powershell", "-NoProfile", "-Command",
                    "(New-Object -ComObject WScript.Shell).AppActivate((Get-Process RobloxStudioBeta | Where-Object MainWindowHandle -ne 0)[0].Id)"],
                   capture_output=True)


def keep_awake(on=True):
    # ES_CONTINUOUS | ES_SYSTEM_REQUIRED | ES_DISPLAY_REQUIRED
    kernel32.SetThreadExecutionState(0x80000000 | (0x00000001 | 0x00000002 if on else 0))


def work_area():
    """The desktop without the taskbar: (left, top, right, bottom)."""
    rect = wintypes.RECT()
    user32.SystemParametersInfoW(0x0030, 0, ctypes.byref(rect), 0)  # (SPI_GETWORKAREA)
    return rect.left, rect.top, rect.right, rect.bottom


def guarded_grab(window, guard, within=None):
    """A picture of Studio's own window (the part on the screen, or inside `within`: left, top, right, bottom) as a
    numpy array and its left-top on the desktop, taken only while Studio is in front and nothing covers that part
    (never saved); None if the guard fails."""
    import numpy as np
    from PIL import ImageGrab
    x, y, w, h = window_rect(window)
    wl, wt, wr, wb = within or (0, 0, SCREEN[0], SCREEN[1])
    l, t, r, b = max(x, wl), max(y, wt), min(x + w, wr), min(y + h, wb)
    points = Guard.grid(l, t, r - l, b - t, 80)
    if guard.problem(points):
        return None
    image = ImageGrab.grab(bbox=(l, t, r, b))
    if guard.problem(points):
        del image
        return None
    a = np.asarray(image.convert("RGB")).astype(int)
    del image
    return a, (l, t)


def magenta_box(grabbed):
    """The bounds (left, top, right, bottom) of the (magenta) sync screen on the desktop."""
    import numpy as np
    a, (ox, oy) = grabbed
    white = (a[:, :, 0] > 245) & (a[:, :, 1] < 10) & (a[:, :, 2] > 245)
    rows, cols = np.where(white.any(axis=1))[0], np.where(white.any(axis=0))[0]
    if len(rows) == 0:
        return None
    return ox + int(cols[0]), oy + int(rows[0]), ox + int(cols[-1]) + 1, oy + int(rows[-1]) + 1


class Recorder:
    def __init__(self):
        self.mcp = StudioMcp()
        studios = json.loads(self.mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
        play = [s for s in studios if s.get("mode") == "Play"]
        if not play:
            sys.exit("Start a solo Play in Studio first")
        self.sid = play[0]["id"]
        self.window = studio_window()
        self.guard = Guard(pid_of(self.window))
        self.ffmpeg = ffmpeg_exe()

    def luau(self, code, wait=120):
        reply = self.mcp.call("execute_luau", {"code": PRELUDE + code, "datamodel_type": "Client", "studio_id": self.sid}, wait)
        return str(reply).strip().strip('"')

    def key(self, code):
        self.mcp.call("user_keyboard_input", {"datamodel_type": "Client", "studio_id": self.sid,
                                              "actions": [{"action": "keyPress", "key_code": code}]}, 60)

    def sync_screen(self, on, marks=False):
        # (magenta while calibrating: nothing else on screen is that colour; the takes' flash stays white. marks: two
        # cyan lines through the viewport's middle, to find where it is when its edges run off the screen)
        colour = "Color3.fromRGB(255, 0, 255)" if on else "Color3.new(1, 1, 1)"
        lines = ""
        if marks and on:
            lines = ('for _, spec in { { "MarkX", UDim2.new(0, 4, 1, 0), UDim2.fromScale(0.5, 0) }, '
                     '{ "MarkY", UDim2.new(1, 0, 0, 4), UDim2.fromScale(0, 0.5) } } do '
                     'local f = g.Frame:FindFirstChild(spec[1]) or Instance.new("Frame") f.Name = spec[1] f.BorderSizePixel = 0 '
                     'f.BackgroundColor3 = Color3.fromRGB(0, 255, 255) f.Size = spec[2] f.Position = spec[3] f.Parent = g.Frame end ')
        clear = 'for _, f in g.Frame:GetChildren() do f:Destroy() end ' if not (marks and on) else ""
        self.luau(f'local g = me.PlayerGui:FindFirstChild("VideoSync") if g then {clear}{lines}g.Frame.BackgroundColor3 = {colour} '
                  f'g.Enabled = {str(on).lower()} end return "ok"')

    def calibrate_to(self, frame):
        """Moves and sizes Studio's window until its viewport is exactly FRAMES[frame][0] on the screen (found from the
        calibration screen's marker lines), and keeps where the window was for the end."""
        target, _ = FRAMES[frame]
        if not wait_idle():
            sys.exit("The PC stayed in use: not bringing Studio to the front (nothing recorded)")
        if not getattr(self, "saved", None):
            x, y, w, h = window_rect(self.window)
            self.saved = (x, y, w, h) if x >= 0 and y >= 0 else (0, 0, SCREEN[0], SCREEN[1])
            self.was_maximised = bool(user32.IsZoomed(self.window))
        # (a first guess from Studio's usual layout, its bars and panels round the viewport; corrected below)
        guess = [target[0] - 286, target[1] - 184, target[2] + 286 + 353, target[3] + 184 + 251]
        move_window(self.window, *guess)
        import numpy as np
        for _ in range(8):
            to_front()
            time.sleep(1.2)
            self.sync_screen(True, marks=True)
            size = self.luau('local v = workspace.CurrentCamera.ViewportSize return string.format("%d,%d", v.X, v.Y)')
            vw, vh = (int(v) for v in size.split(","))
            corner = None
            for _ in range(4):
                time.sleep(0.8)
                # (only the part above the taskbar: a window that doesn't fill the screen stays under it)
                grabbed = guarded_grab(self.window, self.guard, work_area())
                if grabbed is None:
                    to_front()
                    continue
                a, (ox, oy) = grabbed
                cyan = (a[:, :, 0] < 40) & (a[:, :, 1] > 215) & (a[:, :, 2] > 215)
                magenta = (a[:, :, 0] > 215) & (a[:, :, 1] < 40) & (a[:, :, 2] > 215)
                del a, grabbed
                rows = np.where(cyan.sum(axis=1) > 150)[0]
                cols = np.where(cyan.sum(axis=0) > 150)[0]
                if len(rows) and len(cols) and magenta.sum() > 10000:
                    corner = (ox + int(cols[0]) - vw // 2, oy + int(rows[0]) - vh // 2)
                    break
                to_front()
            self.sync_screen(False)
            print(f"  {frame}: window {guess}, viewport corner {corner}, size {size}", flush=True)
            if corner is None:
                return False
            if (corner[0], corner[1], vw, vh) == tuple(target):
                return True
            guess[0] += target[0] - corner[0]
            guess[1] += target[1] - corner[1]
            guess[2] += target[2] - vw
            guess[3] += target[3] - vh
            move_window(self.window, *guess)
        return False

    def reveal_area(self, frame):
        """StudioRevealArea on the client: TikTok's safe area in the viewport's pixels (a portrait frame), or none."""
        if frame != "Portrait":
            self.luau('workspace:SetAttribute("StudioRevealArea", nil) return "ok"')
            return
        view, grab_rect = FRAMES[frame]
        k = 1080 / grab_rect[2]  # (the recorded picture to the 1080-wide video)
        left, top, right, bottom = SAFE
        x0, x1 = left / k + 6, right / k - 6
        y0, y1 = top / k + (grab_rect[1] - view[1]) + 6, bottom / k + (grab_rect[1] - view[1]) - 6
        self.luau(f'workspace:SetAttribute("StudioRevealArea", Rect.new({x0:.0f}, {y0:.0f}, {x1:.0f}, {y1:.0f})) return "ok"')
        print(f"  StudioRevealArea = ({x0:.0f}, {y0:.0f}) - ({x1:.0f}, {y1:.0f})", flush=True)

    def calibrate(self):
        """Moves Studio's window until its viewport covers exactly the screen (the white sync screen fills it)."""
        if not wait_idle():
            sys.exit("The PC stayed in use: not bringing Studio to the front (nothing recorded)")
        x, y, w, h = window_rect(self.window)
        # (put back at the end: where it was, or the whole screen if an earlier run left it stretched)
        self.saved = (x, y, w, h) if x >= 0 and y >= 0 else (0, 0, SCREEN[0], SCREEN[1])
        self.was_maximised = bool(user32.IsZoomed(self.window))
        # a first guess from Studio's usual layout, then corrected from what the white screen covers
        guess = [-286, -184, 1920 + 286 + 353, 1080 + 184 + 251] if (x, y) == (0, 0) else [x, y, w, h]
        move_window(self.window, *guess)
        for _ in range(6):
            to_front()
            time.sleep(1.2)
            self.sync_screen(True)
            box = None
            for _ in range(4):
                time.sleep(0.8)
                grabbed = guarded_grab(self.window, self.guard)
                box = magenta_box(grabbed) if grabbed is not None else None
                del grabbed
                if box:
                    break
                to_front()
            self.sync_screen(False)
            size = self.luau('local v = workspace.CurrentCamera.ViewportSize return string.format("%d,%d", v.X, v.Y)')
            print("  window", guess, "sync screen", box, "viewport", size, flush=True)
            if box is None:
                break
            vw, vh = (int(v) for v in size.split(","))
            # (a viewport running off the screen's left or top edge: placed from its far edges instead)
            left = box[0] if box[0] > 0 or box[2] >= SCREEN[0] else box[2] - vw
            top = box[1] if box[1] > 0 or box[3] >= SCREEN[1] else box[3] - vh
            if (vw, vh) == SCREEN and (left, top) == (0, 0) and box[2:] == SCREEN:
                return True
            # move so the viewport's top-left is at (0, 0) and grow it by what it lacks
            guess[0] -= left
            guess[1] -= top
            guess[2] += SCREEN[0] - vw
            guess[3] += SCREEN[1] - vh
            move_window(self.window, *guess)
        return False

    def restore_window(self):
        if getattr(self, "saved", None):
            move_window(self.window, *self.saved)
            if getattr(self, "was_maximised", False):
                user32.ShowWindow(self.window, 3)  # (SW_MAXIMIZE: as it was before the calibration)

    def close_windows(self):
        for _ in range(2):
            self.key("ButtonB")
            time.sleep(0.6)

    def record(self, shot, take, grab_rect=(0, 0, SCREEN[0], SCREEN[1])):
        """One take, guarded: tried up to 3 times; a try the guard stops is deleted, unviewed. False if none passed."""
        for attempt in range(3):
            ok, reason = self.record_once(shot, take, grab_rect)
            if ok:
                return True
            if reason == "refused":
                return False
            print(f"  shot{shot}_take{take}: stopped and deleted unviewed ({reason}); trying again", flush=True)
            # (the shot's own timeline runs on in the game: let it end and the next block arrive)
            time.sleep(COUNTDOWN + SECONDS[shot] + TAIL + 4)
        sys.exit(f"shot{shot}_take{take}: Studio wasn't kept in front; stopped (every stopped take was deleted unviewed)")

    def record_once(self, shot, take, grab_rect):
        os.makedirs(RAW, exist_ok=True)
        name = f"shot{shot}_take{take}"
        video = os.path.join(RAW, name + ".mp4")
        report = os.path.join(RAW, name + ".log")
        remove(video, report, os.path.join(RAW, name + ".json"))
        if not wait_idle():
            sys.exit("The PC stayed in use: not bringing Studio to the front (nothing recorded)")
        to_front()
        time.sleep(0.8)
        self.guard.watch_area(*grab_rect)
        reason = self.guard.problem()
        if reason:
            return False, reason
        # (the frame code on, then the shot: its countdown leaves ffmpeg time to start before the sync flash)
        reply = self.luau('local c = me.PlayerGui:FindFirstChild("VideoFrameCode") if c then c.Enabled = true end '
                          f'return dbg("VideoShot", {{ Shot = "{shot}" }})')
        asked = time.time()
        print(f"  {name}: {reply}", flush=True)
        if "starts in" not in reply:
            self.luau('local c = me.PlayerGui:FindFirstChild("VideoFrameCode") if c then c.Enabled = false end return "ok"')
            return False, "refused"
        duration = COUNTDOWN + SECONDS[shot] + TAIL - (time.time() - asked) + 0.1
        # (ffmpeg's Desktop Duplication grabber: gdigrab kept up only about 43 fps at 1920x1080 here, while the game ran
        # at 58-60; ddagrab holds 60)
        command = [self.ffmpeg, "-hide_banner", "-y", "-f", "lavfi", "-i",
                   f"ddagrab=output_idx=0:framerate={FPS}:draw_mouse=0:video_size={grab_rect[2]}x{grab_rect[3]}"
                   f":offset_x={grab_rect[0]}:offset_y={grab_rect[1]}",
                   "-t", f"{duration:.2f}", "-vf", "hwdownload,format=bgra",
                   "-c:v", "libx264", "-preset", "ultrafast", "-crf", "12", "-pix_fmt", "yuv420p", video]
        stopped = {"reason": None}
        with open(report, "w", encoding="utf-8") as log:
            proc = subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT)
            done = threading.Event()

            def watch():
                while not done.is_set() and proc.poll() is None:
                    problem = self.guard.problem()
                    if problem:
                        stopped["reason"] = problem
                        proc.kill()
                        return
                    time.sleep(0.02)
            watcher = threading.Thread(target=watch, daemon=True)
            watcher.start()
            try:
                proc.wait(timeout=duration + 30)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()
            done.set()
            watcher.join(timeout=1)
        self.luau('local c = me.PlayerGui:FindFirstChild("VideoFrameCode") if c then c.Enabled = false end return "ok"')
        if stopped["reason"] or not os.path.exists(video):
            remove(video, report)
            return False, stopped["reason"] or "ffmpeg wrote nothing"
        # every recorded frame must carry a valid frame code (Studio's viewport, nothing else); otherwise delete it unviewed
        bad, total = check_codes(self.ffmpeg, video)
        if total == 0 or bad > 0:
            remove(video, report)
            return False, f"{bad} of {total} frames without a valid frame code"
        # the take's sound log (VideoTools keeps it once the shot has ended), fetched in pieces (an MCP reply is cut at
        # 100,000 characters)
        log = None
        getter = ('local f = me.PlayerScripts:FindFirstChild("VideoTools") f = f and f:FindFirstChild("VideoTakeLog") '
                  'local take = f and f:Invoke() if not take or take.Shot ~= %d or take.Zero <= %r then return "none" end '
                  'local s = game:GetService("HttpService"):JSONEncode(take) ')
        for _ in range(30):
            size = self.luau(getter % (shot, getattr(self, "last_zero", 0)) + "return tostring(#s)", 60)
            if size.isdigit():
                total_chars, parts = int(size), []
                for begin in range(1, total_chars + 1, 40000):  # (hex: 80,000 characters a piece)
                    parts.append(self.luau(getter % (shot, getattr(self, "last_zero", 0))
                                           + f"return (string.gsub(string.sub(s, {begin}, {begin + 39999}), '.', function(c) return string.format('%02x', string.byte(c)) end))", 60))
                text = bytes.fromhex("".join(parts)).decode("utf-8")
                log = json.loads(text)
                self.last_zero = log["Zero"]
                break
            time.sleep(0.5)
        with open(os.path.join(RAW, name + ".json"), "w", encoding="utf-8") as handle:
            json.dump({"shot": shot, "take": take, "fps": FPS, "log": log, "frame_codes": total}, handle)
        print(f"  {name}: {os.path.getsize(video) / 1e6:.1f} MB, {total} frames all with a valid frame code, "
              f"{len((log or {}).get('Events', []))} sound events", flush=True)
        return True, None


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("shots", nargs="*", type=int, default=list(SECONDS))
    parser.add_argument("--takes", type=int, default=3)
    parser.add_argument("--first-take", type=int, default=1)
    parser.add_argument("--calibrate", action="store_true")
    parser.add_argument("--keep-window", action="store_true", help="leave Studio's window stretched afterwards")
    parser.add_argument("--raw", default=None, help="the folder for the takes (default store-assets/launch/video/raw)")
    parser.add_argument("--tiktok", action="store_true", help="the TikTok shots, each on its own frame (FRAMES)")
    args = parser.parse_args()
    global RAW
    if args.raw:
        RAW = os.path.abspath(args.raw)
    if args.tiktok:
        if not args.raw:
            RAW = TIKTOK_RAW
        return record_tiktok(args)
    recorder = Recorder()
    keep_awake(True)
    try:
        recorder.close_windows()
        if not recorder.calibrate():
            print("The viewport doesn't fill the screen exactly: not recording", flush=True)
            return
        print("viewport = the whole screen, 1920x1080", flush=True)
        if args.calibrate:
            return
        for shot in args.shots:
            for take in range(args.first_take, args.first_take + args.takes):
                recorder.record(shot, take)
                time.sleep(4 if shot != 6 else 6)  # (the next block on its sled)
    finally:
        recorder.luau('dbg("VideoHud", { Hud = "Show" }) return "ok"')
        if not args.keep_window:
            recorder.restore_window()
        keep_awake(False)


def record_tiktok(args):
    shots = [n for n in (args.shots if args.shots != list(SECONDS) else sorted(SHOT_FRAMES)) if n in SHOT_FRAMES]
    recorder = Recorder()
    keep_awake(True)
    frame_now = None
    try:
        for shot in shots:
            frame = SHOT_FRAMES[shot]
            if frame != frame_now:
                recorder.close_windows()
                if not recorder.calibrate_to(frame):
                    print(f"The viewport isn't where the {frame} frame needs it: not recording", flush=True)
                    return
                recorder.reveal_area(frame)
                frame_now = frame
                if args.calibrate:
                    continue
            if args.calibrate:
                continue
            for take in range(args.first_take, args.first_take + args.takes):
                recorder.close_windows()
                recorder.record(shot, take, FRAMES[frame][1])
                time.sleep(4 if shot not in (9,) else 6)
    finally:
        recorder.luau('workspace:SetAttribute("StudioRevealArea", nil) dbg("VideoHud", { Hud = "Show" }) return "ok"')
        if not args.keep_window:
            recorder.restore_window()
        keep_awake(False)


if __name__ == "__main__":
    main()
