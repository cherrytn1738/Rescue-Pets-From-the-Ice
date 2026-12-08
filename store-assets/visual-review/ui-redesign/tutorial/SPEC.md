# Tutorial pointers: redesign spec

The tutorial's spotlight and its words (`src/player/Spotlight.luau`, driven by `src/player/TutorialGuide.client.luau`
from the saved step): the screen goes dark but for a cut-out round what to press, with a short instruction beside it.
It follows `../UI_STYLE.md`.

Pictures, each at 1920x1080 (the Device Simulator on HD 1080 at Actual Resolution), 844x390 and 667x375:

- `tutorial_pointer_step1`: tap the ice (step 1);
- `tutorial_step2_build`: the Build tile (step 2);
- `tutorial_step2_buy`: the Ice Pick Post's buy button in the Build window;
- `tutorial_step4_pets`: the Pets tile (step 4);
- `tutorial_step4_equip`: Equip Best in the Pets window.

Files:

- **Before:** `before/ui/`: main's `Spotlight.luau` and `TutorialGuide.client.luau` on this branch, so the HUD and
  windows behind them are the new ones. Main's own first set caught a "Rebirth 4!" banner instead of step 1.
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake with `python tools/visual_review.py --only ui/tutorial_pointer_step1 --only ui/tutorial_step2_build --only
ui/tutorial_step2_buy --only ui/tutorial_step4_pets --only ui/tutorial_step4_equip --out
store-assets/visual-review/ui-redesign/tutorial/shots`. These shots reset the save, so the next run's setup gives
every pet as new and about twenty "Added to the Book" cards queue up; the spotlight waits for them. Run another shot
first (for example `ui/comet_chip`) and wait for its cards to finish.

## What's wrong now

- The instruction is gold text on a faint see-through backing: on snow or a busy window it's hard to read, and it
  doesn't look like the rest of the UI.
- Nothing points at the lit thing: the words just sit beside the cut-out.
- It uses the old HUD's scale, so on a PC it is smaller than the new HUD's text.
- On a phone, the words beside the Build tile cover the block bar.
- The words name the buttons in capitals ("press BUILD", "press PETS", "press PLOT!"), but the tiles now say "Build",
  "Pets", "Plot".

## The design

- **Cut-out:** as before: the screen black at 60% round a cut-out with rounded corners and the pulsing ice-cyan glow.
  The glow is a little thicker (4 and 9 px) so it reads as the UI's chunky outlines do.
- **Bubble:** the instruction in a small panel card (`ShowcaseKit.PanelBox`: the navy gradient and checker, corner 26,
  the 6 px outline inside its edge, the 10 px hard lip):
  - the step's picture on the left, 64:
    - tap the ice: the pick (`Breaking`);
    - free your first creature: the ice block (`IceBlock`);
    - off your plot: the Plot tile's igloo (`Home`);
    - the Build steps: the Ice Pick Post (`Building_IcePickPost`);
    - the Pets steps: the Pets picture (`Pets`).
  - the words beside it: white, 30 px, a 4 px navy outline, wrapped at 440.
  - sized in the new HUD's px (`UIKit.HudPx`): 30 px on a 1080p PC, 14.4 px on both phones.
- **Pointer:** the ice arrow (`UITheme.Icons.ArrowRight`), 72, between the bubble and the cut-out, turned to point at
  the cut-out's middle and bobbing toward it (10 units, 0.9 s a bob), so the eye goes from the words to what to press.
- **Where:**
  - The bubble takes the first free spot by the cut-out, with room for the arrow: into the screen from a target near
    the left or right edge; else below it; below it to one side of PLOT; beside it toward the screen's middle; above
    it; its other side. Never over PLOT, and on the screen.
  - It keeps out of the HUD's top centre (the block bar, the "Too many pets!" pill and the chips): beside a tile at the
    top of a phone's menu it moves down under them, and the arrow turns to keep pointing at the tile.
  - With nothing lit (between two blocks) the bubble shows alone, under the HUD's top centre, without the arrow.
- **Words:** the buttons named as the tiles now show them: "press Build", "press Pets", "press Plot!"; "Press Equip
  Best" was already changed with the Pets window.
- **Motion:** the bubble and the arrow fade in and out with the spotlight, as the words did.

Measured in Play: the words 14.4 px on both phones (the card 256x48), 30 px on a PC; the arrow 34 px on a phone.
`text_size_audit.py` and `gamepad_audit.py` on the HUD: nothing under 13 px, every control reachable.

## Unchanged

The steps and their order (TutorialService), what each step lights, the darkness, the rule that only the lit thing can
be pressed (every other button non-interactable, taps outside a lit block refused), walking and the camera still
working, a gamepad selecting the lit button, the spotlight waiting for other windows and for big banners, a window
closing by itself 0.7 s after its step is done, "Tutorial done!" and its code.

## Missing icons

None: it uses `ArrowRight`, `Breaking`, `IceBlock`, `Home`, `Building_IcePickPost` and `Pets`.
