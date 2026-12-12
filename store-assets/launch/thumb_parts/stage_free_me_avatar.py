"""stage_free_me_avatar.py - the avatar layer of the "Free me!" thumbnail (thumb_free_me.png), shot in Studio.

    python store-assets/launch/thumb_parts/stage_free_me_avatar.py look [OUT.png]   one lit test shot (on the white wall)
    python store-assets/launch/thumb_parts/stage_free_me_avatar.py matte            the matte: free_me_avatar_colour.png
                                                                                     and free_me_avatar_alpha.png
    python store-assets/launch/thumb_parts/stage_free_me_avatar.py clean            everything put back

Studio open in Edit mode, Studio in front (the Device Simulator is set to hd_1080 at Actual Resolution: native
1920x1080 captures). Staged with edit_stage.py (Lighting backed up and restored, nothing saved, nothing left behind).

The avatar is Roblox's classic default, built with Players:CreateHumanoidModelFromDescription from Roblox's own free
catalog items: the default blocky body (no body parts), Pal Hair, the default smile (the head's own face), white skin,
the Blue and Black Motorcycle Shirt (a black jacket over a blue T-shirt) and the Dark Green Jeans. No Santa hat: on the
big hair the game's hat covers its top and the hair reads less (HAT = True puts it on). He swings the Comet Hammer
(ServerStorage.ToolTemplates.Tool16, tier 16, the biggest hammer players can buy), HAMMER_SCALE times its size so it
reads on a phone tile, both hands on the handle, the head over and ahead of him, coming down toward the ice (to the
screen's right). He is lit like the scene he joins: a warm low sun from the right (the block's side), a warm rim from
behind, a cool sky fill from the left. Shot 600 studs up against a black and then a white wall, with and without him:
alpha = 1 - (Fw - Fb) / (Bw - Bb), colour = the shot on black.
"""
import json, os, sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from edit_stage import Edit, BAKE  # noqa: E402

ITEMS = dict(  # Roblox's own free catalog items (creator Roblox)
    HairAccessory=63690008,  # Pal Hair
    Shirt=144076358,         # Blue and Black Motorcycle Shirt
    Pants=144076760,         # Dark Green Jeans
)
P = dict(
    items=ITEMS, hat=False,
    skin=[242, 243, 243],   # (the BrickColor White)
    headSize=[2.0, 1.0, 1.0], headScale=[1.2, 1.2, 1.2], headDrop=0.0,  # the classic head (R6's: 2x1x1, mesh x1.25)
    sky=600.0, eyeDist=27.0, eyeH=0.6, fov=38, aimUp=3.0,
    face=[0.35, 0.94],      # his facing: x the camera's right, z toward the camera (then normalised)
    waist=[-8, 0, 0], neck=[0, 0, 0],
    rShoulder=[85, 0, -55], rElbow=[15, 0, 0], rWrist=[0, 0, 0],
    lShoulder=[88, 0, -22], lElbow=[45, 0, 0], lWrist=[0, 0, 0],
    rHip=[-14, 0, 6], lHip=[18, 0, -6], rKnee=[22, 0, 0], lKnee=[8, 0, 0],
    tool="Tool16", toolScale=1.05, handleLean=62, flip=False, gripSlide=0.0,
    toolAxis=[0.7, 0.7, 0.05],  # the handle up and to the screen's right (toward the block), the head's face down-right
    key=[255, 196, 130], keyB=3.2, rim=[255, 170, 90], rimB=9, fill=[150, 190, 255], fillB=1.4,
    ambient=[105, 110, 125], brightness=1.2,
)

