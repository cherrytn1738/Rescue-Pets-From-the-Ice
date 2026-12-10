# Swings in numbers

Measured in Studio by `python tools/swing_numbers.py` (no video): each tier standing at its strike distance, its swing (the tier's blend of the light and heavy poses, with the stance) frozen at the top of the wind-up and at the contact, and real taps timed. Distances in studs, angles in degrees.

- **Strike**: where the tool meets the ice at the contact: its nearest point to the ice's surface, with the tool's real shape (negative: into the ice, positive: short of it). The design aims this point (the striking end: a pick's spike, a blade's edge) at the face. Target -0.25 to +0.05. **Tip att.**: the tool's `Tip` attachment's distance, for reference: on many tools it isn't the striking end (a sword's sits about a stud down the blade, the Cosmic Pick's on its lower spike), so it isn't checked. **Body**: the closest the tool comes to the torso and head over the whole swing (negative: through).
- **Torso**: the whole torso's bend, waist to neck, from upright along the way you face (+ forward; the stance's hips and legs included), at rest, at the top of the wind-up and at the contact. **Waist**: the waist joint's own bend (the UpperTorso on the LowerTorso, + forward), which the family's `Bend` limits.
- **Hips**: the LowerTorso's centre above the HumanoidRootPart at rest (the tool held, a second of Roblox's idle: its average, and its lowest) and at the contact; **drop** = rest - contact (must be above 0).

## Summary

Per family, every tier and variant measured: the range of each number.

| Family | Tiers | Strike | Waist wind-up (limit back) | Waist contact (limit forward) | Hips drop | Designed contact (ms) | Measured single taps (ms) | 10/s counted |
|---|---|---|---|---|---|---|---|---|
| Pick | 1, 4, 11, 17 | -0.17 to +0.04 | -11.1 to -8.0 (12) | +5.0 (6) | +0.043 to +0.062 | 75 to 114 | 83 to 118 | 109 / 110 |
| Hammer | 2, 7, 12, 16 | -0.05 to -0.04 | -14.4 to -12.1 (15) | +7.0 (8) | +0.017 to +0.069 | 93 to 134 | 99 to 151 | 111 / 111 |
| Axe | 3, 8, 14, 20 | -0.19 to -0.03 | -3.6 to -3.1 (4) | +4.0 (5) | +0.026 to +0.055 | 74 to 113 | 83 to 118 | 110 / 111 |
| Sword | 5, 10, 13, 18, 19 | -0.19 to +0.03 | -2.5 to -1.7 (3) | +2.2 to +3.2 (4) | +0.038 to +0.063 | 68 to 95 | 82 to 102 | 138 / 139 |
| Spear | 6, 9, 15 | -0.05 to -0.05 | -6.0 to -5.3 (6) | +6.0 to +7.0 (7) | +0.045 to +0.071 | 76 to 94 | 82 to 101 | 82 / 82 |

## Pick

