"""Swing pose design: IK for the right arm, rules for the torso, head and stance. Prints Luau and metrics."""
import json, math, os, sys
import numpy as np
from scipy.optimize import minimize
from scipy.spatial.transform import Rotation

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(REPO, "tools"))
import swing_poses as S

S.STYLE = "CubicV2"
RIG = S.load_rig()
GRIPS = {
    "Pick": S.cframe([0, 0, 0] + list(Rotation.from_euler("XYZ", [0, 90, 0], degrees=True).as_matrix().flatten())),
    "Hammer": S.cframe([0, 0, 0] + list(Rotation.from_euler("XYZ", [0, 90, 0], degrees=True).as_matrix().flatten())),
    "Axe": S.cframe([0, 0, 0] + list(Rotation.from_euler("XYZ", [0, 90, 0], degrees=True).as_matrix().flatten())),
    "Sword": S.cframe([0, 0, 0] + list(Rotation.from_euler("XYZ", [50, 0, 0], degrees=True).as_matrix().flatten())),
    # (the spear held 0.25 studs further back along its shaft: SwingConfig's Spear grip)
    "Spear": S.cframe([0, -0.25, 0] + list(Rotation.from_euler("XYZ", [90, 0, 0], degrees=True).as_matrix().flatten())),
}
TIER = {"Pick": 1, "Hammer": 2, "Axe": 3, "Sword": 5, "Spear": 6}
ARM = ["RightUpperArm", "RightLowerArm", "RightHand"]


def tr_of(pose):
    return {p: S.pose_matrix(e) for p, e in pose.items()}


def world_of(pose):
    return S.solve(RIG, tr_of(pose))


def tool_frame(pose, family):
    w = world_of(pose)
    h = S.handle(RIG, w, GRIPS[family])
    return w, h


def tip_of(pose, family, tier=None):
    w, h = tool_frame(pose, family)
    tip, pts, _ = S.tool_points(tier or TIER[family])
    return S.apply(h, tip), h, w


def arm_from_q(q):
    return {"RightUpperArm": [q[0], q[1], q[2]], "RightLowerArm": [q[3], 0, 0], "RightHand": [q[4], q[5], q[6]]}


BOUNDS = [(-80, 215), (-90, 90), (-70, 130), (0, 150), (-85, 85), (-50, 50), (-45, 45)]


def solve_arm(base, family, tip=None, strike=None, handle=None, q0=None, reg=None, w_tip=40.0, w_dir=6.0, extra=None):
    """Right-arm angles placing the tool's tip at `tip` (and its striking side (-X) along `strike`, its handle (+Y) along
    `handle`), the rest of the body as in `base`."""
    q0 = np.array(q0 if q0 is not None else [90, 0, 0, 20, 0, 0, 0], dtype=float)
    reg = np.array(reg if reg is not None else [0.002, 0.004, 0.004, 0.003, 0.003, 0.01, 0.01])
    tip_local, _, _ = S.tool_points(TIER[family])

    def cost(q):
        pose = dict(base)
        pose.update(arm_from_q(q))
        w = S.solve(RIG, tr_of(pose))
        h = S.handle(RIG, w, GRIPS[family])
        c = 0.0
        if tip is not None:
            c += w_tip * np.sum((S.apply(h, tip_local) - tip) ** 2)
        if strike is not None:
            c += w_dir * (1 - (-h[:3, 0]) @ (strike / np.linalg.norm(strike)))
        if handle is not None:
            c += w_dir * (1 - h[:3, 1] @ (handle / np.linalg.norm(handle)))
        c += np.sum(reg * (q - q0) ** 2) * 0.01
        if extra:
            c += extra(pose, w, h)
        return c
    best = None
    for start in [q0, q0 + [10, 0, 0, 10, 0, 0, 0], q0 + [-10, 0, 0, -10, 0, 0, 0]]:
        r = minimize(cost, np.clip(start, [b[0] for b in BOUNDS], [b[1] for b in BOUNDS]), method="L-BFGS-B", bounds=BOUNDS)
        if best is None or r.fun < best.fun:
            best = r
    return [round(float(v), 1) for v in best.x], best.fun


