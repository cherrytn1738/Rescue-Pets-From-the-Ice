# Store pass report (branch `store-assets-pass`)

Started 2026-12-05. Three parts: A (odds behind a button, small fixes), B (the store thumbnails, redone), C (the
30-second store video).

## Part A: odds behind a button, and small fixes — done

### A1. ODDS buttons and the odds panel
- New `src/player/OddsPanel.luau`: one panel for every odds table in the game. It lies over the whole window (its own
  title with a dice picture, a red X), with one scrolling page: the item's honest effect line, its description, "Your
  luck: x3.5 now, x4.5 with it.", then a table per section (RARITY, VARIANT (ON TOP), TITLE (ON TOP)) with NOW and
  WITH IT columns, and Roblox's rounding note. A value too long for its column is written short ("1 in 10M"), never
  under 18 units (13.5 px on a phone).
- `OddsPanel.Button`: the ODDS button, picture first (a small dice drawn from frames, nothing to upload, and "ODDS").
  Every luck item has one beside its buy button: the shop's Lucky Ice, Luck Potion and Server Luck cards, and the Luck
  window's Luck Potion and Server Luck buy items. Each card keeps its short honest label. The odds aren't shown until it
  is pressed. (The Luck window's own odds box, your luck now, is unchanged; SEE ODDS is gone.)
- The Mythic Blocks' INFO opens the same panel with their fixed odds: rarities (50/30/15/5%), variants and title tiers
  (each tier listing its titles), with the rounding note. Other items' INFO still shows their sentence.
- Close with X, a tap beside the panel, or B. `UIKit.PushBack` gives B to the newest panel before the window, so B
  closes the panel and leaves the window open. Gamepad: every table row is selectable, so the D-pad walks down the page
  and it scrolls with the selection; selection stays inside the panel; closing returns it to the ODDS button.
- Pure tables in `LuckOdds.Sections(layer, now, with)` and `LuckOdds.FixedSections(odds)`. Spec checks: every section
  adds up to 100% before rounding in both columns, and shows the same numbers as `LuckOdds.Rows`; the Mythic Block's
  tables add up and list every title.
- Server-side restricted-place refusals unchanged.
- The Luck window's phone layout: the buy items get more height (158 units), so the two-line honest label no longer
  runs into the row below.

### A2. Reveal subtitle clear of the bottom bar
- `RouletteView`: the second line ("RARE TITLE · FROSTED x1.5 · UNCOMMON") had a 6 px outline round 14 px letters, so
  on a 375-high phone it touched the bottom letterbox bar. Its outline now follows its height (3 px there), and the
  word and subtitle lift until they are at least 6 px + the outline above the bar.
- Shots: `*_reveal_rare_sub.jpg` (PC, 844x390, 667x375): the line is clear of the bar on both phones.

### A3. Store descriptions on Roblox
`python tools/create_products.py --dry-run` listed exactly three changes, all descriptions, all the honest wording from
docs/ROBUX_PRODUCTS.md; the gift twins already matched (their text is "A gift: <name> for another player in your
server."). Run for real, then read back:

| Item | Was | Now |
|---|---|---|
| Lucky Ice (game pass 2100576395) | Doubles your luck, forever: Rare, Epic, Legendary and Mythic creatures come twice as often. | +100% luck, forever: x2 variant and title luck, x1.41 rarity luck. The odds with it are in the game's shop and Luck panel. |
| Luck Potion (product 3739490580) | Doubles your luck for 15 minutes of play. Another potion adds 15 minutes. | +100% luck for 15 minutes of play: x2 variant and title luck, x1.41 rarity luck. Another potion adds 15 minutes. |
| Server Luck (product 3739490611) | Doubles everyone's luck in the server for 15 minutes, with your name announced. | +100% luck for everyone in the server for 15 minutes, your name announced: x2 variant and title luck, x1.41 rarity luck. |

Nothing else changed (no prices, no other item, no gift twin). The read-back matched the doc for all 33 items.

### Checks
- `python tools/run_specs.py`: 40/40 specs, all passed.
- `tools/text_size_audit.py --min 13 Shop Luck` (844x390 and 667x375; it now also opens every ODDS and Mythic INFO
  button and measures the panel): nothing under 13 px, nothing overflowing (smallest 13.5 px). One panel line
  overflowed at first (the wrap at the phone's scale breaks earlier than measured): fixed by measuring with slack.
- `tools/gamepad_audit.py Shop Luck`: Shop 37 controls (every ODDS button among them), Luck 8, every one reached, B
  closes both. The panel by hand with the D-pad: Down walks the rows (the page scrolled 267 of 546 after ten
  presses), B closes the panel only, the selection goes back to its ODDS button, B again closes the window.
- Shots: `store-assets/visual-review/odds-button/` (PC, 844x390, 667x375: each card with its ODDS button, each odds
  panel at its top and end, the Mythic Blocks' INFO, the reveal subtitle), sheet `ODDS_BUTTON.png`
  (`python tools/odds_button_shots.py`).

### To check by eye (A)
- The dice ODDS button on the cards (`*_shop_luck_cards.jpg`, `*_luck_cards.jpg`).
- The odds panel on the 667x375 phone: on a short window it shows the intro lines and the first rows, the rest by
  scrolling.
- Lucky Ice shows OWNED in the shots: the Studio account still counts as owning it even with StudioIgnoreOwnedPasses
  (probably a gifted pass on the Studio save). The ODDS button is there either way, and the panel says "You own it: its
  luck is already in your odds."

## Part B: the store thumbnails, redone from the reference — done

`store-assets/launch/thumb_odds_titan.png` and `thumb_odds_titan_celestial.png` (1920x1080) replaced, with 384x216
`_preview.png` copies. Nothing uploaded.

- **Composition (the reference's layout and energy, not its art):** the Glacier Titan big in the middle (about 70% of
  the height, its feet on the mound), the huge rainbow "1 in X" across the top on one line, a first-person blocky hand
  in the bottom-right foreground holding the Iron Pick up toward the camera with its double head broadside and a faint
  ice-blue glow, bold white speed lines in from the edges, the background softly blurred and brightened.
- **The game's real moment:** `stage_reveal.py` runs the real grand reveal (debug RevealReplay, the creature, variant
  and title forced) with its clock pinned and stepped through the break to the rise, so the Titan in its real variant
  look has risen out of its pillar of light with the god rays and aura ring. The frozen reveal is copied and the
  Frozen Core block's own pre-cut kit pieces (on the Frozen Core atlas), ice chips and the Mythic burst's rainbow cubes
  are placed bursting round it, kept off its face and chest, with a cyan light at the burst. The plot's dark tower
  (it stood at the right edge), its storm and lightning, and the name plates are taken out of that Play session's
  client for the picture. Nothing in a frozen block shows in colour: the creature is shown risen, as the reveal shows
  it.
- **Native resolution:** the Device Simulator on hd_1080 at Actual Resolution makes `screen_capture` return 1920x1080
  (checked: every capture came back 1920x1080), so the scene isn't upscaled. The hand and pick are rendered full size in
  Blender from the real tool model (`Tool_T4.fbx`, the Iron Pick) on the game's palette.
- **Numbers (the real odds from the last report, in full digits with commas):**
  - `thumb_odds_titan.png`: a Divine Absolute Zero Glacier Titan: **1 in 2,000,000,000,000,000,000,000** (font 122 px,
    letters tightened 0.06 em to fit one line). The debug reply confirms it: "1 in 2 sextillion".
  - `thumb_odds_titan_celestial.png`: a Royal Celestial Glacier Titan: **1 in 2,000,000,000,000** (190 px). The debug
    reply: "1 in 2,000,000,000,000".
- **At 384x216:** the Titan and the pickaxe read clearly in both. The Celestial number reads easily. The Divine one's
  22 digits still read, but small (about 24 px tall at the preview size); the zeros are hard to count there. It stays in
  full digits on one line as asked; if it must be counted at preview size, the only fixes are fewer digits or words.
- Files: `thumb_parts/stage_reveal.py` (replaces `capture.py`), `scene_divine.png`, `scene_celestial.png`,
  `hand_pick.py` (new pose), `hand_pick_post.py` (no motion trail), `hand_pick.png`, `compose.py`.

### To check by eye (B)
- The pick overlaps the Titan's raised right arm, as the reference's dice overlaps its character.
- The darker pieces in the burst are the kit pieces' inner faces (the block's inside), as in the game's shatter.
- The Divine number's size at 384x216 (`thumb_odds_titan_preview.png`).

## Part C: the 30-second store video — done

`store-assets/launch/video/store_video_christmas.mp4`: **29.950 s, 50.9 MB**, H.264 High, 1920x1080, 60 fps, CRF 18,
AAC 192 kbps, audio peaks -1.5 dBFS. `VIDEO_FRAMES.png` beside it (6 frames per shot). Nothing uploaded.

### How it was made
- **Shot setups** (Studio only): the debug action "Video: storyboard shot N" (`VideoShots`, `VideoService.Shot`,
  `VideoTools.client`) sets the look, block, buildings, pets, character and HUD, and starts the shot on a 3 s countdown,
  with the scripted camera. Real gameplay throughout: real blocks, real taps (TapInput's Studio-only `VideoTap`, the
  same path as a click), the real rescue and reveal, the real building moments; only the camera is scripted (shot 6
  uses the game's own reveal camera). For the takes: Auto Pick and the Luck Potion are off for the session, the quick
  reveal is forced for shot 3, and your name (rank tag, name boards, Masterwork plates), the Shatter Now offer with its
  Robux price and the DEBUG/ADMIN buttons are hidden. Everything is put back when Play stops.
- **Recording** (`tools/record_video_shots.py`): solo Play, Studio in front, display kept awake, the mouse hidden.
  1920x1080 natively: the monitor is 1920x1080 and Studio's bars take room, so the script stretches Studio's window
  until the game viewport covers exactly the whole screen (checked with a magenta screen: viewport 1920x1080 at 0,0),
  then puts the window back. This replaces the Device Simulator (it can't show a 1080-high viewport on a 1080-high
  screen); the game sees exactly a 1080p PC screen. 3 takes of each of the 8 shots with 2 s handles, each with its sound
  log, in `store-assets/launch/video/raw/` (in .gitignore).
- **ddagrab, not gdigrab:** the first full pass with gdigrab captured only about 43 fps at 1080p (the game itself ran at
  58-60), so everything was recorded again with ffmpeg's other Windows grabber, ddagrab (Desktop Duplication):
  59-60 fps. The gdigrab pass is kept in `raw/gdigrab_first_pass/`.
- **Soundtrack**: rebuilt by `tools/make_store_video.py` from the game's own ogg files at the logged times and volumes
  (3D sounds by distance), the music at the game's volume with the game's own duck under the roulette (the music's
  volume logged every frame). The music is "Jingle Bells" (ChristmasPlaza, 126 bpm): it comes in on a bar line as the
  hook's riser ends, and is spliced into its final bar (the G chord of "sleigh") for the end card. The hook's riser is
  the grand reveal's own (GrandRiserMythic). Every cut lands on a beat. No other audio.
- **Edit** (`tools/make_store_video.py`, re-runnable): the take where the game ran smoothest for each shot, lined up
  with its log through a white sync flash in the head handle (never in the video), a light grade (contrast 1.04,
  saturation 1.06), three overlays and the end card in Fredoka One, white with a thick dark outline (92 px, about 6% of
  the height), in on a beat.

| Shot | Time | What |
|---|---|---|
| 1 | 0:00.0-0:03.3 | Night, a Mythic block (an Aurora Kitsune's silhouette) in the Frozen Core, cracks spreading to the glowing final-tap state; low push-in; "Break the ice"; the riser and crackle into the music |
| 2 | 0:03.3-0:06.2 | The Thunder Hammer on a Mini Yeti block: over the shoulder, low at the impact, the side; chips, "+11.8M", the bar chipping; HUD on |
| 3 | 0:06.2-0:09.0 | A Snow Bunny's quick reveal (1 in 1,410), it joins your two small pets; "Rescue the creatures inside"; bloom, jingle, sleigh bells |
| 4 | 0:09.0-0:12.9 | An Ice Pick Post rises, then Workshop, Frost-tech, Enchanted, a cut to a new angle at each; "Build and evolve" |
| 5 | 0:12.9-0:16.2 | The last lightning strike, the Eclipse Tower erupts (its boom, the game's own, on the beat), "The Eclipse Tower rises!", tilting up the tower |
| 6 | 0:16.2-0:25.2 | The real roulette of a forced Aurora Glacier Titan (it rolled the title Cozy): the tap and tremble, the burst and the first silhouettes, then unbroken from the last steps: the near miss, the silence, "MYTHIC!", the ladder to "Very Lucky!", the Titan rising, the god rays, **1 in 21,600,000** |
| 7 | 0:25.2-0:28.1 | Night, walking out from the tree with the four giants following, Santa hats, the aurora, the other plots' dark towers |
| 8 | 0:28.1-0:29.95 | End card: "Rescue Pets From the Ice" over a still of a glowing ice block, the final G chord |

Shot 6 went from about 13.6 s to 9.05 s: two jump cuts in the build-up only (inside the tremble, inside the first
roulette steps). Everything from the tease on is unbroken, and the number is the game's own, untouched.

### Checks
- 29.950 s (under 30.0), audio peak -1.50 dBFS.
- Every 10th frame (180): no sync flash, no DEBUG/ADMIN-coloured patch at the right edge. The contact sheet shows no
  Studio UI, no cursor and no test text.
- Text: only the three overlays and the end card title; no prices, codes or claims.
- `python tools/run_specs.py`: 40/40 specs (the Video spec checks the storyboard: every shot's camera above the ground,
  no jumps except at its cuts, the flash in the handle, each shot's setup against fakes, everything put back on leaving).

### To check by eye (C)
- **Listen to it**: I can't hear it. The mix is the logged game sounds at their game volumes, the music at its game
  volume, then the whole raised to -1.5 dBFS peak.
- **Roblox's top bar** (the small Roblox logo and menu buttons, top left) is in every frame. It is Roblox's own in-game
  UI, but no script can hide it (TopbarEnabled no longer does).
- **The Thunder Hammer** swings its Strong swing: it's tier 12, and the heavy swings are tiers 14-18 (the Comet Hammer
  is the heavy hammer). `VideoShots` shot 2's `Tool = 12` is the one line to change.
- Shot 4's name board is blank: the owner's name is hidden.
- Shot 5 is dark after the eruption, as the rise darkens the sky until it lifts.
- Shot 7: a decorated pine passes in front for a moment.

### The Studio save
One session was kicked mid-shot by the save's own safety check. Equipping the four giants pushed the pets over the cap
of 55 (the Studio save has 19 Titans and 19 Kitsunes but no Wyrm or Phoenix). That session wrote nothing, but its
earlier autosave had the shots' buildings. The buildings were put back by hand (Heat Lamp 5, Sun Mirror Tower 100 with
its 5 upgrades, the rest 0), and EquipGiants now sets a pet aside for the session instead (spec check added). Left
over in the Studio save (`IcePets_PlayerData_Studio`, never live): two rescues from that session in the Book's counts
(a Snow Bunny and an Aurora Kitsune: BookSeen +1 each, their best titles, CreaturesRescued 57).

## Finish
- Parts A, B and C committed on `store-assets-pass` (442b3dd, 2fe7210, 453de2c), merged into main with a normal merge
  (**b32e9c2**) and pushed, the branch too.
- Studio crashed after the merge, while a last spec spot-check was running through its MCP server (the full run had
  passed 40/40 before the merge). Its auto-recovery copy (4:44 PM) has the whole place; a copy of it is in
  `Documents/RobloxProjects/PlaceBackups/`.
- Studio left in Edit, Device Simulator off (the default viewport), Studio's window back where it was (0,0,
  1920x1080), no Workspace test switches, nothing staged left in the place. The place wasn't saved (nothing in it
  changed). The storyboard actions are Studio only (`studioOnly()`, like the rest of the Video section).
