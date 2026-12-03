# Building auras: report

Branch `building-auras` (from `main` at `d7e591e`), merged into `main` at the end with every spec passing. Updated after every step.

## Look at these first

1. `store-assets/visual-review/auras/AURAS.png`: every building at every tier by day and at night, the hit pulse, the
   upgrade steps, reduced effects, and the maxed plot (all eight dark towers in their colours) by day, dusk and night.
2. `store-assets/visual-review/auras/SunMirrorTower_tiers.jpg` (the building I tuned first) and the other seven
   `<Id>_tiers.jpg` strips, at full size.
3. `store-assets/visual-review/auras/hitpulse_off.jpg` and `hitpulse_on.jpg`: a hit's flare.
4. `store-assets/visual-review/auras/upgrades/SunMirrorTower_tiers.jpg`: tier 4 with 0 and 4 upgrades, tier 5 with 4 and
   5 (the Masterwork).
5. `store-assets/buildings/Legendary_sheet.png`: the eight dark towers with a pet and an avatar.
6. `store-assets/visual-review/FINAL_REVIEW.png` and `FINAL_REVIEW_PHONES.png`.

## Part 1: accent colours

**Done before this run** (commit `d7e591e` on `main`, "Dark towers: each its own accent colour, glowing cogs"):

- Each building's accent: Ice Pick Post / Shadow Spire icy cyan, Heat Lamp / Void Lantern violet, Chisel Mill / Doom
  Mill toxic green, Ice Drill / Abyss Drill deep electric blue, Wrecking Crane / Dread Crane electric yellow,
  Flamethrower Turret / Darkfire Turret crimson red, Lava Pump / Shadow Forge molten orange, Sun Mirror Tower / Eclipse
  Tower gold and orange fire (its corona keeps its purple edge).
- The dark towers' cracks, crown glow and lanterns glow from each tower's own palette (`assets/textures/dark-palettes/`,
  group 921449746), the sky beam, light, ring, lightning and tier-5 moment in the accent; stone and storm clouds shared;
  far versions match; the spiked cogs (upgrade 3) have glowing rims and a bright hub; templates, far versions and icons
  rebuilt.

**This run:** the accents moved to one shared table, `EffectsConfig.Accents`, used from tier 1 to the dark tower
(`EffectsConfig.BuildingColours` is now each accent's Main, `DarkTower.Accents` points at the same table). The palettes
come out identical (checked pixel for pixel), so nothing needed re-uploading.

## Part 2: auras by tier

**Done.** Every building's aura grows with its tier, in its colour (`EffectsConfig.Aura`, `tierLayers`,
`BuildingEffects.client`):

| Tier | Glow (any distance, reduced effects too) | Particles, light, hits |
| --- | --- | --- |
| 1 Scrappy | a faint ring of Neon segments on the plinth | sparks in its colour (and dust) on every hit |
| 2 Workshop | a brighter ring, glowing seams across the plinth | embers drifting up, a little steam, a small light |
| 3 Frost-tech | a bright ring and seams, glowing lines rising up the station; the glow breathes | sparks rising from the ring, motes orbiting the station, a pulsing light; a ripple of light on hits |
| 4 Enchanted | the strongest ring, more seams and lines, a ForceField dome round the station | runes orbiting, dark-purple wisps creeping at its foot, a hard light pulse; a rune flash on hits |
| 5 | the dark tower as it was, with its ring | (unchanged) |

- Every hit: the ring, seams, lines and dome flare and the light flashes (`Aura.HitPulse`).
- Every upgrade: a step stronger: the glow 0.1 less transparent and 16% wider, particles 30% more and 8% bigger, the
  light 20% brighter (`Aura.Upgrade`); the Masterwork a last step (`Aura.Masterwork`) plus the gold.
- Built on the Sun Mirror Tower first and adjusted from its shots, five rounds: the tier-1 ring made fainter, the
  glow lines turned from soft additive beams (invisible on snow by day) into solid ones, the shell from a
  cylinder (it read as a box with a lid) into a dome, the particles bigger, the runes in the main colour (they
  glowed white), the dark wisps lighter (invisible at night), the upgrade step doubled (too small to see).
- Then the other seven the same way. **One colour changed:** the Heat Lamp's violet read as magenta in Neon, so it
  moved toward blue (115, 70, 255). Its dark palette was regenerated and uploaded as the group (a new asset), its
  templates and far version rebuilt, its Legendary icon re-rendered and uploaded (new id in `UITheme`).
- A Studio-only test switch, `StudioAuraFlare` (Workspace, set on the client), holds every aura at its hit flare for
  still pictures (a capture lags the 0.45 s flare).
