"""specs.py - the swings' poses, designed offline (store-assets/visual-review/swings/SWING_SPEC.md, section 4), and the
Luau tables SwingConfig plays.

    python tools/swing_design/specs.py check [FAMILY ...]     # every variant's numbers: arc, torso bend, elbow at
                                                             # contact, the tool on the face, past the face before and
                                                             # after contact, the closest the tool comes to the body
    python tools/swing_design/specs.py keys FAMILY            # stick figures at the key times (side and front) ->
                                                             # store-assets/visual-review/swings/design/<family>_keys.png
    python tools/swing_design/specs.py gaps FAMILY VARIANT    # when and where the tool comes within 0.3 of the head or chest
    python tools/swing_design/specs.py fast [FAMILY ...]      # the fast chops (section 7): each chop's arc, contact and body
                                                             # gap; all families: stick figures -> design/fast_keys.png
    python tools/swing_design/specs.py luau                   # writes the generated block of src/replicated/SwingConfig.luau
    python tools/swing_design/specs.py reach                  # every tier's strike distance (its tool's frontmost point
                                                             # at contact) for SwingConfig.Reach.Measured
    python tools/swing_design/specs.py built                  # what SwingConfig really builds (the heavy swings too),
                                                             # from `python tools/swing_poses.py export`: every tier with
                                                             # its own tool and stance, against its strike distance

A family's spec: F (the family), D (the strike distance: the root's distance from the ice's face at contact, which the
tool's frontmost point touches), Y (the contact's height), T (the keyframe times, seconds: top of the wind-up, the
hang's end (hammers), contact, rebound's end, end), the hold (the right arm's 7 angles: shoulder X Y Z, elbow, wrist X Y
Z; the left arm's upper and lower), and per variant: the top of the wind-up (top_arm, or top_ik: a hand position and
handle direction), the torso and left arm at the top and at contact, the contact's sideways offset x (and height y),
the tool's strike and handle directions at contact (IK), the rebound's change from the contact pose, and the stance
(the pelvis turn at the top, the drop and roll at contact and rebound, and on a few variants a weight shift towards the
ice, `shift` (x, z) at contact and rebound: the arm's contact is solved without it, so it carries the body and the tool
further in; the legs solved so the feet stay planted).
Needs numpy, scipy and Pillow; reads the rig (store-assets/visual-review/swings/rig.json) and the tools' points
(store-assets/tools/Tools_points.json) through tools/swing_poses.py.
"""
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fam import *  # noqa: E402,F403

PICK = dict(
    F="Pick", D=3.75, Y=3.95,
    T=dict(top=0.045, hit=0.075, reb=0.135, end=0.315),
    hold=dict(arm=[20, 0, 0, 70, 20, 0, 0], left=([10, 0, 8], [30, 0, 0])),
    variants={
        "Overhead": dict(top_arm=[168, 0, 8, 45, 18, 0, 0], top_torso=[10, -8, 0], top_left=([105, 0, 22], [70, 0, 0]),
                         x=0.55, hit_torso=[-5, 4, 0], hit_left=([42, 0, 18], [35, 0, 0]),
                         strike=[0, -0.45, -0.89], hit_q0=[68, 12, -6, 2, -3, 6, 10],
                         reb={"RightUpperArm": [3.5, 0, 0], "RightHand": [3, 0, 0], "RightLowerArm": [2.5, 0, 0], "UpperTorso": [1, 0, 0]}),
        "FromLeft": dict(top_arm=[160, -10, -14, 50, 18, 0, 0], top_torso=[8, 10, 0], top_left=([95, 0, 10], [75, 0, 0]),
                         x=1.15, hit_torso=[-5, -3, 0], hit_left=([38, 0, 16], [35, 0, 0]),
                         strike=[0, -0.45, -0.89], hit_q0=[68, 12, -6, 2, -3, 6, 10],
                         reb={"RightUpperArm": [3.5, 0, 0], "RightHand": [3, 0, 0], "RightLowerArm": [2.5, 0, 0], "UpperTorso": [1, 0, 0]}),
        "FromRight": dict(top_arm=[158, 0, 30, 45, 12, 0, 0], top_torso=[9, -16, 0], top_left=([110, 0, 28], [65, 0, 0]),
                          x=-0.05, hit_torso=[-5, 9, 0], hit_left=([44, 0, 20], [32, 0, 0]),
                          strike=[0, -0.45, -0.89], hit_q0=[68, 12, -6, 2, -3, 6, 10],
                          reb={"RightUpperArm": [3.5, 0, 0], "RightHand": [3, 0, 0], "RightLowerArm": [2.5, 0, 0], "UpperTorso": [1, 0, 0]},
                          # (the weight shift: the big picks' frontmost point sits further back on this swing)
                          stance=dict(top=dict(yaw=-7), hit=dict(drop=0.03, roll=2, shift=(0, -0.12)), reb=dict(drop=0.025, roll=1.5, shift=(0, -0.09)))),
    },
    stance=dict(top=dict(yaw=-7), hit=dict(drop=0.03, roll=2), reb=dict(drop=0.025, roll=1.5)),
)

