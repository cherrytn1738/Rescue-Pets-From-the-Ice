# Rarer tiers: the odds proposal

2026-12-16. The proposal, as written before review. The recommended version was merged into main on 2026-12-16 ("Rarer tiers: real rarity per creature, with pity") with two changes from review: the pity counts only rescues from Ancient Ice (level 21) down, so its promise is always true ("an Epic or better within 50 rescues from Ancient Ice"), and a player's first Epic comes within 6 rescues from Ancient Ice (Epic's breaking bonus lowered to +50% to keep the first rebirth at 30-40 minutes). docs/GAME_DESIGN.md is the source of truth for the numbers.

## Summary

**The problem.** Today a rarity's chance is split among that rarity's creatures, and the rarer tiers have fewer creatures. So a specific Legendary is about as likely as a specific Common, or likelier:

- In the Frozen Core (layer 6, no luck): a Common is 1 in 11.4, an Epic 1 in 45.5, a **Legendary 1 in 40** (likelier than an Epic) and a Mythic 1 in 200.
- With luck x2.5, a Frost Wyrm there is 1 in 25.3 and a Snow Bunny 1 in 29.6.
- In the simulation, a player who keeps playing gets about **6.6 Legendaries and 1.2 Mythics an hour** once past the first runs, and completes the whole Book in about 10 hours.
- A full server announces about **57 Legendary or Mythic blocks an hour**.

**The rule.** At every layer, for a player without luck, each creature of a tier must be at least 3 times rarer than each creature of the tier below. Today's tables break it at every layer from 2 to 6, at every step (even Common to Uncommon: 15% against 7.5% each on layer 2).

**Three new tables meet the rule.** Commons take the freed-up chance. Each creature is 1 in 20 for an Uncommon, and below that:

| | Rare | Epic | Legendary | Mythic | Shape |
| --- | --- | --- | --- | --- | --- |
| **A, "depth is luck"** | 1 in 62.5 | 1 in 400 → 200 | 1 in 5,000 → 2,000 | 1 in 50,000 → 25,000 | the targets in the Frozen Core; every tier above Rare less rare one layer deeper |
| B, "flat" | 1 in 62.5 | 1 in 200 | 1 in 2,000 | 1 in 25,000 | every creature the same on every layer it lives in |
| C, "steep" | 1 in 80 | 1 in 600 → 250 | 1 in 10,000 → 5,000 | 1 in 200,000 → 100,000 | Legendaries and Mythics mostly from Mythic Blocks |

"Rare about 1 in 50" can't be met: with 4 Commons, 4 Uncommons and 5 Rares on a layer, the 3x rule allows a Rare at best about 1 in 55. A and B use 1 in 62.5.

**The recommendation: table A plus an Epic pity counter plus a slightly bigger Epic bonus.**

- **The pity:** an Epic or better at least every 50 rescues, from Ancient Ice down. The Luck window shows "Epic or better within N rescues", and a raised block's reveal says "Guaranteed!", like the first run's Rare.
- **The Epic bonus:** an Epic pet's breaking bonus goes from +75% to +100%.
- Leave luck, the Legendary and Mythic bonuses, and block speed as they are.

**Why this combination:**

