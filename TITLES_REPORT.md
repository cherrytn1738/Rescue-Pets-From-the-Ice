# Titles and odds: report

Branch `titles-odds`, one part per commit, merged into main as 9adccc1 (normal merge, pushed).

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

## Part 3: store thumbnails (done, not uploaded)

- `store-assets/launch/thumb_odds_titan.png` and `thumb_odds_titan_celestial.png` (1920x1080), with 384x216 `_preview.png` copies.
- **How they were made** (scripts in `store-assets/launch/thumb_parts/`):
  - Staged in Studio on the player's plot, on a Frozen Core block (layer 6): the debug "force the next block" (Glacier Titan, Absolute Zero, Divine), the block at 8% HP for its crack stage, and the HUD hidden.
  - The block's frozen creature is drawn as a dark silhouette. For the shot, that silhouette was hidden and the real Glacier Titan pet model, in its real variant look (`PetLooks.Build` + `PetVariants.Apply`, the same code the following pets use), was placed inside the block and scaled to fill it.
  - The block's own crack meshes (`IceCrack1-4`) were lit cyan Neon, with a cyan light, for the "light through the cracks".
  - Captured from slightly below (`capture.py`). Studio's viewport only captures at 1102x620, so the capture is upscaled to 1920x1080 and sharpened. The block stays sharp and the rest is blurred and brightened (`compose.py`).
  - Added in compositing: speed lines, ice chips, the crack light's glow, the hand and pickaxe, and the number.
  - Hand and pickaxe: the game's real Iron Pick (`Tool_T4.fbx`, the real palette texture) in a blocky Roblox hand, rendered in Blender (`hand_pick.py`, `hand_pick_post.py`), with a faint ice-blue glow and a motion trail.
  - The number is in Fredoka One (the game's font), heavy dark outline, rainbow gradient, on one line. The long one is 122 px with letters tightened 6%; the short one is 190 px.
- **The numbers**, from the game's own rules (`RevealRules.ResultChance`, `VariantRules.OneIn`, `FormatFull`) for a normal Frozen Core block with no luck:
  - The Glacier Titan is Mythic. Frozen Core gives Mythic 1%, and its pool has 2 Mythics (Aurora Kitsune, Glacier Titan): 0.01 / 2 = 1 in 200.
  - Divine Absolute Zero: 1/200 x 1/10,000,000,000,000 (Absolute Zero) x 1/1,000,000 (Divine) = **1 in 2,000,000,000,000,000,000,000** (2 sextillion).
  - Royal Celestial: 1/200 x 1/10,000,000 (Celestial) x 1/1,000 (Royal) = **1 in 2,000,000,000,000** (2 trillion).
- **At 384x216:** both numbers read, the long one small but clear digit by digit, and the Titan reads as a figure in the cracking block.

## Checks (done)

- `python tools/run_specs.py`: 40/40 specs pass, 24,994 checks.
- `tools/text_size_audit.py --min 13` on Pets, Luck and Shop at 844x390 and 667x375: nothing under 13 px and nothing spilling (smallest 13.5 px; the shop 14.2 px). The first run found two problems, both fixed:
  - The Luck window's odds rows overlapped on the 667x375 phone (the new tabs, header, note and taller buy row left too little height). Phones now get their own layout: the odds box at full height on the right, the buy items stacked under the sources, and rare odds written short ("1 in 10M").
  - The shop's two-line luck badges were 12 px on phone cards. Luck boosts now take one card per row on short windows.
- `tools/gamepad_audit.py Pets Luck Shop`: every control reachable (63, 8 and 37 controls; the shop's 3 tabs).
- `tools/economy_sim.py`: the branch and main give identical output, all 430 lines. For this run the sim also rolls a title per rescue from its own random stream, so make-room protection of titled pets is included. Output: `docs/economy_sim_2026-12-05_titles.txt`.
- Shots: `store-assets/visual-review/titles/`, sheet `store-assets/visual-review/TITLES.png` (21 pictures, the two thumbnails included).
  - Reveals with a Common title (quick and full), a Rare title (Royal Frosted Seal Pup, 1 in 357,000; the rules' 1 in 357) and a Mythic title (Divine Polar Bear Cub, 1 in 26,100,000; it climbs to "Insanely Lucky!" by its own 1 in 1,000,000), on PC and the 667x375 phone.
  - The Luck window's three tabs (PC and phone) and SEE ODDS with Server Luck; the shop's ODDS (Server Luck: x3.5 now, x4.5 with it) and the Mythic Block INFO's title list.
  - The restricted-region shop (no LUCK section, no Mythic Blocks) and the Pets window sorted by title (PC and phone).
- Studio left with no test switches and the Device Simulator stopped.

## To check by eye

- **The thumbnails** (`store-assets/launch/thumb_odds_titan*.png`). The Titan's look is real, but staged: the block normally draws its frozen creature as a dark silhouette, so the real variant model was placed inside it, and the cracks were lit cyan for the shot. The capture is upscaled from 1102x620, so look closely at the block edges.
- **A real restricted account** can't be tested in Studio beyond the switch. After launch, check that a player in a restricted region doesn't see the LUCK section.
- **The reveal's subtitle on small phones** ("RARE TITLE · FROSTED x1.5 · UNCOMMON") sits right above the bottom letterbox bar.

## By hand

- Run `python tools/create_products.py --dry-run`, then for real, to send the new luck descriptions to Roblox (Part 0).
- Thumbnails aren't uploaded (as asked).
