# Swings in numbers

Measured in Studio by `python tools/swing_numbers.py` (no video): each tier standing at its strike distance, its swing (the tier's blend of the light and heavy poses, with the stance) frozen at the top of the wind-up and at the contact, and real taps timed. Distances in studs, angles in degrees.

- **Strike**: where the tool meets the ice at the contact: its nearest point to the ice's surface, with the tool's real shape (negative: into the ice, positive: short of it). The design aims this point (the striking end: a pick's spike, a blade's edge) at the face. Target -0.25 to +0.05. **Tip att.**: the tool's `Tip` attachment's distance, for reference: on many tools it isn't the striking end (a sword's sits about a stud down the blade, the Cosmic Pick's on its lower spike), so it isn't checked. **Body**: the closest the tool comes to the torso and head over the whole swing (negative: through).
- **Torso**: the whole torso's bend, waist to neck, from upright along the way you face (+ forward; the stance's hips and legs included), at rest, at the top of the wind-up and at the contact. **Waist**: the waist joint's own bend (the UpperTorso on the LowerTorso, + forward), which the family's `Bend` limits.
- **Hips**: the LowerTorso's centre above the HumanoidRootPart at rest (the tool held, a second of Roblox's idle: its average, and its lowest) and at the contact; **drop** = rest - contact (must be above 0).

## Summary

Per family, every tier and variant measured: the range of each number.

| Family | Tiers | Strike | Waist wind-up (limit back) | Waist contact (limit forward) | Hips drop | Designed contact (ms) | Measured single taps (ms) | 10/s counted |
|---|---|---|---|---|---|---|---|---|
| Pick | 1, 4, 11, 17 | -0.05 to +0.14 | -11.1 to -8.0 (12) | +5.0 (6) | +0.039 to +0.059 | 75 to 114 | 83 to 119 | 111 / 111 |
| Hammer | 2, 7, 12, 16 | -0.05 to -0.04 | -14.4 to -12.1 (15) | +7.0 (8) | +0.008 to +0.074 | 93 to 134 | 100 to 152 | 112 / 112 |
| Axe | 3, 8, 14, 20 | -0.06 to +0.15 | -3.6 to -3.1 (4) | +4.0 (5) | +0.004 to +0.063 | 74 to 113 | 83 to 118 | 112 / 112 |
| Sword | 5, 10, 13, 18, 19 | -0.19 to +0.10 | -2.4 to -1.6 (3) | +2.3 to +3.2 (4) | +0.032 to +0.046 | 68 to 95 | 82 to 102 | 139 / 139 |
| Spear | 6, 9, 15 | -0.05 to -0.05 | -6.0 to -5.3 (6) | +6.0 to +7.0 (7) | +0.050 to +0.063 | 76 to 94 | 83 to 101 | 84 / 84 |

## Pick

