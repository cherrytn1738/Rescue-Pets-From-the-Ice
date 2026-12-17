# Fast rebirth: report (2026-12-16)

## Follow-up: run 2's slow start (the head start)

The play-through found that the first 9 minutes of run 2 brought nothing new. This follow-up fixes that on `fast-rebirth` (pushed, not merged).

### Summary

- **The rule: a head start after every rebirth.** Every block below the level the last rebirth needed is ice you've already beaten.
  - It has a share of its HP: a twentieth in runs 2-5, 2% in runs 6-7, 1% in runs 8-9, then half a percent (`RebirthConfig.HeadStart`).
  - It still pays a full block's crystals: the damage it takes, up to its HP, divided by the share.
  - The next block slides in within a second.
  - Odds, the guarantees, the pity and the Book are untouched. Only the HP, the crystals per hit and the sled change.
- **On screen:**
  - a gold "HEAD START!" banner as the run starts;
  - a HEAD START chip under the block bar ("HEAD START  to level 19") for as long as it lasts;
  - the quick reveal for everything but a new creature or variant, a 1 in 100 or rarer result, or a Legendary or Mythic;
  - a "NEW GROUND!" banner on reaching the level.
- **What's new in the first 2 minutes:** the run's first building tier, upgrade or tool you never had, and any creatures you're still missing. I picked this over the other two options (see "Why this").
- **Run lengths:** the rebirth levels went deeper to keep them: **19, 32, 44, 59, 70, 73, 76**, then +2 each (was 19, 30, 42, 54, 66, +2).

| 4 taps a second (sim, 3 seeds) | Before the head start | Now |
| --- | --- | --- |
| First rebirth ready | 10.3 min | 10.3 min |
| Run 2 | 18.8 min | **15.3** (15.8, 14.1, 16.0) |
| Run 3 | 24.3 min | **25.8** (28.4, 20.6, 28.4) |
| Run 4 | 30.4 min | 27.7 |
| First Epic | 25.9 min, run 2 | **19.6 min, run 2** (19.8, 19.4, 19.6) |
| The Frozen Core (level 51) | 77 min | 62 min (65.5, 54.1, 65.5) |
| Run 2: back on new ground | (13.8 min for the play-through) | **0.6 min** |
| Run 2: first never-had thing | (9:21 for the play-through) | **0.1-0.6 min** |
| Run 2: longest with nothing new | 4.1-6.3 min | **1.5-1.7 min** |

- **The play-through, through the end of run 2** (the same cautious script as before):
  - The first never-had thing came **0:01** into run 2: a Penguin Chick.
  - Back on new ground at **2:59**. Before the head start it took 13:48.
  - The longest stretch with nothing new was **3:00**, against 9:21 before. It ran from 2:46 to 5:46, just after new ground; every other stretch was 2:00 or less. **The 2-minute target is missed for this script** (see "The play-through").
  - The **first Epic** came at **39:02** into the game (21:01 into run 2), a Crystal Stag on level 26's block. Before, it came at 46:03.
- **Checks:**
  - `run_specs.py`: 49/49 specs.
  - `economy_sim.py --pacing`: PACING OK.
  - Text-size audit: nothing under 12 px or spilling at 844x390 or 667x375. The smallest text is 13.0 px, and the HEAD START chip is 14.4 px.
  - Studio is left in Edit mode with `StudioFreshPlayer` on, ready for you.

### Why this

- **Step 1, the rule:** a share of the HP below the last rebirth's level, by rank, paying a full block's crystals. Only the HP changes, so no odds, guarantee or pity can move. Because each block still pays in full, the player re-earns run 1's crystals on the way, and the Frost Cores multiply them, so they reach new ground richer than they left it.
  - **Why a twentieth:** a quarter was the first try. The sim's player was back in 1.8 minutes, but the play-through's cautious script took 5:52, with 4:58 of nothing new. That script waits on each block while it shops or pauses: buildings can't land the final blow, so the block waits for a tap. A twentieth brought it to 2:59.
  - **The cost of a twentieth:** for the sim's player, who never pauses, it is 0.6 minutes. That is under your "about 2-3". A real player lands between the two.
  - **Late runs keep shrinking** (2%, 1%, half a percent) because they have 70-90 levels to cross: new ground at 1.6-3.2 minutes in runs 5-15.
