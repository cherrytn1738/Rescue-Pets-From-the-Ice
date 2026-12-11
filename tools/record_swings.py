"""record_swings.py - records the tool swings side-on at 60 fps, with a privacy guard, and marks them up.

    python tools/record_swings.py record OUTDIR [--label after] [--families pick hammer ...] [--tiers pick=4 ...] [--at ring]
    python tools/record_swings.py annotate OUTDIR [--label after] [take ...]

A solo Play running (one Studio open), Studio in front, "Enable Studio as MCP server" on. `record` records every
family's takes and then annotates them; `annotate` processes takes recorded but not yet annotated.

Takes, per family (default tools: Iron Pick 4, Gold Hammer 7, Diamond Sword 10, Crystal Axe 8, Frost Spear 6):
  single   one tap, then 1.5 s
  fast12   12 taps a second for 2 s (past the 10-a-second cap), then 1.2 s

The privacy guard (nothing but Studio's viewport is ever kept or looked at):
  * every 20 ms while ffmpeg records, the front window must be Studio's, and every point of a grid over the capture
    area must belong to Studio's own window (nothing on top of it). The moment either fails, ffmpeg is killed and the
    take is deleted, unviewed. It is tried again once Studio is back in front (3 tries, then the run stops).
  * the game draws a 13-bit frame code in the viewport's bottom-left corner every rendered frame. Every captured frame
    must carry a valid code (proof that it shows Studio's viewport); a take with one that doesn't is deleted, unviewed.
  * the viewport is found with a magenta screen, grabbed only from Studio's own window while the guard passes; that
    picture is never saved.

The game's own per-frame log is kept beside each take (<take>_log.json): the frame code, time, the swing playing and
its position, the tool Tip's screen point and signed distance to the ice, the spine's screen points (hip, waist, neck,
head), the torso's and the hips' forward bend, and the chips flying; and the game's contact moments (TapInput's
Studio-only SwingContact). `annotate` makes from each capture:
  <take>_60fps.mp4   real speed, 60 fps (the frame code covered)
  <take>_025x.mp4    0.25x, marked: the tool head's path (yellow), the spine and its bend (cyan), the tap moments,
                     the tool's closest approach to the ice (red), a timeline
  <take>_sheet.png   a contact sheet of the marked frames
and adds it to swings_<label>_summary.json. The capture itself is deleted once its outputs exist.

What it changes in the Play (the Studio save store only, never a live one): block level 400, tools owned up to tier 10,
the buildings cleared, the day look, the tutorial done. The camera, the HUD and StudioIgnoreOwnedPasses are put back.
The character walks up to the ring round the ice (the closest a player gets) and faces the block; then, for each tool,
it stands at that tool's strike distance straight out from the face (SwingRules.StrikeDistance: where the PLOT button
sets a player down and the reach brings them, so every click swings in place). `--at ring` keeps it at the ring for
every tool (the spot of the "before" set, recorded before the reach existed).
"""
import argparse, ctypes, json, math, os, subprocess, sys, threading, time
from ctypes import wintypes

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402
from record_video_shots import ffmpeg_exe, keep_awake  # noqa: E402

FPS = 60
TOOLS = [("pick", 4), ("hammer", 7), ("sword", 10), ("axe", 8), ("spear", 6)]
TOOL_NAMES = {4: "Iron Pick", 7: "Gold Hammer", 10: "Diamond Sword", 8: "Crystal Axe", 6: "Frost Spear"}
TAKES = {
    # name: (tap times after the log starts, seconds after the last tap)
    "single": ([0.5], 1.5),
    "fast12": ([0.5 + i / 12 for i in range(24)], 1.2),
}
BITS, SQ, PITCH = 13, 10, 14  # the frame code: 13 squares (1, 11 bits of frame number, 0), 10 px, 14 px apart

# Windows: the front window and the window under a point --------------------------------------------------------------

try:
    ctypes.windll.shcore.SetProcessDpiAwareness(2)
except Exception:
    pass
user32 = ctypes.windll.user32
user32.WindowFromPoint.argtypes = [wintypes.POINT]
user32.WindowFromPoint.restype = wintypes.HWND
user32.GetAncestor.argtypes = [wintypes.HWND, ctypes.c_uint]
user32.GetAncestor.restype = wintypes.HWND
user32.GetForegroundWindow.restype = wintypes.HWND


def pid_of(handle):
    pid = wintypes.DWORD()
    user32.GetWindowThreadProcessId(handle, ctypes.byref(pid))
    return pid.value


def studio_handle():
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
    if len(found) != 1:
        sys.exit(f"Expected one Roblox Studio window, found {len(found)}")
    return found[0]


def window_rect(handle):
    rect = wintypes.RECT()
    user32.GetWindowRect(handle, ctypes.byref(rect))
    return rect.left, rect.top, rect.right, rect.bottom


def work_area():
    """The screen without the taskbar (a window sized to the whole screen has its bottom under the taskbar)."""
    rect = wintypes.RECT()
    user32.SystemParametersInfoW(0x30, 0, ctypes.byref(rect), 0)  # SPI_GETWORKAREA
    return rect.left, rect.top, rect.right, rect.bottom


def to_front(pid):
    subprocess.run(["powershell", "-NoProfile", "-Command", f"(New-Object -ComObject WScript.Shell).AppActivate({pid})"],
                   capture_output=True)


class Guard:
    """Is Studio in front, and nothing over the capture area?"""

    def __init__(self, pid):
        self.pid = pid
        self.points = []

    def watch_area(self, x, y, w, h, step=60):
        self.points = [(x + i, y + j) for i in range(4, w - 3, step) for j in range(4, h - 3, step)]
        self.points += [(x + w - 4, y + j) for j in range(4, h - 3, step)] + [(x + i, y + h - 4) for i in range(4, w - 3, step)]

    def problem(self, points=None):
        if pid_of(user32.GetForegroundWindow()) != self.pid:
            return "Studio isn't the front window"
        for x, y in (points if points is not None else self.points):
            top = user32.GetAncestor(user32.WindowFromPoint(wintypes.POINT(x, y)), 2)
            if pid_of(top) != self.pid:
                return "another window covers part of the viewport"
        return None


