# Titles and odds: report

Branch `titles-odds`. One part per commit.

## Part 0: luck items are paid random items (done)

- `MonetizationConfig`: Lucky Ice (pass), the Luck Potion and Server Luck are `PaidRandom = true, LuckBoost = true` (Roblox's "probability modifier items: luck boosts"). A luck boost needs no `Odds` list; its effect is the game's own odds with more luck. `IsLuckBoost`. Validate: a luck boost must be paid random; a pass can only be paid random as a luck boost.
- Restricted regions (`PaidRandomPolicy`):
  - Hidden in the shop (as before for paid random items) and in the Luck window's buy row, which says "Luck boosts aren't sold in your region".
  - Refused by the server before any prompt: `PurchaseRewards.CanGive` (products), the new `PurchaseRewards.CanBuyPass` (RobuxShop's `BuyPass`), gifts to or from such a player (`Gifting.Prepare`), and receipts.
  - What a Lucky Ice owner gets there: the pass is kept, but its luck doesn't apply, and neither does Server Luck bought by someone else (`LuckService`, attribute `LuckRestricted`; the Luck window says so).
  - Free luck stays: ranks, the Golden page, and every Luck Potion they hold (from the advent, the daily calendar or invites; one can't be bought there).
- Honest labels (`LuckRules.ItemLabel`/`ItemBadge`): "x2 variant & title luck, x1.41 rarity luck"; the shop badge reads "x2 VARIANTS & TITLES / x1.41 RARITIES". Descriptions in the config and in docs/ROBUX_PRODUCTS.md were rewritten the same way.
- Before purchase: each luck boost's shop card has "i ODDS" beside its buy button, showing this layer's odds now and with the item for this player (`LuckOdds.Compare`, `LuckRules.WithItem`). The Luck window's SEE ODDS switches its odds box to "now -> with <item>". A boost the player already has says that another one only adds time.
- While active: the Luck window's odds (new module `LuckOdds`) update live with every source, under Roblox's note "Probabilities are rounded; total of displayed individual probabilities may not equal 100%."
- docs/LAUNCH_CHECKLIST.md: the Maturity & Compliance questionnaire says paid random items: YES (Mythic Blocks and luck boosts).
- Specs:
  - Monetization: the restricted refusals for the Luck Potion and Server Luck (before the prompt, receipts, gifts both ways) and for Lucky Ice (pass purchase, gifts both ways).
  - Luck: labels, `WithItem`, and the shown odds (rarities, variants) adding up to 100% before rounding on every layer and luck.
- Checked live: the Luck window's SEE ODDS (now -> with Server Luck), and the restricted switch (luck x3.5 -> x2.5, Lucky Ice dropped, buy row replaced by the region line).

**By hand:** Roblox's own store descriptions still say "Doubles your luck". Run `python tools/create_products.py --dry-run`, then without `--dry-run`, to send the new descriptions from docs/ROBUX_PRODUCTS.md. I didn't run it: it changes the live products.
