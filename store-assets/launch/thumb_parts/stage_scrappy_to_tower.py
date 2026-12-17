"""stage_scrappy_to_tower.py - the two captures of the "Scrappy to dark tower" store thumbnail (thumb_scrappy_to_tower.png):
the same plot from the same low three-quarter camera, first as a brand-new player's (the Scrappy Ice Pick Post, Heat Lamp
and Chisel Mill at 1 owned, a Fresh Snow block, the default avatar with the Ice Pick), then maxed (all eight buildings at
100 owned, Masterwork dark towers, a Frozen Core block, every building's attack held at its strike). Everything is the
game's own, captured in a real Play: the debug actions stage the save (the Studio test save, never a live one).

Needs: a solo Play running (Studio in front, the Device Simulator on HD 1080 at Actual Resolution, set in Edit before
Play, so a capture is a native 1920x1080), the Day look and the Christmas event on (its default).

    python store-assets/launch/thumb_parts/stage_scrappy_to_tower.py before [--frames 4]
    python store-assets/launch/thumb_parts/stage_scrappy_to_tower.py after [--frames 8]
    python store-assets/launch/thumb_parts/stage_scrappy_to_tower.py run [--idle 120]    (before, then after)
    python store-assets/launch/thumb_parts/stage_scrappy_to_tower.py camera        (only the camera and the hiding)
    python store-assets/launch/thumb_parts/stage_scrappy_to_tower.py shoot before  (frames of the plot as it stands)
    python store-assets/launch/thumb_parts/stage_scrappy_to_tower.py pick before 2  (frame 2 -> thumb_parts/scrappy_before.png)

Run "before" first (it resets the save), then "after" in the same Play. Frames go to --out (a scratch folder, not in Git);
"pick" copies the chosen one to thumb_parts/scrappy_<which>.png. "run" does before and after in turn.

The PC may be in use (the developer sometimes plays a game on it): nothing ever takes the focus from someone using it.
Each step waits until there has been no real input for --idle seconds (GetLastInputInfo), keeps the display awake, then
brings Studio to the front once. A take counts only if Studio was the front window before and after it and it isn't
blank (visual_review's privacy guard); otherwise it is deleted unviewed, and the script waits for the PC to be idle again
(never pulling Studio back over an app someone has just clicked).

What it changes, all undone by stopping the Play: the save (the Studio store's test record), the server attribute
StudioIgnoreOwnedPasses (the developer's Auto Pick pass would break the block), the client's camera (a RenderStep
binding reading the Workspace attributes ThumbCam and ThumbFov), every ScreenGui (off), name tags, station badges, name
boards, plot signs and any text with the player's name or "Dummy" (off), and StudioAttackHold (client).
"""
import argparse, io, json, os, shutil, sys, tempfile, time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.join(REPO, "tools"))
from visual_review import Studio, blank, front_pid, studio_pid  # noqa: E402

# The camera: inside the plot by its west wall, low, looking across the block to the east (the back pads on the right) (Roblox studs; the
# block stands at (0, 13.5, 175), 16 x 20 x 16 at level 400). The left half shows the Heat Lamp's and Chisel Mill's pads
# (the BEFORE side of the split), the right half the Wrecking Crane's and Lava Pump's (the dark towers' attacks); the
# Ice Pick Post's pad is behind the camera, so the Shadow Spire's arm reaches in from the left.
CAMERA = (-41.0, 3.5, 155.0)
LOOK = (2.0, 14.0, 171.0)
FOV = 66
AVATAR_AT, AVATAR_FACING = (-13.0, 7.2, 162.0), (-7.0, 7.2, 168.0)  # beside the block's west face, facing it
DEFAULT_OUT = os.path.join(tempfile.gettempdir(), "scrappy_to_tower_frames")

# Roblox's default avatar ("bacon hair"), the items stage_titan_player.py uses.
DEFAULT_AVATAR = """
local plr = game.Players:GetPlayers()[1]
local hum = plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
if not hum then return "no character" end
local d = Instance.new("HumanoidDescription")
d.Head, d.Torso, d.RightArm, d.LeftArm, d.LeftLeg, d.RightLeg = 86498048, 86500008, 86500036, 86500054, 86500064, 86500078
d.HairAccessory, d.Shirt, d.Pants, d.Face = "63690008", 144076358, 144076760, 144075659
local skin = Color3.fromRGB(234, 184, 146)
d.HeadColor, d.TorsoColor, d.LeftArmColor, d.RightArmColor, d.LeftLegColor, d.RightLegColor = skin, skin, skin, skin, skin, skin
hum:ApplyDescriptionReset(d)
return "default avatar on"
"""

