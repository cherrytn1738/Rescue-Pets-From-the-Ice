# Upgrades: redesign spec

The Upgrades window (`src/player/UpgradesWindow.client.luau`), opened from the UPGRADES menu tile. It follows
`../UI_STYLE.md` and the shared panel shell.

Pictures, each at 1920x1080 (the Device Simulator on HD 1080 at Actual Resolution), 844x390 and 667x375, at its three
tabs (Upgrades `window_upgrades`, Tools `window_upgrades_tab2_tools`, Owned `window_upgrades_tab3_owned`):

- **Before:** `before/ui/` (main's code).
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake with `python tools/visual_review.py --only ui/window_upgrades --only ui/window_upgrades_tab2_tools --only
ui/window_upgrades_tab3_owned --out store-assets/visual-review/ui-redesign/upgrades/shots`.

## What's wrong now

- The old see-through window, no picture over its corner, the small flat close button.
- The tabs in capitals, grey when not selected; EQUIP, EQUIPPED, OWNED and DAILY DAY 6 in capitals.
- The tiles are flat (no lip) on a dark well that hides them.
- "You have 💎 51.5Qa crystals" is a thin line at the bottom, and a purchase's answer replaces it there.

## The design

- **Shell:** the panel (`look = "Panel"`): the Upgrades picture (`UITheme.Icons.Upgrades`) over the top-left corner,
  the red close button over the top-right corner, "Upgrades" inside the top. On touch screens beside the menu.
- **Tabs:** chunky, Title Case ("Upgrades", "Tools", "Owned"), the selected one blue, the others navy; they share the
  row's width on a phone.
- **Crystals:** a blue pill at the right of the tab row: the crystal picture and the amount ("21B"), no words.
- **Tiles:** the same palettes (tools teal, Frost Touch aurora, buildings orange, ice purple; locked grey; the tool in
  your hand ice) and the same layout (the big picture poking over the top, the big number, the name, the button), with
  corner 18, the 5 px Outline and a 6 px hard lip, straight on the panel (no dark well: a lip doesn't read on it).
  Each tile is a cell holding the card and its lip (`ShowcaseKit.CardCell`), so the grid lays them out together.
  On a phone the compact tiles narrow (never under 160) so four fit on a row, as main has them on 844x390.
- **Buttons:** chunky: the price in green ("💎 50"), "Equip" green, "Equipped" and "Owned" gold, a locked tool's
  "Daily Day 6" and a far tool's price navy. The EXCLUSIVE sticker stays a shout.
- **Answers:** a pill at the bottom centre for 3 seconds: green when bought or equipped, red when refused.
- **Owned, nothing yet:** the empty crate and "Nothing yet" in the subtitle colour.

## Unchanged

Every upgrade, price, unlock rule and number on the tiles; the order (by price); the Tools tab's order, the exclusive
tools first, silhouettes for the later tools; buying (`BuyUpgrade`) and equipping (`EquipTool`); the tile's flash on a
purchase; the gamepad's reach; the tutorial's lookup of a tile's buy button by name.

## Missing icons

None: every tile has its picture, and the crystal pill uses `UITheme.Icons.Crystal`. (The price keeps its 💎: a picture
inside a kit button's caption is a text glyph.)
