# Variants, luck rebalance and the roulette reveal (branch `variants-roulette`)

## Part 1: Pet variants
- Done: VariantConfig (the doc's table), VariantRules (roll with ~52-bit precision, luck on every non-Normal variant,
  combined odds, "1 in 50 million" formatting), the server rolls the variant after the creature on every block (luck
  only on normal blocks), PetService/PlayerData save `Variant` (and `VariantsSeen`), the bonus multiplier (Golden on top),
  protected variants (Crystal+), Golden combine by creature AND variant, announcements (Aurora+ server, Celestial+ every
  server, filtered name), analytics VariantRolled, looks (PetVariants), badges, names, Pets window filter, the Mythic
  Block INFO's variant odds, debug GiveVariantPet / ForceNextBlock. Specs: Variants, Pets, PlayerData.
- To look at: variant looks on the giants; shots still to take.

## Part 2: Luck rebalance
- Done: rarities get sqrt(L) (`LuckRules.RarityLuck` inside `BlockRules.Odds`), variants the full L
  (`VariantRules.Odds`). The Luck panel has a RARITIES / VARIANTS switch (each variant's "1 in X" without and with luck).
  The "1 in X" uses the same rules (server: `IceBlockService` oneInFor). Doc "Luck" updated; Luck/Economy/Reveal specs.
- Sim (`docs/economy_sim_2026-12-04_variants_luck.txt`, 8 runs, seeds 1-3, average level at the end of each run):
  - No luck: 33, 36, 44, 57, 65, 67, **73** (run 7), 74 (230 min)
  - Free luck: the same to within one level
  - Lucky Ice: 33, 37, 45, 60, 67, **73** (run 6), 76, 77 (241 min)
  - Lucky Ice + a potion every run: 33, 37, 45, 60, 68, **74** (run 6), 76, 77
  - **Target met:** Lucky Ice reaches the 70s one run earlier (6 against 7), never two.
- To look at: the Luck panel's VARIANTS view on a phone (text audit below).

## Part 3: Sound (the most important part)
- Key-press candidates (`tools/make_sfx.py` `KEY_STYLES`, 8 variants each + a landing press; measured with numpy):
  - A: body 205 Hz, presence 1-1.9 kHz only 3% of the energy, lowpass 2.6 kHz: deep, but dull (no presence).
  - B: body 238 Hz, a 2.2-3 kHz clack (10.8%), 35 ms decay: clicky, the "no click" rule fails.
  - **C (chosen):** body 300 Hz with a 840 Hz mid (80% of the energy at 150-400 Hz), 1-2.2 kHz presence 10.9% in the
    first 15 ms, above 3 kHz 0.04%, decay 45 ms: the creamy thock, no click or ring.
- Ladder candidates (`ladder(style, tier)`, 7 tiers, rising C-major arpeggio, a layer per tier, a flourish and boom on
  tiers 6-7): A plucked bells + pad (above 3 kHz 22% at tier 7), B bright FM glass (37%). **A chosen:** warmer, in the
  TapIce family; B is harsher on the top tiers.
- RevealBurst: the TapIce warm family, glass lowered and lowpassed at 3.2 kHz.
- Mix (measured on `complete_demo.ogg`): presses -18 dB, ladder stings -14 dB (the loudest), the music ducked 8 dB
  (about -34 dB under the reveal).
- Shuffle: `SoundRules.ShuffleNext` (every variant once per round, never the same press twice running), spec checks.
  Speed 1.0 -> 0.93 and volume +25% as the wheel slows (`AudioConfig.Roulette`).
- One line to swap: `AudioConfig.Roulette = { Press = "C", Ladder = "A", ... }`.
- Demos: `store-assets/audio/candidates/roulette/` (roulette_A/B/C.ogg, ladder_A/B.ogg, complete_demo.ogg), made by
  `python tools/roulette_demos.py`.
- Uploads: all 42 roulette sounds uploaded as group 921449746 (`store-assets/audio/upload_manifest.json`), moderation
  pending at upload (re-checked before the merge, below).
- To listen to: the demos (the chosen pair, and B/A to compare).

## Part 3: Roulette reveal (code) and Part 4: never slow the game
- Done (code + specs): `RouletteConfig` (every timing, the ladder, colours), pure `RouletteRules` (rung, full/quick
  rule, steps, ease-out gaps, `Timeline`, real candidates with real odds, near miss, result last), `RouletteView` (bars,
  backdrop, silhouette = two flat-colour ViewportFrames with a rim, "1 in X", rung words, rays, confetti, flash, burst
  ring, the real creature fading in with its variant look), `RescueReveal` rewritten (build-up on the real block, the
  break lets the next block in at once, camera ease and exact restore, HUD hidden, music ducked via `Audio.DuckMusic`,
  key presses shuffled and slowing, landing press, ladder stings, skip to result, window ends it, no queue).
- `IceBlocks`: no `holdNext` (the next block never waits for the reveal); a rescue during a held build-up shatters the
  held block and plays its own.
- The server's rescue payload adds `Kind`, `Layer`, `Luck` (the candidates' real odds).
- Timings (`RouletteRules.Timeline`): a common result 3.7 s, Lucky 5.0, Very 5.8, Super 6.6, Ultra 7.4, Insanely 8.3, Glacier Miracle 9.3, ABSOLUTE ZERO 10.2 s; quick 0.9 s.
- Specs: `tests/Roulette.spec.luau` (6,553 checks: the doc's ladder table, rungs, full/quick rule, steps/gaps/timings,
  candidates: pool, real odds, variants, near miss, result last); Reveal spec trimmed (RevealConfig retired).
