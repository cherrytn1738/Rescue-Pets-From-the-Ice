# Ad thumbnail references

Reference renders for three new ad thumbnails. Each is a 1920x1080 capture from Studio in Edit mode, made by `stage_ad_refs.py` (`python store-assets/launch/thumb_parts/stage_ad_refs.py [reindeer|kitsune|lineup]`, then `python store-assets/launch/thumb_parts/edit_stage.py clean`).

- **The look:** the Day look, a plain snow plain to the horizon, no UI and no avatar.
- **The pets:** each one is built exactly as the game builds a pet following its owner (`PetLooks.Build` with the variant's look, then `PetVariants.Apply` for its glow and sparkles).
- **Nothing kept:** nothing is saved, and the place is left as it was.

| File | What |
|---|---|
| `ad_ref_reindeer.png` | The Jingle Reindeer, front three-quarter, wearing the game's own pet Santa hat (`SantaHat.Wear`), scaled up to fill about 72% of the height. |
| `ad_ref_kitsune.png` | The Aurora Kitsune (Mythic) in its Aurora variant, three-quarter from the left, about 80% of the height. |
| `ad_ref_lineup.png` | One pet per rarity, small to big, all at their real in-game sizes (`CreatureConfig.PetSize`, one scale). Left to right: Puffin Pal (Common, 3.0 studs), Snowy Owlet (Uncommon, 3.45), Polar Bear Cub (Rare, 4.05), Mini Yeti (Epic, 5.1), Frost Wyrm (Legendary, 10.8), Glacier Titan (Mythic, 15). |

**The Kitsune's colours:** the Aurora variant cycles green, teal and purple every 6 s, so each capture catches a different blend. This one is mint green over violet legs. To get another blend, run the script again.

## Base odds (no luck)

These are worked out with the game's own rules: `RevealRules.ResultChance`, rounded by `VariantRules.OneIn`.

- **No luck:** they assume a player with no luck at all, so no Lucky Ice, potion, rank or Golden page bonus.
- **Creature and variant only:** the number is the creature's chance times its variant's chance. The reveal also multiplies in the title rolled with it (a Common title is about 1 in 42 more), so the "1 in X" a player sees on screen is higher than these.
- **Best layer:** the layer where the pet is commonest. Every layer from that one down is the same or rarer.

| Pet | Short | As the game writes it | Layer and block it assumes |
|---|---|---|---|
| Jingle Reindeer (Epic, holiday) | **1 in 32** | 1 in 32 (1 in 33 counting the Normal variant) | Any new block from **Ancient Ice (layer 3, level 21) down**, while Christmas is on. See the note below. |
| Aurora Kitsune, Aurora variant | **1 in 250M** | 1 in 250,000,000 | A normal block on **Frozen Core (layer 6, level 51+)**: the Kitsune is 1 in 26,100 there and the Aurora variant 1 in 10,000. On Primordial Ice (layer 5) it is 1 in 500M. |
| Puffin Pal (Common) | **1 in 6** | 1 in 6 | A normal block, Normal variant, on any layer: the same on all six. |
| Snowy Owlet (Uncommon) | **1 in 17** | 1 in 17 | A normal block on **Fresh Snow (layer 1, levels 1-10)**. It is 1 in 21 on every deeper layer. |
| Polar Bear Cub (Rare) | **1 in 65** | 1 in 65 | A normal block from **Blue Ice (layer 2, level 11) down**: the same on layers 2-6. |
| Mini Yeti (Epic) | **1 in 209** | 1 in 209 | A normal block on **Frozen Core (layer 6)**. |
| Frost Wyrm (Legendary) | **1 in 2.1K** | 1 in 2,090 | A normal block on **Frozen Core (layer 6)**. |
| Glacier Titan (Mythic) | **1 in 26K** | 1 in 26,100 | A normal block on **Frozen Core (layer 6)**. |

**The Reindeer's number:** "1 in 32" is its chance on any new block. While Christmas is on, a new block is a Present Block 1 time in 8 (`EventConfig.Christmas.PresentBlock.Chance`). Inside a Present Block, from layer 3, the Reindeer is 1 in 4 against the Gingerbread Penguin's 3 in 4 (weights 25 and 75). So:

- 1/8 x 1/4 = 1 in 32 per block;
- 1 in 4 for a player who already has a Present Block in front of them.

Above layer 3 a Present Block holds only the Gingerbread Penguin. Present Blocks take no luck.

**The other pets in each rarity:** every pet of the same rarity on the same layer has the same odds. Any other Common is 1 in 6, any other Epic on Frozen Core 1 in 209, the Blizzard Phoenix 1 in 2,090 and the normal Aurora Kitsune 1 in 26,100.

**The variant odds on their own:** Frosted 1 in 25, Crystal 1 in 500, Aurora 1 in 10,000, Prismatic 1 in 250,000, Celestial 1 in 10M, Eternal 1 in 1B, Absolute Zero 1 in 10T (`VariantConfig`).

## Notes

- **A Studio artifact, not a game bug:** a sparkle particle frozen with `TimeScale = 0` drew as a long thin wire through the Kitsune in Edit mode. So the script lets the particles run and captures right after their burst.
- **Joints:** the script also anchors the parts and drops their joints before each capture. That's only for a still picture; nothing in the game is changed.
- **Uncommon pick:** the Snowy Owlet was chosen over the Arctic Fox Kit. Both are 3.45 studs, but the low fox read smaller than the Common Puffin.
