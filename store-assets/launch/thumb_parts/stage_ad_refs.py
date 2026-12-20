"""stage_ad_refs.py - reference renders for the ad thumbnails (AD_REFS.md): clean 1920x1080 Studio captures in Edit mode
(edit_stage.py: Device Simulator hd_1080 at Actual Resolution, the Day look, Studio in front), no UI and no avatar, the
pets on a plain snow plain high over the map (nothing of the world in the picture but the snow and the sky).

    python store-assets/launch/thumb_parts/stage_ad_refs.py [reindeer|kitsune|lineup ...]   # -> ad_ref_<name>.png
    python store-assets/launch/thumb_parts/edit_stage.py clean                                # puts everything back

Every pet is built as the game builds a pet that follows its owner (PetFollow's build: PetLooks.Build in
PetVariants.BuildLook(variant), then PetVariants.Apply: the variant's glow, light and particles, after a burst);
the Jingle Reindeer wears the game's own pet Santa hat (SantaHat.Wear, put on at the pet's own size, then scaled with it).
  reindeer, kitsune: one pet, front three-quarter, scaled until it fills SHARE of the picture's height, centred.
  lineup: one pet per rarity, small to big, all at their real in-game sizes (CreatureConfig.PetSize: one scale), in a
          row; the camera backs off until the row fits.
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from edit_stage import Edit  # noqa: E402

ORIGIN = (0.0, 420.0, 0.0)
TURN = 128  # the set turned so the Day sun comes from behind the camera, a little from its side (as stage_tiers.py)

SHOTS = {
    "reindeer": dict(mode="single", share=0.72, pets=[dict(creature="JingleReindeer", variant="Normal", hat=True, yaw=32)]),
    "kitsune": dict(mode="single", share=0.80, pets=[dict(creature="AuroraFox", variant="Aurora", yaw=-52)]),
    "lineup": dict(mode="lineup", pets=[
        dict(creature="PuffinPal", variant="Normal", yaw=28),          # Common
        dict(creature="SnowyOwlet", variant="Normal", yaw=28),         # Uncommon
        dict(creature="PolarBearCub", variant="Normal", yaw=28),       # Rare
        dict(creature="MiniYeti", variant="Normal", yaw=28),           # Epic
        dict(creature="FrostDragonHatchling", variant="Normal", yaw=28),  # Legendary (Frost Wyrm)
        dict(creature="SpiritWhale", variant="Normal", yaw=28),        # Mythic (Glacier Titan)
    ]),
}

LUAU = r'''
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local function fresh(inst) -- (Edit mode keeps a module's first require even after Rojo updates it: a fresh copy)
	local copy = inst:Clone()
	copy.Parent = game.ServerStorage
	local module = require(copy)
	copy:Destroy()
	return module
end
local PetLooks = require(RS.Pets.PetLooks)
local PetVariants = fresh(game.StarterPlayer.StarterPlayerScripts.PetVariants)
local SantaHat = fresh(game.StarterPlayer.StarterPlayerScripts.SantaHat)
local CreatureConfig = require(RS.CreatureConfig)
local P = HttpService:JSONDecode([==[%PARAMS%]==])
local stage = workspace.ThumbStage
for _, c in stage:GetChildren() do c:Destroy() end
local O = CFrame.new(P.origin[1], P.origin[2], P.origin[3]) * CFrame.Angles(0, math.rad(P.turn), 0)
local cam = workspace.CurrentCamera
cam.FieldOfView = 40
local VP = cam.ViewportSize

-- the snow plain: one big part to the horizon
local floor = Instance.new("Part")
floor.Name = "SnowPlain"
floor.Material = Enum.Material.Snow
floor.Color = Color3.fromRGB(242, 247, 255)
floor.Size = Vector3.new(2048, 2, 2048)
floor.CFrame = O * CFrame.new(0, -1, 0)
floor.Anchored, floor.CanCollide, floor.CanQuery, floor.CanTouch = true, false, false, false
floor.Parent = stage

local function setCamera(eyeLocal, targetLocal)
	local eye, target = (O * CFrame.new(eyeLocal)).Position, (O * CFrame.new(targetLocal)).Position
	cam.CFrame = CFrame.lookAt(eye, target)
	cam.Focus = CFrame.new(target)
end
local function span(models)
	local lo, hi = Vector2.new(1e9, 1e9), Vector2.new(-1e9, -1e9)
	for _, m in models do
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
					local v = cam:WorldToViewportPoint((p.CFrame * CFrame.new(p.Size.X / 2 * sx, p.Size.Y / 2 * sy, p.Size.Z / 2 * sz)).Position)
					lo = Vector2.new(math.min(lo.X, v.X), math.min(lo.Y, v.Y))
					hi = Vector2.new(math.max(hi.X, v.X), math.max(hi.Y, v.Y))
				end end end
			end
		end
	end
	return lo, hi
end
local function ground(m) -- its lowest point on the snow
	local cf, size = m:GetBoundingBox()
	m:PivotTo(m:GetPivot() + Vector3.new(0, O.Position.Y - (cf.Position.Y - size.Y / 2), 0))
end

local built = {}
for i, spec in P.pets do
	local at = O * CFrame.Angles(0, math.rad(spec.yaw), 0) -- (facing -Z: the camera)
	local pet = PetLooks.Build(spec.creature, at, PetVariants.BuildLook(spec.variant), { Strip = true, KeepTwin = PetVariants.KeepsTwin(spec.variant) })
	pet.Name = "Pet" .. i
	pet.Parent = stage
	if spec.hat then SantaHat.Wear(pet, spec.creature) end
	ground(pet)
	table.insert(built, { model = pet, spec = spec, scale0 = pet:GetScale(), size = CreatureConfig.PetSize(spec.creature) })
end

local eye0, target0 = Vector3.new(0, 10.4, -26.5), Vector3.new(0, 8.8, 0)
if P.mode == "single" then
	local b = built[1]
	setCamera(eye0, target0)
	for _ = 1, 4 do
		local lo, hi = span({ b.model })
		b.model:ScaleTo(b.model:GetScale() * (P.share * VP.Y / (hi.Y - lo.Y)))
		ground(b.model)
		lo, hi = span({ b.model })
		-- centred on screen: moved along the set's X by the pixel offset (studs a pixel at the target's distance)
		local perPx = 2 * (eye0 - target0).Magnitude * math.tan(math.rad(cam.FieldOfView / 2)) / VP.Y
		local dx = ((lo.X + hi.X) / 2 - VP.X / 2) * perPx
		local dy = ((lo.Y + hi.Y) / 2 - VP.Y * 0.52) * perPx
		b.model:PivotTo(b.model:GetPivot() + O:VectorToWorldSpace(Vector3.new(dx, 0, 0)))
		target0 = target0 + Vector3.new(0, -dy, 0)
		eye0 = eye0 + Vector3.new(0, -dy, 0)
		setCamera(eye0, target0)
	end
	b.size *= b.model:GetScale() / b.scale0
else
	-- a row along the set's X at the real sizes, small (left on screen) to big; gaps a share of the neighbours' widths
	local widths = {}
	for i, b in built do
		local _, size = b.model:GetBoundingBox()
		widths[i] = math.max(size.X, size.Z) * 0.8
	end
	local x = 0
	local xs = {}
	for i, w in widths do
		if i > 1 then x += widths[i - 1] / 2 + w / 2 + 0.6 end
		xs[i] = x
	end
	local mid = x / 2
	for i, b in built do
		-- (the camera looks along +Z from -Z; screen left is the set's +X: so the row runs from +X (small) to -X (big))
		b.model:PivotTo(b.model:GetPivot() + O:VectorToWorldSpace(Vector3.new(mid - xs[i], 0, 0)))
	end
	local models = {}
	for _, b in built do table.insert(models, b.model) end
	local dir = (eye0 - target0).Unit
	local tallest = 0
	for _, b in built do local _, s = b.model:GetBoundingBox() tallest = math.max(tallest, s.Y) end
	local target = Vector3.new(0, tallest * 0.42, 0)
	local dist = 60
	for _ = 1, 6 do
		setCamera(target + dir * dist, target)
		local lo, hi = span(models)
		local fit = math.max((hi.X - lo.X) / (VP.X * 0.9), (hi.Y - lo.Y) / (VP.Y * 0.8))
		local perPx = 2 * dist * math.tan(math.rad(cam.FieldOfView / 2)) / VP.Y
		local dx = ((lo.X + hi.X) / 2 - VP.X / 2) * perPx
		local dy = ((lo.Y + hi.Y) / 2 - VP.Y * 0.5) * perPx
		target = target + Vector3.new(-dx, -dy, 0)
		dist *= fit
	end
	setCamera(target + dir * dist, target)
end

-- the variant's look (glow, light, particles): a burst of its particles, then the capture
local list = {}
local handles = {}
for _, b in built do
	local h = PetVariants.Apply(b.model, b.spec.creature, b.spec.variant, b.size)
	if h then table.insert(handles, h) end
	for _, p in b.model:GetDescendants() do if p:IsA("MeshPart") then table.insert(list, p) end end
end
game:GetService("ContentProvider"):PreloadAsync(list)
for _, h in handles do
	for _, e in h.emitters or {} do e.Enabled = true e:Emit(P.emit) end
	if h.light then h.light.Enabled = true end
end
task.wait(P.settle)
-- (left running, not frozen: a sparkle frozen with TimeScale 0 drew as a long thin wire through the Kitsune in Edit mode)
-- (a still: every part anchored where it is and the joints dropped, so Studio draws no joint lines over the mesh pets)
for _, b in built do
	for _, d in b.model:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true end end
	for _, d in b.model:GetDescendants() do if d:IsA("JointInstance") or d:IsA("WeldConstraint") then d:Destroy() end end
end
game:GetService("Selection"):Set({})
task.wait(0.8)
local lo, hi = span((function() local t = {} for _, b in built do table.insert(t, b.model) end return t end)())
local sizes = {}
for _, b in built do table.insert(sizes, string.format("%s %.2f", b.spec.creature, b.size)) end
return HttpService:JSONEncode({ box = { lo.X, lo.Y, hi.X, hi.Y }, sizes = sizes, viewport = { VP.X, VP.Y } })
'''


def main():
    names = sys.argv[1:] or list(SHOTS)
    e = Edit()
    print(e.prep("Day"), flush=True)
    for name in names:
        params = dict(SHOTS[name], origin=ORIGIN, turn=TURN, emit=40, settle=3.0)
        raw = e.luau(LUAU.replace("%PARAMS%", json.dumps(params)))
        print(name, raw, flush=True)
        out = os.path.join(HERE, f"ad_ref_{name}.png")
        e.capture("ad_ref_" + name).save(out, optimize=True)
        print(out, flush=True)


if __name__ == "__main__":
    main()
