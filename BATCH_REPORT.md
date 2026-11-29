# Batch report: break ice and collect pets, the Ice Comet, the HUD, picture-first UI

Work on `main`, a commit and a push after every phase (never forced).

## Summary

All six phases are done, committed and pushed to `main`.

- **Pets now boost breaking, not crystals.** Equipped pets multiply every hit (taps, Auto Pick, buildings). Crystals
  still come from damage, so faster breaking earns more too.
  - I rebalanced with the simulation, counting the +10% group bonus: pets are now +5 / 12 / 20 / 75 / 200 / 400%.
  - First rebirth: 33:26 in the simulation and **35.9 min in a live play-through** (it was 29.2 last night).
  - A new tool every 2.2–2.5 min.
  - Layer 6 first reached in run 4–5.
  - **403 rescues in 8 runs** (383 before). Every run has more except run 2.
  - "+X% breaking" with a pick icon shows everywhere a pet's bonus does.
- **The Ice Comet replaces the Golden Glacier.**
  - It lands in the plaza with a flash, a shockwave, snow and shards and a boom, then cracks apart after 60 s.
  - Walk up and tap it once for **x2 breaking for 60 s**, once per comet. The server decides everything.
  - It's a new Blender model with new sounds, all uploaded as the group and approved.
  - Tested with 2 players: each got Comet Power once, and everything timed out cleanly.
- **The HUD:**
  - the crystal counter is bottom left;
  - a bigger block bar sits at the top centre (level badge, crack-stage notches, the creature's silhouette), and it goes
    gold with sparks during Comet Power;
  - a bouncing "!" sits on REBIRTH when a rebirth is ready;
  - the comet gets a full-screen announcement with GO! and a chip with its time left.
- **Picture-first redesigns:**
  - **Shatter Now:** a burst picture, a hot orange-red button, a Robux pill and the "EPIC inside!" tag.
  - **Shop:** each card leads with its own icon and a big badge, with the sentence behind INFO.
  - **Upgrades and Build:** a big picture and a big number on each card; locked items show a silhouette and the price.
- **Fixes:**
  - server messages never stack or draw over windows, and you're never told to follow the beam to your own block;
  - the Rebirth window fits beside the menu;
  - the Pets window shows a full row of pets on phones;
  - reduced effects saves about 9% of triangles and 16% of draw calls across the ring at night.
- **Checks:**
  - all 27 specs pass (8,320 checks); one is the new `IceComet` spec;
  - every reward kind works, including Shatter Now and Double Welcome Back;
  - the gamepad and the tutorial spotlight still work;
  - every changed screen was retaken at desktop, 844×390 and 667×375;
  - every Studio test switch is cleared.

**Save the place in Studio and keep a backup copy** (File > Save to File As...). This batch built new templates in the
place (`ServerStorage.PlazaTemplates.IceComet` and `IceCometCrater`), and they live only in the place file.

## Questions for you

1. **Bonuses that might fit the new goal better as breaking bonuses** (you asked for suggestions; all still pay crystals):
   - **Creature Book page rewards** (+5% to +15% crystals): rescuing creatures is the goal now, so "fill a page, break
     faster" fits best. My first pick.
   - **Server Frost Rush** (x2 crystals for everyone, 15 minutes): as "x2 breaking for everyone" it would feel like a
     server-wide Comet Power. A good second.
   - Keep on crystals: Frost Cores (the rebirth economy is tuned on them), 2x Crystals (it says crystals), VIP and the
     crystal bundles.

   Changing either would need another simulation pass.
2. **Run 2 has about 2 fewer rescues** than before when the first run found no Epic (34 against 36 on average). Every
   other run has as many or more. Raising Rare from +20% to +25% evens run 2 out, but the first rebirth drops to 32:47,
   just under your 33-minute floor. I suggest keeping +20%.
3. **Fast tappers rebirth sooner:** 10 taps a second reaches the rebirth level at 22:42 (the doc used to say no sooner
   than 24, but that was without the group bonus). I updated the doc to the new numbers. Should the cap or the tools be
   tuned so fast tapping matters less?
4. **Big banners still show over open windows** (a new layer, "Page complete!", the Book card after its 6 s wait). You
   asked only about server messages, which now wait. Should big moments wait for windows too?
5. **Where the comet lands:** it uses the old Golden Glacier spot (0, 0, -34) in the plaza, between the leaderboards, not
   the exact centre, where the spawn and welcome sign are. Is that the place you want?

## What to check by hand

- **Save the place and keep a backup** (see above).
- **The golden bar in motion:** the shine, the shake on each tap, the jolt at a crack stage, the sparks and the end
  burst. Screenshots can only catch one frame of it.
- **A real controller:** R2 next to a comet taps it (checked with a simulated R2). GO! and the comet chip are selectable,
  but pressing A on them couldn't be tested from a script.
- **A real phone:**
  - the crystal counter sits above Roblox's thumbstick area (here a pretend screen stood in);
  - reduced effects is noticeably smoother in a full server at night;
  - other players' pets appear as they come within 60 studs.
- **The comet's look** in your own Studio window: the glow in daylight (the modeller noted Neon cyan might wash out to
  white), and the crater.

## Details

### Phase 0: the merge

`overnight-retest` was merged into `main` with a normal merge commit (`git merge --no-ff`), pushed. Your answers to its
five questions are taken up in Phases 1, 3 and 4 as the brief says.

### Phase 1: break ice and collect pets; the Ice Comet

**What changed**

- **The goal.** The design doc's overview and core loop now say it: break ice and rescue as many creatures as possible;
  crystals are the means.
- **Pets boost breaking.** Equipped pets multiply damage (taps, Auto Pick and buildings), not crystals. A Golden pet still
  has double the bonus. Crystals still come from damage (1 per point times the crystal bonuses), so breaking faster earns
  more too. In code: `EconomyRules.DamageMultiplier` (pets) and `EconomyRules.CrystalMultiplier` (Book, Crystal Yield,
  Frost Cores) replace the one `Multiplier`. `Economy.AddDamageExtra` is for server damage boosts (Comet Power), and
  `IceBlockService.Damage` applies the damage multiplier to every hit.
- **"+X% breaking" with a pick icon** wherever a pet's bonus shows:
  - the Pets window's summary line and every pet card;
  - the "Added to the Book" card, which now shows the bonus under the rarity;
  - the auto-equip message ("Auto-equipped your new Seal Pup: ⛏ +12% breaking!").

  The Rebirth screen doesn't show pet bonuses, so nothing changed there. The UI kit has a new row for it:
  `ShowcaseKit.BreakingBonus`.
