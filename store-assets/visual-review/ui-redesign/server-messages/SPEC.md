# Server messages: redesign spec

The message card every player in a server sees for a few seconds (`src/player/ServerNotices.client.luau`, GameEvent
"ServerMessage"): the admin window's Announce and AnnounceAll, the "update coming" warnings before a restart, and a
player's Aurora-or-rarer find. It follows `../UI_STYLE.md`.

Pictures, each at 1920x1080 (the Device Simulator on HD 1080 at Actual Resolution), 844x390 and 667x375: the "update
coming" warning (`server_message`) and an admin's announcement (`server_announce`):

- **Before:** `before/ui/`: main's `ServerNotices.client.luau` on this branch, so the HUD behind it is the new one. A
  first set taken on main showed "UPDATE COMING" in every announcement picture: the shots fired before the last
  message had gone, and the announcement waited behind it. The shots now wait for the card to go first.
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake with `python tools/visual_review.py --only ui/server_message --only ui/server_announce --out
store-assets/visual-review/ui-redesign/server-messages/shots`.

## What's wrong now

- The old see-through panel with a thin outline, no picture, the title in capitals.
- It sits at a fixed 18% of the screen's height. On both phones it covers the block bar, and on the 667x375 phone it
  also covers the menu.
- A message showing while the screen changes size (a phone turned) keeps the old size's place.

## The design

- **Card:** the windows' panel (`ShowcaseKit.PanelBox`: the navy gradient and checker, corner 26, the 6 px outline
  inside its edge, the 10 px hard lip), 720 units wide (px at 1080p, `UIKit.HudPx`), as tall as its text.
- **Picture:** over the top-left corner, as on a window (120, turned -12 degrees):
  - the alarm clock (`UITheme.Icons.WelcomeClock`) for "Update Coming";
  - the Pets picture for a player's find (a message sent with `WaitForWindows`);
  - the megaphone (`UITheme.Icons.Megaphone`) for an admin's announcement (the title `ANNOUNCEMENT`).
- **Title:** gold (#FFE27A) with a 6 px outline, Title Case ("Update Coming", "Announcement", "Celestial!"), one line
  (fitted), 50 px. With a picture it keeps clear of it.
- **Text:** #DCEBFF, 30 px, 3 px outline, wrapped and centred, all of it shown: the card grows with it. On a phone 14.4
  px.
- **Where:** just under the HUD's top centre (the block bar, the "Too many pets!" pill and the chips, measured each
  time; the picture stays under them too), centred, and on a touch screen beside the menu, never over it. Placed again
  when the screen changes.
- **Motion:** it pops in and out as before.

## Unchanged

Every message, its seconds (3-30, 8 by default, 10 for the warnings), the queue (one at a time), a find waiting for
windows to close (dropped after 30 s), the update screen (its own spec).

## Missing icons

None. The megaphone (`Megaphone`) was drawn and uploaded in the review fixes.