HAMMER_REB = {"RightUpperArm": [4, 0, 0], "RightHand": [3.5, 0, 0], "RightLowerArm": [3, 0, 0], "UpperTorso": [1.5, 0, 0]}
HAMMER_HANG = {"RightUpperArm": [3, 0, 0], "RightHand": [3, 0, 0], "RightLowerArm": [2, 0, 0], "UpperTorso": [1, 0, 0]}
HAMMER = dict(
    F="Hammer", D=4.15, Y=4.0,
    T=dict(top=0.055, hang=0.02, hit=0.09, reb=0.16, end=0.38),
    hold=dict(arm=[15, 0, 5, 90, 35, 0, 0], left=([10, 0, 8], [30, 0, 0])),
    variants={
        "Slam": dict(top_arm=[158, 0, 10, 42, 12, 0, 0], top_torso=[12, -8, 0], top_left=([115, 0, 25], [60, 0, 0]),
                     hang=HAMMER_HANG, x=0.5, hit_torso=[-7, 4, 0], hit_left=([45, 0, 20], [30, 0, 0]),
                     strike=[0, -0.45, -0.89], hit_q0=[55, 9, -7, 1, 0, 5, 13], reb=HAMMER_REB),
        "SlamRight": dict(top_arm=[152, 0, 34, 40, 12, 0, 0], top_torso=[11, -18, 0], top_left=([115, 0, 30], [55, 0, 0]),
                          hang=HAMMER_HANG, x=-0.1, hit_torso=[-7, 10, 0], hit_left=([48, 0, 22], [28, 0, 0]),
                          strike=[0, -0.45, -0.89], hit_q0=[55, 9, -7, 1, 0, 5, 13], reb=HAMMER_REB),
    },
    stance=dict(top=dict(yaw=-8), hit=dict(drop=0.04, roll=2), reb=dict(drop=0.035, roll=1.5)),
)

AXE = dict(
    F="Axe", D=4.0, Y=3.8,
    T=dict(top=0.04, hit=0.07, reb=0.13, end=0.31),
    hold=dict(arm=[5, 0, 12, 55, -10, 0, 0], left=([10, 0, 8], [30, 0, 0])),
    variants={
        "ChopLeft": dict(top_arm=[140, -10, -20, 50, 15, 0, 0], top_torso=[3, 22, 0], top_left=([30, 0, -20], [40, 0, 0]),
                         x=1.2, hit_torso=[-4, -6, 0], hit_left=([30, 0, -5], [30, 0, 0]),
                         strike=[-0.2, -0.4, -0.9], hit_q0=[60, 5, 15, 2, 0, 0, 10],
                         reb={"RightUpperArm": [3, 0, -2], "RightHand": [3, 0, 0], "RightLowerArm": [3, 0, 0], "UpperTorso": [1, 2, 0]},
                         stance=dict(top=dict(yaw=18), hit=dict(drop=0.03, roll=2), reb=dict(drop=0.025, roll=1.5, yaw=-2))),
        "ChopRight": dict(top_arm=[128, 0, 42, 38, 12, 0, 0], top_torso=[3, -22, 0], top_left=([60, 0, 35], [60, 0, 0]),
                          x=0.15, hit_torso=[-4, 8, 0], hit_left=([40, 0, 15], [30, 0, 0]),
                          strike=[0.3, -0.35, -0.89], hit_q0=[55, 15, 5, 1, 0, 12, 22],
                          reb={"RightUpperArm": [3, 0, 2], "RightHand": [3, 0, 0], "RightLowerArm": [3, 0, 0], "UpperTorso": [1, -2, 0]},
                          stance=dict(top=dict(yaw=-18), hit=dict(drop=0.03, roll=2, shift=(0, -0.13)), reb=dict(drop=0.025, roll=1.5, yaw=2, shift=(0, -0.1)))),
    },
)