- Reduced effects: the buildings' particles and hits off, their ring and glow stay (`EffectsRules.BuildingScale`;
  the ice blocks' auras keep halving theirs).

## Part 3: phones and busy servers

**Done.** The rules (`EffectsConfig.Rules`, `EffectsRules`):

- **A particle budget per plot:** each plot's particles alive at once (rate x mean lifetime, summed over its stations)
  stay within 1,500 (`PlotParticleBudget`); a plot over it turns all its rates down together (`BudgetScale`). A maxed
  plot of Masterwork dark towers is about 1,380, eight tier-4 buildings with 4 upgrades about 1,000 (the spec checks
  both, and tier 3).
- **Distance:** other players' particles at half rate within **70** studs (was 60); beyond, only the aura's glow
  (ring, seams, lines, dome) and the light. A far dark tower now keeps its ring (its station's parts hide behind
  the far version, the aura's don't).
- **Reduced effects:** no building particles or hits on any tier; the ring and glow stay (`BuildingScale`). The ice
  blocks' auras keep their old rule (half their particles).
- **One real light per building** (`MaxLightsPerBuilding` 1, was 2).
- `FillDummyPlots` (debug) takes an "Owned" count now, so busy servers can be measured at any tier.

**Measured** (`tools/studio/busy_server_perf.luau`, your plot plus 7 dummy plots, the 844x390 phone, night, Studio
in front; triangles / draw calls / frame ms):

