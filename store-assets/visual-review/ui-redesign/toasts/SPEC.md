# Toasts and notices: redesign spec

The short lines the game shows over the world:

- **Toasts** (`src/player/Banners.luau`, `Banners.Toast`): the server's notices (an auto-equipped pet, a Mythic Block
  arriving, the group bonus), a full inventory making room, another player's rare rescue, the comet hint, refusals.
- **The purchase notice** (`src/player/ShopWindow.client.luau`): "Thanks! You got ...", a gift sent or received, a
  pass owned, while the Shop window is closed (inside it, its own answer pill says it).

They follow `../UI_STYLE.md`.

Pictures, each at 1920x1080 (the Device Simulator on HD 1080 at Actual Resolution), 844x390 and 667x375: a purchase
(`toast_notice`) and a full inventory making room (`made_room_toast`, the toast with both creatures' pictures):

- **Before:** `before/ui/` (main's code).
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake with `python tools/visual_review.py --only ui/toast_notice --only ui/made_room_toast --out
store-assets/visual-review/ui-redesign/toasts/shots`.

## What's wrong now

- Both are bare outlined text over the world: on snow, ice and the busy plaza they are hard to pick out.
- Toasts use the old HUD's scale: on a PC they are smaller than the new HUD's text.
- On a phone the purchase notice runs into the PLOT button.

## The design

- **Toasts:** pills (UI_STYLE "Pills"), fully rounded with a 3 px outline. Their words and pictures sit in a row
  inside, 30 px on a 1080p PC (`UIKit.HudPx`), about 17 px on a phone. Each caller picks a look:
  - blue: a notice or hint (the comet hint with the Ice Comet picture);
  - red: an error or refusal;
  - navy outlined and written in a colour: another player's rescue in its rarity's colour, or a rescue banner that
    became a toast.
- **Where:** just under the HUD's top centre (the block bar, the "Too many pets!" pill and the chips), measured each
  time; a long one shrinks to fit the screen.
- **Purchase notice:** a green pill with the tick (a gift: the present, `UITheme.Icons.Advent`), just above PLOT.
- **Fading:** the pill fades with its words when it goes.

## Unchanged

What each toast says and when (`Banners.Toast`'s queue: one thing at a time, never over an open window, the same line
never twice, 30 s expiry), the "Made room" pictures, the purchase notices' texts and timing (4 s), the Shop window's
own answer pill.

## Missing icons

None needed. (A server notice arrives as text only, so it shows no picture; the comet hint, the purchase notice and the
made-room toast have theirs.)
