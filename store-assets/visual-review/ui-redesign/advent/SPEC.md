# Advent calendar: redesign spec

The Christmas advent calendar (`src/player/AdventWindow.client.luau`; docs/GAME_DESIGN.md "Christmas event"). It
follows `../UI_STYLE.md` and the shared panel shell.

Pictures, each at 1920x1080 (the Device Simulator on HD 1080 at Actual Resolution), 844x390 and 667x375, on day 7
with doors 1-6 waiting (`window_advent`):

- **Before:** `before/ui/` (main's code, the same world and save).
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake with `python tools/visual_review.py --only ui/window_advent --out
store-assets/visual-review/ui-redesign/advent/shots`.

## What's wrong now

- The old see-through window, no picture over its corner, the small flat close button.
- The status line is a thin gold line of text with an emoji ("🎁 7 doors to open!"), easy to miss.
- The doors are flat cards: no lip, corners rounder than the kit's.
- On a phone the window covers the HUD's menu.

## The design

- **Shell:** the panel (`look = "Panel"`): the Advent present (`UITheme.Icons.Advent`) over the top-left corner, the
  red close button over the top-right corner, "Advent Calendar" inside the top. On touch screens it sits beside the
  menu.
- **Status:** a pill centred under the title (`ShowcaseKit.Pill` with a picture: the Advent present in place of the
  "!" dot), dark blue (the Blue pill) with white text: "7 doors to open!", "Opens 1 December!", "Come back tomorrow
  for the next door!", "Every door opened. Merry Christmas!", a door's message for a moment after it opens; a door
  that doesn't open (a refusal, no answer) turns it red.
- **Doors:** five a row in the scroll list as now, each a card with a 6 px hard lip under it (#060C17), corner 18, the
  5 px Outline; the same palettes: a waiting door red (Crimson) with its gold ribbons and bow, day 25 gold, today's
  glowing with the TODAY sticker, a future door navy (Locked) frosted shut (the FrostLock picture, an ice-blue padlock with snow and a snowflake, 62% of the door) with the day under it ("8 Dec"), an opened
  door icy (Ice) with its reward's picture and line ("+12.5K", "x2 10 min", "Golden!").
- **Day number:** the white round badge on the top-left corner with the red number, its outline 4 px.

## Unchanged

The doors' rules (AdventService, EventRules), the rewards, the unwrapping (the shake, the ribbons flying off, the
pop, the sparkles, the sounds), the ADVENT button and its "!", the gamepad (the D-pad over the doors, A opens, B
closes), the event switch closing the window.

## Missing icons

None. The frosted lock (`FrostLock`) was drawn and uploaded in the review fixes; it replaces the ❄ character.