def look_head(pose, target, share=1.0, limit=45):
    """The head's Transform so the face looks at `target` (share of the way), relative to the upper torso."""
    w = world_of(pose)
    neck = w["Head"][:3, 3]
    d = target - neck
    d = d / np.linalg.norm(d)
    yaw = math.degrees(math.atan2(-d[0], -d[2]))
    pitch = math.degrees(math.asin(np.clip(d[1], -1, 1)))
    ut = w["UpperTorso"][:3, :3]
    # desired world rotation of the head: yaw then pitch
    desired = Rotation.from_euler("YX", [yaw, pitch], degrees=True).as_matrix()
    rel = ut.T @ desired
    e = Rotation.from_matrix(rel).as_euler("XYZ", degrees=True) * share
    e = np.clip(e, -limit, limit)
    return [round(float(e[0]), 1), round(float(e[1]), 1), 0.0]


def bend_of(pose):
    return S.bend(world_of(pose))


def show(name, pose, family):
    tip, h, w = tip_of(pose, family)
    b, yaw = S.bend(w)
    print("  %-10s tip (%5.2f %5.2f %5.2f) fwd %.2f  bend %+5.1f yaw %+5.1f  strike(-X) %s handle %s" % (
        name, tip[0], tip[1], tip[2], -tip[2], b, yaw, np.round(-h[:3, 0], 2), np.round(h[:3, 1], 2)))


def fmt(v):
    v = round(v)
    return str(int(v))


def lua_pose(pose, keys):
    parts = []
    for k in keys:
        if k in pose:
            e = pose[k]
            parts.append("%s = { %s, %s, %s }" % (k, fmt(e[0]), fmt(e[1]), fmt(e[2])))
    return ", ".join(parts)


def evaluate(frames, family, top, hit, tier=None, step=0.005, verbose=True, name=""):
    """frames: [{Time, Ease, Poses}] (swing and stance poses together). Metrics as tools/swing_poses.py."""
    tier = tier or TIER[family]
    tip_local, pts, _ = S.tool_points(tier)
    grip = GRIPS[family]
    out = []
    t = 0.0
    length = frames[-1]["Time"]
    while t <= length + 1e-9:
        tr = S.transforms_at(frames, t, "CubicV2", force=True)
        w = S.solve(RIG, tr)
        h = S.handle(RIG, w, grip)
        out.append((t, w, h, S.apply(h, tip_local), tr))
        t += step
    def at(time):
        return min(out, key=lambda s: abs(s[0] - time))
    shoulder = lambda w: w["RightUpperArm"][:3, 3] + w["RightUpperArm"][:3, :3] @ np.array([0, 0.339, 0])
    s_top, s_hit = at(top), at(hit)
    travel, prev = 0.0, None
    for s in out:
        if top - 1e-9 <= s[0] <= hit + 1e-9:
            v = s[3] - shoulder(s[1])
            if prev is not None:
                travel += math.degrees(math.acos(np.clip(v @ prev / np.linalg.norm(v) / np.linalg.norm(prev), -1, 1)))
            prev = v
    fwd = -s_hit[3][2]
    allpts = lambda s: np.array([S.apply(s[2], p) for p in pts[::5]])
    deepest_before = max(-(allpts(s)[:, 2]).min() for s in out if s[0] < hit - 1e-9) if False else 0
    # the most forward any point of the tool gets before contact, against the tip at contact
    front_before = max((-allpts(s)[:, 2]).max() for s in out if s[0] < hit - 1e-9)
    front_hit = (-allpts(s_hit)[:, 2]).max()
    front_after = max((-allpts(s)[:, 2]).max() for s in out if s[0] > hit + 1e-9)
    bends = [S.bend(s[1])[0] for s in out]
    b_hit, yaw_hit = S.bend(s_hit[1])
    el = S.elbow_angle(s_hit[4])
    # the tip's velocity at contact (studs/s), from the frame just before
    before = at(hit - step)
    vel = (s_hit[3] - before[3]) / step
    # the torso clearance: the closest any tool point gets to the head and upper torso boxes
    sizes = RIG["sizes"]
    def box_gap(w, h):
        best = 9
        for part in ("Head", "UpperTorso"):
            c = w[part]
            for p in pts[::6]:
                q = S.inv(c) @ np.append(S.apply(h, p), 1)
                e = np.abs(q[:3]) - np.array(sizes[part]) / 2
                d = np.linalg.norm(np.maximum(e, 0)) + min(e.max(), 0)
                best = min(best, d)
        return best
    gap = min(box_gap(s[1], s[2]) for s in out[::3])
    face = front_hit
    res = dict(face=face, pen_before=front_before - face, pen_after=front_after - face, arc=travel, bend_min=min(bends), bend_max=max(bends), bend_hit=b_hit, yaw_hit=yaw_hit, elbow=el,
               fwd=fwd, tipy=s_hit[3][1], tipx=s_hit[3][0], front_before=front_before - fwd, front_hit=front_hit - fwd,
               front_after=front_after - fwd, vel=vel, gap=gap)
    if verbose:
        print("%-14s arc %4.0f  bend %+5.1f..%+5.1f (hit %+4.1f yaw %+5.1f)  elbow %4.1f  face %.2f (tip %.2f y %.2f x %+.2f)  "
              "past the face: before %+.2f after %+.2f  body gap %+.2f" % (
                  name, travel, res["bend_min"], res["bend_max"], b_hit, yaw_hit, el, face, fwd, res["tipy"], res["tipx"],
                  res["pen_before"], res["pen_after"], gap))
    return res, out


