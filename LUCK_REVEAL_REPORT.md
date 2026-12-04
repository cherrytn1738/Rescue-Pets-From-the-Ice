# Luck and the rescue reveal (branch `luck-reveal`, merged into `main`)

## Part 1: Luck

### Done

- **Rules** (`LuckConfig`, `LuckRules`, spec `tests/Luck.spec.luau`): L = 1 + the sum of the bonuses, capped at x10. On a
  normal block every rarity from Rare up is multiplied by L, the extra taken from Common, then Uncommon; if both run out
  the rare rarities share 100% in their own proportion. Luck never touches a Mythic Block, a Present Block or the first
  run's guaranteed Rare (`LuckRules.ForBlock`).
- **Sources**: Lucky Ice +100%, the Luck Potion +100% for 15 minutes of play (saved, counts down only in the game, more
  adds time), Server Luck +100% for the server for 15 minutes (announced, more adds time, not saved), +5% per rank,
  +10% for the Golden page, advent doors 9, 15 and 21 a 15-minute potion.
- **Products** (created by `tools/create_products.py`): Luck Potion 3739490580 (gift 3739490595), 49 Robux; Server Luck
  3739490611 (gift 3739490632), 99 Robux. Lucky Ice's store description updated on Roblox.
- **Pictures** (group 921449746, all approved): LuckPotion.png 132581726799867, ServerLuck.png 76757575187793, the
  clover 135303901705752.
- **Paid random items**: Lucky Ice was never one (sold everywhere). The Luck Potion and Server Luck are treated the same.
- **Shown**: HUD clover readout under the gear (opens the Luck panel), potion and Server Luck chips, the Luck panel
  (sources, this layer's odds without and with luck, buy buttons), the Shop's Luck section, the Server Luck banner.
- **Checked**: simulated purchases of both products and both gifts through the real receipt handler, duplicate receipts
  give nothing (2-player test for the gifts); the potion's time survives a rejoin and doesn't count down while away;
  text audit 844x390 and 667x375 (HUD 13.0 px, Luck panel 16.5 px, Shop 14.2 px); gamepad audit on HUD, Luck, Shop.
- **Economy** (`python tools/economy_sim.py --luck`, `docs/economy_sim_2026-12-04_luck.txt`): luck hardly changes the
  time played over 8 runs (244 / 239 / 256 / 246 min) but players get deeper much sooner: with Lucky Ice run 4 ends at
  level 73 against 56 without luck (no luck only reaches 73 at run 8). Not retuned.

## Part 2: Rescue reveal

### Done

- `RevealRules` ("1 in X" for every kind of block, luck, rounding, the text; spec `tests/Reveal.spec.luau`),
  `RevealConfig` (the scenes), the server works X out at the roll and sends it with the rescue (saved on the block).
- `RescueReveal`: cracks of light, trembling, camera push-in and back, a still beat, the burst (slow motion for
  Legendary and Mythic), the creature hopping out and staying, "1 in X" with the clover; skip on tap/click/A; a window
  ends it; reduced effects = the Common scene without camera moves; banners wait for it; camera restored exactly
  (measured 0 studs moved). Other players see the plain shatter.
- Checked in Play: a real Mythic rescue (banner at 8.5 s, after the cutscene; the next block shown after it), skip,
  a window opening, reduced effects. Frame strips PC and both phones (`store-assets/visual-review/rescue-reveal/`).

### To check by eye / by hand

- `RESCUE_REVEAL.png`, `LUCK.png`.
- In this Studio session `screen_capture` drew no BillboardGuis (the name tag above the avatar was missing too), so the
  "1 in X" became a screen label; worth a look in a normal Play.
- Buy for real in the private test: a Luck Potion (49) and Server Luck (99), and one as a gift.
