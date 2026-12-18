# A new player's first 15 minutes

A report (the first run changed nothing; the fixes it led to and a re-run are at the end). Played on 2026-12-11 in Studio, as a brand-new player.

## How it was played

- **Fresh Player mode** (`StudioFreshPlayer`): a new save, the account's owned passes ignored, and no debug or admin windows.
- **The Christmas event was on** and the calendar was on 11 December, so Present Blocks, Santa hats and the advent calendar's "!" were all live.
- **The player was a script in the Play client**, following the tutorial as a player would. Its habits:
  - **Tapping:** at 4-6 taps a second through TapInput's Studio-only `VideoTap` (the real tap path: swing, contact, the 10-a-second cap). It tapped in stretches of 8-20 s with 1-4 s pauses, and a 6-12 s pause every fourth stretch.
  - **Tutorial:** it pressed PLOT at the start, bought the Ice Pick Post when the tutorial asked, and equipped the pet when asked.
  - **Rewards:** it claimed the daily reward 15 s after the tutorial and pressed GO! for the first Ice Comet.
  - **Shopping:** roughly every 45-60 s it bought up to 4 things, tools first, then the cheapest. This is a cautious player who never presses x10 or Max, and it is the main limit of this playthrough (see the end).
- I looked at three screenshots by eye; they are in [`first_15_minutes/`](first_15_minutes/).

## Timeline

| Time | What happened |
|---|---|
| 0:00 | Joined. The tutorial's first step lights PLOT (a new player spawns facing the tree). |
| 0:04 | Pressed PLOT and arrived at the ice. The spotlight lights the block: "Tap the ice to crack it!" |
| **0:06.5** | **First tap.** The server acknowledged it 0.2 s later. |
| 0:09 | 15 crystals: the step "Build an Ice Pick Post" lights BUILD. |
| **0:12** | **First Crescendo** (the 32nd strike of the Rhythm Streak). |
| **0:20** | **First rescue:** Ice Hedgehog, with the full roulette reveal ("Lucky!", 1 in 706). The player was still tapping, so this came before the building and the tutorial's "free a creature" step was skipped cleanly. |
| **0:32** | **First building:** Ice Pick Post. The tutorial moves to "Equip your new pet". |
| 0:53 | Pet equipped. **Tutorial done:** the code THAWED is shown. |
| 0:53 | **First Robux offer on screen:** the Shatter Now button ("ONLY R$29"), the moment the tutorial ends. No purchase prompt opened by itself in the whole 15 minutes. |
| 0:57 | First Present Block: Gingerbread Penguin (holiday creature), auto-equipped with a toast. |
| **1:11** | **First daily reward:** day 1, 1.62K crystals. The DAILY "!" had been up since joining. |
| **1:11** | **First upgrade:** Stone Hammer (Tool 2). |
| 1:32, 2:07, 3:03, 3:59 | Rescues 3-6, every 35-56 s (all Commons). |
| 3:17 | Copper Axe (Tool 3). |
| 5:23 | The first Ice Comet landed. GO! took the player beside the crater; the player's taps there didn't reach the comet (it lands you a short walk away), so no Comet Power. |
| 5:15-9:30 | More Ice Pick Posts and Heat Lamps, the first Ice Pick Post upgrade (6:29); rescues at 5:10, 6:52 and 8:43. |
| 9:26 | Iron Pick (Tool 4). It unlocks at block level 10, reached at 8:43: **6 minutes after the previous tool.** |
| **10:12** | **Layer 2 (Blue Ice)** at level 11. |
| 11:45 | A Frosted Frost Mouse: the first variant (1 in 7,040 with its title), a two-rung ladder reveal. |
| 13:39 | Narwhal Calf: the first Rare, on the 12th rescue, as the first run's guarantee promises (1 in 1,320 with its title). From 12:30 the Shatter Now button had shown "RARE inside!". |
| 14:33 | Chisel Mill: the first new building in 14 minutes, because this player always bought the cheapest thing. |
| 15:00 | Level 13. 18.3K crystals unspent, 142 crystals a second, 51 buildings (Ice Pick Posts and Heat Lamps, one Chisel Mill), tool 4, 12 pets, 63 Crescendos, 57 purchases. |
| not reached | **First rebirth offer:** the rebirth needs level 31. The economy sim puts it at about 30 minutes for a 4-taps-a-second player who buys well ([ECONOMY_FIRST_2_HOURS.md](ECONOMY_FIRST_2_HOURS.md)). |