- **The Ice Comet replaces the Golden Glacier.**
  - **Timing and the tap:** every 5–8 minutes it lands in the plaza, at the old landing spot (0, 0, −34), and stays 60 s.
    Walk within 12 studs and tap it once for Comet Power: x2 breaking for 60 s, once per comet. The server decides
    everything (`IceCometService`, `GameConfig.IceComet`, the `CometTap` remote with no arguments).
  - **What you see:** the landing is a flash, a shockwave ring, a burst of snow and ice shards and a low boom. It stands
    steaming and sparkling with a soft cyan-gold light, then cracks apart into its six chunks and fades. Tapping it gives a
    flash, a chime and sparks, and you glow faintly cyan while Comet Power lasts.
  - **The model** is new: `tools/blender/ice_comet.py`, the comet and its scorched crater, 9.4k triangles, asset
    105490691103703, approved.
  - **New sounds** (made by `tools/make_sfx.py` and uploaded as the group): `CometBoom` 132584989953974 and `CometChime`
    86941192793633. Both were *pending review* at upload.
- **What was removed:** the Golden Glacier's health, top tapper x5, escape logic and gold tap bar are gone, and so are
  `GoldenGlacierService`, `GoldenGlacier.client`, the `GoldenTap` remote, the gold landing ring and the `GoldenAlarm`
  sound.
- **Renamed:**
  - analytics events: `IceCometSpawned` and `IceCometTapped`;
  - the economy source: `IceComet` (sku `CometPower`), the crystals Comet Power adds;
  - debug: "Ice Comet: spawn a comet now" and "...make the standing comet fade now";
  - visual review: `world/ice_comet_landing`, `_standing`, `_fading` and `day-night/ice_comet_<look>`.
- **New icons**, 29 of them, uploaded as the group and approved, ids in `UITheme.Icons`. They're for this phase and the
  next ones:
  - `Breaking` (the pick), `IceComet`, `Crystal` and `EmptyBox`;
  - `Layer1`–`Layer6` and `ShatterBurst`;
  - `Creature_<Id>` for all 18 creatures.

**The rebalance** (`tools/economy_sim.py --runs=8`, 3 seeds, 4 taps a second, now counting the +10% group bonus).

| Rarity | Bonus before (crystals) | Bonus now (breaking) |
|---|---|---|
| Common | +10% | +5% |
| Uncommon | +25% | +12% |
| Rare | +50% | +20% |
| Epic | +100% | +75% |
| Legendary | +200% | +200% |
| Mythic | +400% | +400% |

The early rarities, which a first run equips, are small, so the first run doesn't speed up. The deep-layer rarities stay
big, so later runs go deeper. Nothing else changed: no costs, HP or tool numbers.

| Target | Before (pets on crystals) | Pets on breaking at the old % | **Now** |
|---|---|---|---|
| First rebirth (level 31), 4 taps/s, 3 seeds | 32:00 (30:53, 31:39, 33:27) | 27:10 | **33:26** (34:28, 30:04, 35:47) |
| A new tool every 2–3 min in run 1 | 12 tools by ~27 min | | **12 tools, one every 2.2–2.5 min** |
| Layer 6 first reached | run 5 (all seeds) | run 3–4 | **run 4** (seeds 1, 2), **run 5** (seed 3) |
| Rescues per run, runs 1–8 | 31, 36, 37, 47, 53, 59, 60, 60 (383 in all) | 34, 39, 47, 61, 66, 66, 67, 67 | **31, 34, 37, 48, 57, 64, 66, 66 (403 in all)** |

Notes on the table:

- **The before column already misses the target.** With the group bonus counted, the old balance was 32:00, just under
  33–37. Without it, it was 34:47, as last night's report said.
- **Run 2 dips.** It has 2 fewer rescues than before when the first run found no Epic. Every other run has as many or
  more, and the 8 runs together have 20 more.
- **Other tap speeds:** 2 taps/s 40:15, Auto Pick (4 + 2) 28:46, 7 taps/s 26:56, 10 taps/s 22:42. The doc's "about 28 at
  7" and "no sooner than 24 at the cap" were set without the group bonus. I updated the doc to the new numbers rather than
  tuning those speeds too.

Time between rescues by layer, the sled ride included:

| | L1 | L2 | L3 | L4 | L5 | L6 |
|---|---|---|---|---|---|---|
| Run 1, before | 26 s | 50 s | 115 s | 203 s | – | – |
| Run 1, now | 26 s | 54 s | 120 s | 190 s | – | – |
| Runs 2–3, before | 12 s | 15 s | 45 s | 132 s | – | – |
| Runs 2–3, now | 13 s | 19 s | 47 s | 125 s | 123 s* | – |
| Runs 4+, before | 3 s | 2 s | 3 s | 21 s | 59 s | 117 s |
| Runs 4+, now | 3 s | 2 s | 3 s | 15 s | 41 s | 93 s |

\* Only the seed that reached Layer 5 in run 3 counts here.

The full output is in `docs/economy_sim_2026-11-28.txt` (now) and `docs/economy_sim_2026-11-28_before.txt` (before).
Comet Power isn't in the simulation, just as the Golden Glacier wasn't. It doubles damage for 60 s about once every 6.5
minutes, if the player walks over.

**Decisions**

- **Where it lands:** the old landing spot (0, 0, −34) in the plaza, not the exact centre, which is the spawn and the
  welcome sign.
- **When a tap counts:** a tap anywhere on the screen counts while you stand within 12 studs of the comet (like tapping
  the ice). The server allows 4 studs more, for a moving player. It answers one `CometTap` per comet, and asks are
  limited to one every 0.2 s.
- **The rock is solid:** the comet's meshes don't collide, so the client adds an invisible ball collider (7.5 studs) and
  you can't walk into it. The crater is walk-through.
- **No rushes in offline earnings:** they now leave out every rush. Before, a Server Frost Rush running in the server you
  joined doubled your offline pay.
- **Who sees the glow:** everyone sees a Comet Power player glow (a Highlight and a soft light on every client).
- **Phase 1's screen messages are simple:** a toast on landing, and a banner on Comet Power. Phase 2 replaces them with
  the full announcement, the chip, GO! and the golden bar.

