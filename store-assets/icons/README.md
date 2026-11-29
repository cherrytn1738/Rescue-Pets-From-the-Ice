# Icon drafts

The Robux item icons, 512x512 PNG; `tools/create_products.py` sent each one to Roblox as its pass or product icon (and its gift twin's). The same files are also uploaded as group 921449746 images for the in-game shop cards (`upload_manifest.json`, ids in `UITheme.ShopIcons`): the copies Roblox made for the products belong to the uploading account, not the group. Made by `tools/icons/render_icons.py` (headless Blender:
the game's own creature models, the ice pick tiers, a simple ice block and crystal) and `tools/icons/compose_icons.py`
(Pillow: background, glow, outline, sparkles, text). Regenerate with `python tools/icons/compose_icons.py --render`.
`contact_sheet.png` shows them all, each with a 64 px copy to judge how it reads small. Game pass icons show as
circles on the Roblox site, so the badges stay inside the circle.

| File | Item | What it shows |
|---|---|---|
| `DoubleCrystals.png` | 2x Crystals (pass) | A heap of cyan crystals with a tall one on top and more flying out, "2X", blue background |
| `AutoPick.png` | Auto Pick (pass) | The gold ice pick striking a cracked ice block, chips and crystals flying, swing trails, "AUTO", teal background |
| `VIP.png` | VIP (pass) | Snow Bunny cheering with a gold crown and gold glow, gold "VIP", purple background |
| `ExtraPetSlot.png` | Extra Pet Slot (pass) | Arctic Fox Kit on a glowing slot ring, "+1", sky-blue background |
| `PetSquad.png` | Pet Squad (pass) | Polar Bear Cub in front of Penguin Chick and Puffin Pal, "+2", orange-pink background |
| `LuckyIce.png` | Lucky Ice (pass) | An ice block with a gold-glowing Frost Wyrm silhouette inside (its glowing eyes showing), gold sparkles, "LUCK x2", green-gold background |
| `CrystalPouch.png` | 10 minutes of income (product) | A small crystal pile, "10 MIN", teal background |
| `CrystalSack.png` | 1 hour of income (product) | A medium crystal pile, "1 HOUR", blue background |
| `CrystalChest.png` | 6 hours of income (product) | A big crystal heap with crystals flying off, "6 HOURS", orange background |
| `GiantCrystalChest.png` | 24 hours of income (product) | The biggest crystal heap, more crystals flying off, gold "24 HOURS", raspberry background |
| `ShatterNow.png` | Shatter Now (product) | Mini Yeti bursting out of a broken ice block, shards flying, the gold pick striking, "SHATTER!", red-orange background |
| `ServerFrostRush.png` | Server Frost Rush (product) | Penguin Chick, Ice Wolf Pup and Seal Pup with snowflakes and a frost swirl, "x2" and "SERVER", electric-blue background |
| `MythicBlock3.png` | Mythic Block x3 (product) | Three rainbow-glowing ice blocks with Aurora Kitsune, Blizzard Phoenix and Glacier Titan silhouettes, "x3", dark purple background |
| `DoubleWelcomeBack.png` | Double Welcome Back (product, no gift twin) | An ice-blue alarm clock behind a big pile of cyan crystals, a big gold "x2", gold-to-purple background with rays and sparkles |
| `MythicBlock.png` | Mythic Block (product) | An ice block with a rainbow glow and the dark Glacier Titan silhouette inside, rainbow halo, "?", dark purple background |
| `../launch/icon_concept_1.png` | Game icon concept 1 | Snow Bunny bursting out of a cracked ice block, jagged ice, shards and crystals flying; no text |
| `../launch/icon_concept_2.png` | Game icon concept 2 | Close-up: Polar Bear Cub peeking out of a glowing rainbow ice block; no text |
| `../launch/icon_concept_3.png` | Game icon concept 3 | Penguin Chick, Snow Bunny and Arctic Fox Kit in front of a big ice block with a gold-glowing silhouette and the gold pick stuck in it; no text |