SWORD = dict(
    F="Sword", D=4.85, Y=3.6,
    T=dict(top=0.03, hit=0.06, reb=0.11, end=0.27),
    hold=dict(arm=[15, 0, 15, 50, 10, 0, 0], left=([10, 0, 8], [30, 0, 0])),
    variants={
        "SlashRight": dict(top_arm=[80, 0, 75, 30, -30, 0, 0], top_torso=[2, -25, 0], top_left=([40, 0, 30], [50, 0, 0]),
                           x=0.15, hit_torso=[-3, 10, 0], hit_left=([25, 0, -25], [30, 0, 0]),
                           strike=[-1, 0, 0], handle=[0, 0, -1], hit_q0=[95, 3, -10, 4, -50, -12, 8],
                           reb={"RightUpperArm": [0, 0, -5], "RightLowerArm": [18, 0, 0], "UpperTorso": [0, 2, 0], "RightHand": [0, 0, -2]},
                           stance=dict(top=dict(yaw=-20), hit=dict(drop=0.03, roll=2), reb=dict(drop=0.025, roll=1.5, yaw=3))),
        # (2026-12-10: the arm less across the chest, the elbow straighter, the wrist less cocked at the top: the
        # Starbreaker's pommel went 0.06 into the chest there in the game)
        "SlashLeft": dict(top_arm=[90, -25, -55, 45, -18, 0, 0], top_torso=[2, 45, 0], top_left=([20, 0, -35], [30, 0, 0]),
                          x=1.0, hit_torso=[-3, -8, 0], hit_left=([20, 0, -30], [25, 0, 0]),
                          strike=[-1, 0, 0], handle=[0, 0, -1], hit_q0=[91, 1, -11, 4, -45, -1, 0],
                          reb={"RightUpperArm": [0, 0, 9], "UpperTorso": [0, -3, 0], "RightHand": [0, 0, 3]},
                          stance=dict(top=dict(yaw=30), hit=dict(drop=0.03, roll=2, shift=(0, -0.13)), reb=dict(drop=0.025, roll=1.5, yaw=-3, shift=(0, -0.1)))),
        "SlashOverhead": dict(top_arm=[148.5, 11.0, 9.0, 20.8, 54.6, -8.9, 17.2],  # (top_ik: hand [1.3, 5.1, 0.5], handle [0, -0.2, 0.98];
                              # then the arm 14 degrees further out and the wrist 4 less cocked: the hilt clears the head, the arc the same)
                              top_torso=[3, -8, 0], top_left=([60, 0, 25], [50, 0, 0]),
                              x=0.6, y=3.9, reg=[0.003, 0.01, 0.01, 0.4, 0.01, 0.02, 0.02], hit_torso=[-4, 4, 0], hit_left=([30, 0, 10], [30, 0, 0]),
                              strike=[0, -1, 0], handle=[0, 0.2, -1], hit_q0=[87, 88, -3, 1, -40, -8, 12],
                              reb={"RightUpperArm": [4, 0, 0], "RightHand": [4, 0, 0], "UpperTorso": [1, 0, 0]},
                              stance=dict(top=dict(yaw=-6), hit=dict(drop=0.03, roll=2, shift=(0, -0.1)), reb=dict(drop=0.025, roll=1.5, shift=(0, -0.075)))),
    },
)

