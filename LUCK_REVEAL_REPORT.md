# Luck and the rescue reveal (branch `luck-reveal`)

Kept up to date after each step: what's done, what failed, what to check by hand, what to look at by eye.

## Part 1: Luck

### Done

- **Rules** (`LuckConfig`, `LuckRules`, spec `tests/Luck.spec.luau`): L = 1 + the sum of the bonuses, capped at x10. On a
  normal block every rarity from Rare up is multiplied by L, the extra taken from Common, then Uncommon; if both run out
  the rare rarities share 100% in their own proportion. `BlockRules.Odds(layer, luck)` takes the multiplier (it took a
  Lucky Ice yes/no). Luck never touches a Mythic Block, a Present Block or the first run's guaranteed Rare
  (`LuckRules.ForBlock`, used by `IceBlockService`).
- **Sources**: Lucky Ice +100% (the pass's `Luck`), the Luck Potion +100% for 15 minutes (saved as `LuckPotion`, seconds
  left, counting down only in the game; more adds time, capped at 24 h in the save), Server Luck +100% for everyone for
  15 minutes (not saved, the buyer announced, another adds time), +5% per rebirth rank, +10% for the Golden page
  (`CreatureConfig.Book`'s `Luck`), advent doors 9, 15 and 21 a 15-minute Luck Potion.
- **Server** (`LuckService`): works out each player's luck, publishes `Luck`, `LuckSources`, `LuckPotionEndsAt`
  (player) and `ServerLuckEndsAt`, `ServerLuckBonus`, `ServerLuckBy` (Workspace), registers the reward kinds
  `LuckPotion` and `ServerLuck`; `IceBlockService.SetLuck(LuckService.Multiplier)`.
- **Products** (created on Roblox by `tools/create_products.py`, group-owned universe): Luck Potion 3739490580 (gift
  3739490595), 49 Robux; Server Luck 3739490611 (gift 3739490632), 99 Robux. Lucky Ice's store description updated on
  Roblox ("Doubles your luck, forever: ...").
- **Icons** (uploaded as group 921449746): LuckPotion.png 132581726799867, ServerLuck.png 76757575187793 (shop pictures),
  the clover `UITheme.Icons.Luck` 135303901705752.
- **Paid random items**: Lucky Ice was never one (`PaidRandom` unset: sold everywhere). The Luck Potion and Server Luck
  are treated the same: they change the odds of a free roll and say exactly how, so they're on sale everywhere; only the
  Mythic Blocks are refused where paid random items are restricted.
- **Save**: `LuckPotion` (schema 1), validated (a broken one fails closed, too much is cut), kept through a debug reset;
  checks in `tests/PlayerData.spec.luau`.
- **Debug** (group Luck): print luck and odds, give potion minutes, start/stop Server Luck, a session luck bonus.
- **Docs**: GAME_DESIGN "Luck" (table checked by the spec), Monetization table, advent doors, Golden page; ROBUX_PRODUCTS.

### Still to do

- Client: HUD readout, Luck panel, timer chips, Shop's Luck section check, announcement.
- Economy sim with luck.
- Simulated purchases (both products, gifts, a duplicate receipt), audits, shots.

## Part 2: Cinematic rescue reveal

Not started.