LUAU = BAKE + r'''
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local P = HttpService:JSONDecode([==[%PARAMS%]==])
local function c3(t) return Color3.fromRGB(t[1], t[2], t[3]) end
local function ang(t) return CFrame.Angles(math.rad(t[1]), math.rad(t[2]), math.rad(t[3])) end
local stage = workspace.ThumbStage
for _, c in stage:GetChildren() do c:Destroy() end
local function quiet(part) part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false end
-- plain light: no sun, a cool ambient; the spotlights below do the work
Lighting.ClockTime = 0
Lighting.Brightness = 0
Lighting.Ambient = c3(P.ambient)
Lighting.OutdoorAmbient = c3(P.ambient)
Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0, 0
Lighting.ExposureCompensation = 0
for _, b in Lighting:GetChildren() do
	if b:IsA("PostEffect") or b:IsA("Atmosphere") or b:IsA("Clouds") then pcall(function() b.Enabled = false end) end
	if b:IsA("Atmosphere") then b.Density = 0 end
end

local cam = workspace.CurrentCamera
local centre = Vector3.new(0, P.sky, 0)
local eye = centre + Vector3.new(0, P.eyeH, P.eyeDist)
cam.FieldOfView = P.fov
cam.CFrame = CFrame.lookAt(eye, centre + Vector3.new(0, P.aimUp, 0))
cam.Focus = CFrame.new(centre)
game:GetService("Selection"):Set({})
local right, toCam = cam.CFrame.RightVector * Vector3.new(1, 0, 1), (eye - centre) * Vector3.new(1, 0, 1)
right, toCam = right.Unit, toCam.Unit
local function sp(p) local v = cam:WorldToViewportPoint(p) return { math.floor(v.X + 0.5), math.floor(v.Y + 0.5) } end
local report = {}
local loading = {}

-- the avatar
local desc = Instance.new("HumanoidDescription")
for key, id in P.items do
	if key == "HairAccessory" then desc.HairAccessory = tostring(id) else desc[key] = id end
end
for _, key in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do desc[key] = c3(P.skin) end
local rig = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
rig.Name = "Avatar"
for _, d in rig:GetDescendants() do
	if d:IsA("LocalScript") or d:IsA("Script") or d:IsA("Animator") then d:Destroy() end
end
local humanoid = rig:FindFirstChildOfClass("Humanoid")
local rootPart = rig.HumanoidRootPart
local face = (right * P.face[1] + toCam * P.face[2]).Unit
local rootPos = centre + Vector3.new(0, humanoid.HipHeight + rootPart.Size.Y / 2 - 3, 0)
rig:PivotTo(CFrame.lookAt(rootPos, rootPos + face)) -- (the whole model: its parts aren't joined up in Edit mode)
for _, d in rig:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true end end
BAKE(rig, {
	Waist = ang(P.waist), Neck = ang(P.neck),
	RightShoulder = ang(P.rShoulder), RightElbow = ang(P.rElbow), RightWrist = ang(P.rWrist),
	LeftShoulder = ang(P.lShoulder), LeftElbow = ang(P.lElbow), LeftWrist = ang(P.lWrist),
	RightHip = ang(P.rHip), LeftHip = ang(P.lHip), RightKnee = ang(P.rKnee), LeftKnee = ang(P.lKnee),
})
rig.Parent = stage
-- the classic head: today's default head is a dynamic head (FaceControls) whose own face ignores the Face item, so it
-- is hidden and Roblox's classic head shape (a SpecialMesh of MeshType Head) takes its place, wearing the default smile
-- (rbxasset://textures/face.png, the Smile face shipped with Studio)
local dynHead = rig.Head
for _, d in dynHead:GetChildren() do if d:IsA("Decal") or d:IsA("FaceControls") then d:Destroy() end end
dynHead.Transparency = 1
local classic = Instance.new("Part")
classic.Name = "ClassicHead"
classic.Size = Vector3.new(P.headSize[1], P.headSize[2], P.headSize[3])
classic.Color = c3(P.skin)
classic.CFrame = dynHead.CFrame * CFrame.new(0, P.headDrop, 0)
quiet(classic)
local headMesh = Instance.new("SpecialMesh")
headMesh.MeshType = Enum.MeshType.Head
headMesh.Scale = Vector3.new(P.headScale[1], P.headScale[2], P.headScale[3])
headMesh.Parent = classic
local faceDecal = Instance.new("Decal")
faceDecal.Name = "face"
faceDecal.Face = Enum.NormalId.Front
faceDecal.Texture = "rbxasset://textures/face.png"
faceDecal.Parent = classic
classic.Parent = rig
if P.hat then require(game.ServerScriptService.PlayerHats).Dress(rig, true) end
for _, d in rig:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true d.CastShadow = false end end

-- the Comet Hammer in both hands: the handle from the right fist up and leaning P.handleLean degrees toward the ice
-- (his front), its striking side (the template's -X) toward the ice and down
local template = game.ServerStorage.ToolTemplates[P.tool]
local handleTemplate = template.Handle
local gripAtt = handleTemplate:FindFirstChild("Grip") -- (the templates' Handle is the grip itself)
local grip = rig.RightHand.RightGripAttachment.WorldPosition
local body = rig.UpperTorso.CFrame
local a = math.rad(P.handleLean)
local fwd = body.LookVector * Vector3.new(1, 0, 1)
fwd = fwd.Unit
local axis = (Vector3.yAxis * math.cos(a) + fwd * math.sin(a)).Unit
local strike = (fwd * math.cos(a) - Vector3.yAxis * math.sin(a)).Unit
if P.toolAxis then -- (the handle's direction in the camera's terms: right, up, toward the camera; the striking face
	-- toward the screen's right and down, square to the handle)
	axis = (right * P.toolAxis[1] + Vector3.yAxis * P.toolAxis[2] + toCam * P.toolAxis[3]).Unit
	local want = right - Vector3.yAxis * 0.6
	strike = (want - axis * want:Dot(axis)).Unit
end
local xAxis = if P.flip then strike else -strike
local zAxis = xAxis:Cross(axis).Unit
local s = P.toolScale
local gripOffset = gripAtt and gripAtt.Position or Vector3.zero
local handleCF = CFrame.fromMatrix(grip, xAxis, axis, zAxis) * CFrame.new(-gripOffset * s + Vector3.new(0, P.gripSlide, 0))
local hammer = Instance.new("Model")
hammer.Name = "Hammer"
for _, part in template:GetDescendants() do
	if part:IsA("BasePart") then
		local copy = part:Clone()
		for _, c in copy:GetDescendants() do
			if c:IsA("JointInstance") or c:IsA("WeldConstraint") or c:IsA("Trail") or c:IsA("ParticleEmitter") or c:IsA("Attachment") or c:IsA("Light") or c:IsA("Beam") then c:Destroy() end
		end
		local rel = handleTemplate.CFrame:ToObjectSpace(part.CFrame)
		copy.Size = part.Size * s
		copy.CFrame = handleCF * CFrame.new(rel.Position * s) * rel.Rotation
		copy.Anchored, copy.CanCollide, copy.CastShadow = true, false, false
		copy.Parent = hammer
	end
end
hammer.Parent = rig
for _, p in rig:GetDescendants() do if p:IsA("MeshPart") then table.insert(loading, p) end end

-- the lights (no shadows: the matte needs none)
local mid = rig.UpperTorso.Position + Vector3.new(0, 1.2, 0)
local function spot(name, pos, colour, brightness, range, angle)
	local holder = Instance.new("Part")
	holder.Name = name
	holder.Transparency, holder.Size = 1, Vector3.one
	quiet(holder)
	holder.CFrame = CFrame.lookAt(pos, mid)
	holder.Parent = stage
	local l = Instance.new("SpotLight")
	l.Color, l.Brightness, l.Range, l.Angle, l.Shadows, l.Face = colour, brightness, range, angle, false, Enum.NormalId.Front
	l.Parent = holder
end
spot("Key", mid + right * 9 + toCam * 7 + Vector3.yAxis * 6, c3(P.key), P.keyB, 30, 70)
spot("Rim", mid + right * 6 - toCam * 8 + Vector3.yAxis * 5, c3(P.rim), P.rimB, 30, 60)
spot("Fill", mid - right * 9 + toCam * 6 + Vector3.yAxis * 1, c3(P.fill), P.fillB, 30, 80)

game:GetService("ContentProvider"):PreloadAsync(loading)
task.wait(1)
if P.wall then
	local wall = Instance.new("Part")
	wall.Name = "MatteWall"
	wall.Material = Enum.Material.SmoothPlastic -- (Neon glowed over his edges; lit by the ambient alone, the white wall
	-- shows as a flat grey: enough apart from the black for the matte)
	wall.Color = if P.wall == "white" then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
	wall.CastShadow = false
	quiet(wall)
	wall.Size = Vector3.new(400, 400, 0.2)
	local at = centre - toCam * 8
	wall.CFrame = CFrame.lookAt(at, at - toCam)
	wall.Parent = stage
end
if P.hide then
	for _, d in rig:GetDescendants() do
		if d:IsA("BasePart") then d.Transparency = 1 end
		if d:IsA("Decal") then d.Transparency = 1 end
	end
end
-- where things land on screen (the compose step lines him up)
local top = -math.huge
local bottom = math.huge
for _, p in rig:GetDescendants() do
	if p:IsA("BasePart") and p.Transparency < 1 then
		top = math.max(top, p.Position.Y + p.Size.Y / 2)
		bottom = math.min(bottom, p.Position.Y - p.Size.Y / 2)
	end
end
report.head = sp(rig.Head.Position)
report.grip = sp(grip)
report.hammerHead = sp((handleCF * CFrame.new(0, 3 * s, 0)).Position)
report.feet = sp(Vector3.new(rootPos.X, bottom, rootPos.Z))
report.faceDecal = rig.ClassicHead:FindFirstChildOfClass("Decal") ~= nil
local acc = {}
for _, x in rig:GetChildren() do if x:IsA("Accessory") then table.insert(acc, x.Name) end end
report.accessories = acc
report.clothes = { rig:FindFirstChildOfClass("Shirt") ~= nil, rig:FindFirstChildOfClass("Pants") ~= nil }
task.wait(0.6)
return HttpService:JSONEncode(report)
'''


