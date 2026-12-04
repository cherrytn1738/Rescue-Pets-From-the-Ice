# Variants, luck rebalance and the roulette reveal (branch `variants-roulette`)

## Part 1: Pet variants
- Done: VariantConfig (the doc's table), VariantRules (roll with ~52-bit precision, luck on every non-Normal variant,
  combined odds, "1 in 50 million" formatting), the server rolls the variant after the creature on every block (luck
  only on normal blocks), PetService/PlayerData save `Variant` (and `VariantsSeen`), the bonus multiplier (Golden on top),
  protected variants (Crystal+), Golden combine by creature AND variant, announcements (Aurora+ server, Celestial+ every
  server, filtered name), analytics VariantRolled, looks (PetVariants), badges, names, Pets window filter, the Mythic
  Block INFO's variant odds, debug GiveVariantPet / ForceNextBlock. Specs: Variants, Pets, PlayerData.
- To look at: variant looks on the giants; shots still to take.
