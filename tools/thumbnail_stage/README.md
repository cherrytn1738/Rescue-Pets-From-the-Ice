# Thumbnail Stage

A separate Studio place for setting up store thumbnails by hand. Everything you need sits ready on a props shelf, and a small plugin handles the fiddly parts. The stage is a local file only: it is never published, it never touches the game place or any DataStore, and nothing is uploaded.

- **Place:** `Documents\RobloxProjects\ThumbnailStage\ThumbnailStage.rbxl` (not in Git)
- **Plugin:** `%LOCALAPPDATA%\Roblox\Plugins\ThumbnailStage.rbxmx` (local plugin)
- **Guide picture:** `store-assets/visual-review/thumbnail-stage/STAGE_GUIDE.png`

## Open the stage

1. In Studio: **File > Open from File...** and choose `Documents\RobloxProjects\ThumbnailStage\ThumbnailStage.rbxl`. (It can stay open beside the game place.)
2. In the **Plugins** tab, the **Thumbnail Stage** toolbar has three buttons:
   - **Panel** opens the button panel.
   - **Frame Guide** turns the 16:9 overlay on and off.
   - **Reset Scene** puts every prop back on the shelf.

   The plugin only works in the stage. In any other place its buttons are greyed out.
3. The **open set** is at the middle of the map: flat snow, with hills, pines and mountains behind it (looking +Z). The **props shelf** is off to one side, behind the camera. Its rows run left to right with a yellow sign at the start of each:

   | Row | What's in it |
   |---|---|
   | AVATARS | Two bacon-hair avatars with Santa hats: one holding the Iron Pick, one empty-handed |
   | PETS | Every pet in its overworld model and Normal look, one row per rarity (Common to Mythic), then Holiday |
   | ICE | Three rows: real look, clear and mid-shatter. Each has the six layers, the Mythic Block and the Present Block |
   | TOOLS | Tool1 to Tool20 |
   | SCENERY | Backdrop, Plaza & Plot, Crystals and Christmas |

   The Backdrop row has pines, mountains, snow hills and a sky panel.

   A freshly built stage opens on the **example scene** (`store-assets/visual-review/thumbnail-stage/example_scene.png`): the Iron Pick avatar with the pick on his shoulder, standing on the shelf's snow drift close to the camera and looking back over his shoulder at it, and the Glacier Titan in clear ice behind him to the left, seen from a little above so the block's top shows, in Bright day. **Reset Scene** puts all three back on the shelf. Its numbers (camera, Titan, drift, avatar) are in `StageKit.Example`.

   Why the drift: the camera has to be above a block's top to see its top face. From that height, an avatar standing on flat snow near the camera is seen steeply from above and drops out of the bottom of the frame. On the drift his head comes up to about the camera's height. Use the same trick for your own scenes with a big block and a close avatar.

**Never connect Rojo in the stage's window.** While the game's `rojo serve` is running, Rojo pops up in the stage with "Project 'RescuePetsFromTheIce' is serving... Would you like to connect?": press **Dismiss**, never Connect. Connecting would sync the game's scripts into the stage and replace its ReplicatedStorage. The stage puts its own templates back by itself, and the panel warns you if the game's scripts arrived. To clean it up, close the stage without saving and rebuild.

## Move, rotate and scale

- **Move:** click a prop in the viewport to select it, then drag it. You can also use the Move tool (**Ctrl+2**).
- **Rotate:** Rotate tool (**Ctrl+3**).
- **Scale:** Scale tool (**Ctrl+4**). Hold **Shift** to keep the proportions.
- **Copy:** **Ctrl+D** duplicates the selected prop. **Reset Scene** removes the copies again.
- **Camera:** right-drag to look around, WASD to fly, **F** to focus on the selection.

Pets, tools and blocks are anchored models, so they stay where you put them.

## The panel's buttons

Each button acts on what is selected, and every one can be undone with **Ctrl+Z**. A button that changes an avatar or a pet rebuilds it, so the new one is selected afterwards.

**Pose** (select an avatar):

- Standing
- Pick on shoulder
- Pick at side
- Swinging
- Cheering (arms up)
- Pointing
- Shocked
- Look back

**Look back** turns the head (and a little of the waist) toward the camera where it is now. It keeps the body's pose, so you can combine it with "Pick on shoulder". Move the camera first, then press it. The head turns at most about 135 degrees, so for an over-the-shoulder look keep the camera behind him and to one side, not straight behind. Press **Standing** to face forward again.

**Face** (select an avatar):

- **Smile:** the default Roblox face.
- **Smug:** the smug face drawn for the Titan thumbnail, on a thin invisible plate just in front of the face. It's painted locally when the stage opens (nothing is uploaded), so it needs the plugin installed: without it, a smug face shows blank.

**Variant** (select a pet): Normal, Frosted, Crystal, Aurora, Prismatic, Celestial, Eternal, Absolute Zero. This rebuilds the pet with the game's own variant look, including its particles, halo and light. The pet keeps its spot, size and ice.

**Ice** (select a pet):