PLACE_AVATAR = """
local char = game.Players:GetPlayers()[1].Character
local hrp = char and char:FindFirstChild("HumanoidRootPart")
if not hrp then return "no character" end
hrp.Anchored = true
char:PivotTo(CFrame.lookAt(Vector3.new(%s), Vector3.new(%s)))
return "avatar placed"
"""

# The camera (bound once per Play: a binding can only be unbound by the script run that made it) and the hiding loop.
CLIENT_SETUP = """
local Players, RunService = game:GetService("Players"), game:GetService("RunService")
local me = Players.LocalPlayer
workspace:SetAttribute("ThumbCam", CFrame.lookAt(Vector3.new(%s), Vector3.new(%s)))
workspace:SetAttribute("ThumbFov", %s)
local VERSION = 2 -- (a new version binds again: a binding only goes away with the Play)
if workspace:GetAttribute("ThumbSetup") == VERSION then return "camera moved" end
workspace:SetAttribute("ThumbSetup", VERSION)
local hidden = {} -- (BillboardGuis the game turns back on, such as the station badges: off again every frame)
task.delay(0, function()
	RunService:BindToRenderStep("ThumbCam", Enum.RenderPriority.Last.Value + 10, function()
		local cf = workspace:GetAttribute("ThumbCam")
		if typeof(cf) ~= "CFrame" then return end
		local cam = workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = cf
		cam.FieldOfView = workspace:GetAttribute("ThumbFov") or 70
	end)
	RunService:BindToRenderStep("ThumbHide" .. VERSION, Enum.RenderPriority.Last.Value + 11, function()
		for gui in hidden do
			if gui.Enabled then gui.Enabled = false end
		end
	end)
end)
local names = { me.Name:lower(), me.DisplayName:lower(), "dummy" }
local function named(gui)
	for _, d in gui:GetDescendants() do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			local text = d.Text:lower()
			for _, n in names do
				if string.find(text, n, 1, true) then return true end
			end
		end
	end
	return false
end
task.spawn(function()
	while workspace:GetAttribute("ThumbSetup") == VERSION do
		for _, gui in me.PlayerGui:GetChildren() do
			if gui:IsA("ScreenGui") and gui.Enabled then gui.Enabled = false end
		end
		for _, plr in Players:GetPlayers() do
			local char = plr.Character
			if char then
				local hum = char:FindFirstChildOfClass("Humanoid")
				if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
				for _, d in char:GetDescendants() do
					if d:IsA("BillboardGui") then hidden[d] = true end
				end
			end
		end
		for _, d in workspace.Plots:GetDescendants() do
			if d:IsA("BillboardGui") then
				hidden[d] = true
			elseif d:IsA("SurfaceGui") and d.Parent and (d.Parent.Name == "Sign" or string.find(d.Parent.Name, "NameBoard")) then
				d.Enabled = false
			end
		end
		for _, d in workspace:GetDescendants() do
			if (d:IsA("SurfaceGui") or d:IsA("BillboardGui")) and d.Enabled and not d:IsDescendantOf(workspace.Plots) and named(d) then
				d.Enabled = false
				hidden[d] = true
			end
		end
		task.wait(0.5)
	end
end)
return "camera bound, hiding on"
"""

BLOCK_STATE = """
local b = workspace.Plots.Plot1.Block
return game:GetService("HttpService"):JSONEncode({ Layer = b:GetAttribute("Layer"), Level = b:GetAttribute("Level"),
	AwaitTap = b:GetAttribute("AwaitTap"), Present = b:GetAttribute("PresentBlock"), Creature = b:GetAttribute("CreatureId"), Hp = b:GetAttribute("Hp"),
	HpMax = b:GetAttribute("HpMax"), Strikes = workspace:GetAttribute("StudioAttackStrikes") })
"""


