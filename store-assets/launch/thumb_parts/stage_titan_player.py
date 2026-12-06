"""stage_titan_player.py - thumbnail 1's pictures ("the Titan and the player", thumb_odds_titan.png), captured natively at
1920x1080 in Edit mode (edit_stage.py: Device Simulator hd_1080 at Actual Resolution, the Day look, Studio in front).

    python store-assets/launch/thumb_parts/stage_titan_player.py scene    # -> scene_titan.png
    python store-assets/launch/thumb_parts/stage_titan_player.py pose     # a look at the pose in the scene -> _pose.png
    python store-assets/launch/thumb_parts/stage_titan_player.py avatar   # -> avatar_fg_colour/fg_*/bg_*.png, avatar.json
    python store-assets/launch/thumb_parts/stage_titan_player.py clean    # everything staged removed, Lighting restored

Staged in Edit mode because a Play needs the player's save (this copy of the place can't reach DataStores); every piece
is the game's own, built by the game's own code:
  the Titan   PetLooks.Build("SpiritWhale") in PetVariants.BuildLook("AbsoluteZero") + PetVariants.Apply (black ice, blue
              flame wisps, its glow), posed at the grand reveal's flourish (PetMotion's own Titan motion, fists raised,
              jaw open: the joints' Transforms baked into the parts, edit_stage.BAKE), turned to the camera
  the block   a huge Frozen Core block: the ice kit's own 11 pre-cut shatter pieces (ServerStorage.IceTemplates.Kit, the
              Frozen Core atlas, IceLooks) put back together round the Titan's legs, then pushed apart, the top ones
              flung up; a Neon cyan core inside lights the cracks, with two cyan lights
  ground      the kit's ice chunks and pieces scattered on the snow, and glowing cyan crystals (kit chunk shapes in Neon)
  the avatar  Roblox's default R15 character (CreateHumanoidModelFromDescription with a blank HumanoidDescription: the
              blocky grey default Studio's Rig Builder makes; the face is drawn later, compose_titan_player.py) wearing
              the game's own Santa hat (PlayerHats.Dress), posed through its joints' Transforms, the Iron Pick
              (ToolTemplates.Tool4) resting on his shoulder; shot by the same camera against a black Neon and a white
              plastic wall, with and without him, for an exact matte; avatar.json has the face's corners on screen
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from edit_stage import Edit, BAKE  # noqa: E402

TITAN_AT = (205.0, 0.0, -12.0)
# the camera: low on the Titan's front, aimed to its right so it stands in the left half
CAMERA = {"eye": (175.6, 5.0, 2.9), "target": (207.1, 11.35, -4.75), "fov": 32}

SCENE = dict(
    titanAt=TITAN_AT, titanYaw=112, titanSink=0.0,
    clip=0.85, flourish=1.0, cheer=0.0,  # (the flourish at its top: both fists raised high, the jaw open)
    blockHeight=7.5, blockWidthScale=1.6, blockSink=-1.0, burst=1.4, lift=0.35, tilt=0.18, seed=5,
    dropPieces=["IcePiece07", "IcePiece06"],  # (the top: burst away)
    flung=[  # (top pieces in the air round the Titan: kit piece, (right, up, back) from the block's top centre in
        # the camera's frame, scale)
        ["IcePiece07", [-11.0, 6.0, 2.0], 0.42], ["IcePiece06", [-14.0, 11.0, 4.0], 0.36],
        ["IcePiece01", [-9.0, 15.0, 4.0], 0.26], ["IcePiece11", [-12.0, -1.0, -2.0], 0.26],
        ["IcePiece02", [6.5, 17.0, 5.0], 0.2],
    ],
    coreHeight=0.85, coreWidth=0.45, lightBrightness=3,
    groundY=2.0,
    props=[  # { right, ahead, kind, size, yaw } in the camera's ground frame (studs; the ground shows from ~34 out)
        [-7.5, 19, "chunk", 2.4, 30], [-3.0, 17, "crystal", 2.2, 10], [-10.5, 24, "crystal", 3.0, -20],
        [0.5, 21, "chunk", 1.5, 70], [-12.5, 28, "chunk", 2.6, 0], [3.5, 24, "crystal", 1.8, 40],
        [-5.0, 26, "chunk", 1.6, 15], [-8.5, 15, "chunk", 1.2, 45], [-1.0, 15.5, "chunk", 1.0, 20],
        [-14.5, 31, "crystal", 3.2, 5], [5.5, 30, "chunk", 2.0, 60],
        [1.6, 35, "crystal", 2.6, 15], [3.4, 37.5, "chunk", 2.2, 40], [0.4, 39, "chunk", 1.4, 75],
        [5.8, 41, "crystal", 3.0, -10], [2.6, 44, "chunk", 1.8, 20], [7.5, 38, "chunk", 1.6, 55],
    ],
)

SCENE_LUAU = BAKE + r'''
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local PetLooks = require(RS.Pets.PetLooks)
local PetVariants = require(game.StarterPlayer.StarterPlayerScripts.PetVariants)
local CreatureConfig = require(RS.CreatureConfig)
local IceLooks = require(RS.IceLooks)
local P = HttpService:JSONDecode([==[%PARAMS%]==])
local function v3(t) return Vector3.new(t[1], t[2], t[3]) end
local stage = workspace.ThumbStage
for _, c in stage:GetChildren() do
	c:Destroy() -- (the avatar too: he is shot on his own, avatar step)
end
local scene = Instance.new("Model")
scene.Name = "Scene"
scene.Parent = stage
-- the Titan, posed at the flourish's top (PetMotion's own Titan motion), turned to the camera
local titan = PetLooks.Build("SpiritWhale", CFrame.new(v3(P.titanAt) + Vector3.new(0, P.titanSink, 0)) * CFrame.Angles(0, math.rad(P.titanYaw), 0),
	PetVariants.BuildLook("AbsoluteZero"), {})
titan.Name = "Titan"
local motion = PetLooks.Animator(titan, "SpiritWhale")
local fake = {}
for name in motion.Motors do fake[name] = { Transform = CFrame.identity } end
motion.Motors = fake
motion.ClipTime = P.clip
motion:_titan(1, 0, 0, P.cheer, P.flourish)
local transforms = {}
for name, f in fake do transforms[name] = f.Transform end
BAKE(titan, transforms)
titan.Parent = scene
local handle = PetVariants.Apply(titan, "SpiritWhale", "AbsoluteZero", CreatureConfig.PetSize("SpiritWhale"))
for _, e in handle and handle.emitters or {} do
	e.Enabled = true
	e.Rate *= 4
end
local box, size = titan:GetBoundingBox()
-- the huge Frozen Core block, burst apart round the Titan's legs
local kit = game.ServerStorage.IceTemplates.Kit
local atlas = IceLooks.Textures[IceLooks.LayerLooks[6].Atlas]
local scale = P.blockHeight / IceLooks.TemplateHeight
local kitPivot = kit:GetPivot()
local base = v3(P.titanAt) + Vector3.new(0, P.blockSink, 0)
local blockAt = CFrame.new(base) * CFrame.Angles(0, math.rad(P.titanYaw), 0)
local rng = Random.new(P.seed)
local function style(part)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.CastShadow = false
	if part:IsA("MeshPart") and part.TextureID ~= "" then part.TextureID = atlas end
	part.Transparency = 0
end
local function scaled(t, k)
	-- a piece at the block's scale (wider than tall by blockWidthScale, so the Titan's legs fit inside)
	local s = Vector3.new(P.blockWidthScale, 1, P.blockWidthScale) * k
	local rel = kitPivot:ToObjectSpace(t.CFrame)
	local part = t:Clone()
	part.Size = t.Size * s
	return part, rel.Position * s, rel.Rotation
end
local centre = blockAt.Position + Vector3.new(0, P.blockHeight * 0.45, 0)
local count = 0
for _, t in kit:GetChildren() do
	if t:IsA("BasePart") and t.Name:match("^IcePiece") and not table.find(P.dropPieces, t.Name) then
		local part, offset, rotation = scaled(t, scale)
		local cf = blockAt * CFrame.new(offset) * rotation
		local out = cf.Position - centre
		local flat = Vector3.new(out.X, 0, out.Z)
		local push = (if flat.Magnitude > 0.01 then flat.Unit else Vector3.zero) * P.burst + Vector3.new(0, math.max(0, out.Y) * P.lift, 0)
		local tilt = CFrame.Angles(rng:NextNumber(-1, 1) * P.tilt, rng:NextNumber(-1, 1) * P.tilt * 0.5, rng:NextNumber(-1, 1) * P.tilt)
		part.CFrame = CFrame.new(cf.Position + push) * tilt * cf.Rotation
		style(part)
		part.Parent = scene
		count += 1
	end
end
local top = (blockAt * CFrame.new(0, P.blockHeight, 0)).Position
local camLook = ((v3(P.camTarget) - v3(P.camEye)) * Vector3.new(1, 0, 1)).Unit
local camRight = camLook:Cross(Vector3.yAxis)
for _, f in P.flung do
	local t = kit:FindFirstChild(f[1])
	local part = t:Clone()
	part.Size = t.Size * scale * f[3] * 2
	local o = f[2]
	part.CFrame = CFrame.new(top + camRight * o[1] + Vector3.yAxis * o[2] + camLook * o[3]) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))
	style(part)
	part.Name = "Flung" .. f[1]
	part.Parent = scene
end
local core = Instance.new("Part")
core.Name = "CrackCore"
core.Material = Enum.Material.Neon
core.Color = Color3.fromRGB(110, 240, 255)
core.Shape = Enum.PartType.Cylinder
local coreH, coreW = P.blockHeight * P.coreHeight, P.blockHeight * P.coreWidth * P.blockWidthScale
core.Size = Vector3.new(coreH, coreW, coreW)
core.CFrame = CFrame.new(blockAt.Position + Vector3.new(0, coreH / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
core.Anchored, core.CanCollide, core.CanQuery, core.CanTouch, core.CastShadow = true, false, false, false, false
core.Parent = scene
local eye = v3(P.camEye)
for i, at in { 0.4, 0.95 } do
	local holder = Instance.new("Part")
	holder.Name = "CrackLight" .. i
	holder.Transparency, holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = 1, true, false, false, false
	holder.Size = Vector3.one
	holder.Position = blockAt.Position + Vector3.new(0, P.blockHeight * at, 0) + ((eye - blockAt.Position) * Vector3.new(1, 0, 1)).Unit * P.blockHeight * 0.55
	holder.Parent = scene
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range, light.Shadows = Color3.fromRGB(110, 235, 255), P.lightBrightness, P.blockHeight * 1.8, false
	light.Parent = holder
end
-- the foreground: the kit's ice chunks and glowing cyan crystals on the snow, between the camera and the block
local look = (v3(P.camTarget) - eye) * Vector3.new(1, 0, 1)
local function groundAt(p)
	local hit = workspace:Raycast(Vector3.new(p.X, 200, p.Z), Vector3.new(0, -400, 0), (function() local r = RaycastParams.new() r.FilterDescendantsInstances = { stage } r.FilterType = Enum.RaycastFilterType.Exclude return r end)())
	return (hit and hit.Position.Y or 0) + P.groundY
end
local ground = CFrame.lookAt(Vector3.new(eye.X, 0, eye.Z), Vector3.new(eye.X, 0, eye.Z) + look.Unit)
local chunkNames = { "IceChunk1", "IceChunk2", "IceChunk3", "IcePiece03", "IcePiece10", "IcePiece08" }
for i, prop in P.props do
	local flat = (ground * CFrame.new(prop[1], 0, -prop[2])).Position
	local at = CFrame.new(flat.X, groundAt(flat), flat.Z) * (ground - ground.Position)
	local kind, sz, yaw = prop[3], prop[4], math.rad(prop[5] or 0)
	local t = kit:FindFirstChild(chunkNames[(i % #chunkNames) + 1])
	local part = t:Clone()
	if kind == "chunk" then
		local k = sz / math.max(t.Size.X, t.Size.Y, t.Size.Z)
		part.Size = t.Size * k
		part.CFrame = at * CFrame.new(0, part.Size.Y * 0.2, 0) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), yaw, rng:NextNumber(-0.5, 0.5))
		style(part)
	else
		part.Name = "Crystal" .. i
		part.TextureID = ""
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(120, 240, 255)
		part.Size = Vector3.new(sz * 0.42, sz, sz * 0.42)
		part.CFrame = at * CFrame.new(0, sz * 0.3, 0) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), yaw, rng:NextNumber(-0.3, 0.3))
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		local glow = Instance.new("PointLight")
		glow.Color, glow.Brightness, glow.Range, glow.Shadows = part.Color, 1, sz * 2.5, false
		glow.Parent = part
	end
	part.Parent = scene
end
-- everything loaded before the picture
local list = {}
for _, p in scene:GetDescendants() do if p:IsA("MeshPart") then table.insert(list, p) end end
game:GetService("ContentProvider"):PreloadAsync(list)
for _, e in handle and handle.emitters or {} do pcall(function() e:Emit(25) end) end
task.wait(1)
local cam = workspace.CurrentCamera
local report = { string.format("titan box %.1f x %.1f x %.1f, pieces %d", size.X, size.Y, size.Z, count) }
for _, name in { "head__Gold", "foreL__Gold", "foreR__Gold", "body__Gold", "legL__Gold" } do
	local part = titan:FindFirstChild(name, true)
	if part then
		local p = cam:WorldToViewportPoint(part.Position)
		local topP = cam:WorldToViewportPoint(part.Position + Vector3.new(0, part.Size.Y / 2, 0))
		table.insert(report, string.format("%s at %.0f,%.0f (top y %.0f) world y %.1f", name, p.X, p.Y, topP.Y, part.Position.Y))
	end
end
local bp = cam:WorldToViewportPoint(blockAt.Position + Vector3.new(0, P.blockHeight, 0))
local bb = cam:WorldToViewportPoint(blockAt.Position)
table.insert(report, string.format("block top %.0f,%.0f bottom %.0f,%.0f", bp.X, bp.Y, bb.X, bb.Y))
return table.concat(report, "\n")
'''


AVATAR = dict(
    dist=10.2, side=3.5, lift=0.8, hatTopY=215,  # (studs ahead of the camera and to its right; the hat's tip on screen, px)
    turn=28,  # (degrees his body turns from the camera toward the Titan, on the screen's left)
    bodyColour=[163, 162, 165],  # (Medium stone grey: the Rig Builder's default body)
    waist=[0, -6, 0], headTilt=-7, headExtraYaw=0, headExtraPitch=0,
    rShoulder=[30, 0, 26], rElbow=[112, 0, 0], rWrist=[0, 0, 0],
    lShoulder=[6, 0, -14], lElbow=[18, 0, 0], lWrist=[0, 0, 0],
    rHip=[0, 0, 4], lHip=[0, 0, -4],
    pickOut=0.3, pickRise=0.95, pickBack=0.35, pickLean=0.25,
    shoulderLift=0.12,  # (the handle rests on the shoulder's top, a little above the attachment)
    wall=False,
)

AVATAR_LUAU = BAKE + r'''
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local P = HttpService:JSONDecode([==[%PARAMS%]==])
local function v3(t) return Vector3.new(t[1], t[2], t[3]) end
local function ang(t) return CFrame.Angles(math.rad(t[1]), math.rad(t[2]), math.rad(t[3])) end
local stage = workspace.ThumbStage
local old = stage:FindFirstChild("Avatar") if old then old:Destroy() end
local oldWall = stage:FindFirstChild("MatteWall") if oldWall then oldWall:Destroy() end
local eye, target = v3(P.camEye), v3(P.camTarget)
local look = ((target - eye) * Vector3.new(1, 0, 1)).Unit
local right = look:Cross(Vector3.yAxis)
local flat = eye + look * P.dist + right * P.side
local params = RaycastParams.new()
params.FilterDescendantsInstances = { stage }
params.FilterType = Enum.RaycastFilterType.Exclude
local hit = workspace:Raycast(Vector3.new(flat.X, 300, flat.Z), Vector3.new(0, -600, 0), params)
local feetY = (hit and hit.Position.Y or 0) + 2 + (P.lift or 0) -- (smooth terrain draws its surface 2 studs up)
local rig = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
rig.Name = "Avatar"
for _, d in rig:GetDescendants() do
	if d:IsA("LocalScript") or d:IsA("Script") or d:IsA("Animator") then d:Destroy() end
	if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then d.Color = Color3.fromRGB(P.bodyColour[1], P.bodyColour[2], P.bodyColour[3]) end
	if d:IsA("Decal") then d:Destroy() end
end
-- the default head's face is its texture: a plain head here, the original face is drawn in the compose step
rig.Head.TextureID = ""
local humanoid = rig:FindFirstChildOfClass("Humanoid")
local rootPart = rig.HumanoidRootPart
local a = math.rad(P.turn)
local toCam = -look
local face = (toCam * math.cos(a) - right * math.sin(a)).Unit -- (turned toward the screen's left: the Titan)
local rootPos = Vector3.new(flat.X, feetY + humanoid.HipHeight + rootPart.Size.Y / 2, flat.Z)
local rootCF = CFrame.lookAt(rootPos, rootPos + face)
-- the head turned back to look straight into the lens: the yaw and pitch from the torso's facing to the camera
local headPos = rootPos + Vector3.new(0, 2.6, 0)
local toEye = rootCF:VectorToObjectSpace(eye - headPos)
local waistYaw = math.rad(P.waist[2])
local yaw = math.atan2(-toEye.X, -toEye.Z) - waistYaw + math.rad(P.headExtraYaw)
local pitch = math.atan2(toEye.Y, Vector2.new(toEye.X, toEye.Z).Magnitude) + math.rad(P.headExtraPitch)
local transforms = {
	Waist = ang(P.waist),
	Neck = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, math.rad(P.headTilt)),
	RightShoulder = ang(P.rShoulder), RightElbow = ang(P.rElbow), RightWrist = ang(P.rWrist),
	LeftShoulder = ang(P.lShoulder), LeftElbow = ang(P.lElbow), LeftWrist = ang(P.lWrist),
	RightHip = ang(P.rHip), LeftHip = ang(P.lHip),
}
rootPart.CFrame = rootCF
for _, d in rig:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true end end
BAKE(rig, transforms)
rig.Parent = stage
-- the game's own Santa hat (PlayerHats: sized from the head, welded at its HatAttachment)
local PlayerHats = require(game.ServerScriptService.PlayerHats)
PlayerHats.Dress(rig, true)
for _, d in rig:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true d.CastShadow = true end end
-- the Iron Pick (ToolTemplates.Tool4) in his right hand, its handle resting on his right shoulder
local template = game.ServerStorage.ToolTemplates.Tool4
local handleTemplate = template.Handle
local grip = rig.RightHand:FindFirstChild("RightGripAttachment").WorldPosition
-- (the handle rests on the top of his right shoulder: from the fist through a point just over the shoulder, out toward
-- his right (the screen's left, the Titan's side) and a little back, so the head stands clear above the shoulder)
local body = rig.UpperTorso.CFrame
local rest = rig.RightUpperArm:FindFirstChild("RightShoulderAttachment").WorldPosition
	+ Vector3.yAxis * P.pickRise + body.RightVector * P.pickOut - body.LookVector * P.pickBack
local axis = ((rest - grip).Unit + body.RightVector * P.pickLean).Unit
local viewDir = (grip - eye).Unit
local xAxis = axis:Cross(viewDir).Unit -- (the head's picks across the picture: its double-headed shape reads)
if P.flipPick then xAxis = -xAxis end
local zAxis = xAxis:Cross(axis).Unit
local handleCF = CFrame.fromMatrix(grip, xAxis, axis, zAxis)
local pick = Instance.new("Model")
pick.Name = "IronPick"
for _, part in template:GetDescendants() do
	if part:IsA("BasePart") and part ~= handleTemplate then
		local copy = part:Clone()
		for _, c in copy:GetChildren() do if c:IsA("JointInstance") or c:IsA("WeldConstraint") then c:Destroy() end end
		copy.CFrame = handleCF * handleTemplate.CFrame:ToObjectSpace(part.CFrame)
		copy.Anchored, copy.CanCollide = true, false
		copy.Parent = pick
	end
end
pick.Parent = rig
local list = {}
for _, p in rig:GetDescendants() do if p:IsA("MeshPart") then table.insert(list, p) end end
game:GetService("ContentProvider"):PreloadAsync(list)
-- the matte wall: a Neon wall just behind him, square to the camera (P.wall = "black" / "white"), and the rig shown or not
if P.wall then
	local wall = Instance.new("Part")
	wall.Name = "MatteWall"
	-- (black: Neon, which draws pure black and shows no shadow; white: SmoothPlastic, since white Neon glows over his
	-- edges even without Bloom)
	wall.Material = if P.wall == "white" then Enum.Material.SmoothPlastic else Enum.Material.Neon
	wall.Color = if P.wall == "white" then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
	wall.Anchored, wall.CanCollide, wall.CanQuery, wall.CanTouch, wall.CastShadow = true, false, false, false, false
	local at = rootPos + (rootPos - eye).Unit * 6
	wall.Size = Vector3.new(30, 30, 0.2)
	wall.CFrame = CFrame.lookAt(at, eye)
	wall.Parent = stage
end
if P.noShadows then
	for _, d in rig:GetDescendants() do if d:IsA("BasePart") then d.CastShadow = false end end
end
if P.hideRig then
	for _, d in rig:GetDescendants() do if d:IsA("BasePart") then d.Transparency = 1 end end
end
task.wait(0.8)
-- where things land on screen
local cam = workspace.CurrentCamera
local function sp(p) local v = cam:WorldToViewportPoint(p) return { v.X, v.Y } end
local head = rig.Head
local hat = rig:FindFirstChild("SantaHat")
local hatTop = head.Position.Y
if hat then for _, p in hat:GetDescendants() do if p:IsA("BasePart") then hatTop = math.max(hatTop, p.Position.Y + p.Size.Y / 2) end end end
local faceAt = head:FindFirstChild("FaceFrontAttachment")
local fc = if faceAt then faceAt.WorldCFrame else head.CFrame * CFrame.new(0, 0, -head.Size.Z / 2)
local hw, hh = head.Size.X / 2, head.Size.Y / 2
local r, u = head.CFrame.RightVector, head.CFrame.UpVector
local centre = fc.Position
local out = {
	face = { sp(centre - r * hw + u * hh), sp(centre + r * hw + u * hh), sp(centre + r * hw - u * hh), sp(centre - r * hw - u * hh) },
	faceCentre = sp(centre), headCentre = sp(head.Position),
	hatTop = sp(Vector3.new(head.Position.X, hatTop, head.Position.Z)),
	knee = sp(rig.RightLowerLeg.Position + Vector3.new(0, rig.RightLowerLeg.Size.Y / 2, 0)),
	pickHead = sp((handleCF * CFrame.new(0, 2.97, 0)).Position),
	headSize = { head.Size.X, head.Size.Y, head.Size.Z },
	hasHat = hat ~= nil,
}
return HttpService:JSONEncode(out)
'''


def avatar(e, **overrides):
    params = dict(AVATAR, camEye=CAMERA["eye"], camTarget=CAMERA["target"], **overrides)
    raw = e.luau(AVATAR_LUAU.replace("%PARAMS%", json.dumps(params)))
    try:
        return json.loads(raw.replace('\\"', '"'))
    except ValueError:
        raise SystemExit("avatar step failed: " + raw)


def bloom(e, on):
    return e.luau(f"for _, b in game.Lighting:GetChildren() do if b:IsA('BloomEffect') or b:IsA('SunRaysEffect') then b.Enabled = {str(on).lower()} end end return 'bloom {on}'")


def scene(e):
    params = dict(SCENE, camEye=CAMERA["eye"], camTarget=CAMERA["target"])
    print(e.camera(CAMERA["eye"], CAMERA["target"], CAMERA["fov"]), flush=True)
    print(e.luau(SCENE_LUAU.replace("%PARAMS%", json.dumps(params))), flush=True)
    image = e.capture("scene_titan")
    out = os.path.join(HERE, "scene_titan.png")
    image.save(out)
    print(out, flush=True)


def main():
    step = sys.argv[1] if len(sys.argv) > 1 else ""
    e = Edit()
    if step == "scene":
        print(e.prep("Day"), flush=True)
        scene(e)
    elif step == "pose":  # a look at the pose in the scene (no matte)
        print(e.camera(CAMERA["eye"], CAMERA["target"], CAMERA["fov"]), flush=True)
        print(json.dumps(avatar(e)), flush=True)
        e.capture("pose").save(sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "_pose.png"))
    elif step == "avatar":
        print(e.camera(CAMERA["eye"], CAMERA["target"], CAMERA["fov"]), flush=True)
        print(bloom(e, False), flush=True)  # (a white Neon wall would bloom over his edges)
        info = None
        # colour: on black Neon with his own shadows; matte: black Neon and white plastic, his shadows off in both
        for name, kw in [("fg_colour", dict(wall="black")),
                         ("fg_black", dict(wall="black", noShadows=True)), ("fg_white", dict(wall="white", noShadows=True)),
                         ("bg_black", dict(wall="black", hideRig=True)), ("bg_white", dict(wall="white", hideRig=True))]:
            data = avatar(e, **kw)
            info = info or data
            e.capture("avatar_" + name).save(os.path.join(HERE, f"avatar_{name}.png"))
            print(f"avatar_{name}.png", flush=True)
        print(bloom(e, True), flush=True)
        avatar(e)  # (back without the wall)
        e.luau("local w = workspace.ThumbStage:FindFirstChild('MatteWall') if w then w:Destroy() end return 'ok'")
        with open(os.path.join(HERE, "avatar.json"), "w") as f:
            json.dump(dict(info, camera=CAMERA), f, indent=1)
        print(json.dumps(info), flush=True)
    elif step == "clean":
        print(e.clean())
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
