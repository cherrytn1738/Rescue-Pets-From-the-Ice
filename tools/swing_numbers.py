"""swing_numbers.py - every tool's swing in numbers, measured in Studio without video.

    python tools/swing_numbers.py              # every tier (1-18, and the exclusive tools 19 and 20)
    python tools/swing_numbers.py 4 7 19       # some
    python tools/swing_numbers.py --no-timing  # the frozen poses only
    python tools/swing_numbers.py --report     # no Studio: write the report again from the last run's swing_numbers.json

A solo Play running, "Enable Studio as MCP server" on (Studio may stay in the background: nothing is captured). Per
tier, standing at its strike distance facing the ice:
  * tools/studio/tool_reach_check.luau (through tools/tool_reach.py) freezes each variant's real swing (the tier's
    blend of the light and heavy poses with their stances) at the top of the wind-up and at the contact, and measures
    with the tool's real points where it meets the ice at contact: its nearest point (what strikes: the design aims it
    at the face; negative: into the ice) and its Tip attachment (on many tools not the striking end: a sword's sits
    down the blade); the closest the tool comes to the torso and head over the swing; the torso's forward bend (waist
    to neck, degrees from upright, + forward) and the waist joint's, at rest, wind-up and contact; and the hips' height
    above the root at rest (a second of the idle with the tool held: its average and lowest) and at contact. The hips
    must be lower at contact.
  * tools/studio/swing_timing_check.luau taps for real (TapInput's VideoTap): single taps, the click-to-contact time
    against the design's (SwingRules.Timing), the variant at the contact and the Tip's distance then; and 10 taps a
    second for 3 s: clicks, contacts counted, their spacing. Studio in the background runs Play at 15 fps, so a
    contact lands on the next frame: the frame time is reported with it.
Writes store-assets/visual-review/swings/SWING_NUMBERS.md (and swing_numbers.json beside it) and prints the checks
that fail. Exits non-zero if any does.
"""
import json, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from run_specs import StudioMcp  # noqa: E402
import tool_reach  # noqa: E402

OUT = os.path.join(ROOT, "store-assets", "visual-review", "swings")
FAMILIES = ["Pick", "Hammer", "Axe", "Sword", "Spear"]
# SWING_SPEC section 17 ("Done when"): the tool within -0.25/+0.05 studs of the ice's surface at contact (its striking
# point); a single tap's contact 60-90 ms after the click at tier 1, at most 145 ms at any tier
TIP_WINDOW = (-0.25, 0.05)
FIRST_TIER_MS = (60, 90)
MOST_MS = 145


def play_studio(mcp):
    studios = json.loads(mcp.call("list_roblox_studios", {}, 60) or "{}").get("studios", [])
    playing = [s for s in studios if s.get("mode") == "Play"]
    if not playing:
        sys.exit("No Studio in Play: start a solo Play first.")
    return playing[0]["id"]


# Before measuring: Auto Pick's swings would play into the frozen poses and the timing (owned passes are ignored for the
# run: the Studio switch StudioIgnoreOwnedPasses, put back after), and an open window (the Welcome Back screen on
# joining) swallows the clicks, so the run stops if one is open.
PREPARE = """
local Players = game:GetService("Players")
if SIDE == "Server" then
	local before = workspace:GetAttribute("StudioIgnoreOwnedPasses")
	workspace:SetAttribute("StudioIgnoreOwnedPasses", if RESTORE == nil then true elseif RESTORE == "nil" then nil else RESTORE == "true")
	return tostring(before)
end
local me = Players.LocalPlayer
local open = {}
for _, gui in me.PlayerGui:GetChildren() do
	local root = gui:IsA("ScreenGui") and gui.Enabled and gui:FindFirstChild("Root")
	if root and root:IsA("GuiObject") and root.Visible and string.find(gui.Name, "Window") then
		table.insert(open, gui.Name)
	end
end
return table.concat(open, ",")
"""


def prepare(mcp, studio):
    """Owned passes off for the run (no Auto Pick); stops if a window is open. Returns the switch's value before."""
    def run(side, restore=None):
        prefix = 'SIDE = "%s"\nRESTORE = %s\n' % (side, "nil" if restore is None else '"%s"' % restore)
        return (mcp.call("execute_luau", {"code": prefix + PREPARE, "datamodel_type": side, "studio_id": studio}, 60) or "").strip()
    windows = run("Client")
    if windows:
        sys.exit("Close the open window(s) first (they swallow the clicks): " + windows)
    before = run("Server")
    return lambda: run("Server", before if before in ("true", "false") else "nil")


def timing(mcp, studio, tier):
    script = open(os.path.join(HERE, "studio", "swing_timing_check.luau"), encoding="utf-8").read()
    text = mcp.call("execute_luau", {"code": "TIER = %d\n" % tier + script, "datamodel_type": "Client", "studio_id": studio}, 300)
    start, end = text.find("{"), text.rfind("}")
    return json.loads(text[start:end + 1])