- **Clear ice:** a solid-looking block of clear ice: glass with a faint tinted inside, frost edges of the same thickness on every side and a frosted top face, so the pet stays clearly visible. It has no crack lines: on clear ice the kit's glowing cracks read as stray streaks across the pet (the real look keeps them). The top face shows only when the camera is above the block, and the block reads best turned a little from the camera (a 3/4 view).
- **Real ice:** the game's own block look, with the aura for the pet's rarity.
- **Mid-shatter:** the block's real pre-cut pieces bursting out.
- **Remove ice.**

The block is sized to the pet and takes the type of the pet's first layer (holiday pets get the Present Block). The ice is part of the pet, so it moves with it.

**Hand pickaxe:**

- **Give tool:** Ctrl-click an avatar and a tool from the TOOLS row, then press this. The avatar holds that tool with the game's own grip for its family.
- **Empty hands:** takes the tool away.

**Lighting** (the whole scene):

- **Bright day:** the game's Day look, punchier and more saturated.
- **Golden sunset**
- **Aurora night:** night with the northern lights over the backdrop.
- **Studio:** a dark background, a key light and cyan and pink rim lights. The lights aim at whatever is selected, so select your subjects first, and press again after moving them.

**Scene:**

- **Frame guide** shows:
  - the 1920x1080 frame, with anything outside it dimmed
  - the top band to keep free for the "1 in X" text (red)
  - the area that stays readable at small tile size (cyan)

  **Turn it off before the screenshot.**
- **Reset scene** puts every prop back on its shelf spot and size, with pets back to Normal without ice, and avatars standing with their own face and tool. It also removes copies and returns to Bright day.

## Getting a 1920x1080 capture

Arrange the scene, then turn the Frame Guide off and say something like:

> "Capture the stage's current view at 1920x1080 and save it as store-assets/launch/my_scene.png."

I'll run:

```
python tools/thumbnail_stage/build_stage.py capture store-assets/launch/my_scene.png
```

This hides every shelf sign and name plate and every BillboardGui label, switches the Device Simulator to HD 1080 at Actual Resolution (so the picture is exactly 1920x1080), brings Studio to the front, captures, and then puts the viewport and the labels back as they were (even if the capture fails). Scenery's own pictures, like the sky panel, stay. The view you framed with the guide is the one captured. Keep Studio visible: with the display asleep or Studio hidden, the capture comes back black.

## Rebuild the stage (new pets, a new update)

Rebuild when new pets, blocks or tools come into the game (for example the Layer 7 update):

1. Open the **game** place in Studio (the complete one, whose `ServerStorage.ToolTemplates` has every tool). **Close the stage.**
2. Run:

   ```
   python tools/thumbnail_stage/build_stage.py
   ```

3. What the script does:
   1. It copies the game's template folders out of the open game place. It only reads them, and stops if ToolTemplates isn't complete.
   2. It keeps the old stage as `ThumbnailStage.<date>.rbxl`.
   3. It builds a fresh stage from the repo's `src/` modules and reinstalls the plugin.
   4. It opens the stage in a second Studio, lays out the shelf, and saves the stage (only the stage).

New pets, layers and tools appear automatically, because the shelf is built from `CreatureConfig`, `LayerConfig` and `ToolTemplates`.

Other commands, with the stage open:

| Command | What it does |
|---|---|
| `build_stage.py plugin` | Reinstalls only the plugin. Restart Studio, or reload plugins, to pick it up. |
| `build_stage.py kit` | Pushes `StageKit.luau` changes into the open stage without a rebuild (the panel picks them up at the next button). Save the stage with `build_stage.py save`. |
| `build_stage.py example` | Sets up the example scene again. |
| `build_stage.py save` | Saves the stage (refuses if the game's scripts got into it). |
| `build_stage.py step pets` | Re-runs one layout step: `world`, `avatars`, `pets`, `ice`, `tools`, `scenery` or `finish`. |
| `build_stage.py step clearice` | Rebuilds every clear block already in the stage (the shelf's row and pets frozen in clear ice) with the current look, after a change to it in `StageKit.luau` (run `kit` first). |

## Files

| File | What it is |
|---|---|
| `build_stage.py` | The build: copies the templates out, builds the place and the plugin, lays out the stage, and captures |
| `stage.project.json` | Rojo project for the stage's base place: the game's modules from `src/` plus StageKit |
| `StageKit.luau` | The stage's own code: the shelf, poses, faces, variants, ice, tools, lighting and reset. The plugin's buttons call it. |
| `EventServiceStandIn.luau` | Stands in for the game's EventService (needed by PlayerHats), so the stage never reads the live-ops DataStore |
| `IceLookStandIns.luau` | Stands in for the two client modules the game's IceBlockLook needs (UIKit, Effects), which can't load in Edit mode |
| `make_guide.py` | Makes `STAGE_GUIDE.png` from the open stage (`frame_guide.png` beside it is a hand-taken screenshot it reuses) |
| `plugin/` | The plugin: the toolbar, the panel and `FrameGuide.luau` |
| `plugin.project.json` | Rojo project for the plugin |
