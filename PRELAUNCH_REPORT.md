# Pre-launch prep (2026-12-17)

## Summary

| Check | Result |
|---|---|
| Studio on place 88645847284794 from Roblox (persistedToCloud true) | PASS |
| Git on `main` at the latest commit, Rojo connected, Studio's scripts match `main` | PASS |
| Place-only content (tools, buildings, cranes, pets, Christmas, plaza, plot, ice) | PASS |
| No test switches; debug allowlist empty; admin only 11704150663; Swing Lab and debug Studio-only | PASS |
| Seasonal.On, analytics, ICELAUNCH and MERRYXMAS, product ids match the doc | PASS |
| A fresh Play's Output | PASS |
| Specs (49/49, 120,440 checks) | PASS |
| Pacing sim (`--pacing`) | PASS |
| Text audit, 13 px at 844x390 and 667x375 | PASS |
| Gamepad audit (every player screen) | PASS |
| Fresh-player play-through (step 2): no errors | PASS |
| Thumbnails (step 3) | DONE |
| docs/LAUNCH_DAY.md (step 4) | DONE |
| docs/STATUS.md (step 5) | DONE |

Nothing was published, uploaded or changed on Roblox. The place was never saved: it's ready for your Ctrl+S.

Nothing was clearly wrong, so nothing in the game was fixed. One problem to decide on, not a fix: the Titan
thumbnail's number (step 4, below). Two new check tools were added and committed:
- `tools/check_synced_sources.py`: every synced script in Studio against the repository.
- `tools/studio/place_content_check.luau`: the place-only content.

## Step 1: the pre-publish check

**Studio: PASS.**
- `list_roblox_studios`: one Studio, "Rescue Pets From the Ice (placeId: 88645847284794)", `persistedToCloud: true`,
  universe 10778596196, Edit mode.

**Git, Rojo and the scripts: PASS.**
- On `main` at c6ccd42, the latest commit, equal to `origin/main`.
- The working tree's only change is `src/replicated/BuildingConfig.luau`, and it is line endings only: `git diff`
  shows no content change.
- `rojo serve` is listening on 34872 with Studio's plugin connected (an established connection from Studio).
- `python tools/check_synced_sources.py` (new): **MATCH**, 255 scripts in the repository and 255 in Studio's synced
  folders, every one the same source (line endings ignored), none missing, none extra.

**Place-only content: PASS.** `tools/studio/place_content_check.luau` (new, Edit mode, changes nothing):
- `ToolTemplates.Tool1-Tool20`: each a Tool with a Handle, the Tip, TrailA and TrailB attachments, and a SwingTrail.
- `BuildingTemplates`: all 8 buildings x T1-T5 plus T5Far. Every station has its Root PrimaryPart and the upgrade sets
  U1, U2, U3 and U5. U4 has no parts in any template, nor in the models' manifests: it is the hit burst, an effect.
  My first version of the check wanted a U4 and was wrong, not the place.
- The Wrecking Crane's rig (SlewAxis, BoomHeel, Pivot, Ball, ChainEnd) is on every tier. Its long boom is 44.9, 46.2,
  50.6, 52.3 and 53.4 studs (T1-T5).
- `PetTemplates`: the four giants, each with Normal, Gold and Far sets.
- `PlazaTemplates`: 5, with IceCometCrater. `PlotTemplates`: 4. `ChristmasTemplates`: all 14 of `MapConfig`.
  `IceTemplates.Kit`.
- 1,425 MeshParts under ServerStorage, none without a MeshId.
- The world: SpawnLocation, Scenery, terrain (13.2M cells).
- Every path the server scripts look up in ServerStorage is one of these folders and names (each lookup warns when
  missing, and the fresh Play warned of nothing).