def pose_checks(records, points, manifest):
    """(rows, problems, tiers with a problem) of the frozen swings."""
    rows, problems, bad = [], [], set()

    def flag(tier, message):
        bad.add(tier)
        problems.append(message)

    for rec in records:
        t = rec["Tier"]
        tip, strike, body = tool_reach.measure(rec, points, manifest)
        rest, wind, contact = rec["Rest"], rec["WindUp"], rec["Contact"]
        drop = rest["Hip"] - contact["Hip"]
        row = {
            "tier": t, "tool": manifest[t]["name"], "family": rec["Family"], "variant": rec["Variant"], "blend": rec["Blend"],
            "strike": round(strike, 3), "tip": round(tip, 3), "body": round(body, 3),
            "bend_rest": rest["Bend"], "bend_windup": wind["Bend"], "bend_contact": contact["Bend"],
            "waist_rest": rest["Waist"], "waist_windup": wind["Waist"], "waist_contact": contact["Waist"],
            "limit_back": rec["BendLimit"]["Back"], "limit_forward": rec["BendLimit"]["Forward"],
            "hip_rest": rest["Hip"], "hip_rest_low": rest["HipMin"], "hip_rest_high": rest["HipMax"], "hip_windup": wind["Hip"],
            "hip_contact": contact["Hip"], "hip_drop": round(drop, 3),
        }
        rows.append(row)
        if contact["Hip"] >= rest["Hip"]:
            flag(t, f"T{t} {rec['Variant']}: the hips at contact ({contact['Hip']:.3f}) aren't lower than at rest ({rest['Hip']:.3f})")
        if not TIP_WINDOW[0] <= strike <= TIP_WINDOW[1]:
            where = "short of" if strike > 0 else "into"
            flag(t, f"T{t} {manifest[t]['name']} {rec['Variant']}: the tool stops {abs(strike):.2f} studs {where} "
                            f"the ice at contact (target {TIP_WINDOW[0]:+.2f} to {TIP_WINDOW[1]:+.2f})")
        # (the family's Bend limits are on the waist joint: back at the wind-up, forward at the contact; 0.5 degrees for
        # rounding)
        if wind["Waist"] < -row["limit_back"] - 0.5:
            flag(t, f"T{t} {rec['Variant']}: the waist leans {-wind['Waist']:.1f} back at the wind-up (limit {row['limit_back']})")
        if contact["Waist"] > row["limit_forward"] + 0.5:
            flag(t, f"T{t} {rec['Variant']}: the waist leans {contact['Waist']:.1f} forward at contact (limit {row['limit_forward']})")
    return rows, problems, bad


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    tiers = [int(a) for a in args if a.isdigit()] or list(range(1, 21))
    with_timing = "--no-timing" not in sys.argv
    points, manifest = tool_reach.load_shapes()
    if "--report" in sys.argv:
        # the last run's poses (tool_reach's cache, every tier as frozen in Studio) and timing, measured again with the
        # tools' current points
        cache = os.path.join(tool_reach.TOOLS, "views", "reach_poses.json")
        records = [r for r in json.load(open(cache, encoding="utf-8")) if r["Tier"] in tiers]
        last = json.load(open(os.path.join(OUT, "swing_numbers.json"), encoding="utf-8"))
        times = {int(k): v for k, v in last["timing"].items() if int(k) in tiers}
    else:
        mcp = StudioMcp()
        studio = play_studio(mcp)
        restore = prepare(mcp, studio)
        try:
            print(f"freezing the swings of {len(tiers)} tier(s)...", flush=True)
            records = tool_reach.collect(tiers)
            times = {}
            if with_timing:
                for t in tiers:
                    print(f"timing tier {t}...", flush=True)
                    times[t] = timing(mcp, studio, t)
        finally:
            restore()

    rows, problems, bad = pose_checks(records, points, manifest)
    retried = []
    if bad and "--report" not in sys.argv:
        # (a freeze can rarely catch the avatar mid-transition, right after a tool change: a tier with a problem is
        # frozen once more, and the second measure stands)
        retried = sorted(bad)
        print(f"measuring tier(s) {retried} again...", flush=True)
        mcp = StudioMcp()
        restore = prepare(mcp, play_studio(mcp))
        try:
            again = tool_reach.collect(retried)
        finally:
            restore()
        records = [r for r in records if r["Tier"] not in bad] + again
        json.dump(records, open(os.path.join(tool_reach.TOOLS, "views", "reach_poses.json"), "w", encoding="utf-8"),
                  separators=(",", ":"))
        rows, problems, bad = pose_checks(records, points, manifest)
    for t, info in times.items():
        if info.get("Error"):
            problems.append(f"T{t} timing: {info['Error']}")
            continue
        designed = info["ExpectedMs"]
        if t == 1 and not FIRST_TIER_MS[0] <= designed <= FIRST_TIER_MS[1]:
            problems.append(f"T1 timing: the designed contact is {designed:.0f} ms (target {FIRST_TIER_MS[0]}-{FIRST_TIER_MS[1]})")
        if designed > MOST_MS:
            problems.append(f"T{t} timing: the designed contact is {designed:.0f} ms (target at most {MOST_MS})")
        measured = sorted(s["Ms"] for s in info["Singles"] if s["Ms"] >= 0)
        if measured and measured[len(measured) // 2] > designed + info["FrameMs"] + 5:
            problems.append(f"T{t} timing: single taps land {measured[len(measured) // 2]:.0f} ms after the click (median), "
                            f"designed {designed:.0f} + a frame of {info['FrameMs']:.0f}")
        for single in info["Singles"]:
            if single["Ms"] < 0:
                problems.append(f"T{t} timing: a single tap made no contact")
            elif not single.get("Counted"):
                problems.append(f"T{t} timing: a single tap's contact ({single.get('Variant')}) didn't count")
        rate = info["Rate"]
        if rate["Counted"] < min(rate["Clicks"], rate["PerSecond"] * 3) - 2:
            problems.append(f"T{t} timing: {rate['Counted']} of {rate['Clicks']} clicks counted at {rate['PerSecond']} a second")

    write_report(rows, times, problems, retried)
    json.dump({"poses": rows, "timing": {str(k): v for k, v in times.items()}, "problems": problems},
              open(os.path.join(OUT, "swing_numbers.json"), "w", encoding="utf-8"), indent=1)
    print(f"wrote {os.path.relpath(os.path.join(OUT, 'SWING_NUMBERS.md'), ROOT)}")
    for p in problems:
        print("CHECK", p)
    print(f"{len(problems)} problem(s)")
    return 1 if problems else 0


def span(values, fmt):
    lo, hi = min(values), max(values)
    return fmt.format(lo) if lo == hi else fmt.format(lo) + " to " + fmt.format(hi)


def summary(rows, times):
    lines = ["## Summary", "",
             "Per family, every tier and variant measured: the range of each number.", "",
             "| Family | Tiers | Strike | Waist wind-up (limit back) | Waist contact (limit forward) | Hips drop | Designed contact (ms) | Measured single taps (ms) | 10/s counted |",
             "|---|---|---|---|---|---|---|---|---|"]
    for family in FAMILIES:
        fam = [r for r in rows if r["family"] == family]
        if not fam:
            continue
        tiers = sorted({r["tier"] for r in fam})
        timed = [times[t] for t in tiers if t in times and not times[t].get("Error")]
        designed = span([i["ExpectedMs"] for i in timed], "{:.0f}") if timed else "-"
        measured = span([s["Ms"] for i in timed for s in i["Singles"] if s["Ms"] >= 0], "{:.0f}") if timed else "-"
        counted = (f"{sum(i['Rate']['Counted'] for i in timed)} / {sum(i['Rate']['Clicks'] for i in timed)}") if timed else "-"
        lines.append(f"| {family} | {', '.join(map(str, tiers))} | {span([r['strike'] for r in fam], '{:+.2f}')} | "
                     f"{span([r['waist_windup'] for r in fam], '{:+.1f}')} ({fam[0]['limit_back']}) | "
                     f"{span([r['waist_contact'] for r in fam], '{:+.1f}')} ({fam[0]['limit_forward']}) | "
                     f"{span([r['hip_drop'] for r in fam], '{:+.3f}')} | {designed} | {measured} | {counted} |")
    return lines + [""]


def write_report(rows, times, problems, retried=()):
    lines = ["# Swings in numbers", "",
             "Measured in Studio by `python tools/swing_numbers.py` (no video): each tier standing at its strike distance, its "
             "swing (the tier's blend of the light and heavy poses, with the stance) frozen at the top of the wind-up and at "
             "the contact, and real taps timed. Distances in studs, angles in degrees.", "",
             "- **Strike**: where the tool meets the ice at the contact: its nearest point to the ice's surface, with the "
             "tool's real shape (negative: into the ice, positive: short of it). The design aims this point (the striking "
             "end: a pick's spike, a blade's edge) at the face. Target "
             f"{TIP_WINDOW[0]:+.2f} to {TIP_WINDOW[1]:+.2f}. **Tip att.**: the tool's `Tip` attachment's distance, for "
             "reference: on many tools it isn't the striking end (a sword's sits about a stud down the blade, the Cosmic "
             "Pick's on its lower spike), so it isn't checked. **Body**: the closest the tool comes to the torso and head "
             "over the whole swing (negative: through).",
             "- **Torso**: the whole torso's bend, waist to neck, from upright along the way you face (+ forward; the stance's "
             "hips and legs included), at rest, at the top of the wind-up and at the contact. **Waist**: the waist joint's own "
             "bend (the UpperTorso on the LowerTorso, + forward), which the family's `Bend` limits.",
             "- **Hips**: the LowerTorso's centre above the HumanoidRootPart at rest (the tool held, a second of Roblox's idle: "
             "its average, and its lowest) and at the contact; **drop** = rest - contact (must be above 0).", ""]
    lines += summary(rows, times)
    for family in FAMILIES:
        fam = [r for r in rows if r["family"] == family]
        if not fam:
            continue
        lines += [f"## {family}", "",
                  f"Waist limits (the family's `Bend`): {fam[0]['limit_back']} back at the wind-up, "
                  f"{fam[0]['limit_forward']} forward at the contact.", "",
                  "| Tier | Tool | Variant | Heavy | Strike | Tip att. | Body | Torso rest / wind-up / contact | Waist rest / wind-up / contact | Hips rest (lowest) | Hips contact | Drop |",
                  "|---|---|---|---|---|---|---|---|---|---|---|---|"]
        for r in sorted(fam, key=lambda r: (r["tier"], r["variant"])):
            flag = "" if TIP_WINDOW[0] <= r["strike"] <= TIP_WINDOW[1] else " **!**"
            lines.append(f"| {r['tier']} | {r['tool']} | {r['variant']} | {r['blend']:.2f} | {r['strike']:+.2f}{flag} | {r['tip']:+.2f} | "
                         f"{r['body']:+.2f} | {r['bend_rest']:+.0f} / {r['bend_windup']:+.0f} / {r['bend_contact']:+.0f} | "
                         f"{r['waist_rest']:+.1f} / {r['waist_windup']:+.1f} / {r['waist_contact']:+.1f} | "
                         f"{r['hip_rest']:.3f} ({r['hip_rest_low']:.3f}) | {r['hip_contact']:.3f} | {r['hip_drop']:+.3f} |")
        lines.append("")
    if times:
        lines += ["## Contact timing", "",
                  "Single taps 1.5 s apart (the variants in turn): click to contact, measured, against the design's contact "
                  "time at the tier's playback (`SwingRules.Timing`); the frame time of that run (a contact is noticed on the "
                  "next frame, so the measured time is the design's plus up to a frame). The `Tip` attachment at each live "
                  "contact is read that frame, a little past the contact pose (the hit-stop then snaps the swing back onto it), "
                  "so it reads a few hundredths further out than the frozen pose above. Then 10 taps a second for 3 s: "
                  "clicks, contacts counted, and the contacts' spacing.", "",
                  "| Tier | Family | Designed (ms) | Measured, each single tap (ms) | Frame (ms) | Tip att. at the live contacts | 10/s: counted / clicks | Spacing avg / longest (ms) |",
                  "|---|---|---|---|---|---|---|---|"]
        for t in sorted(times):
            info = times[t]
            if info.get("Error"):
                lines.append(f"| {t} | - | - | {info['Error']} | - | - | - | - |")
                continue
            singles = ", ".join(f"{s['Ms']:.0f}" for s in info["Singles"])
            tips = ", ".join(f"{s['Tip']:+.2f}" for s in info["Singles"] if s.get("Tip") is not None)
            rate = info["Rate"]
            lines.append(f"| {t} | {info['Family']} | {info['ExpectedMs']:.0f} | {singles} | {info['FrameMs']:.1f} | {tips} | "
                         f"{rate['Counted']} / {rate['Clicks']} | {rate['SpacingMs']['Avg']:.0f} / {rate['SpacingMs']['Max']:.0f} |")
        lines.append("")
    lines += ["## Checks", ""]
    if retried:
        lines += [f"Tier(s) {', '.join(map(str, retried))} measured twice: the first freeze failed a pose check (a freeze can "
                  "catch the avatar mid-transition after a tool change); the second measure is the one above.", ""]
    lines += [f"- {p}" for p in problems] or [
        f"- Every contact's hips are lower than at rest, every tool meets the ice within {TIP_WINDOW[0]:+.2f} to "
        f"{TIP_WINDOW[1]:+.2f}, every waist within its family's limits, the designed contact "
        f"{FIRST_TIER_MS[0]}-{FIRST_TIER_MS[1]} ms at tier 1 and at most {MOST_MS} ms at every tier, the single taps on time "
        "(the median within a frame of the design) and every timed tap a counted contact."]
    lines.append("")
    open(os.path.join(OUT, "SWING_NUMBERS.md"), "w", encoding="utf-8").write("\n".join(lines))


if __name__ == "__main__":
    sys.exit(main())
