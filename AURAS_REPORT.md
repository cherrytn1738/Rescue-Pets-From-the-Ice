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

Not started.

## Part 4: docs and pictures

Not started.

## Decisions I made (you were asleep)

- **The tier 1-4 models keep their own glow colours** (Workshop brass lamps, Frost-tech blue coils, Enchanted runes):
  the design doc gives each tier its theme, so the building's colour comes from the aura round it, not from recolouring
  the models.
- **"Glowing seams"** (tier 2) are glowing lines on the plinth, from the station out to the ring: the models stay as
  they are, so the seams can't be in their geometry.
- **The aura shell** (tier 4) is a ForceField-material cylinder round the station, in the building's colour.
- **Upgrades:** building upgrade N unlocks at the N-th milestone (1, 10, 25, 50, 100 owned), so a tier holds at most as
  many upgrades as its number; "all five upgrades" is only possible at tier 5 (the Masterwork).

## What you must do by hand

- Save the place in Studio and back it up (templates live in the place file: the Heat Lamp's were rebuilt).

## What to look at by eye

(filled in as the shots are taken)