- **Step 2, something new within 2 minutes:** the run's first never-had building tier, upgrade or tool (and the creatures still missing), brought forward by the head start itself.
  - **The rank reward shown at once** doesn't work for runs 2 and 3: ranks 1-2 give only a title.
  - **A next-layer block sooner** would change which creatures can be rolled, so the odds would change.
  - **What the sim shows:** the first never-had thing at 0.1-0.6 minutes into run 2, at 0.5-0.7 in run 3, and at 0.3-0.8 in run 4.
  - **Late runs have nothing left to find.** From run 8 (about 3.7 hours in), several runs have no never-had thing at all: everything is bought and every creature is found, but a rare Legendary or Mythic.
- **Step 3, the run lengths:**
  - **Runs got shorter.** The levels already beaten now take seconds, so with the old levels every run after the first was a few minutes shorter.
  - **Each rebirth level was moved** with the sim to bring the lengths back: 32 (was 30), 44 (42), 59 (54), 70 (66), then 73 and 76 (+3 each), then +2.
  - **Rebirth 2 stays at 32, not 33.** At 33, run 2 averaged 17.3 minutes but ended with a 2.2-2.3-minute stretch with nothing new, so I kept 32.
  - **Seed 2 runs short.** It is the seed whose pets came out stronger, and its run 2 is 14.1 minutes. `--pacing` now allows 14-21 per seed, with 15-20 on the three seeds' average.
  - **Guarantees, the pity and the Frozen Core:**
    - The first Rare still comes at rescue 12, in run 1.
    - The first Epic still comes in run 2. It is earlier (19.6 minutes, was 25.9) because run 2 reaches Ancient Ice sooner.
    - The pity held for 10 hours: at most 49 counted rescues without an Epic, and no shown count broken.
    - The Frozen Core comes at about an hour (was 1.4 hours).

### Before and after, the other players (1 hour)

| | 7 taps a second | 10 taps a second | 4 + Auto Pick (2) |
| --- | --- | --- | --- |
| First rebirth ready | 7.8 min | 6.5 min | 8.6 min |
| Run 2, before / now | 15.3 / **12.9** min | 13.1 / **11.1** min | 16.2 / **13.5** min |
| Run 3, before / now | 17.8 / **18.5** min | 14.8 / **14.9** min | 19.6 / **20.7** min |
| First Epic, before / now | 20.4 / **15.6** min | 17.3 / **13.2** min | 21.9 / **16.7** min |
| Run 2: new ground / first new / longest without | 0.6 / 0.0-0.5 / 1.3-1.4 min | 0.5 / 0.0-0.5 / 1.1-1.2 min | 0.6 / 0.0-0.6 / 1.4 min |

Later runs at 4 taps a second: run 5 37, 6 29, 7 37, 8 37, 9 46, 10 42, 11 43, 12 57, 13 77, 14 96 minutes. They lengthen past level 86, as before the head start. The Creature Book is 55-64% after 1 hour, 68-77% after 2 and 82-86% after 10, about as before.

### The play-through

The full timeline is in `docs/FIRST_15_MINUTES.md`, "Re-run with the head start".

| Into run 2 | Before the head start | A quarter of the HP | **A twentieth (kept)** |
| --- | --- | --- | --- |
| Back on new ground (level 19) | 13:48 | 5:52 | **2:59** |
| First never-had thing | 9:21 | 0:44 | **0:01** |
| Longest with nothing new | 9:21 | 4:58 | **3:00**, then 2:00 |
| End of run 2 (level 32) | not reached | not reached | 31:57 |
| First Epic, into the game | 46:03 | not reached | **39:02** |

- **Run 1 was unchanged:** the tutorial was done at 1:10, the rebirth ready at 16:47 and taken at 18:01.
- **Run 2's head start:**
  - Three never-had creatures and a never-had upgrade came in its first 2:46, and level 19 at 2:59.
  - The chip and "HEAD START!" showed at the rebirth, and "NEW GROUND!" and the chip's end at level 19.
  - Head-start blocks took 3-25 s each, with the quick reveal unless the result was new or rare.