def idle_seconds():
    import ctypes

    class LastInput(ctypes.Structure):
        _fields_ = [("cbSize", ctypes.c_uint), ("dwTime", ctypes.c_uint)]

    info = LastInput(ctypes.sizeof(LastInput), 0)
    ctypes.windll.user32.GetLastInputInfo(ctypes.byref(info))
    return ((ctypes.windll.kernel32.GetTickCount() - info.dwTime) & 0xFFFFFFFF) / 1000


def keep_awake(on=True):
    import ctypes
    # ES_CONTINUOUS | ES_SYSTEM_REQUIRED | ES_DISPLAY_REQUIRED: the display must stay on for a capture
    ctypes.windll.kernel32.SetThreadExecutionState(0x80000000 | (0x00000003 if on else 0))


def raise_window(pid):
    """Studio to the front: a tap of Alt lets this process hand the foreground over (Windows refuses otherwise)."""
    import ctypes, subprocess
    handle = subprocess.run(["powershell", "-NoProfile", "-Command", f"(Get-Process -Id {pid}).MainWindowHandle"],
                            capture_output=True, text=True).stdout.strip()
    if not handle.isdigit():
        return False
    user32 = ctypes.windll.user32
    user32.keybd_event(0x12, 0, 0, 0)
    user32.keybd_event(0x12, 0, 2, 0)
    user32.SetForegroundWindow(ctypes.c_void_p(int(handle)))
    time.sleep(1.0)
    return front_pid() == pid


def vec(v):
    return ", ".join(repr(float(x)) for x in v)


