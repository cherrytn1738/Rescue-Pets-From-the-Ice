"""stage_reveal.py - the odds thumbnails' scene (STORE_PASS_REPORT.md, part B), captured natively at 1920x1080: the
game's own grand reveal of a Glacier Titan in its real variant look rising out of a Frozen Core block bursting apart.

    python store-assets/launch/thumb_parts/stage_reveal.py divine         # Divine Absolute Zero -> scene_divine.png
    python store-assets/launch/thumb_parts/stage_reveal.py celestial      # Royal Celestial -> scene_celestial.png
    python store-assets/launch/thumb_parts/stage_reveal.py divine --again # re-place the shards and camera only

Needs Studio's Device Simulator on hd_1080 at Actual Resolution (set in Edit before Play: then screen_capture returns
1920x1080, no upscaling) and a solo Play at your plot, Studio in front. Studio only; nothing is saved or rescued.
How it's staged (every piece is the game's own):
  1. Day look, block level 400 (the Frozen Core), the HUD hidden, any window closed.
  2. Debug "RevealReplay" (the creature, variant and title forced, the full reveal) with its clock pinned
     (StudioRevealAt) and stepped: through the build-up to the break, then to the rise and 1.3 s on (the Titan risen
     out of its pillar of light, the god rays, the aura ring). Its particles are frozen (TimeScale 0) and the whole
     GrandReveal folder copied; the reveal then ends (the camera comes back) and the copy stays.
  3. Out of the picture: the plot's dark tower (it stood at the right edge) and the name plates. The block's burst: the kit's own pre-cut pieces (ReplicatedStorage.IceTemplates.Kit IcePiece*, on the Frozen
     Core's atlas), ice chips and the Mythic burst's rainbow neon cubes (as IceBlockLook.Shatter makes them), frozen
     in the air round the Titan's feet, kept off its face and chest and out of the number's band and the hand's
     corner; a cyan light at the burst.
  4. A low camera on the Titan (every frame after the game's), your avatar and the next block hidden.
The Studio switches are removed at the end of a run that isn't --keep.
"""
import argparse, base64, io, json, os, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from run_specs import StudioMcp  # noqa: E402
from PIL import Image  # noqa: E402

SCENES = {
    # name: (variant, title, shard seed)
    "divine": ("AbsoluteZero", "Divine", 11),
    "celestial": ("Celestial", "Royal", 23),
}

SETUP = r'''
local RS = game:GetService("ReplicatedStorage")
local me = game.Players.LocalPlayer
local function dbg(action, args)
	task.wait(0.3)
	local r = RS.DebugRequest:InvokeServer("Run", { Action = action, Target = me.UserId, Args = args or {}, Confirmed = true })
	return r and r.message or "?"
end
dbg("SetDayLook", { Look = "Day" })
dbg("SetBlockLevel", { Level = 400 })
dbg("SendHome")
dbg("VideoHud", { Hud = "Hide" })
task.wait(2)
return "setup"
'''