**Checks**

- All 26 specs pass. They were updated for the split multipliers, the comet, the renamed events and the doc's new pet
  table.
- A Play test of the comet:
  - a tap from 30 studs away was refused;
  - a tap from 10 studs gave x2 for 59.4 s;
  - a second tap changed nothing;
  - the comet, the crater and the player glow showed;
  - the debug readout said "damage: pets 1.000 x Comet Power 2.00 = 2.000";
  - Output had no errors.


### Phase 2: the HUD rework and the comet's moments

**What changed**

- **The crystal counter** is in the bottom-left corner now: a big crystal icon (`Crystal`), the amount in big numbers,
  "+N/s" under it.
  - It never covers the menu: when the menu's column reaches that low, it moves beside the column.
  - On touch screens it sits above the thumbstick area (the bottom 36% of the screen, at most 170 px).
  - It still hides while a window is open.
  - Nothing flew to the old counter, so nothing needed retargeting.
- **The block bar** is at the top centre, just under Roblox's top bar, about twice as tall and 1.8 times as wide as
  before (`BlockBar`, sizes and colours in `UITheme.BlockBar`).
  - A round badge on its left end shows the layer's icon (`Layer1`–`Layer6`) and the level number.
  - The HP left shows in short form inside the bar, with notches at the four crack stages.
  - The creature's picture sits on its right end as a dark silhouette. It gets a rarity-coloured frame once 40% is
    cracked, the existing reveal rule.
  - It shows only in your own plot, as before.
  - The "Level · Layer" and "REBIRTH READY" lines are gone (`RebirthConfig.GoalFromLevel` with them). A glowing,
    bouncing "!" bubble sits on REBIRTH while a rebirth is ready.
- **The bar during Comet Power:**
  - it grows (x1.15) and turns gold, a shine sweeps across it every 1.6 s, and its gold outline pulses;
  - it shakes 2.5 px on each of your taps and jolts 8 px at each crack stage, and the fill flashes on each tap;
  - sparks and embers fly off its edges (9 a second, more on taps and stages);
  - a "×2" pill with a crown of flames and the seconds left sits on its end;
  - when the boost ends, a burst of light, and it shrinks back;
  - reduced effects: 30% of the shake, no sparks.
- **The Ice Comet announcement** (`IceComet.client`):
  - The screen's edges flash cyan, then "ICE COMET!" slams in with a small shake and sparkles, with the `IceComet`
    picture and "Tap it once for x2 breaking!".
  - A big green GO! teleports you through `GoHome "Comet"`, under the PLOT button's server rules and shared 3 s
    cooldown. The server picks a spot 18 studs from the comet, on the plaza side. GO! is hidden if you're already in the
    plaza.
  - After 3.6 s it shrinks into a chip in the new `Chips` row: "ICE COMET 0:54 GO!". Tapping the chip does GO!. The chip
    goes when you tap the comet or it fades.
  - Your tap plays a "COMET POWER x2!" burst through the banner queue, then the golden bar takes over.
  - It waits for `Banners.Free()` (no banner showing or queued, nothing held), then holds the queue while it shows. The
    Book card now waits for `Banners.Free()` too, so neither draws over the other.
  - Reduced effects: no edge flash, no sparkles.
- **Chips under the bar** (`ShowcaseKit.Chip`): the comet's time left; Comet Power while you're away from your plot (in
  your plot the bar wears it); the Server Frost Rush.

**Decisions**

- **The bar's shake follows your taps, not every hit.** Your counted taps (`TapFeedback.Tapped`) shake it and flash the
  fill. Building ticks land 4 times a second, so shaking on those would never stop.
- **"Desktop" shots use the touch layout.** The visual review's desktop size is a pretend screen, so its menu sits top
  left and the counter beside it. A real desktop window puts the counter in the bottom-left corner (checked at
  1565×646).
- **Name tags now keep clear of the bar** (`NameTags.client`), where they used to keep clear of the old counter.

**Checks**

- All 26 specs pass.
- In Play:
  - the HUD in your plot, the announcement, the chip, GO! (landed 18 studs from the comet), the tap, the burst and the
    golden bar all work at desktop, 844×390 and 667×375 (visual review: `ui/hud`, `hud_rebirth_ready`, `hud_plaza`,
    `comet_announcement`, `comet_chip`, `comet_power_burst`, `hud_comet_power`);
  - the bar clears the menu at 667×375;
  - no errors in Output.
- **Bug found and fixed:** at 667×375 the comet announcement drew over an "Added to the Book" card that arrived just
  after it. The Book card now waits for the comet.


### Phase 3: the picture-first redesigns

**What changed**