LEG_PARTS = {"Left": ["LeftUpperLeg", "LeftLowerLeg", "LeftFoot"], "Right": ["RightUpperLeg", "RightLowerLeg", "RightFoot"]}
# Roblox's default standing pose: the R15 idle (507766388, the Animate script's idle "Animation1"), its pelvis and legs
# averaged over its loop (time-weighted; fetched with KeyframeSequenceProvider on 2026-12-09). It holds the pelvis 0.085 to
# 0.101 studs low with the knees bent 27-33 degrees. The stances start and end on it, so a swing starts where the idle
# stands, and their pelvis is never above it: lowest at contact. (Its rarer look-around idle, 507766666, crouches deeper,
# to 0.17.)
IDLE = {
    "LowerTorso": [0, 0, 0, [0, -0.094, 0]],
    "LeftUpperLeg": [18.2, -1.7, -9.0],
    "LeftLowerLeg": [-32.7, 0, 0],
    "LeftFoot": [14.5, -1.2, 9.1],
    "RightUpperLeg": [24.9, 2.0, 8.0],
    "RightLowerLeg": [-27.0, 0, 0],
    "RightFoot": [2.1, 1.6, -8.1],
}
_REST_FEET = None
_STANCES = {}


def idle_pose():
    return {k: ([v[0], v[1], v[2], list(v[3])] if len(v) > 3 else list(v)) for k, v in IDLE.items()}


def rest_feet():
    """Where the idle plants the feet (world transforms, the root at the origin)."""
    global _REST_FEET
    if _REST_FEET is None:
        w = S.solve(RIG, tr_of(idle_pose()))
        _REST_FEET = {side: w[parts[2]].copy() for side, parts in LEG_PARTS.items()}
    return _REST_FEET