REVEAL = r'''
local RS = game:GetService("ReplicatedStorage")
local me = game.Players.LocalPlayer
local RouletteRules = require(RS.RouletteRules)
local old = workspace:FindFirstChild("ThumbStage")
if old then old:Destroy() end
_G.thumbCam = nil
workspace:SetAttribute("StudioRevealAt", 0)
local r = RS.DebugRequest:InvokeServer("Run", { Action = "RevealReplay", Target = me.UserId,
	Args = { Creature = "SpiritWhale", Variant = "%VARIANT%", Title = "%TITLE%", Rung = "Real", Mode = "Full", Luck = "Off" }, Confirmed = true })
local msg = r and r.message or "?"
task.wait(0.8)
local number, word = string.match(msg, "the rules' 1 in ([%d,%.]+)%s*(%a*)%)$")
local scale = ({ trillion = 1e12, quadrillion = 1e15, quintillion = 1e18, sextillion = 1e21 })[word or ""] or 1
local oneIn = number and tonumber((string.gsub(number, ",", ""))) * scale
local line = RouletteRules.GrandTimeline("Mythic", RouletteRules.LadderTier(oneIn))
workspace:SetAttribute("StudioRevealAt", line.Break - 0.1)
task.wait(0.4)
workspace:SetAttribute("StudioRevealAt", line.Break + 0.03)
task.wait(0.12)
workspace:SetAttribute("StudioRevealAt", line.Reveal)
task.wait(0.06)
workspace:SetAttribute("StudioRevealAt", line.Reveal + 1.3)
task.wait(0.3)
local src = workspace.ClientEffects:FindFirstChild("GrandReveal")
if not src or not src:FindFirstChild("SpiritWhale") then
	workspace:SetAttribute("StudioRevealAt", nil)
	return "NO REVEAL: " .. msg
end
local stage = Instance.new("Folder")
stage.Name = "ThumbStage"
stage.Parent = workspace
local copy = src:Clone()
copy.Name = "RevealCopy"
for _, d in copy:GetDescendants() do
	if d:IsA("BasePart") then d.Anchored = true end
	if d:IsA("ParticleEmitter") then d.TimeScale = 0 end
end
copy.Parent = stage
-- my own giants following me: out of the picture
for _, c in workspace.ClientEffects:GetChildren() do
	if c.Name:match("^Pet_") then
		for _, d in c:GetDescendants() do
			if d:IsA("BasePart") then d.Transparency = 1
			elseif d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Beam") or d:IsA("Highlight") or d:IsA("BillboardGui") or d:IsA("Trail") then d.Enabled = false end
		end
	end
end
workspace:SetAttribute("StudioRevealAt", 60)
task.wait(1.5)
workspace:SetAttribute("StudioRevealAt", nil)
task.wait(0.5)
return msg
'''

