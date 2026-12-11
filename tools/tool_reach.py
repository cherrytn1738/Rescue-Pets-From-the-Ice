"""tool_reach.py - where every tool's strike lands, measured with the tools' real shapes.

    python tools/tool_reach.py              # every tier
    python tools/tool_reach.py 11 17 18     # some
    python tools/tool_reach.py --offline    # no Studio: the last run's swing poses (views/reach_poses.json), the
                                            # tools' current points and grips (for trying new shapes before uploading)

A solo Play running, "Enable Studio as MCP server" on. Runs tools/studio/tool_reach_check.luau in the Play's client
(POSES mode: each tool held, each swing frozen at its impact and stepped through every 0.03 s, standing against the
ring round the ice: as close to the ice as a player gets), then places each tool's points (store-assets/tools/
Tools_points.json, written by tools/blender/tools_tiers.py) in the hand and prints per swing:
  tip    the Tip attachment's distance to the ice's surface (negative: inside)
  depth  how far the deepest point of the tool goes into the ice at impact (0: it never enters)
  body   the smallest gap between the tool and the torso and head over the whole swing (negative: through the body)
"""
import json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402

TOOLS = os.path.join(ROOT, "store-assets", "tools")
# the exclusive tools (19-20) swing as a buyable tier of their family: measured on that tier's poses
# (19 Frostfang Twinblade: tier 13's strong sword swing; 20 Aurora Scythe: tier 14's heavy axe swing)
POSE_TIER = {19: 18, 20: 14}  # (the swing poses each exclusive tool is measured on offline: the heaviest of its family recorded)


def frame(c):
    """CFrame components -> (position, 3x3 rows)."""
    return c[:3], (c[3:6], c[6:9], c[9:12])


def apply(c, p):
    pos, r = frame(c)
    return [pos[i] + r[i][0] * p[0] + r[i][1] * p[1] + r[i][2] * p[2] for i in range(3)]


def local(c, p):
    pos, r = frame(c)
    d = [p[i] - pos[i] for i in range(3)]
    return [r[0][j] * d[0] + r[1][j] * d[1] + r[2][j] * d[2] for j in range(3)]


def box_distance(c, size, p):
    q = local(c, p)
    e = [abs(q[i]) - size[i] / 2 for i in range(3)]
    outside = sum(max(v, 0) ** 2 for v in e) ** 0.5
    return outside + min(max(e), 0)


def collect(tiers, offline=False):
    """The swing records: from Studio (a solo Play: tool_reach_check.luau in POSES mode, one tier a call), or the
    last run's (offline)."""
    cache = os.path.join(TOOLS, "views", "reach_poses.json")
    if offline:
        # the hand's poses don't depend on the tool it holds: new shapes can be measured on the last run's poses
        cached = json.load(open(cache, encoding="utf-8"))
        records = [r for r in cached if r["Tier"] in tiers]
        records += [dict(r, Tier=t) for t in tiers if t in POSE_TIER for r in cached if r["Tier"] == POSE_TIER[t]]
        return records
    script = open(os.path.join(HERE, "studio", "tool_reach_check.luau"), encoding="utf-8").read()
    mcp = StudioMcp()
    studios = json.loads(mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
    playing = [s for s in studios if s.get("mode") == "Play"]
    if not playing:
        sys.exit("No Studio in Play: start a solo Play first.")
    records = []
    for t in tiers:  # (one tier a call: MCP cuts a long answer off)
        code = "POSES = true\nTIERS = { %d }\n" % t + script
        text = mcp.call("execute_luau", {"code": code, "datamodel_type": "Client", "studio_id": playing[0]["id"]}, 300)
        records += json.loads(re.search(r"\[.*\]", text, re.S).group(0))
    json.dump(records, open(cache, "w", encoding="utf-8"), separators=(",", ":"))
    return records


def load_shapes():
    points = json.load(open(os.path.join(TOOLS, "Tools_points.json"), encoding="utf-8"))
    manifest = {t["tier"]: t for t in json.load(open(os.path.join(TOOLS, "Tools_manifest.json"), encoding="utf-8"))["tools"]}
    return points, manifest


def measure(rec, points, manifest):
    """(tip, strike, body) of one swing record with the tool's real points: the Tip attachment's distance to the ice
    at impact, the tool's nearest point's (what strikes: the design aims it at the face; negative: into the ice), the
    closest the tool comes to the torso and head over the swing."""
    t = rec["Tier"]
    grip = manifest[t]["attachments"]["Grip"]["position"]
    pts = [[p[i] - grip[i] for i in range(3)] for p in points[str(t)]]
    block_cf, block_size = rec["Block"]["CFrame"], rec["Block"]["Size"]
    strike = min(box_distance(block_cf, block_size, apply(rec["Impact"], p)) for p in pts)
    tip_local = [manifest[t]["attachments"]["Tip"]["position"][i] - grip[i] for i in range(3)]
    tip = box_distance(block_cf, block_size, apply(rec["Impact"], tip_local))
    body = min(box_distance(bc, size, apply(f["Handle"], p))
               for f in rec["Frames"] for bc, size in zip(f["Body"], rec["BodySizes"]) for p in pts[::3])
    return tip, strike, body


def main():
    offline = "--offline" in sys.argv
    tiers = [int(a) for a in sys.argv[1:] if a.isdigit()] or list(range(1, 19))
    points, manifest = load_shapes()
    records = collect(tiers, offline)
    worst = {}
    print("tier tool            swing          tip   depth   body")
    for rec in records:
        t = rec["Tier"]
        tip, strike, body = measure(rec, points, manifest)
        depth = min(0.0, strike)
        print("%-4d %-15s %-13s %+5.2f  %+5.2f  %+5.2f" % (t, manifest[t]["name"], rec["Variant"], tip, depth, body))
        w = worst.setdefault(t, [0.0, 9.9])
        w[0], w[1] = min(w[0], depth), min(w[1], body)
    print("\nper tool: deepest into the ice / closest to the body")
    for t in sorted(worst):
        print("%-4d %-15s %+5.2f  %+5.2f" % (t, manifest[t]["name"], worst[t][0], worst[t][1]))


if __name__ == "__main__":
    main()