**Switches and access: PASS.**
- No Workspace attributes at all before the play-through, nor after it (section "Leaving Studio").
- `DebugConfig.AllowedUserIds` is empty.
- `AdminConfig.AllowedUserIds` is `{ 11704150663 }` only.
- Access: `DebugRules.HasAccess` and `AdminRules.Access` give everyone access only when `RunService:IsStudio()`, and
  otherwise only the allowlist. So the F2 menu and the debug actions (the Swing Lab's included) open nowhere live.
- `SwingLab.client` also returns at once outside Studio.

**Live settings: PASS.**
- `WorldDressingConfig.Seasonal.On = true` (Event "Christmas"). `EventConfig.Christmas.DefaultOn = true`, and the
  fresh Play said `[Event] Christmas is ON (default)`.
- Analytics has no off switch. It only prints instead of sending in Studio (`Analytics.send`), so live servers send.
- `CodesConfig`: ICELAUNCH (500 crystals) and MERRYXMAS (10 minutes of income, `Event = "Christmas"`) are
  `Active = true`, with no expiry. THAWED is active too.
- `MonetizationConfig` against `docs/ROBUX_PRODUCTS.md`: all 17 items, ids, gift ids and prices the same.
- A read-only `python tools/create_products.py --dry-run` found all 33 on Roblox with the doc's price and description,
  and Managed Pricing off on every one. STATUS.md's note that the Hub still had the old wording is out of date: it
  matches now.

**A fresh Play: PASS.** In order:
- `[Event] Christmas is ON (default)`, `[Decor] Christmas decorations up (425 instances)`, `[Advent] today is door 18`.
- `[Server] started`, the client's ready lines, then `[PlayerData] LOADED` on the Studio store.
- `[PriceCheck] 33 items checked, 0 problems, 0 hidden`.

No errors and no warnings. The only other lines were the Rojo plugin's known
`ContentId: rbxassetid://203785492 failed ...` notices.

**Specs: PASS.** `python tools/run_specs.py`: 49/49 specs, 120,440 checks.

**Pacing sim: PASS.** `python tools/economy_sim.py --pacing` printed `PACING OK`:

| On average (3 seeds) | Result |
|---|---|
| First rebirth ready | 10.3 min |
| Run 2 | 15.3 min |
| Run 3 | 25.8 min |
| First Epic or better | 19.6 min (in run 2) |
| The Frozen Core | 61.7 min |
| Run 2 back on new ground | 0.6 min |
| Longest stretch without something new in run 2 | at most 1.7 min |

The first Rare came at rescue 12 on every seed. At most 49 counted rescues passed without an Epic or better, and none
of the shown counts broke.

**Text audit: PASS.** `python tools/text_size_audit.py --min 13`: 0 texts under 13 px or overflowing at 844x390 and
667x375, on every screen and tab, the odds panels and the reveal's ladder. The smallest was 13.0 px (the Book's
Legendary tab at 667x375).

**Gamepad audit: PASS.** `python tools/gamepad_audit.py`: 0 screens with problems. Every control was reachable on:

| Screen | Controls | Tabs |
|---|---|---|
| HUD | 17 | 0 |
| Build | 13 | 4 |
| Upgrades | 49 | 3 |
| Pets | 17 | 0 |
| Book | 9 | 8 |
| Rebirth | 2 | 0 |
| Shop | 37 | 3 |
| Daily | 9 | 0 |
| Codes | 3 | 0 |
| Advent | 26 | 0 |
| Settings | 5 | 0 |
| Luck | 8 | 0 |
| OfflineEarnings | 3 | 0 |

## Step 2: the fresh-player play-through (6317b37)

How it was played:
- **Setup:** Fresh Player mode (a new save, owned passes ignored, no debug windows), Christmas on, PC layout in Studio's
  viewport. Studio was in front with the display kept awake.
- **The player:** a script in the Play client, the same one as the earlier runs (`docs/FIRST_15_MINUTES.md`).
- **Tapping:** at **4 taps a second** in each tap stretch, through the game's real tap path.
- **Shopping:** the HUD's red "!" first, then up to 4 buys every 45-60 s, cheapest first.
- **Rebirth and stop:** it rebirthed when REBIRTH nudged, and stopped 15 s after the first Epic, at 37:36.

| What | When |
|---|---|
| Tutorial done (the Stone Hammer bought, THAWED shown) | **1:05** |
| First Rare | **1:09**: a Present Block's Gingerbread Penguin (a holiday Rare). From the ice: **7:32**, the first run's guaranteed Narwhal Calf at rescue 12, "Guaranteed!" |
| First rebirth | ready at **15:39** (level 19; the red "!" at once, the gold "+30%" at 15:48); rebirthed at **15:58**, +6 Frost Cores |
| HEAD START to NEW GROUND | **2:44** (15:58 to 18:41), the first never-had creature 0:21 into run 2 |
| First Epic | **37:21**: a Woolly Mammoth Calf, the pity's guaranteed one (the 6th rescue from Ancient Ice, which was reached at 23:51) |
| Longest stretch with nothing new | **1:31** in the first 15 minutes (12:43-14:14); **2:52** in run 2 (18:56-21:48, just after new ground) |
| Errors | **none**: no errors or warnings in 37 minutes |

All 8 onboarding steps fired, in order: Joined > First tap > First building > First rescue > First pet equipped > First
upgrade > Tutorial done > First rebirth.

At 15:00 it was at level 18, with tool 6, 84 buildings, 17 pets and 1,340 crystals a second. Against the last run
(the head-start run on 2026-12-16 at 4-6 taps a second):
- the tutorial was 5 s sooner;
- the Chisel Mill, the Iron Pick and layer 2 were 1-3 minutes sooner;
- the rebirth was ready 1:08 sooner;
- new ground came 15 s sooner;
- the first Epic came 1:41 sooner.

The sim's best-value player is faster still: its first rebirth is ready at 10.3 minutes and its first Epic comes at
19.6.