The Output showed no errors and no warnings: no Banners re-entrancy warning and no dropped taps. Every analytics step fired once, in order:
- the onboarding steps Joined, First tap, First building, First rescue, First pet equipped, Tutorial done and First upgrade (First rescue was logged after First building, as the funnel requires);
- the daily funnel's day 1;
- the layer funnel's layers 1 and 2.

## Friction points, worst first

1. **Nothing on the HUD says when something new is worth buying, so a cautious player falls far behind.**
   - What happened: BUILD and UPGRADES never show an alert; the HUD's alerts are only REBIRTH, PETS, DAILY and ADVENT. The Build window does mark the best building you can afford in gold, but only once it's open.
   - The cost: this player bought the cheapest thing each time and ended with 18K crystals unspent. It reached layer 2 at 10:12; the sim's player, who buys the best value, gets there at 4:05. Its first new building after the Heat Lamp came at 14:33, against the sim's Chisel Mill at 1:19 and Ice Drill at 5:20.
   - Fix: a "!" on BUILD when a building the player doesn't own yet, or a new station tier, becomes affordable, and on UPGRADES when a new tool does. Optionally a pulse on the crystal counter when it holds more than the best building's price.
2. **The tutorial never points at Upgrades, though tools are the biggest early boost.** Tap damage goes 1, 2, 3, then 10 with the Iron Pick. The tutorial teaches tapping, Build and Pets; this player found Upgrades only because it was told to buy tools first.
   - Fix: one more pointer after the tutorial's code. When the Stone Hammer (50 crystals) is affordable, light UPGRADES once ("Better tools hit harder!"). The `FirstUpgrade` onboarding step will show how many players find it alone.
3. **On PC the avatar stands right in front of the frozen creature.** It is the thing a player watches, and the hat and tool cover it at every level (all three screenshots). Touch screens frame the block with `PlotCamera`; PC is left alone.
   - Fix: on PC, after PLOT, ease the camera a little higher, or offset it a few studs to the side, so the creature's outline shows beside the avatar rather than behind it.
4. **Waits with nothing new at levels 8-13.**
   - Rescues slowed from every 35-56 s (levels 2-7) to every 90-115 s (levels 9-12).
   - The Iron Pick waits behind block level 10: 6 minutes without a new tool, against the design's "a new tool every 2-3 minutes" in the first run. The Upgrades window says why ("Reach level 10"), but only inside the window.
   - This mostly follows from point 1: a player who buys well reaches level 10 near minute 5.
   - Fix: point 1, plus "Iron Pick at level 10" near the block bar's level badge when the next tool is locked by level. No number changes needed.
5. **Alerts and an offer compete with the tutorial and the first minute.**
   - The DAILY and ADVENT "!" bob from the first second, while the spotlight asks for the ice or BUILD.
   - The Shatter Now button (R$29) appears the moment the tutorial ends, when a block still breaks in about 30 s, so the offer is poor value right then.
   - Fix: hold the DAILY and ADVENT alerts until the tutorial is done, and show Shatter Now only from the first block that takes more than about a minute at the player's own rate (or after the first few minutes).
6. **A big pet sits in the foreground.**
   - At 3:30 and 12:30 the equipped Gingerbread Penguin stood between the camera and the plot's front edge, filling the bottom of the screen above PLOT.
   - `PetFade` fades pets across your view of yourself or the block, and pets within 4 studs of the camera, but this one was neither.
   - Fix: keep pets out of the bottom third of the screen near the camera, or fade a pet that covers more than a set share of the screen.
