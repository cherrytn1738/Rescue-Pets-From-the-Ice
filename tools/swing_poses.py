"""swing_poses.py - the swing poses measured offline: forward kinematics on the avatar's rig, no Studio needed.

    python tools/swing_poses.py export              # SwingConfig's animations from Studio (Edit or Play) -> poses.json
    python tools/swing_poses.py export --apply JSON # ...with tunables tried on first ({"Finisher.Arc.Spear": 1.1})
    python tools/swing_poses.py validate            # the kinematics against tool_reach's recorded poses
    python tools/swing_poses.py report [NAME ...]   # per swing: timing, arc, torso, elbow, tip at contact, the end
    python tools/swing_poses.py sheet OUT.png NAME ...   # stick figures, side and front, every 15 ms

Files (store-assets/visual-review/swings/):
  rig.json     the avatar's joints (C0/C1 of every R15 joint), part sizes and the tool grip's weld, exported from a
               Play (the developer's avatar, scale 1)
  poses.json   SwingConfig's animations (SwingConfig.R15), each family's grip, timing and variants, from `export`

The kinematics: Part1 = Part0 * C0 * Transform * C1:Inverse(), the Transform a pose's CFrame (Roblox's
CFrame.Angles(x, y, z) = Rx * Ry * Rz, degrees in SwingConfig); between keyframes Roblox's PoseEasingStyle.Cubic
with the earlier keyframe's direction; the held tool's Handle = RightHand * RightGrip.C0 * Grip:Inverse(). The
tools' real points (store-assets/tools/Tools_points.json, less the Grip attachment) go on the Handle.

Measures (the character's own frame: X right, Y up, -Z forward; the root on the ground at the origin):
  arc     the tool tip's turn round the right shoulder from the top of the wind-up to the contact
  torso   the waist-to-neck line's bend from upright in the forward plane (+ forward, - back), its turn (yaw)
  elbow   the right elbow's bend at the contact
  tip     at the contact: the tip's forward distance from the root (the strike distance on a flat face), its height,
          its sideways offset; and whether any earlier frame went further forward (through the ice before contact)
  end     the last keyframe against the hold
"""
import json, math, os, sys

import numpy as np
from scipy.spatial.transform import Rotation, Slerp

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
DIR = os.path.join(REPO, "store-assets", "visual-review", "swings")
TOOLS = os.path.join(REPO, "store-assets", "tools")

PARENTS = {
    "LowerTorso": "HumanoidRootPart", "UpperTorso": "LowerTorso", "Head": "UpperTorso",
    "RightUpperArm": "UpperTorso", "RightLowerArm": "RightUpperArm", "RightHand": "RightLowerArm",
    "LeftUpperArm": "UpperTorso", "LeftLowerArm": "LeftUpperArm", "LeftHand": "LeftLowerArm",
    "RightUpperLeg": "LowerTorso", "RightLowerLeg": "RightUpperLeg", "RightFoot": "RightLowerLeg",
    "LeftUpperLeg": "LowerTorso", "LeftLowerLeg": "LeftUpperLeg", "LeftFoot": "LeftLowerLeg",
}
ORDER = list(PARENTS)  # (every part after its parent)
STYLE = "Cubic"  # the animations' PoseEasingStyle (export reads SwingConfig.EasingStyle)


def cframe(c):
    m = np.eye(4)
    m[:3, 3] = c[:3]
    m[:3, :3] = np.array(c[3:12], dtype=float).reshape(3, 3)
    return m


def inv(m):
    out = np.eye(4)
    out[:3, :3] = m[:3, :3].T
    out[:3, 3] = -m[:3, :3].T @ m[:3, 3]
    return out


def angles(x, y, z):
    """CFrame.Angles(rad(x), rad(y), rad(z)): Rx * Ry * Rz."""
    return Rotation.from_euler("XYZ", [x, y, z], degrees=True).as_matrix()