| Scenario, view | Before | After |
| --- | --- | --- |
| A: all maxed (dark towers), your plot | 202k / 398 / 17.5 (last run) | 197k / 443 / 17.0 |
| A: across the plots | 367k / 781 / 17.8 | 377k / 829 / 17.3 |
| A: the plaza | 773-783k / 496-567 / 18-20 | 790-796k / 528-591 / 17.2-19.0 |
| B: all at tier 4 with 4 upgrades (the heaviest auras), your plot | 264k / 417 / 16.7 (`main`'s effects, same session) | 247k / 402 / 16.7 |
| B: across the plots | 586k / 704 / 16.6 | 587k / 741 / 16.7 |
| B: the plaza (crowd / from the rim) | 886k / 652 / 17.4, 1.09M / 773 / 16.6 | 944k / 709 / 18.0, 1.09M / 804 / 16.7 |

Not clearly heavier: draw calls up 4-11% where many plots show (the far dark towers' rings, the tier-4 auras' glow
parts, which are instanced Neon), frame times the same within 0.6 ms. Nothing trimmed. (Scenario B's "before" ran
`main`'s three effects files in the same Studio session, then this branch's were put back.)

## Part 4: docs and pictures

- **Design doc:** "Effects and auras" rewritten (the tier table, every hit, every upgrade, the dark energy, the
  signature auras in each tower's colour, the performance rules: 70 studs, the particle budget, one real light,
  reduced effects); "Detail levels" (each upgrade a step up for the aura; particles past 70 studs); the ice auras'
  distance (70) and the reduced-effects line in "Sound and effects".
- **AGENTS.md:** a "Building auras" entry, the shared accents, reduced effects, the `StudioAuraFlare` switch.
  `docs/VISUAL_PASS_GUIDE.md`: the effects rows.
- **Specs:** `tests/Effects.spec.luau` (each tier's aura, accents on every particle, the upgrade steps, the
  Masterwork, the budget for plots of tier 3, 4 and 5, the distance and reduced-effects rules against the doc),
  `tests/BuildingConfig.spec.luau` (the signature auras by colour).
- **Pictures:** `store-assets/visual-review/auras/` (80 tier shots, `AURAS.png` from `python tools/auras_sheet.py`),
  `store-assets/buildings/Legendary_sheet.png` re-rendered (the Void Lantern's new violet). Retaken with
  `tools/visual_review.py`: buildings (92), world (23), day-night (21) and final (8), 0 failed; the FINAL_REVIEW and
  FINAL_REVIEW_PHONES sheets rebuilt from them (the phone sheet's pictures are unchanged: no window changed).
  The review tool's tier-4 Chisel Mill shot has a wall post in the foreground: an old framing problem, not new.

## Tests

- **Specs:** 31 of 31 pass, 11,354 checks.
- **Solo Play** (every building through every tier with upgrades, a Masterwork, reduced effects on and off, dummy
  plots at tier 3 filled and freed): no errors on the client or the server. The one warning on both is the known
  `rbxassetid://203785492` "Asset type does not match" from Roblox's built-in scripts.
- **2-player test:** Player1 ran the same; Player2 built tier 4 with 4 upgrades and went to Player1's plot (it saw
  280 ring segments: both plots' auras). No errors on the server or either client. Player2 also had "Setting
  GuiService.SelectedObject to invalid GuiObject": the tutorial spotlight on a brand-new test player (files this
  work didn't touch).
- **End state:** Studio's Device Simulator on PS5, Fit to Window (my "Phone 844x390" device removed); Workspace has no
  attributes and holds only Camera, Terrain, SpawnLocation and Scenery; the Studio test save is back to the Heat Lamp
  at 25 and nothing else, reduced effects off.

## Decisions I made (you were asleep)

- **The tier 1-4 models keep their own glow colours** (Workshop brass lamps, Frost-tech blue coils, Enchanted runes):
  the design doc gives each tier its theme, so the building's colour comes from the aura round it, not from recolouring
  the models.
- **"Glowing seams"** (tier 2) are glowing lines on the plinth, from the station out to the ring: the models stay as
  they are, so the seams can't be in their geometry.
- **The aura shell** (tier 4) is a ForceField-material dome round the station (an ellipsoid half in the ground), in the
  building's colour: a cylinder read as a box with a lid.
- **Upgrades:** building upgrade N unlocks at the N-th milestone (1, 10, 25, 50, 100 owned), so a tier holds at most as
  many upgrades as its number; "all five upgrades" is only possible at tier 5 (the Masterwork).

## What you must do by hand

- **Save the place in Studio and back it up**: the Heat Lamp's templates and far version were rebuilt with its new
  violet palette (`ServerStorage.BuildingTemplates`), and they live only in the place file.
- Nothing else: every upload (the Heat Lamp's palette, its icon) went to group 921449746 and is in the configs.

## What to look at by eye

- **By day the paler colours' tier-1 ring is faint on snow** (icy cyan, electric yellow): faint is what tier 1 asks
  for, but say if you want it stronger (`EffectsConfig.Aura.Tiers[1].Ring`).
- **Only the building you're working on shows its full aura** (and every dark tower): the design's fading rule
  shrinks every station below your highest building and takes its glow, and its aura goes with it. I kept that rule
  (the doc's decision); say if older buildings should keep their aura.
- **The tier-4 dome** is a ForceField material: it shimmers in motion, which stills don't show.
- **The hit flare** is short (0.45 s): judge it in Play, with buildings hitting the ice.

## Follow-up (2026-12-02): faded stations keep a little aura; a readable tier-1 ring

- **Faded stations** (a higher building owned) keep their ring, seams and lines at half strength (`EffectsConfig.Aura.Faded`, `EffectsRules.FadedTransparency`), in their colour, still: no shell, particles, light or hit flare. The fence ring of old Ice Pick Posts stays as it was (no aura). Shots: `auras/midgame_plot_night_before.jpg`, `midgame_plot_night.jpg`, `midgame_plot_day.jpg` (the last row of `AURAS.png`).
- **Tier-1 ring**: Transparency 0.68 -> 0.45, width 0.26 -> 0.34, on a dark band in the building's deep colour (`Ring.Edge`: 2.4x the ring's width, darkened 45%), so icy cyan and electric yellow read on snow by day; at night the Neon ring stays clean. All eight tier-1 shots retaken (day and night) and the `<Id>_tiers.jpg` strips rebuilt.
- Debug "Fill every empty plot..." has a "Mid-game mix" choice: the lower buildings at tiers 4 and 3 and faded, the Lava Pump on top at tier 3.

Perf, the 844x390 phone at night (`busy_server_perf.luau`; triangles / draw calls / frame ms):

| Scene | View | Before | After |
|---|---|---|---|
| Your maxed plot + 7 maxed (no faded stations: dark towers never fade) | your plot | 207k / 472 / 18.9 | 200k / 435 / 18.5 |
| | across plots | 376k / 821 / 19.2 | 376k / 820 / 19.2 |
| | plaza crowd / rim | 797k / 527 / 20.6, 789k / 589 / 19.5 | 786k / 538 / 20.6, 790k / 591 / 19.0 |
| 8 mid-game plots (tiers 2-4, 5 faded stations each) | your plot | 210k / 371 / 16.7 | 206-232k / 392-433 / 16.8-19.0 |
| | across plots | 492k / 687 / 16.7 | 494-496k / 765-768 / 17.6-21.2 |
| | plaza crowd / rim | 832k / 623 / 19.5, 981k / 708 / 17.6 | 807k / 647 / 19.7, 981k / 782 / 19.4 |

(After: two runs on the mid-game plots; a third run's plaza times were Studio in the background, 15 fps, and are left out.) The faded glow adds about 10-11% draw calls where many mid-game plots show, and frame times moved within the run-to-run noise (0-4 ms). Not trimmed; if it shows on real phones, the first cut is the faded stations' seams and lines (keep only the ring).
