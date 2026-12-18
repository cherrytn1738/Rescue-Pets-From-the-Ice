# Launch checklist

Every step you do by hand to launch Rescue Pets From the Ice, in order. Tick each box as you go. Ids, keys and prices are in `docs/ROBUX_PRODUCTS.md`; the game is universe 10778596196, start place 88645847284794, owned by group 921449746.

## What's left, in order (2026-12-02)

1. Pull `main`, check `rojo serve` is running and the Studio plugin connected.
2. **Save the place and back it up** (section 1). Since 2026-12-01 the place file holds new and rebuilt templates that
   exist nowhere else:
   - `ServerStorage.BuildingTemplates.<Id>.T5` and `T5Far` for all eight buildings: the dark towers and their far
     versions (built 2026-12-01/02, rebuilt on 2026-12-02 with each tower's own accent palette, and the Heat Lamp's
     once more for its bluer violet);
   - if you saved before the Heat Lamp's violet changed (the building-auras run), save again: its `T5`/`T5Far` changed.
   Optional while you're there: delete the unused `ServerStorage.PickTemplates`.
3. Look at the pictures first:
   - the dark towers: `store-assets/visual-review/dark-towers/DARK_TOWERS_COLOURS.png` and
     `store-assets/buildings/Legendary_sheet.png`;
   - the auras: `store-assets/visual-review/auras/AURAS.png` (every building at every tier, day and night; faded
     stations keep half their glow; `AURAS_REPORT.md`, "Look at these first");
   - the showcase dark tower by the spawn: `store-assets/visual-review/dark-towers/show_close_day.jpg`, `_night`,
     `show_sign_day.jpg`, `show_spawn_day.jpg`;
   - `store-assets/visual-review/FINAL_REVIEW.png` and `FINAL_REVIEW_PHONES.png`.
4. **Pick the store art** (section 6b): the new festive thumbnails with the dark towers
   (`store-assets/launch/thumb_xmas_4_tower_skyline.png` to lead, `thumb_xmas_5_skyline_from_plaza.png`,
   `thumb_xmas_6_tower_rise.png`; phone previews `store-assets/launch/phone/phone_previews_xmas_towers.png`) beside
   the first three, and the icon: `icon_concept_1_christmas.png` or the new option with the Eclipse Tower glowing behind
   the bunny, `icon_concept_1_christmas_tower.png`.
5. In a solo Play, walk to the showcase Eclipse Tower in front of the spawn (beyond the leaderboard, between two plots'
   paths): it is nobody's, has a "Build your own!" sign, and blocks no path. A player's own first dark tower comes about
   3 hours in (`docs/economy_sim_2026-12-02_tiers.txt`), so this is the one new players see.
6. On a phone (or the Device Simulator at 844x390 / 667x375): the Settings switches, the Pets cards (four to a row, the
   name and "+X%" under each) and the Book read well; `python tools/text_size_audit.py` checks every window (none under
   13 px on 2026-12-02).
7. Check every upload is approved (section 4: the dark tower models and far versions, the eight dark palettes and the
   32 building tier icons were all approved on 2026-12-02), then the experience settings (section 6), publish
   (section 7), the real test purchase (section 8) and the first hour live (section 9).

## 1. Before you start

- [x] Merge the `overnight-launch-prep` branch into `main` (done in the launch fix pass). Pull, and make sure `rojo serve` is running and the Studio plugin is connected.
- [ ] Save the place in Studio and keep a backup copy of the `.rbxl` (File > Save to File As...). The building, pick, plot and plaza templates, the world and the streaming settings live only in the place file.
- [ ] The overnight runs are merged into `main` (the last one, `overnight-final`, on 2026-11-29: giant pets beside you, the rebuilt giants, four new pets, the VIP lounge removed, new thumbnails and store icons, the Video helpers; `OVERNIGHT_FINAL_REPORT.md`).
- [ ] Run every spec: `python tools/run_specs.py` (Studio open in Edit mode). All 45 must pass (45 on 2026-12-11, 37,881 checks).
- [x] Merge the `overnight-launch` branch into `main` (2026-12-01: no black shape behind windows on phones, the title sign removed, a Santa hat on every player, a clearer first 15 minutes, the security specs, faster pets in a busy server, the after-Christmas music; `OVERNIGHT_LAUNCH_REPORT.md`).
- [x] Merge the `overnight-final` branch into `main` (merged 2026-11-26: soft shutdown, announcements, analytics, the visual review tools).
- [ ] Workspace attributes: none of the Studio test switches may be set (`StudioFreshSave`, `StudioUseLiveSaves`, `StudioTimeAway`, `StudioPaidRandomRestricted`, `StudioIgnoreOwnedPasses`, `StudioAdventDay`; on clients `StudioCrowd`, `StudioCrowdAt`), nor the day-night debug ones (`DayCycleLook`, a `DayCycleSpeed` other than 1: they are set by the server at start, never saved on purpose); the client switches `StudioScreenSize`, `StudioGamepad` are never saved. Check Workspace > Attributes is empty of them.
- [ ] `ProximityPromptService.Enabled` is ticked (it is saved with the place; the UI kit turns it off while a window is open in Edit mode).

