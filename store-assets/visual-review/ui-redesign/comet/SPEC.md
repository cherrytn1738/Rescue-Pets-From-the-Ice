# Ice Comet announcement: redesign spec

The moment a comet lands (`src/player/IceComet.client.luau`): the screen's edges flash cyan, "Ice Comet!" slams in
with the comet's picture and what a tap gives, and Go! (away from the plaza) takes you to the crater. After a few
seconds it shrinks into its chip under the block bar. It follows `../UI_STYLE.md`.

Pictures, each at 1920x1080 (the Device Simulator on HD 1080 at Actual Resolution), 844x390 and 667x375: in the plaza
(`comet_announcement`, no Go!), from your plot (`comet_announcement_go`, with Go!) and the chip it shrinks into
(`comet_chip`):

- **Before:** `before/ui/`. `comet_announcement` is main's code. `comet_announcement_go` (a new shot) and
  `comet_chip` are main's `IceComet.client.luau` on this branch, so the HUD around them is the new one.
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake with `python tools/visual_review.py --only ui/comet_announcement --only ui/comet_announcement_go --only
ui/comet_chip --out store-assets/visual-review/ui-redesign/comet/shots`.

## What's wrong now

- "ICE COMET!" and "GO!" in capitals; the title is pale cyan with a thin outline, which washes out against snow.
- The line under it is plain gold text, with no picture of what it's about.
- GO! is the old flat button.
- It sits at 40% of the screen's height and only keeps clear of the menu. On both phones it covers the round buttons
  and the right-hand column (Daily, Invite). From your plot on a phone, its title covers the block bar and GO! covers
  Shatter Now.

## The design

- **Title:** "Ice Comet!", 96 px, white fading to ice cyan (the HUD counter's `NumberFade`) with an 8 px navy outline
  (the panels' outline colour).
- **Line:** the pick (`UITheme.Icons.Breaking`) and "Tap it once for x2 breaking!", gold (#FFE27A) with a 5 px navy
  outline, 38 px, centred under the title.
- **Picture:** the comet (`UITheme.Icons.IceComet`), 190, turned -10 degrees, to the left of the words, as before.
- **Go!:** a chunky green button (`UIKit.Chunky`), Title Case, 250x96, under the line. Hidden in the plaza, as before.
- **Where:** in the room the HUD leaves free: right of the menu, left of the round buttons and the right-hand column,
  under the block bar, the "Too many pets!" pill and the chips, and above PLOT, all measured when it lands. It shrinks
  to fit that room (without Go! it is shorter, so it can stay bigger), but Go! never gets under 44 px tall. Centred
  where there's room; on a PC it stands where it did, just above the middle.
- **Its chip:** "Ice Comet  0:42   Go!" in Title Case. The announcement shrinks into it as before.

On a phone it may stand over the counter's friend boost line (there's no other room for it there): that line fades out
(0.25 s, its "+" not pressable) while the announcement shows, and back in as it shrinks into its chip.

## Unchanged

When it shows (a comet that landed under 5 s ago), its turn with the other big moments (`Banners`), the flash, the
sparks and the shake, how long it holds and its shrink into the chip, what Go! does (GoHome "Comet": the PLOT button's
rules and cooldown), reduced effects (the words only). The "COMET POWER x2!" burst after your tap is a big banner
(`Banners.Big`, as the rescue banners) and stays as it is.

## Missing icons

None: it uses `IceComet` and `Breaking`.