Friction for you to judge (nothing fixed):
1. **A new creature's full reveal can be cut off during the head start.** The next head-start block broke 2.8 s into
   the Frosted Arctic Fox Kit's reveal, before the creature showed.
2. **The comet's GO! still lands outside the tap radius.** No comet was tapped.
3. **Repeated full reveals.** 5 of run 1's 18 rescues were Gingerbread Penguins, each a full reveal.

`docs/FIRST_15_MINUTES.md`, last section, has the full timeline.

## Step 3: thumbnails (9781f79)

- `store-assets/launch/thumb_parts/upscale_ai.py` (new): Real-ESRGAN `realesrgan-x4plus` x4, then Lanczos to exactly
  1920x1080, an optimised PNG under 3 MB and its 400x225 preview. It uses realesrgan-ncnn-vulkan v0.2.5.0, the same
  build as 2663cdf.
- **The tiers thumbnail:**
  - The old `thumb_tiers.png` is kept as `thumb_tiers_v1.png` (and `_v1_preview`).
  - The new one is from `thumb_parts/tiers_v2_ai_original.png` (1344x756, now committed): 2.38 MB.
  - Its numbers are today's, checked with the game's modules in Studio: the Puffy Puffin Pal on Fresh Snow is 1 in
    235, +5%; the Playful Glacier Otter is 1 in 2.76K, +20%; the Royal Frosted Aurora Kitsune on the Frozen Core is
    1 in 625M, +600%.
- **The scrappy thumbnail:** `thumb_scrappy_to_tower_ai.png` was made again from
  `thumb_parts/scrappy_to_tower_ai_original.png` the same way (2.39 MB). It came out pixel-identical to the one
  committed in 2663cdf, so Git shows no change.
- `thumb_free_me_sheet.png`: the new tiers picture with the AI versions, `thumb_tiers_v1` beside the others.

## Step 4: docs/LAUNCH_DAY.md

The by-hand checklist, sections a-i in the order asked, with exact values: paths, ids, prices, file sizes, menu
paths and the description to paste. Roblox's rules in it were read from its Creator docs today (the links are at its
end):
- Kids and Select: "100 unique plays from highly engaged players in the last 60 days".
- Releasing to all ages: ID verification, 2-step verification, and a 1,000 Robux refundable fee or a 2+ month Roblox
  Plus or Premium subscription.
- Videos: "monthly quota of 3 uploads", rejected ones included.
- Thumbnails: up to 10 on the detail page; 2-5 active on the Home page, each under 3 MB.
- Ads Manager's objective "Qualify for: Roblox Kids and Select" stops at the threshold.
- Beta mode keeps the game out of Recommended For You.

The store description was rechecked against today's game: no number in it changed, since the rarer tiers changed the
creatures' own odds and no draft quotes them. I added one line, the pity ("An Epic or better within 50 rescues from
Ancient Ice"). `docs/STORE_PAGE_DRAFT.md` notes the recheck.

**The Titan thumbnail's number.**
- `thumb_odds_titan_ai.png` reads **1 in 2,000,000,000,000**.
- Today's game, computed with its modules: an Absolute Zero Glacier Titan on the Frozen Core is **1 in
  250,000,000,000,000,000**, and with the thumbnail's Divine title **1 in 250,000,000,000,000,000,000,000**.
- Neither matches. Your note said the picture reads 1 in 2,000,000,000,000,000, but it has one group of zeros fewer.
- LAUNCH_DAY.md says to remake it or leave it out (or last) until it's right.

Also for launch day: the icon `icon_snow_bunny_ai.png` (and its v1) wears a Santa hat, so LAUNCH_DAY.md's
end-of-Christmas steps swap in `icon_concept_1.png`.

## Step 5 and leaving Studio

- `docs/STATUS.md` is updated: what was merged since 2026-12-11, the pre-launch result, and what's still open. The
  Creator Hub's store text, which it still called old, matches now.
- **Studio is in Edit mode on place 88645847284794 from Roblox, with no Workspace attributes.** StudioFreshPlayer was
  removed after the play-through, ProximityPromptService is enabled, and after the play-through
  `place_content_check.luau` PASSes and `check_synced_sources.py` MATCHes again.
- **The place was never saved. It's ready for your Ctrl+S.** The checks changed nothing in it; the Plays only ran on
  the Studio store and the in-memory fresh save, never the live one.
- The keep-awake helper is stopped.
- Not done here, as asked: nothing published, uploaded or changed on Roblox. The read-only product dry run is the only
  call made to Roblox.

## Commits (all on `main`, pushed)

- 9781f79: step 3, the thumbnails.
- fd3e150: steps 1 and 4, the check tools, this report and docs/LAUNCH_DAY.md.
- 6317b37: step 2, the play-through.
- The last commit: step 5, STATUS.md and this report's final results.