def remove(*paths):
    for path in paths:
        try:
            os.remove(path)
        except FileNotFoundError:
            pass


# The game side ---------------------------------------------------------------------------------------------------------

PRELUDE = r'''
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local me = game.Players.LocalPlayer
local function dbg(action, args)
	task.wait(0.3)
	local r = RS.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
	return r and r.message or "?"
end
-- (the recorder's screens are named VideoSync: the Video HUD switch keeps screens of that name shown)
local function recGui(kind)
	for _, g in me.PlayerGui:GetChildren() do
		if g:GetAttribute("SwingRec") == kind then return g end
	end
	return nil
end
local function nearestBlock(root)
	local block, best = nil, math.huge
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "IceBlock" then
			local dist = (d.Position - root.Position).Magnitude
			if dist < best then block, best = d, dist end
		end
	end
	return block
end
'''

SETUP = r'''
dbg("VideoHud", { Hud = "Show" })
dbg("SetDayLook", { Look = "Day" })
dbg("SetTutorialStep", { Step = 5 })
dbg("SetBlockLevel", { Level = 400 })
dbg("SetToolTier", { Tier = 10 })
local ok, data = pcall(HttpService.JSONDecode, HttpService, me:GetAttribute("Progress") or "")
for id, count in (ok and data.Buildings or {}) do
	if count > 0 then dbg("SetBuilding", { Building = id, Count = 0, Upgrades = 0 }) end
end
RS.GoHome:FireServer()
task.wait(2.5)
return "home"'''

WALK = r'''
-- walk up to the ring round the ice (as close as a player gets), facing the block
local root = me.Character.HumanoidRootPart
local block = nearestBlock(root)
me.Character.Humanoid:MoveTo(Vector3.new(block.Position.X, root.Position.Y, block.Position.Z))
task.wait(4)
me.Character.Humanoid:MoveTo(root.Position)
task.wait(0.5)
local flat = Vector3.new(block.Position.X, root.Position.Y, block.Position.Z)
root.CFrame = CFrame.lookAt(root.Position, flat)
task.wait(0.5)
dbg("VideoHud", { Hud = "Hide" })
return string.format("at the ring: %.1f studs from the block's centre (half width %.1f)", (flat - root.Position).Magnitude, block.Size.X / 2)'''

STAND = r'''
-- stand at the held tool's strike distance, straight out from the face we're in front of, facing it
local root = me.Character.HumanoidRootPart
local tool = me.Character:FindFirstChildWhichIsA("Tool")
local ok, rules = pcall(require, RS:FindFirstChild("SwingRules"))
if not tool or not ok or type(rules) ~= "table" or not rules.StrikeDistance then
	return "no strike distance in this code: staying at the ring"
end
local family, tier = tool:GetAttribute("Family"), tool:GetAttribute("SwingTier") or tool:GetAttribute("Tier")
local strike = rules.StrikeDistance(family, tier)
local block = nearestBlock(root)
local half = block.Size.X / 2
local offset = block.CFrame:PointToObjectSpace(root.Position)
local normal
if math.abs(offset.X) > math.abs(offset.Z) then
	normal = Vector3.new(math.sign(offset.X), 0, 0)
else
	normal = Vector3.new(0, 0, math.sign(offset.Z))
end
local along = if normal.X ~= 0 then Vector3.new(0, 0, math.clamp(offset.Z, -half * 0.6, half * 0.6))
	else Vector3.new(math.clamp(offset.X, -half * 0.6, half * 0.6), 0, 0)
local spot = block.CFrame:PointToWorldSpace(normal * (half + strike) + along)
spot = Vector3.new(spot.X, root.Position.Y, spot.Z)
local face = block.CFrame:VectorToWorldSpace(normal)
root.AssemblyLinearVelocity = Vector3.zero
root.CFrame = CFrame.lookAt(spot, spot - Vector3.new(face.X, 0, face.Z))
task.wait(0.8)
local now = block.CFrame:PointToObjectSpace(root.Position)
local off = math.max(math.abs(now.X) - half, 0) ^ 2 + math.max(math.abs(now.Z) - half, 0) ^ 2
return string.format("%s tier %d: standing %.2f studs off the face (strike distance %.2f)", tostring(family), tier, math.sqrt(off), strike)'''

CAMERA = r'''
local root = me.Character.HumanoidRootPart
local look, side = root.CFrame.LookVector, root.CFrame.RightVector
local focus = root.Position + look * 4 + Vector3.new(0, 1.3, 0)
local eye = focus + side * 12.5 + Vector3.new(0, 2.6, 0)
-- hide, on this client only, the small decorations between the camera and the swing (put back afterwards)
local ice = workspace:FindFirstChild("ClientIce")
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local skip = { me.Character }
local hidden = 0
for along = -2, 9, 1.5 do
	for up = -2.5, 6.5, 1.5 do
		local target = root.Position + look * along + Vector3.new(0, up, 0)
		for _ = 1, 4 do
			params.FilterDescendantsInstances = skip
			local hit = workspace:Raycast(eye, target - eye, params)
			if not hit or (hit.Position - eye).Magnitude > (target - eye).Magnitude * 0.97 then break end
			local part = hit.Instance
			table.insert(skip, part)
			if not (ice and part:IsDescendantOf(ice)) and part.Size.Magnitude < 24 and part.Transparency < 1 then
				part.LocalTransparencyModifier = 1
				part:SetAttribute("SwingRecHidden", true)
				hidden += 1
			end
		end
	end
end
-- (execute_luau puts the camera type back when the script ends: set it from a thread that outlives it)
task.delay(0.1, function()
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 50
	cam.CFrame = CFrame.lookAt(eye, focus)
	cam.Focus = CFrame.new(focus)
end)
return "camera set, " .. hidden .. " decorations hidden locally"'''