def pose_matrix(entry):
    m = np.eye(4)
    m[:3, :3] = angles(entry[0], entry[1], entry[2])
    move = entry[3] if len(entry) > 3 and entry[3] else None
    if move:
        m[:3, 3] = move
    return m


def load_rig(path=None):
    rig = json.load(open(path or os.path.join(DIR, "rig.json"), encoding="utf-8"))
    joints = {part: (j["Part0"], cframe(j["C0"]), cframe(j["C1"])) for part, j in rig["Joints"].items()}
    return {"joints": joints, "sizes": rig["Sizes"], "hip": rig["HipHeight"], "grip_c0": cframe(rig["Grip"]["C0"])}


def load_poses(path=None):
    global STYLE
    data = json.load(open(path or os.path.join(DIR, "poses.json"), encoding="utf-8"))
    STYLE = data.get("EasingStyle", "Cubic")
    return data


# Interpolation ------------------------------------------------------------------------------------------------------

def ease(alpha, direction, style="Cubic"):
    """Roblox's PoseEasingStyle: legacy Cubic has its directions swapped (its "In" eases out); CubicV2 is right."""
    if style == "Linear":
        return alpha
    if style == "Cubic":
        direction = "Out" if direction == "In" else "In"
    if direction == "In":
        return alpha ** 3
    if direction == "InOut":
        return 4 * alpha ** 3 if alpha < 0.5 else 1 - (2 - 2 * alpha) ** 3 / 2
    return 1 - (1 - alpha) ** 3


def frame_entry(frame, part):
    entry = frame["Poses"].get(part)
    if entry is None:
        return None
    return entry


def transforms_at(frames, t, style=None, force=False):
    """Every animated part's Transform at time t (seconds into the animation)."""
    if t <= frames[0]["Time"]:
        a, b, alpha = frames[0], frames[0], 0.0
    elif t >= frames[-1]["Time"]:
        a, b, alpha = frames[-1], frames[-1], 0.0
    else:
        i = max(k for k in range(len(frames)) if frames[k]["Time"] <= t)
        a, b = frames[i], frames[i + 1]
        alpha = (t - a["Time"]) / (b["Time"] - a["Time"])
    out = {}
    parts = set(a["Poses"]) | set(b["Poses"])
    for part in parts:
        ea, eb = a["Poses"].get(part), b["Poses"].get(part)
        if ea is None or eb is None:
            out[part] = pose_matrix(ea or eb)
            continue
        k = ease(alpha, a.get("Ease", "Out"), style if force else (a.get("Style") or style or STYLE))
        ma, mb = pose_matrix(ea), pose_matrix(eb)
        rot = Slerp([0, 1], Rotation.from_matrix([ma[:3, :3], mb[:3, :3]]))(k).as_matrix()
        m = np.eye(4)
        m[:3, :3] = rot
        m[:3, 3] = ma[:3, 3] + (mb[:3, 3] - ma[:3, 3]) * k
        out[part] = m
    return out


def solve(rig, transforms, root=None):
    """World CFrames of every part (the root on the ground at the origin, facing -Z, unless given)."""
    if root is None:
        root = np.eye(4)
        root[1, 3] = rig["hip"] + rig["sizes"]["HumanoidRootPart"][1] / 2
    world = {"HumanoidRootPart": root}
    for part in ORDER:
        p0, c0, c1 = rig["joints"][part]
        world[part] = world[p0] @ c0 @ transforms.get(part, np.eye(4)) @ inv(c1)
    return world


def handle(rig, world, grip):
    return world["RightHand"] @ rig["grip_c0"] @ inv(grip)


def grip_matrix(spec):
    """A family's Grip from poses.json: CFrame components."""
    return cframe(spec)


# Tools ----------------------------------------------------------------------------------------------------------------

_TOOL_CACHE = {}


