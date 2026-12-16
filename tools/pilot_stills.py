"""pilot_stills.py - still pictures of the weighty pilot's two attacks (the Wrecking Crane's pendulum and the
Flamethrower Turret's cartoon fire) at every tier, by day and at night, for BUILDING_ATTACKS_REPORT.md.

    python tools/pilot_stills.py                 # tiers 1-5 and the plasma; both sheets
    python tools/pilot_stills.py --tiers 3       # only tier 3 (no plasma)
    python tools/pilot_stills.py --tiers 5 --buildings turret   # only the Darkfire Turret
    python tools/pilot_stills.py --sheet         # only the sheets again, from the pictures on disk

Before running: a solo Play (any save: the pilot's debug action sets the buildings and the block), Studio's Device
Simulator on HD 1080 (Fit to Window) or a 16:9 viewport, Studio in front. For each tier it runs the debug action
AttacksPilot (only the crane and the turret, at that tier, the block at level 400; tier 5 the dark towers with their
five upgrades), hides the plot's wandering pets and moves your avatar away, and for each look (SetDayLook) and building
waits for the building's next attack (the crane's moving parts hidden while their copies attack; the turret's charge
glowing in its nozzle), pins its clock
(StudioAttackAt) at its moment, freezes the attack's particles (TimeScale 0) and captures with the privacy guard (a take
while Studio isn't the front window is deleted unviewed and taken again):
    the crane  just after contact: the ball squashed on the face in the hit-stop, the chips, the glint, the crater
    the turret mid-blast as its second strike lands: the stream, the flames licking up the face, the flash, the
               splash, the embers bouncing back, the steam, the scorch glowing
The turret is also taken at pink dusk, and with its 5th upgrade (plasma) at tier 3 by day, pink dusk and night.
Pictures: store-assets/visual-review/building-attacks/pilot/<building>_t<tier>_<look>.jpg; sheets beside the folder:
STILLS_PILOT.png (a row a tier: the crane by day and night, the turret by day and night) and STILLS_PILOT_FIRE.png
(the turret at pink dusk, tiers 1-5, and the plasma). Clears the switches and gives the camera back at the end.
"""
import argparse, os, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from visual_review import Studio, guarded_capture, studio_pid, save  # noqa: E402

BASE = os.path.join(REPO, "store-assets", "visual-review", "building-attacks")
OUT = os.path.join(BASE, "pilot")
CRANE, TURRET = "WreckingCrane", "FlamethrowerTurret"
LOOKS = ["Day", "Night"]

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

# The tier: only the crane and the turret, the pets and you out of the way.
SETUP = DEBUG + """
workspace:SetAttribute("StudioAttackAt", nil)
workspace:SetAttribute("StudioAttackHold", nil)
local out = { run("SetTutorialStep", { Step = 6 }), run("VideoHud", { Hud = "Hide" }),
	run("AttacksPilot", { Tier = %TIER%, Upgrades = %UPGRADES%, Level = 400 }) }
task.wait(3)
local plot = workspace.Plots:FindFirstChild("Plot" .. me:GetAttribute("PlotIndex"))
plot:SetAttribute("WanderPets", "[]")
local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
if root then
	root.Anchored = true
	root.CFrame = CFrame.new(plot:GetPivot().Position + Vector3.new(0, 4, 0)) * CFrame.new(0, 0, -95)
end
return table.concat(out, " | ")
"""

LOOK = DEBUG + """return run("SetDayLook", { Look = "%LOOK%" })"""

# An open window blurs the world (Lighting.UIBlur), even one the hidden HUD hides (the Welcome Back screen opens on
# joining): the HUD is shown and every open window's Close clicked before the HUD is hidden again.
SHOW_HUD = DEBUG + """return run("VideoHud", { Hud = "Show" })"""
OPEN_WINDOWS = """
local out = {}
for _, gui in game.Players.LocalPlayer.PlayerGui:GetChildren() do
	local root = gui:IsA("ScreenGui") and gui.Enabled and gui:FindFirstChild("Root")
	local panel = root and root:FindFirstChild("Panel")
	local close = panel and panel:FindFirstChild("Close")
	if close and close:IsA("GuiButton") and panel.Visible and root.Visible then
		table.insert(out, "LocalPlayer.PlayerGui." .. gui.Name .. ".Root.Panel.Close")
	end
end
local blur = game:GetService("Lighting"):FindFirstChild("UIBlur")
return table.concat(out, ";") .. "|" .. tostring(blur ~= nil and blur.Enabled)
"""

