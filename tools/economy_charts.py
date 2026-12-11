"""The first 2 hours' economy: tables and charts from the sim's --first2h runs (docs/ECONOMY_FIRST_2_HOURS.md).

    python tools/economy_sim.py --first2h --out=PATH      (Studio open in Edit mode: the real config and rules)
    python tools/economy_charts.py PATH [OUTDIR]          (default OUTDIR docs/economy_first_2h)

Prints markdown tables and writes PNG charts (Pillow only). Every scenario is 3 seeds; numbers are their mean
(min-max where it matters). Chart colours: the dataviz skill's reference palette, slots 1-3, in fixed order.
"""
import json
import math
import os
import statistics
import sys

from PIL import Image, ImageDraw, ImageFont

RATES = (4, 6, 10)
SEEDS = (1, 2, 3)
DRY = 180  # a stretch with nothing new bought for longer than this (seconds) is "dry"

# the reference palette (light): categorical slots 1-3, ink, gridline, baseline, surface
SERIES = ("#257de0", "#f47230", "#00b894")
INK, INK2, GRID, AXIS, SURFACE = "#191919", "#666666", "#e7e7e7", "#c2c2c2", "#ffffff"
FONT_DIR = "C:/Windows/Fonts"


def font(size, bold=False):
    for name in (("segoeuib.ttf" if bold else "segoeui.ttf"), "arial.ttf"):
        try:
            return ImageFont.truetype(os.path.join(FONT_DIR, name), size)
        except OSError:
            continue
    return ImageFont.load_default()


def load(path):
    with open(path, encoding="utf-8") as handle:
        runs = json.load(handle)
    table = {}
    for run in runs:
        table[(run["streak"], run["auto"], run["rate"], run["seed"])] = run
    return table


def first(run, kind, detail=None):
    for event in run["events"]:
        if event["kind"] == kind and (detail is None or event["detail"] == detail):
            return event["t"]
    return None


def rebirth_times(run):
    return [e["t"] for e in run["events"] if e["kind"] == "Rebirth"]


def tool_at(run, seconds):
    best = 1
    for e in run["events"]:
        if e["kind"] == "Tool" and e["t"] <= seconds:
            best = max(best, e["detail"])
    return best


def all_time_earned(run):
    """(minutes, crystals earned in every run so far) per sample: a run's own total resets at its rebirth."""
    out, offset, last_earned, last_rebirths = [], 0.0, 0.0, 0
    for sample in run["samples"]:
        if sample[6] > last_rebirths:
            offset += last_earned
            last_rebirths = sample[6]
        last_earned = sample[4]
        out.append((sample[0] / 60, offset + sample[4]))
    return out


def gaps(run):
    out = []
    reb = rebirth_times(run)
    for a, b in run["gaps"]:
        level = None
        for s in run["samples"]:
            if s[0] <= a:
                level = s[1]
        out.append({"from": a, "to": b, "minutes": (b - a) / 60, "run": 1 + sum(1 for t in reb if t <= a), "level": level})
    return out


def mean(values):
    values = [v for v in values if v is not None]
    return statistics.mean(values) if values else None


def mmss(seconds):
    if seconds is None:
        return "-"
    seconds = int(round(seconds))
    return f"{seconds // 60}:{seconds % 60:02d}"


NEW_THINGS = ("Upgrade", "NewBuilding", "Tool", "StationTier", "Layer", "NewCreature", "Rebirth", "FirstRescue")


def quiet(run, horizon=7200):
    """Stretches over DRY seconds with nothing new at all: nothing bought, no new creature, layer or rebirth."""
    times = sorted({0.0, *[e["t"] for e in run["events"] if e["kind"] in NEW_THINGS], float(horizon)})
    return [(a, b) for a, b in zip(times, times[1:]) if b - a > DRY]


def spread(values, fmt=mmss):
    values = [v for v in values if v is not None]
    if not values:
        return "not reached"
    if len(values) < len(SEEDS):
        return f"{fmt(mean(values))} ({len(values)} of {len(SEEDS)} runs)"
    if max(values) - min(values) < 1e-9:
        return fmt(values[0])
    return f"{fmt(mean(values))} ({fmt(min(values))}-{fmt(max(values))})"


# Tables -----------------------------------------------------------------------------------------------

