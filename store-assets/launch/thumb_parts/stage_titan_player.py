"""stage_titan_player.py - thumbnail 1's pictures ("the Titan and the player", thumb_odds_titan.png), captured natively at
1920x1080 in Edit mode (edit_stage.py: Device Simulator hd_1080 at Actual Resolution, Studio in front).

    python store-assets/launch/thumb_parts/stage_titan_player.py layout   # everything together, one look -> _layout.png
    python store-assets/launch/thumb_parts/stage_titan_player.py plate    # the world alone -> plate_titan.png
    python store-assets/launch/thumb_parts/stage_titan_player.py titan    # the Titan's pass -> titan_colour.png, titan_alpha.png
    python store-assets/launch/thumb_parts/stage_titan_player.py block    # the clear block's pass -> block_colour.png, block_alpha.png
    python store-assets/launch/thumb_parts/stage_titan_player.py avatar   # the avatar's pass -> avatar_colour.png, avatar_alpha.png, avatar.json
    python store-assets/launch/thumb_parts/stage_titan_player.py clean    # everything staged removed, Lighting restored

Staged in Edit mode because a Play needs the player's save (this copy of the place can't reach DataStores); every piece
is the game's own, built by the game's own code, one camera for every pass:
  the plate   the snowy hills, pines and sky (the Day look), nothing staged
  the Titan   PetLooks.Build("SpiritWhale") in PetVariants.BuildLook("AbsoluteZero") + PetVariants.Apply (black ice, its
              glowing eyes, cores and cracks, blue flame wisps), upright at rest facing the camera, scaled down for the
              picture (TITAN_SCALE) so it stands beside the player; shot in the sky (no ground) against a black Neon and a
              white plastic wall with its own light: a cool key light and two strong cyan rim lights (the Day sun washes
              its stud overlay tan). Its wisps and frost aura are PetVariants' own, as the game places them.
  the block   the ice kit's own block body (IceTemplates.Kit IceShell) made clear for this picture (Glass, a faint cyan
              tint; in the game it is the Frozen Core atlas with the creature as a silhouette), frosted edges, the kit's
              crack lines (IceCrack2) in glowing cyan, the kit's chunks as clear ice and glowing cyan crystals on the snow
              at its base; shot against the two walls set through the block's middle, so the glass's own alpha is exact
  the avatar  Roblox's default "bacon hair" avatar from Roblox's own catalog items (AVATAR_ITEMS: the Man bundle's body,
              Pal Hair, the Blue and Black Motorcycle Shirt, Dark Green Jeans; the face is drawn later), the game's Santa
              hat (PlayerHats.Dress), body turned to the Titan, seen three-quarters from behind, head turned back to the
              camera, the Iron Pick (ToolTemplates.Tool4) hanging from his near hand; shot against the two walls
Each pass's alpha is the triangulation alpha = 1 - (Fw - Fb)/(Bw - Bb) (with and without the subject, its shadows off);
its colour is the shot on black (premultiplied), un-premultiplied here.
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from edit_stage import Edit, BAKE  # noqa: E402

SKY = 600.0  # studs: the Titan's and the block's passes are shot this far up, clear of the ground
TITAN_SCALE = 0.41  # the Titan at half its real 15 studs, so it and its block stand beside the player
AVATAR_ITEMS = dict(  # Roblox's own free catalog items (creator Roblox, user id 1; checked with GetProductInfo)
    Head=86498048,       # Man Head (the classic one: the Man bundle 238 now ships a dynamic head with its own face)
    Torso=86500008,      # Man Torso       (bundle 238 "Man")
    RightArm=86500036,   # Man Right Arm   (bundle 238)
    LeftArm=86500054,    # Man Left Arm    (bundle 238)
    LeftLeg=86500064,    # Man Left Leg    (bundle 238)
    RightLeg=86500078,   # Man Right Leg   (bundle 238)
    HairAccessory=63690008,  # Pal Hair
    Shirt=144076358,     # Blue and Black Motorcycle Shirt
    Pants=144076760,     # Dark Green Jeans
)

SET = dict(
    camAt=[175.6, 2.9], camYaw=[31.5, -7.65],  # the camera's spot on the ground and its heading (the hills and pines)
    eyeH=3.0, pitch=6.2, fov=40,
    titanRight=-5.0, titanAhead=18.0, titanYaw=0, titanScale=TITAN_SCALE,
    blockW=8.4, blockH=7.8, blockD=8.4, blockYaw=-30, blockSink=0.6,
    glass=[185, 236, 255], glassT=0.62,
    frost=[236, 250, 255], frostT=0.2, frostW=0.32,
    crack=[110, 240, 255],
    avRight=3.7, avAhead=12.0, avLift=0.0,
    skin=[234, 184, 146],  # (Light orange)
    hips=-26, waist=16, headTilt=-6, headExtraYaw=0, headExtraPitch=0,
    lShoulder=[24, 0, -14], lElbow=[22, 0, 0], lWrist=[0, 0, 0],
    rShoulder=[4, 0, 9], rElbow=[14, 0, 0],
    lHip=[0, 0, -3], rHip=[4, 0, 5],
    pickDown=0.5, pickOut=0.7, pickFwd=0.25,
    props=[  # { right, ahead, kind, size, yaw } in the camera's ground frame, round the block's foot
        [-9.6, 12.4, "chunk", 1.4, 30], [-7.2, 12.0, "crystal", 1.6, 10], [-1.2, 12.6, "chunk", 1.0, 70],
        [-0.2, 13.5, "crystal", 1.3, 40], [-10.4, 14.0, "crystal", 2.0, -20], [-5.0, 11.6, "chunk", 0.8, 15],
        [-3.2, 12.2, "chunk", 1.1, 55], [0.9, 14.6, "chunk", 0.9, 20],
    ],
)

LUAU = BAKE + r'''
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local P = HttpService:JSONDecode([==[%PARAMS%]==])
local function v3(t) return Vector3.new(t[1], t[2], t[3]) end
local function c3(t) return Color3.fromRGB(t[1], t[2], t[3]) end
local function ang(t) return CFrame.Angles(math.rad(t[1]), math.rad(t[2]), math.rad(t[3])) end
local stage = workspace.ThumbStage
for _, c in stage:GetChildren() do c:Destroy() end
-- the look: Day, then this pass's own changes
do
	local fresh = RS.LightingConfig:Clone()
	fresh.Parent = game.ServerStorage
	local LightingConfig = require(fresh)
	fresh:Destroy()
	LightingConfig.Apply(Lighting, "Day")
	for name, value in P.lighting or {} do
		if type(value) == "table" then Lighting[name] = c3(value) else Lighting[name] = value end
	end
	for _, b in Lighting:GetChildren() do
		if b:IsA("BloomEffect") or b:IsA("SunRaysEffect") then b.Enabled = not P.noBloom end
	end
end
local params = RaycastParams.new()
params.FilterDescendantsInstances = { stage }
params.FilterType = Enum.RaycastFilterType.Exclude
local function groundY(x, z)
	local hit = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -600, 0), params)
	return (hit and hit.Position.Y or 0) + 2 -- (smooth terrain draws its surface 2 studs up)
end
local UP = Vector3.new(0, P.sky, 0)
local camFlat = Vector3.new(P.camAt[1], 0, P.camAt[2])
local heading = Vector3.new(P.camYaw[1], 0, P.camYaw[2]).Unit
local F = CFrame.lookAt(camFlat, camFlat + heading) -- (the camera's ground frame: -Z ahead, +X right)
local function at(right, ahead)
	local p = (F * CFrame.new(right, 0, -ahead)).Position
	return Vector3.new(p.X, groundY(p.X, p.Z), p.Z) + UP
end
local eye = Vector3.new(camFlat.X, groundY(camFlat.X, camFlat.Z) + P.eyeH, camFlat.Z) + UP
local cam = workspace.CurrentCamera
cam.FieldOfView = P.fov
cam.CFrame = CFrame.new(eye) * F.Rotation * CFrame.Angles(math.rad(P.pitch), 0, 0)
cam.Focus = cam.CFrame * CFrame.new(0, 0, -20)
game:GetService("Selection"):Set({})
local function sp(p) local v = cam:WorldToViewportPoint(p) return { math.floor(v.X + 0.5), math.floor(v.Y + 0.5) } end
local function facing(from) local d = (eye - from) * Vector3.new(1, 0, 1) return d.Unit end
local report = {}
local loading = {}

local function quiet(part)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
end

-- the Titan ---------------------------------------------------------------------------------------------------------
local titan, titanHandle
if P.titan then
	local PetLooks = require(RS.Pets.PetLooks)
	local PetVariants = (function() -- (a fresh copy: Edit mode keeps a module's first require even after Rojo updates its source)
	local copy = game.StarterPlayer.StarterPlayerScripts.PetVariants:Clone()
	copy.Parent = game.ServerStorage
	local module = require(copy)
	copy:Destroy()
	return module
end)()
	local CreatureConfig = require(RS.CreatureConfig)
	local foot = at(P.titanRight, P.titanAhead)
	local look = facing(foot)
	titan = PetLooks.Build("SpiritWhale", CFrame.lookAt(foot, foot + look) * CFrame.Angles(0, math.rad(P.titanYaw), 0), PetVariants.BuildLook("AbsoluteZero"), {})
	titan.Name = "Titan"
	titan:ScaleTo(titan:GetScale() * P.titanScale)
	local cf, size = titan:GetBoundingBox()
	titan:PivotTo(titan:GetPivot() + Vector3.new(0, foot.Y - (cf.Position.Y - size.Y / 2), 0))
	titan.Parent = stage
	titanHandle = PetVariants.Apply(titan, "SpiritWhale", "AbsoluteZero", CreatureConfig.PetSize("SpiritWhale") * P.titanScale)
	for _, d in titan:GetDescendants() do
		if d:IsA("WeldConstraint") or d:IsA("JointInstance") then d:Destroy() end
		if d:IsA("BasePart") then d.Anchored = true end
	end
	cf, size = titan:GetBoundingBox()
	for _, e in titanHandle and titanHandle.emitters or {} do
		e.Enabled = true
		e.Rate *= P.wispRate or 1
	end
	for _, p in titan:GetDescendants() do if p:IsA("MeshPart") then table.insert(loading, p) end end
	if P.titanLights then
		local chest = cf.Position + Vector3.new(0, size.Y * 0.12, 0)
		local toCam = facing(chest)
		local side = toCam:Cross(Vector3.yAxis)
		local function spot(name, pos, colour, brightness, range, angle)
			local holder = Instance.new("Part")
			holder.Name = name
			holder.Transparency, holder.Size = 1, Vector3.one
			quiet(holder)
			holder.CFrame = CFrame.lookAt(pos, chest)
			holder.Parent = stage
			local light = Instance.new("SpotLight")
			light.Color, light.Brightness, light.Range, light.Angle, light.Shadows, light.Face = colour, brightness, range, angle, false, Enum.NormalId.Front
			light.Parent = holder
		end
		local s = size.Y
		spot("TitanKey", chest + toCam * s * 1.1 + side * s * 0.45 + Vector3.yAxis * s * 0.55, c3(P.keyColour), P.keyBrightness, s * 3, 70)
		spot("TitanRimL", chest - toCam * s * 0.55 - side * s * 0.7 + Vector3.yAxis * s * 0.35, c3(P.rimColour), P.rimBrightness, s * 2.2, 75)
		spot("TitanRimR", chest - toCam * s * 0.55 + side * s * 0.7 + Vector3.yAxis * s * 0.35, c3(P.rimColour), P.rimBrightness, s * 2.2, 75)
		spot("TitanFill", chest + toCam * s * 0.9 - side * s * 0.6 - Vector3.yAxis * s * 0.2, c3(P.fillColour), P.fillBrightness, s * 3, 80)
	end
	local head = titan:FindFirstChild("head__Gold", true)
	report.titanBox = { sp(cf.Position + Vector3.new(0, size.Y / 2, 0)), sp(cf.Position - Vector3.new(0, size.Y / 2, 0)) }
	report.titanHead = head and sp(head.Position)
	report.titanSize = { size.X, size.Y, size.Z }
end

-- the block -----------------------------------------------------------------------------------------------------------
local blockCF
do
	local foot = at(P.titanRight, P.titanAhead)
	blockCF = CFrame.lookAt(foot, foot + facing(foot)) * CFrame.Angles(0, math.rad(P.blockYaw), 0) * CFrame.new(0, P.blockH / 2 - P.blockSink, 0)
	report.blockCorners = {}
	for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
		table.insert(report.blockCorners, sp((blockCF * CFrame.new(sx * P.blockW / 2, sy * P.blockH / 2, sz * P.blockD / 2)).Position))
	end end end
end
if P.block then
	local kit = game.ServerStorage.IceTemplates.Kit
	local block = Instance.new("Model")
	block.Name = "Block"
	local shell = kit.IceShell:Clone()
	local s = Vector3.new(P.blockW / kit.IceShell.Size.X, P.blockH / kit.IceShell.Size.Y, P.blockD / kit.IceShell.Size.Z)
	shell.Size = kit.IceShell.Size * s
	shell.CFrame = blockCF
	shell.TextureID = ""
	shell.Material = Enum.Material.Glass
	shell.Color = c3(P.glass)
	shell.Transparency = P.glassT
	shell.CastShadow = false
	quiet(shell)
	shell.Parent = block
	-- the kit's crack lines, lit cyan
	local kitCentre = kit.IceShell.CFrame
	for _, name in P.cracks or { "IceCrack2" } do
		local t = kit:FindFirstChild(name)
		local c = t:Clone()
		local rel = kitCentre:ToObjectSpace(t.CFrame)
		c.Size = t.Size * s
		c.CFrame = blockCF * CFrame.new(rel.Position * s) * rel.Rotation
		c.TextureID = ""
		c.Material = Enum.Material.Neon
		c.Color = c3(P.crack)
		c.Transparency = 0
		c.CastShadow = false
		quiet(c)
		c.Parent = block
	end
	-- frosted edges and corners (just inside the shell's rounded edges)
	local hw, hh, hd = P.blockW / 2 - P.frostIn, P.blockH / 2 - P.frostIn, P.blockD / 2 - P.frostIn
	local function strip(a, b)
		local part = Instance.new("Part")
		part.Name = "Frost"
		part.Material = Enum.Material.SmoothPlastic
		part.Color = c3(P.frost)
		part.Transparency = P.frostT
		part.CastShadow = false
		local pa, pb = (blockCF * a).Position, (blockCF * b).Position
		part.Size = Vector3.new(P.frostW, P.frostW, (pb - pa).Magnitude + P.frostW)
		part.CFrame = CFrame.lookAt((pa + pb) / 2, pb)
		quiet(part)
		part.Parent = block
	end
	for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do strip(CFrame.new(-hw, sy * hh, sz * hd), CFrame.new(hw, sy * hh, sz * hd)) end end
	for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do strip(CFrame.new(sx * hw, -hh, sz * hd), CFrame.new(sx * hw, hh, sz * hd)) end end
	for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do strip(CFrame.new(sx * hw, sy * hh, -hd), CFrame.new(sx * hw, sy * hh, hd)) end end
	-- the chunks (clear ice, the kit's shapes) and glowing cyan crystals on the snow at its foot
	local rng = Random.new(5)
	local names = { "IceChunk1", "IceChunk2", "IceChunk3", "IcePiece03", "IcePiece10", "IcePiece08" }
	for i, prop in P.props do
		local base = at(prop[1], prop[2])
		local kind, sz, yaw = prop[3], prop[4], math.rad(prop[5] or 0)
		local t = kit:FindFirstChild(names[(i % #names) + 1])
		local part = t:Clone()
		part.TextureID = ""
		part.CastShadow = false
		if kind == "chunk" then
			part.Size = t.Size * (sz / math.max(t.Size.X, t.Size.Y, t.Size.Z))
			part.CFrame = CFrame.new(base + Vector3.new(0, part.Size.Y * 0.3, 0)) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), yaw, rng:NextNumber(-0.5, 0.5))
			part.Material = Enum.Material.Glass
			part.Color = c3(P.glass)
			part.Transparency = 0.25
		else
			part.Name = "Crystal" .. i
			part.Material = Enum.Material.Neon
			part.Color = c3(P.crack)
			part.Size = Vector3.new(sz * 0.42, sz, sz * 0.42)
			part.CFrame = CFrame.new(base + Vector3.new(0, sz * 0.3, 0)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), yaw, rng:NextNumber(-0.3, 0.3))
		end
		quiet(part)
		part.Parent = block
	end
	block.Parent = stage
	for _, p in block:GetDescendants() do if p:IsA("MeshPart") then table.insert(loading, p) end end
end

-- the avatar ----------------------------------------------------------------------------------------------------------
local rig
if P.avatar then
	local desc = Instance.new("HumanoidDescription")
	for key, id in P.items do
		if key == "HairAccessory" then desc.HairAccessory = tostring(id) else desc[key] = id end
	end
	desc.Face = 0
	for _, key in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do desc[key] = c3(P.skin) end
	rig = Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	rig.Name = "Avatar"
	for _, d in rig:GetDescendants() do
		if d:IsA("LocalScript") or d:IsA("Script") or d:IsA("Animator") then d:Destroy() end
		if d:IsA("Decal") and d.Parent and d.Parent.Name == "Head" then d:Destroy() end -- (the face is drawn in the compose step)
	end
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	local rootPart = rig.HumanoidRootPart
	local foot = at(P.avRight, P.avAhead) + Vector3.new(0, P.avLift, 0)
	local toCam = facing(foot)
	-- his hips turned from facing away from the camera toward the Titan (the screen's left) by P.hips degrees
	local away = -toCam
	local face = CFrame.lookAt(Vector3.zero, away):VectorToWorldSpace(Vector3.new(math.sin(math.rad(P.hips)), 0, -math.cos(math.rad(P.hips))))
	local rootPos = foot + Vector3.new(0, humanoid.HipHeight + rootPart.Size.Y / 2, 0)
	local rootCF = CFrame.lookAt(rootPos, rootPos + face)
	local headPos = rootPos + Vector3.new(0, 2.6, 0)
	local toEye = rootCF:VectorToObjectSpace(eye - headPos)
	local waistYaw = math.rad(P.waist)
	local yaw = math.atan2(-toEye.X, -toEye.Z) - waistYaw + math.rad(P.headExtraYaw)
	if yaw > math.pi then yaw -= 2 * math.pi elseif yaw < -math.pi then yaw += 2 * math.pi end
	local pitch = math.atan2(toEye.Y, Vector2.new(toEye.X, toEye.Z).Magnitude) + math.rad(P.headExtraPitch)
	rootPart.CFrame = rootCF
	for _, d in rig:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true end end
	BAKE(rig, {
		Waist = CFrame.Angles(0, waistYaw, 0),
		Neck = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, 0, math.rad(P.headTilt)),
		LeftShoulder = ang(P.lShoulder), LeftElbow = ang(P.lElbow), LeftWrist = ang(P.lWrist),
		RightShoulder = ang(P.rShoulder), RightElbow = ang(P.rElbow),
		LeftHip = ang(P.lHip), RightHip = ang(P.rHip),
	})
	rig.Parent = stage
	local PlayerHats = require(game.ServerScriptService.PlayerHats)
	PlayerHats.Dress(rig, true)
	for _, d in rig:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true d.CastShadow = not P.noShadows end end
	-- the Iron Pick hanging from his near (left) hand: the handle down from the fist, a little out and forward
	local template = game.ServerStorage.ToolTemplates.Tool4
	local handleTemplate = template.Handle
	local grip = rig.LeftHand:FindFirstChild("LeftGripAttachment").WorldPosition
	local body = rig.LowerTorso.CFrame
	local axis = (-Vector3.yAxis * P.pickDown - body.RightVector * P.pickOut + body.LookVector * P.pickFwd).Unit
	local viewDir = (grip - eye).Unit
	local xAxis = axis:Cross(viewDir).Unit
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
			copy.Anchored, copy.CanCollide, copy.CastShadow = true, false, not P.noShadows
			copy.Parent = pick
		end
	end
	pick.Parent = rig
	for _, p in rig:GetDescendants() do if p:IsA("MeshPart") then table.insert(loading, p) end end
	local head = rig.Head
	local faceAt = head:FindFirstChild("FaceFrontAttachment")
	local fc = if faceAt then faceAt.WorldCFrame else head.CFrame * CFrame.new(0, 0, -head.Size.Z / 2)
	local hw, hh = head.Size.X / 2, head.Size.Y / 2
	local r, u = head.CFrame.RightVector, head.CFrame.UpVector
	local front = head.CFrame.Position - head.CFrame.LookVector * 0 + head.CFrame.LookVector * (head.Size.Z / 2)
	report.face = { sp(front - r * hw + u * hh), sp(front + r * hw + u * hh), sp(front + r * hw - u * hh), sp(front - r * hw - u * hh) }
	report.faceAttachment = sp(fc.Position)
	report.headSize = { head.Size.X, head.Size.Y, head.Size.Z }
	report.headClass = head.ClassName
	report.headFacesCamera = head.CFrame.LookVector:Dot((eye - head.Position).Unit)
	report.pickHead = sp((handleCF * CFrame.new(0, 2.97, 0)).Position)
	report.grip = sp(grip)
	local top = head.Position.Y
	for _, p in rig:GetDescendants() do if p:IsA("BasePart") and p.Transparency < 1 then top = math.max(top, p.Position.Y + p.Size.Y / 2) end end
	report.top = sp(Vector3.new(head.Position.X, top, head.Position.Z))
	report.feet = sp(foot)
	report.hasHat = rig:FindFirstChild("SantaHat") ~= nil
	local acc = {}
	for _, a in rig:GetChildren() do if a:IsA("Accessory") then table.insert(acc, a.Name) end end
	report.accessories = acc
	report.clothes = { rig:FindFirstChildOfClass("Shirt") ~= nil, rig:FindFirstChildOfClass("Pants") ~= nil }
end

game:GetService("ContentProvider"):PreloadAsync(loading)
for _, e in titanHandle and titanHandle.emitters or {} do pcall(function() e:Emit(P.burst or 6) end) end
task.wait(P.settle or 1)
if P.freeze then for _, e in titanHandle and titanHandle.emitters or {} do e.TimeScale = 0 end end

-- the matte wall, square to the camera (P.wall = "black" / "white"), at P.wallAhead studs along the view
if P.wall then
	local wall = Instance.new("Part")
	wall.Name = "MatteWall"
	wall.Material = if P.wall == "white" then Enum.Material.SmoothPlastic else Enum.Material.Neon
	wall.Color = if P.wall == "white" then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
	wall.CastShadow = false
	quiet(wall)
	wall.Size = Vector3.new(400, 400, 0.2)
	local centre = eye + cam.CFrame.LookVector * P.wallAhead
	wall.CFrame = CFrame.lookAt(centre, centre + cam.CFrame.LookVector)
	wall.Parent = stage
end
local function hide(model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then d.Transparency = 1 end
		if d:IsA("ParticleEmitter") then d:Clear() d.Enabled = false end
		if d:IsA("Light") then d.Enabled = false end
	end
end
if P.hide then
	for _, name in P.hide do local m = stage:FindFirstChild(name) if m then hide(m) end end
end
if P.flat then
	-- (the shape alone, for the matte: every visible part flat black, no texture, glow, particles or light. On the white
	-- wall that is the exact outline; the wisps and glow are light, added in the compose step)
	for _, name in P.flat do
		local m = stage:FindFirstChild(name)
		for _, d in m and m:GetDescendants() or {} do
			if d:IsA("BasePart") and d.Transparency < 1 then
				d.Color, d.Material = Color3.new(0, 0, 0), Enum.Material.SmoothPlastic
				if d:IsA("MeshPart") then d.TextureID = "" end
			elseif d:IsA("SurfaceAppearance") or d:IsA("Decal") or d:IsA("Texture") then
				d:Destroy()
			elseif d:IsA("ParticleEmitter") then
				d:Clear() d.Enabled = false
			elseif d:IsA("Light") then
				d.Enabled = false
			end
		end
	end
end
task.wait(0.6)
return HttpService:JSONEncode(report)
'''


def run(e, **kw):
    params = dict(SET, sky=0.0, items=AVATAR_ITEMS, frostIn=0.12)
    params.update(kw)
    raw = e.luau(LUAU.replace("%PARAMS%", json.dumps(params)), 240)
    try:
        return json.loads(raw.replace('\\"', '"'))
    except ValueError:
        raise SystemExit("staging failed: " + raw)


TITAN_LIGHT = dict(
    titanLights=True, keyColour=[225, 238, 255], keyBrightness=4, rimColour=[80, 225, 255], rimBrightness=14,
    fillColour=[120, 170, 255], fillBrightness=1.5,
    lighting=dict(Brightness=0.6, ColorShift_Top=[150, 190, 255], OutdoorAmbient=[70, 95, 150], Ambient=[40, 55, 95],
                  ExposureCompensation=0.35, EnvironmentSpecularScale=0.15),
)


def matte(e, prefix, subject, wall_ahead, solid=False, flat=False, **kw):
    """Four shots (subject on black / white with its shadows off, and hidden), the alpha by triangulation, the colour from
    the shot on black, both saved as <prefix>_colour.png and <prefix>_alpha.png. solid: the subject has no see-through
    parts (the Titan), so the alpha is also at least how much it darkens the white wall: a near-black subject picks up a
    faint reflection of the white wall, which the triangulation alone reads as partly see-through. flat: one more shot
    on the white wall with the subject turned flat black gives the alpha (the exact outline: its wisps and glow are light,
    not solid), and what the subject adds on black outside that outline is kept as <prefix>_glow.png."""
    shots = {}
    info = None
    for name, extra in [("fb", dict(wall="black")), ("fw", dict(wall="white")),
                        ("bb", dict(wall="black", hide=[subject])), ("bw", dict(wall="white", hide=[subject]))] + (
                        # (the outline under the plain look, its own lights off: they light the white wall unevenly)
                        [("ff", dict(wall="white", flat=[subject], titanLights=False, lighting={})),
                         ("fbw", dict(wall="white", hide=[subject], titanLights=False, lighting={}))] if flat else []):
        args = dict(noShadows=True, noBloom=True, freeze=True, wallAhead=wall_ahead, **{subject.lower(): True})
        args.update(kw)
        args.update(extra)
        data = run(e, **args)
        info = info or data
        image = e.capture(f"{prefix}_{name}")
        if os.environ.get("THUMB_RAW"):  # (the raw wall shots kept for retuning, outside the repo)
            image.save(os.path.join(os.environ["THUMB_RAW"], f"{prefix}_{name}.png"))
        shots[name] = np.asarray(image).astype(np.float32)
        print(prefix, name, flush=True)
    spread = np.maximum((shots["bw"] - shots["bb"]).mean(2), 1)
    alpha = np.clip(1 - (shots["fw"] - shots["fb"]).mean(2) / spread, 0, 1)
    if solid:
        alpha = np.maximum(alpha, np.clip((shots["bw"] - shots["fw"]).max(2) / 25, 0, 1))
    if flat:
        alpha = np.clip(1 - shots["ff"].mean(2) / np.maximum(shots["fbw"].mean(2), 1), 0, 1)
        body = np.asarray(Image.fromarray(((alpha > 0.5) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))).astype(np.float32) / 255
        added = np.clip(shots["fb"] - shots["bb"], 0, 255) * (1 - body[..., None])
        Image.fromarray(added.astype(np.uint8)).save(os.path.join(HERE, f"{prefix}_glow.png"))
    alpha[alpha < 0.012] = 0
    Image.fromarray((alpha * 255 + 0.5).astype(np.uint8)).save(os.path.join(HERE, f"{prefix}_alpha.png"))
    Image.fromarray(shots["fb"].astype(np.uint8)).save(os.path.join(HERE, f"{prefix}_colour.png"))
    return info


def main():
    step = sys.argv[1] if len(sys.argv) > 1 else ""
    e = Edit()
    if step == "clean":
        print(e.clean())
        return
    print(e.prep("Day"), flush=True)
    if step == "layout":
        info = run(e, titan=True, block=True, avatar=True, **TITAN_LIGHT)
        e.capture("layout").save(sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "_layout.png"))
        print(json.dumps(info), flush=True)
    elif step == "plate":
        info = run(e)
        e.capture("plate").save(os.path.join(HERE, "plate_titan.png"))
        print(json.dumps(info), flush=True)
    elif step == "titan":
        info = matte(e, "titan", "Titan", SET["titanAhead"] + 7, flat=True, sky=SKY, **TITAN_LIGHT)
        print(json.dumps(info), flush=True)
    elif step == "block":
        info = matte(e, "block", "Block", SET["titanAhead"] + 0.6, sky=SKY)
        with open(os.path.join(HERE, "block.json"), "w") as f:
            json.dump(info, f, indent=1)
        print(json.dumps(info), flush=True)
    elif step == "avatar":
        info = matte(e, "avatar", "Avatar", SET["avAhead"] + 4)
        with open(os.path.join(HERE, "avatar.json"), "w") as f:
            json.dump(info, f, indent=1)
        print(json.dumps(info), flush=True)
    else:
        raise SystemExit(__doc__)
    run(e)  # (the stage emptied again)


if __name__ == "__main__":
    main()
