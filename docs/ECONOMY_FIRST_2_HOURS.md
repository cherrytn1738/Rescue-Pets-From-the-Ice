# The economy over the first 2 hours

A report only: no numbers were changed. Made on 2026-12-11 with the game's real config and rules.

## How it was measured

- `python tools/economy_sim.py --first2h --out=PATH` runs `tools/economy/EconomySim.luau` in Studio (Edit mode) on the real modules: block HP, the buildings and their cost growth, the 18 tools, ice upgrades, pets and their breaking bonuses, the Book, Golden combines, rebirths, Frost Cores, the ranks' free Mythic Blocks, luck and the 10-taps-a-second cap.
- Each scenario is 2 hours of play from a fresh save, run with 3 seeds. Tables show the mean, with the min-max in brackets where it matters.
- Scenarios:
  - Tap rates: 4, 6 and 10 taps a second.
  - Auto Pick: with and without. It adds 2 taps a second inside the same 10-a-second cap.
  - The Rhythm Streak: on and off.
- `python tools/economy_charts.py PATH` makes the tables and the charts in [`economy_first_2h/`](economy_first_2h/). This run's data is `economy_first_2h/first2h.json`: `python tools/economy_charts.py docs/economy_first_2h/first2h.json` remakes them.
- The simulated player always buys what gives the most damage per crystal. They are in the group (+10% crystals), as most players are.
- **When the sim rebirths:** once the block level reaches 31 (Layer 4, the rebirth level) *and* a block would take more than 4 minutes to break. This rule matters for reading the "dry stretch" numbers below.
- **Not modelled**, so a real player is a little faster than these numbers:
  - daily rewards;
  - the Ice Comet;
  - Christmas Present Blocks;
  - codes (THAWED at the tutorial's end);
  - offline earnings;
  - the friend boost.

## Findings

1. **The early game hits every design target.** The design asks for the first rescue within 60 s, the first building within 30 s, and a new tool every 2-3 minutes in the first run. The sim gives:
   - first rescue at 0:07-0:20;
   - first building at 0:02-0:04;
   - at 4 taps a second, 7 new tools in the first 15 minutes and 12 by minute 30 (about one every 2.1-2.5 minutes).
2. **The rebirth level is reached in 19-30 minutes.**
   - 4 taps a second: 29:47 on average (26:45-32:35). That is just under the design doc's 30-40 minute target and matches its own streak note (29:46).
   - 10 taps a second: 19:21. The doc says "about 23 minutes at the cap".
   - The first rebirth itself comes 5-9 minutes later, because the sim keeps pushing past level 31.
3. **No stretch without purchases before the rebirth is ready.** Every 3-minute-plus stretch with nothing to buy starts at block level 31 or deeper, after REBIRTH's "!" is already up.
   - Before that, something is always affordable.
   - After it, a player who keeps going instead of rebirthing gets walls of 10-17 minutes, at levels 40-60 of the second and third runs.
   - That is about 30-46 minutes of each 2 hours, at the sim's "push until a block takes 4 minutes" rule.
4. **"Nothing new" stretches** have no new building, tool, station tier, creature, layer or rebirth, so the player only buys more copies of what they already have. Counted that way, there is also a 3-6 minute lull at levels 26-30 in some second and third runs: 10 stretches in 6 of the 18 streak-on runs, 3.3-5.9 minutes each. The first run has none.
5. **The streak and the Crescendo don't break the pacing.**
   - The rebirth level comes 3-7% sooner: 49 s sooner at 4 taps a second, 1:23 at 10.
   - The first rebirth comes 1-5 minutes sooner.
   - Rebirths in 2 hours rise by 0.3-0.4.
   - All three gains are smaller than the spread between seeds.
6. **Auto Pick is worth +2 taps a second to a slow tapper and nothing to a 10-a-second tapper.**
   - At 4 taps a second it brings the rebirth level 4 minutes sooner (29:47 to 25:38).
   - At 10 taps a second its taps fall inside the cap, so the results are identical to no Auto Pick.
   - It still helps a fast tapper whenever they stop tapping. The sim doesn't model pauses.
7. **The last two buildings are mostly a second-run goal.**
   - The Lava Pump comes in the first run in only 1 of 3 runs at 4 and 6 taps a second (31:46 and 29:06). Its mean first purchase is 52-55 minutes, after the first rebirth.
   - The Sun Mirror Tower comes at 57-79 minutes. In one 4-taps-a-second run it never comes within 2 hours.
   - The ghost on the next pad (world dressing) is what keeps them in view.
8. **Fast tappers rebirth less often in 2 hours (2.7 against 3.7).** This is the sim's rule, not a balance problem: a stronger player pushes deeper before a block reaches 4 minutes, so each run is longer. The fast tapper still reaches every milestone sooner.

## Milestones

Rhythm Streak on (mean of 3 runs, min-max):

| Taps/s | Auto Pick | First rescue | First building | Tool at 15 min | Layer 2 | Layer 3 | Layer 4 (rebirth ready) | First rebirth | Rebirths in 2 h | Rescues in 2 h |
|---|---|---|---|---|---|---|---|---|---|---|
| 4 | no | 0:17 | 0:04 | 8 | 4:05 (4:04-4:05) | 12:42 (12:28-13:00) | 29:47 (26:45-32:35) | 35:05 (32:35-37:16) | 3.7 (3-4) | 185 (158-215) |
| 4 | yes | 0:12 | 0:03 | 9.3 (9-10) | 3:19 (3:18-3:20) | 10:46 (10:35-11:00) | 25:38 (23:05-27:57) | 31:43 (31:18-32:31) | 3 | 176 (146-196) |
| 6 | no | 0:12 | 0:03 | 9.3 (9-10) | 3:13 (3:12-3:14) | 10:31 (10:20-10:43) | 25:09 (22:36-27:35) | 31:10 (30:40-31:51) | 3.3 (3-4) | 188 (148-229) |
| 6 | yes | 0:09 | 0:02 | 10.7 (10-11) | 2:45 (2:44-2:45) | 9:23 (9:12-9:35) | 22:22 (20:09-24:25) | 32:57 (27:36-40:23) | 3.3 (3-4) | 211 (174-245) |
| 10 | no | 0:07 | 0:02 | 11.7 (11-13) | 2:24 (2:23-2:24) | 8:10 (8:00-8:22) | 19:21 (17:22-21:06) | 28:37 (24:06-34:50) | 2.7 (2-3) | 189 (172-211) |
| 10 | yes | 0:07 | 0:02 | 11.7 (11-13) | 2:24 (2:23-2:24) | 8:10 (8:00-8:22) | 19:21 (17:22-21:06) | 28:37 (24:06-34:50) | 2.7 (2-3) | 189 (172-211) |

Rhythm Streak off (the same runs without the streak):

| Taps/s | Auto Pick | First rescue | Layer 2 | Layer 3 | Layer 4 (rebirth ready) | First rebirth | Rebirths in 2 h |
|---|---|---|---|---|---|---|---|
| 4 | no | 0:20 | 4:18 | 13:02 | 30:36 (27:32-33:20) | 36:03 (33:20-38:24) | 3.3 |
| 4 | yes | 0:14 | 3:25 | 11:03 | 26:20 (23:45-28:42) | 35:23 (32:06-40:39) | 3 |
| 6 | no | 0:14 | 3:25 | 11:03 | 26:20 (23:45-28:42) | 35:23 (32:06-40:39) | 3 |
| 6 | yes | 0:10 | 2:56 | 9:42 | 23:12 (20:51-25:21) | 32:48 (28:19-38:06) | 2.7 |
| 10 | no | 0:08 | 2:41 | 8:40 | 20:44 (18:31-22:44) | 33:47 (28:48-38:31) | 2.3 |
| 10 | yes | 0:08 | 2:41 | 8:40 | 20:44 (18:31-22:44) | 33:47 (28:48-38:31) | 2.3 |

With the streak off, "4 taps + Auto Pick" and "6 taps" are the same run. Auto Pick's taps are plain taps, and only the streak, which counts hand taps alone, tells them apart.

![Block level over the first 2 hours](economy_first_2h/level_over_time.png)

## Crystals over time

All the crystals earned so far, every run added up (geometric mean of 3 runs, streak on):

| Taps/s | Auto Pick | 5 min | 15 min | 30 min | 60 min | 120 min |
|---|---|---|---|---|---|---|
| 4 | no | 43K | 2.4M | 75M | 825M | 297B |
| 4 | yes | 82K | 6.3M | 148M | 1.4B | 2.5T |
| 6 | no | 105K | 6.5M | 151M | 1.5B | 3.0T |
| 6 | yes | 178K | 13M | 252M | 4.5B | 22T |
| 10 | no or yes | 295K | 25M | 390M | 7.9B | 21T |

The jumps after the first hour come from the Frost Cores: each core is a permanent crystal multiplier, so later runs earn many times the first.

![Crystals earned over the first 2 hours](economy_first_2h/crystals_earned.png)

## Tools and buildings

The best tool reached so far (streak on, no Auto Pick; mean of 3 runs). A rebirth resets the tools, so after the first rebirth the player buys tiers 1-13 again before going past their best:

| Taps/s | 5 min | 10 min | 15 min | 30 min | 60 min | 120 min |
|---|---|---|---|---|---|---|
| 4 | 4 | 6 | 8 | 13 | 13.7 | 16 |
| 6 | 5 | 7 | 9.3 | 13 | 13.7 | 17.3 |
| 10 | 5 | 8.7 | 11.7 | 13.7 | 14.7 | 18 |

When each building is first bought (streak on, no Auto Pick):

| Building | 4 taps/s | 6 taps/s | 10 taps/s |
|---|---|---|---|
| Ice Pick Post | 0:04 | 0:03 | 0:02 |
| Heat Lamp | 0:17 | 0:12 | 0:07 |
| Chisel Mill | 1:19 | 0:51 | 0:27 |
| Ice Drill | 5:20 | 4:47 | 2:49 |
| Wrecking Crane | 11:35 (11:25-11:49) | 9:33 (9:25-9:42) | 7:02 (6:47-7:28) |
| Flamethrower Turret | 21:04 (18:40-22:45) | 17:52 (16:19-19:03) | 13:01 (12:01-13:59) |
| Lava Pump | 55:20 (31:46-99:56) | 52:12 (29:06-85:55) | 39:57 (25:50-61:56) |
| Sun Mirror Tower | 78:03 (2 of 3 runs) | 78:58 (64:35-105:54) | 57:20 (45:56-77:27) |

## Stretches with nothing new

A "dry" stretch is more than 3 minutes without buying anything. "Nothing new at all" counts a stretch with no new kind of thing: no new building, tool, station tier, creature, layer or rebirth (buying more copies doesn't count).

| Taps/s | Auto Pick | Dry stretches (per 2 h) | Dry minutes (per 2 h) | Longest | In which run (rebirths before it) | Nothing new at all: minutes, longest |
|---|---|---|---|---|---|---|
| 4 | no | 4.7 | 29.4 | 14.4 min | 0, 1, 2, 3 | 34.3, 15.3 min |
| 4 | yes | 5.0 | 32.5 | 15.0 min | 0, 1, 2, 3 | 41.2, 13.9 min |
| 6 | no | 4.7 | 29.8 | 14.2 min | 0, 1, 2, 3 | 40.1, 15.3 min |
| 6 | yes | 6.0 | 43.9 | 15.8 min | 0, 1, 2 | 52.2, 18.5 min |
| 10 | no | 6.0 | 46.4 | 16.7 min | 0, 1, 2 | 59.5, 17.3 min |
| 10 | yes | 6.0 | 46.4 | 16.7 min | 0, 1, 2 | 59.5, 17.3 min |

Every dry stretch starts at block level 31 or deeper, after the rebirth is ready: the first at levels 31-32, the longest at 49-55. `python tools/economy_charts.py` prints each one: when it starts, how long it lasts, the run and the level.

![Dry minutes per 2 hours](economy_first_2h/dry_minutes.png)

## The Rhythm Streak

No Auto Pick:

| Taps/s | Layer 4, streak on | Layer 4, streak off | First rebirth, on | First rebirth, off | Rebirths in 2 h, on | Rebirths in 2 h, off |
|---|---|---|---|---|---|---|
| 4 | 29:47 | 30:36 | 35:05 | 36:03 | 3.7 | 3.3 |
| 6 | 25:09 | 26:20 | 31:10 | 35:23 | 3.3 | 3.0 |
| 10 | 19:21 | 20:44 | 28:37 | 33:47 | 2.7 | 2.3 |

The streak's gain is the bonus per note (+8% damage) and the Crescendo (x3 on every 32nd strike) on hand taps. It shrinks deeper down, where buildings deal most of the damage. The first rebirth gains more (1-5 minutes) than the rebirth level (1-1.5 minutes) because a stronger player reaches the sim's 4-minute block later.

![Minutes to the rebirth level, streak on and off](economy_first_2h/streak_rebirth_ready.png)

## Suggested tweaks (nothing changed)

1. **Make the moment to rebirth obvious once nothing is affordable.** Past level 31 a player who doesn't rebirth meets the only long walls in the first 2 hours: 10-17 minutes with nothing to buy.
   - The REBIRTH "!" is already up by then.
   - A nudge could add: after about 2 minutes with nothing affordable, a toast or the Rebirth window's line saying "Rebirth now: +N Frost Cores (x crystals forever)".
   - Or show "next Frost Core at X crystals" so the player sees when pushing on stops paying. Cores are the cube root of the run's crystals, so they slow down fast.
   - This needs no number changes.
2. **Something new to aim for at levels 26-30 in later runs.** Some second and third runs have a 3-6 minute lull there with only more copies to buy. The Build window already shows the next station tier and the count it comes at. Options without new numbers:
   - A "!" on BUILD or UPGRADES when a new building, tool or station tier becomes affordable. Today the HUD's alerts are only REBIRTH, PETS, DAILY and ADVENT; the first-15-minutes report found the same gap.
   - Highlight the ghost building on the next pad when it becomes affordable.
3. **Say the cap in Auto Pick's store description.** It says "Taps the ice 2 times a second for you while you're in your plot". A buyer who already taps 9-10 times a second gets almost nothing while tapping. Adding "(inside the 10-taps-a-second cap)" would be honest. ROBUX_PRODUCTS.md already says it. Done on 2026-12-11 in the config and ROBUX_PRODUCTS.md ("Shares the 10 taps/s cap: no extra at 10/s"); the Creator Hub text follows when `create_products.py` is run.
4. **First-run length at 4 taps a second sits at the low edge of the target** (rebirth level 29:47 against 30-40 minutes). The design doc already accepts this (its streak note). Daily rewards, the Ice Comet, codes and Present Blocks aren't in the sim, and they make a real player faster still: likely 25-28 minutes. Something to watch in the analytics' `RebirthRanks` and onboarding funnels after launch, not to change before.
5. **No change suggested for the streak or the Crescendo.** They speed a tapper up by less than the spread between seeds, and they never create a wall.

## The Iron Pick at level 8 (2026-12-11)

The first-15-minutes play-through ([FIRST_15_MINUTES.md](FIRST_15_MINUTES.md), point 4) found 6 minutes without a new tool at levels 8-13: the Iron Pick waited behind level 10. The one change: the Iron Pick unlocks at level 8 instead of 10 (`UpgradeConfig`, the design doc's tools table). Its price is the same. The same sim was run again: `python tools/economy_sim.py --first2h`, data in [`economy_first_2h/first2h_iron_pick_8.json`](economy_first_2h/first2h_iron_pick_8.json). Means of 3 runs, streak on; before -> after:

| Taps/s | Auto Pick | Iron Pick bought | Copper Axe -> Iron Pick | Iron Pick -> Steel Sword | Longest wait for anything new, before the rebirth is ready | Rebirth level (Layer 4) | First rebirth |
|---|---|---|---|---|---|---|---|
| 4 | no | 3:31 -> 2:50 | 1:39 -> 0:58 | 2:42 -> 3:12 | 3:13 -> 3:12 | 29:46 -> 29:34 (26:33-32:23) | 35:04 -> 34:51 (32:23-37:01) |
| 4 | yes | 3:09 -> 2:06 | 1:54 -> 0:51 | 1:56 -> 2:33 | 2:50 -> 2:46 | 25:38 -> 25:02 | 31:42 -> 31:06 (30:37-31:57) |
| 6 | no | 2:48 -> 2:05 | 1:34 -> 0:51 | 2:08 -> 2:43 | 2:46 -> 2:41 | 25:09 -> 24:50 (22:15-27:15) | 31:09 -> 30:50 (30:19-31:33) |
| 6 | yes | 2:22 -> 1:50 | 1:22 -> 0:49 | 1:58 -> 2:07 | 2:29 -> 2:34 | 22:22 -> 21:41 | 32:57 -> 32:15 (26:56-39:42) |
| 10 | no or yes | 2:04 -> 1:26 | 1:12 -> 0:34 | 1:39 -> 1:55 | 2:22 -> 2:20 | 19:20 -> 18:49 | 28:36 -> 28:06 |

("Anything new": a new tool, building, station tier or layer.)

- The sim's player buys the best value and reaches level 10 within 2-3 minutes, so it never had the gap: its longest wait before the rebirth is ready stays about 2.5-3 minutes. The gap was a cautious player's. With the Iron Pick at level 8, the new things in levels 8-14 are spread out: the Iron Pick at 8, Layer 2 (Blue Ice) at 11, the Steel Sword at 14, with station tiers and the Ice Drill between them.
- The pacing barely moves. The first rebirth comes 13-42 s sooner and stays inside the 30-40 minute target at 4-6 taps a second: 34:51 at 4 and 30:50 at 6. The rebirth level itself (Layer 4) comes 0:12-0:41 sooner: 29:34 at 4 and 24:50 at 6. The rebirth level at 6 taps a second was already under 30 minutes before the change.
- The tables above this section are the run before the change (Iron Pick at level 10).