CODE_GUI = r'''
local g = recGui("Code")
if not g then
	g = Instance.new("ScreenGui") g.Name = "VideoSync" g:SetAttribute("SwingRec", "Code") g.IgnoreGuiInset = true g.DisplayOrder = 10000 g.ResetOnSpawn = false
	local back = Instance.new("Frame") back.Name = "Back" back.BorderSizePixel = 0 back.BackgroundColor3 = Color3.new(0, 0, 0)
	back.AnchorPoint = Vector2.new(0, 1) back.Position = UDim2.new(0, 0, 1, 0)
	back.Size = UDim2.fromOffset(BITS * PITCH + 8, PITCH + 8) back.Parent = g
	for i = 0, BITS - 1 do
		local b = Instance.new("Frame") b.Name = "B" .. i b.BorderSizePixel = 0 b.Size = UDim2.fromOffset(SQ, SQ)
		b.Position = UDim2.fromOffset(6 + i * PITCH, 6) b.BackgroundColor3 = Color3.new(i == 0 and 1 or 0, i == 0 and 1 or 0, i == 0 and 1 or 0)
		b.Parent = back
	end
	g.Parent = me.PlayerGui
end
local v = workspace.CurrentCamera.ViewportSize
return string.format("%d,%d", v.X, v.Y)'''.replace("BITS", str(BITS)).replace("PITCH", str(PITCH)).replace("SQ", str(SQ))

LOG = r'''
local SwingConfig = require(RS.SwingConfig)
local names, swingNames = {}, {}
for name, id in SwingConfig.AnimationIds.R15 do names["rbxassetid://" .. id] = name swingNames[name] = true end
-- (the swings Studio builds from the poses are named by PickSwing; anything else playing, like idle, is the hold)
for name in SwingConfig.R15 or {} do swingNames[name] = true end
local cam = workspace.CurrentCamera
local char = me.Character
local tool = char:FindFirstChild("IceTool")
local tip = tool and tool:FindFirstChild("Tip", true)
local animator = char.Humanoid.Animator
local root = char.HumanoidRootPart
local upper, lower, head = char.UpperTorso, char.LowerTorso, char.Head
local waistAt = upper:FindFirstChild("WaistRigAttachment")
local neckAt = upper:FindFirstChild("NeckRigAttachment")
local shoulderAt = char.RightUpperArm:FindFirstChild("RightShoulderRigAttachment")
local block = nearestBlock(root)
local function signed(p)
	local q = block.CFrame:PointToObjectSpace(p)
	local h = block.Size / 2
	local d = Vector3.new(math.abs(q.X) - h.X, math.abs(q.Y) - h.Y, math.abs(q.Z) - h.Z)
	local outside = Vector3.new(math.max(d.X, 0), math.max(d.Y, 0), math.max(d.Z, 0)).Magnitude
	return outside + math.min(math.max(d.X, d.Y, d.Z), 0)
end
local chipsFolder = workspace:FindFirstChild("ClientEffects")
local function chips()
	local n = 0
	for _, c in (chipsFolder and chipsFolder:GetChildren() or {}) do
		if c.Name == "TapChip" and c.Position.Y > -9000 then n += 1 end
	end
	return n
end
local function r1(x) return math.floor(x * 10 + 0.5) / 10 end
local function r2(x) return math.floor(x * 100 + 0.5) / 100 end
local function scr(p) local v = cam:WorldToViewportPoint(p) return { r1(v.X), r1(v.Y) } end
local function loc(p) local q = root.CFrame:PointToObjectSpace(p) return { r2(q.X), r2(q.Y), r2(q.Z) } end
local function bendOf(up) -- forward bend from upright, degrees (+ = forward)
	local rc = root.CFrame
	return r1(math.deg(math.atan2(up:Dot(rc.LookVector), up:Dot(rc.UpVector))))
end
local code = recGui("Code").Back
local function show(n)
	for i = 1, 11 do
		local on = bit32.extract(n, i - 1) == 1
		code["B" .. i].BackgroundColor3 = on and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
	end
end
local tapEvent = me.PlayerScripts.TapInput.VideoTap
local frames, taps, contacts = {}, {}, {}
local start = os.clock()
-- (the game's own contact moments: TapInput's Studio-only SwingContact, when there is one)
local contactEvent = me.PlayerScripts.TapInput:FindFirstChild("SwingContact")
local contactConn = contactEvent and contactEvent.Event:Connect(function()
	table.insert(contacts, math.floor((os.clock() - start) * 10000) / 10)
end)
local n = 0
RunService:BindToRenderStep("SwingRec", Enum.RenderPriority.Last.Value + 5, function()
	n += 1
	show(n)
	local track
	for _, tr in animator:GetPlayingAnimationTracks() do
		local nm = tr.Animation and (names[tr.Animation.AnimationId] or tr.Animation.Name)
		if nm and swingNames[nm] and not nm:find("Dip") and not nm:find("Lunge") and not nm:find("Stance") and not nm:find("Hold") and tr.WeightCurrent > 0.5 then track = tr end
	end
	local waist = waistAt and waistAt.WorldPosition or lower.Position
	local neck = neckAt and neckAt.WorldPosition or upper.Position
	local tipAt = tip and tip.WorldPosition or tool.Handle.Position
	table.insert(frames, {
		n = n,
		t = math.floor((os.clock() - start) * 10000) / 10,
		s = track and (names[track.Animation.AnimationId] or track.Animation.Name) or "",
		p = track and math.floor(track.TimePosition * 1000) or -1,
		v = track and r2(track.Speed) or 0,
		d = r2(signed(tipAt)),
		tip = scr(tipAt), tipL = loc(tipAt),
		sh = loc(shoulderAt and shoulderAt.WorldPosition or char.RightUpperArm.Position),
		waist = scr(waist), neck = scr(neck), head = scr(head.Position), hip = scr(lower.Position - lower.CFrame.UpVector * 0.4),
		bend = bendOf((neck - waist).Unit), hipBend = bendOf(lower.CFrame.UpVector),
		c = chips(),
	})
end)
for _, at in TIMES do
	local w = at - (os.clock() - start)
	if w > 0 then task.wait(w) end
	table.insert(taps, math.floor((os.clock() - start) * 10000) / 10)
	tapEvent:Fire(nil)
end
task.wait(TAIL)
RunService:UnbindFromRenderStep("SwingRec")
if contactConn then contactConn:Disconnect() end
show(0)
return HttpService:JSONEncode({ taps = taps, contacts = contacts, frames = frames, viewport = { cam.ViewportSize.X, cam.ViewportSize.Y } })'''