# The camera: from the side of the building's attack, between its station and the block (attack_shots.py's), a
# little closer. Set from a delayed thread: execute_luau puts the camera back when it ends.
CAMERA = """
local me = game.Players.LocalPlayer
local index = me:GetAttribute("PlotIndex")
local plot = workspace.Plots:FindFirstChild("Plot" .. index)
plot:SetAttribute("WanderPets", "[]")
local block = workspace.ClientIce:FindFirstChild("IceView" .. index).IceBlock
local B = block.Position
local view, tier = "%VIEW%", %TIER%
local pivot = plot:GetAttribute("Pivot_" .. view)
local S = pivot.Position
local along = (B - S) * Vector3.new(1, 0, 1)
local side = along.Unit:Cross(Vector3.yAxis)
-- (the side towards the player's end of the plot, where the camera sees the attack against the plot)
local front = Vector3.new(0, 0, -1)
local p, h = plot:GetAttribute("Pivot_IcePickPost"), plot:GetAttribute("Pivot_HeatLamp")
if typeof(p) == "CFrame" and typeof(h) == "CFrame" then
	front = (((p.Position + h.Position) / 2 - B) * Vector3.new(1, 0, 1)).Unit
else
	front = (Vector3.new(0, 0, 0) - (S - B)) * Vector3.new(1, 0, 1)
	front = if front.Magnitude > 1e-3 then front.Unit else Vector3.new(0, 0, -1)
end
if side:Dot(front) < 0 then
	side = -side
end
local length = along.Magnitude
local mid = S:Lerp(B, if view == "WreckingCrane" then 0.6 else 0.5)
-- (the pilot's other building on the far side, so its boom or tower never stands in the way)
local other = plot:GetAttribute("Pivot_" .. (if view == "WreckingCrane" then "FlamethrowerTurret" else "WreckingCrane"))
if typeof(other) == "CFrame" and side:Dot((other.Position - mid) * Vector3.new(1, 0, 1)) > 0 then
	side = -side
end
local lift = if tier >= 5 then 14 else 7
local eye = mid + side * (length * 0.6 + (if tier >= 5 then 20 else 10)) + Vector3.new(0, lift + 6, 0)
local at = mid + Vector3.new(0, lift, 0)
local camera = workspace.CurrentCamera
task.delay(0.3, function()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 60
	camera.CFrame = CFrame.lookAt(eye, at)
end)
return tostring(camera.ViewportSize.X) .. "," .. tostring(camera.ViewportSize.Y)
"""

# The building's next attack, pinned at its moment, its particles frozen.
CATCH = """
local RunService = game:GetService("RunService")
local me = game.Players.LocalPlayer
local plot = workspace.Plots:FindFirstChild("Plot" .. me:GetAttribute("PlotIndex"))
local station = plot.Buildings:FindFirstChild("%BUILDING%")
local pin1, wait1, pin2 = %PIN1%, %WAIT1%, %PIN2%
local function emitters()
	local list = {}
	for _, root in { workspace.Terrain, workspace:FindFirstChild("BuildingAttacks") } do
		if root then
			for _, item in root:GetDescendants() do
				if item:IsA("ParticleEmitter") then
					table.insert(list, item)
				end
			end
		end
	end
	return list
end
workspace:SetAttribute("StudioAttackAt", nil)
for _, emitter in emitters() do
	emitter.TimeScale = 1
end
if not station then
	return "no station"
end
-- (attacking: the crane's moving parts' originals hidden, their copies shown; the turret's charge glowing in its
-- nozzle, which every tier has: the Darkfire Turret doesn't move)
local folder = workspace:FindFirstChild("BuildingAttacks")
local function busy()
	if "%BUILDING%" == "FlamethrowerTurret" then
		for _, part in folder and folder:GetChildren() or {} do
			if part.Name == "AttackCharge" and part.Transparency < 1 then
				return true
			end
		end
		return false
	end
	for _, part in station:GetDescendants() do
		if part:IsA("BasePart") and part.LocalTransparencyModifier > 0.99 then
			return true
		end
	end
	return false
end
local deadline = os.clock() + 25
while busy() and os.clock() < deadline do
	RunService.Heartbeat:Wait()
end
while not busy() and os.clock() < deadline do
	RunService.Heartbeat:Wait()
end
if not busy() then
	return "no attack"
end
workspace:SetAttribute("StudioAttackAt", pin1)
task.wait(wait1)
-- (the strike's own mark: the one that turns fresh at pin2)
local before = {}
for _, part in folder and folder:GetChildren() or {} do
	if part.Name == "AttackMark" then
		before[part] = part.Transparency
	end
end
workspace:SetAttribute("StudioAttackAt", pin2)
task.wait(0.07)
for _, emitter in emitters() do
	emitter.TimeScale = 0
end
local mark = nil
for _, part in folder and folder:GetChildren() or {} do
	if part.Name == "AttackMark" and part.Transparency < 0.99 and part.Transparency < (before[part] or 1) - 0.01 then
		mark = part
	end
end
if not mark then
	return "caught"
end
-- (its face: the block's side the mark sits on)
local block = workspace.ClientIce:FindFirstChild("IceView" .. me:GetAttribute("PlotIndex")).IceBlock
local rel = block.CFrame:PointToObjectSpace(mark.Position) / (block.Size / 2)
local axis = if math.abs(rel.X) >= math.abs(rel.Y) and math.abs(rel.X) >= math.abs(rel.Z) then Vector3.xAxis * math.sign(rel.X)
	elseif math.abs(rel.Y) >= math.abs(rel.Z) then Vector3.yAxis * math.sign(rel.Y) else Vector3.zAxis * math.sign(rel.Z)
local normal = block.CFrame:VectorToWorldSpace(axis)
local p = mark.Position
return string.format("caught|%.3f,%.3f,%.3f|%.3f,%.3f,%.3f", p.X, p.Y, p.Z, normal.X, normal.Y, normal.Z)
"""

