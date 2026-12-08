# Settings: redesign spec

The Settings window (`src/player/SettingsWindow.client.luau`), opened from the HUD's round gear button. It follows
`../UI_STYLE.md`: the shared window shell (the Codes window's panel) and its buttons.

Pictures, each at 1920x1080, 844x390 and 667x375: `before/ui/` (main's code), `shots/ui/` (this design),
`BEFORE_AFTER.png` side by side. Retake with `python tools/visual_review.py --only ui/window_settings --out
store-assets/visual-review/ui-redesign/settings/shots`.

## What's wrong now

- Words only: "Music", "Sound effects", "Reduced effects", "Auto-equip best pets", "Day/night cycle", "Santa hats",
  no pictures.
- The switches are grey and green studded buttons with "ON"/"OFF": off doesn't look off, and the labels above them
  are small and pale.
- The old see-through panel, a small flat close button, no corner picture.

## The design

- **Shell:** the shared panel (UI_STYLE "The shared window shell"), 680 wide; the gear (`Settings`) over the
  top-left corner; the title "Settings".
- **Volume rows** (two, one under the other): a 64 px icon on the left (`Music`, `Sound`), then the slider filling
  the row. The slider's track is the input fill (#0E1C33, 3 px #3E6BA3 outline, fully rounded) with a green fill and a
  white knob with the 4 px Outline. No words: the pictures say which is which.
- **Switch tiles**, side by side (three, four while the Christmas event is on): each a navy tile (the tile gradient
  #2E5A8F to #1B355C, radius 18, a 4 px Outline, a 5 px lip) holding:
  1. a big icon (84 px): `Effects` (reduced effects), `AutoEquip` (auto-equip best pets), `DayNight` (the day-night
     cycle), `SantaHat` (Santa hats);
  2. a short name under it (22 px white, 3 px outline, up to two lines): "Fewer effects", "Auto-equip", "Day & night",
     "Santa hats";
  3. the toggle at the bottom: a chunky button, green "ON" (Go) or red "OFF" (Locked), 30 px.
- **Phones:** the tiles shrink their icon first (down to 34) so a name keeps room for two lines; names stay 13 px or
  more (measured: 19 px at the smallest).

## Unchanged

What each switch does, the saved settings (`SaveSettings`, one save per quiet half second), the volume preview while
dragging, the Santa hats switch showing only while the Christmas event is on, the gamepad's reach.

## New icons

`Music`, `Sound`, `Effects`, `AutoEquip`, `DayNight` and `SantaHat` (`tools/icons/compose_icons.py --ui`, flat 2D
icons in the chunky style), uploaded as group 921449746.

## Missing icons

None.