def tables(data):
    lines = []
    for streak in (True, False):
        lines.append(f"\n### Milestones, Rhythm Streak {'on' if streak else 'off'} (mean of 3 runs, min-max)\n")
        header = ["Taps/s", "Auto Pick", "First rescue", "First building", "Tool at 15 min", "Layer 2", "Layer 3",
                  "Layer 4 (rebirth ready)", "First rebirth", "Rebirths in 2 h", "Rescues in 2 h"]
        lines.append("| " + " | ".join(header) + " |")
        lines.append("|" + "---|" * len(header))
        for rate in RATES:
            for auto in (0, 2):
                runs = [data[(streak, auto, rate, seed)] for seed in SEEDS]
                firsts = [rebirth_times(r)[0] if rebirth_times(r) else None for r in runs]
                row = [str(rate), "yes" if auto else "no",
                       spread([first(r, "FirstRescue") for r in runs]),
                       spread([first(r, "NewBuilding", "IcePickPost") for r in runs]),
                       spread([tool_at(r, 900) for r in runs], lambda v: f"{v:.1f}".rstrip("0").rstrip(".")),
                       spread([first(r, "Layer", 2) for r in runs]),
                       spread([first(r, "Layer", 3) for r in runs]),
                       spread([first(r, "Layer", 4) for r in runs]),
                       spread(firsts),
                       spread([r["rebirths"] for r in runs], lambda v: f"{v:.1f}".rstrip("0").rstrip(".")),
                       spread([r["rescues"] for r in runs], lambda v: f"{v:.0f}")]
                lines.append("| " + " | ".join(row) + " |")
    # dry stretches
    lines.append("\n### Stretches over 3 minutes with nothing new to buy (Rhythm Streak on)\n")
    lines.append("| Taps/s | Auto Pick | Stretches (per run) | Minutes in them (per run) | Longest | In which run (after N rebirths) | Nothing new at all (no purchase, creature, layer): minutes, longest |")
    lines.append("|---|---|---|---|---|---|---|")
    for rate in RATES:
        for auto in (0, 2):
            all_gaps = [gaps(data[(True, auto, rate, seed)]) for seed in SEEDS]
            count = mean([len(g) for g in all_gaps])
            minutes = mean([sum(x["minutes"] for x in g) for g in all_gaps])
            longest = max((x["minutes"] for g in all_gaps for x in g), default=0)
            which = sorted({x["run"] - 1 for g in all_gaps for x in g})
            quiets = [quiet(data[(True, auto, rate, seed)]) for seed in SEEDS]
            quiet_minutes = mean([sum(b - a for a, b in q) / 60 for q in quiets])
            quiet_longest = max(((b - a) / 60 for q in quiets for a, b in q), default=0)
            lines.append(f"| {rate} | {'yes' if auto else 'no'} | {count:.1f} | {minutes:.1f} | {longest:.1f} min | "
                         f"{', '.join(str(w) for w in which) if which else '-'} | {quiet_minutes:.1f}, {quiet_longest:.1f} min |")
    # every stretch, with its level
    lines.append("\n### Every dry stretch (Rhythm Streak on)\n")
    lines.append("| Taps/s | Auto Pick | Seed | From | Minutes | Run (rebirths before it) | Block level at its start |")
    lines.append("|---|---|---|---|---|---|---|")
    for rate in RATES:
        for auto in (0, 2):
            for seed in SEEDS:
                for g in gaps(data[(True, auto, rate, seed)]):
                    lines.append(f"| {rate} | {'yes' if auto else 'no'} | {seed} | {mmss(g['from'])} | {g['minutes']:.1f} | {g['run'] - 1} | {g['level']} |")
    # the streak's effect
    lines.append("\n### The Rhythm Streak's effect (no Auto Pick)\n")
    lines.append("| Taps/s | First rebirth, streak on | First rebirth, streak off | Rebirths in 2 h, on | Rebirths in 2 h, off | Dry minutes per run, on | off |")
    lines.append("|---|---|---|---|---|---|---|")
    for rate in RATES:
        cells = []
        for streak in (True, False):
            runs = [data[(streak, 0, rate, seed)] for seed in SEEDS]
            cells.append(spread([rebirth_times(r)[0] if rebirth_times(r) else None for r in runs]))
        for streak in (True, False):
            runs = [data[(streak, 0, rate, seed)] for seed in SEEDS]
            cells.append(f"{mean([r['rebirths'] for r in runs]):.1f}")
        for streak in (True, False):
            cells.append(f"{mean([sum(x['minutes'] for x in gaps(data[(streak, 0, rate, seed)])) for seed in SEEDS]):.1f}")
        lines.append(f"| {rate} | " + " | ".join(cells) + " |")
    # the buildings and tools of the first run
    lines.append("\n### When each building is first bought (Rhythm Streak on, no Auto Pick)\n")
    buildings = []
    for e in data[(True, 0, 4, 1)]["events"]:
        if e["kind"] == "NewBuilding" and e["detail"] not in buildings:
            buildings.append(e["detail"])
    for rate in RATES:
        for e in data[(True, 0, rate, 1)]["events"]:
            if e["kind"] == "NewBuilding" and e["detail"] not in buildings:
                buildings.append(e["detail"])
    lines.append("| Building | " + " | ".join(f"{r} taps/s" for r in RATES) + " |")
    lines.append("|---|" + "---|" * len(RATES))
    for building in buildings:
        cells = [spread([first(data[(True, 0, rate, seed)], "NewBuilding", building) for seed in SEEDS]) for rate in RATES]
        lines.append(f"| {building} | " + " | ".join(cells) + " |")
    lines.append("\n### Best tool reached (Rhythm Streak on, no Auto Pick; mean of 3 runs)\n")
    marks = (300, 600, 900, 1800, 3600, 7200)
    lines.append("| Taps/s | " + " | ".join(f"{m // 60} min" for m in marks) + " |")
    lines.append("|---|" + "---|" * len(marks))
    for rate in RATES:
        cells = [f"{mean([tool_at(data[(True, 0, rate, seed)], m) for seed in SEEDS]):.1f}".rstrip("0").rstrip(".") for m in marks]
        lines.append(f"| {rate} | " + " | ".join(cells) + " |")
    return "\n".join(lines)


