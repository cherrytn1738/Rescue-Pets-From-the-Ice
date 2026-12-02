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

In progress.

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

- Save the place in Studio and back it up (templates live in the place file).

## What to look at by eye

(filled in as the shots are taken)
