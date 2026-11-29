# Overnight final run (2026-11-29)

Branch `overnight-final` (from `main` at bb57c7a). Committed and pushed after each part. The previous overnight-final report (2026-11-26) is in git history.

## Look at these first

(filled in as the parts finish)

## Status

| Part | State |
|---|---|
| 1. Giant pets: camera and spacing | done (code); shots retaken with Parts 2-3 |
| 2. Giant pets: look | done: rebuilt, uploaded in place, templates rebuilt (save the place), new portraits |
| 3. Four new pets | in progress (background) |
| 4. Store icons | to do |
| 5. Remove the VIP lounge | to do |
| 6. Thumbnails | to do |
| 7. Video helpers | to do |
| 8. Final audit | to do |

## Calls I made

## For you to do by hand

- **Save the place in Studio and back it up** (the pet templates and the plaza live only in the place file).

## Log

### Part 1: giant pets, camera and spacing

**The cause.** Pets followed in an arc *behind* their owner, which is exactly where the camera sits. A 10-studs-tall giant behind you put its tail bricks round the camera (ice/layer5_Mythic) or filled the screen (rescue/Mythic). The spacing used each pet's width times 0.42, so a wide Wyrm and a Titan could overlap (pets/giants).

**What changed.**
- **Where the giants go:** Legendary and Mythic pets now follow off to the sides and slightly ahead (75 degrees from straight ahead first, then 90, 60, 105, 45, 120, 135), never closer than their own size plus 1.5 studs to the camera's line to you or to your ice block. Smaller pets keep their arc behind.
- **Your own pets turn with your camera**, so the giants stay at the sides of what you see however you turn it (the group only turns once the camera is 30 degrees off, then smoothly at 120 degrees a second). Other players' pets turn with their owner, or towards their own ice block while they're at it.
- **The group moves as one:** it trails its owner a little and turns rigidly, so two pets never cross each other.
- **Real footprints:** each pet is a circle round its pivot that holds every part at any turn (wings and tails included, plus 4% for flapping). No two circles overlap. Measured reach: Kitsune 6.9 studs, Titan 7.5, Wyrm 9.9, Phoenix 7.3 (before Part 2's rebuild).
- **A stable layout:** a pet keeps its spot until something takes it (an ice block coming near), then moves to the nearest free spot; one pet at a time may glide to a free spot nearer you on its own side when nothing is in the way. The layout ignores zoom, so zooming never moves a pet.
- **Fading (new `PetFade`, every frame, tested against each part's box):** any part of a pet within 4 studs of the camera hides the whole pet; a pet across the camera's line to your head, your middle, your ice block's middle or its top, or behind an open window, fades to 75% see-through (fast to fade, gentle to come back). The same module runs for the rescued creature (it now runs to your side, not onto you) and the creature frozen in your block (the near-camera rule only).
- **New check tool:** `tools/studio/pet_layout_check.luau` (camera orbit at 16 angles and 3 zooms plus a fast full turn; walks round the block with a fixed or a following camera).

**Results with 7 giants equipped (2 Kitsunes, 2 Titans, 2 Wyrms, a Phoenix), standing at the plot:**

| Test | Samples | Problems |
|---|---|---|
| Camera orbit, 16 angles x 3 zooms (first person, 12.5, 30 studs) + a fast full turn, mid-move | 69 | 0 |
| Walking round the block, 16 sides, camera turn fixed | 163 | 0 |
| Walking round the block, camera behind | 163 | 1 (a Phoenix one frame late to hide) |
| Rescue of a Mythic: frames with the creature near the camera | 181 | 0 |

The first versions of the test found many overlaps: pets gliding across the owner while the formation re-laid itself out, the "at the block" mode flickering because the tapping spot sat right on its threshold, and zoom moving pets. All three are fixed above.

### Part 2: giant pets, the look

Rebuilt all four with the same pipeline (`tools/pets/mythic/`, the voxel skill's brick style), uploaded in place as group 921449746 (same ModelIds, all 8 FBX approved), `write_pet_templates.py`, then `build_pet_templates.luau` in Studio: every template placed within 0.000 studs. **The templates live in the place file: save the place.**

| Creature | Triangles, normal (before) | Far | What changed |
|---|---|---|---|
| Frost Wyrm | 13,752 (13.2k) | 3,410 | Rears upright: raised chest and neck, the head held high; a bulkier chest of layered gold plates; a flat-faced skull with big glowing eyes in dark sockets, gold brows, horns and teeth; clawed arms held in front, heavy hind legs, thicker raised wings, glowing spine crystals. |
| Blizzard Phoenix | 8,152 (7.4k) | 1,864 | A full round body with real depth from the side, a scalloped white breast with a glowing flame emblem; a bigger head with large glowing eyes, a gold beak and a tall five-plume crest; thicker wing feathers; a bolder tail of seven thick plumes. |
| Aurora Kitsune | 10,480 (10.6k) | 2,360 | White fur instead of grey, much longer legs, aurora markings (a back band, cheek marks, leg rings, the lowest glowing), big glowing eyes and a glowing crest; the nine tails rise from the rump, arch up and back and splay so each ends on its own glowing white tip, each in its own band of aurora colours. |
| Glacier Titan | 14,624 (15.5k) | 3,434 | No longer three pillars: a broad barrel chest with the glowing core and glowing cracks, a blocky head above the shoulders with slanted glowing eyes in dark sockets, an angry brow and an open roaring mouth with white fangs on a heavy jaw; arms clearly thinner than the body with knuckled fists; glowing crystal points on the shoulders and crown. |

All four: darker undersides on every overhang (`mythiclib.finish(under=)`), more glowing points. Together 47.0k triangles against 46.7k before (the Wyrm and Phoenix a little over their old counts, the Titan and Kitsune under); the biggest single mesh is 4.4k. No bones were added or renamed, so `PetMotion` is unchanged.

**Pictures** (old against new: `store-assets/creatures/<Id>/compare.png`, the old sheet and views in `before/`):
- five views: `store-assets/creatures/<Id>/sheet.png`; Blender face close-up: `face.png`
- in game, beside the avatar and a Snow Bunny: `store-assets/visual-review/pets/giants_front.jpg`
- in-game face close-ups: `store-assets/visual-review/pets/face_<Id>.jpg` (each giant built standing still in the plaza)
- new portraits (Pets window, Book, rescue banner), uploaded as new group images and swapped into `UITheme`: Wyrm 103526085013586, Phoenix 122997637342935, Kitsune 93096058801402, Titan 101741029818041 (pending moderation when uploaded; checked again in Part 8).

**To look at by eye:** the Kitsune's legs are long and thin, and its tails read as a fan from straight behind; judge whether it now feels white enough in game (`giants_front.jpg`, right).