class Stage:
    def __init__(self, out, idle):
        self.studio = Studio()
        self.pid = studio_pid()
        self.out = out
        self.idle = idle
        os.makedirs(out, exist_ok=True)
        keep_awake(True)

    def wait_for_studio(self, deadline=4 * 3600):
        """Studio in front without taking it from someone: already there, or after --idle seconds without input."""
        if front_pid() == self.pid:
            return True
        started, said = time.time(), False
        while time.time() - started < deadline:
            if idle_seconds() >= self.idle:
                if raise_window(self.pid):
                    print(f"  (the PC idle {self.idle:.0f} s: Studio brought to the front)", flush=True)
                    return True
            elif not said:
                print(f"  (the PC is in use: waiting for {self.idle:.0f} s without input)", flush=True)
                said = True
            time.sleep(10)
        sys.exit("gave up: the PC was never idle long enough")

    def capture(self, name):
        for _ in range(6):
            self.wait_for_studio()
            png = self.studio.capture(name)
            if front_pid() != self.pid:
                print("  (guard: Studio wasn't in front for the whole take: deleted unviewed)", flush=True)
                continue
            if png and blank(png):
                print("  (guard: a blank take deleted)", flush=True)
                time.sleep(1)
                continue
            return png
        return None

    def client(self, code, timeout=120):
        return self.studio.luau(code, "Client", timeout)

    def server(self, code, timeout=120):
        return self.studio.luau(code, "Server", timeout)

    def debug(self, action, args=None):
        code = ('local RS = game:GetService("ReplicatedStorage") local me = game.Players.LocalPlayer '
                'local r = RS.DebugRequest:InvokeServer("Run", { Action = %s, Target = me.UserId, Args = '
                'game:GetService("HttpService"):JSONDecode(%s), Confirmed = true }) '
                'return game:GetService("HttpService"):JSONEncode(r)') % (json.dumps(action), json.dumps(json.dumps(args or {})))
        result = self.client(code)
        print(f"  {action}: {result}", flush=True)
        return result

    def keys(self, actions):
        return self.studio.mcp.call("user_keyboard_input", {"actions": actions, "datamodel_type": "Client",
                                                            "studio_id": self.studio.studio_id}, 60)

    def close_windows(self):
        # (an open window blurs the world and turns the frozen creature see-through: the Welcome Back screen opens on
        # joining. B closes the top window; the HUD must be showing for it.)
        self.debug("VideoHud", {"Hud": "Show"})
        time.sleep(0.5)
        self.keys([{"action": "keyPress", "key_code": "ButtonB"}, {"action": "wait", "wait_time_ms": 600},
                   {"action": "keyPress", "key_code": "ButtonB"}, {"action": "wait", "wait_time_ms": 600}])
        self.debug("VideoHud", {"Hud": "Hide"})

    def camera(self):
        print("  " + str(self.client(CLIENT_SETUP % (vec(CAMERA), vec(LOOK), FOV))), flush=True)
        print("  " + str(self.server(PLACE_AVATAR % (vec(AVATAR_AT), vec(AVATAR_FACING)))), flush=True)

    def block_at(self, level):
        """A block at this level that isn't a Christmas Present Block (its ribbons would hide the ice): rolled again."""
        for _ in range(12):
            self.debug("SetBlockLevel", {"Level": level})
            time.sleep(1.5)
            state = json.loads(self.client(BLOCK_STATE))
            if not state.get("Present"):
                return state
        sys.exit("every roll was a Present Block")

    def take(self, name, frames, gap, between=None):
        saved = []
        for index in range(1, frames + 1):
            if between:
                between(index)
            time.sleep(gap)
            png = self.capture(f"{name}_{index}")
            if not png:
                print(f"  frame {index}: no take (Studio not in front)", flush=True)
                continue
            from PIL import Image
            image = Image.open(io.BytesIO(png)).convert("RGB")
            path = os.path.join(self.out, f"{name}_{index}.png")
            image.save(path)
            saved.append(path)
            print(f"  frame {index}: {path} {image.size} {self.client(BLOCK_STATE)}", flush=True)
        return saved

    def before(self, frames):
        print("BEFORE: a brand-new plot", flush=True)
        self.wait_for_studio()
        self.server('workspace:SetAttribute("StudioIgnoreOwnedPasses", true) return "ok"')
        self.debug("ResetSave")
        time.sleep(2)
        self.debug("SetTutorialStep", {"Step": 6})
        self.debug("SetDayLook", {"Look": "Day"})
        for building in ("IcePickPost", "HeatLamp", "ChiselMill"):
            self.debug("SetBuilding", {"Building": building, "Count": 1, "Upgrades": 0})
        self.debug("SetToolTier", {"Tier": 1})
        print("  " + str(self.server(DEFAULT_AVATAR)), flush=True)
        time.sleep(3)
        self.debug("SantaHatCheck")
        self.close_windows()
        self.camera()
        self.block_at(10)
        time.sleep(3)  # (the new block slides in on its sled)
        return self.take("before", frames, 1.0)

    def after(self, frames):
        print("AFTER: the maxed plot", flush=True)
        self.wait_for_studio()
        self.debug("AttacksShowAll", {"Tier": 5, "Upgrades": 5, "Level": 400, "Unfaded": "On"})
        self.debug("SetToolTier", {"Tier": 18})
        self.debug("SetRebirths", {"Rebirths": 10})  # (opens the Frozen Core: a block's layer is capped by the layers opened)
        self.block_at(400)
        self.close_windows()
        self.camera()
        time.sleep(8)

        def rearm(index):
            # (StudioAttackHold freezes each attack at its first strike: let them run a moment, then hold again, so each
            # frame catches another set of strikes)
            self.client('workspace:SetAttribute("StudioAttackHold", nil) return "go"')
            time.sleep(1.5 + (index % 3) * 1.3)
            self.client('workspace:SetAttribute("StudioAttackHold", "All") return "hold"')

        return self.take("after", frames, 9.0, rearm)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("what", choices=["before", "after", "run", "camera", "shoot", "pick"])
    parser.add_argument("args", nargs="*")
    parser.add_argument("--frames", type=int, default=0)
    parser.add_argument("--out", default=DEFAULT_OUT)
    parser.add_argument("--idle", type=float, default=120, help="seconds without input before Studio is brought forward")
    args = parser.parse_args()
    if args.what == "pick":
        which, index = args.args[0], int(args.args[1])
        source = os.path.join(args.out, f"{which}_{index}.png")
        target = os.path.join(HERE, f"scrappy_{which}.png")
        shutil.copyfile(source, target)
        print(f"{source} -> {target}")
        return
    stage = Stage(args.out, args.idle)
    if args.what == "camera":
        stage.camera()
    elif args.what == "shoot":  # (more frames of the plot as it stands: shoot before|after)
        stage.take(args.args[0], args.frames or 3, 1.0)
    elif args.what == "before":
        stage.before(args.frames or 4)
    elif args.what == "run":
        stage.before(args.frames or 4)
        stage.after(max(args.frames, 8))
    else:
        stage.after(args.frames or 8)


if __name__ == "__main__":
    main()
