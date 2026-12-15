"""attack_shots.py - review pictures of the building attacks, each attack held at its first strike.

    python tools/attack_shots.py                      # tiers 1, 3 and 5: the plot by night and by day, each attack close
    python tools/attack_shots.py --tiers 5 --no-close # only the overviews of tier 5
    python tools/attack_shots.py --sheet              # only the sheet again, from the pictures on disk

Before running: a solo Play on a throwaway save (StudioFreshSave and StudioIgnoreOwnedPasses set in Edit: the
developer's Auto Pick would break the block), Studio's Device Simulator on HD 1080 (Fit to Window), Studio in front.
For each tier it runs the debug action AttacksShowAll (all eight buildings at that tier, none faded; 5: the dark
towers with Masterwork), sets the Studio switch StudioAttackHold = "All" (every attack freezes at its first strike:
the piece on the block, the beam or jet on, its mark fresh), hides the plot's wandering pets and moves your avatar
out of the way, then captures with the privacy guard (a take while Studio isn't the front window is deleted unviewed
and taken again). Pictures: store-assets/visual-review/building-attacks/<tier>_<view>.jpg, the sheet
BUILDING_ATTACKS.png beside them. Clears the switch and gives the camera back at the end.
"""
import argparse, glob, json, os, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from visual_review import Studio, guarded_capture, studio_pid, parse_json, save  # noqa: E402

OUT = os.path.join(REPO, "store-assets", "visual-review", "building-attacks")
BUILDINGS = ["IcePickPost", "HeatLamp", "ChiselMill", "IceDrill", "WreckingCrane", "FlamethrowerTurret", "LavaPump",
             "SunMirrorTower"]

DEBUG = """
local RS = game:GetService("ReplicatedStorage")
local me = game.Players.LocalPlayer
local function run(action, args)
	local ok, res = pcall(function()
		return RS.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
	end)
	task.wait(0.6)
	return tostring(ok and res and res.message or res)
end
"""

# The tier: every building at it, the attacks held, the pets and you out of the way.
SETUP = DEBUG + """
workspace:SetAttribute("StudioAttackHold", nil)
local out = { run("SetTutorialStep", { Step = 6 }), run("AttacksShowAll", { Tier = %TIER%, Upgrades = %UPGRADES%, Level = 400, Unfaded = "On" }) }
task.wait(3)
local plot = workspace.Plots:FindFirstChild("Plot" .. me:GetAttribute("PlotIndex"))
plot:SetAttribute("WanderPets", "[]")
local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
if root then
	root.Anchored = true
	root.CFrame = CFrame.new(plot:GetPivot().Position + Vector3.new(0, 4, 0)) * CFrame.new(0, 0, -95)
end
workspace:SetAttribute("StudioAttackHold", "All")
return table.concat(out, " | ")
"""

LOOK = DEBUG + """return run("SetDayLook", { Look = "%LOOK%" })"""

# The camera: "Overview" (high, from the player's side of the plot) or a building's id (from the side of its attack,
# between its station and the block). Set from a delayed thread: execute_luau puts the camera back when it ends.
CAMERA = """
local me = game.Players.LocalPlayer
local index = me:GetAttribute("PlotIndex")
local plot = workspace.Plots:FindFirstChild("Plot" .. index)
local block = workspace.ClientIce:FindFirstChild("IceView" .. index).IceBlock
local B = block.Position
local view, tier = "%VIEW%", %TIER%
local eye, at
if view == "Overview" then
	-- (from the front pads' side, where the player taps, high enough to see every station)
	local front = Vector3.new(0, 0, -1)
	local pivot = plot:GetAttribute("Pivot_IcePickPost")
	if typeof(pivot) == "CFrame" then
		local f = (pivot.Position - B) * Vector3.new(1, 0, 1)
		local g = plot:GetAttribute("Pivot_HeatLamp")
		if typeof(g) == "CFrame" then
			f = ((pivot.Position + g.Position) / 2 - B) * Vector3.new(1, 0, 1)
		end
		front = f.Unit
	end
	local far = if tier >= 5 then 118 else 92
	eye = B + front * far + Vector3.new(0, if tier >= 5 then 70 else 52, 0)
	at = B + Vector3.new(0, if tier >= 5 then 14 else 4, 0) - front * 6
else
	local pivot = plot:GetAttribute("Pivot_" .. view)
	local S = pivot.Position
	local along = (B - S) * Vector3.new(1, 0, 1)
	local d = along.Unit
	local side = d:Cross(Vector3.yAxis)
	-- (the side towards the player's end of the plot, where the camera sees the attack against the plot)
	local front = Vector3.new(0, 0, -1)
	local p, h = plot:GetAttribute("Pivot_IcePickPost"), plot:GetAttribute("Pivot_HeatLamp")
	if typeof(p) == "CFrame" and typeof(h) == "CFrame" then
		front = (((p.Position + h.Position) / 2 - B) * Vector3.new(1, 0, 1)).Unit
	end
	if side:Dot(front) < 0 then
		side = -side
	end
	local mid = S:Lerp(B, 0.5)
	local length = along.Magnitude
	local lift = if tier >= 5 then 16 else 7
	eye = mid + side * (length * 0.75 + (if tier >= 5 then 22 else 12)) + Vector3.new(0, lift + 6, 0)
	at = mid + Vector3.new(0, lift, 0)
end
local camera = workspace.CurrentCamera
task.delay(0.3, function()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 60
	camera.CFrame = CFrame.lookAt(eye, at)
end)
return tostring(camera.ViewportSize.X) .. "," .. tostring(camera.ViewportSize.Y)
"""

