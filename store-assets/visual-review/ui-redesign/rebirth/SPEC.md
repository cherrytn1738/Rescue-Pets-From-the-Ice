# Rebirth: redesign spec

The Rebirth screen (`src/player/RebirthWindow.client.luau`), opened from the REBIRTH menu tile. It follows
`../UI_STYLE.md` and the shared panel shell.

Pictures, each at 1920x1080 (the Device Simulator on HD 1080 at Actual Resolution), 844x390 and 667x375, in both
states: not ready yet (`window_rebirth_not_ready`: rebirth 2, level 12 of 31) and ready (`window_rebirth_ready`:
level 31). The gallery's plain `window_rebirth` shows whatever the save holds, so it isn't used here.

- **Before:** `before/ui/` (main's code, all of it, from the same save state as the after: the Frost Cores and the
  bonuses match. The numbers follow the save's crystals this run (`RebirthConfig.FrostCoresFor`), so pictures from
  two different saves show different numbers).
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake with `python tools/visual_review.py --only ui/window_rebirth_not_ready --only ui/window_rebirth_ready --out
store-assets/visual-review/ui-redesign/rebirth/shots`.

## What's wrong now

- The old see-through window and its small flat close button.
- BEFORE, AFTER, CRYSTALS, KEPT and REBIRTH in capitals.
- The gold cards and the rank row are flat: no lip, and the rank row is the old dark recessed card.
- "Resets crystals, buildings, upgrades and level!" is a long red sentence before its icons, and KEPT a lone word
  before its icons: the two rows don't read as a pair.
- The level bar is the old cyan bar.
- An answer from the server is a thin gold line, easy to miss.

## The design

- **Shell:** the panel (`look = "Panel"`): the Rebirth picture (`UITheme.Icons.Rebirth`, the red and white arrows) over
  the top-left corner, the red close button over the top-right corner, "Rebirth" inside the top. Beside the menu on
  every screen (`besideMenu = true`: the BOOK % stays in view), as now.
- **Before -> After:** the two gold cards (the Frost Core picture, "+105%" and "Crystals" under it) with corner 18,
  the 5 px Outline and a 6 px hard lip (`ShowcaseKit.ChunkyCard`); "Before" and "After" over them in Title Case; the
  Frost Cores this rebirth gives ("+3,720" with a small core) over the arrow, as now.
- **Rank row:** a navy tile (the tile gradient, corner 18, the 4 px Outline and the lip) holding the rank badge and
  name -> the next rank's badge and name, a divider, and the next unlock's pictures with "at Rebirth N" (or "+ Mythic
  Block"), as now.
- **Resets / Kept:** two strips side by side (stacked when they don't fit), each fully rounded with the pill colours:
  - red (`UITheme.Panel.Pills.Red`): "Resets" and the crystals, Build, Upgrades and ice block pictures;
  - green (`...Pills.Green`): "Kept" and the pets, Book, Frost Core, rank badge and Robux items pictures, each with
    its green tick.
  The pictures say what resets; the sentence goes.
- **Level bar:** the input look (#0E1C33, a 3 px #3E6BA3 outline, fully rounded); its fill blue (Neutral) while it
  climbs and green (Go) once the level is reached; "Level 31 / 31" on it.
- **Rebirth button:** chunky: green "Rebirth!" when ready, navy (Done) and greyed while not; the second press asks
  "Sure?" ("0 Cores. Sure?" when it gives none).
- **Answers:** a pill over the level bar (UI_STYLE "Pills"): green on success, red on a refusal.
- **Phones (a short window):** the title on the top edge, no Before / After headers, smaller cards, the Resets and
  Kept strips one under the other, the level bar and the button side by side; the next unlock takes a little more of
  the rank row so "at Rebirth 3" stays 13 px or more (a long rank name wraps onto two lines instead). Every row keeps
  at least a 10-unit gap (the Kept strip clear of the level bar on 667x375): when they don't fit, the cards and then
  the rank row get shorter (never under 64 and 42).

## Unchanged

Every number (the Frost Cores, the bonus before and after, the rank, the next unlock, the level), the two presses to
rebirth, the gamepad starting on the close button, the server's rebirth (`RebirthRequest`), the frost-over moment and
the banners after it, the menu tile's ready alert.

## Missing icons

None: every picture exists (`FrostCore`, `ArrowRight`, the rank badges, the unlocks, `CrystalPile`, `Build`, `Upgrades`,
`IceBlock`, `Pets`, `Book`, `RobuxItems`, `Rebirth`).
