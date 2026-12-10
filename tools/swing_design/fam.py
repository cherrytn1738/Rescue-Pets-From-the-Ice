"""A family's swings from a spec: hold, each variant's top and contact (IK onto the ice), rebound, stance."""
from design import *


def hold_pose(spec):
    h = spec["hold"]
    p = {"UpperTorso": h.get("torso", [0, 0, 0]), "Head": h.get("head", [0, 0, 0]),
         "LeftUpperArm": h["left"][0], "LeftLowerArm": h["left"][1]}
    p.update(arm_from_q(h["arm"]))
    return p


def front_offset(pose, F):
    """How far the tool's frontmost point is ahead of its Tip."""
    tip, h, w = tip_of(pose, F)
    _, pts, _ = S.tool_points(TIER[F])
    return max(-S.apply(h, p)[2] for p in pts) - (-tip[2])


def planted(st):
    """A stance key without its weight shift: the pose the arm's contact is solved on (the shift then carries the whole
    body, the tool with it, further in: extra reach on top of the strike distance, never undone by the arm)."""
    return {k: val for k, val in st.items() if k != "shift"}


def weight_shift(spec, v):
    """How far the contact's weight shift carries the body towards the ice (studs; 0: none)."""
    return -v.get("stance", spec.get("stance"))["hit"].get("shift", (0.0, 0.0))[1]


def contact_pose(spec, v):
    F = spec["F"]
    D = spec["D"]
    p, f = contact_pose_at(spec, v, D)
    stance = stance_pose(**planted(v.get("stance", spec.get("stance"))["hit"]))
    for _ in range(2):  # (the frontmost point, not the Tip, on the face)
        D = spec["D"] - front_offset(merged(stance, p), F)
        p, f = contact_pose_at(spec, v, D)
    return p, f


STANCE_PARTS = ("LowerTorso",) + tuple(LEG_PARTS["Left"]) + tuple(LEG_PARTS["Right"])


def contact_pose_at(spec, v, D):
    """The contact pose, solved with the contact's stance (the pelvis as it stands then: the idle's crouch, dropped and
    rolled), so the tool lands where it should while standing; the stance's parts are left out of the swing's pose."""
    F = spec["F"]
    target = np.array([v["x"], v.get("y", spec["Y"]), -D])
    stance = stance_pose(**planted(v.get("stance", spec.get("stance"))["hit"]))
    base = merged(stance, {"UpperTorso": v["hit_torso"], "LeftUpperArm": v["hit_left"][0], "LeftLowerArm": v["hit_left"][1], "Head": [0, 0, 0]})
    q, f = solve_arm(base, F, tip=target, strike=np.array(v["strike"]) if v.get("strike") else None,
                     handle=np.array(v["handle"]) if v.get("handle") else None,
                     q0=v["hit_q0"], reg=v.get("reg", [0.003, 0.01, 0.01, 0.05, 0.01, 0.02, 0.02]))
    p = dict(base)
    p.update(arm_from_q(q))
    p["Head"] = look_head(p, target, 0.75)
    return {k: val for k, val in p.items() if k not in STANCE_PARTS}, f


def shifted(pose, deltas):
    p = {k: list(v) for k, v in pose.items()}
    for part, d in deltas.items():
        p[part] = [p[part][i] + d[i] for i in range(3)]
    return p


def top_pose(spec, v):
    p = {"UpperTorso": v["top_torso"], "LeftUpperArm": v["top_left"][0], "LeftLowerArm": v["top_left"][1], "Head": [0, 0, 0]}
    if v.get("top_ik") and not v.get("top_arm"):
        ik = v["top_ik"]
        base = merged(stance_pose(**v.get("stance", spec.get("stance"))["top"]), p)
        hand_t = np.array(ik["hand"])
        extra = lambda pose, w, h: 40 * np.sum((w["RightHand"][:3, 3] - hand_t) ** 2)
        q, f = solve_arm(base, spec["F"], handle=np.array(ik["handle"]) if ik.get("handle") else None,
                         strike=np.array(ik["strike"]) if ik.get("strike") else None, q0=ik["q0"],
                         reg=[0.01, 0.01, 0.01, 0.02, 0.02, 0.02, 0.02], extra=extra)
        v["top_arm"] = q
        print("   top IK", q, round(f, 3))
    p.update(arm_from_q(v["top_arm"]))
    p["Head"] = look_head(p, np.array([v["x"], v.get("y", spec["Y"]), -spec["D"]]), 0.6)
    return p


