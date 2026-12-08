# Update screen: redesign spec

The screen every player sees while the servers restart for an update (`src/player/ServerNotices.client.luau`, the
Workspace attribute "SoftShutdown" from `SoftShutdown` on the server): "Updating the game, back in a moment!" while
Roblox moves them to a new server, and on the holding server on the way back. It sits above everything and takes every
tap. It follows `../UI_STYLE.md`.

Pictures, each at 1920x1080 (the Device Simulator on HD 1080 at Actual Resolution), 844x390 and 667x375
(`update_screen`, shown by the debug action "Soft shutdown: show everyone the update screen for 10 s"):

- **Before:** `before/ui/` (main's code).
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake with `python tools/visual_review.py --only ui/update_screen --out
store-assets/visual-review/ui-redesign/update-screen/shots`.

## What's wrong now

- A flat lilac wash over the whole screen and the old see-through panel with a thin outline: it looks like a window
  that failed to load.
- No picture.
- The message is squeezed onto one line, so on a PC it is small.
- "Your progress is saved." is plain text that fades in and out, easy to miss.

## The design

- **Shade:** the world dimmed under the panels' darkest navy (`UITheme.Panel.Colours.Lip`, 25% see-through), so the
  HUD and world show faintly through.
- **Card:** the windows' panel (`ShowcaseKit.PanelBox`: the navy gradient and checker, corner 26, the 6 px outline
  inside its edge, the 10 px hard lip), 640 wide, as tall as the message, in the middle of the screen. It fits any
  screen, the picture's overhang included, and is fitted again when the screen changes.
- **Picture:** the alarm clock (`UITheme.Icons.WelcomeClock`), 130, over the top-left corner, as on a window. It swings
  gently (8 degrees each way, 0.6 s) while you wait, so the screen never looks frozen.
- **Message:** white, 46 px, 6 px navy outline, wrapped and centred: all of it shown.
- **Reassurance:** "Your progress is saved." as a green pill with the tick (`ShowcaseKit.Pill`, 26 px), under the
  message.
- **Sizes:** a PC shows it at full size; on both phones it is drawn at 0.75, so the message is 34.5 px and the pill
  22.5 px.
- **No buttons:** nothing to press while the game moves you (so a gamepad has nothing to reach).

## Unchanged

When it shows and goes (the "SoftShutdown" attribute), its message (`SoftShutdown.Message`), that it sits above
everything (display order 1000, over the top bar's inset) and that taps don't reach the game behind it.

## Missing icons

None: it uses `WelcomeClock` and `Tick`.