- **It meets every target.** The 3x rule holds at every layer, the deep targets are met, and the pacing targets hold:
  - the first rescue at 20 s;
  - the rebirth level at 33.3 minutes (target 33-37; today's sim is at 30.3);
  - the first Rare by rescue 12 at the latest, the guarantee unchanged.
- **The pity gives back the steady stream of Epics the new table takes away.**
  - The first Epic comes at 43 minutes (2 hours with table A alone; 40 minutes today).
  - Players get about 6 Epics an hour once past the first runs.
  - The Frozen Core comes in run 4 again, as the design doc says (runs 5-6 with table A alone).
- **The Epic bonus gives back the early power** without touching what the Mythic Block sells: damage x3.25 at 2 hours (x2.45 without it, x2.91 today). Epics now come from playing (the pity, the ice), not from Mythic Blocks.
- **Legendaries and Mythics become real events.**
  - The first Legendary comes at about 3.5 hours (median; 1.8 hours today). Half of those first Legendaries come from the ranks' free Mythic Blocks.
  - 40% of players see a Mythic in their first 30 hours (today, everyone within about 3 hours).
  - A full server announces about one Legendary or Mythic block an hour, not 57.
- **The rejected options:**
  - Doubling the rank luck (+10% a rank) gains little.
  - Bigger Legendary and Mythic bonuses would mostly strengthen what the Mythic Block sells.
  - Faster blocks would break the rescue pace the design sets.

**What it costs:**

- **Pet power is lower late on.** The best pets' breaking bonus at 30 hours is +975% (x15.0 damage) against +2,850% (x42) today. Later runs end about 6 levels shallower: 78 against 84.
- **The Book takes longer.** It is 92% done after 30 hours, and 3% of players have it all (today: 100% after 10 hours).
- **The Mythic Block becomes the main road to Legendaries and Mythics.** Its odds are fixed, published and unchanged, so it stays fair. But compared with the ice it is now 150 times better per Legendary and 625 times better per Mythic (section 5).
- **Every "1 in X" in the store art and the videos grows.** `thumb_tiers.png`'s 1 in 1.1K becomes 1 in 2.8K and its 1 in 5M becomes 1 in 625M. The AI Titan thumbnail's 1 in 2 quadrillion becomes 1 in 250 quadrillion. TikTok clip 1's 1 in 28,000,000 becomes about 1 in 3,500,000,000.
- **Saves need no change for the odds.** The pity adds one counter (`Pity`, absent = 0) and a flag on the block in progress.

## 1. Today's odds, per creature

Each cell gives the rarity's share of the layer, then one creature's chance with no luck / with luck x2.5. With luck the rarities from Rare up get √2.5 = x1.58, the extra taken from Common, then Uncommon. A rarity's share is split evenly among its creatures in the layer:

| Layer | Creatures |
| --- | --- |
| 1 | 4 Common, 4 Uncommon |
| 2 | + 3 Rare |
| 3 | + 2 Rare, 3 Epic |
| 4 | + 2 Epic, 1 Legendary |
| 5 and 6 | + 1 Legendary, 2 Mythic |

| Layer | Common | Uncommon | Rare | Epic | Legendary | Mythic |
|---|---|---|---|---|---|---|
| 1 Fresh Snow | 75%: 1 in 5.33 / 5.33 | 25%: 1 in 16 / 16 | – | – | – | – |
| 2 Blue Ice | 60%: 1 in 6.67 / 7.38 | 30%: 1 in 13.3 / 13.3 | 10%: 1 in 30 / 19 | – | – | – |
| 3 Ancient Ice | 50%: 1 in 8 / 10.4 | 30%: 1 in 13.3 / 13.3 | 15%: 1 in 33.3 / 21.1 | 5%: 1 in 60 / 37.9 | – | – |
| 4 Crystal Ice | 45%: 1 in 8.89 / 13.1 | 30%: 1 in 13.3 / 13.3 | 16%: 1 in 31.2 / 19.8 | 7%: 1 in 71.4 / 45.2 | 2%: 1 in 50 / 31.6 | – |
| 5 Primordial Ice | 40%: 1 in 10 / 17.7 | 30%: 1 in 13.3 / 13.3 | 18%: 1 in 27.8 / 17.6 | 8.5%: 1 in 58.8 / 37.2 | 3%: 1 in 66.7 / 42.2 | 0.5%: 1 in 400 / 253 |
| 6 Frozen Core | 35%: 1 in 11.4 / 29.6 | 28%: 1 in 14.3 / 14.3 | 20%: 1 in 25 / 15.8 | 11%: 1 in 45.5 / 28.7 | 5%: 1 in 40 / 25.3 | 1%: 1 in 200 / 126 |

**The 3x rule fails at every layer from 2 to 6, at every step.**

- **Layer 6:**
  - a Common is 1 in 11.4;
  - an Uncommon 1 in 14.3 (1.25x rarer);
  - a Rare 1 in 25 (1.75x);
  - an Epic 1 in 45.5 (1.82x);
  - a Legendary 1 in 40, likelier than an Epic (0.88x);
  - a Mythic 1 in 200.
- **Layer 4 has the same inversion.** Its only Legendary, the Frost Wyrm, holds the whole 2%, so it is 1 in 50 against an Epic's 1 in 71.4.
- **Luck makes it worse at the top.** Luck takes its extra from Common, so with luck x2.5 a layer-6 Common (1 in 29.6) is rarer than any Rare, Epic or Legendary there.

## 2. The new tables

### How far the rule can go

With 4 Commons, 4 Uncommons and 5 Rares (layers 3-6), the strict 3x chain needs:

- each Common at least 9 times a Rare;
- each Uncommon at least 3 times a Rare.

That is at least 53 Rares' worth of chance in all, so **a Rare can't be likelier than about 1 in 55** once the Epics and up take their 2-3%.

"Rare about 1 in 50" is therefore not possible at layers 3-6. The closest clean number is **1 in 62.5** (8% shared by 5), with each Uncommon at 1 in 20 (5%, 20% in all) and the Commons taking the rest. Uncommons go from 1 in 13.3 today to 1 in 20, which the rule forces.

Layer 1 already meets the rule (75/25: each Uncommon exactly 3x rarer than each Common) and stays as it is in every proposal.

The percentages are the layer table's (what `LayerConfig` and the design doc hold); the "1 in X" per creature follows from them. Every "1 in X" a player sees is creature x variant x title, so its exact value never looks round anyway.

The cells read as in section 1: the share, then one creature's chance with no luck / with luck x2.5.

### A: "depth is luck" (recommended)

The targets in the Frozen Core. Each layer up is a bit rarer at the top, so a deeper layer is always visibly better.

| Layer | Common | Uncommon | Rare | Epic | Legendary | Mythic |
|---|---|---|---|---|---|---|
| 1 | 75%: 1 in 5.33 / 5.33 | 25%: 1 in 16 / 16 | – | – | – | – |
| 2 | 75.2%: 1 in 5.32 / 5.52 | 20%: 1 in 20 / 20 | 4.8%: 1 in 62.5 / 39.5 | – | – | – |
| 3 | 71.25%: 1 in 5.61 / 6.05 | 20%: 1 in 20 / 20 | 8%: 1 in 62.5 / 39.5 | 0.75%: 1 in 400 / 253 | – | – |
| 4 | 70.73%: 1 in 5.66 / 6.12 | 20%: 1 in 20 / 20 | 8%: 1 in 62.5 / 39.5 | 1.25%: 1 in 400 / 253 | 0.02%: 1 in 5,000 / 3,160 | – |
| 5 | 69.946%: 1 in 5.72 / 6.24 | 20%: 1 in 20 / 20 | 8%: 1 in 62.5 / 39.5 | 2%: 1 in 250 / 158 | 0.05%: 1 in 4,000 / 2,530 | 0.004%: 1 in 50,000 / 31,600 |
| 6 | 69.392%: 1 in 5.76 / 6.33 | 20%: 1 in 20 / 20 | 8%: 1 in 62.5 / 39.5 | 2.5%: 1 in 200 / 126 | 0.1%: 1 in 2,000 / 1,260 | 0.008%: 1 in 25,000 / 15,800 |

### B: flat

Every creature has the same chance on every layer it lives in: the targets everywhere. It is simple to explain ("a Legendary is always 1 in 2,000"), but the Frozen Core is no better than Primordial Ice, though it costs three rebirths to open.

| Layer | Common | Uncommon | Rare | Epic | Legendary | Mythic |
|---|---|---|---|---|---|---|
| 1 | 75%: 1 in 5.33 / 5.33 | 25%: 1 in 16 / 16 | – | – | – | – |
| 2 | 75.2%: 1 in 5.32 / 5.52 | 20%: 1 in 20 / 20 | 4.8%: 1 in 62.5 / 39.5 | – | – | – |
| 3 | 70.5%: 1 in 5.67 / 6.16 | 20%: 1 in 20 / 20 | 8%: 1 in 62.5 / 39.5 | 1.5%: 1 in 200 / 126 | – | – |
| 4 | 69.45%: 1 in 5.76 / 6.32 | 20%: 1 in 20 / 20 | 8%: 1 in 62.5 / 39.5 | 2.5%: 1 in 200 / 126 | 0.05%: 1 in 2,000 / 1,260 | – |
| 5 | 69.392%: 1 in 5.76 / 6.33 | 20%: 1 in 20 / 20 | 8%: 1 in 62.5 / 39.5 | 2.5%: 1 in 200 / 126 | 0.1%: 1 in 2,000 / 1,260 | 0.008%: 1 in 25,000 / 15,800 |
| 6 | 69.392%: 1 in 5.76 / 6.33 | 20%: 1 in 20 / 20 | 8%: 1 in 62.5 / 39.5 | 2.5%: 1 in 200 / 126 | 0.1%: 1 in 2,000 / 1,260 | 0.008%: 1 in 25,000 / 15,800 |

### C: steep

A's shape with every tier above Uncommon rarer: Rare 1 in 80, Legendary 1 in 5,000 and Mythic 1 in 100,000 at the Frozen Core.

| Layer | Common | Uncommon | Rare | Epic | Legendary | Mythic |
|---|---|---|---|---|---|---|
| 1 | 75%: 1 in 5.33 / 5.33 | 25%: 1 in 16 / 16 | – | – | – | – |
| 2 | 76.25%: 1 in 5.25 / 5.4 | 20%: 1 in 20 / 20 | 3.75%: 1 in 80 / 50.6 | – | – | – |
| 3 | 73.25%: 1 in 5.46 / 5.77 | 20%: 1 in 20 / 20 | 6.25%: 1 in 80 / 50.6 | 0.5%: 1 in 600 / 379 | – | – |
| 4 | 72.74%: 1 in 5.5 / 5.84 | 20%: 1 in 20 / 20 | 6.25%: 1 in 80 / 50.6 | 1%: 1 in 500 / 316 | 0.01%: 1 in 10,000 / 6,320 | – |
| 5 | 72.474%: 1 in 5.52 / 5.87 | 20%: 1 in 20 / 20 | 6.25%: 1 in 80 / 50.6 | 1.25%: 1 in 400 / 253 | 0.025%: 1 in 8,000 / 5,060 | 0.001%: 1 in 200,000 / 126,000 |
| 6 | 71.708%: 1 in 5.58 / 5.98 | 20%: 1 in 20 / 20 | 6.25%: 1 in 80 / 50.6 | 2%: 1 in 250 / 158 | 0.04%: 1 in 5,000 / 3,160 | 0.002%: 1 in 100,000 / 63,200 |

All three pass the 3x check at every layer for a player without luck (`python tools/odds_proposal.py tables`). Luck narrows the gaps from Rare up, since it takes its extra from Common: with luck x2.5 a Rare is 1 in 39.5 against an Uncommon's 1 in 20.

## 3. Keeping it rewarding

Each option was played in the economy simulation on top of table A.

### A pity counter (recommended)

**The rule.**

- Every rescue without an Epic or better adds one to the count, from any kind of block.
- Once 49 have passed, the next block rolled from the ice on a layer that has Epics (Ancient Ice or deeper) is an Epic or better. It rolls as usual, with luck, and a lower result is raised to Epic.
- Any Epic or better resets the count, from any block, Mythic Blocks included.
- The count is saved and kept through rebirths.
- So that the promise is always kept:
  - the pity's block comes before a waiting Mythic Block, which arrives on the block after;
  - it is never wrapped as a Present Block (the first run's guarantee already works this way).

**What it does.**

- The first Epic comes at 43 minutes instead of 2 hours.
- About 1.6 Epics an hour in the first two hours.
- The Frozen Core again in run 4.
- It raises about 2.4 blocks an hour (1.3% of rescues) and costs nothing in the economy.

**How it's shown, honestly.**

- **The Luck window's RARITIES tab** has a line "EPIC OR BETTER: within N rescues". N counts the block in progress and any blocks still to come before Ancient Ice; it reads "this block!" on the pity's block.
- **The odds panel** (the shop's ODDS) has a note under the rarities.
- **A raised block's reveal** says "Guaranteed!" with no "1 in X", like the first run's Rare. Its roulette spins through Epic-or-better creatures, without odds.
- **A natural Legendary or Mythic on a pity block** keeps its real "1 in X", since the pity didn't change its chance.

### Luck that grows with rank (not recommended)

- **The test:** +10% a rank (rank 10: +100%) instead of +5%.
- **The result:** about 15% more Rares late, 6% more Epics and 9% more Legendaries.
- **Why so little:** the rarities get only √L, so the gain is small, and it would make Lucky Ice worth less by comparison.
- **Luck that grows with depth** is already in table A's shape.

### A higher breaking bonus for rare pets (recommended for Epic only)

**Raising Legendary and Mythic as well: not recommended.**

- **The test:** Epic +100%, Legendary +300% and Mythic +600% (from +75%, +200% and +400%).
- **The result:** the best pets' bonus at 30 hours goes from x13.8 to x21 (today x42), and later runs end about 2 levels deeper.
- **Why not:** half the first Legendaries and most Mythics now come from Mythic Blocks, so a bigger Legendary or Mythic bonus mostly makes the paid item stronger.

**Raising only the Epic bonus, from +75% to +100%: recommended.**

- **Why Epic is different:** with the pity, Epics come from playing (none of the first Epics come from Mythic Blocks), and they are what a player equips for hours.
- **The early game:** it gives back the power the rarer tables take away. Damage is x3.25 at 2 hours (x2.45 without it, x2.91 today). Runs in the first two hours take 28 minutes, against 32 minutes without it, and reach 4 levels deeper. Level 70 comes in runs 6-10.
- **Late on:** damage is x15.0 at 30 hours (x13.8 without it).
- **What it leaves alone:**
  - the first rebirth (33.3 minutes; first runs hold few Epics);
  - the order of the bonuses (a Legendary's +200% is still twice an Epic's).

### Faster blocks (not recommended)

The design sets the pace: a rescue every 1-3 minutes, slower past level 30. Faster blocks would trade that pacing for more rolls, and the rebirth level would come too early.

## 4. The economy simulation

**How it was run:** `python tools/odds_proposal.py sim`, then `report`.

- **The player:** the economy sim's normal player (4 taps a second, the free luck: ranks and the Golden page, in the group), from a fresh save, run after run with rebirths, for 30 hours of play, on 4 seeds.
- **What the sim includes:** the first run's guaranteed Rare and the ranks' free Mythic Blocks.
- **What it leaves out:** Mythic Blocks from the daily calendar, the advent calendar, Present Blocks and purchases (the real game has more Legendaries and Mythics).
- **The economy:** pet power, run lengths and depth come from the sim itself.
- **The odds:** the first-of-a-rarity times, rarities per hour, the Book and the reveals come from 1,000 replays of the four players' rescue logs. Each replay keeps when each rescue happened, on which layer, with what luck, and which blocks were Mythic Blocks, and rolls every block again with the scenario's odds, the guarantee and the pity.
- **The first run:** its rebirth-level time comes from a separate 1-hour run on 8 seeds.

The full output is in `docs/economy_sim_2026-12-16_rarer_tiers.txt`.

**The scenarios:**

- "Pity": the Epic pity at 50.
- "Rank luck": +10% luck a rank.
- "Big bonuses": Epic +100%, Legendary +300%, Mythic +600%.
- "Epic bonus": Epic +100% alone.
- **The recommendation is "A + pity + Epic bonus".**

**The first of each rarity.** Each cell gives the median time, then the share of players with one by 30 hours, then the share of those firsts that came from a Mythic Block. A Rare comes first at 5 minutes in every scenario (the first run's guarantee).

| Scenario | First Epic | First Legendary | First Mythic |
|---|---|---|---|
| today | 40 min · 100% · 1% | 1.8 h · 100% · 6% | 2.9 h · 100% · 13% |
| A | 2.0 h · 100% · 29% | 3.9 h · 98% · 52% | not by 30 h · 39% · 61% |
| B | 1.7 h · 100% · 14% | 3.8 h · 99% · 54% | not by 30 h · 41% · 59% |
| C | 2.0 h · 100% · 38% | 3.6 h · 87% · 63% | not by 30 h · 26% · 82% |
| A + pity | 43 min · 100% · 0% | 3.8 h · 98% · 54% | not by 30 h · 39% · 60% |
| A + pity + rank luck | 43 min · 100% · 0% | 3.8 h · 99% · 53% | not by 30 h · 41% · 56% |
| A + pity + big bonuses | 43 min · 100% · 0% | 3.6 h · 98% · 53% | not by 30 h · 41% · 60% |
| **A + pity + Epic bonus** | **43 min · 100% · 0%** | **3.5 h · 98% · 53%** | **not by 30 h · 40% · 58%** |

**Rares, Epics, Legendaries and Mythics an hour, by stage.** Mythic Blocks are included.

| Scenario | 0-2 h | 2-10 h | 10-30 h |
|---|---|---|---|
| today | 9.9 / 2.9 / 0.59 / 0.07 | 35.0 / 15.6 / 5.84 / 1.02 | 38.6 / 17.5 / 6.63 / 1.17 |
| A | 4.1 / 0.36 / 0.06 / 0.02 | 13.8 / 2.9 / 0.16 / 0.03 | 15.8 / 3.3 / 0.10 / 0.01 |
| B | 3.9 / 0.60 / 0.04 / 0.01 | 14.1 / 3.8 / 0.20 / 0.04 | 16.0 / 4.2 / 0.13 / 0.01 |
| C | 3.5 / 0.32 / 0.08 / 0.02 | 10.6 / 2.2 / 0.11 / 0.03 | 12.4 / 2.6 / 0.04 / 0.00 |
| A + pity | 4.5 / 1.6 / 0.01 / 0.00 | 14.2 / 5.3 / 0.18 / 0.04 | 15.8 / 5.9 / 0.11 / 0.01 |
| A + pity + rank luck | 4.5 / 1.6 / 0.01 / 0.00 | 16.3 / 5.6 / 0.19 / 0.04 | 18.2 / 6.3 / 0.12 / 0.01 |
| A + pity + big bonuses | 5.6 / 2.0 / 0.09 / 0.03 | 14.9 / 5.6 / 0.17 / 0.04 | 16.0 / 6.0 / 0.11 / 0.01 |
| **A + pity + Epic bonus** | **5.6 / 2.0 / 0.09 / 0.02** | **14.5 / 5.5 / 0.17 / 0.03** | **15.6 / 5.9 / 0.11 / 0.01** |

**The Creature Book and pet power.** The Book columns give the share of the 22 creatures rescued; in brackets, the share of players with all 22. Damage is the equipped pets' breaking multiplier.

| Scenario | Book 2 h | Book 10 h | Book 30 h | Damage 2 h | Damage 10 h | Damage 30 h |
|---|---|---|---|---|---|---|
| today | 78% | 100% (97%) | 100% (100%) | x2.91 | x28.6 | x42.2 |
| A | 58% | 88% | 91% (3%) | x1.66 | x9.46 | x11.9 |
| B | 59% | 88% | 92% (4%) | x1.73 | x11.3 | x13.2 |
| C | 57% | 86% | 89% (1%) | x1.60 | x8.91 | x12.1 |
| A + pity | 66% | 88% | 91% (3%) | x2.45 | x12.7 | x13.8 |
| A + pity + rank luck | 67% | 88% | 92% (2%) | x2.45 | x12.7 | x13.9 |
| A + pity + big bonuses | 71% | 88% | 92% (4%) | x3.25 | x17.0 | x21.1 |
| **A + pity + Epic bonus** | **70%** | **88%** | **92% (3%)** | **x3.25** | **x13.9** | **x15.0** |

**The first rebirth and later runs.** The deepest-level columns are the average of the deepest level reached in runs started in that stretch.

| Scenario | First rebirth | Rebirth level, first run | Level 51 first | Level 70 first | Deepest, 2-10 h | Deepest, 10-30 h | Rescues an hour |
|---|---|---|---|---|---|---|---|
| today | 35.2 min | 30.3 min (27.1-33.2) | runs 3-5 (1.8-2.5 h) | runs 4-7 | 79 | 84 | 197 |
| A | 33.3 min | 33.3 min (33.1-33.6) | runs 5-6 (2.6-3.0 h) | runs 7-11 | 72 | 77 | 183 |
| B | 33.3 min | 33.3 min | runs 5-6 (2.6-2.9 h) | runs 7-11 | 73 | 77 | 185 |
| C | 33.3 min | 33.3 min | runs 5-6 (2.6-3.0 h) | runs 8-11 | 72 | 77 | 184 |
| A + pity | 33.3 min | 33.3 min | run 4 (2.1-2.2 h) | runs 5-11 | 74 | 78 | 187 |
| A + pity + rank luck | 33.3 min | 33.3 min | run 4 (2.1-2.2 h) | runs 5-11 | 74 | 78 | 187 |
| A + pity + big bonuses | 33.3 min | 33.3 min | run 4 (1.9-2.0 h) | runs 6-10 | 76 | 80 | 191 |
| **A + pity + Epic bonus** | **33.3 min** | **33.3 min** | **run 4 (1.9-2.0 h)** | **runs 6-10** | **75** | **78** | **188** |

**The reveals and announcements.**

| Scenario | Full reveals | Reveal time a rescue | Full reveals reaching Lucky! or higher | Announced an hour, full server | Pity-raised blocks an hour |
|---|---|---|---|---|---|
| today | 34% | 2.6 s | 93% | 56.6 | – |
| A | 34% | 2.1 s | 41% | 1.05 | – |
| B | 34% | 2.1 s | 42% | 1.27 | – |
| C | 33% | 2.1 s | 38% | 0.57 | – |
| A + pity | 33% | 2.1 s | 40% | 1.08 | 2.4 |
| A + pity + rank luck | 33% | 2.1 s | 44% | 1.21 | 2.3 |
| A + pity + big bonuses | 32% | 2.1 s | 41% | 1.13 | 2.4 |
| **A + pity + Epic bonus** | **33%** | **2.1 s** | **41%** | **1.12** | **2.4** |

**The pacing targets (GAME_DESIGN.md, "Economy"):**

| Target | Result |
|---|---|
| The first rescue within 60 s | 20 s in every scenario |
| The first rebirth after about 30-40 minutes | 33.3 minutes in every new scenario (today 35.2) |
| The rebirth level at 33-37 minutes at 4 taps a second | 33.3 minutes (33.1-33.6) in every new scenario. Today's sim is at 30.3, under the target since the Rhythm Streak; the weaker first-run pets bring it back inside. |
| The first run's guaranteed Rare by rescue 12 | in every replay of every scenario, at rescue 12 at the latest. Rares first appear at level 11 and are rarer now, so the guarantee does the work more often, as designed. |
| The Frozen Core around run 4 or 5, level 60 soon after | runs 3-5 today; runs 5-6 with A, B or C alone; run 4 with the pity, level 60 in runs 5-6 |

## 5. Knock-on effects

### The Mythic Block

**Its odds are fixed, published and unchanged:**

| Rarity | Share | Each creature (over the whole roster) |
|---|---|---|
| Rare | 50% | 1 in 10 |
| Epic | 30% | 1 in 16.7 |
| Legendary | 15% | 1 in 13.3 |
| Mythic | 5% | 1 in 40 |

**Next to the ice it becomes a far better deal:**

| | A Legendary | A Mythic |
|---|---|---|
| The Frozen Core today (per creature) | 1 in 40 | 1 in 200 |
| The Mythic Block against it, today | 3x better | 5x better |
| The Frozen Core with A (per creature) | 1 in 2,000 | 1 in 25,000 |
| The Mythic Block against it, with A | 150x better | 625x better |

**It stays fair and clearly described:**

- What a buyer gets doesn't change.
- The INFO panel shows every outcome before purchase.
- The reveal's "1 in X" for its result is the block's own odds.
- Luck never touches it.
- A pity block that comes due while a Mythic Block is waiting goes first; the Mythic Block arrives on the next block, unchanged.

**What changes is its weight in the game.** In the simulation about half of all first Legendaries and 60% of first Mythics come from the ranks' five free Mythic Blocks (ranks 4, 5, 7, 8 and 9), and the daily calendar's week-2 Mythic Blocks add more. Those free blocks keep a fair road open for players who don't pay. A bought block puts a payer much further ahead than today, and players will notice.

**Two things to decide separately, not part of this proposal:**

- **The block breaks the 3x rule itself:** a Legendary in it (1 in 13.3) is likelier than an Epic (1 in 16.7). Re-weighting it to respect the rule (for example Rare 60%, Epic 34%, Legendary 5%, Mythic 1%) would be a big cut to a paid item's value. It's the developer's call, so it is left as it is.
- **The Golden page** (5 copies of each of the 22 creatures: "Ice Keeper", the golden tool skin, +10% luck) becomes practically unreachable without Mythic Blocks, since it needs 10 Mythics. Its condition may want a look later.

### The reveal: full or quick, the ladder, the time it takes

**Full or quick barely changes.** The full reveal plays for a new creature or variant, anything 1 in 100 or rarer, and whenever 20 s have passed since the last full one. In the sim's later runs rescues come every 18-20 s, so about a third of reveals are full in every scenario (34% today, 33% recommended).

**The ladder moves:**

| | Common | Epic | Legendary | Mythic |
|---|---|---|---|---|
| Today, Frozen Core | 1 in 11.4: Lucky! | 1 in 45.5: Lucky! | 1 in 40: the grand reveal, at Lucky! | 1 in 200: Very Lucky! |
| With A, Frozen Core | 1 in 5.8: no rung | 1 in 200: Very Lucky! | 1 in 2,000: Super Lucky!, where the grand reveal's ladder starts | 1 in 25,000: Ultra Lucky! |

So rare results climb higher, and common ones stop climbing at all. Of the full reveals, 93% reach Lucky! or higher today and 41% with A.

**Rescues take less reveal time, not more:** 2.1 s of reveal a rescue on average, against 2.6 s today. Commons lose their Lucky! rung, and grand reveals (10.7-14.6 s each) go from about 7.8 an hour to about 0.1.

A pity Epic shows "Guaranteed!" with a short, rung-less reveal. A natural Epic at 1 in 200 climbs to Very Lucky!.

### Announcements

"<name>'s ice holds a Legendary creature!" goes to the whole server for every Legendary and Mythic block.

- **Today:** about 7 a player-hour once players are deep, so about 57 an hour in a full server of 8: almost one a minute.
- **Recommended:** 0.14 a player-hour, about 1.1 an hour in a full server. Each one becomes an event worth walking over for.
- **The variant and title announcements** (Aurora and up; a Mythic title) don't change. They follow the variant and title odds.

### Store art and videos

Every number below is the real odds the game would show, worked out like `RevealRules.ResultChance`.

**`thumb_tiers.png`** (`compose_tiers.py`) shows each pet with a title (a Common title is 1 in 42.27 for these creatures; Normal 1 in 1.044):

| Panel | Today | With A | With C |
|---|---|---|---|
| Puffy Puffin Pal, Fresh Snow (layer 1, unchanged) | 1 in 235 | 1 in 235 | 1 in 235 |
| Playful Glacier Otter, Frozen Core | 1 in 1,100 ("1.1K") | 1 in 2,760 ("2.8K") | 1 in 3,530 ("3.5K") |
| Royal Frosted Aurora Kitsune, Frozen Core | 1 in 5,000,000 ("5M") | 1 in 625,000,000 ("625M") | 1 in 2,500,000,000 ("2.5B") |

**`thumb_odds_titan_ai.png`** shows "1 in 2,000,000,000,000,000": the Glacier Titan in the Frozen Core (1 in 200) x Absolute Zero (1 in 10 trillion), without a title, as it was made before titles.

| | Without a title, as drawn | With a title |
|---|---|---|
| Today | 1 in 2,000,000,000,000,000 | |
| With A | 1 in 250,000,000,000,000,000 | a Common title: about 1 in 10,600,000,000,000,000,000; the true number of any result, since every rescue now has a title |
| With C | 1 in 1,000,000,000,000,000,000 | |

**`thumb_odds_titan.png`** (Absolute Zero Divine Glacier Titan): 1 in 2,000,000,000,000,000,000,000 today, 1 in 250,000,000,000,000,000,000,000 with A.

**The store video's shot 6 and TikTok clip 1 (shot 9)** are real rescues of a held Aurora Glacier Titan at level 400 (the Frozen Core), with the developer's luck and a random title. Clip 1's takes showed "1 in 28,000,000". With A the same take shows 125 times that, about **1 in 3,500,000,000**: the Titan goes from 1 in 200 to 1 in 25,000, and the luck's and the title's shares stay the same. Shot 6 shows the same kind of number.

- Both must be recorded again. `make_tiktok.py` reads the number from the take's log, so clip 1's hook and caption follow by themselves.
- TikTok clip 3's plot comes from the economy sim's saves (`src/server/VideoStates.luau`), whose pets were rolled with today's odds. Run `python tools/economy_sim.py --states=60,3600,7200 ...` again so its 2-hour plot shows the new mix.
- Clip 2 (the variant odds and the Absolute Zero Titan) doesn't change.

### Existing saves

**No data change is needed for the odds:**

- **Pets:** owned pets keep their creature, variant and title.
- **Book pages:** completed pages stay.
- **A block in progress:** it keeps its rolled creature and its saved "1 in X". That was its real odds when it was rolled, so its reveal stays honest. Only its roulette candidates use the new table.

**The pity adds two things:**

- a counter `Pity` (rescues since the last Epic or better; absent = 0; kept through rebirths);
- `CurrentBlock.Pity` (true on a block the pity rolled).

Both are optional additions. Nothing is live yet, so they join schema 1 with validation in `PlayerData`.

## How the numbers were made

- **`python tools/odds_proposal.py tables`:** every table above, and the 3x check.
- **`python tools/odds_proposal.py sim [SCENARIOS]`:** the economy sim (`tools/economy_sim.py --odds`, Studio in Edit mode). It plays with the layers' odds replaced and the first run's guarantee as the game rolls it, with the pity, the rank luck and the pet bonuses as options. 30 hours on 4 seeds take about 12 minutes a scenario; `--hours=1 --seeds=8` gives the first runs.
- **`python tools/odds_proposal.py report [SCENARIOS]`:** reads the JSON and prints everything in sections 3-5.