- Debug: "Reveal: replay the roulette reveal" (creature, variant, rung, Full/Quick, luck), "Roulette: play a key-press
  roll or a ladder climb" (each candidate style); every roulette cue is in "Play a sound".
- Studio: the first live run found a bug (`showCandidate` used the wrong field; fixed). The Studio MCP stopped capturing
  because the display had turned off; Studio was restarted (place saved first, version 39) and the display kept awake;
  Rojo was reconnected by the developer.

## Checks so far
- Moderation (`upload_models.py --check`): all 42 roulette sounds **approved**.
- Celestial/Eternal announcement, 2-player test: Player2 got the server toast ("Player1 found a CELESTIAL Polar Bear
  Cub! 1 in 240 million!") and the every-server panel ("ETERNAL!", Studio shows it in this server only, never published).
  Fixed from it: the panel said "found a ETERNAL" (now "an"), and it could draw over a window (now it waits, at most
  30 s, like a toast; admin announcements unchanged). Analytics `VariantRolled` logged with the variant's tier.
- Text sizes (`text_size_audit.py Pets Luck --min 13`, 844x390 and 667x375, both Luck views): nothing under 13 px
  (Pets 13.5 px, Luck 16 px).
- Gamepad (`gamepad_audit.py Pets Luck`): every control reachable (Pets 62, Luck 4 incl. the new switch).
- Variant look check (bear, day): Frosted read the same as Normal on a white creature; now a frost-blue sheen and the Ice
  material (checked live, `variants/VARIANTS.png`).
- Specs: 36/36 (21,968 checks), after the fixes below.

## Live checks (Studio, after Rojo reconnected)
- Full and quick reveals measured in Play (overlay on screen): quick 0.88 s, a common full one 3.72 s, ABSOLUTE ZERO
  10.21 s (the timeline's 0.9 / 3.7 / 10.2). The HUD and the Shatter Now offer hide during a full one and come back;
  the camera returns to Custom at its exact CFrame.
- Skip: a click 3.9 s into the 10.2 s ABSOLUTE ZERO reveal jumped to the result; it ended 0.8 s later (4.7 s).
- No queue: a second rescue 2.5 s into a full reveal ended it at once ("another rescue") and played its own quick one;
  never two overlays at once; camera, HUD and music restored.
- Part 4, a rebirthed save (10 rebirths) breaking layers 1-3 fast (block level 1, the plot's buildings breaking every
  block): levels 4 to 13 in 40 s, a rescue every ~4 s, the next block never waited. Full only for a new creature or
  the first after 20 s; the rest quick. Run times in the sim: unchanged by construction (the reveal is client-only;
  the server rolls the next block at the rescue, before any reveal, as before; `economy_sim.py` plays the server rules).
- Fixed from the live run: the Shatter Now offer stayed over the overlay (now hidden with the HUD); the clover sat a
  top-bar height above "1 in X" (the overlay ignores the inset, the clover was placed from AbsolutePosition: now it is
  a child of the label); the quick card covered the block bar's HP and the Luck Potion chip, on PC and phones (it now
  sits just under the HUD's block bar and chips, measured each time); the debug reply's "a Aurora" (now "reveal: ...").
- Frame strips (`python tools/reveal_strips.py`, StudioRevealAt): every case on PC, 844x390 and 667x375 (Device
  Simulator at actual resolution + `StudioScreenSize`), `store-assets/visual-review/roulette/`, sheet `ROULETTE.png`.
- Reveal text on the 667x375 phone (measured `TextBounds`): "1 in X" 21 px, the name 30 px, the rung 30 px, the
  variant line 18 px, the quick card's tag 18 px: all over 13.
- Gamepad: the reveal has no controls to select; A, X or R2 (the tap buttons) skip it like a tap or click, and it ends
  by itself.
- Variants on a Polar Bear Cub (4 at a time) and the Glacier Titan (2 at a time), day and night:
  `store-assets/visual-review/variants/`, sheet `VARIANTS.png`.
- Output: no errors from the reveal, the variants or the announcements.
- The Studio save (`IcePets_PlayerData_Studio`, never the live store): my shot runs left it at 10 rebirths and added
  bears and Titans in every variant (16 duplicates deleted again); the block level is back at 400.

## What to check by eye
- The sounds (most important): the demos in `store-assets/audio/candidates/roulette/` (key C and ladder A chosen;
  B/A to compare), then a real full reveal with music on: the presses slowing, the landing, the stings, the -8 dB duck.
- `roulette/ROULETTE.png`: at the break (frame 2) the shattered pieces fly past the pushed-in camera as big dark slabs
  for a moment on a deep layer (level 400's dark ice); decide whether the camera should push in less.
- The silhouette's rim colour and the real creature fading in, the rays, confetti, flash and burst at full speed (the
  strips are still frames).
- `variants/VARIANTS.png`: Normal and Frosted on the Titan are close by day at that distance (the sheen reads on the
  bear); Eternal (golden light) and Absolute Zero (black ice) side by side at night.
- A quick reveal on a real phone: the card sits under the block bar and chips, above PLOT.
