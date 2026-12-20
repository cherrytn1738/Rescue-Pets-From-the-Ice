"""edit_stage.py - shared Edit-mode staging for the store thumbnails (stage_titan_player.py, stage_tiers.py).

The thumbnails are staged in Edit mode with the game's own modules and templates (PetLooks + PetVariants: the real
variant looks; the ice kit; PlayerHats; the tool templates), so no save is needed (an unpublished copy of the place
can't reach DataStores, and a Play there is kicked). Nothing is saved and nothing stays behind:
  prep   backs up Lighting (every child and the properties a look sets) into ServerStorage.ThumbLightingBackup, applies
         a LightingConfig look (Day), makes Workspace.ThumbStage, and puts a temporary copy of ServerStorage.PetTemplates
         in ReplicatedStorage (where PetLooks finds the giants' templates in a Play)
  clean  removes ThumbStage and the template copy, puts Lighting back exactly from the backup, the camera's field of
         view back to 70, and checks no "Studio..." switch is set

Capture: the Device Simulator on hd_1080 at Actual Resolution (set here), Studio in front: screen_capture then returns the
viewport's native 1920x1080.
"""
import base64, io, json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from run_specs import StudioMcp  # noqa: E402
from PIL import Image  # noqa: E402

LIGHT_PROPS = ["Ambient", "Brightness", "ColorShift_Bottom", "ColorShift_Top", "EnvironmentDiffuseScale",
               "EnvironmentSpecularScale", "GlobalShadows", "OutdoorAmbient", "ShadowSoftness", "ClockTime",
               "GeographicLatitude", "ExposureCompensation", "FogColor", "FogEnd", "FogStart"]

PREP = r'''
local Lighting = game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local svc = game:GetService("StudioDeviceSimulatorService")
pcall(function()
	if svc:GetDeviceAsync() ~= "hd_1080" then svc:SetDeviceAsync("hd_1080") task.wait(0.3) end
	svc:SetScalingModeAsync(Enum.DeviceSimulatorScalingMode.ActualResolution)
	task.wait(0.3)
end)
if not SS:FindFirstChild("ThumbLightingBackup") then
	local backup = Instance.new("Folder")
	backup.Name = "ThumbLightingBackup"
	for _, child in Lighting:GetChildren() do child:Clone().Parent = backup end
	for _, name in { %PROPS% } do backup:SetAttribute(name, Lighting[name]) end
	for name, value in Lighting:GetAttributes() do
		if name:sub(1, 4) ~= "RBX_" then backup:SetAttribute("Attr_" .. name, value) end -- (Roblox's own: left alone)
	end
	backup:SetAttribute("CameraFov", workspace.CurrentCamera.FieldOfView)
	backup.Parent = SS
end
local fresh = RS.LightingConfig:Clone()
fresh.Parent = SS
local LightingConfig = require(fresh)
fresh:Destroy()
LightingConfig.Apply(Lighting, "%LOOK%")
if not workspace:FindFirstChild("ThumbStage") then
	local stage = Instance.new("Folder")
	stage.Name = "ThumbStage"
	stage.Parent = workspace
end
if not RS:FindFirstChild("PetTemplates") then
	local copy = SS.PetTemplates:Clone()
	copy:SetAttribute("ThumbCopy", true)
	copy.Parent = RS
end
return "prep: " .. svc:GetDeviceAsync() .. " vp " .. tostring(workspace.CurrentCamera.ViewportSize) .. " look %LOOK%"
'''

CLEAN = r'''
local Lighting = game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local report = {}
local stage = workspace:FindFirstChild("ThumbStage")
if stage then stage:Destroy() table.insert(report, "ThumbStage removed") end
local copy = RS:FindFirstChild("PetTemplates")
if copy and copy:GetAttribute("ThumbCopy") then copy:Destroy() table.insert(report, "template copy removed") end
local backup = SS:FindFirstChild("ThumbLightingBackup")
if backup then
	for _, child in Lighting:GetChildren() do child:Destroy() end
	for _, child in backup:GetChildren() do child:Clone().Parent = Lighting end
	for name, value in backup:GetAttributes() do
		if name == "CameraFov" then
			workspace.CurrentCamera.FieldOfView = value
		elseif name:sub(1, 5) == "Attr_" then
			if name:sub(6, 9) ~= "RBX_" then Lighting:SetAttribute(name:sub(6), value) end
		else
			Lighting[name] = value
		end
	end
	for name in Lighting:GetAttributes() do
		if name:sub(1, 4) ~= "RBX_" and backup:GetAttribute("Attr_" .. name) == nil then Lighting:SetAttribute(name, nil) end
	end
	backup:Destroy()
	table.insert(report, "Lighting restored")
end
for _, x in workspace:GetDescendants() do
	if x.Name:match("^Thumb") then table.insert(report, "LEFT: " .. x:GetFullName()) end
end
for name in workspace:GetAttributes() do
	if name:match("^Studio") or name:match("^Video") then table.insert(report, "SWITCH: " .. name) end
end
-- the Device Simulator back to Studio's own viewport (Fit to Window kept as the scaling: it persists)
local svc = game:GetService("StudioDeviceSimulatorService")
pcall(function() svc:SetScalingModeAsync(Enum.DeviceSimulatorScalingMode.FitToWindow) end)
pcall(function() svc:StopSimulationAsync() end)
table.insert(report, "device " .. tostring(svc:GetDeviceAsync()))
table.insert(report, "workspace children: " .. #workspace:GetChildren() .. ", Lighting children: " .. #Lighting:GetChildren())
return table.concat(report, "\n")
'''


