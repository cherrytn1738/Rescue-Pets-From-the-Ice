# Daily rewards: redesign spec

The 7-day calendar (`src/player/DailyWindow.client.luau`; docs/GAME_DESIGN.md "Daily rewards"). It follows
`../UI_STYLE.md` and the shared panel shell ("The shared window shell").

Pictures, each at 1920x1080 (the Device Simulator on HD 1080 at Actual Resolution), 844x390 and 667x375, in two
states: today's reward ready (`window_daily`, day 4 of week 2) and claimed (`window_daily_claimed`):

- **Before:** `before/ui/` (main's code, the same world and save).
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake with `python tools/visual_review.py --only ui/window_daily ui/window_daily_claimed --out
store-assets/visual-review/ui-redesign/daily/shots`.

## What's wrong now

- The old see-through window and its small flat close button: it doesn't match the Codes window or the HUD.
- The tiles are flat: no lip, a thin outline, corners rounder than the rest of the kit.
- "DAY 1" and the reward names all in capitals; the long ones ("30 MIN CRYSTALS + LUCK") are cramped.
- Today's tile is told apart only by its glow: its tab is the same blue as every other day's.
- CLAIM YOUR REWARD and COME BACK IN 5H 12M are the old studded buttons, all capitals.

## The design

- **Shell:** the panel (`look = "Panel"`): the calendar over the top-left corner with today's date on its page, the
  red close button over the top-right corner, "Daily Rewards" inside the top. On touch screens it sits beside the
  menu.
- **Layout:** as now: days 1-6 two rows of three, day 7 one tall tile on the right, the button under them. On a
  phone (the shell's short window: the title on the top edge) every tile wider than 1.25 times its height lays out
  wide: the picture on the left, the short name beside it ("5 Min", "15 Min", "30 Min + Luck", "Twinblade": days 1
  and 3 get a `Short` too, so "Crystals" is never broken mid-word).
- **Tiles** (`UITheme.DailyWindow.Tile`): the same palettes (Plain ice, day 6's Frost with its shine, day 7's
  shifting aurora), corner 18, a 5 px Outline (#0B1526), the frosty checker, and a 6 px hard lip under each tile in a
  dark shade of its bottom colour (the menu tiles' lip).
- **Day tabs:** a chunky pill on the tile's top edge (corner 14, 4 px Outline, a 4 px lip), "Day 4" in Title Case;
  blue (the chunky Neutral) for every day, gold (the chunky Gold) for today's ready one; a claimed day's tab is dimmed
  with its tile.
- **Names:** Title Case ("5 Min Crystals", "Mythic Block x3"), white with a 4 px outline, fitted word by word as now
  (never under 18 units). The day-7 "Limited!" tag stays.
- **Today:** its tile's outline turns gold (#FFD34D) and pulses (5 to 7 px), with the glow, the sparkles and the
  pulse it has now.
- **Claimed:** only the reward's picture, dimmed and centred in the tile, with the big green tick over it; the
  name and the "Limited!" tag hide (a name under the tick was cut off).
- **Button:** the primary green chunky button "Claim!" while today's reward is ready; the navy chunky button "Come
  back in 5h 12m" counting down otherwise.

## Unchanged

The calendar's rules and rewards (DailyService, DailyRules), what each tile shows each week, the claim flow (the
pop, the tick, the rewards flying to the HUD, the big moments of days 6 and 7), the sounds, the gamepad (starts on
Claim! or the next day's tile; A claims; B closes), the DAILY button's "!".

## Missing icons

None: every reward's picture exists (`CrystalPile`, `LuckPotionCut`, `IceComet`, `DailyTwinblade`, `DailyScythe`,
`MythicBlock`, `MythicBlock3`), and the `Calendar` and `Tick` pictures.
