# Launch readiness: the overnight check of 2026-12-11

The morning report of the overnight launch check (Parts 1-5). Updated after every step; each step is committed to `main`
(pushed, never published, nothing uploaded). Status: **done** (the end of the run, 2026-12-11).

## The readiness checklist

Pass: already right, checked. Fixed: wrong, fixed tonight (commit). Needs you: only you can do or decide it.

| # | Check | Result | Commit |
|---|---|---|---|
| 1.1 | Fresh Player mode (Studio: fresh save, no debug/admin UI, days since joining) | fixed (added) | 5a20429 |
| 1.1 | `CLAUDE.md` importing `AGENTS.md`; `docs/STATUS.md` | fixed (added) | 61246e1, 5a20429 |
| 1.2 | Saves on leave and in BindToClose; bounded retries; session lease | pass | - |
| 1.2 | Nothing can wipe or roll back a save | fixed: a cleared field came back on rejoin (S1: a rescued block rescued again); an old server could drop new ids (S2) | f7a3fe0 |
| 1.2 | Studio never touches live DataStores | pass | - |
| 1.2 | Data versioning | pass (schema 1) and fixed: a content version, so an old server never overwrites a newer save | f7a3fe0 |
| 1.3 | Every pass and product's id and price match the Creator Hub | pass (all 33 read from Roblox) | - |
| 1.3 | Exactly once: rejoin mid-purchase, shutdown, duplicate receipts | pass; fixed: Shatter Now's receipt during the sled ride (P1) | cc341a2 |
| 1.3 | Gifts | fixed: a pass gift to a just-joined player (P2), a paid random gift's policy wait (P3) | cc341a2 |
| 1.3 | Nothing granted on the client | pass | - |
| 1.4 | True odds shown, the effect in numbers before purchase, PolicyService hides them where required | pass; fixed: the odds panels' wording (P4) | cc341a2 |
| 1.4 | The "1 in X" shown equals the real odds | pass, except the first run's guaranteed Rare (P5) | **needs you** |
| 1.5 | Every remote validates on the server (types, rates, distance, ownership, 10 taps a second, codes, purchases, debug) | pass; fixed: TapBatch's event rate (T1), a saved debug day look (T2) | f7a3fe0 |
| 1.5 | Debug allowlist empty, admin only 11704150663, F2/F3/F4 and the Swing Lab unreachable live | pass | - |
| 1.5 | No Studio switches on, no test-only codes | pass (the switches are read only in Studio; the Edit Workspace's `StudioIgnoreOwnedPasses` removed at the end) | - |
| 1.6 | `WorldDressingConfig.Seasonal.On = true`; codes; no test places or universes | pass | - |
| 1.7 | Client frame time in a busy server, tapping 10 a second | fixed: 17.5-18.5 ms of main-thread work down to 11-13 | f132ea1 |
| 1.7 | Server heartbeat and script time | pass (59.8 Hz; 0.09 ms a frame with a tapper) | - |
| 1.7 | Server memory; a real phone in a full server | **needs you** (live only) | - |
| 1.8 | The Banners re-entrancy warning | fixed | dcc73d1 |
| End | Every spec, the gamepad and text-size audits | pass (44/44 specs after one fix: the World spec still expected seven onboarding steps) | see below |

## Choices made on the way

- Worked on `main`, as asked (AGENTS.md's "work on a branch" for long runs is overridden by the request).
- The read-only audits (saving, purchases and paid random items, remote security) were done by reading every handler;
  their findings were checked against the code before any fix.
- Reports only where asked (Parts 2, 3): no gameplay numbers or rules changed. P5 left as the design doc says.
- The performance fix (1.7) changes almost nothing you can see: orbit points stop only where their particles were
  already off, and the lights of plots beyond 70 studs hold still at their middle brightness instead of pulsing.
- Nothing uploaded, published or set on the Creator Hub; the item check read Roblox only (`create_products.py --dry-run`).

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
| P5 | low | The first run's guaranteed Rare showed the Rare's normal "1 in X" (Blue Ice: 1 in 30), but the guarantee makes it far likelier (about 1 in 3). Fixed later on 2026-12-11 (79e5a1d): "Guaranteed!" with a gift badge. |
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

### 1.7 Performance (fixed: f132ea1)

Measured on this PC in a solo Play, in a busy scene: your plot and seven maxed dummy plots (every building Legendary,
debug "Fill every empty plot"), seven stand-in players with pets (`StudioCrowd`), night, Christmas on. All windows closed
(the Welcome Back screen's blur doubles the draw calls). The MicroProfiler was read with `LibMP` (256 frames a view,
three rounds), so the time is split by script, not guessed.

**Where the frame went.** Tapping 10 a second didn't add 3 ms because of the taps themselves: the busy scene was already
over budget while idle, and most of it was one script.

| Main-thread work a frame (ms) | Before | After |
|---|---|---|
| At your plot, idle | 17.5 | 11.0 |
| At your plot, tapping 10 a second | 18.5 | 12.9 |
| The plaza | 17.9 | 11.8 |

| Frame time (ms; vsync caps it at 16.67) | Before | After |
|---|---|---|
| At your plot, idle | 17.3-18.5 | 16.67 |
| At your plot, tapping 10 a second | 18.9-19.2 | 16.67 |
| The plaza | 18.2 | 16.67 |

- **The fix:** `BuildingEffects.client` moved every orbit point of every building aura every frame, on far plots too,
  where their emitters are off (1,266 points). That cost 4.1 ms of script and 4.0 ms of the engine's part updates
  (`updateInvalidParts`) a frame. Now orbit points move only while their emitters emit, and a far station's light is
  held still instead of pulsing: 0.24 ms and about 0.2 ms. Nothing you can see changed (the far plots' particles were
  already off).
- **What tapping 10 a second costs now:** about 1.8 ms of main-thread work: `TapFeedback` 0.42 ms (chips, the damage
  number, the burst: already pooled and moved with one BulkMoveTo), `TapInput`/`PickSwing` 0.34, the HUD's bar and
  counter 0.22, UI layout and text 0.47, 2D drawing 0.2. Sounds run on the audio threads, off the frame. Nothing else
  was cheap to trim without losing feel, so it stays.
- **Scene size** (the same busy scene, `tools/world_dressing_perf.py run launch_pc`):

| View | Draw calls | Triangles |
|---|---|---|
| The plaza, in the crowd | 537 | 576K |
| The plaza from its rim | 737 | 685K |
| At your plot, tapping spot | 283 | 153K |
| Across the plots | 545 | 298K |

- **The server:** heartbeat 59.8 Hz idle and while tapping, after the fix (56 and 50 Hz before: Studio runs the server in
  the same process as the busy client). Server scripts: 0.058 ms a frame idle, 0.093 ms with one player tapping 10 a
  second, so a full server of 8 tappers is about 0.3 ms. 66K instances. No `[Tap] dropped` line in the whole session.
- **Server memory: needs you.** Studio's memory figure is the whole Studio process (about 3.9 GB) and says nothing about a
  live server. Read it live: Developer Console (F9) > Memory > Server, in a full server after 30 minutes.

**For phones** (flags, nothing broken): the remaining client work is 11-13 ms on this PC with Studio's server and the
profiler in the same process. A phone's CPU is several times slower than this PC's, so a busy server will probably drop
below 60 fps there (not measured: Studio can't time a phone's CPU).
The biggest steady costs after the fix: `ClientMain` (the ice blocks) 1.2 ms, `NameTags` 0.37, `WorldLife` 0.33,
`PlotPets` 0.28, `PetFollow` 0.2. The last phone measurements (2026-12-10, the A/B in AGENTS.md "World dressing") ran at
the 60 fps cap. Check on a real phone before launch: a full server at the plaza, Reduced effects off and on.

### 1.8 The Banners warning (fixed, dcc73d1)

"Maximum event re-entrancy depth exceeded for Object.AbsoluteSizeChanged when calling shrink" (after a rescue banner):
a toast pill is auto-sized and carries its own UIScale, so each fit changed the size it was measured from. Now the pill's
natural width is worked out once from its parts (TextService for the words, the pictures' sizes, the paddings and gaps)
and the scale set once, with no size signal. The 15-minute playthrough (12 rescue banners, toasts, a Book card) printed
no warning.

## Part 2: a new player's first 15 minutes (a02ceb4)

[`docs/FIRST_15_MINUTES.md`](FIRST_15_MINUTES.md): Fresh Player mode, a scripted player at 4-6 taps a second with
pauses, following the tutorial. First tap 0:06.5, first Crescendo 0:12, first rescue 0:20, first building 0:32, tutorial
done 0:53 (the Shatter Now offer appears then: the first Robux offer; no purchase prompt opened by itself), first daily
reward and first upgrade 1:11, layer 2 at 10:12, level 13 at 15:00; the rebirth offer (level 31) wasn't reached (the sim:
about 30 minutes). No errors or warnings in the Output.

The top 5 friction points (all fixed later on 2026-12-11, and gone in a re-run of the play-through: the last section of
`docs/FIRST_15_MINUTES.md`):

1. Nothing on the HUD says when something new is worth buying (BUILD and UPGRADES never show a "!"): a cautious player
   who buys the cheapest thing ended with 18K crystals unspent and reached layer 2 at 10:12 (a best-value player: 4:05).
2. The tutorial never points at Upgrades, though tools are the biggest early boost (tap damage 1, 2, 3, then 10).
3. On PC the avatar stands right in front of the frozen creature (touch screens frame it; PC doesn't).
4. Waits with nothing new at levels 8-13: rescues every 90-115 s, and the Iron Pick locked behind level 10 (6 minutes
   without a new tool).
5. The DAILY and ADVENT "!" bob during the tutorial, and Shatter Now (R$29) appears the moment it ends, when a block
   still breaks in about 30 s.

## Part 3: the economy over the first 2 hours (09851a6)

[`docs/ECONOMY_FIRST_2_HOURS.md`](ECONOMY_FIRST_2_HOURS.md), charts in `docs/economy_first_2h/` (the real config and
rules in Studio; 4, 6 and 10 taps a second, with and without Auto Pick, the streak on and off, 3 seeds each). Findings:

- The early game meets every design target: first rescue 0:07-0:20, first building 0:02-0:04, a new tool every 2.1-2.5
  minutes in the first run.
- The rebirth level: 29:47 at 4 taps a second (target 30-40 minutes: at its low edge, as the design doc already notes),
  25:09 at 6, 19:21 at 10; the first rebirth 5-9 minutes later.
- Before the rebirth level something is always affordable. Every stretch of 3+ minutes with nothing to buy starts at
  level 31 or deeper, past REBIRTH's "!": walls of up to 14-17 minutes for a player who keeps going instead of rebirthing.
- The Rhythm Streak and Crescendo don't break the pacing: the rebirth level 3-7% sooner, less than the spread between seeds.
- Auto Pick is worth +2 taps a second to a 4-a-second tapper (the rebirth level 4 minutes sooner) and nothing while a
  player taps 10 a second (the same cap); its store description doesn't say so.
- The Lava Pump and Sun Mirror Tower are mostly second-run goals.

Suggested, and done later on 2026-12-11: the rebirth nudge once nothing is affordable (REBIRTH pulses with the gain); a
"!" on BUILD/UPGRADES for something new; the cap in Auto Pick's description ("Shares the 10 taps/s cap: no extra at
10/s"). The Iron Pick also unlocks at level 8 now, re-simulated: the last section of `docs/ECONOMY_FIRST_2_HOURS.md`.

## Part 4: analytics (5eb2411)

[`docs/ANALYTICS.md`](ANALYTICS.md) lists every event, Roblox's limits and where to see each on the Creator Hub.
Added tonight:

- The onboarding funnel's **First upgrade** step (now: Joined, First tap, First building, First rescue, First pet
  equipped, Tutorial done, First upgrade, First rebirth). The request's list (joined, first tap, first rescue, first
  upgrade, first building, tutorial done, first rebirth) was already there apart from First upgrade.
- Custom events **Crescendo** and **Finisher** (counted per player and sent with the 5-minute crystal flush, so 10 taps
  a second never floods the budget; Finisher's field says Taps or AutoPick), **CodeRedeemed** (field: the code) and
  **DailyClaimed** (value: the day; field: its reward kinds).
- Every custom event's CustomField02 is the player's days-since-joining bucket (Day 0, Day 1, Days 2-6, 7-13, 14-29, 30+),
  from the new saved `JoinedAt`.
- Already there and kept: crystals earned and spent by source and sink (currency "Crystals": taps, Auto Pick, buildings,
  rescues, Comet Power, the Server Frost Rush, daily, offline, codes, bundles, advent; sinks: buildings, upgrades), the
  Robux shop funnel, the layers, ranks and daily-streak funnels. Robux purchases by product are recorded by Roblox itself
  (Creator Hub > Monetization > Developer Products / Passes), so no custom event duplicates them.

A full 8-player server sends about 30 of its 280 allowed requests a minute. Specs (`tests/Analytics.spec.luau` and checks
in Codes, Daily, Economy, FinalBlow): each event fires once at its moment, nothing for a refused claim or code, and in
Studio nothing is sent (an `[Analytics]` line is printed instead).

## Part 5: store page drafts (61246e1)

[`docs/STORE_PAGE_DRAFT.md`](STORE_PAGE_DRAFT.md): a tagline, three descriptions (short, medium, longer), genre and tags,
and a "what's new" note. Every fact checked against the game; the only odds mentioned are the variants' base odds from
`VariantConfig`. Nothing uploaded or set.

## The final checks

At the end of the run, with Studio in front and on `main`'s code (checked: Studio's scripts carry the last code commit,
f132ea1; Rojo running):

- **Every spec:** `python tools/run_specs.py`: **44/44 passed, 37,801 checks.** The first run failed one check: the World
  spec still expected the onboarding funnel's seven steps, and tonight's analytics commit (5eb2411) added First upgrade.
  The spec now reads the steps from the design doc's own list, in order, so the two can't drift apart again.
- **Gamepad audit:** `python tools/gamepad_audit.py` (solo Play): **all 15 screens, 0 problems** (every control reached
  with the D-pad, B closes each window; the HUD 17 controls, Upgrades 57, Shop 37, Advent 26, Debug 180, ...).
- **Text-size audit:** `python tools/text_size_audit.py --min 13` (844x390 and 667x375): **68 screens, tabs and odds
  panels, 0 texts under 13 px or spilling out** (the smallest 13.5 px).
- **Shatter Now, once more after the receipt change (P1):** a simulated purchase gave the block and shattered it (block
  level 400 to 401); the same receipt again: "already granted, nothing given".
- **Studio switches:** the Edit Workspace's `StudioIgnoreOwnedPasses` removed; no `Studio*` attribute, `DayCycleLook` or
  test attribute left. `ProximityPromptService.Enabled` is on. The place was not saved: save it yourself (step 1 below).

## Before launch: what only you can do

In order. `docs/LAUNCH_CHECKLIST.md` has the details of each step; this is tonight's list on top of it.

**In Studio**

1. Pull `main`, check `rojo serve` is running and the plugin connected, and **save the place and back it up** (the
   templates live only in the place file). Workspace > Attributes must hold none of the `Studio*` switches (removed
   tonight; check after any test of your own).
2. P5 is done (2026-12-11, later): the guaranteed Rare's reveal says "Guaranteed!" with a gift badge, never a "1 in X".
3. Done (2026-12-11, later; see "Pre-launch fixes" below): the "!" on BUILD/UPGRADES, the tutorial's Upgrades step, the
   PC camera on the frozen creature, the Iron Pick at level 8, the tutorial's quiet alerts and later Shatter Now, the
   rebirth nudge.

**On the Creator Hub**

4. **Robux items:** look at each of the 33 (Monetization > Passes / Developer Products): name, price, icon, On Sale.
   Their ids and prices already match (checked tonight). **Store text to sync:** Auto Pick, 2x Crystals and VIP have
   new, more exact descriptions in `docs/ROBUX_PRODUCTS.md` (Auto Pick: "Shares the 10 taps/s cap: no extra at 10/s").
   Run `python tools/create_products.py --dry-run` (it should list exactly those three passes), then without it.
5. **Experience settings** (the game > Configure): server size **8**; genre Simulation; devices Computer, Phone, Tablet,
   Console; private servers (decide).
6. **Maturity & Compliance questionnaire:** fill it in, and answer **Paid random items: YES** (the Mythic Block and
   Mythic Block x3, and the luck boosts Lucky Ice, the Luck Potion and Server Luck, which Roblox counts as probability
   modifiers).
7. **Store page:** the icon and thumbnails (the festive set while Christmas is on: `store-assets/launch/`, lead with
   `thumb_xmas_4_tower_skyline.png`), the title and a description from `docs/STORE_PAGE_DRAFT.md`, with the code
   **ICELAUNCH** in it.
8. **Publish** to the start place 88645847284794 (File > Publish to Roblox, Rojo connected), then set the game
   **Public** when ready.

**Live, after publishing**

9. **One real test purchase:** a pass with a second account (your own owns every pass), and Shatter Now or the Crystal
   Pouch (29). Rejoin: both still there. Server log: `[Purchase] ... PurchaseGranted`.
10. **Server memory:** Developer Console (F9) > Memory > Server, in a full server after about 30 minutes. Studio can't
    measure it.
11. **A real phone in a busy server:** the plaza and your plot while tapping, Reduced effects off and on.
12. **Analytics after the first day:** the Onboarding funnel (now with First upgrade), RobuxShop, LayersReached,
    RebirthRanks and DailyStreak funnels, the Crystals economy, the custom events split by days since joining
    (`docs/ANALYTICS.md`).
13. **When Christmas ends:** F3 > Events > Christmas event in EVERY server > Off, and the normal store art back.
