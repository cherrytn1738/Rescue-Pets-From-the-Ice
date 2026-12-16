"""attack_stills.py - still pictures of every building's attack at every tier, by day, at pink dusk and at night, for
BUILDING_ATTACKS_REPORT.md (the rollout's STILLS_ALL.png).

    python tools/attack_stills.py                              # all eight, tiers 1-5, the three looks; the sheets
    python tools/attack_stills.py --buildings pick lamp --tiers 1 3 --looks Day
    python tools/attack_stills.py --sheet                      # only the sheets again, from the pictures on disk

Before running: a solo Play (any save: the debug action sets the buildings and the block), Studio's Device Simulator on
HD 1080 (Fit to Window) or a 16:9 viewport, Studio in front. For each tier it runs the debug action AttacksShowAll (all
eight buildings at that tier, none faded, the block at level 400; tier 5 the dark towers with their five upgrades),
hides the plot's wandering pets and moves your avatar away; for each look (SetDayLook) and building it lets only that
building attack (StudioAttackOnly), pins its next attack's clock (StudioAttackAt) at its moment, freezes the attack's
particles (TimeScale 0), points the camera at it from the side (the side the other stations leave clear) and captures
with the privacy guard (a take while Studio isn't the front window is deleted unviewed and taken again). The moments:
    every building just after its first strike lands (in its hit-stop: the burst, the flash, the mark, the jolt); the
    crane seen along the struck face (pilot_stills.py's view); the turret mid-blast as its second strike lands.
Pictures: store-assets/visual-review/building-attacks/all/<building>_t<tier>_<look>.jpg; sheets beside the folder:
STILLS_ALL.png (a row a building: tiers 1-5 by day, pink dusk and night) and STILLS_<building>.png (a row a tier).
Clears the switches and gives the camera back at the end.
"""
import argparse, os, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from visual_review import Studio, guarded_capture, studio_pid, save  # noqa: E402
from pilot_stills import DEBUG, LOOK, SHOW_HUD, OPEN_WINDOWS, STRIKE_CAMERA, RESUME, viewport  # noqa: E402

BASE = os.path.join(REPO, "store-assets", "visual-review", "building-attacks")
OUT = os.path.join(BASE, "all")
BUILDINGS = [("pick", "IcePickPost"), ("lamp", "HeatLamp"), ("mill", "ChiselMill"), ("drill", "IceDrill"),
             ("crane", "WreckingCrane"), ("turret", "FlamethrowerTurret"), ("pump", "LavaPump"), ("mirror", "SunMirrorTower")]
LOOKS = ["Day", "PinkDusk", "Night"]

# The tier: all eight unfaded, the pets and you out of the way.
SETUP = DEBUG + """
workspace:SetAttribute("StudioAttackAt", nil)
workspace:SetAttribute("StudioAttackHold", nil)
workspace:SetAttribute("StudioAttackOnly", "None")
local out = { run("SetTutorialStep", { Step = 6 }), run("VideoHud", { Hud = "Hide" }),
	run("AttacksShowAll", { Tier = %TIER%, Upgrades = %UPGRADES%, Level = 400, Unfaded = "On" }) }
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

# The building's next attack, pinned at its moment (PIN1 from its start; then PIN2 after WAIT1 s, if any), its
# particles frozen. Answers "caught|mark position|mark's face normal" (the newest mark).
CATCH = """
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local me = game.Players.LocalPlayer
local plot = workspace.Plots:FindFirstChild("Plot" .. me:GetAttribute("PlotIndex"))
local id, kind = "%BUILDING%", "%KIND%"
local pin1, wait1, pin2 = %PIN1%, %WAIT1%, %PIN2%
local folder = workspace:FindFirstChild("BuildingAttacks")
local function emitters()
	local list = {}
	for _, root in { workspace.Terrain, folder } do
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
local function strikes()
	local ok, counts = pcall(HttpService.JSONDecode, HttpService, workspace:GetAttribute("StudioAttackStrikes") or "{}")
	return ok and counts[kind .. ":" .. id] or 0
end
for _, emitter in emitters() do
	emitter.TimeScale = 1
end
if not plot.Buildings:FindFirstChild(id) then
	return "no station"
end
workspace:SetAttribute("StudioAttackAt", nil)
workspace:SetAttribute("StudioAttackOnly", "None")
task.wait(2.2) -- (every attack under way ends)
local before = strikes()
workspace:SetAttribute("StudioAttackAt", pin1)
workspace:SetAttribute("StudioAttackOnly", id)
local deadline = os.clock() + 12
while strikes() <= before and os.clock() < deadline do
	task.wait(0.1)
