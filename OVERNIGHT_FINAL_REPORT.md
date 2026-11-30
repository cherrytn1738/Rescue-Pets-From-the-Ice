# Overnight final run (2026-11-29)

Branch `overnight-final` (from `main` at bb57c7a), committed and pushed after each part, then **merged into `main` and pushed** (every spec passed: 28/28). The previous overnight-final report (2026-11-26) is in git history.

## Look at these first

1. `store-assets/launch/thumb_1_giants_at_the_ice.png`: the thumbnail I'd pick first (all four, and their phone previews, in `store-assets/launch/phone/phone_previews.png`).
2. `store-assets/visual-review/pets/giants_front.jpg`: the rebuilt giants in game, beside the avatar and a Snow Bunny; then `pets/face_<Id>.jpg` and `store-assets/creatures/<Id>/compare.png` (before above after).
3. `store-assets/visual-review/ice/tapping_layer5.jpg`, `ice/layer5_Mythic.jpg` and `rescue/Mythic.jpg`: the camera views that had the camera inside the Kitsune's tail, now with 7 giants equipped standing at your sides.
4. `store-assets/creatures/RosterSheet.png`: all 22 creatures, with the four new ones; their frozen silhouettes in `store-assets/visual-review/ice/frozen_<Id>.jpg`.
5. `store-assets/visual-review/book/page_Epic.jpg` (and `_844x390`, `_667x375`): five creatures on one row.
6. `store-assets/icons/LuckyIce.png`, `MythicBlock.png`, `MythicBlock3.png`: the new store icons (already on the Roblox items).
7. `store-assets/visual-review/world/plaza_snow_garden.jpg`: where the VIP lounge stood.

## Status

| Part | State |
|---|---|
| 1. Giant pets: camera and spacing | done (code); shots retaken with Parts 2-3 |
| 2. Giant pets: look | done: rebuilt, uploaded in place, templates rebuilt (save the place), new portraits |
| 3. Four new pets | done |
| 4. Store icons | done: re-rendered, sent to Roblox, swapped in |
| 5. Remove the VIP lounge | done (VIP text synced on Roblox) |
| 6. Thumbnails | done: 4 new, the old 5 removed |
| 7. Video helpers | done |
| 8. Final audit | done: 28/28 specs, gamepad 0 problems, no script errors, one phone fix |

## Calls I made

- **The Woolly Mammoth Calf vs the design doc.** The doc said "no dinosaurs or prehistoric beasts"; you asked for a Woolly Mammoth Calf by name, so I built it and added one line to the doc: the calf is the one exception, a baby snow animal rather than a fossil monster. Say if you'd rather swap it for something else (its saved id is `MammothCalf`).
- **Its saved id differs from its name** (`MammothCalf`, not `WoollyMammothCalf`), as you gave it. The doc's table of saved ids now lists it, so the spec still ties names to ids.
- **Book rewards unchanged.** The Rare page now takes 1.6 hours on average instead of 1.5, the Epic page 2.8 instead of 1.9 (about when the Legendary page completes, 2.9). The first rebirth doesn't change (no Rare or Epic page completes in the first run). The rewards still come in order of effort, so I didn't retune them; if you want the Epic page to feel worth its longer hunt, +12% would be the smallest change.
- **The giants' group follows your camera, not your facing** (Part 1). In normal play the camera looks at you, so the giants stand at your sides; when you turn the camera fully round they glide round you to stay at the sides. While you stand at your block they still turn with the camera (the alternative, staying put facing the block, let them block the view whenever you turned the camera).

## For you to do by hand