7. **The Ice Comet's GO! lands outside the tap radius.**
   - It lands a short walk away by design, and tapping there only shows "Walk up to the comet, then tap it!".
   - This player missed Comet Power twice. A new player who taps as soon as they arrive will at least see the toast.
   - Fix: land within the 12-stud radius, or keep the landing spot and add an arrow on the ground to the comet.
8. **Every rescue in the first 15 minutes was a full reveal.**
   - All 12 rescues played the 3.7-5.8 s reveal with letterbox bars and the HUD hidden. That includes repeats of Commons already owned (Puffin Pal, Penguin Chick and Snow Bunny twice each), because the rule plays a full reveal when 20 s have passed since the last one, and early rescues come 35-115 s apart.
   - A tap skips a reveal, so this is a matter of pace.
   - Fix: use the quick reveal for a Common or Uncommon the player already owns, unless it has a variant or a title worth showing.

What went well:
- The first tap at 6.5 s and the first rescue at 20 s (target: 60 s). The first building came at 32 s (target: 30 s) only because this player finished its tap stretch first; one who follows the spotlight builds at about 10 s.
- The tutorial took 53 s and handled the rescue coming before the building.
- The first Present Block came within the first minute, as designed.
- Auto-equip took over after the tutorial with a clear toast.
- The streak's meter and first Crescendo came in the first 12 seconds.

## The limits of this playthrough

- **It shops like a cautious child.** Up to 4 buys every 45-60 s, cheapest first, never x10 or Max, and it ignores the Build window's gold "best" card. It is slower than a player who follows the gold card; the sim's best-value player is the fast end. Real players will fall between the two.
- **It taps without aiming.** `VideoTap` sends no screen point, so the tutorial's spotlight never blocks a tap. It never walks, so it couldn't reach the comet.
- **What it didn't do:** open windows, read text or press a Robux button. Popups covering things were judged from the three screenshots only. Nothing popped up over the HUD in them; the rescue banners and reveals took turns as designed.

## Re-run after the pre-launch fixes (2026-12-11, later)

