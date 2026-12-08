# Welcome Back popup: redesign spec

The screen a returning player sees when their buildings earned crystals while they were away
(`src/player/OfflineEarningsPopup.client.luau`). It follows `../UI_STYLE.md`: the window and panel from the Codes
window, its buttons from the reference's layout and energy.

Pictures, each at 1920x1080 (the Device Simulator on HD 1080 at Actual Resolution), 844x390 and 667x375:

- **Before:** `before/ui/` (main's code, the same world and save: before and after were taken from one save state, so
  the amounts match; the shot waits 3 s, past the amount's count-up).
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake with `python tools/visual_review.py --only ui/offline_earnings_popup --out
store-assets/visual-review/ui-redesign/welcome-back/shots`.

## What's wrong now

- The panel is the old see-through blue with a thin rim, and the close button is small and flat: it doesn't match
  the Codes window.
- The crystal pile floats with nothing round it, so the reward doesn't read as a reward.
- "+1.2M CRYSTALS" in thin gold and a grey "Away for ..." line: small and pale on a phone.
- x2 is a rainbow bar with a tilted Robux sticker in its corner: the price is hard to find and the button looks
  like the other buttons.
- Claim! has the old studded look with no lip.

## The design

The window shell is the panel look every redesigned window shares (`UIKit.Window` option `panel`,
`UITheme.Panel`, set by `ShowcaseKit.Window`'s `look = "Panel"`):

- **Panel:** the navy gradient (#2C4F80 to #172A4A), corner 26, a 6 px Outline inside the edge, a 10 px hard lip
  (#060C17), opaque.
- **Corner picture:** the Welcome clock (`UITheme.Icons.WelcomeClock`), 150 px, -12 degrees, over the top-left
  corner.
- **Close:** the Codes window's red 84 px button with a 6 px lip, over the top-right corner.
- **Title:** "Welcome Back!", 64 px white, 8 px outline, inside the panel's top.

Inside, top to bottom, centred:

1. **Line:** "Your buildings kept breaking ice!" (26 px, #DCEBFF, 3 px outline).
2. **Reward:** the big crystal pile (`CrystalPile`, 210 px at 1080p) on its own, no box round it, with the gold rays
   (`Sunburst`, 2.1 times its size) turning slowly behind it, as main has it. (A first version put the pile in a boxed
   tile; on review the box made the reward read smaller, so the pile came back.)
3. **Amount:** "+1.2M CRYSTALS" under the pile (the earner's label, as now), 64 px #FFE27A with a 7 px outline,
   counting up as now.
4. **Time away:** a dark pill (#0E1C33, 3 px #3E6BA3 outline) with the clock icon and the line it has now ("Away for
   1h 30m", 24 px white; the cap's note when the time was capped).
5. **Buttons**, side by side (Claim! alone, centred, without the offer):
   - **x2 offer:** an offer button (UI_STYLE "Offer buttons"): the rainbow gradient it has now, a gold rim, 6 px
     outline, radius 20, a 6 px lip (`UIKit.Chunky` before `ShowcaseKit.Rainbow`); one label "x2  +2.4M" (34 px,
     the doubled amount, as now). The price hangs under its bottom edge: "ONLY", the Robux icon, the price
     (`ShowcaseKit.OfferPrice`), in place of the tilted Robux sticker.
   - **Claim!:** the primary green button (#4BE08A to #1FA457, radius 20, 5 px outline, a 6 px lip #0E5A2E), label
     40 px white, 5 px outline.
6. **Feedback:** a refused purchase shows a red pill over the time away (UI_STYLE "Pills"), never silent.

Phones (844x390, 667x375; any window under 380 units of content): the pile (150 px) and its rays move beside the
amount and the time away, so the amount and the buttons stay big; the window keeps its close button and clock on the
screen; every text stays 13 px or more (measured: 19.5 px at the smallest).

## Unchanged

The amount, the time away, the offer (its product, price, 10-minute window and the server's rules), Claim! closing
the offer, the gamepad starting on Claim!, the count-up and pop-ins, the sounds.

## Missing icons

None: `WelcomeClock`, `CrystalPile`, `Sunburst` and the Robux icon exist.