SPEAR_REB = {"RightLowerArm": [12, 0, 0], "RightUpperArm": [-2, 0, 0], "UpperTorso": [2, 0, 0]}
SPEAR = dict(
    F="Spear", D=6.1, Y=3.6,
    T=dict(top=0.04, hit=0.065, reb=0.125, end=0.295),
    hold=dict(arm=[25, 0, 8, 75, 0, 0, 0], left=([10, 0, 8], [30, 0, 0])),
    variants={
        "Thrust": dict(top_arm=[-50, 30, 5, 130, 0, 0, -10], top_torso=[6, -30, 0], top_left=([40, 0, 20], [45, 0, 0]),
                       x=0.75, hit_torso=[-7, 10, 0], hit_left=([30, 0, 15], [30, 0, 0]),
                       strike=None, handle=[0, -0.05, -1], hit_q0=[88, 0, 0, 4, 0, 0, 0], reb=SPEAR_REB,
                       stance=dict(top=dict(yaw=-14), hit=dict(drop=0.03, roll=2), reb=dict(drop=0.025, roll=1.5))),
        "ThrustLow": dict(top_arm=[-45, 25, 0, 125, -10, 0, -15], top_torso=[5, -28, 0], top_left=([35, 0, 20], [45, 0, 0]),
                          x=0.75, y=2.9, hit_torso=[-6, 10, 0], hit_left=([30, 0, 15], [30, 0, 0]),
                          strike=None, handle=[0, -0.25, -0.97], hit_q0=[75, 0, 0, 4, 0, 0, 0], reb=SPEAR_REB,
                          stance=dict(top=dict(yaw=-14), hit=dict(drop=0.035, roll=2), reb=dict(drop=0.03, roll=1.5))),
    },
)


FAMILIES = [PICK, HAMMER, AXE, SWORD, SPEAR]
OUT_DIR = os.path.join(REPO, "store-assets", "visual-review", "swings", "design")
CONFIG = os.path.join(REPO, "src", "replicated", "SwingConfig.luau")
BEGIN = "-- BEGIN GENERATED POSES"
END = "-- END GENERATED POSES"
ORDER = ["UpperTorso", "Head", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm",
         "LowerTorso", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]


def spec_of(name):
    for spec in FAMILIES:
        if spec["F"].lower() == name.lower():
            return spec
    raise SystemExit("no family " + name)


def num(v):
    v = round(float(v), 3 if abs(v) < 1 else 1)
    if v == int(v):
        return str(int(v))
    return ("%.3f" % v).rstrip("0").rstrip(".") if abs(v) < 1 else "%.1f" % v


def lua_entry(e):
    s = "{ %s, %s, %s" % (num(e[0]), num(e[1]), num(e[2]))
    if len(e) > 3:
        m = e[3]
        s += ", Move = { %s, %s, %s }" % (num(m[0]), num(m[1]), num(m[2]))
    return s + " }"


def lua_poses(pose, indent):
    lines = []
    for part in ORDER:
        if part in pose:
            lines.append("%s%s = %s," % (indent, part, lua_entry(pose[part])))
    return "\n".join(lines)


def lua_frames(frames, hold_ref, hold_pose, indent):
    out = []
    for i, f in enumerate(frames):
        head = '%s{ Time = %s, Ease = "%s", Phase = "%s"' % (indent, num(f["Time"]), f["Ease"], f["Phase"])
        markers = f.get("Markers")
        if markers:
            head += ", Markers = { %s }" % ", ".join('"%s"' % m for m in markers)
        if f["Poses"] is hold_pose:
            out.append(head + ", Poses = %s }," % hold_ref)
        else:
            out.append(head + ", Poses = {\n" + lua_poses(f["Poses"], indent + "\t") + "\n" + indent + "} },")
    return "\n".join(out)