CLEAN = """
local me = game.Players.LocalPlayer
workspace:SetAttribute("StudioAttackHold", nil)
local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
if root then root.Anchored = false end
task.delay(0.3, function() workspace.CurrentCamera.CameraType = Enum.CameraType.Custom workspace.CurrentCamera.FieldOfView = 70 end)
game:GetService("ReplicatedStorage").GoHome:FireServer()
return "clean"
"""


def viewport(text):
    try:
        x, y = (float(v) for v in str(text).strip().split(","))
        return x, y
    except ValueError:
        return None


def make_sheet():
    pictures = sorted(glob.glob(os.path.join(OUT, "*.jpg")))
    if not pictures:
        return
    sheet = os.path.join(OUT, "BUILDING_ATTACKS.png")
    subprocess.run([sys.executable, os.path.join(HERE, "contact_sheet.py"), sheet, *pictures, "--columns", "4",
                    "--title", "Building attacks, each held at its first strike"], check=True)
    print("sheet:", os.path.relpath(sheet, REPO))


def main():
    parser = argparse.ArgumentParser(description="Review pictures of the building attacks, held at their first strike.")
    parser.add_argument("--tiers", nargs="*", type=int, default=[1, 3, 5])
    parser.add_argument("--close", nargs="*", type=int, default=None, help="the tiers that get a close-up of each attack (default: 1 and 5)")
    parser.add_argument("--no-close", action="store_true")
    parser.add_argument("--looks", nargs="*", default=["Night", "Day"], help="the overviews' looks")
    parser.add_argument("--sheet", action="store_true", help="only the sheet, from the pictures on disk")
    args = parser.parse_args()
    if args.sheet:
        make_sheet()
        return
    close = [] if args.no_close else (args.close if args.close is not None else [t for t in args.tiers if t in (1, 5)])
    studio = Studio()
    pid = studio_pid()
    if not pid:
        sys.exit("no Roblox Studio window found")
    os.makedirs(OUT, exist_ok=True)

    def shot(name, view, tier, settle=1.2):
        size_text = studio.luau(CAMERA.replace("%VIEW%", view).replace("%TIER%", str(tier)))
        port = viewport(size_text)
        time.sleep(settle)
        png = guarded_capture(studio, "attack_" + name, pid)
        if not png or not port:
            print(f"  {name}: no picture", flush=True)
            return
        save(png, os.path.join(OUT, name + ".jpg"), port, port, "desktop", keep_before=False)
        print(f"  {name}.jpg", flush=True)

    try:
        for tier in args.tiers:
            print(f"tier {tier}:", studio.luau(SETUP.replace("%TIER%", str(tier)).replace("%UPGRADES%", "5" if tier >= 5 else "0")), flush=True)
            time.sleep(7)  # (every attack launches and freezes at its first strike)
            for look in args.looks:
                print(" ", studio.luau(LOOK.replace("%LOOK%", look)), flush=True)
                time.sleep(3)
                shot(f"t{tier}_overview_{look.lower()}", "Overview", tier)
            if tier in close:
                studio.luau(LOOK.replace("%LOOK%", "Night"))
                time.sleep(3)
                for building in BUILDINGS:
                    shot(f"t{tier}_{building}", building, tier)
    finally:
        studio.luau(CLEAN)
    make_sheet()


if __name__ == "__main__":
    main()
