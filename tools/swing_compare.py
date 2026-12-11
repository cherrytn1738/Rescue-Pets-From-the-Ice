"""swing_compare.py - puts a "before" and an "after" set of swing recordings side by side.

    python tools/swing_compare.py BEFORE_DIR AFTER_DIR [--out DIR] [--note "what differs between the two"] [--numbers-only]

BEFORE_DIR and AFTER_DIR are two `tools/record_swings.py record` outputs (each take's _sheet.png, _025x.mp4 and the
swings_<label>_summary.json). For every take found in both (pick_single, pick_fast12, ...) it writes into --out
(default AFTER_DIR):
  <take>_before_after_sheet.png   the two contact sheets side by side, BEFORE on the left
  <take>_before_after_025x.mp4    the two 0.25x videos side by side, in step (each starts 0.5 s before its first tap;
                                  the shorter one holds its last frame)
  BEFORE_AFTER.md                 the measured numbers of both, per take
"""
import argparse, json, os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from record_video_shots import ffmpeg_exe  # noqa: E402

LABEL_H = 56
BEFORE_COLOUR, AFTER_COLOUR = (235, 110, 90), (90, 215, 120)
BACKGROUND = (18, 22, 30)


def font(size):
    from PIL import ImageFont
    for name in ("arialbd.ttf", "arial.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default()


def labels(widths, gap, names, height=LABEL_H):
    """A strip with a coloured name over each column."""
    from PIL import Image, ImageDraw
    strip = Image.new("RGB", (sum(widths) + gap * (len(widths) - 1), height), BACKGROUND)
    draw = ImageDraw.Draw(strip)
    x = 0
    for width, (text, colour) in zip(widths, names):
        draw.rectangle([x, height - 6, x + width - 1, height - 1], fill=colour)
        draw.text((x + width // 2, (height - 6) // 2), text, font=font(34), fill=colour, anchor="mm")
        x += width + gap
    return strip


def sheet(before, after, out):
    from PIL import Image
    a, b = Image.open(before).convert("RGB"), Image.open(after).convert("RGB")
    gap = 24
    head = labels([a.width, b.width], gap, [("BEFORE", BEFORE_COLOUR), ("AFTER", AFTER_COLOUR)])
    canvas = Image.new("RGB", (head.width, LABEL_H + max(a.height, b.height)), BACKGROUND)
    canvas.paste(head, (0, 0))
    canvas.paste(a, (0, LABEL_H))
    canvas.paste(b, (a.width + gap, LABEL_H))
    canvas.save(out, optimize=True)


def probe(video):
    """(width, height, seconds) of a video, from ffmpeg's own report."""
    text = subprocess.run([ffmpeg_exe(), "-hide_banner", "-i", video], capture_output=True, text=True).stderr
    import re
    size = re.search(r"Video: .*?, (\d+)x(\d+)", text)
    duration = re.search(r"Duration: (\d+):(\d+):([\d.]+)", text)
    h, m, s = duration.groups()
    return int(size.group(1)), int(size.group(2)), int(h) * 3600 + int(m) * 60 + float(s)


def video(before, after, out, scratch):
    from PIL import Image
    wa, ha, da = probe(before)
    wb, hb, db = probe(after)
    height = max(ha, hb) // 2 * 2
    widths = [round(w * height / h / 2) * 2 for w, h in ((wa, ha), (wb, hb))]
    gap = 16
    strip = labels(widths, gap, [("BEFORE", BEFORE_COLOUR), ("AFTER", AFTER_COLOUR)])
    strip_path = os.path.join(scratch, "labels.png")
    strip.save(strip_path)
    total = widths[0] + widths[1] + gap
    graph = (
        f"[0:v]scale={widths[0]}:{height},setsar=1,tpad=stop=-1:stop_mode=clone[a];"
        f"[1:v]scale={widths[1]}:{height},setsar=1,tpad=stop=-1:stop_mode=clone[b];"
        f"[a]pad={widths[0] + gap}:{height}:0:0:color=0x12161e[ap];"
        f"[ap][b]hstack=inputs=2[ab];"
        f"[2:v]scale={total}:{LABEL_H},setsar=1[l];"
        f"[l][ab]vstack=inputs=2:shortest=1,format=yuv420p[v]"
    )
    subprocess.run([ffmpeg_exe(), "-v", "error", "-y", "-i", before, "-i", after, "-loop", "1", "-framerate", "60",
                    "-i", strip_path, "-filter_complex", graph, "-map", "[v]", "-t", f"{max(da, db):.3f}", "-r", "60",
                    "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-movflags", "+faststart", out], check=True)
    os.remove(strip_path)


def first(values):
    return values[0] if values else None


def fmt(value, unit="", digits=0):
    if value is None:
        return "-"
    return f"{value:.{digits}f}{unit}"


def numbers(before, after, takes, note=None):
    """A markdown table per take: what each recording measured."""
    lines = ["# Swings: before and after", ""] + ([note, ""] if note else []) + [
             "Measured from the game's own per-frame logs (tools/record_swings.py). Tip-ice: the tool's Tip, signed "
             "distance to the ice block's surface (studs; under 0 = inside the ice). Closest: the first swing's nearest "
             "point to the ice, and when after the tap. Arc: the tool head's turn from the top of the wind-up to that point. "
             "Bend: the torso (waist to neck) from its rest; hips tilt: the pelvis's forward tilt (the stances turn, roll "
             "and drop the hips but never tilt them, so it shows 0: their turn and drop measured in Play are in "
             "HIPS_IN_PLAY.md, when there is one).", ""]
    for take in takes:
        b, a = before[take], after[take]
        lines += [f"## {take} ({a.get('tool') or b.get('tool')}, tier {a['tier']})", "",
                  "| | before | after |", "|---|---|---|"]

        def row(name, f):
            lines.append(f"| {name} | {f(b)} | {f(a)} |")
        row("taps", lambda s: str(len(s["taps_ms"])))
        row("contacts counted", lambda s: str(len(s["contacts_ms"])) if "contacts_ms" in s else "not logged")
        if len(b["taps_ms"]) == 1:  # (at 12 taps a second the next tap comes before the contact: per swing it means little)
            row("closest tip-ice", lambda s: fmt(first(s["closest_studs"]), " studs", 2))
            row("closest at", lambda s: fmt(first(s["closest_ms_after_tap"]), " ms"))
            row("chips at", lambda s: fmt(first(s["chips_ms_after_tap"]), " ms"))
            row("arc", lambda s: fmt(s["arcs"][0]["strike_arc_deg"], " deg"))
            row("top of the wind-up at", lambda s: fmt(s["arcs"][0]["windup_ms"], " ms"))
        else:
            def median(values):
                values = sorted(v for v in values if v is not None)
                return values[len(values) // 2] if values else None
            row("every swing: median closest tip-ice", lambda s: fmt(median(s["closest_studs"]), " studs", 2))
            row("every swing: swings within 0.3 of the ice", lambda s: f"{sum(1 for v in s['closest_studs'] if v <= 0.3)} of {len(s['closest_studs'])}")
            row("every swing: median arc", lambda s: fmt(median([x["strike_arc_deg"] for x in s["arcs"]]), " deg"))
        row("torso bend forward / back", lambda s: f"{fmt(s['max_forward_bend_deg'], ' deg')} / {fmt(s['max_back_bend_deg'], ' deg')}")
        row("hips tilt forward", lambda s: fmt(s["max_hip_bend_deg"], " deg"))
        row("capture frames dropped", lambda s: str(s["capture_frames_dropped"]))
        lines.append("")
    return "\n".join(lines)


def ordered(before, after):
    """The takes found in both sets, family by family (pick, hammer, axe, sword, spear)."""
    order = ["pick", "hammer", "axe", "sword", "spear"]
    return sorted((t for t in after if t in before),
                  key=lambda t: (order.index(after[t]["family"]) if after[t]["family"] in order else 9, t))


def summary_of(folder):
    found = [n for n in os.listdir(folder) if n.startswith("swings_") and n.endswith("_summary.json")]
    if len(found) != 1:
        sys.exit(f"{folder}: expected one swings_<label>_summary.json, found {found}")
    return json.load(open(os.path.join(folder, found[0])))


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("before")
    parser.add_argument("after")
    parser.add_argument("--out")
    parser.add_argument("--note", help="a line under the title of BEFORE_AFTER.md")
    parser.add_argument("--numbers-only", action="store_true", help="only BEFORE_AFTER.md (no sheets or videos)")
    options = parser.parse_args()
    out = options.out or options.after
    os.makedirs(out, exist_ok=True)
    before, after = summary_of(options.before), summary_of(options.after)
    takes = ordered(before, after)
    if options.numbers_only:
        write_numbers(out, before, after, takes, options.note)
        return
    for take in takes:
        sheet(os.path.join(options.before, f"{take}_sheet.png"), os.path.join(options.after, f"{take}_sheet.png"),
              os.path.join(out, f"{take}_before_after_sheet.png"))
        video(os.path.join(options.before, f"{take}_025x.mp4"), os.path.join(options.after, f"{take}_025x.mp4"),
              os.path.join(out, f"{take}_before_after_025x.mp4"), out)
        print(take, "done", flush=True)
    write_numbers(out, before, after, takes, options.note)


def write_numbers(out, before, after, takes, note=None):
    with open(os.path.join(out, "BEFORE_AFTER.md"), "w", encoding="utf-8") as handle:
        handle.write(numbers(before, after, takes, note))
    print("BEFORE_AFTER.md written")


if __name__ == "__main__":
    main()