def tool_points(tier):
    if tier not in _TOOL_CACHE:
        points = json.load(open(os.path.join(TOOLS, "Tools_points.json"), encoding="utf-8"))
        manifest = {t["tier"]: t for t in json.load(open(os.path.join(TOOLS, "Tools_manifest.json"), encoding="utf-8"))["tools"]}
        grip = np.array(manifest[tier]["attachments"]["Grip"]["position"])
        tip = np.array(manifest[tier]["attachments"]["Tip"]["position"]) - grip
        pts = np.array(points[str(tier)]) - grip
        _TOOL_CACHE[tier] = (tip, pts, manifest[tier])
    return _TOOL_CACHE[tier]


def apply(m, p):
    return m[:3, :3] @ np.asarray(p) + m[:3, 3]


# Validation against tool_reach's recorded poses -------------------------------------------------------------------------

def validate():
    # (the tool's RightGrip weld sits on the hand's RightGripAttachment, rig.json's "Grip": PickService puts it there.
    # Animations made before 2026-12-09 used legacy Cubic.)
    rig = load_rig()
    data = load_poses()
    recs = json.load(open(os.path.join(TOOLS, "views", "reach_poses.json"), encoding="utf-8"))
    worst = {}
    for style in ("Cubic", "CubicV2", "Linear"):
        errs = []
        for rec in recs:
            frames = data["Animations"].get(rec["Variant"])
            if not frames:
                continue
            fam = data["VariantFamily"][rec["Variant"].replace("Heavy", "")]
            grip = grip_matrix(data["Families"][fam]["Grip"])
            for i, f in enumerate(rec["Frames"]):
                t = i * 0.03
                tr = transforms_at(frames, t, style, force=True)
                ut = cframe(f["Body"][0])
                lt = cframe(f["Body"][1])
                # the upper torso from the recorded lower torso (the waist), the handle from the recorded upper torso
                p0, c0, c1 = rig["joints"]["UpperTorso"]
                ut_fk = lt @ c0 @ tr.get("UpperTorso", np.eye(4)) @ inv(c1)
                w = {"UpperTorso": ut}
                for part in ("RightUpperArm", "RightLowerArm", "RightHand"):
                    p0, c0, c1 = rig["joints"][part]
                    w[part] = w[p0] @ c0 @ tr.get(part, np.eye(4)) @ inv(c1)
                h = handle(rig, w, grip)
                hr = cframe(f["Handle"])
                errs.append((np.linalg.norm(h[:3, 3] - hr[:3, 3]), np.linalg.norm(ut_fk[:3, 3] - ut[:3, 3]),
                             np.abs(h[:3, :3] - hr[:3, :3]).max(), rec["Variant"], t))
        e = np.array([x[:3] for x in errs])
        worst[style] = e.max(axis=0)
        print("%-8s handle position: mean %.4f max %.4f   waist: max %.4f   handle rotation: max %.4f  (%d frames)" % (
            style, e[:, 0].mean(), e[:, 0].max(), e[:, 1].max(), e[:, 2].max(), len(e)))
        bad = sorted(errs, key=lambda x: -x[0])[:3]
        for b in bad:
            print("   worst: %s at %.2f s: %.3f studs" % (b[3], b[4], b[0]))


# Measures -------------------------------------------------------------------------------------------------------------

def bend(world):
    """The torso's forward bend (degrees, + forward) and turn (yaw, + left), waist to neck, in the root's frame."""
    ut = world["UpperTorso"]
    up = ut[:3, :3] @ np.array([0, 1, 0])
    forward_bend = math.degrees(math.atan2(-up[2], up[1]))
    fwd = ut[:3, :3] @ np.array([0, 0, -1])
    yaw = math.degrees(math.atan2(-fwd[0], -fwd[2]))
    return forward_bend, yaw


def elbow_angle(transforms):
    m = transforms.get("RightLowerArm")
    if m is None:
        return 0.0
    return math.degrees(Rotation.from_matrix(m[:3, :3]).magnitude())


