# Tool redesign report (branch `tool-redesign`, started 2026-12-03)

Every tool gets its own silhouette, and tools grow with the tier. Names, tiers, families, damage, costs, unlock levels,
saved ids, swings, attachments, magic effects and skins are unchanged.

## Steps

| Step | State |
|---|---|
| 1. Build in Blender, `store-assets/tools/Tools_silhouettes.png` | done |
| 2. Export, upload, write ids, rebuild `ServerStorage.ToolTemplates` | done: the 18 models updated in place (same ids, all approved, group 921449746); new attachments in `BuildingModels.Tools`; templates rebuilt (in the place: save it) |
| 3. UI icons Tool1-Tool18 | done: re-rendered (`--fresh-tools`: the icon renderer caches the tools' geometry), uploaded as new group images, ids swapped into `UITheme.Icons` |
| 4. Play checks (PC and 844x390 phone), `store-assets/visual-review/tools/`, `TOOLS_IN_HAND.png` | |
| 5. Docs, Tools_sheet renders, specs | |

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

## Still to check by eye

(filled in at the end)