# The crane's strike in profile: looking along the struck face, from the side away from the crane (its boom and ball
# against the sky, the face edge-on), a little out from the face.
STRIKE_CAMERA = """
local me = game.Players.LocalPlayer
local plot = workspace.Plots:FindFirstChild("Plot" .. me:GetAttribute("PlotIndex"))
local point, normal = Vector3.new(%POINT%), Vector3.new(%NORMAL%)
local tier = %TIER%
local station = plot:GetAttribute("Pivot_%VIEW%").Position
local tangent = normal:Cross(Vector3.yAxis)
if tangent.Magnitude < 1e-3 then
	tangent = Vector3.xAxis
end
tangent = tangent.Unit
if tangent:Dot(station - point) > 0 then
	tangent = -tangent
end
local far = if tier >= 5 then 40 else 30
local eye = point + tangent * far + normal * (far * 0.45) + Vector3.new(0, far * 0.3, 0)
local at = point + normal * 5 + Vector3.new(0, 3, 0)
local camera = workspace.CurrentCamera
task.delay(0.3, function()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 60
	camera.CFrame = CFrame.lookAt(eye, at)
end)
return tostring(camera.ViewportSize.X) .. "," .. tostring(camera.ViewportSize.Y)
"""

RESUME = """
for _, root in { workspace.Terrain, workspace:FindFirstChild("BuildingAttacks") } do
	if root then
		for _, item in root:GetDescendants() do
			if item:IsA("ParticleEmitter") then
				item.TimeScale = 1
			end
		end
	end
end
workspace:SetAttribute("StudioAttackAt", nil)
return "resumed"
"""

CLEAN = DEBUG + """
workspace:SetAttribute("StudioAttackAt", nil)
workspace:SetAttribute("StudioAttackHold", nil)
local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
if root then root.Anchored = false end
run("VideoHud", { Hud = "Show" })
task.delay(0.3, function() workspace.CurrentCamera.CameraType = Enum.CameraType.Custom workspace.CurrentCamera.FieldOfView = 70 end)
game:GetService("ReplicatedStorage").GoHome:FireServer()
return "clean"
"""

# Each building's moment (seconds on its attack's clock, AttackConfig.Timings): pinned first at PIN1 for WAIT1 s (the
# turret's blast builds its licking flames), then at PIN2 (the strike lands: its burst, flash and mark).
MOMENTS = {
    CRANE: (0.40, 0.08, 0.505),   # (contact 0.47, the hit-stop to 0.54)
    TURRET: (0.78, 0.40, 0.855),  # (strikes 0.55, 0.825, 1.05)
}


def viewport(text):
    try:
        x, y = (float(v) for v in str(text).strip().split(","))
        return x, y
    except ValueError:
        return None


def name_of(building, tier, look, plasma=False):
    short = "crane" if building == CRANE else ("plasma" if plasma else "turret")
    return f"{short}_t{tier}_{look.lower()}"


