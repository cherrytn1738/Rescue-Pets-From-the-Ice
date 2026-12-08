# Build: redesign spec

The Build window (`src/player/BuildWindow.client.luau`), opened from the BUILD menu tile. It follows `../UI_STYLE.md`
and the shared panel shell.

Pictures, each at 1920x1080 (the Device Simulator on HD 1080 at Actual Resolution), 844x390 and 667x375, at its four
amount tabs (x1 `window_build`, x10 `window_build_tab2_10`, x100 `window_build_tab3_100`, Max
`window_build_tab4_max`):

- **Before:** `before/ui/` (main's code).
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake with `python tools/visual_review.py --only ui/window_build --only ui/window_build_tab2_10 --only
ui/window_build_tab3_100 --only ui/window_build_tab4_max --out store-assets/visual-review/ui-redesign/build/shots`.

## What's wrong now

- The old see-through window, no picture over its corner, the small flat close button.
- The amount tabs grey when not selected, MAX and MASTERWORK in capitals.
- The building cards are flat (no lip) on a dark well; the share bar is the old cyan bar.
- "You have 💎 51.5Qa crystals" is a thin line at the bottom, and a purchase's answer replaces it there.

## The design

- **Shell:** the panel (`look = "Panel"`): the Build picture (`UITheme.Icons.Build`) over the top-left corner, the red
  close button over the top-right corner, "Build" inside the top. On touch screens beside the menu.
- **Amount tabs:** chunky ("x1", "x10", "x100", "Max"), the selected one blue, the others navy; they share the row's
  width with the crystals pill.
- **Crystals:** a blue pill at the right of the tab row: the crystal picture and the amount, no words (the HUD's
  counter hides while a window is open).
- **Building cards:** the same palettes (blue owned, slate not yet, gold for the best one you can afford, a locked
  one's dark silhouette) and the same content (the building's picture at the tier you own, its name, "x30", the pick
  and "0.1/s each", the pips and "7 more", the next tier's glowing silhouette with "at x50", the share of building
  income, the buy button), with corner 18, the 5 px Outline and a 6 px hard lip, straight on the panel
  (`ShowcaseKit.CardCell`, `ShowcaseKit.OpenList`).
- **Share bar:** the input look (`ShowcaseKit.InputBar`): #0E1C33, a 3 px #3E6BA3 outline, fully rounded, a blue fill.
- **Buy button:** chunky green with the price ("💎 993", "x10" over it for a bigger amount); navy and greyed when you
  can't afford it.
- **Answers:** a pill at the bottom centre for 3 seconds: green when bought, red when refused.
- **A narrow card (a small phone, the window beside the menu):** a taller row (156) with each line on its own: the
  name, then "x30" with the breaking ("0.1/s") and the next tier's silhouette at its right, the pips, then the share
  bar; a narrower buy button. Without it, the name and the share bar were cut off at 667x375.

## Unchanged

Every building, price, amount (x1, x10, x100, Max), number, the reveal rule for locked buildings, the gold "best one",
the next tier's silhouette, buying (`BuyBuilding`), the card's flash on a purchase, the gamepad's reach, the
tutorial's lookup of the Ice Pick Post's buy button by name.

## Missing icons

None: every building has its tier pictures, and the crystal pill uses `UITheme.Icons.Crystal`. (The price keeps its
💎 and the pips their ★: glyphs inside a kit button's caption or a label.)