RESTORE = r'''
task.delay(0.1, function() workspace.CurrentCamera.CameraType = Enum.CameraType.Custom workspace.CurrentCamera.FieldOfView = 70 end)
for _, n in { "Code", "Magenta" } do local g = recGui(n) if g then g:Destroy() end end
for _, d in workspace:GetDescendants() do
	if d:IsA("BasePart") and d:GetAttribute("SwingRecHidden") then d.LocalTransparencyModifier = 0 d:SetAttribute("SwingRecHidden", nil) end
end
dbg("VideoHud", { Hud = "Show" })
return "camera back"'''


class Game:
    def __init__(self, studio=None):
        self.mcp = StudioMcp()
        if not studio:
            studios = json.loads(self.mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
            playing = [s for s in studios if s.get("mode") == "Play"]
            if len(playing) != 1:
                sys.exit(f"Expected one Studio in Play, found {len(playing)} (start a solo Play, or pass --studio)")
            studio = playing[0]["id"]
        self.sid = studio

    def luau(self, code, ctx="Client", wait=180):
        return str(self.mcp.call("execute_luau", {"code": PRELUDE + code, "datamodel_type": ctx, "studio_id": self.sid}, wait)).strip()

    def key(self, code):
        self.mcp.call("user_keyboard_input", {"datamodel_type": "Client", "studio_id": self.sid,
                                              "actions": [{"action": "keyPress", "key_code": code}]}, 60)


def find_viewport(game, guard, window):
    """The game viewport on the desktop: a magenta screen over the viewport, grabbed only from Studio's own window,
    only while the guard says Studio is in front and uncovered (the picture is never saved)."""
    from PIL import ImageGrab
    import numpy as np
    game.luau(r'''
local g = recGui("Magenta") or Instance.new("ScreenGui")
g.Name = "VideoSync" g:SetAttribute("SwingRec", "Magenta") g.Enabled = true g.IgnoreGuiInset = true g.DisplayOrder = 10001 g.ResetOnSpawn = false
local f = g:FindFirstChild("F") or Instance.new("Frame")
f.Name = "F" f.Size = UDim2.fromScale(1, 1) f.BorderSizePixel = 0 f.BackgroundColor3 = Color3.fromRGB(255, 0, 255) f.Parent = g
g.Parent = me.PlayerGui
return "ok"''')
    try:
        for _ in range(6):
            to_front(guard.pid)
            time.sleep(1.0)
            l, t, r, b = window_rect(window)
            wl, wt, wr, wb = work_area()
            l, t, r, b = max(l, wl), max(t, wt), min(r, wr), min(b, wb)
            # (the guard's points stay 16 px inside: a maximised window's frame reaches under the taskbar)
            area = [(x, y) for x in range(l + 16, r - 16, 80) for y in range(t + 16, b - 16, 80)]
            problem = guard.problem(area)
            if problem:
                print("  viewport search:", problem, flush=True)
                continue
            image = ImageGrab.grab(bbox=(l, t, r, b))
            if guard.problem(area):
                del image
                continue
            a = np.asarray(image.convert("RGB")).astype(int)
            del image
            mask = (a[:, :, 0] > 245) & (a[:, :, 1] < 10) & (a[:, :, 2] > 245)
            rows, cols = np.where(mask.any(axis=1))[0], np.where(mask.any(axis=0))[0]
            if len(rows):
                return l + int(cols[0]), t + int(rows[0]), int(cols[-1] - cols[0] + 1), int(rows[-1] - rows[0] + 1)
        return None
    finally:
        game.luau('local g = recGui("Magenta") if g then g:Destroy() end return "ok"')


def read_frames(video, w, h):
    import numpy as np
    proc = subprocess.Popen([ffmpeg_exe(), "-v", "error", "-i", video, "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                            stdout=subprocess.PIPE)
    size = w * h * 3
    while True:
        raw = proc.stdout.read(size)
        if len(raw) < size:
            break
        yield np.frombuffer(raw, np.uint8).reshape(h, w, 3)
    proc.wait()


def decode(frame, h, scale):
    """The frame code in the bottom-left corner: the frame number, or None if the code isn't there."""
    y = h - int(round((PITCH + 8 - 6 - SQ / 2) * scale))
    bits = []
    for i in range(BITS):
        x = int(round((6 + i * PITCH + SQ / 2) * scale))
        value = frame[y - 1:y + 2, x - 1:x + 2].mean()
        if 60 < value < 195:
            return None
        bits.append(value >= 128)
    if not bits[0] or bits[-1]:
        return None
    return sum(1 << (i - 1) for i in range(1, 12) if bits[i])


def check_codes(video, w, h, scale=1.0):
    bad = total = 0
    for frame in read_frames(video, w, h):
        total += 1
        if decode(frame, h, scale) is None:
            bad += 1
    return bad, total


def record_take(game, guard, ffmpeg, area, out, name, code, seconds):
    """One guarded take. Returns (the in-game log, None), or (None, why) if the guard stopped it: the take is then
    deleted, unviewed."""
    x, y, w, h = area
    video = os.path.join(out, f"{name}_capture.mp4")
    report = video + ".log"
    remove(video, report)
    to_front(guard.pid)
    time.sleep(1.0)
    reason = guard.problem()
    if reason:
        return None, reason
    command = [ffmpeg, "-hide_banner", "-y", "-f", "lavfi", "-i",
               f"ddagrab=output_idx=0:framerate={FPS}:draw_mouse=0:video_size={w}x{h}:offset_x={x}:offset_y={y}",
               "-t", f"{seconds:.2f}", "-vf", "hwdownload,format=bgra",
               "-c:v", "libx264", "-preset", "ultrafast", "-crf", "12", "-pix_fmt", "yuv444p", video]
    proc = subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=open(report, "w"))
    stopped = {"reason": None}
    done = threading.Event()

    def watch():
        while not done.is_set() and proc.poll() is None:
            problem = guard.problem()
            if problem:
                stopped["reason"] = problem
                proc.kill()
                return
            time.sleep(0.02)
    watcher = threading.Thread(target=watch, daemon=True)
    watcher.start()
    time.sleep(0.8)
    result = None
    if not stopped["reason"]:
        result = game.luau(code, wait=120)
    try:
        proc.wait(timeout=seconds + 20)  # (the watcher keeps checking until ffmpeg ends by itself)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait()
    done.set()
    watcher.join(timeout=1)
    if stopped["reason"] or guard.problem() or not result:
        remove(video, report)
        return None, stopped["reason"] or "Studio lost the front after the take"
    data = json.loads(result[result.find("{"): result.rfind("}") + 1])
    # every captured frame must carry a valid frame code (the viewport, nothing else); otherwise delete it unviewed
    bad, total = check_codes(video, w, h, w / data["viewport"][0])
    if total == 0 or bad > 0:
        remove(video, report)
        return None, f"{bad} of {total} frames without a valid frame code"
    data["capture"] = os.path.basename(video)
    data["area"] = area
    return data, None


def record(options):
    out = options.outdir
    os.makedirs(out, exist_ok=True)
    tiers = dict(TOOLS)
    for item in options.tiers or []:
        family, tier = item.split("=")
        tiers[family] = int(tier)
    families = [f for f, _ in TOOLS if not options.families or f in options.families]
    window = studio_handle()
    guard = Guard(pid_of(window))
    game = Game(options.studio)
    ffmpeg = ffmpeg_exe()
    keep_awake(True)
    game.luau('workspace:SetAttribute("StudioIgnoreOwnedPasses", true) return "ok"', "Server", 60)
    try:
        print(game.luau(SETUP), flush=True)
        # (an open window blurs the world: close them, the Welcome Back screen included)
        for _ in range(2):
            game.key("ButtonB")
            time.sleep(0.6)
        print(game.luau(WALK), flush=True)
        area = find_viewport(game, guard, window)
        if not area:
            sys.exit("Couldn't find the viewport with Studio in front and uncovered: nothing recorded")
        x, y, w, h = area
        area = (x, y, w // 2 * 2, h // 2 * 2)
        guard.watch_area(*area)
        viewport = game.luau(CODE_GUI)
        print("viewport on the desktop:", area, "game viewport", viewport, flush=True)
        for family in families:
            tier = tiers[family]
            print(game.luau(f'return dbg("SetEquippedTool", {{ Tier = {tier} }})'), flush=True)
            time.sleep(2.0)
            if options.at == "strike":
                print(game.luau(STAND), flush=True)
            print(game.luau(CAMERA), flush=True)
            time.sleep(1.0)
            for take, (times, tail) in TAKES.items():
                name = f"{family}_{take}"
                code = LOG.replace("TIMES", "{" + ",".join(f"{t:.4f}" for t in times) + "}").replace("TAIL", str(tail))
                data = None
                for _ in range(3):
                    data, reason = record_take(game, guard, ffmpeg, area, out, name, code, 0.8 + times[-1] + tail + 2.5)
                    if data:
                        break
                    print(f"  {name}: stopped and deleted unviewed ({reason}); trying again", flush=True)
                    time.sleep(3.0)
                if not data:
                    sys.exit(f"{name}: Studio wasn't kept in front; stopped (every stopped take was deleted unviewed)")
                data.update(family=family, tier=tier, take=take)
                with open(os.path.join(out, f"{name}_log.json"), "w") as handle:
                    json.dump(data, handle)
                dts = [b["t"] - a["t"] for a, b in zip(data["frames"], data["frames"][1:])]
                print(f"  {name}: {len(data['frames'])} logged frames, median {sorted(dts)[len(dts) // 2]:.1f} ms", flush=True)
                time.sleep(1.0)
    finally:
        try:
            game.luau(RESTORE)
        finally:
            game.luau('workspace:SetAttribute("StudioIgnoreOwnedPasses", nil) return "ok"', "Server", 60)
            keep_awake(False)
    annotate(options)


# Annotation --------------------------------------------------------------------------------------------------------------

SLOW = 4  # 0.25x
OUT_FPS = 60
YELLOW, CYAN, RED, GREEN, WHITE = (255, 214, 0), (0, 230, 255), (255, 60, 60), (60, 230, 90), (255, 255, 255)
_fonts = {}


def font(size, bold=True):
    from PIL import ImageFont
    key = (size, bold)
    if key not in _fonts:
        _fonts[key] = ImageFont.load_default()
        for name in (("segoeuib.ttf", "arialbd.ttf") if bold else ("segoeui.ttf", "arial.ttf")):
            try:
                _fonts[key] = ImageFont.truetype(os.path.join(r"C:\Windows\Fonts", name), size)
                break
            except OSError:
                pass
    return _fonts[key]


def analyse(log):
    import numpy as np
    frames, taps = log["frames"], log["taps"]
    t = [f["t"] for f in frames]

    def at(time_ms):
        return next((i for i, v in enumerate(t) if v >= time_ms), len(t) - 1)
    tap_idx = [at(x) for x in taps]
    rest_frames = [f["bend"] for f in frames[:max(1, tap_idx[0] - 1)]]
    rest = sorted(rest_frames)[len(rest_frames) // 2]
    rest_hip = sorted(f["hipBend"] for f in frames[:max(1, tap_idx[0] - 1)])[max(0, (tap_idx[0] - 1) // 2)]
    closest = []
    for k, i in enumerate(tap_idx):
        end = tap_idx[k + 1] if k + 1 < len(tap_idx) else at(t[i] + 1000)
        closest.append(min(range(i, max(end, i + 1)), key=lambda q: frames[q]["d"]))
    chips_at = []
    for i in tap_idx:
        chips_at.append(next((q for q in range(i, len(frames)) if frames[q]["c"] > (frames[i - 1]["c"] if i else 0)), None))

    def direction(f):
        v = np.array(f["tipL"]) - np.array(f["sh"])
        return v / (np.linalg.norm(v) + 1e-9)

    def angle(a, b):
        return math.degrees(math.acos(max(-1, min(1, float(a @ b)))))
    arcs = []
    for k, i in enumerate(tap_idx):
        span = list(range(max(i - 1, 0), closest[k] + 1))
        dirs = [direction(frames[q]) for q in span]
        top = max(range(len(dirs)), key=lambda q: angle(dirs[q], dirs[-1]))
        arcs.append({"strike_arc_deg": round(angle(dirs[top], dirs[-1]), 1),  # the wind-up's furthest point to contact
                     "windup_ms": round(frames[span[top]]["t"] - taps[k], 1),
                     "windup_from_hold_deg": round(angle(dirs[0], dirs[top]), 1)})
    bends = [f["bend"] - rest for f in frames[tap_idx[0]:]]
    hips = [f["hipBend"] - rest_hip for f in frames[tap_idx[0]:]]
    return {"tap_idx": tap_idx, "closest": closest, "chips_at": chips_at, "rest_bend": rest, "rest_hip": rest_hip,
            "max_forward_bend": round(max(bends), 1), "max_back_bend": round(-min(bends), 1),
            "max_hip_bend": round(max(hips), 1), "arcs": arcs}


def outlined(draw, xy, text, fnt, fill, anchor="la"):
    draw.text(xy, text, font=fnt, fill=fill, anchor=anchor, stroke_width=3, stroke_fill=(0, 0, 0))


def cover_code(image, scale):
    from PIL import ImageDraw
    w, h = image.size
    ImageDraw.Draw(image).rectangle([0, h - int((PITCH + 8) * scale) - 2, int((BITS * PITCH + 8) * scale) + 2, h], fill=(20, 24, 32))


def annotate_frame(image, log, info, i, scale, label, slow_label=True, cell=False):
    from PIL import ImageDraw
    frames, taps = log["frames"], log["taps"]
    f = frames[i]
    w, h = image.size
    cover_code(image, scale)
    draw = ImageDraw.Draw(image)

    def P(p):
        return (p[0] * scale, p[1] * scale)
    tap_idx = info["tap_idx"]
    last_tap = max([k for k in tap_idx if k <= i], default=None)
    single = len(taps) == 1
    # the tool head's path: the whole swing so far (one tap), the last 12 frames (fast)
    first = max(0, last_tap - 2) if (single and last_tap is not None) else max(0, i - 12)
    pts = [P(frames[q]["tip"]) for q in range(first, i + 1)]
    for a in range(1, len(pts)):
        fade = 0.35 + 0.65 * a / max(1, len(pts) - 1)
        draw.line([pts[a - 1], pts[a]], fill=(0, 0, 0), width=8)
        draw.line([pts[a - 1], pts[a]], fill=tuple(int(c * fade) for c in YELLOW), width=4)
    for p in pts[:-1]:
        draw.ellipse([p[0] - 3, p[1] - 3, p[0] + 3, p[1] + 3], fill=YELLOW)
    if pts:
        x, y = pts[-1]
        draw.ellipse([x - 9, y - 9, x + 9, y + 9], outline=(0, 0, 0), width=5)
        draw.ellipse([x - 9, y - 9, x + 9, y + 9], outline=YELLOW, width=3)
    # the closest approach to the ice, once passed
    for k, j in enumerate(info["closest"]):
        if j <= i and (single or i - j < 8):
            x, y = P(frames[j]["tip"])
            draw.ellipse([x - 14, y - 14, x + 14, y + 14], outline=(0, 0, 0), width=6)
            draw.ellipse([x - 14, y - 14, x + 14, y + 14], outline=RED, width=3)
            if single and not cell:
                outlined(draw, (x + 18, y - 10), f"closest to the ice: {frames[j]['d']:.1f} studs (+{frames[j]['t'] - taps[k]:.0f} ms)", font(15), RED)
    # the spine
    spine = [P(f[k]) for k in ("hip", "waist", "neck", "head")]
    draw.line(spine, fill=(0, 0, 0), width=9, joint="curve")
    draw.line(spine, fill=CYAN, width=5, joint="curve")
    for p in spine:
        draw.ellipse([p[0] - 5, p[1] - 5, p[0] + 5, p[1] + 5], fill=CYAN, outline=(0, 0, 0))
    bend = f["bend"] - info["rest_bend"]
    hx, hy = spine[-1]
    outlined(draw, (hx, hy - 40), f"torso {bend:+.0f}°" + (" fwd" if bend > 0.5 else " back" if bend < -0.5 else ""), font(20), CYAN, "ma")
    if cell:
        return image
    # the header
    since = f["t"] - taps[[q for q in range(len(tap_idx)) if tap_idx[q] <= i][-1]] if last_tap is not None else None
    title = f"{TOOL_NAMES.get(log['tier'], 'Tier ' + str(log['tier']))} ({log['family']}, tier {log['tier']}) - {'one tap' if single else '12 taps/s'} - {label}"
    if slow_label:
        title += " - 0.25x"
    outlined(draw, (16, 12), title, font(26), WHITE)
    line2 = (f"+{since:.0f} ms after the tap" if since is not None else "before the tap") + \
        (f"   swing {f['s']} at {f['p']} ms x{f['v']:.2f}" if f["s"] else "   (holding)")
    outlined(draw, (16, 46), line2, font(20), WHITE)
    outlined(draw, (16, 72), f"tool tip to the ice: {f['d']:.1f} studs   chips flying: {f['c']}", font(20), WHITE)
    if last_tap is not None and f["t"] - taps[tap_idx.index(last_tap)] < 70:
        draw.rounded_rectangle([w - 150, 14, w - 16, 54], 10, fill=GREEN, outline=(0, 0, 0), width=3)
        draw.text((w - 83, 34), "TAP", font=font(26), fill=(0, 0, 0), anchor="mm")
    # the timeline
    t0, t1 = frames[0]["t"], frames[-1]["t"]
    left, right, y = 260, w - 30, h - 26

    def X(time_ms):
        return left + (right - left) * (time_ms - t0) / max(1, t1 - t0)
    draw.rectangle([left, y - 4, right, y + 4], fill=(40, 40, 50), outline=(0, 0, 0))
    for tap in taps:
        draw.line([X(tap), y - 12, X(tap), y + 12], fill=GREEN, width=3)
    for j in info["closest"]:
        draw.line([X(frames[j]["t"]), y - 9, X(frames[j]["t"]), y + 9], fill=RED, width=3)
    draw.polygon([(X(f["t"]), y - 6), (X(f["t"]) - 8, y - 20), (X(f["t"]) + 8, y - 20)], fill=WHITE, outline=(0, 0, 0))
    outlined(draw, (left - 10, y), "green: tap  red: closest", font(15), WHITE, "rm")
    return image


def sheet_frames(log, info):
    frames, taps = log["frames"], log["taps"]
    i0 = info["tap_idx"][0]
    if len(taps) == 1:
        picks = [q for q in range(max(0, i0 - 1), len(frames)) if frames[q]["t"] - taps[0] <= 400]
        picks += [q for q in range(picks[-1] + 3, len(frames), 3) if frames[q]["t"] - taps[0] <= 1050]
        return picks
    return [q for q in range(i0, len(frames)) if frames[q]["t"] - taps[0] <= 600]


def crop_box(log, picks, scale, w, h):
    xs, ys = [], []
    for q in picks:
        for k in ("tip", "head", "hip", "neck"):
            xs.append(log["frames"][q][k][0] * scale)
            ys.append(log["frames"][q][k][1] * scale)
    pad = 110
    l, r, t, b = min(xs) - pad, max(xs) + pad, min(ys) - pad - 30, max(ys) + pad
    cw, ch = r - l, b - t  # 4:3, within the frame
    if cw / ch < 4 / 3:
        extra = (ch * 4 / 3 - cw) / 2
        l, r = l - extra, r + extra
    else:
        extra = (cw * 3 / 4 - ch) / 2
        t, b = t - extra, b + extra
    return int(max(0, l)), int(max(0, t)), int(min(w, r)), int(min(h, b))


def make_sheet(out, name, label, log, info, picks, cells, cell_w, cell_h):
    from PIL import Image, ImageDraw
    cols = 6
    rows = math.ceil(len(picks) / cols)
    label_h, head_h, gap = 44, 110, 8
    sheet = Image.new("RGB", (cols * (cell_w + gap) + gap, head_h + rows * (cell_h + label_h + gap) + gap), (18, 22, 30))
    draw = ImageDraw.Draw(sheet)
    frames, taps = log["frames"], log["taps"]
    single = len(taps) == 1
    draw.text((gap + 4, 10), f"{TOOL_NAMES.get(log['tier'], 'Tier ' + str(log['tier']))} ({log['family']}, tier {log['tier']}) - "
              f"{'one tap' if single else '12 taps a second'} - {label}", font=font(26), fill=WHITE)
    a, j, c = info["arcs"][0], info["closest"][0], info["chips_at"][0]
    draw.text((gap + 4, 46), f"first swing: tool head arc {a['strike_arc_deg']:.0f}° from the top of the wind-up (+{a['windup_ms']:.0f} ms, "
              f"{a['windup_from_hold_deg']:.0f}° off the hold) to its closest point, closest {frames[j]['d']:.1f} studs from the ice at "
              f"+{frames[j]['t'] - taps[0]:.0f} ms; chips from +{(frames[c]['t'] - taps[0]) if c is not None else float('nan'):.0f} ms",
              font=font(15), fill=WHITE)
    draw.text((gap + 4, 68), f"torso (waist to neck) bend: up to {info['max_forward_bend']:.0f}° forward, {info['max_back_bend']:.0f}° back "
              f"(from its rest {info['rest_bend']:+.0f}°); hips up to {info['max_hip_bend']:.0f}°", font=font(15), fill=WHITE)
    draw.text((gap + 4, 88), "yellow: the tool head's path   cyan: hip-waist-neck-head   red ring: closest to the ice   "
              "border: green = tap frame, red = closest frame" + ("" if single else "   (every frame)"), font=font(15), fill=(170, 180, 200))
    tap_frames, closest = set(info["tap_idx"]), set(info["closest"])
    for n, wanted in enumerate(picks):
        cx = gap + (n % cols) * (cell_w + gap)
        cy = head_h + (n // cols) * (cell_h + label_h + gap)
        q = next((wanted + d for d in (0, 1, -1, 2, -2) if wanted + d in cells), wanted)
        if q in cells:
            sheet.paste(cells[q], (cx, cy))
            if q != wanted:
                draw.rectangle([cx, cy, cx + cell_w, cy + 20], fill=(18, 22, 30))
                draw.text((cx + 4, cy + 2), f"frame {q - wanted:+d}: the one wanted wasn't captured", font=font(14), fill=(255, 200, 120))
        else:
            draw.rectangle([cx, cy, cx + cell_w, cy + cell_h], fill=(60, 20, 20))
            draw.text((cx + 10, cy + 10), "frame not captured", font=font(15), fill=WHITE)
        border = GREEN if wanted in tap_frames else RED if wanted in closest else None
        if border:
            draw.rectangle([cx - 3, cy - 3, cx + cell_w + 2, cy + cell_h + 2], outline=border, width=4)
        f = frames[q]
        last = max([k for k, i in enumerate(info["tap_idx"]) if i <= q], default=None)
        since = f"+{f['t'] - taps[last]:.0f} ms" if last is not None else f"{f['t'] - taps[0]:.0f} ms"
        draw.text((cx + 2, cy + cell_h + 3), f"{since}   {f['s'] or 'hold'} {f['p'] if f['s'] else ''}", font=font(15), fill=WHITE)
        draw.text((cx + 2, cy + cell_h + 22), f"tip-ice {f['d']:.1f}   torso {f['bend'] - info['rest_bend']:+.0f}°   chips {f['c']}",
                  font=font(15), fill=(190, 200, 215))
    sheet.save(os.path.join(out, f"{name}_sheet.png"), optimize=True)


def process(out, name, label):
    from PIL import Image
    log = json.load(open(os.path.join(out, f"{name}_log.json")))
    capture = os.path.join(out, log["capture"])
    _, _, w, h = log["area"]
    scale = w / log["viewport"][0]
    info = analyse(log)
    frames = log["frames"]
    by_n = {f["n"]: k for k, f in enumerate(frames)}
    picks = sheet_frames(log, info)
    # (each pick's neighbours too: a pick the capture missed shows the nearest captured frame instead)
    pick_set = {q + d for q in picks for d in (-2, -1, 0, 1, 2) if 0 <= q + d < len(frames)}
    box = crop_box(log, picks, scale, w, h)
    cell_w = 330
    cell_h = int(cell_w * (box[3] - box[1]) / (box[2] - box[0]))
    cells = {}
    ff = ffmpeg_exe()

    def encoder(path, rate):
        return subprocess.Popen([ff, "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{w}x{h}", "-r", str(rate),
                                 "-i", "-", "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p",
                                 "-movflags", "+faststart", path], stdin=subprocess.PIPE)
    real = encoder(os.path.join(out, f"{name}_60fps.mp4"), 60)
    slow = encoder(os.path.join(out, f"{name}_025x.mp4"), OUT_FPS)
    seen, last_index, dropped, dup = set(), None, 0, 0
    previous = None  # (log index, marked image)
    next_out = frames[0]["t"]  # game time (ms) of the next 0.25x output frame
    step = 1000 / OUT_FPS / SLOW
    for raw in read_frames(capture, w, h):
        n = decode(raw, h, scale)
        if n is None:
            raise SystemExit(f"{name}: a frame without its code (shouldn't happen after the recorder's check)")
        if n == 0 or n not in by_n:
            continue
        if n in seen:
            dup += 1
            continue
        seen.add(n)
        k = by_n[n]
        if last_index is not None and k > last_index + 1:
            dropped += k - last_index - 1
        last_index = k
        plain = Image.fromarray(raw.copy())
        cover_code(plain, scale)
        real.stdin.write(plain.tobytes())
        marked = annotate_frame(Image.fromarray(raw.copy()), log, info, k, scale, label)
        if previous is not None:
            while next_out < frames[k]["t"]:
                slow.stdin.write(previous[1].tobytes())
                next_out += step
        previous = (k, marked)
        if k in pick_set:
            cells[k] = annotate_frame(Image.fromarray(raw.copy()), log, info, k, scale, label, slow_label=False, cell=True) \
                .crop(box).resize((cell_w, cell_h), Image.LANCZOS)
    if previous is not None:
        for _ in range(SLOW):
            slow.stdin.write(previous[1].tobytes())
    for p in (real, slow):
        p.stdin.close()
        p.wait()
    make_sheet(out, name, label, log, info, picks, cells, cell_w, cell_h)
    summary = {"name": name, "family": log["family"], "tier": log["tier"], "tool": TOOL_NAMES.get(log["tier"]),
               "frames_logged": len(frames), "capture_frames_dropped": dropped, "capture_frames_duplicated": dup,
               "taps_ms": log["taps"],
               "closest_ms_after_tap": [round(frames[j]["t"] - tap, 1) for j, tap in zip(info["closest"], log["taps"])],
               "closest_studs": [frames[j]["d"] for j in info["closest"]],
               "chips_ms_after_tap": [round(frames[j]["t"] - tap, 1) if j is not None else None for j, tap in zip(info["chips_at"], log["taps"])],
               "contacts_ms": log.get("contacts", []),
               "rest_torso_bend_deg": info["rest_bend"], "max_forward_bend_deg": info["max_forward_bend"],
               "max_back_bend_deg": info["max_back_bend"], "max_hip_bend_deg": info["max_hip_bend"], "arcs": info["arcs"]}
    remove(capture, capture + ".log")
    return summary


def label_of(options):
    if options.label:
        return options.label
    base = os.path.basename(os.path.normpath(options.outdir))
    return base.split("-", 1)[1] if base.startswith("swings-") else base


def annotate(options):
    out, label = options.outdir, label_of(options)
    only = getattr(options, "takes", None) or []
    names = sorted(n[:-9] for n in os.listdir(out) if n.endswith("_log.json"))
    names = [n for n in names if not only or n in only]
    path = os.path.join(out, f"swings_{label}_summary.json")
    summaries = json.load(open(path)) if os.path.exists(path) else {}
    for name in names:
        if not os.path.exists(os.path.join(out, json.load(open(os.path.join(out, f"{name}_log.json")))["capture"])):
            print(name, "already annotated")
            continue
        s = summaries[name] = process(out, name, label)
        print(f"{name}: closest {s['closest_studs'][:3]} at {s['closest_ms_after_tap'][:3]} ms; chips {s['chips_ms_after_tap'][:2]} ms; "
              f"bend +{s['max_forward_bend_deg']}° (hips {s['max_hip_bend_deg']}°); arc {s['arcs'][0]}; "
              f"dropped {s['capture_frames_dropped']}, dup {s['capture_frames_duplicated']}", flush=True)
    json.dump(summaries, open(path, "w"), indent=1)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = parser.add_subparsers(dest="command", required=True)
    rec = sub.add_parser("record")
    rec.add_argument("outdir")
    rec.add_argument("--label")
    rec.add_argument("--families", nargs="*")
    rec.add_argument("--tiers", nargs="*", help="family=tier, e.g. pick=4")
    rec.add_argument("--at", choices=["strike", "ring"], default="strike",
                     help="where each tool's takes stand: its strike distance (default) or the ring round the ice")
    rec.add_argument("--studio", help="studio_id from list_roblox_studios (default: the one in Play)")
    ann = sub.add_parser("annotate")
    ann.add_argument("outdir")
    ann.add_argument("--label")
    ann.add_argument("takes", nargs="*")
    options = parser.parse_args()
    if options.command == "record":
        record(options)
    else:
        annotate(options)


if __name__ == "__main__":
    main()