def luau():
    rest = stance_pose()
    lines = [BEGIN + ": python tools/swing_design/specs.py luau (don't edit by hand) " + "-" * 20,
             "-- Each family's hold (every swing starts and ends exactly on it; PickSwing loops its right arm while the tool",
             "-- is held) and the rest stance (the legs and pelvis at rest).",
             "local HOLD = {"]
    built = []
    for spec in FAMILIES:
        b = build(spec)
        built.append((spec, b))
        lines.append("\t%s = {\n%s\n\t}," % (spec["F"], lua_poses(b["Hold"], "\t\t")))
    lines.append("}")
    lines.append("local STANCE_REST = {\n%s\n}" % lua_poses(rest, "\t"))
    lines.append("")
    lines.append("-- Every variant: { Time, Ease (the stretch to the next keyframe: Out decelerates, In accelerates, InOut both),")
    lines.append("-- Phase, Markers?, Poses }, authored on the family's default Phases; <Variant>Stance: the legs and pelvis, the")
    lines.append("-- same times (played only while standing). <Family>FastLeft / <Family>FastRight: the fast chops (100 ms each,")
    lines.append("-- upper body only; each ends on the other's first pose, its Ready).")
    lines.append("local AUTHORED = {")
    for spec, b in built:
        lines.append("\t-- %s (strike distance %s) %s" % (spec["F"], num(spec["D"]), "-" * (90 - len(spec["F"]))))
        for name in spec["variants"]:
            frames = b[name]
            for f in frames:
                if f["Phase"] == "Contact":
                    f["Markers"] = ["Contact"]
                elif f["Phase"] == ("Hang" if spec["T"].get("hang") else "Top"):
                    f["Markers"] = ["StrikeStart"]
            lines.append("\t%s = {\n%s\n\t}," % (name, lua_frames(frames, "HOLD." + spec["F"], b["Hold"], "\t\t")))
            stance = b[name + "Stance"]
            for f in stance:
                if f["Phase"] in ("Hold", "End"):
                    f["Poses"] = rest
            lines.append("\t%sStance = {\n%s\n\t}," % (name, lua_frames(stance, "STANCE_REST", rest, "\t\t")))
        fast = build_fast(spec)
        for side in ("Left", "Right"):
            name = spec["F"] + "Fast" + side
            lines.append("\t%s = {\n%s\n\t}," % (name, lua_frames(fast[name], "HOLD." + spec["F"], b["Hold"], "\t\t")))
    lines.append("}")
    lines.append(END)
    block = "\n".join(lines)
    text = open(CONFIG, encoding="utf-8").read()
    start, stop = text.find(BEGIN), text.find(END)
    if start < 0 or stop < 0:
        raise SystemExit("SwingConfig.luau has no generated block (%s ... %s)" % (BEGIN, END))
    stop = text.index("\n", stop) if "\n" in text[stop:] else len(text)
    text = text[:start] + block + text[stop:]
    with open(CONFIG, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("wrote the poses of %d families into %s" % (len(FAMILIES), os.path.relpath(CONFIG, REPO)))


def gaps(spec, name):
    b = build(spec)
    fr = with_stance(b[name], b[name + "Stance"])
    F = spec["F"]
    _, pts, _ = S.tool_points(TIER[F])
    sizes = RIG["sizes"]
    for i in range(0, int(fr[-1]["Time"] / 0.005) + 1, 2):
        t = i * 0.005
        w = S.solve(RIG, S.transforms_at(fr, t, "CubicV2", force=True))
        h = S.handle(RIG, w, GRIPS[F])
        best = (9, None, None)
        for part in ("Head", "UpperTorso"):
            for p in pts[::3]:
                q = S.inv(w[part]) @ np.append(S.apply(h, p), 1)
                e = np.abs(q[:3]) - np.array(sizes[part]) / 2
                d = np.linalg.norm(np.maximum(e, 0)) + min(e.max(), 0)
                if d < best[0]:
                    best = (d, part, np.round(p, 2))
        if best[0] < 0.3:
            print("%.3f %+.2f %s tool point %s" % (t, *best))


def tiers():
    """{tier: family} from UpgradeConfig (the 18 tools and the exclusive tools' look tiers)."""
    text = open(os.path.join(REPO, "src", "replicated", "UpgradeConfig.luau"), encoding="utf-8").read()
    out = {}
    for m in re.finditer(r'Tier = (\d+), Name = "[^"]*",(?: Short = "[^"]*",)? Family = "(\w+)"', text):
        out[int(m.group(1))] = m.group(2)
    return out


def reach():
    """Per tier: each variant's frontmost point at contact (the strike distance), the deepest any point gets before
    contact against it, and the closest the tool comes to the head and chest over the swing."""
    by_tier = tiers()
    built = {spec["F"]: (spec, build(spec)) for spec in FAMILIES}
    measured = {}
    for tier in sorted(by_tier):
        spec, b = built[by_tier[tier]]
        F = spec["F"]
        _, pts, _ = S.tool_points(tier)
        sizes = RIG["sizes"]
        fronts, befores, gaps_ = [], [], []
        for name in spec["variants"]:
            fr = with_stance(b[name], b[name + "Stance"])
            hit = spec["T"]["hit"]
            front_hit, front_before, gap = None, -9, 9
            t = 0.0
            while t <= fr[-1]["Time"] + 1e-9:
                w = S.solve(RIG, S.transforms_at(fr, t, "CubicV2", force=True))
                h = S.handle(RIG, w, GRIPS[F])
                world = (h[:3, :3] @ pts.T).T + h[:3, 3]
                front = float((-world[:, 2]).max())
                if abs(t - hit) < 1e-6:
                    front_hit = front
                elif t < hit:
                    front_before = max(front_before, front)
                for part in ("Head", "UpperTorso"):
                    m = S.inv(w[part])
                    q = (m[:3, :3] @ world[::4].T).T + m[:3, 3]
                    e = np.abs(q) - np.array(sizes[part]) / 2
                    d = np.linalg.norm(np.maximum(e, 0), axis=1) + np.minimum(e.max(axis=1), 0)
                    gap = min(gap, float(d.min()))
                t = round(t + 0.005, 6)
            fronts.append(front_hit - weight_shift(spec, spec["variants"][name]))  # (the strike distance from the planted stance)
            befores.append(front_before - front_hit)
            gaps_.append(gap)
        strike = round(max(fronts) - 0.05, 2)  # (the furthest variant 0.05 into the ice, the others just short)
        measured.setdefault(F, {})[tier] = strike
        print("T%-2d %-6s strike %.2f  variants %s  short by %s  before %s  body gap %s" % (
            tier, F, strike, " ".join("%.2f" % f for f in fronts), " ".join("%.2f" % (strike - f) for f in fronts),
            " ".join("%+.2f" % x for x in befores), " ".join("%+.2f" % g for g in gaps_)))
    print("Measured = {")
    for F in [spec["F"] for spec in FAMILIES]:
        print("	%s = { %s }," % (F, ", ".join("[%d] = %.2f" % (t, d) for t, d in sorted(measured.get(F, {}).items()))))
    print("}")


def measure(frames, F, tier, hit, top):
    """The tool's frontmost point at contact, the furthest it gets before and after, the closest it comes to the head
    and chest, and the tip's arc round the shoulder from the top to contact."""
    tip_local, pts, _ = S.tool_points(tier)
    sizes = RIG["sizes"]
    out = dict(hit=None, before=-9.0, after=-9.0, gap=9.0, arc=0.0)
    prev = None
    t, end = 0.0, frames[-1]["Time"]
    times = sorted(set([round(i * 0.005, 6) for i in range(int(end / 0.005) + 1)] + [hit, top]))
    for t in times:
        w = S.solve(RIG, S.transforms_at(frames, t, S.STYLE, force=True))
        h = S.handle(RIG, w, GRIPS[F])
        world = (h[:3, :3] @ pts.T).T + h[:3, 3]
        front = float((-world[:, 2]).max())
        if abs(t - hit) < 1e-9:
            out["hit"] = front
        elif t < hit:
            out["before"] = max(out["before"], front)
        else:
            out["after"] = max(out["after"], front)
        if top - 1e-9 <= t <= hit + 1e-9:
            sh = w["RightUpperArm"][:3, 3] + w["RightUpperArm"][:3, :3] @ np.array([0, 0.339, 0])
            v = S.apply(h, tip_local) - sh
            if prev is not None:
                out["arc"] += math.degrees(math.acos(np.clip(v @ prev / np.linalg.norm(v) / np.linalg.norm(prev), -1, 1)))
            prev = v
        for part in ("Head", "UpperTorso"):
            m = S.inv(w[part])
            q = (m[:3, :3] @ world[::4].T).T + m[:3, 3]
            e = np.abs(q) - np.array(sizes[part]) / 2
            d = np.linalg.norm(np.maximum(e, 0), axis=1) + np.minimum(e.max(axis=1), 0)
            out["gap"] = min(out["gap"], float(d.min()))
    return out


def built():
    """Every tier's swing as SwingConfig builds it (poses.json), with its tool and stance, against Reach.Measured."""
    data = S.load_poses()
    anims = data["Animations"]
    text = open(CONFIG, encoding="utf-8").read()
    measured = {}
    block = text[text.index("Measured = {"):]
    block = block[:block.index("\n\t},")]
    for fam_name, body in re.findall(r"(\w+) = \{ (\[[^}]*)\}", block):
        measured[fam_name] = {int(a): float(b) for a, b in re.findall(r"\[(\d+)\] = ([\d.]+)", body)}
    worst = []
    for tier, F in sorted(tiers().items()):
        fam = data["Families"][F]
        heavy = tier >= 14  # (the Heavy pose set blends in by the tier's weight: from 14 it's the larger share; 19, 20 alone)
        hit = fam["HeavyImpactAt"] if heavy else fam["ImpactAt"]
        top = fam["HeavyWindUpEnd"] if heavy else fam["WindUpEnd"]
        strike = measured[F][tier]
        for v in fam["Variants"]:
            name = v + ("Heavy" if heavy else "")
            frames = with_stance(anims[name], anims[name + "Stance"])
            m = measure(frames, F, tier, hit, top)
            contact = m["hit"] - strike
            worst.append(contact)
            flag = "" if -0.05 - 1e-6 <= contact <= 0.25 + 1e-6 and m["before"] < m["hit"] and m["gap"] > 0 else "  <-- check"
            print("T%-2d %-6s %-19s contact %+5.2f (into the ice +)  before %+5.2f  after %+5.2f  arc %4.0f  body gap %+5.2f%s" % (
                tier, F, name, contact, m["before"] - m["hit"], m["after"] - m["hit"], m["arc"], m["gap"], flag))
        fin = fam.get("Finisher")
        if fin:  # (the final blow's swing: section 10)
            name = fin["Name"]
            frames = with_stance(anims[name], anims[name + "Stance"])
            m = measure(frames, F, tier, fin["ImpactAt"], fin["WindUpEnd"])
            contact = m["hit"] - strike
            worst.append(contact)
            flag = "" if -0.05 - 1e-6 <= contact <= 0.25 + 1e-6 and m["before"] < m["hit"] and m["gap"] > 0 else "  <-- check"
            print("T%-2d %-6s %-19s contact %+5.2f (into the ice +)  before %+5.2f  after %+5.2f  arc %4.0f  body gap %+5.2f%s" % (
                tier, F, name, contact, m["before"] - m["hit"], m["after"] - m["hit"], m["arc"], m["gap"], flag))
    print("contact against the strike distance: %+.2f .. %+.2f into the ice (the spec: at most 0.25 into, 0.05 short)" % (min(worst), max(worst)))


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    if cmd == "check":
        for spec in ([spec_of(n) for n in sys.argv[2:]] or FAMILIES):
            run(spec, draw_keys=False)
    elif cmd == "keys":
        os.makedirs(OUT_DIR, exist_ok=True)
        spec = spec_of(sys.argv[2])
        run(spec, draw_keys=os.path.join(OUT_DIR, spec["F"].lower() + "_keys.png"))
    elif cmd == "fast":
        rows = []
        for spec in ([spec_of(n) for n in sys.argv[2:]] or FAMILIES):
            run_fast(spec, rows)
        if not sys.argv[2:]:
            os.makedirs(OUT_DIR, exist_ok=True)
            T = FAST_T
            draw(os.path.join(OUT_DIR, "fast_keys.png"), rows, face=None, cell=200, scale=26,
                 times=[0, T["top"] / 2, T["top"], (T["top"] + T["hit"]) / 2, T["hit"], (T["hit"] + T["end"]) / 2, T["end"]])
    elif cmd == "gaps":
        gaps(spec_of(sys.argv[2]), sys.argv[3])
    elif cmd == "luau":
        luau()
    elif cmd == "reach":
        reach()
    elif cmd == "built":
        built()
    else:
        raise SystemExit(__doc__)