SHARDS = r'''
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local IceLooks = require(RS.IceLooks)
local me = game.Players.LocalPlayer
local stage = workspace.ThumbStage
_G.thumbCam = { eye = Vector3.new(%EYE%), target = Vector3.new(%TARGET%), fov = %FOV% }
if not _G.thumbCamBound then
	_G.thumbCamBound = true
	RunService:BindToRenderStep("ThumbCam", Enum.RenderPriority.Last.Value + 50, function()
		local c = _G.thumbCam
		if not c then return end
		local cam = workspace.CurrentCamera
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt(c.eye, c.target)
		cam.FieldOfView = c.fov
		local char = me.Character
		if char then
			for _, d in char:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = 1 end
			end
		end
		local view = workspace:FindFirstChild("ClientIce") and workspace.ClientIce:FindFirstChild("IceView1")
		if view then
			for _, d in view:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Texture") then d.LocalTransparencyModifier = 1
				elseif d:IsA("Beam") or d:IsA("ParticleEmitter") or d:IsA("Highlight") or d:IsA("Light") or d:IsA("BillboardGui") then d.Enabled = false end
			end
		end
	end)
end
for _, c in stage:GetChildren() do
	if c.Name ~= "RevealCopy" then c:Destroy() end
end
-- the aura ring spreads 25 studs wide by now: smaller than the camera's distance, so the lens isn't inside it
local ring = stage.RevealCopy:FindFirstChild("AuraRing")
if ring then
	local radius = math.min(ring.Size.Y / 2, (_G.thumbCam.eye - Vector3.new(%TITAN%)).Magnitude * 0.55)
	ring.Size = Vector3.new(ring.Size.X, radius * 2, radius * 2)
end
local camCF = CFrame.lookAt(_G.thumbCam.eye, _G.thumbCam.target)
local tanH = math.tan(math.rad(_G.thumbCam.fov / 2))
local aspect = 1080 / 1920
local function screen(pos)
	local p = camCF:PointToObjectSpace(pos)
	if p.Z > -1 then return nil end
	return Vector2.new(0.5 + p.X / -p.Z / tanH * aspect / 2, 0.5 - p.Y / -p.Z / tanH / 2), -p.Z
end
local titanAt = Vector3.new(%TITAN%)
local titanDepth = (_G.thumbCam.eye - titanAt).Magnitude
local function covers(pos, radius)
	local s, depth = screen(pos)
	if not s then return true end
	local r = radius / depth / tanH / 2 -- (its half-size on screen, as a share of the height)
	if r > 0.11 then return true end -- (nothing huge in front of the lens)
	if s.X - r * aspect < 0.01 or s.X + r * aspect > 0.99 or s.Y - r < 0.2 or s.Y + r > 0.99 then return true end -- (in frame, under the number)
	if depth < titanDepth and s.X + r * aspect > 0.37 and s.X - r * aspect < 0.63 and s.Y + r > 0.27 and s.Y - r < 0.8 then return true end
	if s.X + r * aspect > 0.66 and s.Y + r > 0.52 then return true end -- (the hand's corner)
	return false
end
local kit = RS.IceTemplates.Kit
local atlas = IceLooks.Textures[IceLooks.LayerLooks[6].Atlas]
local scale = 20 / IceLooks.TemplateHeight
local rng = Random.new(%SEED%)
local templates = {}
for _, t in kit:GetChildren() do if t:IsA("BasePart") and t.Name:match("^IcePiece") then table.insert(templates, t) end end
local centre = Vector3.new(titanAt.X, 3.5, titanAt.Z + 3)
local placed = { slabs = 0, chips = 0, cubes = 0 }
local function put(part, kind, minR, maxR, minY, maxY, radius)
	for _ = 1, 60 do
		local a = rng:NextNumber(0, math.pi * 2)
		local rr = rng:NextNumber(minR, maxR)
		local pos = centre + Vector3.new(math.cos(a) * rr, rng:NextNumber(minY, maxY), math.sin(a) * rr)
		if not covers(pos, radius) then
			part.CFrame = CFrame.new(pos) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))
			part.Parent = stage
			placed[kind] += 1
			return
		end
	end
	part:Destroy()
end
for i = 1, 18 do
	local t = templates[(i - 1) % #templates + 1]
	local part = t:Clone()
	part.Size = t.Size * scale * (if i <= 6 then rng:NextNumber(0.3, 0.42) else rng:NextNumber(0.16, 0.28))
	part.Transparency = 0
	if part.TextureID ~= "" then part.TextureID = atlas end
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	put(part, "slabs", 8, 15, 1, 22, part.Size.Magnitude / 2)
end
for i = 1, 100 do
	local neon = i % 3 == 0
	local part = Instance.new("Part")
	part.Size = Vector3.one * (if neon then rng:NextNumber(0.35, 0.8) else rng:NextNumber(0.5, 1.5))
	part.Material = if neon then Enum.Material.Neon else Enum.Material.Ice
	part.Color = if neon then Color3.fromHSV(rng:NextNumber(), 0.6, 1) else Color3.fromRGB(150 + rng:NextInteger(0, 70), 220 + rng:NextInteger(0, 35), 255)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	put(part, if neon then "cubes" else "chips", 4, 16, 0.5, 27, part.Size.X)
end
-- off the picture's edge: the plot's dark tower (its station, storm, motes and lightning, which its scripts keep turning
-- back on, so they're removed from this Play session's client) and every name plate
for _, d in workspace:GetDescendants() do
	if d:IsA("BillboardGui") then
		d:Destroy()
	end
end
for _, d in me.PlayerGui:GetDescendants() do
	if d:IsA("BillboardGui") then d.Enabled = false end
end
for _, tower in workspace:GetDescendants() do
	if tower.Name == "SunMirrorTower" and tower:IsA("Model") then
		for _, e in tower:GetDescendants() do
			if e:IsA("BasePart") then
				e.Transparency = 1
			elseif e:IsA("ParticleEmitter") then
				e:Clear()
				e:Destroy()
			elseif e:IsA("Beam") or e:IsA("Light") or e:IsA("Trail") then
				e:Destroy()
			end
		end
	end
end
for _, tower in workspace:GetDescendants() do
	if tower.Name == "SunMirrorTower" and tower:IsA("Model") and tower:FindFirstChild("Root") then
		tower:PivotTo(CFrame.new(0, -600, 0)) -- (its lightning strikes from its Root: far below the world)
	end
end
local sky = workspace.Terrain:FindFirstChild("SkyBeamFrom")
if sky then sky:Destroy() end
local core = Instance.new("Part")
core.Name = "CoreLight"
core.Transparency, core.Anchored, core.CanCollide, core.CanQuery, core.CanTouch = 1, true, false, false, false
core.Size = Vector3.one
core.Position = centre + Vector3.new(0, 3, -3)
core.Parent = stage
local light = Instance.new("PointLight")
light.Color, light.Brightness, light.Range, light.Shadows = Color3.fromRGB(110, 235, 255), 4, 34, false
light.Parent = core
task.wait(0.5)
return string.format("slabs %d chips %d cubes %d", placed.slabs, placed.chips, placed.cubes)
'''

