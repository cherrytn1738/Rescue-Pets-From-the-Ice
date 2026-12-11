# Swings: before and after

Before: the old swings, recorded on 2026-12-08 standing against the ring round the ice (3.1 studs off the face). After: step 5's poses (built in Studio from SwingConfig), recorded on 2026-12-09 standing at each tool's strike distance (Iron Pick 4.40, Gold Hammer 4.71, Diamond Sword 5.88, Crystal Axe 5.25, Frost Spear 6.06), where PLOT and the reach put a player. Tip-ice is the tool's Tip attachment, not its nearest point: in the same Play, tools/tool_reach.py measured every tool's nearest real point at contact 0.05 studs into the ice for each tier's furthest swing (the swords' SlashRight 0.13-0.16) and within 0.16 of the surface for the rest; a sword strikes with its edge, so its tip stays about 1.3 studs off.

Measured from the game's own per-frame logs (tools/record_swings.py). Tip-ice: the tool's Tip, signed distance to the ice block's surface (studs; under 0 = inside the ice). Closest: the first swing's nearest point to the ice, and when after the tap. Arc: the tool head's turn from the top of the wind-up to that point. Bend: the torso (waist to neck) from its rest; hips tilt: the pelvis's forward tilt (the stances turn, roll and drop the hips but never tilt them, so it shows 0: their turn and drop measured in Play are in HIPS_IN_PLAY.md, when there is one).

## pick_fast12 (Iron Pick, tier 4)

| | before | after |
|---|---|---|
| taps | 24 | 24 |
| contacts counted | not logged | 24 |
| every swing: median closest tip-ice | 3.18 studs | 0.21 studs |
| every swing: swings within 0.3 of the ice | 0 of 24 | 23 of 24 |
| every swing: median arc | 42 deg | 75 deg |
| torso bend forward / back | 13 deg / 8 deg | 4 deg / 9 deg |
| hips tilt forward | 0 deg | 0 deg |
| capture frames dropped | 16 | 17 |

## pick_single (Iron Pick, tier 4)

| | before | after |
|---|---|---|
| taps | 1 | 1 |
| contacts counted | not logged | 1 |
| closest tip-ice | 3.91 studs | 0.05 studs |
| closest at | 517 ms | 85 ms |
| chips at | 18 ms | 102 ms |
| arc | 140 deg | 162 deg |
| top of the wind-up at | 100 ms | 52 ms |
| torso bend forward / back | 11 deg / 7 deg | 4 deg / 11 deg |
| hips tilt forward | 0 deg | 0 deg |
| capture frames dropped | 6 | 7 |

## hammer_fast12 (Gold Hammer, tier 7)

| | before | after |
|---|---|---|
| taps | 24 | 24 |
| contacts counted | not logged | 24 |
| every swing: median closest tip-ice | 3.05 studs | 0.57 studs |
| every swing: swings within 0.3 of the ice | 0 of 24 | 0 of 24 |
| every swing: median arc | 56 deg | 95 deg |
| torso bend forward / back | 23 deg / 9 deg | 6 deg / 12 deg |
| hips tilt forward | 0 deg | 0 deg |
| capture frames dropped | 14 | 12 |

## hammer_single (Gold Hammer, tier 7)

| | before | after |
|---|---|---|
| taps | 1 | 1 |
| contacts counted | not logged | 1 |
| closest tip-ice | 2.69 studs | 0.35 studs |
| closest at | 284 ms | 102 ms |
| chips at | 19 ms | 118 ms |
| arc | 131 deg | 163 deg |
| top of the wind-up at | 251 ms | 51 ms |
| torso bend forward / back | 23 deg / 16 deg | 5 deg / 14 deg |
| hips tilt forward | 0 deg | 0 deg |
| capture frames dropped | 9 | 9 |

## axe_fast12 (Crystal Axe, tier 8)

| | before | after |
|---|---|---|
| taps | 24 | 24 |
| contacts counted | not logged | 24 |
| every swing: median closest tip-ice | 2.99 studs | 0.42 studs |
| every swing: swings within 0.3 of the ice | 0 of 24 | 0 of 24 |
| every swing: median arc | 37 deg | 40 deg |
| torso bend forward / back | 13 deg / 6 deg | 2 deg / 4 deg |
| hips tilt forward | 0 deg | 0 deg |
| capture frames dropped | 14 | 12 |

## axe_single (Crystal Axe, tier 8)

| | before | after |
|---|---|---|
| taps | 1 | 1 |
| contacts counted | not logged | 1 |
| closest tip-ice | 3.89 studs | 0.40 studs |
| closest at | 533 ms | 88 ms |
| chips at | 19 ms | 102 ms |
| arc | 91 deg | 109 deg |
| top of the wind-up at | 116 ms | 51 ms |
| torso bend forward / back | 14 deg / 4 deg | 3 deg / 4 deg |
| hips tilt forward | 0 deg | 0 deg |
| capture frames dropped | 8 | 8 |

## sword_fast12 (Diamond Sword, tier 10)

| | before | after |
|---|---|---|
| taps | 24 | 24 |
| contacts counted | not logged | 24 |
| every swing: median closest tip-ice | 3.60 studs | 1.39 studs |
| every swing: swings within 0.3 of the ice | 0 of 24 | 0 of 24 |
| every swing: median arc | 53 deg | 47 deg |
| torso bend forward / back | 13 deg / 2 deg | 2 deg / 2 deg |
| hips tilt forward | 0 deg | 0 deg |
| capture frames dropped | 13 | 7 |

## sword_single (Diamond Sword, tier 10)

| | before | after |
|---|---|---|
| taps | 1 | 1 |
| contacts counted | not logged | 1 |
| closest tip-ice | 4.15 studs | 1.31 studs |
| closest at | 84 ms | 185 ms |
| chips at | 19 ms | 85 ms |
| arc | 73 deg | 109 deg |
| top of the wind-up at | 68 ms | 35 ms |
| torso bend forward / back | 5 deg / 4 deg | 3 deg / 2 deg |
| hips tilt forward | 0 deg | 0 deg |
| capture frames dropped | 10 | 6 |

## spear_fast12 (Frost Spear, tier 6)

| | before | after |
|---|---|---|
| taps | 24 | 24 |
| contacts counted | not logged | 24 |
| every swing: median closest tip-ice | 2.06 studs | 0.03 studs |
| every swing: swings within 0.3 of the ice | 0 of 24 | 24 of 24 |
| every swing: median arc | 15 deg | 10 deg |
| torso bend forward / back | 15 deg / 4 deg | 5 deg / 4 deg |
| hips tilt forward | 0 deg | 0 deg |
| capture frames dropped | 15 | 13 |

## spear_single (Frost Spear, tier 6)

| | before | after |
|---|---|---|
| taps | 1 | 1 |
| contacts counted | not logged | 1 |
| closest tip-ice | 2.02 studs | -0.03 studs |
| closest at | 236 ms | 68 ms |
| chips at | 18 ms | 85 ms |
| arc | 30 deg | 16 deg |
| top of the wind-up at | 118 ms | 36 ms |
| torso bend forward / back | 11 deg / 5 deg | 6 deg / 6 deg |
| hips tilt forward | 0 deg | 0 deg |
| capture frames dropped | 8 | 10 |