## 2. Robux items (all 29 created)

- [x] All 33 items (6 passes, 11 products, 16 "Gift: <name>" products; the Luck Potion, Server Luck and their gift twins on 2026-12-04) were created on sale through Open Cloud by `python tools/create_products.py` on 2026-11-26 (the Giant Crystal Chest and the Mythic Block x3 later the same day; Double Welcome Back, 19, on 2026-11-28, with no gift twin), with the icons from `store-assets/icons/`. Their ids are in `src/replicated/MonetizationConfig.luau`, `docs/ROBUX_PRODUCTS.md` and `store-assets/icons/products_manifest.json`.
- [x] Studio Play: `[PriceCheck] 33 items checked, 0 problems, 0 hidden`.
- [ ] Double Welcome Back is sold only on the Welcome Back screen (not in the shop): check it once in a live server after being away (the x2 button with its 19 Robux badge, then Claim!).
- [ ] Look at each item on the Creator Hub (Monetization > Passes / Developer Products): name, description, price, icon and On Sale as you want them. The script is safe to re-run; it never makes duplicates.
- [ ] VIP gives +20% crystals and the gold name tag (the VIP lounge was removed on 2026-11-29): check both once in Play.
- [ ] The Shatter Now offer stays hidden until a player has finished the tutorial and 3 more minutes have passed (2026-12-11): see it appear about 3 minutes after "Tutorial done!" once.
- [x] Prices set from the research in `OVERNIGHT_FINAL_REPORT.md` (Phase 4), on Roblox through `tools/create_products.py` (2x Crystals 349, Auto Pick 199, Extra Pet Slot 399, Pet Squad 699, Crystal Sack 99, Shatter Now 29, gift twins the same). To change a price later: edit the table in `docs/ROBUX_PRODUCTS.md` and `ExpectedPrice` in `MonetizationConfig.luau`, run `python tools/create_products.py --dry-run`, then without `--dry-run`, then Play and check PriceCheck shows 0 problems.
- [ ] Studio note: your account owns every pass, so a solo Play is not a normal player. Turn on F2 > Testing switches > "Ignore owned passes" (`StudioIgnoreOwnedPasses`) to play without them, or use a test player (Test > Clients and Servers). Remove the attribute before saving the place.

## 3. Who can use the developer tools

- [ ] `src/server/DebugConfig.luau`: `AllowedUserIds` is **empty** (the F2 debug menu gives crystals, passes and receipts; in a live game nobody should have it).
- [ ] `src/server/AdminConfig.luau`: `AllowedUserIds` is **only `11704150663`** (you). (Both lists checked on 2026-11-28.)

## 4. The place