- **Save the place in Studio and back it up** (File > Save, then File > Save to File As... a dated `.rbxl`). `ServerStorage.PetTemplates` holds the four rebuilt giants and lives only in the place file; without it they fall back to their old part-built models.
- **Creator Hub:** check the three new store icons show on Lucky Ice, Mythic Block and Mythic Block x3 (and their gift products), and that the VIP pass reads "+20% crystals and a gold name tag."
- **Thumbnails:** upload your picks from `store-assets/launch/` (I'd lead with `thumb_1_giants_at_the_ice.png`).
- **Decide:** keep the Woolly Mammoth Calf (an exception to "no prehistoric beasts")? Retune the Epic page reward (+10% now; +12% if you want it to feel worth its longer hunt)? *(Settled in the follow-up: prehistoric creatures are allowed, so the Mammoth Calf is no exception; the Epic page gives +12%; the Kitsune was rebuilt snow-white.)*
- **Look at in game:** the Aurora Kitsune's white and its long legs; the giants gliding round you when you swing the camera fully round (they keep to your sides); the Video section's camera moves while recording.

## Log

### Part 1: giant pets, camera and spacing

**The cause.** Pets followed in an arc *behind* their owner, which is exactly where the camera sits. A 10-studs-tall giant behind you put its tail bricks round the camera (ice/layer5_Mythic) or filled the screen (rescue/Mythic). The spacing used each pet's width times 0.42, so a wide Wyrm and a Titan could overlap (pets/giants).

**What changed.**
- **Where the giants go:** Legendary and Mythic pets now follow off to the sides and slightly ahead (75 degrees from straight ahead first, then 90, 60, 105, 45, 120, 135), never closer than their own size plus 1.5 studs to the camera's line to you or to your ice block. Smaller pets keep their arc behind.
- **Your own pets turn with your camera**, so the giants stay at the sides of what you see however you turn it (the group only turns once the camera is 30 degrees off, then smoothly at 120 degrees a second). Other players' pets turn with their owner, or towards their own ice block while they're at it.
- **The group moves as one:** it trails its owner a little and turns rigidly, so two pets never cross each other.
- **Real footprints:** each pet is a circle round its pivot that holds every part at any turn (wings and tails included, plus 4% for flapping). No two circles overlap. Measured reach: Kitsune 6.9 studs, Titan 7.5, Wyrm 9.9, Phoenix 7.3 (before Part 2's rebuild).
- **A stable layout:** a pet keeps its spot until something takes it (an ice block coming near), then moves to the nearest free spot; one pet at a time may glide to a free spot nearer you on its own side when nothing is in the way. The layout ignores zoom, so zooming never moves a pet.
- **Fading (new `PetFade`, every frame, tested against each part's box):** any part of a pet within 4 studs of the camera hides the whole pet; a pet across the camera's line to your head, your middle, your ice block's middle or its top, or behind an open window, fades to 75% see-through (fast to fade, gentle to come back). The same module runs for the rescued creature (it now runs to your side, not onto you) and the creature frozen in your block (the near-camera rule only).
- **New check tool:** `tools/studio/pet_layout_check.luau` (camera orbit at 16 angles and 3 zooms plus a fast full turn; walks round the block with a fixed or a following camera).

**Results with 7 giants equipped (2 Kitsunes, 2 Titans, 2 Wyrms, a Phoenix), standing at the plot:**

| Test | Samples | Problems |
|---|---|---|
| Camera orbit, 16 angles x 3 zooms (first person, 12.5, 30 studs) + a fast full turn, mid-move | 69 | 0 |
| Walking round the block, 16 sides, camera turn fixed | 163 | 0 |
| Walking round the block, camera behind | 163 | 1 (a Phoenix one frame late to hide) |
| Rescue of a Mythic: frames with the creature near the camera | 181 | 0 |

The first versions of the test found many overlaps: pets gliding across the owner while the formation re-laid itself out, the "at the block" mode flickering because the tapping spot sat right on its threshold, and zoom moving pets. All three are fixed above.

### Part 2: giant pets, the look

Rebuilt all four with the same pipeline (`tools/pets/mythic/`, the voxel skill's brick style), uploaded in place as group 921449746 (same ModelIds, all 8 FBX approved), `write_pet_templates.py`, then `build_pet_templates.luau` in Studio: every template placed within 0.000 studs. **The templates live in the place file: save the place.**

| Creature | Triangles, normal (before) | Far | What changed |
|---|---|---|---|
| Frost Wyrm | 13,752 (13.2k) | 3,410 | Rears upright: raised chest and neck, the head held high; a bulkier chest of layered gold plates; a flat-faced skull with big glowing eyes in dark sockets, gold brows, horns and teeth; clawed arms held in front, heavy hind legs, thicker raised wings, glowing spine crystals. |
| Blizzard Phoenix | 8,152 (7.4k) | 1,864 | A full round body with real depth from the side, a scalloped white breast with a glowing flame emblem; a bigger head with large glowing eyes, a gold beak and a tall five-plume crest; thicker wing feathers; a bolder tail of seven thick plumes. |
| Aurora Kitsune | 10,480 (10.6k) | 2,360 | White fur instead of grey, much longer legs, aurora markings (a back band, cheek marks, leg rings, the lowest glowing), big glowing eyes and a glowing crest; the nine tails rise from the rump, arch up and back and splay so each ends on its own glowing white tip, each in its own band of aurora colours. |
| Glacier Titan | 14,624 (15.5k) | 3,434 | No longer three pillars: a broad barrel chest with the glowing core and glowing cracks, a blocky head above the shoulders with slanted glowing eyes in dark sockets, an angry brow and an open roaring mouth with white fangs on a heavy jaw; arms clearly thinner than the body with knuckled fists; glowing crystal points on the shoulders and crown. |

All four: darker undersides on every overhang (`mythiclib.finish(under=)`), more glowing points. Together 47.0k triangles against 46.7k before (the Wyrm and Phoenix a little over their old counts, the Titan and Kitsune under); the biggest single mesh is 4.4k. No bones were added or renamed, so `PetMotion` is unchanged.

**Pictures** (old against new: `store-assets/creatures/<Id>/compare.png`, the old sheet and views in `before/`):
- five views: `store-assets/creatures/<Id>/sheet.png`; Blender face close-up: `face.png`
- in game, beside the avatar and a Snow Bunny: `store-assets/visual-review/pets/giants_front.jpg`
- in-game face close-ups: `store-assets/visual-review/pets/face_<Id>.jpg` (each giant built standing still in the plaza)
- new portraits (Pets window, Book, rescue banner), uploaded as new group images and swapped into `UITheme`: Wyrm 103526085013586, Phoenix 122997637342935, Kitsune 93096058801402, Titan 101741029818041 (pending moderation when uploaded; checked again in Part 8).

**To look at by eye:** the Kitsune's legs are long and thin, and its tails read as a fan from straight behind; judge whether it now feels white enough in game (`giants_front.jpg`, right).

### Part 3: four new pets

| Pet | Rarity | First layer | Build (studs, boxes) | Signature |
|---|---|---|---|---|
| Narwhal Calf (`NarwhalCalf`) | Rare | Blue Ice (2) | 1.8 x 2.3 x 3.0, 93 boxes | a seven-band spiral ice horn, speckled back, floats with a swim wave |
| Snow Leopard Cub (`SnowLeopardCub`) | Rare | Ancient Ice (3) | 2.2 x 1.6 x 3.0, 129 boxes | rosettes, aqua eyes, a huge tail curling over like a "?" |
| Woolly Mammoth Calf (`MammothCalf`) | Epic | Ancient Ice (3) | 2.7 x 1.9 x 3.0, 114 boxes | shaggy ginger coat, curled trunk, two icy tusks, a glowing snowflake on its forehead |
| Frost Griffin (`FrostGriffin`) | Epic | Crystal Ice (4) | 2.5 x 2.7 x 3.0, 138 boxes | a snowy-owl front with big golden owl eyes, a lion-cub back with a tufted tail, raised wings ending in glowing ice crystals |

Built with `tools/pets/build_pet.py` (the voxel skill's box rig, Idle, Hop and Cheer clips), 4-7 review rounds each against the best existing Rare and Epic pets. The game scales them to their rarity's size (Rare 4.05 studs, Epic 5.1). Golden versions come from the same model.

**Added everywhere a creature shows:** `CreatureConfig` (22 creatures; the Book's Rare and Epic pages 5 each, Golden 22), the frozen silhouette (automatic), the Book, the Pets window, the "Added to the Book" card and the rescue banner (portraits rendered and uploaded as group images: Narwhal 82749618085157, Leopard 86545607158128, Mammoth 102226424675487, Griffin 80810444317747), the roster sheet (`store-assets/creatures/RosterSheet.png`, now all 22, the giants from their portraits). `docs/GAME_DESIGN.md` (roster, pool line, Book table, counts), `AGENTS.md`, the specs (27/27 pass, 8,375 checks).

**Chances:** each layer's rarity chances are unchanged; a block rolls its rarity, then one of that rarity's creatures found in that layer, each equally likely, so the new pets share their rarity's chance. The doc's pool line now says so.

**The Book:** a page of five didn't fit one row (the fifth wrapped to a second row that needed scrolling). The cards now narrow to fit five on a row when the window allows (`BookWindow`: 150-200 wide). Checked on PC and both phone sizes: `store-assets/visual-review/book/page_Rare*.jpg`, `page_Epic*.jpg` (on phones the cards' name lines sit below the fold and scroll, as on every page before).

**Economy (python tools/economy_sim.py, which now also reports when each Book page completes; full output `docs/economy_sim_2026-11-29.txt`):**

| Page | Before (3 creatures) | After (5 creatures) |
|---|---|---|
| Rare | 1.5 h (runs 3-4) | 1.6 h (run 4) |
| Epic | 1.9 h (runs 2-5) | 2.8 h (runs 5-7) |
| First rebirth | 34-43 min | unchanged |

**Pictures:** sheets `store-assets/creatures/<Id>/sheet.png`; beside the avatar `store-assets/visual-review/pets/with_avatar_<Id>.jpg` and the close-ups `pets/<Id>.jpg`; frozen in their first layer's ice `store-assets/visual-review/ice/frozen_<Id>.jpg`.

**Also in this part (Part 1 follow-up):** in the scripted rescue and shatter shots (a camera looking at the block, not at you), a Titan stood in the foreground: the group turned with where the camera *looks*. It now turns with the direction from the camera to you, which is the same in normal play and right for any camera. Your own small pets also keep just clear of the camera's line to you (a V behind you), so a camera in front of you never has a pet between you. Rechecked: orbit 2 brief overlaps during a full 360 degree turn in one second, walks 0. All the ice, rescue, pets and book shots retaken (with 7 giants for the key ice and rescue views) and looked at: no camera inside a pet, no pet over the block or the avatar.

### Part 4: store icons

Re-rendered with the new giants (`python tools/icons/compose_icons.py --render LuckyIce MythicBlock MythicBlock3`): Lucky Ice now shows the Frost Wyrm (wings spread, its eyes glowing through the ice), Mythic Block the Glacier Titan, Mythic Block x3 the Kitsune, Phoenix and Titan. They still read at 64 px (`store-assets/icons/contact_sheet.png`).

- **On Roblox:** Open Cloud can replace an existing item's icon (PATCH with the `imageFile` form field), so `tools/create_products.py` now has `--icons KEY ...` (it sends `store-assets/icons/<Key>.png` to the item and its gift twin). Dry run first, then the real run: all six accepted (Lucky Ice and its gift, Mythic Block and its gift, Mythic Block x3 and its gift); reading them back shows new icon images, updated 2026-11-29. Roblox moderates the new icons on its side: **check on the Creator Hub that they show (not "pending" or rejected).**
- **In the game's shop:** the same three pictures uploaded as group images and swapped into `UITheme.ShopIcons`: Lucky Ice 88816695781186, Mythic Block 100064408369280, Mythic Block x3 98314914262610 (pending moderation when uploaded; checked in Part 8).

### Part 5: the VIP lounge removed

- **Gone:** the lounge's floor, gold fence, sign and door (all built at start by `PlazaService`; nothing of it was saved in the place: a search of the whole place finds no "VIP" or "lounge" object), the door script `VipLounge.client`, the `Lounge` flag on the VIP pass, the lounge text everywhere (`MonetizationConfig` description, `RobuxPerks`, `docs/GAME_DESIGN.md` (map, pass table, notes), `docs/ROBUX_PRODUCTS.md`, `docs/LAUNCH_CHECKLIST.md`, `docs/VISUAL_PASS_GUIDE.md`, `AGENTS.md`, the Monetization spec).
- **VIP keeps** +20% crystals and the gold name tag; its shop card and INFO now say "+20% crystals and a gold name tag."
- **On Roblox:** `create_products.py --dry-run` showed exactly one change (the VIP pass's description), then the real run updated it and read it back: "+20% crystals and a gold name tag." The gift product's text was already right.
- **The spot:** a snow garden: three snowy pines (the world's own scenery pines, scaled to 11-21 studs), four snow drifts and three ice-crystal clusters; nothing collides but the pines. Shot: `store-assets/visual-review/world/plaza_snow_garden.jpg` (the visual review's lounge shot became this one).
- Specs 27/27.
- Nothing to save for this part (the plaza is built at start), but save the place anyway for Parts 2 and 3.

### Part 7: video helpers

A **Video** section in the F2 debug menu (Studio only; every action refuses outside Studio):

| Button | What it does |
|---|---|
| Hide or show the whole HUD | every game screen and Roblox's own (chat, player list) hide, and stay hidden as banners or toasts appear; the DEBUG button hides too, but F2 still opens the menu |
| Spawn an Ice Comet now | as the Ice Comet's own debug button |
| Put a Legendary or Mythic block on the plot | one of that rarity's creatures at random, on a new block now |
| Equip all four giants | the Wyrm, Phoenix, Kitsune and Titan (added if you don't own them, without a Book moment), with the two pet-slot passes for the session if your slots are short |
| Start a rescue at the plot's block | breaks it now |
| Day-night look | pink dusk, day or night, for everyone |
| A smooth camera move | a slow orbit round your plot (24 s), a push-in on your ice block (8 s), a fly-over of the plaza (14 s), or any length you type; it eases in and out and holds its last frame until Stop |

**Everything resets when you leave Play.** The first Video action that changes your save (the giants, a block, a rescue) keeps a copy of its gameplay (crystals, pets, equipped, the Book, the block, the level...), and a new `PlayerData.BeforeClose` hook puts it back right before the final save (Robux receipts and gift bookkeeping are never undone). Tested live on the Studio store: a Video rescue took the save to level 47; after Stop and a new Play it was back at 46 with one pet equipped as before. The HUD, the camera, the look and the session passes never outlive a Play anyway.

Specs: `tests/Video.spec.luau` (the camera paths: smooth, above the ground, never on their target, the orbit closes; VideoService: the giants, the blocks, the copy and the put-back, the HUD and camera events; 1,943 checks), the Video actions in `tests/Debug.spec.luau`, and `BeforeClose` in `tests/PlayerData.spec.luau`.

### Part 6: thumbnails

Four new 1920x1080 thumbnails from real gameplay in `store-assets/launch/` (the five old ones, with the old HUD and the Golden Glacier, are removed; they're in git history). Nothing on screen but the game: no HUD, no name tags or station plates, no prices or claims; the only text is the rescue's own banner in #4 and the world's own signs. A phone-size preview of each is in `store-assets/launch/phone/` (`phone_previews.png` shows all four at about the size a game tile has on a phone).

| Pick | File | What it shows | Why |
|---|---|---|---|
| **1st** | `thumb_1_giants_at_the_ice.png` | A player tapping a glowing Mythic block (the Aurora Kitsune's silhouette inside) with the Glacier Titan and the Frost Wyrm at their sides, pink dusk | The game's promise in one picture: giant pets and the creature in the ice. It reads best small: two big glowing faces and a bright block on a warm sky. |
| 2nd | `thumb_2_busy_plot.png` | A maxed plot by day: the stations around a Legendary block, the giants and the new pets, the player | Bright and busy, shows the progression (buildings, a Legendary block, a pet squad); good second slide. |
| 3rd | `thumb_3_ice_comet.png` | Three players running to the Ice Comet in its crater, their pets with them, pink dusk | The social event; taken in a real 3-player test (each player a Studio test client). The players are small at phone size. |
| 4th | `thumb_4_rescue_moment.png` | The Glacier Titan bursting out of bright Crystal Ice shards with its rescue banner | The payoff moment, but the banner's text is unreadable at phone size, so it's the weakest small. |

Retake them any time with `python tools/visual_review.py thumbnails` (solo Play; the comet one is a solo version there, `thumbnails/ice_comet`). The three-player comet picture was made by hand with a 3-player test: the comet spawned from the Video section, each test client placed and started on one server signal, captured from Player1's window.

**For you:** upload your picks on the Creator Hub (Places > Start place > Thumbnails).

### Part 8: final audit

| Check | Result |
|---|---|
| Every spec (`python tools/run_specs.py`) | **28/28 pass, 10,358 checks** (new: `Video`; more checks in `Debug`, `PlayerData`, `Pets`, `CreatureConfig`, `Monetization`) |
| Gamepad (`tools/gamepad_audit.py`), 1920x1080 and 1366x768 | **0 screens with problems** at both: HUD, Build, Upgrades, Pets, Book, Rebirth, Shop, Codes, Settings, Welcome Back, Debug (97 controls, with the Video section) and Admin; B closes each |
| Output, solo Play | no script errors or warnings from the game |
| Output, 2-player test (server and both clients, both players with the four giants, tapping, a rescue each) | no script errors or warnings from the game |
| Asset ids (`tools/check_asset_ids.py`) | 304 ids: 303 group-owned and approved, 1 public library image; 0 problems |
| Tonight's uploads | 8 giant FBX, 8 portraits, 3 shop icons: all approved |
| Every window at 844x390 and 667x375 (`python tools/visual_review.py ui`, 127 pictures) | all fit, **after one fix:** Settings laid its rows out at fixed heights, so when the screen's top bar is taller (87 px in Studio's simulator tonight) its three buttons were cut off at 667x375. Its rows now close up to fit the height the window gets (`SettingsWindow`), checked again. |

The only line in Output is Studio's own "ContentId rbxassetid://203785492 ... Asset type does not match", already noted on 2026-11-26: nothing in the place or the code uses that id.

**Studio is left:** in Edit, the device simulator on PS5 with Fit to Window, every test switch cleared (Workspace has no attributes), nothing from testing in the Workspace (Camera, Terrain, SpawnLocation, Scenery), `ServerStorage.PetTemplates` with the four rebuilt giants, ProximityPromptService on. The temporary "keep the display awake" process I ran for the screenshots is stopped.

**Still left before launch** (`docs/LAUNCH_CHECKLIST.md` has every step):
1. Save the place and keep a backup copy.
2. Music: pick two licensed loops and paste their ids into `AudioConfig.Music` (empty: nothing plays).
3. On the Creator Hub: the icon and thumbnails, the description with the launch code, the maturity questionnaire, the devices and genre, server size 8.
4. Publish to Roblox (Rojo connected), then make the game public.
5. In a live server: buy a pass and a product once, rejoin, and watch the Developer Console for errors.
6. Join on a real phone: a full server's 56 pets (giants included) for frame rate, and the HUD, a window and tapping by touch.
7. Polish noticed tonight, not blocking: the "Layer N" banner can draw over an open window (seen once over the Book); the rescue banner already waits for windows, the layer banner doesn't.