# Luau prepended to staging code: BAKE(model, transforms) poses a model whose joints don't animate in Edit mode. Every
# part keeps its offset to the joint part it is welded to; each joint part is placed through its joint
# (Motor6D: Part0 * C0 * T * C1^-1; AnimationConstraint: Part0 * Attachment0 * T * Attachment1^-1) from the root out;
# then every part is anchored and the joints and welds removed. transforms: { [joint name] = CFrame }.
BAKE = r'''
local function BAKE(model, transforms)
	local joints, welds = {}, {}
	for _, j in model:GetDescendants() do
		if j:IsA("Motor6D") and j.Part0 and j.Part1 then
			table.insert(joints, { j.Part0, j.Part1, j.C0, j.C1, j.Name })
		elseif j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
			table.insert(joints, { j.Attachment0.Parent, j.Attachment1.Parent, j.Attachment0.CFrame, j.Attachment1.CFrame, j.Name })
		elseif (j:IsA("Weld") or j:IsA("WeldConstraint") or j:IsA("ManualWeld")) and j.Part0 and j.Part1 then
			table.insert(welds, { j.Part0, j.Part1 })
		end
	end
	local rest = {}
	for _, p in model:GetDescendants() do if p:IsA("BasePart") then rest[p] = p.CFrame end end
	-- which joint part (bone) each part rides on: through welds only
	local bone = {}
	local isBone = {}
	for _, j in joints do isBone[j[2]] = true isBone[j[1]] = isBone[j[1]] or false end
	for p in rest do if isBone[p] ~= nil then bone[p] = p end end
	local changed = true
	while changed do
		changed = false
		for _, w in welds do
			local a, b = w[1], w[2]
			if bone[a] and not bone[b] then bone[b] = bone[a] changed = true
			elseif bone[b] and not bone[a] then bone[a] = bone[b] changed = true end
		end
	end
	local posed = {}
	for p, v in isBone do if v == false then posed[p] = rest[p] end end
	local guard = 0
	repeat
		guard += 1
		local progress = false
		for _, j in joints do
			local p0, p1 = j[1], j[2]
			if posed[p0] and not posed[p1] then
				posed[p1] = posed[p0] * j[3] * (transforms[j[5]] or CFrame.identity) * j[4]:Inverse()
				progress = true
			end
		end
	until not progress or guard > 50
	for _, j in model:GetDescendants() do
		if j:IsA("JointInstance") or j:IsA("WeldConstraint") or j:IsA("AnimationConstraint") or j:IsA("BallSocketConstraint") then j:Destroy() end
	end
	for p, cf in rest do
		p.Anchored = true
		local b = bone[p]
		if b and posed[b] then
			p.CFrame = posed[b] * rest[b]:ToObjectSpace(cf)
		end
	end
end
'''


class Edit:
    def __init__(self):
        self.mcp = StudioMcp()
        studios = json.loads(self.mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
        self.sid = next(s["id"] for s in studios if s.get("mode") == "Edit")

    def luau(self, code, wait=180):
        return str(self.mcp.call("execute_luau", {"code": code, "datamodel_type": "Edit", "studio_id": self.sid}, wait)).strip('"')

    def prep(self, look="Day"):
        props = ", ".join(f'"{p}"' for p in LIGHT_PROPS)
        return self.luau(PREP.replace("%PROPS%", props).replace("%LOOK%", look))

    def clean(self):
        return self.luau(CLEAN)

    def camera(self, eye, target, fov):
        # (Studio's Edit camera keeps its own direction unless its Focus is set too)
        code = (f"local cam = workspace.CurrentCamera local t = Vector3.new({target[0]}, {target[1]}, {target[2]}) "
                f"cam.CFrame = CFrame.lookAt(Vector3.new({eye[0]}, {eye[1]}, {eye[2]}), t) cam.Focus = CFrame.new(t) "
                f"cam.FieldOfView = {fov} game:GetService('Selection'):Set({{}}) task.wait(0.8) "
                f"local p = cam:WorldToViewportPoint(t) return string.format('%.0f,%.0f', p.X, p.Y)")
        return self.luau(code)

    def capture(self, name):
        result = self.mcp.request("tools/call", {"name": "screen_capture", "arguments": {"capture_id": name, "datamodel_type": "Edit", "studio_id": self.sid}}, 120)
        png = next((base64.b64decode(i["data"]) for i in result.get("content", []) if i.get("type") == "image"), None)
        if png is None:
            raise SystemExit(f"no image: {result}")
        image = Image.open(io.BytesIO(png)).convert("RGB")
        if image.size != (1920, 1080):
            raise SystemExit(f"NOT NATIVE 1920x1080 ({image.size}): the Device Simulator on hd_1080 at Actual Resolution")
        return image


if __name__ == "__main__":
    e = Edit()
    if sys.argv[1:] == ["prep"]:
        print(e.prep())
    elif sys.argv[1:] == ["clean"]:
        print(e.clean())
    elif sys.argv[1] == "look":  # look EYE TARGET FOV OUT: a test capture
        eye = [float(v) for v in sys.argv[2].split(",")]
        target = [float(v) for v in sys.argv[3].split(",")]
        print(e.camera(eye, target, float(sys.argv[4])))
        e.capture("look").save(sys.argv[5])
        print(sys.argv[5])