end
if strikes() <= before then
	return "no attack"
end
task.wait(wait1)
local marks = {}
for _, part in folder and folder:GetChildren() or {} do
	if part.Name == "AttackMark" then
		marks[part] = part.Transparency
	end
end
if pin2 then
	workspace:SetAttribute("StudioAttackAt", pin2)
end
task.wait(0.07)
for _, emitter in emitters() do
	emitter.TimeScale = 0
end
local mark, best = nil, 1
for _, part in folder and folder:GetChildren() or {} do
	if part.Name == "AttackMark" and part.Transparency < best then
		mark, best = part, part.Transparency
	end
end
if not mark then
	return "caught"
end
local block = workspace.ClientIce:FindFirstChild("IceView" .. me:GetAttribute("PlotIndex")).IceBlock
local rel = block.CFrame:PointToObjectSpace(mark.Position) / (block.Size / 2)
local axis = if math.abs(rel.X) >= math.abs(rel.Y) and math.abs(rel.X) >= math.abs(rel.Z) then Vector3.xAxis * math.sign(rel.X)
	elseif math.abs(rel.Y) >= math.abs(rel.Z) then Vector3.yAxis * math.sign(rel.Y) else Vector3.zAxis * math.sign(rel.Z)
local normal = block.CFrame:VectorToWorldSpace(axis)
local p = mark.Position
return string.format("caught|%.3f,%.3f,%.3f|%.3f,%.3f,%.3f", p.X, p.Y, p.Z, normal.X, normal.Y, normal.Z)
"""

# The camera: from the side of the building's attack, between its station and the block, on the side the plot's other
# stations leave clear (rays from the middle of the attack to each side's eye). Set from a delayed thread: execute_luau
# puts the camera back when it ends.
CAMERA = """
local me = game.Players.LocalPlayer
local index = me:GetAttribute("PlotIndex")
local plot = workspace.Plots:FindFirstChild("Plot" .. index)
local block = workspace.ClientIce:FindFirstChild("IceView" .. index).IceBlock
local B = block.Position
local view, tier = "%VIEW%", %TIER%
local S = plot:GetAttribute("Pivot_" .. view).Position
local along = (B - S) * Vector3.new(1, 0, 1)
local length = along.Magnitude
local side = along.Unit:Cross(Vector3.yAxis)
local mid = S:Lerp(B, 0.5)
local lift = if tier >= 5 then 12 else 6
local at = mid + Vector3.new(0, lift, 0)
local reach = length * 0.62 + (if tier >= 5 then 22 else 10)
-- Everything solid and visible counts as in the way (the plot's other stations, walls, scenery, dressing, terrain), but
-- the building itself, the player, the ice and its invisible ring.
local own = plot.Buildings:FindFirstChild(view)
local skip = { me.Character, workspace:FindFirstChild("ClientIce"), workspace.CurrentCamera }
if own then table.insert(skip, own) end
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = skip
local function solid(from, to)
	local dir = to - from
	for _ = 1, 6 do
		local hit = workspace:Raycast(from, dir, params)
		if not hit then return false end
		local part = hit.Instance
		if part:IsA("Terrain") or (part:IsA("BasePart") and part.Transparency < 0.9 and part.LocalTransparencyModifier < 0.9) then
			return true
		end
		local step = dir.Unit * 0.05
		dir = to - (hit.Position + step)
		from = hit.Position + step
		if dir:Dot(to - hit.Position) <= 0 then return false end
	end
	return false
end
-- Most station and plot meshes can't be queried (CanQuery off), so rays miss them: test their boxes too (a little
-- shrunk, since a mesh's box is bigger than the mesh).
local boxes = {}
local radius = reach + length + 40
local function gather(root)
	if not root then return end
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") and not part.CanQuery and part.Transparency < 0.9 and part.Size.Magnitude > 1.5
			and not (own and part:IsDescendantOf(own)) and (part.Position - mid).Magnitude < radius then
			table.insert(boxes, { part.CFrame, part.Size * 0.4 })
		end
	end
end
gather(plot)
gather(workspace:FindFirstChild("Christmas"))
gather(workspace:FindFirstChild("WorldDressing"))
gather(workspace:FindFirstChild("Scenery"))
local function crosses(a, b, cf, half)
	local p, q = cf:PointToObjectSpace(a), cf:PointToObjectSpace(b)
	local d = q - p
	local low, high = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local from, step, size = p[axis], d[axis], half[axis]
		if math.abs(step) < 1e-6 then
			if math.abs(from) > size then return false end
		else
			local t1, t2 = (-size - from) / step, (size - from) / step
			if t1 > t2 then t1, t2 = t2, t1 end
			low, high = math.max(low, t1), math.min(high, t2)
			if low > high then return false end
		end
	end
	return true
end
local function boxed(a, b)
	for _, box in boxes do
		if crosses(a, b, box[1], box[2]) then return true end
	end
	return false
end
local function blocked(dir, up, near)
	local eye = mid + dir * reach * near + Vector3.new(0, lift + up, 0)
	local hits = 0
	for _, s in { 0.1, 0.3, 0.5, 0.7, 0.9, 1 } do
		local target = S:Lerp(B, s) + Vector3.new(0, lift * 0.6, 0)
		local short = eye + (target - eye) * 0.94
		if solid(eye, target) or boxed(eye, short) then hits += 1 end
	end
	-- A tower right beside the eye fills a side of the picture without crossing the attack: that costs too.
	for _, box in if tier >= 5 then boxes else {} do
		local q = box[1]:PointToObjectSpace(eye)
		local h = box[2] / 0.8
		local outside = Vector3.new(math.max(math.abs(q.X) - h.X, 0), math.max(math.abs(q.Y) - h.Y, 0), math.max(math.abs(q.Z) - h.Z, 0))
		if outside.Magnitude < 12 and h.Magnitude > 4 then
			hits += 0.5
			break
		end
	end
	return hits, eye
end
-- Side views first (either side), then turned up to 50 degrees towards either end, then nearer (tier 5), then higher:
-- the first clear one, else the least blocked (each step away from the plain side view costs a little).
local best, bestScore = nil, math.huge
local turns = { 0, 180, 25, -25, 155, 205, 50, -50, 130, 230 }
local ups = if tier >= 5 then { 7, 18, 30, 45 } else { 7, 14 }
local nears = if tier >= 5 then { 1, 0.75 } else { 1 }
for u, up in ups do
	for n, near in nears do
		for i, turn in turns do
			local dir = CFrame.Angles(0, math.rad(turn), 0):VectorToWorldSpace(side)
			local hits, eye = blocked(dir, up, near)
			local score = hits + (i - 1) * 0.02 + (u - 1) * 0.3 + (n - 1) * 0.2
			if score < bestScore then best, bestScore = eye, score end
		end
	end
	task.wait()
end
local eye = best
local camera = workspace.CurrentCamera
task.delay(0.3, function()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 60
	camera.CFrame = CFrame.lookAt(eye, at)
end)
return tostring(camera.ViewportSize.X) .. "," .. tostring(camera.ViewportSize.Y)
"""

CLEAN = DEBUG + """
workspace:SetAttribute("StudioAttackAt", nil)
workspace:SetAttribute("StudioAttackHold", nil)
workspace:SetAttribute("StudioAttackOnly", nil)
local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
if root then root.Anchored = false end
run("VideoHud", { Hud = "Show" })
task.delay(0.3, function() workspace.CurrentCamera.CameraType = Enum.CameraType.Custom workspace.CurrentCamera.FieldOfView = 70 end)
game:GetService("ReplicatedStorage").GoHome:FireServer()
return "clean"
"""

# The moments, read from the timelines (execute_luau's own copy of AttackRules and AttackConfig: untuned).
MOMENTS_CODE = """
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.AttackConfig)
local Rules = require(RS.AttackRules)
local out = {}
for id, spec in Config.Buildings do
	local times = Rules.StrikeTimes(spec.Kind, spec.Strikes)
	table.insert(out, id .. "=" .. spec.Kind .. ":" .. string.format("%.3f", times[1]) .. ":" .. string.format("%.3f", times[2] or times[1]))
