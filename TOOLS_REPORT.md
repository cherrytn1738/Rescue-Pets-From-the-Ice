# Tool redesign report (branch `tool-redesign`, started 2026-12-03)

Every tool gets its own silhouette, and tools grow with the tier. Names, tiers, families, damage, costs, unlock levels,
saved ids, swings, attachments, magic effects and skins are unchanged.

## Steps

| Step | State |
|---|---|
| 1. Build in Blender, `store-assets/tools/Tools_silhouettes.png` | done |
| 2. Export, upload, write ids, rebuild `ServerStorage.ToolTemplates` | done: the 18 models updated in place (same ids, all approved, group 921449746); new attachments in `BuildingModels.Tools`; templates rebuilt (in the place: save it) |
| 3. UI icons Tool1-Tool18 | done: re-rendered (`--fresh-tools`: the icon renderer caches the tools' geometry), uploaded as new group images, ids swapped into `UITheme.Icons` |
| 4. Play checks (PC and 844x390 phone), `store-assets/visual-review/tools/`, `TOOLS_IN_HAND.png` | done: 117 shots (`python tools/visual_review.py tools`, new: `phone_tier<n>_844x390`, `tool_candy_cane_skin*`), sheet `store-assets/visual-review/TOOLS_IN_HAND.png`; Output clean (only the known 203785492 warning) |
| 5. Docs, Tools_sheet renders, specs | done: GAME_DESIGN "The tools' look", AGENTS.md, `Tools_sheet*.png`; 31/31 specs, 11,371 checks |

## Step 1: the shapes

`tools/blender/tools_tiers.py` now has one builder per tool. The blades, crescents, bolts and stars are drawn in the
side plane (`plate`, a flat outline with holes), so each tool reads in a black silhouette:

- Picks: 1 a single sharpened wooden point lashed to a crooked branch; 4 a long double-ended pickaxe; 11 a swept blade
  with a crest of three flame spikes and a flame hook behind; 17 a crescent moon (deep violet, glowing inner edge) with
  a violet orbit carrying two glowing planets, a moon and stars.
- Hammers: 2 a lumpy boulder roped to a crooked stick; 7 a flared gold barrel with bands, gems and a crown finial;
  12 a hexagonal head with two glowing lightning-bolt fins; 16 a huge round head with a comet tail of glowing streaks.
- Axes: 3 a small bearded hatchet on a short handle; 8 a fan of six crystal shards; 14 a double-bladed battle axe with
  jagged edges, glowing rims, lava cracks and a spike.
- Swords: 5 a short straight sword; 10 a broad gem-cut blade with a diamond guard; 13 a long curving wavy blade with
  two aurora ribbons; 18 a greatsword, the biggest tool, with a star guard and a star cut through the blade.
- Spears: 6 an ice leaf blade with icicles hanging from the socket; 9 the drill, 12% bigger; 15 a trident with a big
  star on the middle prong.

Size: `SIZE` scales each head from 0.85 (tier 1) to 1.5 (tiers 16-17), the Starbreaker 1.6; handles grow half as fast
(`reach()`). Spears grow behind the hand (the Grip moves up the shaft): their reach in front of the hand stays the old
spears' 4.05 studs.

Triangles (budget: 1.5x the old count, which every tool is under):

| Tier | Tool | Old | New |
|---|---|---|---|
| 1 | Wooden Pick | 2,128 | 920 |
| 2 | Stone Hammer | 1,860 | 788 |
| 3 | Copper Axe | 1,772 | 872 |
| 4 | Iron Pick | 2,012 | 1,532 |
| 5 | Steel Sword | 1,044 | 732 |
| 6 | Frost Spear | 1,632 | 1,180 |
| 7 | Gold Hammer | 2,788 | 2,828 |
| 8 | Crystal Axe | 1,728 | 1,340 |
| 9 | Ice Drill | 2,840 | 2,464 |
| 10 | Diamond Sword | 1,796 | 760 |
| 11 | Flame Pick | 2,828 | 1,532 |
| 12 | Thunder Hammer | 2,324 | 1,036 |
| 13 | Aurora Blade | 1,884 | 2,080 |
| 14 | Lava Axe | 1,988 | 2,116 |
| 15 | Starfall Spear | 1,584 | 1,184 |
| 16 | Comet Hammer | 3,008 | 1,752 |
| 17 | Cosmic Pick | 2,828 | 1,656 |
| 18 | Starbreaker | 1,380 | 952 |

## Reach (where a strike lands)

`tools/studio/tool_reach_check.luau` (a Play's client: `python tools/run_studio_script.py tools/studio/tool_reach_check.luau --client`)
plays every swing frozen at its impact, standing against the ring round the ice (4 studs from the face: as close as a
player gets; from the tapping spot, 17 studs out, no tool reaches the ice at all). Old tools, tip to the ice's surface:
picks +1.2 to +2.9, hammers +1.3 to +1.6, axes +1.8 to +2.8, swords +1.0 to +3.8, spears +0.2 to +0.8 (studs short of
the ice); nothing went in deeper than 0.17.

The first new shapes went too deep (Thunder Hammer 1.3, Cosmic Pick 1.5, Starbreaker 1.3, Aurora Blade 0.8, Comet
Hammer 0.7, Flame Pick 0.5: in those swings the top of the head faces the ice), so their handles or crowns were
shortened and the Starbreaker is held higher up its long two-handed grip (Grip 0.9). Final, measured in Play with the
real shapes (`python tools/tool_reach.py`; deepest into the ice at impact / closest to the torso and head over the
whole swing, studs):

| Tier | Tool | Into the ice | Body gap |
|---|---|---|---|
| 1-10 | every one | 0 | 0.17-0.51 |
| 11 | Flame Pick | 0.22 | 0.20 |
| 12 | Thunder Hammer | 0.48 | 0.35 |
| 13 | Aurora Blade | 0.21 | 0.41 |
| 14 | Lava Axe | 0.15 | 0.19 |
| 15 | Starfall Spear | 0 | 0.28 |
| 16 | Comet Hammer | 0.40 | 0.36 |
| 17 | Cosmic Pick | 0.45 | 0.22 |
| 18 | Starbreaker | 0.51 | 0.12 |

From the tapping spot (where players stand) no tool reaches the ice; these are the worst case, pressed against the ring.

## Still to check by eye

- `store-assets/tools/Tools_silhouettes.png`: does every family's tools tell apart in black?
- `store-assets/visual-review/TOOLS_IN_HAND.png`: the tools in the hand, mid-swing, on the phone, the skins, the magic.
- In Play, swing the big ones close to the ice (Starbreaker, Cosmic Pick, Thunder Hammer, Comet Hammer): they touch
  the face by about half a stud at most.
- The Comet Hammer's tail and the Cosmic Pick's orbit while walking and turning the camera (big shapes near the head).
- The Upgrades window's Tools tab and the "New tool!" banner with the new icons (all approved).
- Save the place and back it up: `ServerStorage.ToolTemplates` (all 18) were rebuilt and live only in the place file.

# Round 2 (2026-12-03)

## Part 1: two shape fixes (done)

- Starbreaker: the blade is widest just above the guard and narrows steadily to a sharp point (half width
  0.92 * ((1 - u) / 0.94) ^ 0.85 along the blade; the top half about 35-40% narrower than before), a slimmer gold rim;
  the star guard and the star cut through it stay, still the biggest tool. Golden and candy-cane skins checked
  (`tool_golden_skin*`, `tool_candy_cane_skin*`).
- Wooden Pick: a short stub point out the back of the head (with its own flint tip), so it reads as a pick.
- Both updated in place (same model ids, approved), templates rebuilt, icons Tool1 and Tool18 re-rendered and
  uploaded as new images, ids swapped into `UITheme.Icons`. Reach in Play: Wooden Pick 0 into the ice / 0.39 from the
  body; Starbreaker 0.46 / 0.12. `Tools_silhouettes.png` regenerated.

## Part 2: held auras (done)

- Config `IceLooks.ToolAuras` (tiers 6-18) and `IceLooks.ToolAuraRules`, next to `ToolMagic`; client `ToolAura`
  (dressed by ToolFX on every player's tool).
- Tiers 1-5: none. 6-10: subtle (Frost Spear mist and snowflakes, Gold Hammer glints, Crystal Axe sparkles, Ice Drill
  frosty spray off the bit, Diamond Sword glints) and a small hit of their own (`MagicHits` Frost, GoldGlint,
  CrystalShards, FrostSpray, DiamondGlint). 11-18: strong and growing (`Grow`): Flame Pick embers and heat shimmer,
  Thunder Hammer crackling sparks and flickering arcs between the fins, Aurora Blade drifting aurora glow and a waving
  ribbon, Lava Axe dripping lava sparks and smoke, Starfall Spear falling stars, Comet Hammer a streaming tail, Cosmic
  Pick motes orbiting with the planets, Starbreaker radiant star rays and sparks; their glow meshes breathe (Pulse)
  and the magic light now brightens from tier 11 (0.7) to 18 (1.6).
- Flares on every hit (yours from TapFeedback, others' at their swing's impact) and on "New tool!".
- Skins: golden turns the aura gold; candy-cane red and white with extra sparkles.
- Readability: your own particles stop while the tool's head is within 7 studs of the camera, or (with your block in
  view, the head in front of it) over the block on screen or within 20% of the screen's height of its centre.
- Cost rules: others at half rate within 70 studs, nothing beyond; one light per tool (the magic light, 11-18);
  reduced effects keeps only the glow meshes, still.
- Measured (`python tools/tool_aura_perf.py`: 844x390 phone, night, 10 stand-ins holding tools 14-18, you the
  Starbreaker; `StudioNoToolAura` for "without"):

  | View | Draw calls without -> with | Triangles | Frame |
  |---|---|---|---|
  | plaza_crowd | 334 -> 360 (+7.8%) | 387,660 -> 387,766 | 16.7-16.8 ms (vsync cap) |
  | plaza_from_rim | 368 -> 377 (+2.4%) | 457,922 -> 457,930 | 16.7 ms |
  | plot_tapping | 187 -> 187 | 83,382 -> 83,378 | 16.7 ms |
  | plots_across | 275 -> 275 | 151,236 -> 151,228 | 16.7 ms |

  Under 10%: nothing turned down. (Studio's RenderCPU/GPU stats read 0 here; the frame time is at the 60 fps cap.)
- New Studio-only switches: `StudioNoToolAura` (client) and the debug action "CrowdTools" (stand-ins hold tools 14-18).
- Shots: `aura_*`, `phone_aura_*` in `store-assets/visual-review/tools/`; sheet `store-assets/visual-review/TOOL_AURAS.png`.
- Check by eye: the auras at night in Play, walking round other players; the hit flare in motion (stills catch it
  poorly); your own aura switching off when your tool covers the block (it should never hide the creature).

## Part 3: heavy swings (done)

- `SwingConfig.Weights`, `SwingConfig.Swing(family, tier)`: tiers 1-10 the family's swing, 11-13 its Strong step (the
  same animations, nudge x1.3, impact x1.25), 14-18 its Heavy swing: every variant and the dip as `<Name>Heavy`, made
  from the family's poses: time x1.18, a 0.07 s hang at the top, the wind-up 1.25x further from the hold, the strike
  and dip 1.1x, nudge x1.6 (at most 0.45; none with reduced effects), impact chips x1.6, size x1.2, sparks x1.4.
  MaxSpeed grows with the length, so the quickest heavy swing is as quick as the family's: tapping speed unchanged,
  a faster tap cuts in, never queues. R6 keeps the default slash; others see heavy swings by their animation (ToolFX).
- 17 new animations (`store-assets/animations/PickSwing*Heavy.rbxm`, group 921449746, all approved), ids in
  `SwingConfig.AnimationIds`. The normal swings' files are unchanged. `make_swing_animations.py` now fetches in batches.
- Reach with the heavy swings (`python tools/tool_reach.py`): the heavy slam and overhead leaned the Comet Hammer
  (0.70) and Cosmic Pick (0.56) too deep, so their handles were shortened a little (re-uploaded in place, templates
  rebuilt; their icons were not re-rendered: the change is a few tenths of a stud). Final: at most 0.48 into the ice
  (Thunder Hammer, Starbreaker), at least 0.17 from the body. Lava Axe 0 / 0.86, Starfall Spear 0 / 0.27, Comet Hammer
  0.45 / 0.36, Cosmic Pick 0.45 / 0.36, Starbreaker 0.48 / 0.58.
- Frame strips: `heavy_strip_t<tier>_<normal|heavy>_<n>` (six moments each, the same tool; taken after the golden-skin
  shots, so the tools show gold), sheet `store-assets/visual-review/HEAVY_SWINGS.png`. `TOOLS_IN_HAND.png` regenerated.
- Specs: 31/31, 13,846 checks (new: the aura config in IceLooks.spec, the strong and heavy swings in SwingConfig.spec).
- Check by eye: each heavy swing in Play at normal speed and while tapping fast (it should feel weightier, still keep
  up); the Starfall Spear's heavy thrust differs least from its normal one (a spear has little wind-up to grow); the
  heavy nudge on a phone.
- Save the place and back it up: `ServerStorage.ToolTemplates` was rebuilt again (tiers 1, 16, 17, 18).

# Round 3 (2026-12-03)

## Choosing the held tool (done)

- `EquippedTool` in the save (a tier, or absent = the best owned; an unreadable one is dropped, one not owned after a
  rebirth is kept and ignored). `EconomyRules.ToolTier` = the held tool (tap damage, `Economy.TapValue`, Auto Pick, the
  model, swing, aura, hits, sparks); `BestToolTier` keeps the old meaning (the economy sim uses it). Buying a tool clears
  the choice (`EconomyRules.ToolBought`), so the new tool is in hand for its "New tool!" flash.
- New RemoteFunction `EquipTool` (no existing remote took a tier): `PickService.Equip` checks a whole tier owned this
  run, one swap every 0.4 s, saves, swaps the tool at once. Debug "SetEquippedTool".
- The Tools tab: each owned tool shows "N/tap" and EQUIP; the held one EQUIPPED (on an Ice card).
- Checked in Play: owning 1-14, equipping the Steel Sword dropped TapValue from 188,800 to 113 and the tool became the
  Sword family; refusals for an unowned tier (16), 2.5 and "5"; buying the Starfall Spear put it in hand (choice
  cleared); rejoin kept the choice (tier 3); a rebirth fell back to the Wooden Pick with the old choice kept and
  ignored. Gamepad audit of Upgrades on PC and at 844x390: 44 controls, all reached. Shots:
  `store-assets/visual-review/tools/equip/` (the Tools tab on PC, 844x390 and 667x375; the Iron Pick held, swinging
  and tapping while owning the Lava Axe; the Lava Axe tapping, "+132K").
- Specs: `tests/EquipTool.spec.luau` (26 checks), `PlayerData.spec` (save, load, unreadable dropped, not-owned kept).

## Auras that show (done)

- Your own particles stop only while the tool's head overlaps your ice block on screen (in front of it); the
  close-to-camera and screen-centre rules are gone.
- Tiers 6-18 stronger (`Grow` 1.5-1.6 for 6-10, 2.0-2.5 for 11-18); walking doubles the rates (a particle trail);
  tiers 11-18 leave a ribbon trail (`ToolAuraTrail`); every tool's glow meshes are emissive (SurfaceAppearance, strength
  5) so the edges, cracks and runes read on snow by day; the skins remove it and colour the glow themselves. The Lava
  Axe's smoke was turned down (it grew into a dark cloud).
- 2-player test (code checks, since captures were down at the time): from Player2, Player1's Starbreaker 27 studs away
  had its emitters at half rate standing and doubled while walking, its trail on and its light at 1.6.
- Cost (`python tools/tool_aura_perf.py`, 844x390 phone, night, 10 stand-ins with tools 14-18): plaza_crowd 345 -> 365
  draw calls (+5.8%), plaza_from_rim 379 -> 386 (+1.8%), plot_tapping and plots_across +0; triangles unchanged; frames at
  the 16.7 ms cap. (The stand-ins stand still, so their trails cost nothing here; a moving tool's trail is one more
  draw call.)
- `TOOL_AURAS.png` is now frame strips: per tier three frames walking at night, two by day, and the phone at night.
- Check by eye: the auras on another player walking past you in a real 2-player test (I could only check that in
  code); the phone view while tapping (your aura stops while the tool covers the block, by design).
- Save the place and back it up: `ServerStorage.ToolTemplates` were rebuilt with the emissive glow.

## Soft glow off the avatar, final checks (done)

- The big soft particles that clouded the avatar's head and body are smaller and stay on the tool: the Aurora Blade's
  (13) soft glow (rate 8, size 0.45, life 0.6-0.9, spread 25), the Starbreaker's (18) rays (size 0.9-1.15, life
  0.8-1.0, fainter) and the Comet Hammer's (16) tail (rate 12, size 0.6, spread 8). Most of the cloud was the ribbon
  trail running down the whole blade: it now starts 65% of the way up (`Trail.FromShare`, attachment
  `ToolAuraTrailFrom`), shorter and fainter. Sparkles, ribbons, arcs and the trail stay. Re-shot (walking at night, by
  day, the phone) and `TOOL_AURAS.png` rebuilt.
- Pets window: the locked slots' caption on phones is just the price (it drew at 12 px).
- Final checks: `run_specs.py` 32/32 (13,886 checks); `text_size_audit.py` at 844x390 and 667x375: nothing under 13 px;
  `gamepad_audit.py` on PC: 0 screens with problems; at 844x390 every game window passes. The F2 debug menu reports 42
  "never reached" on the phone: the audit's walk gives up on its 115-control list (on PC it finishes). Pressing Down by
  hand from the first action walks every one of them to the last (AdventReset), and B closes it, so nothing is
  unreachable.