def build(spec):
    T = spec["T"]
    H = hold_pose(spec)
    out = {"Hold": H}
    for name, v in spec["variants"].items():
        top = top_pose(spec, v)
        hit, err = contact_pose(spec, v)
        reb = shifted(hit, v["reb"])
        frames = [{"Time": 0, "Ease": "Out", "Poses": H, "Phase": "Hold"}]
        if T.get("hang"):
            frames.append({"Time": T["top"] - T["hang"], "Ease": "Out", "Poses": top, "Phase": "Top"})
            frames.append({"Time": T["top"], "Ease": "In", "Poses": shifted(top, v.get("hang", {})), "Phase": "Hang"})
        else:
            frames.append({"Time": T["top"], "Ease": "In", "Poses": top, "Phase": "Top"})
        frames += [
            {"Time": T["hit"], "Ease": "Out", "Poses": hit, "Phase": "Contact"},
            {"Time": T["reb"], "Ease": "InOut", "Poses": reb, "Phase": "Rebound"},
            {"Time": T["end"], "Ease": "Out", "Poses": H, "Phase": "End"},
        ]
        out[name] = frames
        out[name + "_err"] = err
        out[name + "Stance"] = stance_frames(spec, v.get("stance", spec.get("stance")))
    return out


def stance_frames(spec, st):
    T = spec["T"]
    rest = stance_pose()
    sframes = [{"Time": 0, "Ease": "Out", "Poses": rest, "Phase": "Hold"}]
    if T.get("hang"):
        sframes.append({"Time": T["top"] - T["hang"], "Ease": "Out", "Poses": stance_pose(**st["top"]), "Phase": "Top"})
        sframes.append({"Time": T["top"], "Ease": "In", "Poses": stance_pose(**st["top"]), "Phase": "Hang"})
    else:
        sframes.append({"Time": T["top"], "Ease": "In", "Poses": stance_pose(**st["top"]), "Phase": "Top"})
    sframes += [
        {"Time": T["hit"], "Ease": "Out", "Poses": stance_pose(**st["hit"]), "Phase": "Contact"},
        {"Time": T["reb"], "Ease": "InOut", "Poses": stance_pose(**st["reb"]), "Phase": "Rebound"},
        {"Time": T["end"], "Ease": "Out", "Poses": rest, "Phase": "End"},
    ]
    return sframes


def with_stance(frames, stance):
    out = []
    for f in frames:
        s = next(x for x in stance if abs(x["Time"] - f["Time"]) < 1e-9)
        out.append({"Time": f["Time"], "Ease": f["Ease"], "Poses": merged(s["Poses"], f["Poses"])})
    return out


def run(spec, draw_keys=True):
    b = build(spec)
    T, F = spec["T"], spec["F"]
    rows = []
    results = {}
    for name in spec["variants"]:
        fr = with_stance(b[name], b[name + "Stance"])
        res, samples = evaluate(fr, F, T["top"], T["hit"], name=name)
        # the rebound's turn round the shoulder
        def at(time):
            return min(samples, key=lambda s: abs(s[0] - time))
        sh = lambda w: w["RightUpperArm"][:3, 3] + w["RightUpperArm"][:3, :3] @ np.array([0, 0.339, 0])
        a, r = at(T["hit"]), at(T["reb"])
        v1, v2 = a[3] - sh(a[1]), r[3] - sh(r[1])
        reb = math.degrees(math.acos(np.clip(v1 @ v2 / np.linalg.norm(v1) / np.linalg.norm(v2), -1, 1)))
        print("   IK err %.3f  rebound %.1f deg, the tip %.2f studs back" % (b[name + "_err"], reb, (-a[3][2]) - (-r[3][2])))
        results[name] = res
        rows.append((name, fr, F, T["top"], T["hit"]))
    if draw_keys:
        times = [0, T["top"] * 0.5, T["top"] - T.get("hang", 0), T["top"], (T["top"] + T["hit"]) / 2, T["hit"], (T["hit"] + T["reb"]) / 2,
                 T["reb"], T["reb"] + (T["end"] - T["reb"]) * 0.4, T["end"]]
        draw(draw_keys if isinstance(draw_keys, str) else F.lower() + "_keys.png", rows, face=spec["D"], times=times, cell=260, scale=32)
    return b, results