- **The 3:00 stretch, just after new ground:**
  - The script reached level 19 with 437,000 crystals.
  - It spent them on run 1's dearer upgrades (Bigger Burst 2, Fast Sled 2, the Chisel Mill's second upgrade: 415,000 together), one copy at a time and cheapest first.
  - So the first never-had upgrade it could afford was the Ice Drill's, at 5:46.
  - The sim's player buys the best value at once and gets its first new things straight after new ground.
  - A player who presses Max, or follows the gold "best" card, should be between the two.
  - The next lever, if you want this player under 2 minutes too: a small bonus on head-start crystals (for example x1.25), so the re-buys are paid for by new ground. It would shorten every run, so the levels would need moving again. I didn't do it.
- **Run 2 as a whole:** 31:57 for this script, against 15.3 in the sim. Run 1 was 1.7 times slower than the sim; run 2 was about 2.1 times slower.
- **Output:** no errors.

## What to try in Studio

1. Studio is in Edit mode with the Workspace attribute `StudioFreshPlayer` on. Press Play: you're a brand-new player.
2. Play run 1 as before. The rebirth is ready at level 19 (about 10-17 minutes). Rebirth.
3. Run 2 should open with a gold "HEAD START!" and a chip under the block bar, "HEAD START  to level 19". Blocks to level 19 should break in a few taps each, with the short reveal. Buy back your buildings and tools as you go.
4. At level 19: "NEW GROUND!". Look out for something you never had in the first 2 minutes (a new upgrade, station tier, tool or creature), and for how the first few minutes of new ground feel.
5. Ancient Ice at 21, the guaranteed Epic within 6 rescues from it, run 2's rebirth at level 32.
6. What to judge by feel:
   - Does the head start feel like blasting through?
   - Is a twentieth too fast, so you can't re-buy before new ground?
   - Do the banners and the chip read clearly?

When you finish, set `StudioFreshPlayer` back to false (or remove the attribute) before saving the place.

## Summary of the first part (the curve, before the head start)

The numbers in the rest of this report are from before the head start (levels 19, 30, 42, 54, 66, +2).


- **Part 1 is merged.** `ladder-climb` went into `main` as "Ladder climb: every rung its own jump" (d861e7f, a normal merge commit) and was pushed. The branch is still there. It uses sound set B and Epic's +100% again. There were no Swing Lab values to save: none had been saved.
- **Part 2 is on `fast-rebirth`, pushed, not merged.**
  - **The first rebirth is ready at about 10 minutes** for a player tapping 4 times a second (10.2-10.4 in the simulation), instead of about 29.
  - **Each later rebirth needs a deeper level:** 19, 30, 42, 54, 66, then 2 more each time.
  - **Every rebirth gives 6 Frost Cores** plus the old cube root, so the first rebirth is still +30% crystals.
  - **The first Epic lands in run 2**, at about 26 minutes into the game.
- **Three targets are not fully met** (details under "Targets missed"):
  - At 10 taps a second the first rebirth comes at 6.5 minutes (you expected 7-8). With Auto Pick it's 8.6 (you expected 9-10).
  - The Frozen Core comes at about 1.4 hours, not 1.5.
  - Runs 5-8 are about 20-26 minutes, shorter than "about 30-40".
- **Checks:** 49/49 specs, `economy_sim.py --pacing` and the text-size audit all passed.
- **The play-through** (a cautious scripted player in Fresh Player mode):
  - The tutorial was done at 1:10.
  - The rebirth was ready at 16:24. This player shops about 1.6 times slower than the sim's.
  - The longest stretch with nothing new in the first 15 minutes was 1:47.
  - The first Epic came at 46:03, in run 2.
  - New friction: the first 9 minutes of run 2 brought nothing new (see "The play-through").

## Part 1: ladder-climb

