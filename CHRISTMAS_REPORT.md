# Christmas event report

Branch `christmas`. Updated after every step.

## Look at these first

1. `store-assets/launch/thumb_xmas_1_tree_and_giants.png`: the festive thumbnail I'd lead with (the tree, the Titan and the Wyrm in Santa hats, the holiday pets).
2. `store-assets/visual-review/christmas/plaza_night.jpg` and `plot_pinkdusk.jpg`: the decorations at night and at dusk (all six looks are in that folder: `plaza_day/pinkdusk/night`, `plot_day/pinkdusk/night`).
3. `store-assets/launch/icon_concept_1_christmas.png`: the festive game icon.
4. `store-assets/visual-review/christmas/present_block.jpg` and `present_burst.jpg`: a Present Block and its burst.
5. `store-assets/visual-review/christmas/santa_hats.jpg`: the hats on the giants and the holiday pets.
6. `store-assets/visual-review/christmas/advent.jpg`, `settings.jpg`, `book_holiday.jpg` (and their `_844x390` / `_667x375` phone versions), `plaza_phone_844x390.jpg`.
7. `store-assets/creatures/GingerbreadPenguin/sheet.png` and `store-assets/creatures/JingleReindeer/sheet.png`: the two new pets.
8. `store-assets/launch/thumb_xmas_2_present_block.png` and `thumb_xmas_3_plot_night.png`: the other two festive thumbnails.

## Status

| Part | State |
|---|---|
| 0. The event switch (EventConfig, admin command, debug action) | done (spec `tests/Event.spec.luau`) |
| 1. Decorations | done: 14 models (`tools/blender/christmas_decor.py`), uploaded (approved), templates built; shots below |
| 2. Holiday pets | done: both pets built (voxel skill), portraits uploaded (approved), Holiday tab, candy-cane skin |
| 3. Present Blocks | done: wrap with the real bow and tag, burst and sounds tested in Play |
| 4. Santa hats | done: checked on all 24 pets (`tools/studio/hat_check.luau`); the Kitsune's raised and widened |
| 5. Advent calendar | done (window, server, spec); tested in Play |
| 6. Music and sound | done: two carol arrangements and two sounds, uploaded as the group (approved), wired in |
| 7. Store page and launch extras | done: MERRYXMAS, festive icon, three festive thumbnails, title and description below |
| 8. Off check and audit | to do |

## Calls I made while you were away