# The fast chops (SWING_SPEC section 7): from 5.5 taps a second a chained pair of short chops, <Family>FastLeft and
# <Family>FastRight, 100 ms each: a 30 ms wind-up from its ready pose, a 25 ms strike onto the ice (contact at 55 ms) and
# up into the other chop's ready pose by 100 ms, so each chop starts where the last one ended. Upper body only (the legs
# stay the idle's): each contact is its variant's, solved again standing at the idle. The wind-up is the variant's top
# brought towards the contact until the arc is about FAST_ARC degrees (from the shoulders and chest); a chop's ready
# pose is FAST_READY of the way from its contact up to its top.
FAST_T = dict(top=0.03, hit=0.055, end=0.1)
FAST_ARC = 80.0
FAST_READY = 0.75
FAST_PAIRS = {"Pick": ("FromLeft", "FromRight"), "Hammer": ("Slam", "SlamRight"), "Axe": ("ChopLeft", "ChopRight"),
              "Sword": ("SlashLeft", "SlashRight"), "Spear": ("Thrust", "ThrustLow")}
FAST_SPEAR_K = 0.75  # (a spear's jab: the draw-back cut to this share; its arc is small anyway)


def scaled_pose(pose, base, k):
    """A pose k times as far from base (each part's three angles)."""
    out = {}
    for part, e in pose.items():
        b = base.get(part, [0, 0, 0])
        out[part] = [b[i] + (e[i] - b[i]) * k for i in range(3)]
    return out


def fast_arc(spec, top, hit):
    frames = [{"Time": 0, "Ease": "In", "Poses": merged(stance_pose(), top)},
              {"Time": 0.025, "Ease": "Out", "Poses": merged(stance_pose(), hit)},
              {"Time": 0.035, "Ease": "Out", "Poses": merged(stance_pose(), hit)}]  # (evaluate wants a moment after it)
    res, _ = evaluate(frames, spec["F"], 0, 0.025, verbose=False)
    return res["arc"]


def build_fast(spec):
    F = spec["F"]
    T = FAST_T
    sides = {}
    for side, name in zip(("Left", "Right"), FAST_PAIRS[F]):
        v = dict(spec["variants"][name])
        v["stance"] = {"top": {}, "hit": {}, "reb": {}}
        hit, err = contact_pose(spec, v)
        full = top_pose(spec, spec["variants"][name])
        if F == "Spear":
            k = FAST_SPEAR_K
        else:
            lo, hi = 0.1, 1.0
            if fast_arc(spec, full, hit) <= FAST_ARC:
                k = 1.0
            else:
                for _ in range(14):
                    mid = (lo + hi) / 2
                    if fast_arc(spec, scaled_pose(full, hit, mid), hit) > FAST_ARC:
                        hi = mid
                    else:
                        lo = mid
                k = (lo + hi) / 2
        top = scaled_pose(full, hit, k)
        top["Head"] = full["Head"]
        ready = scaled_pose(top, hit, FAST_READY)
        sides[side] = dict(name=name, hit=hit, top=top, ready=ready, err=err, k=k)
    out = {}
    for side, other in (("Left", "Right"), ("Right", "Left")):
        s, o = sides[side], sides[other]
        out[F + "Fast" + side] = [
            {"Time": 0, "Ease": "Out", "Poses": s["ready"], "Phase": "Ready"},
            {"Time": T["top"], "Ease": "In", "Poses": s["top"], "Phase": "Top", "Markers": ["StrikeStart"]},
            {"Time": T["hit"], "Ease": "InOut", "Poses": s["hit"], "Phase": "Contact", "Markers": ["Contact"]},
            {"Time": T["end"], "Ease": "Out", "Poses": o["ready"], "Phase": "End"},
        ]
        out[F + "Fast" + side + "_info"] = s
    return out


def run_fast(spec, rows=None):
    F = spec["F"]
    b = build_fast(spec)
    for side in ("Left", "Right"):
        name = F + "Fast" + side
        info = b[name + "_info"]
        frames = [dict(f, Poses=merged(stance_pose(), f["Poses"])) for f in b[name]]
        res, _ = evaluate(frames, F, FAST_T["top"], FAST_T["hit"], name=name)
        print("   from %s: wind-up %.2f of the variant's, IK err %.3f" % (info["name"], info["k"], info["err"]))
        if rows is not None:
            rows.append((name, frames, F, FAST_T["top"], FAST_T["hit"]))
    return b