- [x] Lighting uses Unified Lighting: **LightingStyle Realistic**, PrioritizeLightingQuality off (Technology no longer exists). Both are in `LightingConfig.Style`, which every server applies at start, so there is nothing to check by hand.
- [ ] Workspace > StreamingEnabled is ticked, StreamingTargetRadius 240, StreamingMinRadius 96, StreamOutBehavior Opportunistic (set in the launch fix pass; saved with the place).
- [ ] Every template MeshPart is RenderFidelity Automatic: if you rebuild templates, `tools/studio/build_templates.luau` already sets it.
- [ ] Music: the plaza and plot music for the rest of the year are two **original** tracks made by `tools/make_music.py` (2026-12-01): "Snowy Plaza" (114344352800264) and "Warm Igloo" (91954529561480), already in `AudioConfig.Music`. Listen to both (`store-assets/audio/music/WinterPlaza.ogg`, `WinterPlot.ogg`) (both approved by Roblox on 2026-12-01; `python tools/upload_models.py --check --manifest store-assets/audio/music/upload_manifest.json`). While the Christmas event is on, the carols play instead; switching it off crossfades to these (checked in Play). If you'd rather use other tracks, paste their ids there.
- [ ] Every audio file is approved: `python tools/upload_models.py --check --manifest store-assets/audio/upload_manifest.json`.
- [ ] Every asset id the game uses is the group's and approved: `python tools/check_asset_ids.py` (on 2026-11-28: 249 ids, 248 group-owned and approved plus 1 public library image; it reads the configs, now including IceLooks, LightingConfig and SwingConfig, and asks Open Cloud about each id).
- [ ] Every UI icon is approved: `python tools/upload_models.py --check --manifest store-assets/ui-icons/upload_manifest.json` (62 images, all approved on 2026-11-28, the Rebirth and Welcome Back screens' 17 included), and the leaderboard model: `--manifest store-assets/plaza/upload_manifest.json` (approved at upload).

## 5. Codes

- [ ] Launch codes that work from day one: **ICELAUNCH** (500 crystals) for the game description and socials, **THAWED** (250 crystals, shown at the end of the tutorial).
- [ ] Likes milestone codes are written but switched off: `LIKES1K`, `LIKES5K`, `LIKES10K`, `LIKES25K`, `LIKES50K`, `LIKES100K` in `src/server/CodesConfig.luau`. When the game reaches a milestone: set that code's `Active = true`, publish, and announce it.
- [ ] Put the launch code in the game description ("Use code ICELAUNCH for free crystals!").

## 6. Experience settings (Creator Hub > the game > Configure)

- [ ] **Server size: 8 players** (one per plot; `MapConfig.PlotCount = 8`).
- [ ] **Genre:** Simulation (or Simulator, whichever the Hub offers).
- [ ] **Devices:** Computer, Phone, Tablet, Console (gamepad is supported: R2/A tap; every window works with the D-pad).
- [ ] **Audio:** every sound effect is the game's own, uploaded by the group, so it plays in the group's game. Toolbox music from Roblox's licensed libraries is public.
- [ ] **Maturity & Compliance questionnaire:** fill it in (no violence, no chat changes). **Paid random items: YES.** The game has two kinds: the Mythic Block and Mythic Block x3 (random creatures, every outcome and its odds behind INFO), and luck boosts, which Roblox lists as paid random items ("probability modifier items: luck boosts"): the Lucky Ice pass, the Luck Potion and Server Luck (their numeric effect on this layer's rarity, variant and title odds before purchase, the true odds live in the Luck window while they're active).
- [ ] **Paid random items:** the Mythic Blocks and the three luck boosts (and every gift twin) are hidden and refused by the server where they're restricted (PolicyService `ArePaidRandomItemsRestricted`; a Lucky Ice owner's luck and Server Luck don't apply there); nothing to switch on. Test it with the debug switch "Paid random items restricted (region)".
- [ ] **Icon and thumbnails:** pick from `store-assets/launch/` (icon concepts and 1920x1080 thumbnails) and upload them on the Hub (Places > Start place > Icon / Thumbnails).
- [ ] **Description:** what the game is, the launch code, and the group (+10% crystals for members).
- [ ] **Studio access to API services** is only needed in Studio (DataStores); live servers always have it.
- [ ] Private servers: optional (free or a price); decide.

## 6b. The Christmas event (on until you switch it off)

- [ ] It has no dates: it is on from launch until you switch it off (`EventConfig.Christmas.DefaultOn`). To stop it (or start it again) for every server: F3 (admin window) > Events > **Christmas event in EVERY server** (On / Off). The choice is saved and holds through restarts and new servers. The advent calendar follows the real December dates by itself ("Opens 1 December" before then).
- [ ] Before 1 December: the event's uploads are approved (`python tools/upload_models.py --check --manifest store-assets/audio/music/upload_manifest.json`, the same for `store-assets/audio/upload_manifest.json` and `store-assets/ui-icons/upload_manifest.json`; the decorations were approved at upload).
- [ ] The place is saved with `ServerStorage.ChristmasTemplates` (the decorations; without them the event runs with no decorations).
- [ ] Every player wears a Santa hat while the event is on (`PlayerHats`; it never removes or hides anything they wear: a player already wearing a hat gets none). Join once with your real avatar and look at it from the side.
- [ ] When the event goes live: the festive icon (`store-assets/launch/icon_concept_1_christmas.png`, or the option with a dark tower behind the bunny, `icon_concept_1_christmas_tower.png`), thumbnails (`thumb_xmas_*`: lead with `thumb_xmas_4_tower_skyline.png`), title and description (`CHRISTMAS_REPORT.md`, "Store page text to paste"); announce the code **MERRYXMAS** (10 minutes of income, while the event is on).
- [ ] When you switch it off: the normal icon, thumbnails, title and description back.

## 7. Publish

- [ ] In Studio: File > **Publish to Roblox** (to the existing place 88645847284794, owned by the group). Rojo must be connected so the scripts are current.
- [ ] Set the game **Public** when you're ready.

## 8. One real test purchase (live game, not Studio)

Your own account counts as owning every pass (you made them), so test the pass with a second account or a friend.

- [ ] A **pass** (cheapest: Auto Pick, 199): buy it from the shop in the live game. It works at once (no rejoin): Auto Pick taps for you in your plot. Output in the Developer Console (F9 > Server): `[Purchase] <name> bought the Auto Pick pass`.
- [ ] A **product** (cheapest in the shop: Shatter Now or the Crystal Pouch, 29): buy it with a block on your mound. The block shatters; the server log shows `[Purchase] <name> Shatter Now (<id>): PurchaseGranted, gave ...`.
- [ ] Rejoin: the product's crystals or rescue are still there; the pass still works.

## 9. The first hour live

- [ ] **Developer Console > Server log** (F9 in a live server, or the Creator Hub's error reports): no red errors. Watch for:
  - `[Purchase]` lines: every receipt `PurchaseGranted`; any `NotProcessedYet` repeating means a reward can't apply (read its note).
  - `[PriceCheck]` problems.
  - DataStore warnings (throttling, failed saves). A failed load kicks the player with a message instead of overwriting their save.
- [ ] **Creator Hub > Analytics:** concurrent players, average session length (target 10-20 min), the onboarding funnel (Joined -> First tap -> First building -> First rescue -> First pet equipped -> First upgrade -> Tutorial done -> First rebirth): a big drop at one step is where players get lost. The shop funnel: opened -> viewed -> prompted -> purchased.
- [ ] **Server memory and performance** (Developer Console > Memory / Server Stats): 8 maxed plots is the heaviest case.
- [ ] **A full server on a phone:** up to 56 pets follow their players. On 2026-12-01 PetFollow went from 6.3 to 1.1 ms a frame with 56 pets on a desktop (pets moved in one batch, still ones not moved, far groups every 3rd frame); the plaza view of 8 maxed plots is still 0.9-1.3M triangles and 615-835 draw calls (`OVERNIGHT_LAUNCH_REPORT.md`, Part 6). On 2026-11-30 the Legendary stations got far versions beyond 110 studs: the plaza view from its rim went from 1.20M to 0.83M triangles and 777 to 567 draw calls, across the plots 429k to 279k and 687 to 472 (`store-assets/visual-review/perf/far_stations_*.jpg`: the same view far and full). Check frame time on a mid-range phone in a busy server.
- [ ] Join a live server yourself on a phone: the HUD, a window, tapping, buying.
- [ ] **Updates (soft shutdown):** publishing alone leaves running servers on the old version until they empty. To move everyone: Creator Hub > the game > **Configurations > Server management** > select the place > **Restart Servers**, with **"Restart only servers with outdated versions"** ticked (optionally "Delay server restart", 1-60 min). Players see an "update coming" warning (with a delay), then "Updating the game, back in a moment"; every save is written first and Roblox moves them to a new server. "Shut Down All Servers" also brings them back, through a temporary reserved server. Check it the first time on a server you're in.
- [ ] **Announcements:** F3 (admin window, you only) > Server > **Announce** (this server) or **AnnounceAll** (every server). Messages go through Roblox's text filter. Use it for "update in 5 minutes", events and likes codes.
- [ ] **Analytics after the first day:** Creator Hub > Analytics: the Onboarding, RobuxShop, **LayersReached** and **RebirthRanks** funnels; the **Economy** page (currency Crystals: where they come from and what they're spent on); the **DailyStreak** funnel; custom events **IceCometSpawned / IceCometTapped**, **Crescendo**, **Finisher**, **CodeRedeemed**, **DailyClaimed** and the rest, each split by days since joining (CustomField02). Every event, its limits and where to see it: `docs/ANALYTICS.md`.
- [ ] Hotfix plan: fix in the repo, specs, publish, then Restart Servers (above).