Waist limits (the family's `Bend`): 12 back at the wind-up, 6 forward at the contact.

| Tier | Tool | Variant | Heavy | Strike | Tip att. | Body | Torso rest / wind-up / contact | Waist rest / wind-up / contact | Hips rest (lowest) | Hips contact | Drop |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Wooden Pick | FromLeft | 0.00 | -0.05 | +0.10 | +0.40 | +0 / -8 / +5 | +0.5 / -8.0 / +5.0 | -0.757 (-0.758) | -0.796 | +0.039 |
| 1 | Wooden Pick | FromRight | 0.00 | -0.05 | +0.03 | +0.51 | +0 / -9 / +5 | +0.5 / -9.0 / +5.0 | -0.757 (-0.758) | -0.796 | +0.039 |
| 1 | Wooden Pick | Overhead | 0.00 | -0.05 | +0.07 | +0.51 | +0 / -10 / +5 | +0.5 / -10.0 / +5.0 | -0.757 (-0.758) | -0.796 | +0.039 |
| 4 | Iron Pick | FromLeft | 0.18 | -0.05 | -0.04 | +0.33 | +1 / -8 / +5 | +1.0 / -8.2 / +5.0 | -0.750 (-0.754) | -0.799 | +0.049 |
| 4 | Iron Pick | FromRight | 0.18 | -0.04 | -0.02 | +0.47 | +1 / -9 / +5 | +1.0 / -9.2 / +5.0 | -0.750 (-0.754) | -0.799 | +0.049 |
| 4 | Iron Pick | Overhead | 0.18 | -0.05 | -0.03 | +0.47 | +1 / -10 / +5 | +1.0 / -10.2 / +5.0 | -0.750 (-0.754) | -0.799 | +0.049 |
| 11 | Flame Pick | FromLeft | 0.59 | -0.05 | +0.18 | +0.38 | +1 / -8 / +5 | +0.9 / -8.6 / +5.0 | -0.751 (-0.754) | -0.805 | +0.054 |
| 11 | Flame Pick | FromRight | 0.59 | -0.01 | +0.13 | +0.47 | +1 / -10 / +5 | +0.9 / -9.7 / +5.0 | -0.751 (-0.754) | -0.805 | +0.054 |
| 11 | Flame Pick | Overhead | 0.59 | -0.03 | +0.14 | +0.47 | +1 / -11 / +5 | +0.9 / -10.7 / +5.0 | -0.751 (-0.754) | -0.805 | +0.054 |
| 17 | Cosmic Pick | FromLeft | 0.94 | -0.05 | +1.25 | +0.38 | +1 / -9 / +5 | +0.6 / -9.0 / +5.0 | -0.751 (-0.757) | -0.810 | +0.059 |
| 17 | Cosmic Pick | FromRight | 0.94 | +0.14 **!** | +1.19 | +0.45 | +1 / -10 / +5 | +0.6 / -10.1 / +5.0 | -0.751 (-0.757) | -0.810 | +0.059 |
| 17 | Cosmic Pick | Overhead | 0.94 | +0.04 | +1.21 | +0.46 | +1 / -11 / +5 | +0.6 / -11.1 / +5.0 | -0.751 (-0.757) | -0.810 | +0.059 |

## Hammer

Waist limits (the family's `Bend`): 15 back at the wind-up, 8 forward at the contact.

| Tier | Tool | Variant | Heavy | Strike | Tip att. | Body | Torso rest / wind-up / contact | Waist rest / wind-up / contact | Hips rest (lowest) | Hips contact | Drop |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 2 | Stone Hammer | Slam | 0.06 | -0.05 | +0.13 | +0.27 | +1 / -13 / +7 | +1.1 / -13.1 / +7.0 | -0.745 (-0.748) | -0.807 | +0.062 |
| 2 | Stone Hammer | SlamRight | 0.06 | -0.05 | +0.10 | +0.20 | +1 / -12 / +7 | +1.1 / -12.1 / +7.0 | -0.745 (-0.748) | -0.807 | +0.062 |
| 7 | Gold Hammer | Slam | 0.35 | -0.04 | +0.26 | +0.31 | +1 / -13 / +7 | +0.8 / -13.6 / +7.0 | -0.747 (-0.754) | -0.813 | +0.066 |
| 7 | Gold Hammer | SlamRight | 0.35 | -0.04 | +0.26 | +0.31 | +1 / -12 / +7 | +0.8 / -12.5 / +7.0 | -0.747 (-0.754) | -0.813 | +0.066 |
| 12 | Thunder Hammer | Slam | 0.65 | -0.05 | +0.34 | +0.31 | +0 / -14 / +7 | +0.3 / -14.0 / +7.0 | -0.811 (-0.815) | -0.819 | +0.008 |
| 12 | Thunder Hammer | SlamRight | 0.65 | -0.05 | +0.33 | +0.30 | +0 / -13 / +7 | +0.3 / -13.0 / +7.0 | -0.811 (-0.815) | -0.819 | +0.008 |
| 16 | Comet Hammer | Slam | 0.88 | -0.05 | +0.28 | +0.28 | +1 / -14 / +7 | +1.0 / -14.4 / +7.0 | -0.750 (-0.754) | -0.824 | +0.074 |
| 16 | Comet Hammer | SlamRight | 0.88 | -0.04 | +0.28 | +0.28 | +1 / -13 / +7 | +1.0 / -13.3 / +7.0 | -0.750 (-0.754) | -0.824 | +0.074 |

## Axe

Waist limits (the family's `Bend`): 4 back at the wind-up, 5 forward at the contact.

| Tier | Tool | Variant | Heavy | Strike | Tip att. | Body | Torso rest / wind-up / contact | Waist rest / wind-up / contact | Hips rest (lowest) | Hips contact | Drop |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 3 | Copper Axe | ChopLeft | 0.12 | -0.04 | +0.23 | +0.14 | +0 / -3 / +4 | +0.4 / -3.1 / +4.0 | -0.757 (-0.758) | -0.798 | +0.041 |
| 3 | Copper Axe | ChopRight | 0.12 | -0.05 | +0.14 | +0.62 | +0 / -3 / +4 | +0.4 / -3.1 / +4.0 | -0.757 (-0.758) | -0.798 | +0.041 |
| 8 | Crystal Axe | ChopLeft | 0.41 | -0.05 | +0.33 | +0.17 | +1 / -3 / +4 | +0.7 / -3.2 / +4.0 | -0.756 (-0.758) | -0.802 | +0.046 |
| 8 | Crystal Axe | ChopRight | 0.41 | -0.04 | +0.24 | +0.60 | +1 / -3 / +4 | +0.7 / -3.2 / +4.0 | -0.756 (-0.758) | -0.802 | +0.046 |
| 14 | Lava Axe | ChopLeft | 0.77 | -0.06 | +0.58 | +0.20 | +1 / -3 / +4 | +1.0 / -3.4 / +4.0 | -0.745 (-0.748) | -0.808 | +0.063 |
| 14 | Lava Axe | ChopRight | 0.77 | +0.15 **!** | +0.63 | +0.60 | +1 / -3 / +4 | +1.0 / -3.4 / +4.0 | -0.745 (-0.748) | -0.808 | +0.063 |
| 20 | Aurora Scythe | ChopLeft | 1.00 | -0.05 | +0.95 | +0.22 | +2 / -3 / +4 | +2.0 / -3.6 / +4.0 | -0.807 (-0.843) | -0.811 | +0.004 |
| 20 | Aurora Scythe | ChopRight | 1.00 | +0.12 **!** | +0.81 | +0.60 | +2 / -3 / +4 | +2.0 / -3.6 / +4.0 | -0.807 (-0.843) | -0.811 | +0.004 |

## Sword

Waist limits (the family's `Bend`): 3 back at the wind-up, 4 forward at the contact.

| Tier | Tool | Variant | Heavy | Strike | Tip att. | Body | Torso rest / wind-up / contact | Waist rest / wind-up / contact | Hips rest (lowest) | Hips contact | Drop |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 5 | Steel Sword | SlashLeft | 0.23 | +0.08 **!** | +0.95 | +0.14 | +0 / -1 / +2 | +0.4 / -1.6 / +2.4 | -0.754 (-0.758) | -0.787 | +0.033 |
| 5 | Steel Sword | SlashOverhead | 0.23 | -0.05 | +0.88 | +0.41 | +0 / -2 / +3 | +0.4 / -2.4 / +3.1 | -0.754 (-0.758) | -0.786 | +0.032 |
| 5 | Steel Sword | SlashRight | 0.23 | -0.19 | +0.72 | +0.21 | +0 / -2 / +2 | +0.4 / -1.7 / +2.4 | -0.754 (-0.758) | -0.788 | +0.034 |
| 10 | Diamond Sword | SlashLeft | 0.53 | +0.10 **!** | +1.28 | +0.20 | +0 / -2 / +2 | +0.4 / -1.7 / +2.4 | -0.754 (-0.758) | -0.790 | +0.036 |
| 10 | Diamond Sword | SlashOverhead | 0.53 | -0.02 | +1.31 | +0.38 | +0 / -2 / +3 | +0.4 / -2.4 / +3.1 | -0.754 (-0.758) | -0.789 | +0.035 |
| 10 | Diamond Sword | SlashRight | 0.53 | -0.19 | +1.09 | +0.20 | +0 / -2 / +2 | +0.4 / -1.8 / +2.4 | -0.754 (-0.758) | -0.791 | +0.037 |
| 13 | Aurora Blade | SlashLeft | 0.71 | +0.05 | +1.19 | +0.19 | +1 / -2 / +2 | +0.7 / -1.7 / +2.5 | -0.756 (-0.758) | -0.790 | +0.034 |
| 13 | Aurora Blade | SlashOverhead | 0.71 | +0.08 **!** | +1.23 | +0.38 | +1 / -2 / +3 | +0.7 / -2.3 / +3.2 | -0.756 (-0.758) | -0.789 | +0.033 |
| 13 | Aurora Blade | SlashRight | 0.71 | -0.15 | +1.00 | +0.24 | +1 / -2 / +2 | +0.7 / -1.8 / +2.4 | -0.756 (-0.758) | -0.791 | +0.035 |
| 18 | Starbreaker | SlashLeft | 1.00 | +0.09 **!** | +1.71 | -0.06 | +1 / -2 / +2 | +0.9 / -1.9 / +2.4 | -0.752 (-0.756) | -0.793 | +0.041 |
| 18 | Starbreaker | SlashOverhead | 1.00 | -0.02 | +1.69 | +0.05 | +1 / -2 / +3 | +0.9 / -2.4 / +3.1 | -0.752 (-0.756) | -0.794 | +0.042 |
| 18 | Starbreaker | SlashRight | 1.00 | -0.19 | +1.50 | +0.02 | +1 / -2 / +3 | +0.9 / -1.9 / +2.6 | -0.752 (-0.756) | -0.794 | +0.042 |
| 19 | Frostfang Twinblade | SlashLeft | 1.00 | +0.09 **!** | +1.36 | +0.21 | +1 / -2 / +2 | +0.6 / -1.9 / +2.4 | -0.750 (-0.757) | -0.796 | +0.046 |
| 19 | Frostfang Twinblade | SlashOverhead | 1.00 | -0.01 | +1.44 | +0.41 | +1 / -2 / +3 | +0.6 / -2.4 / +3.2 | -0.750 (-0.757) | -0.796 | +0.046 |
| 19 | Frostfang Twinblade | SlashRight | 1.00 | -0.18 | +1.21 | +0.20 | +1 / -2 / +2 | +0.6 / -2.0 / +2.3 | -0.750 (-0.757) | -0.796 | +0.046 |

## Spear

Waist limits (the family's `Bend`): 6 back at the wind-up, 7 forward at the contact.

| Tier | Tool | Variant | Heavy | Strike | Tip att. | Body | Torso rest / wind-up / contact | Waist rest / wind-up / contact | Hips rest (lowest) | Hips contact | Drop |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 6 | Frost Spear | Thrust | 0.29 | -0.05 | -0.05 | +0.11 | +1 / -6 / +7 | +0.9 / -6.0 / +7.0 | -0.751 (-0.755) | -0.801 | +0.050 |
| 6 | Frost Spear | ThrustLow | 0.29 | -0.05 | -0.05 | +0.12 | +1 / -5 / +6 | +0.9 / -5.3 / +6.0 | -0.751 (-0.755) | -0.806 | +0.055 |
| 9 | Ice Drill | Thrust | 0.47 | -0.05 | -0.05 | +0.07 | +1 / -6 / +7 | +1.1 / -6.0 / +7.0 | -0.746 (-0.750) | -0.803 | +0.057 |
| 9 | Ice Drill | ThrustLow | 0.47 | -0.05 | -0.05 | +0.09 | +1 / -5 / +6 | +1.1 / -5.4 / +6.0 | -0.746 (-0.750) | -0.809 | +0.063 |
| 15 | Starfall Spear | Thrust | 0.82 | -0.05 | -0.05 | +0.09 | +0 / -6 / +7 | +0.4 / -6.0 / +7.0 | -0.757 (-0.758) | -0.809 | +0.052 |
| 15 | Starfall Spear | ThrustLow | 0.82 | -0.05 | -0.05 | +0.10 | +0 / -5 / +6 | +0.4 / -5.7 / +6.0 | -0.757 (-0.758) | -0.816 | +0.059 |

## Contact timing

Single taps 1.5 s apart (the variants in turn): click to contact, measured, against the design's contact time at the tier's playback (`SwingRules.Timing`); the frame time of that run (a contact is noticed on the next frame, so the measured time is the design's plus up to a frame). The `Tip` attachment at each live contact is read that frame, a little past the contact pose (the hit-stop then snaps the swing back onto it), so it reads a few hundredths further out than the frozen pose above. Then 10 taps a second for 3 s: clicks, contacts counted, and the contacts' spacing.

| Tier | Family | Designed (ms) | Measured, each single tap (ms) | Frame (ms) | Tip att. at the live contacts | 10/s: counted / clicks | Spacing avg / longest (ms) |
|---|---|---|---|---|---|---|---|
| 1 | Pick | 75 | 83, 84, 84, 85, 83, 84 | 16.7 | +0.09, +0.18, +0.09, +0.14, +0.13, +0.09 | 27 / 27 | 111 / 118 |
| 2 | Hammer | 93 | 101, 102, 100, 101, 101, 100 | 16.8 | +0.18, +0.16, +0.22, +0.19, +0.18, +0.16 | 28 / 28 | 109 / 124 |
| 3 | Axe | 74 | 84, 84, 84, 84, 83, 84 | 16.7 | +0.27, +0.20, +0.27, +0.20, +0.27, +0.20 | 28 / 28 | 109 / 132 |
| 4 | Pick | 82 | 84, 83, 84, 85, 84, 84 | 16.7 | -0.02, -0.03, -0.01, -0.02, -0.03, -0.01 | 28 / 28 | 109 / 117 |
| 5 | Sword | 68 | 82, 84, 84, 84, 84, 83 | 16.7 | +0.99, +1.05, +0.88, +0.99, +1.05, +0.88 | 28 / 28 | 110 / 118 |
| 6 | Spear | 76 | 84, 84, 83, 85, 84, 85 | 16.7 | -0.03, -0.06, -0.04, -0.06, -0.03, -0.06 | 28 / 28 | 110 / 118 |
| 7 | Hammer | 108 | 118, 117, 117, 118, 117, 117 | 16.7 | +0.34, +0.30, +0.30, +0.34, +0.30, +0.34 | 28 / 28 | 106 / 134 |
| 8 | Axe | 86 | 100, 102, 102, 100, 101, 101 | 16.8 | +0.39, +0.29, +0.39, +0.32, +0.39, +0.32 | 28 / 28 | 110 / 133 |
| 9 | Spear | 82 | 84, 84, 85, 85, 84, 84 | 16.7 | -0.05, -0.05, -0.05, -0.05, -0.05, -0.05 | 28 / 28 | 109 / 118 |
| 10 | Sword | 78 | 96, 84, 85, 86, 84, 83 | 16.8 | +1.47, +1.25, +1.19, +1.32, +1.25, +1.19 | 28 / 28 | 109 / 118 |
| 11 | Pick | 99 | 101, 117, 101, 101, 101, 101 | 16.7 | +0.15, +0.25, +0.13, +0.15, +0.19, +0.13 | 28 / 28 | 109 / 133 |
| 12 | Hammer | 122 | 134, 134, 134, 134, 135, 134 | 16.7 | +0.42, +0.44, +0.42, +0.41, +0.44, +0.41 | 28 / 28 | 107 / 134 |
| 13 | Sword | 83 | 85, 100, 100, 100, 85, 85 | 16.8 | +1.19, +1.27, +1.11, +1.31, +1.14, +2.02 | 28 / 28 | 107 / 128 |
| 14 | Axe | 99 | 117, 101, 101, 101, 117, 101 | 16.7 | +0.71, +0.63, +0.59, +0.63, +0.71, +0.63 | 28 / 28 | 107 / 133 |
| 15 | Spear | 94 | 101, 100, 101, 100, 101, 100 | 16.7 | -0.04, -0.06, -0.04, -0.06, -0.04, -0.06 | 28 / 28 | 108 / 118 |
| 16 | Hammer | 134 | 150, 152, 150, 150, 151, 151 | 16.7 | +0.38, +0.39, +0.38, +0.39, +0.38, +0.39 | 28 / 28 | 106 / 133 |
| 17 | Pick | 114 | 118, 118, 118, 116, 119, 117 | 16.7 | +1.22, +1.26, +1.41, +1.22, +1.26, +1.20 | 28 / 28 | 107 / 133 |
| 18 | Sword | 93 | 101, 102, 101, 101, 101, 101 | 16.7 | +1.68, +1.71, +1.62, +1.71, +1.71, +1.63 | 27 / 27 | 110 / 133 |
| 19 | Sword | 95 | 101, 100, 100, 100, 101, 100 | 16.7 | +1.32, +1.29, +1.40, +1.31, +1.29, +1.40 | 28 / 28 | 109 / 134 |
| 20 | Axe | 113 | 117, 118, 117, 117, 118, 116 | 16.7 | +0.95, +0.81, +0.95, +0.81, +0.95, +0.81 | 28 / 28 | 107 / 134 |

## Checks

- T5 Steel Sword SlashLeft: the tool stops 0.08 studs short of the ice at contact (target -0.25 to +0.05)
- T10 Diamond Sword SlashLeft: the tool stops 0.10 studs short of the ice at contact (target -0.25 to +0.05)
- T13 Aurora Blade SlashOverhead: the tool stops 0.08 studs short of the ice at contact (target -0.25 to +0.05)
- T14 Lava Axe ChopRight: the tool stops 0.15 studs short of the ice at contact (target -0.25 to +0.05)
- T17 Cosmic Pick FromRight: the tool stops 0.14 studs short of the ice at contact (target -0.25 to +0.05)
- T18 Starbreaker SlashLeft: the tool stops 0.09 studs short of the ice at contact (target -0.25 to +0.05)
- T19 Frostfang Twinblade SlashLeft: the tool stops 0.09 studs short of the ice at contact (target -0.25 to +0.05)
- T20 Aurora Scythe ChopRight: the tool stops 0.12 studs short of the ice at contact (target -0.25 to +0.05)
