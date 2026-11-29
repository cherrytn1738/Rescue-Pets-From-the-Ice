# Batch report: break ice and collect pets, the Ice Comet, the HUD, picture-first UI

Work on `main`, a commit and a push after every phase (never forced).

## Summary

| Phase | Status | Commit |
|---|---|---|
| 0. Merge `overnight-retest` into `main` | Done | `8bf2a75` (a normal merge, no fast-forward) |
| 1. Break ice and collect pets; the Ice Comet | Done | see git log |
| 2. HUD rework and the comet's moments | To do | |
| 3. Picture-first redesigns | To do | |
| 4. Fixes and phone savings | To do | |
| 5. Re-test | To do | |

**Save the place in Studio and keep a backup copy** (File > Save to File As...): this batch built new templates in the
place (`ServerStorage.PlazaTemplates.IceComet` and `IceCometCrater`), and they live only in the place file.

## Questions for you

1. **Bonuses that might fit the new goal better as breaking bonuses** (you asked for suggestions; all still pay crystals):
   - **Creature Book page rewards** (+5% to +15% crystals): rescuing creatures is the goal now, so "fill a page, break faster"
     fits best. My first pick.
   - **Server Frost Rush** (x2 crystals for everyone, 15 minutes): as "x2 breaking for everyone" it would feel like a
     server-wide Comet Power. A good second.
   - Keep on crystals: Frost Cores (the rebirth economy is tuned on them), 2x Crystals (it says crystals), VIP and the
     crystal bundles.
   Changing either would need another simulation pass.

## What to check by hand

- Save the place and keep a backup (see above).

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
