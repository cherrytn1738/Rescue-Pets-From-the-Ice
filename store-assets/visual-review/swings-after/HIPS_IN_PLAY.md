# The hips in Play (step 5's stances)

The recordings' "hips" row is the pelvis's forward tilt, which no stance has (they turn, roll and drop it), so it reads 0 there. These are the pelvis's turn, roll and height measured in the same solo Play on 2026-12-09, one tap at a time, standing still at each tool's strike distance (the recorded tools): the LowerTorso against the HumanoidRootPart, and the height of the Root joint (its `Transform`, Y, in studs: 0 is the rig's rest, under 0 is lower), next to what the stance asks for (`tools/swing_design/specs.py`).

| tool (variant) | stance played | turn at the top (design) | roll at contact (design) | pelvis height: idle, top, contact (design: 0, 0, drop) |
|---|---|---|---|---|
| Iron Pick (Overhead) | OverheadStance | -7.0 deg (-7) | 1.8 deg (2) | -0.084, 0.000, -0.028 at 86 ms (-0.03) |
| Gold Hammer (Slam) | SlamStance | -8.0 deg (-8) | 1.8 deg (2) | -0.079, 0.000, -0.038 at 103 ms (-0.04) |
| Crystal Axe (ChopLeft) | ChopLeftStance | +17.3 deg (+18) | 1.7 deg (2) | -0.085, -0.001, -0.027 at 84 ms (-0.03) |
| Diamond Sword (SlashRight) | SlashRightStance | -16.7 deg (-20) | 1.9 deg (2) | -0.142, -0.009, -0.028 at 69 ms (-0.03) |
| Frost Spear (Thrust) | ThrustStance | -13.1 deg (-14) | 1.7 deg (2) | -0.085, -0.002, -0.030 at 69 ms (-0.03) |

The turn and roll play as designed (the sword's turn peaks a little early, while its stance is still fading in), and so does the drop against the stance's own rest.

**But against the idle the hips rise.** The stance's rest is straight legs with the pelvis at 0, while Roblox's default R15 idle (507766666, Core priority), playing whenever you stand, holds the pelvis 0.07-0.15 studs low with the knees bent 25-40 degrees. The stance plays at Action priority at full weight, so it replaces the idle's legs and pelvis: from standing, each swing straightens the legs and lifts the pelvis 0.08-0.14 studs during the wind-up, drops it 0.03-0.04 at contact (still 0.05-0.11 above the idle), and lets it back down as the stance fades out. That is the opposite of sinking into the swing, though small (the avatar is about 5 studs tall).

Proposed fix (not made yet): author the stances on the default idle's average pose (pelvis and legs) instead of straight legs, so a swing starts and ends where the idle stands and the drop goes below it. Avatars with another idle animation would still see a small step.