def swing_samples(rig, frames, grip, tier, step=0.005):
    tip, pts, _ = tool_points(tier)
    length = frames[-1]["Time"]
    out = []
    t = 0.0
    while t <= length + 1e-9:
        tr = transforms_at(frames, t)
        w = solve(rig, tr)
        h = handle(rig, w, grip)
        out.append({"t": t, "tr": tr, "w": w, "h": h, "tip": apply(h, tip)})
        t += step
    return out


def report(names=None, tier_for=None):
    rig = load_rig()
    data = load_poses()
    tier_for = tier_for or {"Pick": 1, "Hammer": 3, "Axe": 8, "Sword": 5, "Spear": 6}
    names = names or [v for f in data["Order"] for v in data["Families"][f]["Variants"]]
    print("%-18s %5s %5s %5s | %6s %6s %6s %6s | %5s %5s | %6s %5s %5s %5s | %s" % (
        "swing", "top", "hit", "end", "arc", "bendWU", "bendHit", "yawHit", "elbow", "wrist", "fwd", "high", "side", "past", "end=hold"))
    for name in names:
        frames = data["Animations"][name]
        fam = data["VariantFamily"][name.replace("Heavy", "")]
        famd = data["Families"][fam]
        grip = grip_matrix(famd["Grip"])
        heavy = name.endswith("Heavy")
        top, hit = (famd["HeavyWindUpEnd"], famd["HeavyImpactAt"]) if heavy else (famd["WindUpEnd"], famd["ImpactAt"])
        samples = swing_samples(rig, frames, grip, tier_for.get(fam, 1) if not heavy else 18)
        shoulder = lambda s: s["w"]["RightUpperArm"][:3, 3] + s["w"]["RightUpperArm"][:3, :3] @ np.array([0, 0.5, 0])
        at = lambda time: min(samples, key=lambda s: abs(s["t"] - time))
        s_top, s_hit = at(top), at(hit)
        v1 = s_top["tip"] - shoulder(s_top)
        v2 = s_hit["tip"] - shoulder(s_hit)
        arc = math.degrees(math.acos(np.clip(v1 @ v2 / np.linalg.norm(v1) / np.linalg.norm(v2), -1, 1)))
        # the arc travelled (sum of the small turns), which can exceed the straight angle
        travel = 0.0
        prev = None
        for s in samples:
            if top - 1e-9 <= s["t"] <= hit + 1e-9:
                v = s["tip"] - shoulder(s)
                if prev is not None:
                    travel += math.degrees(math.acos(np.clip(v @ prev / np.linalg.norm(v) / np.linalg.norm(prev), -1, 1)))
                prev = v
        bends = [bend(s["w"])[0] for s in samples]
        bend_wu = min(bends[: samples.index(s_hit) + 1])
        bend_hit, yaw_hit = bend(s_hit["w"])
        fwd = -s_hit["tip"][2]
        past = max(-s["tip"][2] for s in samples if s["t"] < hit - 1e-9) - fwd
        after = max(-s["tip"][2] for s in samples if s["t"] > hit + 1e-9) - fwd
        hold, last = frames[0]["Poses"], frames[-1]["Poses"]
        same = all(hold.get(p) == last.get(p) for p in set(hold) | set(last))
        wrist = s_hit["tr"].get("RightHand")
        wrist = math.degrees(Rotation.from_matrix(wrist[:3, :3]).magnitude()) if wrist is not None else 0
        print("%-18s %5.0f %5.0f %5.0f | %6.0f %6.1f %6.1f %6.1f | %5.1f %5.0f | %6.2f %5.2f %5.2f %+5.2f %+5.2f | %s" % (
            name, top * 1000, hit * 1000, frames[-1]["Time"] * 1000, travel, bend_wu, bend_hit, yaw_hit,
            elbow_angle(s_hit["tr"]), wrist, fwd, s_hit["tip"][1], s_hit["tip"][0], past, after, "yes" if same else "NO"))