def stance_pose(yaw=0.0, drop=0.0, roll=0.0, pitch=0.0, shift=(0.0, 0.0)):
    """The stance layer: the pelvis (LowerTorso) as the idle holds it, then turned `yaw`, dropped `drop` studs further,
    rolled, pitched and shifted (x, z), and both legs solved so the feet stay planted flat where the idle plants them.
    No arguments: the idle's pose itself."""
    key = (round(yaw, 4), round(drop, 4), round(roll, 4), round(pitch, 4), round(shift[0], 4), round(shift[1], 4))
    if key == (0, 0, 0, 0, 0, 0):
        return idle_pose()
    if key in _STANCES:
        return {k: ([v[0], v[1], v[2], list(v[3])] if len(v) > 3 else list(v)) for k, v in _STANCES[key].items()}
    base = IDLE["LowerTorso"]
    pose = {"LowerTorso": [base[0] + pitch, base[1] + yaw, base[2] + roll,
                           [base[3][0] + shift[0], base[3][1] - drop, base[3][2] + shift[1]]]}
    feet = rest_feet()
    for side, (thigh, shin, foot) in LEG_PARTS.items():
        target = feet[side]

        def cost(q):
            p = dict(pose)
            p[thigh] = [q[0], q[1], q[2]]
            p[shin] = [q[3], 0, 0]
            p[foot] = [q[4], q[5], q[6]]
            w = S.solve(RIG, tr_of(p))
            f = w[foot]
            return 200 * np.sum((f[:3, 3] - target[:3, 3]) ** 2) + 5 * np.sum((f[:3, :3] - target[:3, :3]) ** 2) + 1e-4 * np.sum(q ** 2)
        q0 = np.array(IDLE[thigh] + [IDLE[shin][0]] + IDLE[foot], dtype=float)
        r = minimize(cost, q0, method="L-BFGS-B", bounds=[(-60, 60), (-60, 60), (-30, 30), (-90, 0), (-45, 45), (-45, 45), (-30, 30)])
        q = r.x
        pose[thigh] = [round(float(q[0]), 1), round(float(q[1]), 1), round(float(q[2]), 1)]
        pose[shin] = [round(float(q[3]), 1), 0, 0]
        pose[foot] = [round(float(q[4]), 1), round(float(q[5]), 1), round(float(q[6]), 1)]
    _STANCES[key] = pose
    return stance_pose(yaw, drop, roll, pitch, shift)


def merged(*poses):
    out = {}
    for p in poses:
        out.update(p)
    return out


def draw(out_path, rows, face=None, step=0.015, times=None, cell=150, scale=17):
    """rows: [(label, frames, family, top, hit)] -> stick figures side and front every `step` s."""
    from PIL import Image, ImageDraw
    data = []
    for label, frames, family, top, hit in rows:
        tip_local, pts, _ = S.tool_points(TIER[family])
        samples = []
        ts = times or [i * step for i in range(int(frames[-1]["Time"] / step + 1e-6) + 1)]
        for t in ts:
            tr = S.transforms_at(frames, t, "CubicV2", force=True)
            w = S.solve(RIG, tr)
            h = S.handle(RIG, w, GRIPS[family])
            samples.append((t, w, h, S.apply(h, tip_local)))
        data.append((label, samples, top, hit, pts, face if face is not None else None))
    cols = max(len(d[1]) for d in data)
    img = Image.new("RGB", (cols * cell + 130, len(data) * cell * 2), "white")
    dr = ImageDraw.Draw(img)
    for r, (label, samples, top, hit, pts, fc) in enumerate(data):
        for view in range(2):
            y0 = (r * 2 + view) * cell
            dr.text((4, y0 + 4), label + (" side" if view == 0 else " front"), fill="black")
            for c, (t, w, h, tip) in enumerate(samples):
                x0 = 130 + c * cell
                def proj(p):
                    if view == 0:
                        return (x0 + cell * 0.62 + p[2] * scale, y0 + cell - 6 - p[1] * scale)
                    return (x0 + cell * 0.5 + p[0] * scale, y0 + cell - 6 - p[1] * scale)
                if fc is not None and view == 0:
                    dr.line([proj([0, 0, -fc]), proj([0, 8, -fc])], fill=(120, 190, 255), width=2)
                for a, b in S.BONES:
                    dr.line([proj(w[a][:3, 3]), proj(w[b][:3, 3])], fill=(40, 40, 40), width=2)
                hd = proj(w["Head"][:3, 3])
                dr.ellipse([hd[0] - 7, hd[1] - 7, hd[0] + 7, hd[1] + 7], outline="black")
                for p in pts[::4]:
                    dr.point(proj(S.apply(h, p)), fill=(210, 120, 0))
                tp = proj(tip)
                dr.ellipse([tp[0] - 3, tp[1] - 3, tp[0] + 3, tp[1] + 3], fill="red")
                col = "red" if abs(t - hit) < 0.003 else ("blue" if abs(t - top) < 0.003 else "gray")
                dr.text((x0 + 4, y0 + 4), "%d" % round(t * 1000), fill=col)
    img.save(out_path)