CLEAN = r'''
_G.thumbCam = nil
local stage = workspace:FindFirstChild("ThumbStage")
if stage then stage:Destroy() end
workspace:SetAttribute("StudioRevealAt", nil)
local cam = workspace.CurrentCamera
task.delay(0.1, function() cam.CameraType = Enum.CameraType.Custom cam.FieldOfView = 70 end)
local RS = game:GetService("ReplicatedStorage")
RS.DebugRequest:InvokeServer("Run", { Action = "VideoHud", Target = game.Players.LocalPlayer.UserId, Args = { Hud = "Show" }, Confirmed = true })
return "clean"
'''


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("scene", choices=list(SCENES))
    parser.add_argument("--again", action="store_true", help="the reveal is already staged: only the shards and camera")
    parser.add_argument("--eye", default="-7,4.2,137")
    parser.add_argument("--target", default="1,13.2,160")
    parser.add_argument("--fov", default="52")
    parser.add_argument("--seed", type=int, default=0)
    parser.add_argument("--keep", action="store_true", help="leave the stage up (no clean-up)")
    args = parser.parse_args()
    variant, title, seed = SCENES[args.scene]
    mcp = StudioMcp()
    studios = json.loads(mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
    sid = next(s["id"] for s in studios if s.get("mode") == "Play")

    def luau(code, wait=180):
        return str(mcp.call("execute_luau", {"code": code, "datamodel_type": "Client", "studio_id": sid}, wait)).strip('"')

    if not args.again:
        print(luau(SETUP), flush=True)
        mcp.call("user_keyboard_input", {"datamodel_type": "Client", "studio_id": sid, "actions": [
            {"action": "keyPress", "key_code": "ButtonB"}, {"action": "wait", "wait_time_ms": 800}]}, 60)  # (any window closed)
        print(luau(REVEAL.replace("%VARIANT%", variant).replace("%TITLE%", title)), flush=True)
    titan = luau('local m = workspace.ThumbStage.RevealCopy.SpiritWhale local p = m:GetPivot().Position return string.format("%.2f,%.2f,%.2f", p.X, p.Y, p.Z)')
    print("titan at", titan, flush=True)
    print(luau(SHARDS.replace("%EYE%", args.eye).replace("%TARGET%", args.target).replace("%FOV%", args.fov)
               .replace("%TITAN%", titan).replace("%SEED%", str(args.seed or seed))), flush=True)
    time.sleep(1)
    result = mcp.request("tools/call", {"name": "screen_capture", "arguments": {"capture_id": "scene_" + args.scene, "studio_id": sid}}, 120)
    png = next((base64.b64decode(i["data"]) for i in result.get("content", []) if i.get("type") == "image"), None)
    image = Image.open(io.BytesIO(png)).convert("RGB")
    out = os.path.join(HERE, f"scene_{args.scene}.png")
    image.save(out)
    print(out, image.size, flush=True)
    if image.size != (1920, 1080):
        print("NOT NATIVE 1920x1080: set the Device Simulator to hd_1080 at Actual Resolution", flush=True)
    if not args.keep:
        print(luau(CLEAN), flush=True)


if __name__ == "__main__":
    main()