# Pictures -------------------------------------------------------------------------------------------------------------

BONES = [("LowerTorso", "UpperTorso"), ("UpperTorso", "Head"), ("UpperTorso", "RightUpperArm"), ("RightUpperArm", "RightLowerArm"),
         ("RightLowerArm", "RightHand"), ("UpperTorso", "LeftUpperArm"), ("LeftUpperArm", "LeftLowerArm"), ("LeftLowerArm", "LeftHand"),
         ("LowerTorso", "RightUpperLeg"), ("RightUpperLeg", "RightLowerLeg"), ("RightLowerLeg", "RightFoot"),
         ("LowerTorso", "LeftUpperLeg"), ("LeftUpperLeg", "LeftLowerLeg"), ("LeftLowerLeg", "LeftFoot")]


def sheet(out, names, tier_for=None, step=0.015, face=None):
    from PIL import Image, ImageDraw
    rig = load_rig()
    data = load_poses()
    tier_for = tier_for or {"Pick": 1, "Hammer": 3, "Axe": 8, "Sword": 5, "Spear": 6}
    cell, scale = 150, 17
    rows = []
    for name in names:
        frames = data["Animations"][name]
        fam = data["VariantFamily"][name.replace("Heavy", "")]
        famd = data["Families"][fam]
        heavy = name.endswith("Heavy")
        hit = famd["HeavyImpactAt"] if heavy else famd["ImpactAt"]
        top = famd["HeavyWindUpEnd"] if heavy else famd["WindUpEnd"]
        samples = swing_samples(rig, frames, grip_matrix(famd["Grip"]), tier_for.get(fam, 1) if not heavy else 18, step)
        rows.append((name, samples, top, hit, tier_for.get(fam, 1) if not heavy else 18))
    cols = max(len(r[1]) for r in rows)
    img = Image.new("RGB", (cols * cell + 120, len(rows) * cell * 2), "white")
    d = ImageDraw.Draw(img)
    for r, (name, samples, top, hit, tier) in enumerate(rows):
        _, pts, _ = tool_points(tier)
        for view in range(2):  # 0: side (forward to the left), 1: front
            y0 = (r * 2 + view) * cell
            d.text((4, y0 + 4), name + (" side" if view == 0 else " front"), fill="black")
            for c, s in enumerate(samples):
                x0 = 120 + c * cell
                def proj(p):
                    if view == 0:
                        return (x0 + cell * 0.55 + p[2] * scale, y0 + cell - 8 - p[1] * scale)
                    return (x0 + cell * 0.5 + p[0] * scale, y0 + cell - 8 - p[1] * scale)
                if face is not None and view == 0:
                    d.line([proj([0, 0, -face]), proj([0, 8, -face])], fill=(120, 190, 255), width=2)
                for a, b in BONES:
                    d.line([proj(s["w"][a][:3, 3]), proj(s["w"][b][:3, 3])], fill=(40, 40, 40), width=2)
                head = proj(s["w"]["Head"][:3, 3])
                d.ellipse([head[0] - 6, head[1] - 6, head[0] + 6, head[1] + 6], outline="black")
                tp = [proj(apply(s["h"], p)) for p in pts[::4]]
                for p in tp:
                    d.point(p, fill=(200, 120, 0))
                tip = proj(s["tip"])
                d.ellipse([tip[0] - 3, tip[1] - 3, tip[0] + 3, tip[1] + 3], fill="red")
                colour = "red" if abs(s["t"] - hit) < step / 2 else ("blue" if abs(s["t"] - top) < step / 2 else "gray")
                d.text((x0 + 4, y0 + 4), "%d" % round(s["t"] * 1000), fill=colour)
    img.save(out)
    print(out)


# Export from Studio ---------------------------------------------------------------------------------------------------