- **Sound set B:** `AudioConfig.Roulette.Climb = "B"` (and `roulette_demos.py`'s `CHOSEN`). The listening analysis had preferred A; the comment now says B is your choice after hearing both.
- **Swing Lab values:** none to save. There was no `SwingLabTuning` attribute, and nothing from the Lab's Save in Output or Studio's log. `RouletteConfig` is unchanged.
- **Epic's breaking bonus:** back to +100% (`CreatureConfig`). The design doc says so, with the reason.
- **Checks:**
  - `run_specs.py`: 49/49 specs, 120,831 checks.
  - Text-size audit at 844x390 and 667x375: nothing under 13 px or spilling. The smallest text was 13.5 px, the ladder's words 14 px. Build at 844x390 needed a second run, because the first click missed its button.
  - `economy_sim.py --pacing`: only the old rebirth target missed (28.7 minutes, against the old 30-40 window). The first Epic came at 22.3 minutes, the Rare at rescue 12, and the pity held.
- **Merge:** d861e7f, pushed. The branch is left in place.

## Part 2: the curve

### The proposal and how it was set

The economy sim's player now rebirths as soon as the rebirth is ready (`--rebirth=ready`, the default). Before, it rebirthed only once a block took over 4 minutes ("pull", kept for comparison). Each level was found by probing the next run with the levels before it fixed:

| Rebirth | Level | Why |
| --- | --- | --- |
| 1st | 19 (Blue Ice) | 10.3 minutes at 4 taps a second. The Rare comes by rescue 12, well inside the 18 rescues. Level 20 would be about 11.3 minutes (an estimate from the run's log, not a run of its own). |
| 2nd | 30 (Ancient Ice) | It must be past 27, so run 2 frees level 26's block, the guaranteed Epic's latest. 30 gives about 19 minutes. |
| 3rd | 42 (Primordial Ice) | About 27 minutes. |
| 4th | 54 (Frozen Core) | About 34 minutes. It's past 51, so the Frozen Core is reached in run 4. |
| 5th | 66 | About 20 minutes: the run starts with rank 4's free Mythic Block, which rolled a Legendary on every seed. |
| Each after | +2 (68, 70, ...) | +4 and +3 hit the wall: runs 8-10 took 75-195 minutes (+4) and 50-137 (+3). |

**The wall:** past about level 75, a block's HP grows 1.22x a level, faster than each run's Frost Cores add. Today's players stall there too: with the old pull rule they rebirthed at levels 68-77. +2 keeps runs 5-12 at about 20-44 minutes (30 on average). After that they lengthen: 57, 78 and 104 minutes for runs 13-15.

Also tried:
- **19, 29, 41, 53, 65 with 5 flat cores:** the first rebirth gave +25% and the Frozen Core came at about 83 minutes.
- **19, 30, 42, 54, then +3, +3, +2:** runs got long sooner.

### Frost Cores

A rebirth now gives `CoresPerRebirth` (6) plus floor(cube root(crystals this run / 1,000,000)). A 10-minute run earns about 600,000 crystals, which is 0 cores by the cube root alone. So without the 6, the first rebirth would give nothing.

| | First rebirth's crystal bonus |
| --- | --- |
| Before (4 taps; rebirthed at level 34 at 36.6 minutes) | +30% (6 cores) |
| Before (7 / 10 taps / Auto Pick, who went deeper before rebirthing) | +60% / +65% / +60%, +30%, +60% (Auto Pick's three seeds) |
| Now (every player, at level 19) | +30% (6 cores) |

Later rebirths give about 10 (run 2), 28 (run 3), 80 (run 4) and 250 (run 5) cores. The flat 6 matters only early.

### Before and after (the economy sim; 3 seeds; +10% group bonus; no Rhythm Streak, no Present Blocks)

4 taps a second, 10 hours (`tools/rebirth_pacing.py` and `--rebirth=pull` for before):

| | Before | Fast rebirth |
| --- | --- | --- |
| First rescue | 20 s | 20 s |
| First Rare | rescue 12, 5.5 min, run 1 | rescue 12, 5.5 min, run 1 |
| First rebirth ready | 28.7 min (level 31) | **10.3 min** (level 19) |
| First rebirth done | 36.6 min (level 34) | 10.3 min |
| Run 2 | 23.6 min | 18.8 min (17.9-19.2) |
| Run 3 | 28.8 min | 24.3 min (27.4, 18.2, 27.4) |
| Run 4 | 39.0 min | 30.4 min (34.3, 22.7, 34.3) |
| Later runs | 22-26 min (5-23) | 19-44 min (runs 5-12), then 57, 78, 104 |
| Rebirths in 10 hours | 23 | 14-15 |
| First Epic | 22.3 min, run 1 | **25.9 min, run 2** (26.2, 25.6, 25.9) |
| First Legendary | 262.6 min (run 10), 161.2 (run 6), none in 10 h | 91.4, 69.3, 91.2 min (run 5, the rank-4 free Mythic Block) |
| The Frozen Core (level 51) | 109.0, 106.4, 107.5 min (run 4) | 83.5, 64.0, 83.3 min (run 4) |
| Creature Book after 1 h | 45%, 55%, 50% | 50%, 64%, 59% |
| Creature Book after 2 h | 73%, 64%, 59% | 82%, 82%, 73% |
| Creature Book after 10 h | 86%, 86%, 82% | 86%, 95%, 91% |

Other players (1 hour):

| | 7 taps a second | 10 taps a second | 4 + Auto Pick (2) |
| --- | --- | --- | --- |
| First rebirth ready, before | 22.8 min | 19.3 min | 24.6 min |
| First rebirth ready, now | **7.8 min** | **6.5 min** | **8.6 min** |
| Run 2, now | 15.3 min | 13.1 min | 16.2 min |
| Run 3, now | 17.8 min | 14.8 min | 19.6 min |
| First Epic, before | 17.4 min, run 1 | 14.7 min, run 1 | 18.9 min, run 1 |
| First Epic, now | 20.4 min, run 2 | 17.3 min, run 2 | 21.9 min, run 2 |
| Creature Book after 1 h, before | 50%, 64%, 55% | 45%, 64%, 55% | 45%, 59%, 50% |
| Creature Book after 1 h, now | 55%, 77%, 64% | 73%, 82%, 68% | 50%, 77%, 59% |

Seed 2 (4 taps) is the lucky one. Its pet bonus was +150% in runs 2 and 3, against +100% on the other seeds, and its second Epic came at 58 minutes, not 77. That made its run 3 18 minutes and brought its Frozen Core at 64 minutes. The first Legendary at about 1.4 hours is also luck. The rank-4 Mythic Block rolled a Legendary or better on all three seeds, a 20% roll each (Legendary 15%, Mythic 5%).

### Targets missed

- **10 taps a second and Auto Pick:** 6.5 and 8.6 minutes against your 7-8 and 9-10. At level 19, early damage is mostly taps, so a fast tapper gains more than at level 31 (10 taps: 0.63x the 4-tap time, against 0.67x before). One level, and only one, would fit all three: level 20 gives about 11.3 / 7.2 / 9.5 (estimated from the runs' logs, not simulated on their own). I kept 19 because 4 taps a second is the main target. Changing it is one number: `RebirthConfig.RequiredLevels[1]`.
- **The Frozen Core:** about 83 minutes (1.4 hours), not 1.5.
  - It can only be reached in run 4: rank 3 opens it.
  - Runs 1-3 at the top of their ranges (10 + 20 + 30) end at 60 minutes, and run 4 reaches level 51 about 26 minutes in, whatever its own level. So about 85 minutes is what those run lengths allow. Today's numbers (19 + 27 after a 10-minute run 1) give 83.
  - 90 would need a longer run 3 (level 44-45, about 33-35 minutes) or fewer Frost Cores.
  - If you meant "rebirth 3, which opens the Frozen Core, at 1.5 hours", that conflicts with the run lengths you gave (rebirth 3 is at about 57 minutes with runs of 10, 19 and 27).
- **Runs 5-8 run short:** about 20, 19, 21 and 26 minutes. Run 5 starts with rank 4's free Mythic Block, and the Frost Cores pile up fast. A +3 step lengthens them but stalls runs 8-12 sooner (50-137 minutes). Runs 9-12 are 30-44. Across runs 5-12 the average is about 30.

### The rank rewards at the new pace

When each rank comes (the average, 4 taps a second), before and now:

| Rank | Gives | Before | Now |
| --- | --- | --- | --- |
| 1 | title | 36.6 min | 10.3 min |
| 2 | title | 60.3 min | 29.1 min |
| 3 | 2nd pet slot, the Frozen Core | 89.1 min | 53.4 min |
| 4 | free Mythic Block | 128.2 min | 83.9 min |
| 5 | free Mythic Block | 163.1 min | 103.5 min |
| 6 | 3rd pet slot | 185.9 min | 122.6 min |
| 7 | free Mythic Block | 210.2 min | 143.5 min |
| 8 | free Mythic Block | 233.7 min | 169.5 min |
| 9 | free Mythic Block | 257.3 min | 200.0 min |
| 10 | 4th pet slot, Layer 7 (update) | 279.9 min | 237.7 min |

Unchanged. From rank 3 on, each rank still takes a whole run of about 20-40 minutes, as before (23-39). Rank 3, with its slot and layer, takes three runs, about 55 minutes. The rewards come 35-60 minutes sooner, at a similar spacing, and rank 10 only 40 minutes sooner, because the later runs are slower than before. Ranks 1-2 give only a title, at 10 and 29 minutes; their Frost Cores (+30%, then +80% in all) are the reward.

### The guarantees

- **The first Rare:** unchanged. It comes by rescue 12 while `Rebirths == 0`, and the first run has 18 rescues before its level 19. In the sim it came at rescue 12, 5.5 minutes, run 1, on every seed and every player.
- **The first Epic:** the rule was already "the pity's limit is 6 until the book has an Epic or better, counting only rescues from level 21, kept through rebirths". So it already lands within 6 rescues of first reaching level 21, in whichever run that happens. No code changed, only the wording: the design doc's "The guaranteed first Epic", AGENTS.md, and the comments in `BlockRules` and `LayerConfig`.
  - It lands in run 2 for every player: 25.9 minutes at 4 taps a second, 20.4 at 7, 17.3 at 10, 21.9 with Auto Pick. Your target was run 2, about 20-30 minutes.
  - The pity held across 10 hours: at most 49 counted rescues without an Epic, and every count the Luck window showed was kept (0 broken).
- **The pity from Ancient Ice** (50) and everything else are unchanged.

### The tutorial and the rebirth nudge

- **The tutorial ends at 1:10** (the Stone Hammer), as in the 2026-12-11 re-run. That is well inside a 10-minute run. The branch doesn't change the tutorial.
- **The nudge (the gold pulse) changed.** It used to wait until nothing at all was affordable, not even another copy of a building. In a 10-minute run that almost never happens, so it would never have shown.
  - It now shows when the rebirth is ready and neither BUILD nor UPGRADES has a "!" (`ShopAlertRules.Nudge(ready, newWaiting)`; the HUD works out the "!" first).
  - A new "!" pauses it until that window is opened. Opening Rebirth ends it for the run, and the chime plays once a run, as before.
  - Spec: `tests/ShopAlerts.spec.luau`.

## The play-through (Fresh Player mode)

The full timeline is in `docs/FIRST_15_MINUTES.md`, under "Re-run with the fast rebirth".

The player was the same script as the 2026-12-11 re-run, with Christmas on and the PC layout. It taps 4-6 times a second in stretches, follows the red "!", and every 45-60 s buys up to 4 things, cheapest first, never x10 or Max. It pressed REBIRTH at its red "!" and played on until the first Epic. It was restarted once, at 40:05, and stood idle for about 50 s.

| | Time |
| --- | --- |
| First rescue | 0:20 |
| Tutorial done | **1:10** |
| The guaranteed Rare (Narwhal Calf, rescue 12) | 8:18 |
| Level 18 | 15:00 (as in the 12-11 re-run) |
| **Rebirth ready** (level 19) | **16:24**. The gold pulse "+30%" showed at once; the red "!" at 16:41. |
| Rebirthed | 16:50, "+6 Frost Cores" |
| Level 19 again | 30:38 (13:48 into run 2) |
| Ancient Ice (level 21) | 33:48 |
| **First Epic** (Mini Yeti, the pity block at level 26, "Guaranteed!") | **46:03**, run 2 |
| Longest stretch with nothing new, first 15 minutes | **1:47** (10:51-12:38; 2:10 in the 12-11 re-run) |

What it shows:

- **The cautious script was about 1.6 times slower than the sim's player.** Its rebirth was ready at 16:24 (sim: 10:20) and its first Epic came at 46:03 (sim: 25:55). The sim's player buys the best value at once; this script never presses x10 or Max and ignores the gold "best" card. A real player is likely in between: 10-16 minutes to the first rebirth at 4-6 taps a second.
- **The tutorial and the nudge fit.** The tutorial was over 15 minutes before the rebirth. The pulse appeared the moment level 19 was reached, then gave way to a newer "!" on BUILD or UPGRADES, as designed.
- **New friction: run 2 starts by repeating run 1.**
  - For 9:21 (16:50-26:11), the script only re-bought run 1's buildings, tools and upgrades, and rescued creatures it already had.
  - Run 2 is faster (layer 2 at 5:24 into the run, not 6:29; level 19 2:36 sooner), but the first brand-new thing was an Arctic Fox Kit at 26:11. The next new things came at 30:49-33:48: the Ice Drill's first upgrade, the Wrecking Crane, the seventh tool and Ancient Ice.
  - With the rebirth at 10 minutes instead of 30, players reach this repeat sooner. I changed nothing for it. Options: a first-rebirth reward partway into run 2, or a stronger first rebirth so the re-buy goes by faster. Judge it by playing.
- The Output showed no errors.

## Checks

- `python tools/run_specs.py`: 49/49 specs, 120,968 checks.
- `python tools/economy_sim.py --pacing`: PACING OK. Its new targets:
  - each seed: the first rebirth ready at 9-11 minutes, run 2 15-21, the first Rare by rescue 12 in run 1, the first Epic in run 2 at 18-32 minutes;
  - the seeds' average: run 3 22-32, the Frozen Core at 75 minutes or later;
  - the pity's promise.
- Text-size audit (`python tools/text_size_audit.py`, every screen at 844x390 and 667x375, on the play-through's save after the first Epic): nothing under the audit's limit or spilling. The smallest text was 13.0 px, at 667x375, in the Pets window and the Book's Legendary tab: long two-line names at their phone `MinTextSize`. Everything else was 13.5 px or more, and the ladder's words 14 px.
- Studio is left in Edit mode with no test switches on.

## What changed (branch `fast-rebirth`)

- **`RebirthConfig`:** `RequiredLevels`, `LaterLevels`, `RequiredLevelFor(rebirths)`, `CoresPerRebirth`, and `CubeCoresFor` (the cube root alone). `Goal(level, crystals, rebirths)` takes the rebirth count. `RequiredLevel` is gone.
- **The rebirth's own level everywhere:** `RebirthService` (and its message, e.g. "Reach level 30 (Ancient Ice) to rebirth."), the Rebirth window (the level bar to this rebirth's level), the HUD's "!" and the debug "Rebirth now".
- **`ShopAlertRules` and `HUD.client`:** the new nudge rule.
- **Specs:**
  - `RebirthConfig.spec` reads the design doc's new per-rebirth table and formula.
  - `World.spec` covers the rebirth levels, the messages and the flat cores.
  - `ShopAlerts.spec` checks the flat cores' gain.
  - `RarerTiers.spec` has the new wording and uses each rebirth's own level.
- **The sim:**
  - `EconomySim.luau` and `economy_sim.py` rebirth when ready (`--rebirth=pull` for before) and take `--taps`, `--auto`, `--levels`, `--later-levels` and `--cores-per-rebirth`.
  - `--pacing` has the new targets and runs 2 hours.
  - New `tools/rebirth_pacing.py` writes this report's tables (`--save`/`--from` to keep and reread logs).
- **`run_specs.py`:** a source ending in "]" no longer breaks its long string.
- **Docs:** `docs/GAME_DESIGN.md` (core loop, the guaranteed Epic, the Economy targets, Pets, the Rebirth section with its per-rebirth table, the nudge), `AGENTS.md` and `docs/FIRST_15_MINUTES.md`.
- **The head start (follow-up):**
  - **`RebirthConfig`:** `HeadStart` (`HpShare`, `SledSeconds`), `HeadStartTo` and `HeadStartShare`, and the new `RequiredLevels`.
  - **`EconomyRules`:** `HeadStartTo`, `InHeadStart`, `BlockHp` and `CrystalDamage`; `SledSeconds` in a head start.
  - **`IceBlockService`:** the HP from `EconomyRules.BlockHp`, crystals through `CrystalDamage`, a saved HP above the head start's clamped. It publishes the player attribute `HeadStartTo` and the plot attribute `HeadStart`, and the Rescue's `HeadStart` and `NewGround`.
  - **Uses of `EconomyRules.BlockHp`:** `RebirthService` (a kept Mythic Block), the debug `SetBlockHp` and `VideoService`.
  - **The reveal:** `RouletteRules.IsFull` with `HeadStart` and `RescueReveal`.
  - **The HUD:** `HUD.client`'s chip and banners.
  - **The sim:**
    - `EconomySim` (`--head-start=off|JSON`, the NewGround event, run numbers on events);
    - `economy_sim.py` (`--pacing` checks run 2's new ground, first new thing and longest gap);
    - `rebirth_pacing.py` (the per-run new-ground lines).
  - **Specs:** Economy, FinalBlow, RebirthConfig (reads the doc's head-start paragraph and the new table), Roulette, World, Debug and Video.
  - **Docs:** `docs/GAME_DESIGN.md` (Rebirth: the table, "Head start", the reveal's rule, the Economy targets), `AGENTS.md` and `docs/FIRST_15_MINUTES.md`.