- **Shatter Now:**
  - the `ShatterBurst` picture (an ice block bursting apart with a lightning burst) sticks out past the button's left
    edge;
  - "SHATTER NOW!" in big chunky white letters, two lines, with a thick dark outline and a 4° tilt, on a new hot
    orange-red button kind (`UITheme.Buttons.Shatter`) with a gold rim;
  - the price is a green Robux pill on the top-right corner;
  - for Rare and better, it's 1.25x bigger with a tag in the rarity's colour under it ("MYTHIC inside!" and the
    creature's silhouette, from the new `Creature_<Id>` icons);
  - a shine sweeps across it every 3.2 s, and it wiggles ±2.2° (±0.6° with reduced effects) and pulses when big.
- **The Shop:**
  - each card leads with the item's own icon. These are the approved product icons already on Roblox: their
    `IconImageAssetId`s are now in `UITheme.ShopIcons`, so nothing was uploaded again.
  - a big gold badge from `MonetizationConfig.Shop.Badges`: x2, +2 taps/s, +20%, +1 slot, +2 slots, LUCK x2, 10 min,
    1 h, 6 h, 24 h, BREAK!, x2 everyone, 1 block, 3 blocks;
  - every card has an INFO button with its sentence, plus the odds for the paid random items;
  - prices stay on the big green button;
  - on short screens, the name and the badge share the top line.
- **Upgrades:**
  - each tile is a big picture (104 px), a big gold number from the new `EconomyRules.Badge` (30/tap, x2, +10%, -1 s,
    45 s, +1%), the name small under it, and the price on its button;
  - later tools are silhouettes with their price, where they used to say "???" and "Tool 15 of 18";
  - Owned shows the `EmptyBox` crate and "Nothing yet" when empty;
  - on a short window (under 420 units: the landscape phones) the tiles go compact, so a whole row shows with its buttons.
    This is one of your Phase 4 items, done here.
- **Build:**
  - each card leads with a bigger building picture, the name, the number owned big ("x12"), and the pick icon with
    "8/s each";
  - the share bar, the pips and the price button stay;
  - a locked building shows only its dark silhouette and its price, where it used to say "???" and "Keep earning
    crystals to find out...".

**Decisions**

- **Auto Pick's badge** is "+2 taps/s", not "AUTO", which its icon already says.
- **Building cards keep the detail pips and the share bar:** they are pictures, not sentences. The "N more to
  Masterwork" caption stays short.

**Checks**

- All 26 specs pass. New checks:
  - every pass and product has a shop picture and a badge;
  - every upgrade has a big number.
- Visual review at the three sizes: `ui/shatter_offer_normal` and `_rare`, `ui/window_shop` (and its tab),
  `ui/window_upgrades` (and its Tools and Owned tabs), and `ui/window_build` with its four amount tabs.
- **Bugs found and fixed:**
  - the Robux pill covered "SHATTER", so the words now break into two lines clear of it;
  - at 667×375, "Nothing yet" overlapped the bottom line, and the Tools tab's buttons fell below the fold.


### Phase 4: fixes and phone savings

**Welcome Back's stacked server message** (`offline_earnings_popup`):

- **Never twice at once:** a toast whose text is already on screen or waiting is dropped. The three identical lines came
  from three rolls of the same Mythic block in the visual review's setup, and in a busy server they can come from
  several plots.
- **Never over a window:** toasts wait while any window is open and show when it closes. One that has waited 30 s is
  dropped, so nothing stale appears.
- **Never to the owner:** "X's ice holds a Mythic creature! Follow the beam..." and "X freed..." now go to every other
  player, not the block's owner (`IceBlockService`, `fireOthers`). The owner already sees the glow, the bar's rarity
  frame and the rescue banner.
- **Checked:** the retaken Welcome Back shots at all three sizes show no pink lines.

**The Rebirth window** now fits beside the menu at every size. `UIKit.Window` has a new option, `besideMenu = true`: the
window takes the screen's width right of the HUD's menu column and centres in it. Only the Rebirth window uses it, and
the BOOK % stays in view at desktop, 844×390 and 667×375.

**Phone savings:**

- With reduced effects on:
  - no northern lights, and the lamps cast no light (their bulbs still glow);
  - other plots' stations show without their upgrade parts (`LocalTransparencyModifier`, set again whenever a station
    is rebuilt or streams in);
  - only your own pets and those of players within 60 studs show.
- For everyone, pets further than 100 studs from the camera follow their owner without animating (it was 220).
- **Measured across the ring at night,** 8 maxed plots, level 400, Studio 1565×646:

| View | Reduced effects off | Reduced effects on | Change |
|---|---|---|---|
| Across the ring (from behind your plot) | 1,075k triangles, 625 draws | 978k triangles, 524 draws | −9% triangles, −16% draws |
| High over the ring | 1,025k triangles, 524 draws | 967k triangles, 509 draws | −6%, −3% |

  - With it on, the aurora was gone, 51 lamp lights were off and 661 upgrade parts on other plots were hidden.
  - Render CPU went from 12.0 to 11.8 ms. Studio was in the background, so its frame rate (15 fps) isn't meaningful.
  - Before this change, reduced effects only halved particles, so its draw calls matched the "off" column.
  - The pet savings need other players, so they aren't in these numbers.

**The Pets window on landscape phones** (a window under 480 units tall):