end
return table.concat(out, ";")
"""


def moments(studio):
    """{ id: (kind, pin1, wait1, pin2) }: just after the first strike (in the hit-stop); the crane after contact
    (pilot_stills' 0.505), the turret mid-blast (its second strike, its flames built up first)."""
    found = {}
    for item in str(studio.luau(MOMENTS_CODE)).strip().split(";"):
        if "=" not in item:
            continue
        building, rest = item.split("=", 1)
        kind, first, second = rest.split(":")
        first, second = float(first), float(second)
        if kind == "Stream":
            found[building] = (kind, round(second - 0.05, 3), 0.4, round(second + 0.03, 3))
        elif kind == "Swing":
            found[building] = (kind, round(first + 0.035, 3), 0.1, None)
        else:
            found[building] = (kind, round(first + 0.025, 3), 0.1, None)
    return found


def name_of(short, tier, look):
    return f"{short}_t{tier}_{look.lower()}"


def make_sheets(shorts):
    def existing(names):
        return [os.path.join(OUT, n + ".jpg") for n in names]
    every = [name_of(short, t, look) for short, _ in BUILDINGS for t in range(1, 6) for look in LOOKS]
    present = [n for n in every if os.path.exists(os.path.join(OUT, n + ".jpg"))]
    if present:
        sheet = os.path.join(BASE, "STILLS_ALL.png")
        subprocess.run([sys.executable, os.path.join(HERE, "contact_sheet.py"), sheet, *existing(every), "--columns", "15",
                        "--width", "320", "--title",
                        "Building attacks: a row a building; tiers 1-5, each by day, at pink dusk and at night"], check=True)
        print("sheet:", os.path.relpath(sheet, REPO))
    for short, _ in BUILDINGS:
        if short not in shorts:
            continue
        names = [name_of(short, t, look) for t in range(1, 6) for look in LOOKS]
        if any(os.path.exists(os.path.join(OUT, n + ".jpg")) for n in names):
            sheet = os.path.join(BASE, "all", f"STILLS_{short}.png")
            subprocess.run([sys.executable, os.path.join(HERE, "contact_sheet.py"), sheet, *existing(names), "--columns", "3",
                            "--width", "560", "--title", f"{short}: a row a tier (1-5); day, pink dusk, night"], check=True)


def main():
    parser = argparse.ArgumentParser(description="Still pictures of every building's attack.")
    parser.add_argument("--tiers", nargs="*", type=int, default=[1, 2, 3, 4, 5])
    parser.add_argument("--looks", nargs="*", choices=LOOKS, default=LOOKS)
    parser.add_argument("--buildings", nargs="*", choices=[b[0] for b in BUILDINGS], default=[b[0] for b in BUILDINGS])
    parser.add_argument("--upgrades", type=int, default=None, help="upgrades bought at tiers 1-4 (default 0; tier 5 has 5)")
    parser.add_argument("--sheet", action="store_true", help="only the sheets, from the pictures on disk")
    args = parser.parse_args()
    if args.sheet:
        make_sheets(args.buildings)
        return
    studio = Studio()
    pid = studio_pid()
    if not pid:
        sys.exit("no Roblox Studio window found")
    os.makedirs(OUT, exist_ok=True)
    timeline = moments(studio)

    def shot(short, building, tier, look):
        name = name_of(short, tier, look)
        port = viewport(studio.luau(CAMERA.replace("%VIEW%", building).replace("%TIER%", str(tier))))
        time.sleep(0.6)
        kind, pin1, wait1, pin2 = timeline[building]
        caught = studio.luau(CATCH.replace("%BUILDING%", building).replace("%KIND%", kind).replace("%PIN1%", str(pin1))
                             .replace("%WAIT1%", str(wait1)).replace("%PIN2%", "nil" if pin2 is None else str(pin2)))
        if "caught" not in str(caught):
            print(f"  {name}: {caught}", flush=True)
            studio.luau(RESUME)
            return
        parts = str(caught).strip().split("|")
        if kind == "Swing" and len(parts) == 3 and tier < 5:  # among eight towers the struck face's camera is walled in
            port = viewport(studio.luau(STRIKE_CAMERA.replace("%POINT%", parts[1]).replace("%NORMAL%", parts[2])
                                        .replace("%VIEW%", building).replace("%TIER%", str(tier))))
            time.sleep(0.8)
        png = guarded_capture(studio, "attack_" + name, pid)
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

    try:
        for tier in args.tiers:
            upgrades = 5 if tier >= 5 else (args.upgrades or 0)
            close_windows()
            print(f"tier {tier} ({upgrades} upgrades):", studio.luau(SETUP.replace("%TIER%", str(tier)).replace("%UPGRADES%", str(upgrades))), flush=True)
            time.sleep(3)
            for look in args.looks:
                print(" ", studio.luau(LOOK.replace("%LOOK%", look)), flush=True)
                time.sleep(3.5)
                for short, building in BUILDINGS:
                    if short in args.buildings:
                        shot(short, building, tier, look)
    finally:
        studio.luau(CLEAN)
    make_sheets(args.buildings)


if __name__ == "__main__":
    main()