- **Event dates:** on from 00:00 UTC on 1 December through the end of 6 January (`EventConfig.Christmas`: Start "2026-12-01", End "2027-01-06", like a code's Expires date).
- **The admin switch** is saved in a small live-ops DataStore (`IcePets_LiveOps`, key `EventOverrides`) and sent over MessagingService, so servers started later follow it too (every server re-reads it every 5 minutes as a backup). States: On, Off, Calendar (back to the dates). In Studio it never touches the store (this server only), like AnnounceAll.
- **Present Block at the event's end:** a Present Block still on the mound is unwrapped: same HP left, a normal creature of its layer.
- **First-run guarantee:** a Present Block never replaces the first run's guaranteed Rare, and a Gingerbread Penguin (Rare) doesn't count as that Rare.
- **Odds screen:** the only odds screen in the game is the shop's INFO (Robux items). Present Blocks aren't sold, so their chances are on the Book's new Holiday tab (1 in 8; each creature's share) and in the design doc.
- **Holiday tab after the event:** stays visible for anyone who rescued a holiday creature (it's their collection); hidden for everyone else.
- **Candy-cane vs golden skin:** with both earned, the golden one shows (it's the harder one).
- **Santa hats switch:** what *you* see, on every pet (like reduced effects), not what your pets wear for others.
- **Advent minimum:** a crystal door pays at least 100 crystals (a brand-new player's income is tiny), like the daily chest's minimum.
- **Advent Comet Power** lasts while you stay in the server (like a comet's), stacking onto any running.

## Store page text to paste (Part 7)

**Title** (Creator Hub > the game > Basic Info; 39 characters; put the normal title back after 6 January):

```
[🎄 Christmas] Rescue Pets From the Ice
```

**Description** (festive version; nothing in it is a claim or a price):

```
🎄 CHRISTMAS EVENT until 6 January!
🎁 Break Present Blocks to rescue the new Gingerbread Penguin and Jingle Reindeer.
📅 Open a door of the advent calendar every day: a Golden Gingerbread Penguin waits behind door 25!
🎅 Every pet wears a Santa hat, and the plaza has a giant Christmas tree.

❄️ Tap the ice, build machines that break it for you, and rescue the frozen pets inside. Dig deeper for rarer creatures, fill your Creature Book and rebirth for Frost Cores.

🎟️ Codes: ICELAUNCH and MERRYXMAS (during Christmas)
⭐ Join the group for +10% crystals!
```

**After the event** (7 January): the normal title, description, icon (`store-assets/launch/icon_concept_1.png`) and thumbnails (`thumb_1`-`thumb_4`) go back; the game itself takes everything down on its own.

## What you must do by hand

- Save the place in Studio, then back it up (File > Save to File As...): the Christmas templates live only in the place file.

## Log

- Part 0 (switch) and the code for Parts 3-5: EventConfig/EventRules, EventService (clock + admin/debug override), DecorService (places the decorations once the templates exist), Present Blocks in IceBlockService (+ IceBlockLook wrap and burst), AdventService + AdventWindow, SantaHat (+ PetFollow, RescueMoment), the Book's Holiday tab, the candy-cane tool skin (PickService), MERRYXMAS (event-only codes), event music switching (MusicPlayer), the Santa hats setting, ChristmasLights.client (bulbs dimmer by day). Save: `CurrentBlock.Present`, `Advent { Year, Opened }`, `Settings.SantaHats` (checks in `tests/PlayerData.spec.luau`). Specs: 28/29 pass; SoundRules waits for the sleigh-bell and present sounds to be uploaded.
- Part 2: GingerbreadPenguin (Rare, 87 boxes) and JingleReindeer (Epic, 109 boxes; fairy-light bulbs glow, dimmer by day) built with `tools/pets/build_pet.py` (sheets: `store-assets/creatures/GingerbreadPenguin/sheet.png`, `store-assets/creatures/JingleReindeer/sheet.png`). Portraits `Creature_GingerbreadPenguin` (123272342576730) and `Creature_JingleReindeer` (140109717034813) uploaded as the group (approved on re-check).
- Part 4: hats checked on every pet in Play (`tools/studio/hat_check.luau`, run in the client): they sit on the heads and follow them; the giants use per-creature fits (`SantaHat` HAT_FIT).
- Part 6: `tools/make_music.py` synthesises two original instrumental arrangements (no samples, no vocals): **"Jingle Bells"** (James Lord Pierpont, **1857**) for the plaza (95 s loop, 126 bpm, bells, piano, pizzicato, sleigh-bell shaker) and **"O Christmas Tree"** (O Tannenbaum, traditional German melody, Ernst Anschütz's version of **1824**) for the plots (86 s loop, 3/4, music box and felt piano). Loops checked sample-exact at the seam. Uploaded as group audio: ChristmasPlaza 83249994207617, ChristmasPlot 139543942528193; sounds SleighBells 87117245417727 and PresentOpen 78347573352981 (all approved on re-check; Roblox didn't refuse any). In `AudioConfig.EventMusic.Christmas` and `AudioConfig.Sfx`, the carol and year beside each id. The normal `AudioConfig.Music` ids stay empty.
- Part 1: 14 decoration models in the buildings' toy style (`store-assets/christmas/render/contact_sheet.png`): the giant tree (24.5 x 53.7 studs, 18.4k triangles: needles, snow, baubles, a gold garland, warm and red bulbs, a glowing star, presents round its foot), candy canes, three present stacks, a decorated pine, ribbons fitted to the leaderboard board, codes kiosk and daily chest, the gate's lights, wreaths and bow, and string lights for the long and short walls; plus the Present Block's bow and tag. Uploaded as the group (all approved at upload; ids in `MapConfig.ChristmasModels`), built into `ServerStorage.ChristmasTemplates` (`build_templates.luau` ONLY = "Christmas"). The palette has no deep green (it's full), so the needles and wreaths are coloured a pine green by name in the template builder.
- Part 3: the Present Block shows two red ribbon bands (the one down the front runs off-centre so the creature stays visible), the big bow on the snow cap and the gift tag; breaking it flings ribbon pieces and gold sparkles with the shards, plus the present pop and sleigh bells.
- Part 7 (so far): the festive game icon `store-assets/launch/icon_concept_1_christmas.png` (concept 1's bunny in a voxel Santa hat, fairy lights across the block, falling snow on a festive red). The ADVENT button's icon (79480266559994, approved).
- Performance (`tools/studio/christmas_perf.luau`, solo Play, pink dusk, desktop; shadows and UI left out; frame time is capped at 60 fps by vsync, so the render times show the real cost):

| View | Triangles off → on | Draw calls off → on | Render CPU ms off → on | Render GPU ms off → on |
|---|---|---|---|---|
| Plaza from its rim (the whole plaza and the lit gates) | 218.7k → 320.1k (+101k) | 226 → 275 (+49) | 5.98 → 6.12 | 1.52 → 1.63 |
| The tree up close | 136.9k → 165.1k (+28k) | 175 → 198 (+23) | 5.20 → 5.58 | 1.50 → 1.54 |
| A plot's gate | 113.2k → 137.3k (+24k) | 213 → 232 (+19) | 5.22 → 5.43 | 1.87 → 1.89 |
| Inside a plot | 69.7k → 81.7k (+12k) | 167 → 175 (+8) | 4.99 → 5.31 | 1.82 → 1.83 |

  The decorations are 493 instances in all (two PointLights; everything else Neon). Every view stays far under Roblox's rough guide for 60 fps on most devices (about 800k triangles and 600 draw calls). MeshParts use RenderFidelity Automatic, so far plots' lights drop detail on phones; each plot's decorations stream in and out with distance (Atomic models).
- Part 7: three festive 1920x1080 thumbnails from real gameplay with the event on (`store-assets/launch/thumb_xmas_1_tree_and_giants.png`, `thumb_xmas_2_present_block.png`, `thumb_xmas_3_plot_night.png`; retake with `python tools/visual_review.py --only thumbnails/xmas_tree_and_giants` etc.): no HUD, no prices, no claims; the only text is the world's own signs. The normal icon and thumbnails stay for after the event. Fixed the review tool's phone shots, which tilted up at the sky (a sign slip in its camera hold).
- Part 8, off check (`tools/studio/christmas_off_check.luau`, solo Play): **19/19 ok**. Off: `ChristmasOn` false, `Workspace.Christmas` gone, the spawn back in the middle, no ADVENT button, no hats, the Present Block unwrapped, the holiday pets and the candy-cane skin kept, MERRYXMAS refused ("That code only works during its event."), the Christmas music stopped, no Santa hats switch in Settings. On again: decorations, hats and the ADVENT button back.
- Part 8, gamepad (`tools/gamepad_audit.py`, now with the ADVENT window and the event on): **0 screens with problems** at 1920x1080 (all 13: HUD, Build, Upgrades, Pets, Book, Rebirth, Shop, Codes, Advent, Settings, Welcome Back, Debug, Admin) and at 1366x768 (HUD, Advent, Settings, Book).
- Part 8, phones: the ADVENT, Settings and Book windows at 844x390 and 667x375 (`store-assets/visual-review/christmas/*_844x390.jpg`, `*_667x375.jpg`): everything fits; the calendar's 25 doors scroll (two rows show at a time on a small phone).
- Part 8, specs: **29/29 pass, 10,727 checks** (new: `Event`, 307 checks; more in `PlayerData`, `Codes`, `Analytics`, `Monetization`).