def make_sheets(tiers):
    def existing(names):
        return [os.path.join(OUT, n + ".jpg") for n in names if os.path.exists(os.path.join(OUT, n + ".jpg"))]
    main = existing([name_of(b, t, look) for t in tiers for b in (CRANE, TURRET) for look in LOOKS])
    if main:
        sheet = os.path.join(BASE, "STILLS_PILOT.png")
        subprocess.run([sys.executable, os.path.join(HERE, "contact_sheet.py"), sheet, *main, "--columns", "4",
                        "--title", "The pilot: the crane (day, night) and the turret (day, night), tiers 1-5"], check=True)
        print("sheet:", os.path.relpath(sheet, REPO))
    fire = existing([name_of(TURRET, t, "PinkDusk") for t in tiers] + [name_of(TURRET, 3, look, True) for look in ("Day", "PinkDusk", "Night")])
    if fire:
        sheet = os.path.join(BASE, "STILLS_PILOT_FIRE.png")
        subprocess.run([sys.executable, os.path.join(HERE, "contact_sheet.py"), sheet, *fire, "--columns", "4",
                        "--title", "The turret's fire at pink dusk (tiers 1-5), and the plasma (tier 3, 5th upgrade)"], check=True)
        print("sheet:", os.path.relpath(sheet, REPO))


def main():
    parser = argparse.ArgumentParser(description="Still pictures of the weighty pilot's attacks.")
    parser.add_argument("--tiers", nargs="*", type=int, default=[1, 2, 3, 4, 5])
    parser.add_argument("--no-plasma", action="store_true")
    parser.add_argument("--buildings", nargs="*", choices=["crane", "turret"], default=["crane", "turret"])
    parser.add_argument("--sheet", action="store_true", help="only the sheets, from the pictures on disk")
    args = parser.parse_args()
    if args.sheet:
        make_sheets([1, 2, 3, 4, 5])
        return
    plasma = not args.no_plasma and args.tiers == [1, 2, 3, 4, 5] and "turret" in args.buildings
    wanted = {CRANE: "crane" in args.buildings, TURRET: "turret" in args.buildings}
    studio = Studio()
    pid = studio_pid()
    if not pid:
        sys.exit("no Roblox Studio window found")
    os.makedirs(OUT, exist_ok=True)

    def shot(building, tier, look, is_plasma=False):
        name = name_of(building, tier, look, is_plasma)
        port = viewport(studio.luau(CAMERA.replace("%VIEW%", building).replace("%TIER%", str(tier))))
        time.sleep(0.8)
        pin1, wait1, pin2 = MOMENTS[building]
        caught = studio.luau(CATCH.replace("%BUILDING%", building).replace("%PIN1%", str(pin1))
                             .replace("%WAIT1%", str(wait1)).replace("%PIN2%", str(pin2)))
        if "caught" not in str(caught):
            print(f"  {name}: {caught}", flush=True)
            studio.luau(RESUME)
            return
        parts = str(caught).strip().split("|")
        if building == CRANE and len(parts) == 3:
            port = viewport(studio.luau(STRIKE_CAMERA.replace("%POINT%", parts[1]).replace("%NORMAL%", parts[2])
                                        .replace("%VIEW%", building).replace("%TIER%", str(tier))))
            time.sleep(0.8)
        png = guarded_capture(studio, "pilot_" + name, pid)
        studio.luau(RESUME)
        if not png or not port:
            print(f"  {name}: no picture", flush=True)
            return
        save(png, os.path.join(OUT, name + ".jpg"), port, port, "desktop", keep_before=False)
        print(f"  {name}.jpg", flush=True)

    def close_windows():
        print(" ", studio.luau(SHOW_HUD), flush=True)
        time.sleep(1)
        for _ in range(4):
            text = str(studio.luau(OPEN_WINDOWS))
            paths, _, blurred = text.rpartition("|")
            if not paths and blurred != "true":
                return
            for path in filter(None, paths.split(";")):
                print("  closing", path.split(".")[2], flush=True)
                studio.click(path)
            time.sleep(1)
        print("  a window or the blur is still there:", studio.luau(OPEN_WINDOWS), flush=True)

    def tier_run(tier, upgrades, jobs):
        close_windows()
        print(f"tier {tier} ({upgrades} upgrades):", studio.luau(SETUP.replace("%TIER%", str(tier)).replace("%UPGRADES%", str(upgrades))), flush=True)
        time.sleep(3)
        for look, buildings, is_plasma in jobs:
            print(" ", studio.luau(LOOK.replace("%LOOK%", look)), flush=True)
            time.sleep(3.5)
            for building in buildings:
                if wanted[building]:
                    shot(building, tier, look, is_plasma)

    try:
        for tier in args.tiers:
            tier_run(tier, 5 if tier >= 5 else 0, [("Day", (CRANE, TURRET), False), ("PinkDusk", (TURRET,), False),
                                                   ("Night", (CRANE, TURRET), False)])
        if plasma:
            tier_run(3, 5, [("Day", (TURRET,), True), ("PinkDusk", (TURRET,), True), ("Night", (TURRET,), True)])
    finally:
        studio.luau(CLEAN)
    make_sheets([1, 2, 3, 4, 5])


if __name__ == "__main__":
    main()