EXPORT = r'''
local PART, PARTS = __PART__, __PARTS__ -- (the animations in turns: MCP cuts a long answer off)
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local fresh = Instance.new("Folder")
for _, name in { "SwingTuning", "SwingConfig" } do
	RS[name]:Clone().Parent = fresh
end
local SwingConfig = require(fresh.SwingConfig)
fresh:Destroy()
local apply = HttpService:JSONDecode([==[__APPLY__]==]) -- (export --apply JSON: tunables tried on, never saved)
if next(apply) then
	SwingConfig.Apply(apply)
end
local out = { Animations = {}, Families = {}, Order = SwingConfig.FamilyOrder, VariantFamily = {},
	EasingStyle = SwingConfig.EasingStyle or "Cubic" }
local names = {}
for name in SwingConfig.R15 do
	table.insert(names, name)
end
table.sort(names)
for index, name in names do
	if index % PARTS ~= PART % PARTS then
		continue
	end
	local frames = SwingConfig.R15[name]
	local list = {}
	for _, frame in frames do
		local poses = {}
		for part, e in frame.Poses do
			poses[part] = { e[1], e[2], e[3], e.Move or false }
		end
		table.insert(list, { Time = frame.Time, Ease = frame.Ease, Style = frame.Style, Poses = poses, Markers = frame.Markers })
	end
	out.Animations[name] = list
end
for name, family in SwingConfig.Families do
	local info = { Grip = { family.Grip:GetComponents() }, Variants = family.Variants, WindUpEnd = family.WindUpEnd,
		ImpactAt = family.ImpactAt, Length = family.Length, Dip = family.Dip or family.Stance, Hold = family.Hold }
	if family.Heavy then
		info.HeavyWindUpEnd, info.HeavyImpactAt, info.HeavyLength = family.Heavy.WindUpEnd, family.Heavy.ImpactAt, family.Heavy.Length
	end
	if family.Finisher then
		local f = family.Finisher
		info.Finisher = { Name = f.Name, Variant = f.Variant, WindUpEnd = f.WindUpEnd, ImpactAt = f.ImpactAt, Length = f.Length }
	end
	out.Families[name] = info
	for _, v in family.Variants do
		out.VariantFamily[v] = name
	end
end
return HttpService:JSONEncode(out)
'''


def export(apply=None):
    sys.path.insert(0, HERE)
    from run_specs import StudioMcp
    mcp = StudioMcp()
    studios = json.loads(mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
    if not studios:
        sys.exit("No Studio found.")
    s = studios[0]
    model = "Edit" if s.get("mode") == "Edit" else "Client"
    parts = 3
    data = None
    for part in range(parts):
        code = EXPORT.replace("__PART__", str(part)).replace("__PARTS__", str(parts)).replace("__APPLY__", apply or "{}")
        text = mcp.call("execute_luau", {"code": code, "datamodel_type": model, "studio_id": s["id"]}, 120)
        piece = json.loads(text[text.find("{"):text.rfind("}") + 1])
        if data is None:
            data = piece
        else:
            data["Animations"].update(piece["Animations"])
    for frames in data["Animations"].values():
        for f in frames:
            for part, e in f["Poses"].items():
                if e[3] is False:
                    e[3] = None
    json.dump(data, open(os.path.join(DIR, "poses.json"), "w", encoding="utf-8"), separators=(",", ":"))
    print("%d animations -> %s" % (len(data["Animations"]), os.path.join(DIR, "poses.json")))


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "report"
    if cmd == "export":
        export(sys.argv[3] if len(sys.argv) > 3 and sys.argv[2] == "--apply" else None)
    elif cmd == "validate":
        validate()
    elif cmd == "report":
        report(sys.argv[2:] or None)
    elif cmd == "sheet":
        sheet(sys.argv[2], sys.argv[3:])
    else:
        sys.exit(__doc__)
