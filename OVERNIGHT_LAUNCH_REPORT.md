# Overnight launch report (2026-11-30 to 12-01)

Branch `overnight-launch`. Updated after every step.

## Look at these first

1. `store-assets/visual-review/ui/giant_behind_window_667x375.jpg` (and `_844x390`, desktop): the Pets window with the
   four giants out, nothing black above it.

## By hand (in order)

1. Save the place and back it up (File > Save, then copy the .rbxl somewhere safe).

## Parts

| Part | State |
|---|---|
| 1. Black pet shape behind windows | done |
| 2. Remove the title sign | to do |
| 3. Santa hats on players | to do |
| 4. First 15 minutes | to do |
| 5. Security check | to do |
| 6. Busy server, phone-sized | to do |
| 7. Music after Christmas | to do |
| 8. Final review sheet | to do |

## Part 1: the black shape above the Pets window on phones

**The cause: it was not a following pet.** It was the creature frozen in your own ice block.
- **Why it turned black:** the frozen creature is meant to be dark, with a frosty outline (a Highlight). While a
  window is open, Roblox blurs the world behind it, but it draws two things unblurred: a model with a Highlight, and
  an opaque model seen through the ice block's see-through shell. So the creature came out as a sharp, solid black
  shape with a crisp blue edge over the blurred world.
- **Why only on phones:** on PC the window covers your block. On a phone the window sits lower on the screen, so the
  top of the block, with the creature's head, shows above it.
- **How I found it:** in the same Play, hiding the ice block's own meshes left the shape; hiding only the frozen
  creature removed it. Turning the outline off still left a sharp black creature; making the creature 75%
  see-through let it blur with the rest.

**The fix:**
- While any window is open, the frozen creature turns see-through (`PetFade` rule `Frozen`) and its outline is off
  (`IceBlockLook`). It blurs with the rest of the world, and comes back the moment the window closes.
- The Comet Power glow on characters (also a Highlight) is off while a window is open, for the same reason (`CometView`).
- **Following pets:** they already faded evenly behind a window: every mesh, the glow and the Santa hat. Two gaps,
  now fixed (`PetFollow`):
  - A faded pet's light, embers, Mythic aura and sparkles now go out with it (the aura used to hang on for 2.5 s).
  - Another player's Golden giant beyond 80 studs drew its far version, in normal colours, on top of its gold meshes.
    It now keeps the gold meshes at any distance.

**Checked:**
- **Every window, every size, both looks:** 9 windows (Pets, Book, Shop, Upgrades, Build, Rebirth, Advent, Codes,
  Settings) x 3 sizes (PC, 844x390, 667x375) x camera close and far x day and night. That is 108 pictures in
  `store-assets/visual-review/behind-windows/`, retaken with `python tools/visual_review.py behind-windows`; that
  category stays out of a full review run. All four giants and three smaller pets were following.
- **Result:** no black shape anywhere. Pets behind a window fade evenly, Santa hats included; pets beside it stay
  solid.
- **Shots:** the Pets window shots were retaken with seven pets equipped (`ui/window_pets*`), plus a new
  `ui/giant_behind_window` at each size.

## Log

- Branch `overnight-launch` made from `main` (6b74858).
- Part 1 done (see above). New tool: `tools/contact_sheet.py` (many pictures on one sheet).
- Note: the clock passed midnight UTC during the night, so it is now 1 December for the game: the advent calendar's
  real first door is open.
