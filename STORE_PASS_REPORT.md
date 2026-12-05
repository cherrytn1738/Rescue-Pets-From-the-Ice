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

## Part C: the 30-second store video — stopped: ffmpeg is not installed

As asked, Part C stops here. ffmpeg isn't on PATH and there's no copy anywhere on C:. Nothing else was installed. The
one command to install it (winget is present on this machine):

    winget install --id Gyan.FFmpeg -e

(Gyan's full build includes gdigrab for the screen recording.) Open a new terminal afterwards so PATH has it, and
`ffmpeg -version` should answer. Nothing for Part C has been built yet: the storyboard debug actions, the recording,
the soundtrack and `tools/make_store_video.py` all start once ffmpeg is there.

## Finish
- Not merged: the request merges `store-assets-pass` into main once every check passes, and Part C hasn't run. Parts A
  and B are committed on the branch (442b3dd, 2fe7210); nothing pushed.
- Studio left in Edit, Device Simulator off (default viewport, scaling back to Fit to Window), no Workspace test
  switches, nothing staged left in the place. The place wasn't saved (nothing in it changed).
