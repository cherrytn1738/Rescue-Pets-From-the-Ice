# Launch readiness: the overnight check of 2026-12-11

The morning report of the overnight launch check (Parts 1-5). Updated after every step; each step is committed to `main`
(pushed, never published, nothing uploaded). Status: **in progress**.

## Choices made on the way

- Worked on `main`, as asked (AGENTS.md's "work on a branch" for long runs is overridden by the request).
- The read-only audits (saving, purchases and paid random items, remote security) were done by reading every handler;
  their findings were checked against the code before any fix.

## Part 1: launch readiness

### 1.1 Status

| Item | Before | After |
|---|---|---|
| Fresh Player mode (Studio) | not as one switch: `StudioFreshSave` and `StudioIgnoreOwnedPasses` existed separately; the debug and admin UI always showed in Studio; no days-since-join | added: `StudioFreshPlayer` (a fresh save every Play, owned passes ignored, no debug or admin window, F2/F3/F4 or edge buttons; the remotes still answer in Studio for MCP) and `StudioDaysSinceJoin` (with a new saved `JoinedAt`, `PlayerData.DaysSinceJoin`); debug switches for both; spec checks in PlayerData, Monetization and Debug |
| `CLAUDE.md` importing `AGENTS.md` | missing | added (`@AGENTS.md`) |
| `docs/STATUS.md` | missing | added |

### 1.2-1.6 What the audits found (before any fix)

Three read-only audits read every save path, every purchase path and every remote handler. Everything not listed here
passed (evidence in the commit messages of the fixes).

**Saving (1.2).** Saves on leave and in BindToClose (`CloseAll(25)`), 3 bounded retries with backoff inside a 20 s
deadline, the session lease checked inside the same UpdateAsync as the write (a live lease elsewhere: retried, then a
kick; a save without the lease: refused), a failed load never writes, player records only through UpdateAsync, Studio
on its own stores (leaderboards `_Studio`, LiveOps skipped), a schema number (a newer record fails closed). Found:

| # | Severity | Finding |
|---|---|---|
| S1 | **high** | A field the session clears (set to nil) was never removed from the stored record (`save()` copied only the fields that have a value). A rescue clears `CurrentBlock` and the next block is rolled 4 s later: leave in that window and the rescued block comes back on the next join, at its old HP, to be rescued again (a Mythic Block or a Celestial variant, again and again). Also brought back a cleared Welcome Back offer and an un-equipped tool. |
| S2 | medium (after launch) | Unknown ids (creatures, buildings, upgrades, exclusive tools, variants, titles) were dropped on load and the cleaned record written back: a server still on the old version (or a revert) would delete a player's new pets and Book entries for good. |
| S3 | low | A session that fails at runtime didn't release its lease (the player's rejoin blocked up to 3 minutes) and didn't say which field was bad. |
| S4 | low | `UpdateRecord` (gifts, referrals into another player's record) didn't check the record's schema. |
| S5 | low | The final save at shutdown could get a fresh 20 s deadline after waiting for a running save, past Roblox's 30 s. |
| S6 | low | Referral display names cut by bytes (`string.sub`), which can split a multi-byte character. |

**Purchases (1.3).** 17 items (6 passes, 11 products) and 16 gift twins; config, `docs/ROBUX_PRODUCTS.md` and
`products_manifest.json` agree on every id and price (table in 1.3 below). One `ProcessReceipt` (`Receipts.luau`): not in
the server or not loaded -> NotProcessedYet; the grant and the receipt in the same data with no yield, `SaveNow` before
PurchaseGranted; duplicates caught before and after the save; a reward that can't apply -> NotProcessedYet. Only the
server prompts or grants. Found:

| # | Severity | Finding |
|---|---|---|
| P1 | medium | Shatter Now: if the block breaks while the prompt is open (Auto Pick, taps already sent), the receipt arrives during the next block's 4 s sled ride, answers NotProcessedYet and isn't retried until the player rejoins: paid, nothing given for now. |
| P2 | medium | A pass gift to a player whose pass lookup hadn't finished (just joined) could be bought for a pass they own, then sit undeliverable in their inbox. |
| P3 | low | A retried gift receipt for a paid random item didn't wait for PolicyService's answer at join. |
| P4 | low | The odds panels said luck changes "the odds of every block": it never touches Mythic Blocks, Present Blocks or the first run's guaranteed Rare. |
| P5 | low | The first run's guaranteed Rare showed the Rare's normal "1 in X" (Blue Ice: 1 in 30), but the guarantee makes it far likelier (about 1 in 3). |
| P6 | docs | `docs/ROBUX_PRODUCTS.md` gave old item counts and still said VIP opens the (removed) lounge. |

**Paid random items (1.4).** True odds before purchase from the same functions the server rolls with (Mythic Block INFO
from `MYTHIC_BLOCK_ODDS`; luck boosts' panels from `BlockRules.Odds`, `VariantRules.Odds`, `TitleRules`); each boost's
effect in numbers ("x2 variant & title luck, x1.41 rarity luck", and "Your luck: xA now, xB with it"); restricted
regions: hidden in the shop and Luck window and refused by the server on prompt, receipt, gift and effect, failing closed
if PolicyService errors; the "1 in X" equals the rolled chance for normal, Mythic and Present blocks, luck included.

**Security (1.5).** 18 remotes, all declared in `default.project.json`, none made at runtime; every handler checks types
(NaN and inf), ranges, ownership and a per-player rate; no reply leaks another player's private data. Debug allowlist
empty, admin allowlist exactly `{ 11704150663 }`, Studio the only other way in (`DebugRules.HasAccess`,
`AdminRules.Access`); the debug/admin UI is built only when the server sets the access attribute, every request checks
access first; the Swing Lab and video tools stop outside Studio. Every `Studio*` switch is read only in Studio. Found:

| # | Severity | Finding |
|---|---|---|
| T1 | low-medium | TapBatch capped the taps (10 a second) but not the events: a script could fire thousands a second, each answered with attributes every client receives. |
| T2 | very low | `DayCycleLook` (a debug-forced look) wasn't cleared at server start, so one saved into the place by mistake would stop the day-night cycle. |
| T3 | info | The public `Progress` attribute lets any client read any player's pets, settings, streak and advent doors (nothing private: no receipts, codes or gifts). Left as is. |

**Live settings (1.6).** `WorldDressingConfig.Seasonal.On = true`; codes: THAWED (250), ICELAUNCH (500), MERRYXMAS
(10 minutes of income, Christmas only) active, the six LIKES codes inactive, nothing test-only; no hard-coded place or
universe ids (`SoftShutdown` uses `game.PlaceId`); MessagingService topics "Announcement" and "EventOverride", live only;
DataStores `IcePets_PlayerData` (+ `_Studio`, `_StudioFresh`), `IcePets_LiveOps`, `IcePets_Board_*` (+ `_Studio`).

### 1.2-1.6 What was fixed

| # | Fix | Commit |
|---|---|---|
| S1 | `save()` writes the fields a session clears (`CurrentBlock`, `EquippedTool`, `EquippedExclusive`, `WelcomeBack`, `ReferredBy`), so a cleared one is gone from the store. Spec: a cleared block and exclusive tool are gone after a save. | f7a3fe0 |
| S2 | A content version (`GameConfig.SaveContentVersion`, saved as `ContentVersion`): a record saved by a newer version of the game fails closed (the player is told, nothing is written), so an old server can't drop new ids. `tests/ContentVersion.spec.luau` fingerprints every saved id (162 now) and fails, with instructions, when one is added without bumping the version. | f7a3fe0 |
| S3 | A session that fails after loading releases its lease (the rejoin isn't blocked). Not done: naming the bad field. | f7a3fe0 |
| S4 | `UpdateRecord` won't touch a record with a newer schema or content version (the gift or referral stays queued for a retry). | f7a3fe0 |
| S5 | Every save after `BindToClose` starts keeps to its deadline (Roblox's 30 s). | f7a3fe0 |
| S6 | Names cut by characters (`utf8.offset`), not bytes. | f7a3fe0 |
| T1 | `TapBatch` events also go through a token bucket (8 a second, bursts of 16: `GameConfig.Taps.BatchesPerSecond`, `BatchBurst`); past it they are dropped unanswered. | f7a3fe0 |
| T2 | `LightingService` clears `DayCycleLook` at start. | f7a3fe0 |
| P1 | A receipt whose reward will be possible in a moment waits for it (a kind's `WaitSeconds`: Shatter Now, the sled's 4 s + 2) before the no-yield grant. | cc341a2 |
| P2 | A pass gift waits until the recipient's passes are looked up; a gifted pass the recipient already owns is delivered (saved as a gift too), not left in the inbox. Spec check added. | cc341a2 |
| P3 | A gift receipt for a paid random item waits (10 s) for PolicyService's answer, like a normal receipt. | cc341a2 |
| P4 | The odds panels say "the odds of every normal block (not Mythic or Present Blocks)". | cc341a2 |
| P5 | **Not changed: needs you.** `docs/GAME_DESIGN.md` settles it ("the first run's guaranteed Rare its normal odds"), so it stays; but it isn't the real chance of that roll. To match the rule "1 in X is the real odds", `RevealRules.Chance("Guarantee")` would add the Common and Uncommon shares to the Rare's (Blue Ice about 1 in 3 instead of 1 in 30). Your call. | - |
| P6 | `docs/ROBUX_PRODUCTS.md`: 33 items (6 passes, 11 products, 16 gift products), the PriceCheck line, no lounge. | cc341a2 |

### 1.3 Every item, as on Roblox

Checked on 2026-12-11 with `python tools/create_products.py --dry-run` (reads every item from Roblox): all 33 found, each
with the price and description in `docs/ROBUX_PRODUCTS.md`; no change needed.

| Key | Kind | Price (Robux) | Id | Gift id |
|---|---|---|---|---|
| DoubleCrystals | pass | 349 | 2102063611 | 3736501716 |
| AutoPick | pass | 199 | 2100372547 | 3736501737 |
| VIP | pass | 299 | 2098692454 | 3736501753 |
| ExtraPetSlot | pass | 399 | 2099292504 | 3736501769 |
| PetSquad | pass | 699 | 2101811657 | 3736501785 |
| LuckyIce | pass (paid random) | 349 | 2100576395 | 3736501801 |
| CrystalPouch | product | 29 | 3736501812 | 3736501820 |
| CrystalSack | product | 99 | 3736501831 | 3736501841 |
| CrystalChest | product | 499 | 3736501853 | 3736501858 |
| GiantCrystalChest | product | 999 | 3736773791 | 3736773801 |
| ShatterNow | product | 29 | 3736501870 | 3736501879 |
| ServerFrostRush | product | 99 | 3736501890 | 3736501900 |
| LuckPotion | product (paid random) | 49 | 3739490580 | 3739490595 |
| ServerLuck | product (paid random) | 99 | 3739490611 | 3739490632 |
| MythicBlock | product (paid random) | 199 | 3736501911 | 3736501923 |
| MythicBlock3 | product (paid random) | 499 | 3736773813 | 3736773819 |
| DoubleWelcomeBack | product | 19 | 3737277177 | none (not giftable) |

Exactly once: every receipt is recorded by `PurchaseId` in the same data as its reward, saved before `PurchaseGranted`;
a rejoin mid-purchase, a duplicate receipt and a shutdown are each checked in `tests/Monetization.spec.luau` (a receipt
during shutdown answers NotProcessedYet and is granted by the next server; a duplicate gives nothing more).

### 1.8 The Banners warning

"Maximum event re-entrancy depth exceeded for Object.AbsoluteSizeChanged when calling shrink" (after a rescue banner):
a toast pill is auto-sized and carries its own UIScale, so each fit changed the size it was measured from. Now the pill's
natural width is worked out once from its parts (TextService for the words, the pictures' sizes, the paddings and gaps)
and the scale set once, with no size signal.
