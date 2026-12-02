# Building auras: report

Branch `building-auras` (from `main` at `d7e591e`). Updated after every step.

## Look at these first

(filled in as the shots are taken)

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

Not started.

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

- Save the place in Studio and back it up (templates live in the place file: the Heat Lamp's were rebuilt).

## What to look at by eye

(filled in as the shots are taken)
