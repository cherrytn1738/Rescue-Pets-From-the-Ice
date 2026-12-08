# Shop: redesign spec

The Robux shop (`src/player/ShopWindow.client.luau`), opened from the SHOP menu tile. It follows `../UI_STYLE.md`
and the shared panel shell.

Pictures, each at 1920x1080 (the Device Simulator on HD 1080 at Actual Resolution), 844x390 and 667x375, at its
three sections (Passes `window_shop`, Items `window_shop_tab2_products`, Luck `window_shop_tab3_luck`):

- **Before:** `before/ui/` (main's code, the same world and save).
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake with `python tools/visual_review.py --only ui/window_shop --only ui/window_shop_tab2_products --only
ui/window_shop_tab3_luck --out store-assets/visual-review/ui-redesign/shop/shots`.

## What's wrong now

- The old see-through window, no picture over its corner, the small flat close button.
- The jump tabs and GIFT: OFF are the old studded buttons in capitals, grey when not selected.
- The cards are flat: no lip under them, corners rounder than the kit's.
- The feedback ("Thanks! You got ...", "You can't buy that right now.") is a thin line at the bottom, easy to miss.
- On a phone the window covers the HUD's menu.

## The design

- **Shell:** the panel (`look = "Panel"`): the Shop picture (`UITheme.Icons.Shop`) over the top-left corner, the red
  close button over the top-right corner, "Shop" inside the top. On touch screens beside the menu.
- **Tabs:** chunky, Title Case ("Passes", "Items", "Luck"): the section on screen blue (Neutral), the others navy
  (Done). They still jump to their section and light up as the page scrolls.
- **Gift toggle:** chunky, "Gift: Off" navy, "Gift: On" purple (Gift); the players to gift to are chunky buttons too.
- **Section headers:** "~ Passes ~" in Title Case.
- **Cards:** the same palettes (passes purple, products blue) and the same layout (the picture poking over the top
  edge, the name, the big badge, the bottom row), corner 18, the 5 px Outline and a 6 px hard lip under each card
  (`ShowcaseKit.ChunkyCard`).
- **Buy button:** the chunky green button with the Robux icon and Roblox's live price; OWNED gold, as now.
- **INFO and ODDS:** exactly as they are (their look, place, size and what they open: the odds panel one tap from the
  buy button).
- **Feedback:** a pill at the bottom centre (UI_STYLE "Pills"): green for a purchase or a gift sent, red for a refusal
  or no answer, blue for "..." and the gift hint.

## Unchanged

Every item, price (Roblox's live price), badge and description; the luck boosts' honest badges ("x2 VARIANTS & TITLES
/ x1.41 RARITIES"), their ODDS (this layer's odds now and with the boost, before purchase), the Mythic Blocks' INFO
(their fixed odds); paid random items hidden where they are restricted; gifting; the purchase flow
(PurchaseRequest, the receipt); the purchase notices; the gamepad's reach; the analytics visits.

## Missing icons

None: every item has its picture (`UITheme.ShopIcons` or its own icon) and `UITheme.Icons.Shop` exists.