# Charts -----------------------------------------------------------------------------------------------

S = 2  # drawn at 2x, then halved for smooth edges


class Canvas:
    def __init__(self, width, height):
        self.width, self.height = width, height
        self.image = Image.new("RGB", (width * S, height * S), SURFACE)
        self.draw = ImageDraw.Draw(self.image)

    def text(self, xy, words, size=13, fill=INK2, bold=False, anchor="la"):
        self.draw.text((xy[0] * S, xy[1] * S), words, fill=fill, font=font(size * S, bold), anchor=anchor)

    def line(self, points, fill, width=1):
        self.draw.line([(x * S, y * S) for x, y in points], fill=fill, width=max(1, int(width * S)), joint="curve")

    def dot(self, xy, r, fill):
        x, y = xy[0] * S, xy[1] * S
        ring = (r + 2) * S
        self.draw.ellipse((x - ring, y - ring, x + ring, y + ring), fill=SURFACE)
        self.draw.ellipse((x - r * S, y - r * S, x + r * S, y + r * S), fill=fill)

    def bar(self, x0, y0, x1, y1, fill):
        # rounded 4 px at the data end (the top), square at the baseline
        r = 4 * S
        box = (x0 * S, y0 * S, x1 * S, y1 * S)
        if box[3] - box[1] < r * 2:
            self.draw.rectangle(box, fill=fill)
            return
        self.draw.rounded_rectangle(box, radius=r, fill=fill)
        self.draw.rectangle((box[0], box[1] + r, box[2], box[3]), fill=fill)

    def save(self, path):
        self.image.resize((self.width, self.height), Image.LANCZOS).save(path)


def nice_ticks(top, count=5):
    raw = top / count
    magnitude = 10 ** math.floor(math.log10(raw))
    for step in (1, 2, 2.5, 5, 10):
        if raw <= step * magnitude:
            step *= magnitude
            break
    ticks = [0.0]
    while ticks[-1] < top - 1e-9:
        ticks.append(ticks[-1] + step)
    return ticks


def compact(value):
    if value >= 1e12:
        return f"{value / 1e12:g}T"
    if value >= 1e9:
        return f"{value / 1e9:g}B"
    if value >= 1e6:
        return f"{value / 1e6:g}M"
    if value >= 1e3:
        return f"{value / 1e3:g}K"
    return f"{value:g}"


