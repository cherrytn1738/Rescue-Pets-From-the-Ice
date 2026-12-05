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

## Part 1: show the real odds (done)

- `RouletteConfig.ShownOdds` and `RouletteRules.ShownOneIn` are deleted. Every "1 in X" a player sees (the reveal and its candidates, server announcements, debug replies) is now the real odds of that exact result as rolled (`RevealRules.ResultChance`).
- Rounding: whole numbers under 1,000, then 3 significant digits (`VariantRules.OneIn`).
- Writing (`VariantRules.Format`): in full with commas up to the trillions, then in words ("1 in 4.23 quadrillion", "1 in 2 sextillion"). `VariantRules.FormatFull` writes every digit, for the thumbnails.
- Spec (Roulette): the shown number equals the rolled odds for Normal blocks (every layer, x1/x2/x10 luck, three variants), the guarantee, the Mythic Block and the Present Block.

## Part 2: titles (done)

The list (TitleConfig; docs/GAME_DESIGN.md, "Titles"):

| Tier | Titles | Each |
|---|---|---|
| Common (42) | Sleepy, Brave, Fluffy, Frosty, Shy, Bouncy, Chilly, Snug, Curious, Sparkly, Cheerful, Cozy, Jolly, Gentle, Happy, Playful, Silly, Sneaky, Speedy, Tiny, Chubby, Fuzzy, Giggly, Grumpy, Hungry, Merry, Nimble, Plucky, Puffy, Snowy, Sunny, Wiggly, Zippy, Clever, Dreamy, Breezy, Bubbly, Cuddly, Daring, Wobbly, Peppy, Toasty | about 1 in 42 (2.366%) |
| Rare (6) | Royal, Noble, Heroic, Majestic, Valiant, Radiant | 1 in 1,000 |
| Epic (3) | Ancient, Fabled, Enchanted | 1 in 10,000 |
| Mythic (2) | Divine, Primordial | 1 in 1,000,000 |

**One deviation from the brief:** it asked for the commons to total "about 95%", each "about 1 in 42", and each Rare title "about 1 in 1,000". Those can't all hold, because the table must add up to 100% and the 11 rarer titles take only 0.63%. I kept the per-title odds the brief named (1 in 42, 1 in 1,000, 1 in 10,000, 1 in 1,000,000). That leaves the commons together at 99.37%, not 95%.

"Primordial" is also the name of a layer (Primordial Ice), but it isn't a rarity or a variant name. The spec checks that no title reuses a rarity, variant or ladder word.

- **Roll** (`IceBlockService`): after the creature and the variant, on every kind of block. Luck multiplies the Rare, Epic and Mythic titles by the full L, taken from the commons; Mythic, Present and Guarantee blocks roll without luck. Saved in `CurrentBlock.Title` and `ExactOneIn`.
- **Save:**
  - `Pets[].Title`: absent or unknown means no title.
  - `BookTitles = { [creature id] = rarest title }`: kept on rebirth, and added as a row in the doc's save table.
  - PlayerData checks the load, the cleaning, the save check, and big `OneIn` values (up to 10^40).
- **The number:** what players see is `ExactOneIn`, creature x variant x title. The rules (full/quick, ladder, bloom, grand reveal) keep `OneIn`, creature x variant, except a Mythic title climbs by its own 1 in 1,000,000 (`TitleRules.ExcitementOneIn`). A Mythic title is announced to the server (any variant from Aurora up already was).
- **Names** ("Royal Frosted Seal Pup", `TitleRules.Name`) appear on:
  - the reveal (name, plus a "RARE TITLE · FROSTED x1.5 · UNCOMMON" line; the quick card's tag shows Rare-and-up titles);
  - the rescue banner and announcements;
  - Pets window cards, with a sticker in the tier's colour from Rare up;
  - Book entries (the rarest Rare-and-up title as a sticker and in the name).
- **Inventory:** Rare and up are protected (`PetRules.Keeps`). Golden combines ignore titles and keep the rarest of the five (`TitleRules.Best`). The Pets window has SORT: BEST/TITLE and a TITLES+ filter.
- **Luck window:** a TITLES tab (each tier's per-title odds, no luck vs your luck, or now vs with an item).
- **Mythic Block INFO:** every title with its odds, as a paid random item must list every outcome.
- **Analytics:** `TitleRolled` (value = tier 3 Epic, 4 Mythic).
- **Debug:** a Title choice on "give a creature with a variant", "force the next block" and "replay the reveal".
- **Specs:**
  - Titles (new, 636 checks): the doc table, sums to 100% at every luck, roll sweep, names, protection, the exact odds, inventory rules.
  - Also updated: PlayerData, Luck (the TITLES tab rows add up to 100%), Debug.
- **Fixed on the way:** the shop's INFO panel text was cut off. Its label never grew inside the scroll, so long odds lists (the Mythic Block's, a luck boost's) were unreachable. It is now sized from the measured text. The HUD's potion chip said "LUCK POTION x2"; it now says "+100%".