def run(e, **kw):
    params = dict(P)
    params.update(kw)
    raw = e.luau(LUAU.replace("%PARAMS%", json.dumps(params)), 240)
    try:
        return json.loads(raw.replace('\\"', '"'))
    except ValueError:
        raise SystemExit("staging failed: " + raw)


def main():
    step = sys.argv[1] if len(sys.argv) > 1 else ""
    if len(sys.argv) > 3:  # (trying numbers: look OUT.png '{"rShoulder": [140, 0, 10]}')
        P.update(json.loads(sys.argv[3]))
    e = Edit()
    if step == "clean":
        print(e.clean())
        return
    print(e.prep("Day"), flush=True)
    if step == "look":
        info = run(e, wall="white")
        e.capture("look").save(sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "_free_me_avatar_look.png"))
        print(json.dumps(info), flush=True)
    elif step == "matte":
        shots, info = {}, None
        for name, extra in [("fb", dict(wall="black")), ("fw", dict(wall="white")),
                            ("bb", dict(wall="black", hide=True)), ("bw", dict(wall="white", hide=True))]:
            data = run(e, **extra)
            info = info or data
            shots[name] = np.asarray(e.capture("fm_" + name)).astype(np.float32)
            print(name, flush=True)
        spread = np.maximum((shots["bw"] - shots["bb"]).mean(2), 1)
        alpha = np.clip(1 - (shots["fw"] - shots["fb"]).mean(2) / spread, 0, 1)
        alpha[alpha < 0.012] = 0
        Image.fromarray((alpha * 255 + 0.5).astype(np.uint8)).save(os.path.join(HERE, "free_me_avatar_alpha.png"))
        Image.fromarray(shots["fb"].astype(np.uint8)).save(os.path.join(HERE, "free_me_avatar_colour.png"))
        with open(os.path.join(HERE, "free_me_avatar.json"), "w") as f:
            json.dump(info, f, indent=1)
        print(json.dumps(info), flush=True)
    else:
        raise SystemExit(__doc__)
    e.luau("local s = workspace:FindFirstChild('ThumbStage') if s then s:ClearAllChildren() end return 'ok'")  # (no rig left)


if __name__ == "__main__":
    main()