def legend(canvas, x, y, entries, swatch=False):
    for label, colour in entries:
        if swatch:
            canvas.draw.rounded_rectangle(((x + 3) * S, (y + 3) * S, (x + 15) * S, (y + 15) * S), radius=2 * S, fill=colour)
        else:
            canvas.line([(x, y + 8), (x + 18, y + 8)], colour, 2)
        canvas.text((x + 24, y), label, 13, INK2)
        x += 34 + font(13).getlength(label)


def line_panels(path, title, subtitle, panels, y_label, log=False, x_max=120):
    """panels: [(panel title, [(series label, colour, [(minutes, value)...])])]; one shared y scale."""
    width, height = 1080, 430
    canvas = Canvas(width, height)
    canvas.text((24, 18), title, 18, INK, True)
    canvas.text((24, 44), subtitle, 13, INK2)
    entries = [(label, colour) for label, colour, _ in panels[0][1]]
    legend(canvas, 24, 68, entries)
    values = [v for _, series in panels for _, _, pts in series for _, v in pts if v and v > 0]
    if log:
        lo, hi = math.floor(math.log10(min(values))), math.ceil(math.log10(max(values)))
        ticks = list(range(lo, hi + 1, max(1, (hi - lo) // 5)))
        scale = lambda v: (math.log10(max(v, 10 ** lo)) - lo) / (hi - lo)
        tick_labels = [(scale(10 ** t), compact(10 ** t)) for t in ticks]
    else:
        ticks = nice_ticks(max(values))
        scale = lambda v: v / ticks[-1]
        tick_labels = [(scale(t), f"{t:g}") for t in ticks]
    gap = 28
    left, top, bottom = 64, 122, height - 46
    panel_w = (width - left - 20 - gap * (len(panels) - 1)) / len(panels)
    for index, (name, series) in enumerate(panels):
        x0 = left + index * (panel_w + gap)
        x1 = x0 + panel_w
        canvas.text((x0, top - 10), name, 13, INK, True, anchor="ld")
        for frac, label in tick_labels:
            y = bottom - frac * (bottom - top - 8)
            canvas.line([(x0, y), (x1, y)], GRID, 1)
            if index == 0:
                canvas.text((x0 - 8, y), label, 12, INK2, anchor="rm")
        canvas.line([(x0, bottom), (x1, bottom)], AXIS, 1)
        for m in range(0, x_max + 1, 30):
            x = x0 + m / x_max * panel_w
            canvas.text((x, bottom + 8), f"{m}", 12, INK2, anchor="ma")
        for label, colour, pts in series:
            coords = [(x0 + m / x_max * panel_w, bottom - scale(v) * (bottom - top - 8)) for m, v in pts if v is not None and (v > 0 or not log)]
            if len(coords) > 1:
                canvas.line(coords, colour, 2)
                canvas.dot(coords[-1], 4, colour)
    canvas.text((left + (width - left - 20) / 2, height - 18), "minutes played", 12, INK2, anchor="ma")
    canvas.save(path)


def grouped_bars(path, title, subtitle, groups, series, values, unit, note=None):
    """groups: x labels; series: [(label, colour)]; values[g][s] = number."""
    width, height = 720, 420 if note else 400
    canvas = Canvas(width, height)
    canvas.text((24, 18), title, 18, INK, True)
    canvas.text((24, 44), subtitle, 13, INK2)
    legend(canvas, 24, 68, [(label, colour) for label, colour in series], swatch=True)
    top_value = max(v for row in values for v in row)
    ticks = nice_ticks(top_value * 1.12)
    left, top, bottom, right = 64, 112, height - (70 if note else 50), width - 24
    for t in ticks:
        y = bottom - t / ticks[-1] * (bottom - top)
        canvas.line([(left, y), (right, y)], GRID, 1)
        canvas.text((left - 8, y), f"{t:g}", 12, INK2, anchor="rm")
    canvas.line([(left, bottom), (right, bottom)], AXIS, 1)
    band = (right - left) / len(groups)
    bar_w = min(24, band / (len(series) + 1.5))
    for g, label in enumerate(groups):
        centre = left + band * (g + 0.5)
        start = centre - (bar_w * len(series) + 2 * (len(series) - 1)) / 2
        for s, (_, colour) in enumerate(series):
            v = values[g][s]
            x0 = start + s * (bar_w + 2)
            y = bottom - v / ticks[-1] * (bottom - top)
            canvas.bar(x0, y, x0 + bar_w, bottom, colour)
            canvas.text((x0 + bar_w / 2, y - 4), f"{v:.1f}" if v < 100 else f"{v:.0f}", 12, INK, anchor="md")
        canvas.text((centre, bottom + 8), label, 13, INK2, anchor="ma")
    if note:
        canvas.text((24, height - 20), note, 12, INK2)
    canvas.save(path)


def charts(data, outdir):
    os.makedirs(outdir, exist_ok=True)
    # A. block level over time: one panel per tap rate, with and without Auto Pick (seed 1, streak on)
    panels = []
    for rate in RATES:
        series = []
        for auto, colour, label in ((0, SERIES[0], "without Auto Pick"), (2, SERIES[1], "with Auto Pick")):
            run = data[(True, auto, rate, 1)]
            series.append((label, colour, [(s[0] / 60, s[1]) for s in run["samples"]]))
        panels.append((f"{rate} taps a second", series))
    line_panels(os.path.join(outdir, "level_over_time.png"), "Block level over the first 2 hours",
                "Each drop is a rebirth (back to level 1). One run each (seed 1), Rhythm Streak on. At 10 taps a second Auto Pick adds nothing (the cap): its two lines are one.",
                panels, "block level")
    # B. crystals earned: one panel without, one with Auto Pick; a line per tap rate (geometric mean of 3 seeds)
    panels = []
    for auto, name in ((0, "without Auto Pick"), (2, "with Auto Pick")):
        series = []
        for rate, colour in zip(RATES, SERIES):
            curves = [all_time_earned(data[(True, auto, rate, seed)]) for seed in SEEDS]
            pts = []
            for i, (minutes, _) in enumerate(curves[0]):
                vals = [c[i][1] for c in curves if i < len(c) and c[i][1] > 0]
                pts.append((minutes, math.exp(mean([math.log(v) for v in vals])) if len(vals) == len(curves) else None))
            series.append((f"{rate} taps/s", colour, pts))
        panels.append((name, series))
    line_panels(os.path.join(outdir, "crystals_earned.png"), "Crystals earned since joining (every run added up), log scale",
                "Geometric mean of 3 runs, sampled every minute, Rhythm Streak on.", panels, "crystals earned", log=True)
    # C. dry minutes
    values = []
    for rate in RATES:
        row = []
        for auto in (0, 2):
            row.append(mean([sum(x["minutes"] for x in gaps(data[(True, auto, rate, seed)])) for seed in SEEDS]))
        values.append(row)
    grouped_bars(os.path.join(outdir, "dry_minutes.png"), "Minutes with nothing new to buy, per 2 hours",
                 "Stretches over 3 minutes (mean of 3 runs), Rhythm Streak on. Every one starts past level 31.",
                 [f"{r} taps/s" for r in RATES], [("without Auto Pick", SERIES[0]), ("with Auto Pick", SERIES[1])], values, "minutes",
                 note="All come after a rebirth is ready: the sim rebirths only once a block takes over 4 minutes to break.")
    # D. the streak and the first rebirth's level (layer 4)
    values = []
    for rate in RATES:
        row = []
        for streak in (True, False):
            row.append(mean([first(data[(streak, 0, rate, seed)], "Layer", 4) / 60 for seed in SEEDS]))
        values.append(row)
    grouped_bars(os.path.join(outdir, "streak_rebirth_ready.png"), "Minutes until a rebirth is ready (layer 4)",
                 "With and without the Rhythm Streak, no Auto Pick (mean of 3 runs).",
                 [f"{r} taps/s" for r in RATES], [("streak on", SERIES[0]), ("streak off", SERIES[1])], values, "minutes")


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(2)
    data = load(sys.argv[1])
    outdir = sys.argv[2] if len(sys.argv) > 2 else os.path.join("docs", "economy_first_2h")
    print(tables(data))
    charts(data, outdir)
    print(f"\ncharts written to {outdir}")


if __name__ == "__main__":
    main()