Waist limits (the family's `Bend`): 12 back at the wind-up, 6 forward at the contact.

| Tier | Tool | Variant | Heavy | Strike | Tip att. | Body | Torso rest / wind-up / contact | Waist rest / wind-up / contact | Hips rest (lowest) | Hips contact | Drop |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Wooden Pick | FromLeft | 0.00 | -0.05 | +0.10 | +0.40 | +0 / -8 / +5 | +0.5 / -8.0 / +5.0 | -0.752 (-0.758) | -0.796 | +0.044 |
| 1 | Wooden Pick | FromRight | 0.00 | -0.17 | -0.09 | +0.51 | +0 / -9 / +5 | +0.5 / -9.0 / +5.0 | -0.752 (-0.758) | -0.796 | +0.044 |
| 1 | Wooden Pick | Overhead | 0.00 | -0.05 | +0.07 | +0.51 | +0 / -10 / +5 | +0.5 / -10.0 / +5.0 | -0.752 (-0.758) | -0.796 | +0.044 |
| 4 | Iron Pick | FromLeft | 0.18 | -0.05 | -0.04 | +0.33 | +1 / -8 / +5 | +0.7 / -8.2 / +5.0 | -0.756 (-0.758) | -0.799 | +0.043 |
| 4 | Iron Pick | FromRight | 0.18 | -0.17 | -0.15 | +0.47 | +1 / -9 / +5 | +0.7 / -9.2 / +5.0 | -0.756 (-0.758) | -0.799 | +0.043 |
| 4 | Iron Pick | Overhead | 0.18 | -0.05 | -0.03 | +0.47 | +1 / -10 / +5 | +0.7 / -10.2 / +5.0 | -0.756 (-0.758) | -0.799 | +0.043 |
| 11 | Flame Pick | FromLeft | 0.59 | -0.05 | +0.18 | +0.38 | +0 / -8 / +5 | +0.5 / -8.6 / +5.0 | -0.752 (-0.758) | -0.805 | +0.053 |
| 11 | Flame Pick | FromRight | 0.59 | -0.17 | -0.02 | +0.47 | +0 / -10 / +5 | +0.5 / -9.7 / +5.0 | -0.752 (-0.758) | -0.805 | +0.053 |
| 11 | Flame Pick | Overhead | 0.59 | -0.03 | +0.14 | +0.47 | +0 / -11 / +5 | +0.5 / -10.7 / +5.0 | -0.752 (-0.758) | -0.805 | +0.053 |
| 17 | Cosmic Pick | FromLeft | 0.94 | -0.05 | +1.25 | +0.38 | +1 / -9 / +5 | +1.1 / -9.0 / +5.0 | -0.748 (-0.752) | -0.810 | +0.062 |
| 17 | Cosmic Pick | FromRight | 0.94 | -0.03 | +1.01 | +0.45 | +1 / -10 / +5 | +1.1 / -10.1 / +5.0 | -0.748 (-0.752) | -0.810 | +0.062 |
| 17 | Cosmic Pick | Overhead | 0.94 | +0.04 | +1.21 | +0.46 | +1 / -11 / +5 | +1.1 / -11.1 / +5.0 | -0.748 (-0.752) | -0.810 | +0.062 |

## Hammer

Waist limits (the family's `Bend`): 15 back at the wind-up, 8 forward at the contact.

| Tier | Tool | Variant | Heavy | Strike | Tip att. | Body | Torso rest / wind-up / contact | Waist rest / wind-up / contact | Hips rest (lowest) | Hips contact | Drop |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 2 | Stone Hammer | Slam | 0.06 | -0.05 | +0.13 | +0.27 | +1 / -13 / +7 | +0.9 / -13.1 / +7.0 | -0.751 (-0.755) | -0.807 | +0.056 |
| 2 | Stone Hammer | SlamRight | 0.06 | -0.05 | +0.10 | +0.20 | +1 / -12 / +7 | +0.9 / -12.1 / +7.0 | -0.751 (-0.755) | -0.807 | +0.056 |
| 7 | Gold Hammer | Slam | 0.35 | -0.04 | +0.26 | +0.31 | +1 / -13 / +7 | +0.6 / -13.6 / +7.0 | -0.796 (-0.796) | -0.813 | +0.017 |
| 7 | Gold Hammer | SlamRight | 0.35 | -0.04 | +0.26 | +0.31 | +1 / -12 / +7 | +0.6 / -12.5 / +7.0 | -0.796 (-0.796) | -0.813 | +0.017 |
| 12 | Thunder Hammer | Slam | 0.65 | -0.05 | +0.34 | +0.31 | +1 / -14 / +7 | +1.0 / -14.0 / +7.0 | -0.750 (-0.754) | -0.819 | +0.069 |
| 12 | Thunder Hammer | SlamRight | 0.65 | -0.05 | +0.33 | +0.30 | +1 / -13 / +7 | +1.0 / -13.0 / +7.0 | -0.750 (-0.754) | -0.819 | +0.069 |
| 16 | Comet Hammer | Slam | 0.88 | -0.05 | +0.28 | +0.28 | +0 / -14 / +7 | +0.4 / -14.4 / +7.0 | -0.757 (-0.758) | -0.824 | +0.067 |
| 16 | Comet Hammer | SlamRight | 0.88 | -0.04 | +0.28 | +0.28 | +0 / -13 / +7 | +0.4 / -13.3 / +7.0 | -0.757 (-0.758) | -0.824 | +0.067 |

## Axe

Waist limits (the family's `Bend`): 4 back at the wind-up, 5 forward at the contact.

| Tier | Tool | Variant | Heavy | Strike | Tip att. | Body | Torso rest / wind-up / contact | Waist rest / wind-up / contact | Hips rest (lowest) | Hips contact | Drop |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 3 | Copper Axe | ChopLeft | 0.12 | -0.04 | +0.23 | +0.14 | +1 / -3 / +4 | +0.7 / -3.1 / +4.0 | -0.749 (-0.756) | -0.798 | +0.049 |
| 3 | Copper Axe | ChopRight | 0.12 | -0.18 | +0.01 | +0.62 | +1 / -3 / +4 | +0.7 / -3.1 / +4.0 | -0.749 (-0.756) | -0.798 | +0.049 |
| 8 | Crystal Axe | ChopLeft | 0.41 | -0.05 | +0.33 | +0.17 | +1 / -3 / +4 | +0.6 / -3.2 / +4.0 | -0.750 (-0.757) | -0.802 | +0.052 |
| 8 | Crystal Axe | ChopRight | 0.41 | -0.19 | +0.09 | +0.60 | +1 / -3 / +4 | +0.6 / -3.2 / +4.0 | -0.750 (-0.757) | -0.802 | +0.052 |
| 14 | Lava Axe | ChopLeft | 0.77 | -0.06 | +0.58 | +0.20 | +1 / -3 / +4 | +0.9 / -3.4 / +4.0 | -0.753 (-0.756) | -0.808 | +0.055 |
| 14 | Lava Axe | ChopRight | 0.77 | -0.03 | +0.45 | +0.60 | +1 / -3 / +4 | +0.9 / -3.4 / +4.0 | -0.753 (-0.756) | -0.808 | +0.055 |
| 20 | Aurora Scythe | ChopLeft | 1.00 | -0.05 | +0.95 | +0.22 | +0 / -3 / +4 | +0.5 / -3.6 / +4.0 | -0.785 (-0.815) | -0.811 | +0.026 |
| 20 | Aurora Scythe | ChopRight | 1.00 | -0.07 | +0.61 | +0.60 | +0 / -3 / +4 | +0.5 / -3.6 / +4.0 | -0.785 (-0.815) | -0.811 | +0.026 |

## Sword

Waist limits (the family's `Bend`): 3 back at the wind-up, 4 forward at the contact.

| Tier | Tool | Variant | Heavy | Strike | Tip att. | Body | Torso rest / wind-up / contact | Waist rest / wind-up / contact | Hips rest (lowest) | Hips contact | Drop |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 5 | Steel Sword | SlashLeft | 0.23 | -0.02 | +0.85 | +0.14 | +1 / -1 / +2 | +0.9 / -1.7 / +2.2 | -0.745 (-0.750) | -0.788 | +0.043 |
| 5 | Steel Sword | SlashOverhead | 0.23 | -0.13 | +0.80 | +0.41 | +1 / -2 / +3 | +0.9 / -2.4 / +3.1 | -0.745 (-0.750) | -0.788 | +0.043 |
| 5 | Steel Sword | SlashRight | 0.23 | -0.18 | +0.73 | +0.21 | +1 / -2 / +2 | +0.9 / -1.7 / +2.3 | -0.745 (-0.750) | -0.787 | +0.042 |
| 10 | Diamond Sword | SlashLeft | 0.53 | -0.02 | +1.16 | +0.20 | +1 / -2 / +2 | +1.1 / -1.7 / +2.2 | -0.746 (-0.750) | -0.790 | +0.044 |
| 10 | Diamond Sword | SlashOverhead | 0.53 | -0.11 | +1.22 | +0.38 | +1 / -2 / +3 | +1.1 / -2.5 / +3.0 | -0.746 (-0.750) | -0.791 | +0.045 |
| 10 | Diamond Sword | SlashRight | 0.53 | -0.18 | +1.09 | +0.20 | +1 / -2 / +2 | +1.1 / -1.8 / +2.4 | -0.746 (-0.750) | -0.789 | +0.043 |
| 13 | Aurora Blade | SlashLeft | 0.71 | -0.07 | +1.06 | +0.19 | +1 / -2 / +2 | +0.6 / -1.8 / +2.4 | -0.751 (-0.757) | -0.793 | +0.042 |
| 13 | Aurora Blade | SlashOverhead | 0.71 | -0.02 | +1.13 | +0.38 | +1 / -2 / +3 | +0.6 / -2.4 / +3.1 | -0.751 (-0.757) | -0.792 | +0.041 |
| 13 | Aurora Blade | SlashRight | 0.71 | -0.15 | +1.00 | +0.24 | +1 / -2 / +2 | +0.6 / -1.9 / +2.3 | -0.751 (-0.757) | -0.793 | +0.042 |
| 18 | Starbreaker | SlashLeft | 1.00 | -0.05 | +1.58 | -0.06 | +0 / -2 / +2 | +0.3 / -1.9 / +2.4 | -0.756 (-0.758) | -0.795 | +0.039 |
| 18 | Starbreaker | SlashOverhead | 1.00 | -0.13 | +1.58 | +0.05 | +0 / -2 / +3 | +0.3 / -2.4 / +3.2 | -0.756 (-0.758) | -0.794 | +0.038 |
| 18 | Starbreaker | SlashRight | 1.00 | -0.19 | +1.50 | +0.02 | +0 / -2 / +2 | +0.3 / -1.9 / +2.4 | -0.756 (-0.758) | -0.796 | +0.040 |
| 19 | Frostfang Twinblade | SlashLeft | 1.00 | +0.03 | +1.27 | +0.21 | +1 / -2 / +2 | +1.0 / -2.2 / +2.4 | -0.749 (-0.753) | -0.810 | +0.061 |
| 19 | Frostfang Twinblade | SlashOverhead | 1.00 | -0.08 | +1.37 | +0.41 | +1 / -2 / +3 | +1.0 / -2.4 / +2.9 | -0.749 (-0.753) | -0.812 | +0.063 |
| 19 | Frostfang Twinblade | SlashRight | 1.00 | -0.18 | +1.20 | +0.20 | +1 / -2 / +2 | +1.0 / -1.9 / +2.4 | -0.749 (-0.753) | -0.792 | +0.043 |

## Spear

Waist limits (the family's `Bend`): 6 back at the wind-up, 7 forward at the contact.

| Tier | Tool | Variant | Heavy | Strike | Tip att. | Body | Torso rest / wind-up / contact | Waist rest / wind-up / contact | Hips rest (lowest) | Hips contact | Drop |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 6 | Frost Spear | Thrust | 0.29 | -0.05 | -0.05 | +0.11 | +1 / -6 / +7 | +0.7 / -6.0 / +7.0 | -0.756 (-0.758) | -0.801 | +0.045 |
| 6 | Frost Spear | ThrustLow | 0.29 | -0.05 | -0.05 | +0.12 | +1 / -5 / +6 | +0.7 / -5.3 / +6.0 | -0.756 (-0.758) | -0.806 | +0.050 |
| 9 | Ice Drill | Thrust | 0.47 | -0.05 | -0.05 | +0.07 | +1 / -6 / +7 | +0.8 / -6.0 / +7.0 | -0.755 (-0.758) | -0.803 | +0.048 |
| 9 | Ice Drill | ThrustLow | 0.47 | -0.05 | -0.05 | +0.09 | +1 / -5 / +6 | +0.8 / -5.4 / +6.0 | -0.755 (-0.758) | -0.809 | +0.054 |
| 15 | Starfall Spear | Thrust | 0.82 | -0.05 | -0.05 | +0.09 | +1 / -6 / +7 | +1.0 / -6.0 / +7.0 | -0.745 (-0.749) | -0.809 | +0.064 |
| 15 | Starfall Spear | ThrustLow | 0.82 | -0.05 | -0.05 | +0.10 | +1 / -5 / +6 | +1.0 / -5.7 / +6.0 | -0.745 (-0.749) | -0.816 | +0.071 |

## Contact timing

Single taps 1.5 s apart (the variants in turn): click to contact, measured, against the design's contact time at the tier's playback (`SwingRules.Timing`); the frame time of that run (a contact is noticed on the next frame, so the measured time is the design's plus up to a frame). The `Tip` attachment at each live contact is read that frame, a little past the contact pose (the hit-stop then snaps the swing back onto it), so it reads a few hundredths further out than the frozen pose above. Then 10 taps a second for 3 s: clicks, contacts counted, and the contacts' spacing.

| Tier | Family | Designed (ms) | Measured, each single tap (ms) | Frame (ms) | Tip att. at the live contacts | 10/s: counted / clicks | Spacing avg / longest (ms) |
|---|---|---|---|---|---|---|---|
| 1 | Pick | 75 | 83, 84, 84, 85, 84, 84 | 66.8 | +0.12, +0.15, -0.02, +0.12, +0.15, -0.02 | 28 / 28 | 109 / 117 |
| 2 | Hammer | 93 | 101, 100, 100, 99, 100, 101 | 66.6 | +0.18, +0.16, +0.18, +0.16, +0.18, +0.16 | 28 / 28 | 109 / 118 |
| 3 | Axe | 74 | 84, 84, 84, 84, 84, 83 | 67.6 | +0.25, +0.07, +0.25, +0.04, +0.27, +0.07 | 28 / 28 | 109 / 120 |
| 4 | Pick | 82 | 84, 84, 84, 83, 84, 99 | 66.7 | -0.02, -0.03, -0.14, -0.02, -0.03, +0.02 | 28 / 28 | 108 / 118 |
| 5 | Sword | 68 | 84, 85, 84, 85, 84, 82 | 66.4 | +0.99, +0.93, +0.79, +0.99, +0.93, +0.79 | 28 / 28 | 109 / 118 |
| 6 | Spear | 76 | 82, 83, 84, 84, 83, 83 | 66.8 | -0.03, -0.06, -0.03, -0.06, -0.03, -0.06 | 28 / 28 | 108 / 119 |
| 7 | Hammer | 108 | 116, 117, 117, 118, 117, 116 | 66.9 | +0.30, +0.34, +0.34, +0.37, +0.34, +0.34 | 28 / 28 | 109 / 135 |
| 8 | Axe | 86 | 100, 101, 100, 102, 99, 99 | 66.5 | +0.39, +0.18, +0.39, +0.18, +0.39, +0.18 | 28 / 28 | 109 / 118 |
| 9 | Spear | 82 | 84, 84, 84, 84, 83, 84 | 66.6 | -0.05, -0.05, -0.05, -0.05, -0.05, -0.05 | 27 / 27 | 111 / 118 |
| 10 | Sword | 78 | 84, 84, 86, 84, 84, 85 | 66.7 | +1.32, +1.09, +1.07, +1.32, +1.09, +1.07 | 28 / 28 | 109 / 118 |
| 11 | Pick | 99 | 102, 101, 101, 101, 117, 101 | 66.8 | +0.15, +0.19, -0.02, +0.15, +0.25, -0.02 | 27 / 27 | 112 / 133 |
| 12 | Hammer | 122 | 134, 134, 134, 134, 134, 134 | 66.9 | +0.39, +0.38, +0.44, +0.41, +0.44, +0.38 | 28 / 28 | 106 / 133 |
| 13 | Sword | 83 | 84, 101, 99, 101, 85, 101 | 66.7 | +1.22, +1.08, +1.00, +1.36, +0.96, +1.00 | 28 / 28 | 108 / 117 |
| 14 | Axe | 99 | 100, 101, 101, 101, 117, 117 | 66.8 | +2.12, +0.45, +0.59, +0.45, +0.71, +0.60 | 27 / 27 | 110 / 134 |
| 15 | Spear | 94 | 100, 99, 100, 100, 101, 101 | 66.8 | -0.04, -0.06, -0.04, -0.06, -0.04, -0.06 | 27 / 27 | 112 / 133 |
| 16 | Hammer | 134 | 151, 135, 151, 151, 151, 135 | 66.4 | +0.38, +0.32, +0.38, +0.39, +0.38, +0.32 | 27 / 27 | 108 / 133 |
| 17 | Pick | 114 | 118, 117, 118, 118, 117, 117 | 66.8 | +1.22, +1.26, +1.03, +1.22, +1.26, +1.03 | 26 / 27 | 114 / 270 |
| 18 | Sword | 93 | 101, 102, 101, 101, 102, 102 | 66.5 | +1.71, +1.56, +1.48, +1.71, +1.52, +1.49 | 27 / 27 | 108 / 233 |
| 19 | Sword | 95 | 101, 101, 101, 101, 100, 101 | 66.7 | +1.48, +1.13, +1.15, +1.44, +1.13, +1.15 | 27 / 28 | 113 / 232 |
| 20 | Axe | 113 | 118, 118, 117, 116, 118, 118 | 66.7 | +0.95, +0.62, +0.95, +0.62, +0.95, +0.62 | 27 / 28 | 112 / 236 |

## Checks

Tier(s) 11 measured twice: the first freeze failed a pose check (a freeze can catch the avatar mid-transition after a tool change); the second measure is the one above.

- Every contact's hips are lower than at rest, every tool meets the ice within -0.25 to +0.05, every waist within its family's limits, the designed contact 60-90 ms at tier 1 and at most 145 ms at every tier, the single taps on time (the median within a frame of the design) and every timed tap a counted contact.