The same play-through after the fixes for the friction points above: Fresh Player mode, Christmas on, the same tapping habits and seed. The tutorial now has its Upgrades step, so the script buys the Stone Hammer when the spotlight asks. After the tutorial it does one thing differently: when BUILD or UPGRADES shows its red "!", it opens that window and buys what the "!" points at (a new building, the copies to the next station tier, a new upgrade). Every 45-60 s it still buys up to 4 things, tools first, then the cheapest, as before. PC layout (the Device Simulator's 1080p). Two screenshots: [`rerun_03min_pc.jpg`](first_15_minutes/rerun_03min_pc.jpg), [`rerun_09min_pc.jpg`](first_15_minutes/rerun_09min_pc.jpg).

| Time | What happened (before: the first run above) |
|---|---|
| 0:06.5 | First tap (0:06.5). |
| 0:12 | First Crescendo (0:12). |
| 0:20 | First rescue: Snow Bunny, a full reveal (0:20). |
| 0:32 | First building: Ice Pick Post; the tutorial moves to "Equip your new pet" (0:32). |
| 0:52 | Pet equipped. The tutorial moves to its new step: "Better tools hit harder: press Upgrades" (the tutorial was done at 0:53). |
| 1:10 | **Stone Hammer bought from the spotlit button: tutorial done**, the code THAWED shown (1:11 for the hammer, bought on the script's own). |
| 1:35 | **First "!" on UPGRADES**, then on BUILD at 1:38: the first Ice Pick Post upgrade and the Heat Lamp bought from them. |
| 1:48 | First daily reward. The DAILY and ADVENT "!" weren't shown before the tutorial ended (they bobbed from the first second). |
| 2:47 | Copper Axe (3:17). |
| **4:10** | **Shatter Now appears: 3 minutes after the tutorial** (0:53, the moment it ended). |
| **4:40** | **Chisel Mill (14:33)**, from BUILD's "!". |
| **5:08** | **Iron Pick at level 9** (9:26, level 10: it now unlocks at level 8). |
| **6:19** | **Layer 2 (Blue Ice) at level 11 (10:12).** |
| 8:11 | The first run's guaranteed Rare: a Narwhal Calf, its reveal "Guaranteed!" with no "1 in X" (13:39, "1 in 1,320"). |
| **8:15** | **Level 13 (15:00).** |
| 8:43 | Ice Drill, from BUILD's "!" (not reached in 15 minutes). |
| 10:35 | Steel Sword. |
| 14:54 | Frost Spear. |
| 15:00 | **Level 18** (13). 73K crystals and 1.38K a second (18.3K and 142 a second); 81 buildings, tool 6, 17 pets, 62 Crescendos, 97 purchases (57). |

The Output showed no errors or warnings. The onboarding funnel fired every step once, in its new order: Joined, First tap, First building, First rescue, First pet equipped, First upgrade, Tutorial done.

### The five friction points

1. **Nothing on the HUD said when something new was worth buying: gone.** BUILD and UPGRADES showed their "!" 21 times in 15 minutes (14 on UPGRADES, 7 on BUILD) (never during the tutorial), each time for something new. A player who follows it gets the Chisel Mill 10 minutes sooner and layer 2 four minutes sooner, and is 5 levels deeper at 15 minutes.
2. **The tutorial never pointed at Upgrades: gone.** Step 5 lights UPGRADES, then the Stone Hammer's button. The tutorial now ends on that purchase, at 1:10.
3. **On PC the avatar stood in front of the frozen creature: gone.** After PLOT, the camera frames the block on PC as it does on phones: the creature above the avatar's head at levels 6 and 13 (both screenshots). Checked by eye on PC (1080p), 844x390 and 667x375.
4. **Nothing new at levels 8-13: gone.** Levels 8-13 took 4:15-8:15 and brought the Iron Pick, layer 2, the first Rare, two building upgrades and the Ice Drill. The longest stretch without anything new (a building, tool, upgrade, layer or creature) in the whole 15 minutes was 2:10, at 10:35-12:45 (level 15-16). Rescues at levels 9-14 came every 35-84 s (90-115 s before). The Steel Sword still waits for level 14: from the Iron Pick to the Steel Sword was 5:28 without a new tool, but with the layer, the Rare and the Ice Drill in between.
5. **Alerts and an offer competed with the tutorial: gone.** No DAILY or ADVENT "!" until the tutorial ended; Shatter Now first showed at 4:10, 3 minutes after the tutorial (`GameConfig.Tutorial.ShatterOfferAfter`).

Points 6-8 above (a big pet in the foreground, the comet's landing spot, full reveals for repeated Commons) weren't part of these fixes and are unchanged.

## Re-run with the fast rebirth (2026-12-16, branch `fast-rebirth`)

The same player as the re-run above: Fresh Player mode, Christmas on, the same tapping habits, the same shopping (the red "!" first, then up to 4 buys every 45-60 s, never x10 or Max). This time it played past the first rebirth. The first rebirth now needs level 19 (Blue Ice), not 34, and gives 6 Frost Cores (+30% crystals). The script pressed REBIRTH as soon as its red "!" showed and played on until the first Epic. It was restarted once, at 40:05, and stood idle for about 50 s while that happened. PC layout (the Device Simulator's 1080p).

| Time | What happened (the re-run above in brackets) |
|---|---|
| 0:06.5 | First tap (0:06.5). |
| 0:12 | First Crescendo (0:12). |
| 0:20 | First rescue: Penguin Chick (0:20). |
| 0:32 | Ice Pick Post (0:32). |
| 0:52 | Pet equipped (0:52). |
| 0:57 | A Present Block: the Gingerbread Penguin. |
| **1:10** | **Stone Hammer bought: tutorial done**, THAWED shown (1:10). |
| 1:35 | First "!" on UPGRADES, then on BUILD at 1:38 (1:35, 1:38). |
| 1:48 | Daily reward (1:48). |
| 4:11 | Shatter Now appears (4:10). |
| 4:40 | Chisel Mill (4:40). |
| 4:45 | GO! pressed for the first Ice Comet. |
| 5:17 | Iron Pick (5:08). |
| 6:29 | Layer 2 (Blue Ice) at level 11 (6:19). |
| 8:18 | The guaranteed Rare: a Narwhal Calf at rescue 12, "Guaranteed!" (8:11). |
| 8:50 | Ice Drill (8:43). |
| 10:42 | Steel Sword (10:35). |
| 15:00 | Level 18 (18); the Frost Spear at 15:11 (14:54). |
| **16:24** | **Level 19: the rebirth is ready.** REBIRTH's gold pulse showed "+30%" at once. |
| 16:41 | REBIRTH's red "!". The pulse had paused while a newer "!" on BUILD or UPGRADES waited. |
| **16:50** | **Rebirth 1: "+6 Frost Cores".** Back to level 1, with +30% crystals. |
| 22:14 | Layer 2 again, at level 11: 5:24 into run 2 (6:29 in run 1). |
| 26:11 | The first brand-new thing of run 2: an Arctic Fox Kit. |
| 30:38 | Level 19 again: 13:48 into run 2 (16:24 in run 1). |
| 30:49 | Ice Drill upgrade 1; the Wrecking Crane at 31:49; Frost Touch and the seventh tool at 32:23. |
| 33:48 | **Ancient Ice (level 21)**: a Frosted Polar Bear Cub. From here, the guaranteed first Epic counts. |
| **46:03** | **First Epic: a Mini Yeti**, on a pity block at level 26, "Guaranteed!", auto-equipped (+100% breaking). The script stopped at 46:33, at level 27 of the 30 that run 2's rebirth needs. |

The Output showed no errors.

### What changed

- **Tutorial: 1:10, as before.** The fast rebirth doesn't touch the tutorial. Run 1 played the same as in the re-run above, a few seconds either way, up to level 18 at 15:00.
- **The rebirth was ready at 16:24**, not just after 30 minutes. This cautious shopper is about 1.6 times slower than the sim's best-value player, who rebirths at 10:20 at 4 taps a second (`python tools/rebirth_pacing.py`). A real player who follows the gold "best" card lands between the two.
- **The gold pulse fits the first run.** It appeared the moment level 19 was reached, said "+30%", and then gave way to a newer "!" on BUILD or UPGRADES. The red "!" followed 17 s later. Nothing about the nudge needed changing for a 16-minute first run.
- **The longest stretch with nothing new in the first 15 minutes was 1:47**, at 10:51-12:38 (level 16-17). In the re-run above it was 2:10.
- **The first Epic came at 46:03, in run 2**, 12:15 after first reaching Ancient Ice. It was the guaranteed one ("within 6 rescues of first reaching level 21"). The sim's best-value player gets it at 25:30-26:10, also in run 2.

### New friction: the start of run 2 repeats run 1

For the first 9:21 of run 2 (16:50-26:11), the script only bought back what it had in run 1, and every creature it rescued was one it already had. Run 2 goes faster than run 1 (layer 2 a minute sooner, level 19 2:36 sooner), and the crystal rate is 30% higher. But nothing new appears until the Arctic Fox Kit, and the next new things come at 30:49-33:48 (the Ice Drill upgrade, the Wrecking Crane, the seventh tool, Ancient Ice).

A player who rebirths at 10 minutes sees that repeat sooner than one who rebirthed at 30. Possible fixes, none of them made:
- Something new early in run 2, such as a first-rebirth-only reward at level 5-10.
- A Book page that only run 2's pool can fill.
- A stronger first rebirth, so the re-buy goes by faster.

The developer should judge this by playing it.

## Re-run with the head start (2026-12-16, later, branch `fast-rebirth`)

The same player as the run above: Fresh Player mode, Christmas on, PC layout, the same tapping and shopping habits. It played to the end of run 2, which needs level 32. After a rebirth, every block below the last rebirth's level now has a twentieth of its HP but pays a full block's crystals (the head start, docs/GAME_DESIGN.md "Rebirth"). A first try at a quarter of the HP is in the second table.

Run 1 played as before: the tutorial was done at 1:10, the rebirth ready at 16:47 (level 19), and the script rebirthed at 18:01.

| Into run 2 | What happened |
|---|---|
| 0:00 | Rebirth 1, "+6 Frost Cores". "HEAD START!" and the HEAD START chip ("to level 19") show at once. |
| 0:01 | A Penguin Chick: a creature run 1 never found. |
| 0:22 | An Ice Hedgehog: also new. |
| 0:57 | Level 10. Blocks break in 3-25 s, each with the quick reveal. |
| 1:53 | An Arctic Fox Kit: new. |
| 2:46 | The second Bigger Burst upgrade: the first upgrade run 1 never had. |
| **2:59** | **Level 19: new ground.** "NEW GROUND!" shows and the chip goes. |
| 5:46 | The first Ice Drill upgrade: new. The Wrecking Crane, the seventh tool and Frost Touch follow at 6:28-8:21. |
| 7:54 | Ancient Ice (level 21). |
| **21:01** | **First Epic: a Crystal Stag** on level 26's block ("Guaranteed!"), 39:02 into the game. |
| 29:01 | Crystal Ice (level 31). |
| 31:57 | Level 32: run 2's rebirth is ready, the gold "+55%". |

| | Before the head start | A quarter of the HP | **A twentieth (kept)** |
|---|---|---|---|
| Back on new ground (level 19) | 13:48 | 5:52 | **2:59** |
| The first never-had thing | 9:21 (Arctic Fox Kit) | 0:44 (Snowy Owlet) | **0:01** (Penguin Chick) |
| Longest stretch with nothing new | 9:21 (0:00-9:21) | 4:58 (0:44-5:42) | **3:00** (2:46-5:46), then 2:00 |
| First Epic | 46:03 into the game | not reached (stopped at new ground) | **39:02** |

The Output showed no errors.

### What it shows

- **The start of run 2 has new things in it now.** Three new creatures and a new upgrade came in the first 2:46, and the player was back at level 19 in 2:59, against 13:48 before. Each head-start block took 3-25 s (the longer ones while the script shopped and didn't tap), the reveal is the quick one unless the result is new or rare, and the chip says how far the head start goes.
- **The longest stretch with nothing new is 3:00, not under 2.** It comes just after new ground (levels 18-20). The script reached level 19 with 437,000 crystals and spent them on run 1's dearer upgrades (Bigger Burst 2, the Chisel Mill's second upgrade, Fast Sled 2: 415,000 together), one at a time, cheapest first. The first never-had upgrade it could then afford was the Ice Drill's, at 5:46. The rest of run 2 never went past 2:00 without something new.
- **The sim's player does better.** It buys the best value at once and never pauses, and its longest stretch in run 2 is 1.5-1.7 minutes, back on new ground in 0.6. This script shops one copy at a time and stops tapping while it shops, so it took about twice as long over all of run 2 (31:57 against the sim's 15-16). A real player is likely in between.
- **At a quarter of the HP it was too slow for this player.** New ground came at 5:52 and nothing new came for 4:58: the head-start blocks still took 15-35 s each, mostly spent waiting for its final tap while it shopped or paused. A twentieth fixed that.

## Pre-launch run (2026-12-17, `main`)

The pre-launch check's play-through, on `main` with everything merged (the fast rebirth and head start, the rarer
tiers and the pity, the ladder climb, the building attacks):
- **Setup:** Fresh Player mode, Christmas on (advent door 18), PC layout in Studio's own viewport.
- **Tapping:** at **4 taps a second** in every stretch (4-6 before), in the same stretches and pauses.
- **Shopping:** the same as before. The red "!" comes first, then up to 4 buys every 45-60 s, cheapest first, never
  x10 or Max.
- **Rebirth:** it rebirthed once REBIRTH nudged, and stopped 15 s after the first Epic.

| Time | What happened (the head-start run above, at 4-6 taps a second, in brackets) |
|---|---|
| 0:06.5 | First tap, acknowledged 0.2 s later (0:06.5). |
| 0:15 | First Crescendo (0:12). |
| 0:31 | Ice Pick Post, and the first rescue a moment later: a Puffin Pal (0:20 and 0:32). |
| **1:05** | **Stone Hammer bought: tutorial done**, THAWED shown (1:10). |
| 1:09 | A Present Block: the Gingerbread Penguin, a holiday Rare, auto-equipped (+20% breaking). |
| 1:26 | First "!" on UPGRADES, then on BUILD at 1:29 (1:35, 1:38). |
| 1:37 | Daily reward, day 1 (1:48). |
| 1:58 | Chisel Mill (4:40). |
| 4:05 | Shatter Now appears (4:11). |
| 4:07 | Iron Pick (5:17). |
| 5:43 | Layer 2 (Blue Ice) at level 11 (6:29). |
| 7:08 | GO! for the first Ice Comet. As before, its taps didn't reach the comet. |
| **7:32** | **The first run's guaranteed Rare:** a Narwhal Calf at rescue 12, "Guaranteed!" (8:18). |
| 8:08 | Ice Drill (8:50). |
| 15:00 | Level 18, tool 6, 84 buildings, 17 pets, 1,340 crystals a second, 101 purchases (level 18). |
| **15:39** | **Level 19: the rebirth is ready.** The red "!" showed at once and the gold "+30%" at 15:48 (16:47). |
| **15:58** | **Rebirth 1: "+6 Frost Cores".** "HEAD START!" shows, and the chip reads "to level 19" (18:01). |
| 16:19 | The first never-had thing of run 2: a Frosted Arctic Fox Kit, 0:21 in (0:01). |
| **18:41** | **NEW GROUND** at level 19 with a Seal Pup: **2:44 after the rebirth** (2:59). |
| 23:51 | Ancient Ice (level 21) with a Glacier Otter. |
| **37:21** | **First Epic:** a Woolly Mammoth Calf on level 27's pity block, "Guaranteed!", auto-equipped (+100% breaking). That is 13:30 after first reaching Ancient Ice (39:02). |

Run 1 had 18 rescues, 5 of them Present Blocks (all Gingerbread Penguins). Every full reveal was the climb or the
plain reveal the rules call for. The head start's blocks broke in 2-29 s, each with the quick reveal unless the result
was new or rare.

**The longest stretches with nothing new** (a building, a station tier, a tool, an upgrade, a layer or a creature):

| | Longest | Where | Next longest |
|---|---|---|---|
| First 15 minutes | 1:31 | 12:43-14:14, levels 17-18 | 1:18, then 1:06 |
| Run 2 | 2:52 | 18:56-21:48, levels 19-20 | 2:11, then 1:56 |

The run 2 stretch comes just after new ground: the same place as the head-start run's 3:00, for the same reason. The
script spends its crystals on run 1's dearer upgrades, cheapest first, before something new is affordable.

**Errors:** none. The Output showed no errors or warnings in 37 minutes. The onboarding funnel fired all 8 steps once,
in order, First rebirth included; the layer funnel fired layers 1-3, and the rank funnel rank 1.

### What it shows

- **The first 15 minutes are a little quicker at 4 taps a second than the last run at 4-6.** The tutorial is done in
  1:05, the first Rare is guaranteed at 7:32, and nothing new is ever more than 1:31 away.
- **Where it was faster:** the Chisel Mill, the Iron Pick and layer 2 all came 1-3 minutes sooner.
- **Why:** most likely the Present Blocks' Gingerbread Penguin, +20% breaking from 1:09. The first rebirth was ready at 15:39, against the sim's 10:20 for its best-value shopper.
- **The head start works as designed.** It took 2:44 back to new ground, the first new creature came at 0:21, and two
  Frosted variants came in its first minute.
- **The first Epic came at 37:21, in run 2.** It was the 6th rescue from Ancient Ice, as the pity promises ("within 6
  rescues of first reaching level 21" for the first). Each of those blocks (levels 21-26) took about 2-3 minutes at 4
  taps a second, so 13:30 passed after first reaching Ancient Ice. The sim puts it at 19.6 minutes for its best-value player.

### Friction seen (all three fixed on 2026-12-17: "Fixes replay" below)

1. **A new creature's full reveal can be cut off during the head start.**
   - The Frosted Arctic Fox Kit, new to the Book at 16:19, started its full reveal ("Lucky!" at 2.65 s). The next
     head-start block broke 2.8 s in and ended it before the creature was shown (the reveal comes at 4.05 s).
   - The rule ("a rescue during a reveal ends it") is the design's. In the head start, though, blocks break faster
     than a full reveal lasts.
   - A possible fix: hold the next head-start block while a full reveal of something new plays.
2. **The comet's GO! still lands outside the tap radius** (friction point 7 above, unchanged). Five comets landed; the
   script pressed GO! for the first and tapped nobody.
3. **Repeated Present Blocks.** 5 of run 1's 18 rescues were the same holiday creature. That's fine for the event, but
   it doubled the full reveals of a creature the player already had: each was "the first in 20 s" (friction point 8
   above).

## Fixes replay (2026-12-17, `main`)

The three friction points of the pre-launch run, fixed and played again the same way (Fresh Player mode, 4 taps a
second, the same script), until the first Epic: the Jingle Reindeer from a Present Block at 31:02. The script now taps
every comet after GO! and doesn't press PLOT afterwards.

1. **A full reveal is never cut off any more.** The server decides full or quick (the same rule as the client, sent as
   the Rescue's `Full`) and keeps the next block on its sled until a full reveal has shown its creature, plus half a
   second (`RouletteRules.HoldSeconds`). Repeats keep the quick reveal and the head start's short sled.
   - The head start (13:32-16:22): 15 quick head-start rescues, 2 to 25 s apart. Two full reveals came in it: the Ice
     Hedgehog, new to the Book (its reveal at 3.25 s, the next rescue 6.5 s later), and a Frosted Penguin Chick, a new
     variant (reveal at 4.05 s, the next rescue 12 s later). Both ended "done".
   - None of the run's 26 full reveals (of 43 rescues) was ended by another rescue.
2. **The comet's GO! lands within tap range, and brings you back.** GO! lands 8 studs from the comet, inside its
   12-stud radius (it was 18). A moment after the tap gives Comet Power, the server sends you back to your block, to the
   spot you left if you were tapping there, else your plot's tapping spot.
   - The run had four comets (5:47, 12:19, 20:32, 26:43). Each time GO! landed 8.0 studs out and the first tap gave
     Comet Power. The player was back 4.4-6.0 studs from the block's face, inside the 9-stud tap range, without
     pressing PLOT.
   - Checked separately in Play from all four sides of the block (back 0.2 studs from where they stood), from the
     plaza (back at the plot's tapping spot, 3.7 from the face), and without tapping (back when the comet faded). A tap
     on the block counted after each.
3. **A Present Block's repeat is quick.** The first of each holiday creature still gets the full reveal (the
   Gingerbread Penguin at 1:09, the Jingle Reindeer at 31:02). Repeats are quick unless the usual rule makes them full
   (1 in 100 or rarer, or a new variant). The run had two Gingerbread repeats (15:45 in the head start, 21:06): both
   quick ("a Present repeat").

Checks:
- Specs: 49/49, 120,541 checks; new checks in `Roulette`, `FinalBlow`, `IceComet` and `Teleport`.
- Text audit at 13 px: nothing under 13 px or overflowing.
- No errors in Output.