- the slots shrink to 64 units (about 48 px), and the summary moves beside them in a shorter form ("0/1 · +0% breaking ·
  18/50");
- the pet cards shrink to 112 units and the buttons to 50 units (about 38 px);
- the feedback line shows over the summary for 4 s instead of taking a row;
- at least one full row of pet cards, with names and bonuses, now shows at both 844×390 and 667×375;
- on a narrow card "+400% breaking" shrinks to fit (`ShowcaseKit.BreakingBonus` has a `fit` option).

**Also done:** Upgrades > Tools at 667×375 and the Owned tab's "Nothing yet" crate were both done in Phase 3.

**Bug found and fixed:** the first version of the short Pets layout failed in Play (a layout object declared after the
function that used it). It was caught by the retake and fixed.

**Left alone:** big banners (a new layer, "Page complete!", the Book card after its 6 s wait) can still show over an open
window. You asked only about server messages, so I didn't change how big moments behave.


### Phase 5: the re-test

**A fresh new player to the first rebirth** (StudioFreshSave and StudioIgnoreOwnedPasses; a bot taps 4 a second,
follows the tutorial, buys the best payback, redeems the two codes, uses PLOT at minute 3; full log in
`docs/playthrough_2026-11-28_breaking.txt`):

| Milestone | Time |
|---|---|
| Tutorial done, first building, first pet equipped | 0.3 min |
| Tool 3 / 4 / 5 / 6 | 1.6 / 3.8 / 6.7 / 10.1 min |
| Layer 2 (Blue Ice) | 4.5 min |
| First Rare (the first run's guaranteed one) | 5.2 min |
| Tool 7 / 8 / 9 / 10 / 11 / 12 / 13 | 12.5 / 13.8 / 16.8 / 20.2 / 22.2 / 27.2 / 29.7 min |
| Layer 3 (Ancient Ice) | 13.8 min |
| **Rebirth level (31), first rebirth: +4 Frost Cores** | **35.9 min** (target 33–37; last night 29.2) |

- **Rescues:** 30, against 30 in the simulation. Time between rescues: Layer 1 26 s, Layer 2 55 s, Layer 3 133 s
  (longest 3.4 min), against 26 / 54 / 120 s in the simulation.
- **Tools:** 12 in the run, one every 2.5 min on average.
- **Where a new player could get stuck:** nowhere, by the bot's measure. It never waited more than 4 minutes for its next
  purchase. The slowest stretch is Layer 3's last few blocks (2–3.4 min each), the intended pull to rebirth.
- **Pets:** one pet is equipped all run (1 slot), the guaranteed Rare from level 11, so pets add +20% breaking for most
  of the first run.

**An Ice Comet with 2 players** (Test > Clients and Servers):

- Both clients saw the comet and the announcement.
- Each player's tap from 40 studs was refused. GO! put each 18 studs from the comet, and a tap from 10 studs gave x2
  (59.3 s left). A second tap changed nothing. The server showed "damage: pets 1.000 x Comet Power 2.00" for each.
- Each saw the other glowing.
- After the comet's 60 s and the boost's 60 s, on both clients: the comet faded, the chip went, the gold bar's badge was
  gone and so was the glow.
- The server logged `IceCometSpawned` for both players, `IceCometTapped` for each, and "comet 1 faded; 2 player(s)
  tapped it".

**Every reward kind through the simulated receipt** (the real receipt handler), on a fresh save:

- the four crystal bundles (3.96K, 15.8K, 95K, 380K);
- Shatter Now (the block shattered);
- the Server Frost Rush;
- Mythic Block x3 (3 waiting; the duplicate receipt gave nothing), and the single Mythic Block (4 waiting; the next block
  was a Mythic Block at level 60);
- a gifted pass (Lucky Ice owned);
- Double Welcome Back (paid the 79.2K once, with buildings for an offer; the duplicate gave nothing);
- Auto Pick taps 2 a second, and with 50 own taps a second asked, the total stays at the 10-a-second cap.

**Gamepad:**

- Shop, Upgrades, Build, Pets and Rebirth each open with the selection inside the window. The Shop has 33 selectable
  buttons (every buy and INFO), and Rebirth starts on its close button.
- The comet chip is selectable, and a simulated R2 next to a comet tapped it.

**Tutorial spotlight:** each of the steps (the block, BUILD, the Ice Pick Post's buy button in the redesigned Build
window, PETS, EQUIP BEST in the redesigned Pets window) still lights the right thing, at desktop and 667×375.

**Specs:** 27 of 27 pass (8,320 checks), including the new `tests/IceComet.spec.luau` (30 checks: one tap per player per
comet, reach, the cooldown, GO!'s spot). Its rules live in `IceCometRules`, pulled out of the service so they can be
tested.

**Visual review retaken** (90 pictures, the UI ones at desktop, 844×390 and 667×375; all in `store-assets/visual-review/`):

- **The HUD:** `ui/hud`, `hud_rebirth_ready`, `hud_plaza`, `hud_comet_power`.
- **The comet's screen moments:** `ui/comet_announcement`, `comet_chip`, `comet_power_burst`.
- **The comet in the world:** `world/ice_comet_landing`, `_standing`, `_fading`, and
  `day-night/ice_comet_day`, `_pinkdusk`, `_night`.
- **The redesigned screens:** `ui/shatter_offer_normal` and `_rare`, `ui/window_shop`, `window_upgrades`,
  `window_build`, `window_pets`, `window_rebirth`, `window_rebirth_ready`, `ui/offline_earnings_popup`, `book/card`.
- **The tutorial steps.**
- **A note on the announcement shots:** they often show a Book card instead. The visual review's setup frees several
  creatures first, and the announcement correctly waits for their cards. A separate check placed it (below).

**Bugs found and fixed:**

- **The announcement covered the menu at 667×375.** At narrow sizes the comet announcement drew over the menu column, so
  it now moves beside the menu and shrinks to fit, like the big banners. Measured: its left edge is at 144 px, the menu's
  right edge at 137.
- **The shop icons belonged to your account.** The 15 images I first took from the products were owned by you, not the
  group (`check_asset_ids.py` found them), so they're replaced by group uploads of the same files, all approved.

**Asset check:** `python tools/check_asset_ids.py` now reports 295 ids in the configs: 294 group-owned and approved,
0 problems, and 1 public library image skipped. The first run found the 15 account-owned shop icons above. The comet
sounds and every new icon are approved.

**Studio test switches:** all cleared (`StudioFreshSave`, `StudioIgnoreOwnedPasses`, `StudioScreenSize`,
`StudioGamepad`, ...). The Workspace has no attributes left.

## Follow-up batch: a calmer Shatter Now, a chipping bar, PLOT at the bottom, your answers

**What changed**

- **Shatter Now** no longer wiggles, bounces or pulses. The shine sweeps across it once every 8 seconds (it was 3.2). Its
  look is unchanged: the picture, the outlined words, orange-red with a gold rim, the Robux pill and the rarity tag.
- **The block bar chips.**
  - On each of your taps, up to 3 tiny ice flakes chip off the end of the fill and fall away in 0.35 s, and the fill's
    edge glints white.
  - The flakes come from a pool of 10, so at most 10 show at once.
  - A normal tap no longer shakes the bar. Comet Power keeps its gold look, shaking and sparks.
  - Reduced effects keeps the glint and drops the flakes.
  - Measured with a simulated gamepad R2: up to 6 flakes on screen at once, the glint showed, and the bar moved 0 px.
- **PLOT is one big button at the bottom middle** (the igloo and "PLOT"), clear of the counter, Shatter Now, the
  thumbstick, the jump button, the chips and the banners at all three sizes.
  - The left menu now has 7 buttons with no gap where PLOT was.
  - Roblox's backpack bar was already hidden (`TapInput.client`, `SetCoreGuiEnabled(Backpack, false)`).
  - The tutorial's dimming covers it like the other buttons, and it's a selectable button for the gamepad.
- **Your answers:**
  - **a. Book page rewards are breaking bonuses now**, with the Server Frost Rush staying on crystals.
    - The Book window, "Page complete!" and the design doc now say "+X% breaking". The code moved them from
      `EconomyRules.CrystalMultiplier` to `DamageMultiplier`, and the config field is now `BreakingBonus`.
    - **Numbers changed:** with the same percentages the first rebirth fell to 32:59, just under 33. As you asked, I
      adjusted the Book pages, not the pets: **Common and Uncommon are now +3%**; Rare 10%, Epic 10% and Legendary 15%
      are unchanged.
  - **b.** Rare stays at +20%. **c.** Fast tapping stays as it is. **e.** The comet's spot is unchanged.
  - **d. The rescue banner:**
    - it's smaller (about 3/4) and shows the creature's picture;
    - it leads with the breaking bonus ("Seal Pup rescued! +12% breaking"), with the rarity and crystals as a smaller
      second line;
    - it never draws over an open window: it waits, and after 4 s becomes a toast that shows once the window closes;
    - `Banners.Big` has a new options table: `Small`, `Image`, `WaitForWindows`.
- **The economy simulation after (a)** (with the group bonus):
  - **first rebirth 33:21 at 4 taps a second** (the seeds give 34:21, 30:04 and 35:37);
  - Layer 6 first reached in run 4;
  - rescues per run 31, 37, 39, 54, 60, 65, 67, 68, which is **421 in 8 runs** (403 before). Run 2's dip is gone (37,
    where it was 34);
  - other speeds: Auto Pick 28:41, 7 taps a second 26:54, 10 a second 22:33;
  - full output in `docs/economy_sim_2026-11-28.txt`.

**Checks**

- **Specs:** 27 of 27 pass (8,321 checks).
- **Retaken:** `ui/hud`, `ui/hud_chip` (new, mid-chip), `ui/hud_comet_power`, `ui/shatter_offer_normal` and `_rare`,
  `ui/plot_teleport` (the PLOT button and the left menu are in all of these), `ui/window_book`, `book/page_complete`,
  `rescue/Common`, `rescue/Legendary`, `rescue/new_badge` and the tutorial steps, each at desktop, 844×390 and 667×375
  where it has those sizes.
- **Studio:** Studio was in Play mode when I started (your test, probably), so I ended it to run the simulation. Every
  Studio test switch is cleared.

**What to check by hand**

- **The chipping in motion:** flakes and the glint as you tap. They're tiny and quick, so pictures hardly show them.
- **Shatter Now:** whether it now feels calm enough.
- **PLOT on a real phone:** clear of the thumbstick and the jump button, and easy to hit with a thumb.
- **A real controller:** that the D-pad moves from the menu down to PLOT, and that A presses it.
- **The rescue banner:** open a window and break a block from Auto Pick or buildings. It should wait, or become a short
  message.
- **Save the place in Studio and keep a backup copy.**

## Two fixes: the bar chips at its edge, and the gamepad

**The cause of the zoomed-in screen.** It wasn't the game. Studio's Device Simulator was set to **PS5** with the
scaling **"Scale to Physical Size"**, which draws a 1080p TV at its physical size on your monitor: far bigger than
Studio's viewport, so it showed a scrolled-in corner with scrollbars, and windows looked cut off. The game draws the
whole 1080p screen correctly (Studio's own capture of the same moment shows all of it). The game's UI scale never
depended on the gamepad, and the camera's default distance (12.5 studs) and zoom limits were already the mouse's. I
set the simulator's scaling to **Fit to Window** (Studio's Device Simulator bar, or `StudioDeviceSimulatorService`).

One real difference I found on a real controller: **Roblox's camera cycles 20 → 10 → first person when you click the
right stick (R3)**, which is easy to do by accident while turning the camera and looks exactly like a sudden zoom-in.

**What changed**

- **The block bar chips at its edge.** The flakes came off the badge because the bar's track starts underneath the
  badge: as a block nears breaking, the fill's end sat under the badge, and new flakes could flash for one frame at
  their old spot. Now:
  - the empty bar ends at the badge's right edge (the crack-stage notches moved to match), so the edge is always in
    view;
  - on each hit a small chunk of the fill breaks off that edge and tumbles down with a few tiny flakes, the edge turns
    jagged and cracked (bites cut into the fill's end, two hairline cracks) and glints, then settles in about 0.2 s;
  - every piece is placed the moment it spawns; the badge and its icon stay still; pools: 3 chunks, 10 flakes;
  - reduced effects keeps the jagged edge and the glint, without the chunk or flakes; Comet Power keeps its gold look
    and shaking (the chunk turns gold too).
- **Gamepad:**
  - **UI scale:** a gamepad on a PC monitor uses the desktop scale. Only a TV across the room
    (`GuiService:IsTenFootInterface()`, a console) scales menus and the HUD up, by 1.2 (`UITheme.Scale.TenFoot`); every
    window still fits the screen. New Studio switch `StudioTenFoot` to test it.
  - **Camera:** R3 steps between 12.5, 20 and 30 studs and never goes into first person (`PlotCamera.client`). The
    default distance and limits are untouched, so they match the mouse.
  - **Lists:** a scroll list with buttons in it is no longer selectable itself (`UIKit.Scroll`). It was catching the
    D-pad over its own buttons, so most of Build's, Upgrades' Tools, the Shop's and the Pets window's buttons couldn't
    be reached. A list of pictures without buttons stays selectable, for the right stick.
  - **The debug and admin windows** now work with a gamepad: opening selects the target button, the selection stays
    inside, and B closes the picker, then the window.
  - With a pretend screen size and `StudioGamepad`, the HUD keeps the PC layout (`UIKit.TouchLayout`), so gamepad shots
    show what a controller player on a PC sees.
- **New tool:** `python tools/gamepad_audit.py` opens every screen the way a controller does (A, Return in the test),
  walks the selection round it with the D-pad's moves and lists anything it can't reach, then closes it with B.
- **The gold selection rim never showed** (found while checking the shots). Roblox draws a control's selection image
  but not the children inside it, and the kit's rim was a `UIStroke` inside a Frame, so a controller player saw no
  highlight on any of the game's buttons. It's now one picture: a white rounded ring (`store-assets/ui-icons/
  SelectionRing.png`, uploaded as the group, **approved**, `UITheme.Icons.SelectionRing`), 9-sliced and tinted gold
  (`UITheme.SelectionRim`). Without the picture it falls back to a light gold tint.
- **The visual review tool** now leaves the camera free afterwards. Two causes: a render step can only be unbound by
  the script run that bound it, and MCP's `execute_luau` puts the camera type back when a script ends (both in
  AGENTS.md). New sizes for the gamepad shots: 1920x1080 and 1366x768.

**Checks**

- **Gamepad reach** (`tools/gamepad_audit.py`, every control a screen shows, every tab, opened with A and closed
  with B):
  - all 12 screens pass at **1920×1080** and at **1366×768**: the HUD (with PLOT, Shatter Now, the comet chip, the
    gear), Build, Upgrades (all 3 tabs, Tools included), Pets, Book (7 tabs), Rebirth, Shop (2 tabs), Codes,
    Settings, Welcome Back, and the debug and admin windows;
  - on **Studio's Xbox device** (a ten-foot screen, Fit to Window): HUD, Upgrades, Pets, Shop, Book and Rebirth
    pass, and the Shop fits at the bigger TV scale.
- **The chipping**, measured while tapping with simulated R2: chunks start within 5 px of the fill's edge, at most
  2 chunks and 6 flakes at once, no flake ever over the badge, the badge moved 0 px, and the jagged edge and the
  glint showed on each tap.
- **The camera:** R3 goes 12.5 → 20 → 30 → 12.5 studs, and the zoom limits stay 0.5–128.
- **Specs:** 27 of 27 pass (8,323 checks).
- **Retaken:**
  - `ui/hud_chip` at desktop, 844×390 and 667×375;
  - new **`gamepad/`** shots at 1920×1080 and 1366×768: `hud_plot`, every window (`window_build`, `_upgrades` with its
    Tools and Owned tabs, `_pets`, `_book`, `_rebirth`, `_shop`, `_codes`, `_settings`), `welcome_back`,
    `shatter_now` and `comet_go`, each with the gold rim on what A would press;
  - `debug_window` (1920×1080 only: the debug window places itself on the real viewport, not a pretend screen);
  - `tv_hud` and `tv_window_shop` (the TV scale).
- **Studio:** Studio was in Play on the PS5 device when I started (your test), so I ended it. The simulator is back
  on **PS5, now Fit to Window**. Every Studio test switch is cleared.

**What to check with your real controller**

- **Zoomed-in look:** in the Device Simulator bar, keep the scaling on **Fit to Window** (or set the device back to
  none to play in the plain viewport).
- **The gold rim** moves with the D-pad on every screen. On **Shatter Now** it sits around a button that already has a
  gold rim: check it reads as selected.
- **Reaching things:** D-pad left picks the menu, down from CODES goes to PLOT, A opens a window and lands on its first
  tab, the list scrolls as you go down, and B closes it and returns to the button.
- **The right stick:** click it to step the camera 12.5 → 20 → 30 studs. It should never go into first person.
- **The comet's GO!** and **Welcome Back's x2 / Claim!** with A.
- **The chipping:** the bar's end chipping as you tap, with the badge still.
- **Save the place in Studio and keep a backup copy.**

## The breaking happens on the bar itself

**What was causing the effect at the ends.** The bar's track runs under both end pictures (half the badge's width on
the left, half the creature icon's on the right), and the fill used the whole track. The last fix moved the empty
end to the badge's edge, but at full HP the fill still ended under the creature icon, so a fresh block's chips spawned
there. On top of that, the chips were drawn above both end pictures and the chunk flew up and to the right, Comet
Power's per-hit sparks (ZIndex 20) came off the whole track including the parts under the ends, and Comet Power's shake
moved the whole bar, ends included.

**What changed** (`BlockBar`, `UITheme.BlockBar.Ice`)

- **Structure:** the fill spans only the visible part between the ends (full = the creature icon's edge, empty = the
  badge's edge). Everything that moves (the fill, cracks, chips, Comet Power's shake and sparks) is in `Bar`, drawn
  beneath the two ends, which are separate and never move. Chips are kept inside the span.
- **An ice slab:** a three-step frosty gradient, a pale band along the top and six light diagonal streaks fixed along
  the bar (they stay put as the fill shrinks). The HP numbers sit on top.
- **Cracks:** dark lines with a thin white edge spread across the fill (in about 0.18 s) at each crack stage: 2, then
  3, 3 and 4 more, each longer and thicker. They go where the ice still is when that stage arrives, follow a pattern
  seeded by the block, and clear for a new block. In gold during Comet Power.
- **Chipping:** a chunk (the fill's colours, outlined) breaks off just inside the moving edge with 3 tiny flakes; a tiny
  pop, then they drop below the bar and fade. The edge turns jagged (bites cut into the fill's end) and glints, then
  settles in 0.22 s. Pools of 3 chunks and 10 flakes.
- **Reduced effects** keeps the cracks, the jagged edge and the glint, without the chunk or flakes. **Comet Power**
  keeps its gold look and shaking (the bar only), with the same cracks and gold chips.
- **Proof tool:** `python tools/bar_chip_strips.py` (Studio switches `StudioBarFreeze` / `StudioBarStep` freeze the
  bar's clock and step it, since a screen capture takes about a second).

**Checks**

- **The strips** (`store-assets/visual-review/ui/bar_chip_80.jpg`, `_50`, `_10`): one tap, 8 frames 0.03 s apart. Screen
  positions at 1920×1080 (the badge ends at x=785, the creature icon starts at x=1150, the bar's bottom is y=126):

  | Fill | Edge x | Chunk at 0.00 s | Chunk at 0.21 s | Flakes at 0.00 s | Flakes at 0.21 s |
  |---|---|---|---|---|---|
  | 80% | 1076 | (1072, 98) | (1069, 120) | (1074,103) (1074,106) (1069,102) | (1075,127) (1078,126) (1069,119) |
  | 50% | 968 | (963, 102) | (964, 127) | (962,102) (963,95) (965,104) | (955,126) (963,117) (962,125) |
  | 10% | 823 | (819, 104) | (816, 125) | (820,114) (817,114) (821,101) | (815,139) (811,134) (819,121) |

  Every chip starts 3–6 px inside the fill's edge, stays at least 25 px clear of the badge and 70 px clear of the
  icon, and falls to the bar's bottom edge or past it within 0.21 s.
- **Comet Power**, while tapping: the bar shook up to 7 px; the badge and the creature icon moved 0 px in all 241
  frames; the chunks were gold; no chip ever overlapped either end.
- **Reduced effects**, while tapping: no chunk or flake shown, while the glint, the jagged edge and the stage-3 cracks
  did show.
- **Retaken:** `ui/hud`, `ui/hud_chip`, `ui/hud_comet_power` at desktop, 844×390 and 667×375. (`hud_chip` at the phone
  sizes looks at the sky; it did before this batch too.)
- **Specs:** 27 of 27 pass (8,323 checks).
- **Studio:** the simulator is back on PS5, Fit to Window; every Studio test switch is cleared.

**What to check by hand**

- The chipping while you tap, at full HP (by the creature icon) and near the end of a block (by the badge): it should
  come off the fill's end, inside the bar.
- Whether the cracks read well at each stage and the numbers stay easy to read.
- **Save the place in Studio and keep a backup copy.**

## Mythical top pets: enormous Legendary and Mythic creatures

(The brief ended at "4. Update"; I took it as: update the design doc, AGENTS.md and the specs, retake the shots, run
every spec, commit and push.) Your reference pictures weren't in `references/`, so I worked from your descriptions.

**The four new designs** (the saved ids are unchanged; the icons, the Book and every window use the new names):

| Creature | Saved id | Rarity | Look | Triangles (far) |
|---|---|---|---|---|
| Frost Wyrm | FrostDragonHatchling | Legendary | armoured ice dragon: deep blue scales under silver plates with gold trim, a pale segmented belly, crystal-membrane wings on dark finger veins with a glowing frost edge, frost horns, crystal spikes down its spine and tail, tucked claws, glowing blue eyes, frost in its jaws | 13.2k (3.1k) |
| Blizzard Phoenix | SnowPhoenix | Legendary | bird of icy flame: three layered rows of feathers per wing, each white at its base burning out to blue with a glowing tip, a long blazing five-plume tail, a flame crest, a gold beak, glowing eyes | 7.4k (1.7k) |
| Aurora Kitsune | AuroraFox | Mythic | white spirit fox with indigo markings, nine tails fanned behind it, each white at the root running through the northern lights' colours (every tail in its own order) to a glowing tip, a glowing crest and leg markings | 10.6k (2.4k) |
| Glacier Titan | SpiritWhale | Mythic | ice golem: plated ice in several tones, boulder shoulders bursting with faceted crystals, a crystal ridge down its back, huge knuckled fists, a heavy brow over glowing eyes, a roaring jaw with ice teeth, a glowing crystal core in its chest with glowing cracks | 15.5k (3.9k) |

- **How they're made:** the lihfolk-stud-voxel skill's brick style, at pet scale (`tools/pets/mythic/`). Each one is
  sculpted from blended shapes on a brick grid, then painted in plates of several shades with dark seams, frost on
  the ledges and glowing details. Every brick belongs to one moving part (10 to 24 parts).
- **One light model each**, uploaded as group 921449746 (all approved):
  - per moving part, one vertex-coloured mesh with the game's stud overlay;
  - a grey twin per part for the Golden look (tinted gold) and the silhouette in the ice (tinted dark);
  - Neon meshes for the glowing bricks;
  - a far version per part on bricks 2.2× bigger.
- **Before building, I tested** that Roblox renders vertex colours on imported MeshParts, that `Color` multiplies them,
  and that the stud overlay works over them as a SurfaceAppearance (it does). `TextureID` doesn't work for the studs.
- **Templates:** `ServerStorage.PetTemplates` (built by `tools/studio/build_pet_templates.luau`; every mesh landed
  within 0.000 studs of its planned spot). The server copies them to the clients at start.
- **Icons:** the four creature portraits were re-rendered from the new models and uploaded (new ids, approved).

**Sizes by rarity** (`CreatureConfig`, the design doc's new table, checked by the spec): Common ×1 (3 studs),
Uncommon ×1.15, Rare ×1.35, Epic ×1.7, Legendary ×2.8 (8.4 studs), Mythic ×3.5 (10.5 studs). Golden versions keep
their size. The part-built pets are now built at their rarity's size too.

**Living with giant pets** (`PetFollow`, `PetMotion`):

- **Spacing:** pets are placed behind the owner smallest first, each at the first free spot of a widening arc, so none
  overlap. A spot near any ice block is moved out past the block's ring. Nothing collides, can be clicked or touched,
  so a pet can't push or trap anyone.
- **Fading:** a pet round the camera, between the camera and your ice block, or behind an open window fades to 75%
  see-through. Measured:
  - the Titan behind the player at the tapping spot faded to 0.74;
  - with the Pets window open, every pet behind it faded to 0.74.
- **Movement:**
  - the Wyrm and the Phoenix hover, bob and flap (faster while moving), with the tail swaying;
  - the Kitsune floats, drifts, paddles and ripples its nine tails one after another;
  - the Titan breathes and stomps while walking, with a snow puff on each step (effects on only);
  - each has a Cheer (a roar, a big flap or a tail fan) when you free a creature.
- **Rarity effects:**
  - Legendary: a soft amber light and drifting embers;
  - Mythic: a slowly shifting rainbow aura and sparkles that trail more while moving;
  - reduced effects turned all of them off (checked).
- **Other players' big pets beyond 80 studs** show their far version with no effects, animation or glow except the
  eyes. The reduced-effects rules (others' pets only within 60 studs) still apply.

**Performance** (this PC, 56 animated giants on screen at once, 14 of each, the worst case; it held 60 fps
throughout):

| | Triangles | Draw calls | Render CPU / GPU |
|---|---|---|---|
| Plaza alone | 217k | 280 | 5.5 / 2.4 ms |
| 56 giants, full detail | 847k | 375 | 9.6 / 6.6 ms |
| 56 giants, far version | 368k | 339 | 9.5 / 5.1 ms (and in the game far ones don't animate) |

A realistic server (a few giants among 56 pets, most beyond 80 studs) costs far less. The draw calls stay low
because identical meshes batch.

**Checks**

- **Specs:** 27 of 27 pass (8,349 checks). The CreatureConfig spec now reads the pet-size table and the
  renamed-creatures table ("saved id").
- **Shots:**
  - `pets/giants` (new: all four with two small pets);
  - `pets/<Id>` and `pets/<Id>_golden` for the four giants, plus `pets/SnowBunny`, `pets/MiniYeti` and
    `pets/slots_7`;
  - `rescue/Legendary` and `rescue/Mythic`;
  - `ice/layer5_Legendary` and `ice/layer5_Mythic`;
  - `ui/window_pets` and `ui/window_book` (with their tabs) at desktop, 844×390 and 667×375;
  - the preview renders are in `store-assets/creatures/<Id>/sheet.png`.
- **Studio:** the simulator is back on PS5, Fit to Window. Every test switch is cleared, and nothing test-made is
  left in the Workspace.

**What to check by hand**

- **Their look in a normal game,** especially the Kitsune's tails (they read as a fan) and the Titan's eyes.
- **Following:**
  - walk round with all four equipped;
  - tap at your block (the one behind you should fade);
  - open a window over them.
- **The Titan stomping** (the snow puff) and the flyers flapping while you run.
- **A second player's giants** from more than 80 studs away (the far version).
- **Still to do: store icons.** Lucky Ice and Mythic Block are rendered from the old Frost Dragon Hatchling and Spirit
  Whale models. They need a re-render (`python tools/icons/compose_icons.py --render LuckyIce MythicBlock`) and a new
  upload to the Creator Hub products.
- **Save the place in Studio and keep a backup copy:** the new `ServerStorage.PetTemplates` live only in the place
  file. If it isn't saved, the four fall back to their old models.
