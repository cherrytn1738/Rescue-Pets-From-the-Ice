# HUD redesign: spec

The HUD's look in the style of `../UI_STYLE.md`. Only the look changes. Every rule for what shows when, every price,
reward, alert condition and server call stays exactly as it is. It's built in `src/player/HUD.client.luau` with
`ShowcaseKit` and `UITheme.Hud`.

Pictures, each at 1920x1080 (the real PC layout: the Device Simulator on HD 1080 at Actual Resolution), 844x390 and
667x375:

- **Before:** `before/ui/` (main's code, the same world and save, taken minutes apart). The older review pictures
  in `store-assets/visual-review/ui/` show the touch layout even at 1080p (a pretend screen).
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake them with `python tools/visual_review.py --only ui/hud --only ui/hud_rebirth_ready --only ui/hud_plaza
--only ui/hud_comet_power --only ui/shatter_offer_normal --only ui/shatter_offer_rare --only ui/comet_chip
--only ui/server_frost_rush --out store-assets/visual-review/ui-redesign/hud/shots`.

## What's wrong now

1. **Menu tiles:**
   - They're small: 104 HUD units, about 87 px at 1080p.
   - Their pictures poke out of the top unevenly, the words are tiny upper case (about 20 px), and "BOOK 50%" is
     crammed into one label.
2. **"!" bubbles:** they're round and gold, read like a coin, look the same as the Golden-ready one, and aren't
   the style's alert.
3. **Scattered:** the menu floats at mid-height on PC while the crystal counter sits alone in the bottom-left corner.
4. **Crystal counter:** it's small (a 58-unit number, about 49 px) with a tiny "+0/s", and doesn't read as the main
   number.
5. **Block bar:** a thin bar, a 5 px outline, small HP text, the layer icon squashed into a circle, no depth.
6. **Shatter Now:** "SHATTER / NOW!" is stacked in capitals, and the price is a small pill on its corner instead of
   a clear "ONLY R$29".
7. **PLOT:** a pale tile that looks like a disabled menu button.
8. **Settings:** a text glyph (⚙) on a pale square: not an icon, not round.
9. **Friend boost:** it shows only as a chip once a friend is already here, so nothing tells a player that friends
   boost crystals.
10. **Luck readout:** a pale square tile that looks like a menu button.

## Scale

- **Units:** every size below is px at 1920x1080 under one `UIScale`.
- **The factor** `s = max(Floor, viewport height / 1080)`, times 1.2 on a TV (`UITheme.Hud.Scale`, `UIKit.HudPx()`):
  1.0 at 1080p, 0.71 at 1366x768 and the Floor, 0.48, on both phones (a tile 58 px, its label at least 13 px).
- **Round buttons** (settings, luck) never go under 44 screen px: their own scale is `max(s, 44 / 76)`.
- `UIKit.HudScale()` (the old HUD-units scale) stays for the scripts that still use it (banners, tap numbers).

## Layout

| Element | PC (1920x1080) | Touch (phones) |
|---|---|---|
| Crystal counter | top left, (16, 12), 460x104 | beside the menu (14 px right of it), its bottom just above the thumbstick zone (bottom 36% of the height, at most 170 px) |
| Friend boost | bottom left, (16, height - 16) | on the counter's row, 8 px right of the counter's box (above it, the chips under the bar ran into it at 667x375) |
| Menu grid (2 wide) | under the counter, (16, 136) | top left, (12, 8) |
| DAILY, INVITE | in the grid | a column on the right under the luck readout (a phone has room for four rows) |
| Block bar | top centre, 10 px down; smaller if, grown for Comet Power with its x2 badge, it would come within 8 px of the counter or the settings button | the same, kept clear of the menu (667x375: x0.45 instead of x0.48) |
| "Too many pets!" | centred just under the bar, 10 px down (or at the top without it) | the same |
| Chips | centred under the bar (or at the top without it); under "Too many pets!" while it shows | the same |
| Settings | top right, (width - 16, 12), 76x76 | the same, at least 44 px |
| Luck readout | under settings, 12 px gap, 76x76 | the same |
| Shatter Now | right edge, 24 px in, centred at 60% of the height | the same, but never over the right column: its top stays 10 px under the column's bottom |
| PLOT | bottom centre, 14 px up, 136x136 | the same |

The grid's order: Build, Upgrades, Pets, Book, Rebirth, Shop, Codes, Advent, Daily, Invite. Advent shows only while
the Christmas event is on, and Invite only while Roblox lets the player invite. A hidden tile leaves no gap.

## Elements

### Menu tile (`ShowcaseKit.HudButton`)

- **Size:** 120x120 tiles, 8 px apart.
- **Face:**
  - The tile's card palette (top to bottom gradient), a frosty checker over it (tiles 26 px, 88-94% see-through),
    corner 18, a 5 px Outline (#0B1526).
  - A hard 6 px lip under it in a dark shade of the palette's bottom colour (x0.45).
- **Icon:** 112x112, centred at (60, 52), upright.
- **Label:**
  - Title Case, white, 30 px design (35 px TextSize), 5 px outline.
  - Centred on the tile's bottom edge, its box 128 wide (4 px over each side) and 36 tall, its bottom 2 px above the
    tile's.
  - A word too wide is shrunk to fit (measured once), never under 13 screen px ("Upgrades").
- **Palettes:**

| Tile | Icon | Palette |
|---|---|---|
| Build | Build | Orange |
| Upgrades | Upgrades | Green |
| Pets | Pets | Pink |
| Book | Book | Teal |
| Rebirth | Rebirth (new) | Purple |
| Shop | Shop | Glacier |
| Codes | Codes | Blue |
| Advent | Advent | Pine (new: #3CC86E to #0F6E3C, so the red present stands out) |
| Daily | Daily | Gold |
| Invite | Invite | Crimson |
| PLOT | Home | Ice |

### Alert (`ShowcaseKit.Alert`)

- **Shape:** a 40x40 rounded square (corner 9), 4 px Outline, centred on the tile's top-right corner, 6 px in from
  each edge.
- **"!":** white, 30 px design, 3 px outline.
- **Colours** (gradient top to bottom):
  - Red #FF5A64 to #D42A3A: ready, go.
  - Amber #FFC85A to #F08A1E: a warning.
  - Gold #FFF06E to #FFB41E: a Golden combine ready.
- **Motion:** it bobs 5 px up and down and tilts 6 degrees, at 3 radians a second (`ShowcaseKit.BobAlert`).
- **Where each one shows** (the conditions are unchanged):
  - REBIRTH: red, while a rebirth is ready.
  - PETS: amber from 45 pets (WarnAt), red past 50 (InventorySize), otherwise gold while a Golden combine is ready.
  - DAILY: red, while today's reward waits.
  - ADVENT: red, while a door is ready.

### Progress (`ShowcaseKit.SetHudProgress`)

- **Look:** "50%" in white, 26 px design (30 px TextSize), 4 px outline, centred just inside the tile's top edge (2 px
  down, over the top of the icon). It can't hang over the edge: the grid's 8 px gap would put it on the label of the
  tile above.
- **Where:** BOOK shows its Creature Book % here, and its label is just "Book". BookMoment still counts it up as each
  card lands.

### Crystal counter

- **Icon:** the `Crystal` icon at 92x92, left, centred vertically.
- **Number:**
  - From x 100, 72 px design (84 px TextSize), a 7 px outline.
  - Its fill fades from white to ice cyan #9BE8FF, top to bottom.
  - Counts smoothly toward the server's value; a spend drops at once (as now).
- **Rate:** "+N/s" under it, from x 104, 30 px design, gold #FFD34D, 4 px outline.
- **Visibility:** hidden while a window is open (as now).

### Friend boost

A HUD line like the counters (`UITheme.Hud.Friends`):

- **Content:** the `Friends` icon (84 px); the boost "+N%" big (52 px design, 6 px outline) over a small "Friend
  Boost" (26 px, 4 px outline, #C8E1FF); then a green "+" button (72 px, `ShowcaseKit.PlusButton`: the Green palette,
  5 px outline, a lip, a white "+" with a 5 px outline) that opens Roblox's invite prompt, as INVITE does. The "+"
  shows only while Roblox lets this player send invites (`InviteButton.client`, like INVITE).
- **Phones:** the number is 29 px and the caption 14.6 px on screen (the HUD's floor scale, 0.48).
- **Colour:**
  - With no friend here: "+0%" in #EBF4FF.
  - With friends here: pink #FFAAE1.
- **Rule:** the % is `SocialRules.FriendMultiplier(FriendsHere)` (unchanged).
- **Controls:** the line is a label; only the "+" is selectable. It replaces the FRIENDS chip under the bar.
- **Never covered:** the "TAP!" prompt over the block moves right of it when they would meet.
- **Visibility:** hidden while a window is open.

### Block bar (`BlockBar`, `UITheme.BlockBar`)

- **Size:** 760 wide, the track 64 tall.
- **Track:**
  - A 6 px Outline, a hard 8 px lip (#060C17) under it.
  - The ice-slab fill, cracks, chips, crack-stage notches and Comet Power look are unchanged in behaviour.
- **HP:** 36 px design (42 px TextSize), 5 px outline.
- **Level badge:**
  - A 108x108 rounded square (corner 24) in the layer's colour, with a 6 px outline and a 6 px lip.
  - The layer icon fills it (84 px, centred a little high), and the level number rides its bottom edge (36 px
    design, 5 px outline).
- **Creature:** a 92x92 rounded square (corner 22), a 6 px outline (the rarity colour once shown), a 6 px lip, and the
  silhouette inside.
- **Behaviour unchanged:** "TAP!" over the HP for the final blow, the Comet Power x2 badge on its end.

### "Too many pets!" (`UITheme.Hud.Warning`)

- **When:** while the player has more pets than the inventory holds (`CreatureConfig.Pets.InventorySize`): the
  same moment the PETS tile's alert turns red.
- **Look:** a red pill (the alert's red gradient #FF5C68 to #C82436, a 5 px Outline, fully rounded, 58 px tall) with
  the `Pets` icon (52 px) and "Too many pets!" (28 px design, 5 px outline, white).
- **Place:** centred just under the block bar, above the chips; never over the counter, the friend boost, the menu or
  the offer at 1920x1080, 844x390 or 667x375 (measured from the elements' boxes).
- **It replaces** the full-inventory toasts: the rescue banner's "Too many pets (over 50)!" and the server's held-block
  notice (sent with `Kind = "PetsFull"`, which the client leaves to the pill).
- A label, not a control: the gamepad skips it.

### Chips (`ShowcaseKit.Chip`)

- **Look:** pills 52 tall, #0E1C33 at 10% see-through, a 4 px outline in the chip's colour, the icon 46 px, the text
  26 px design (30 px TextSize) with a 4 px Outline.
- **Which chips:** the Ice Comet, Comet Power off your plot, Server Rush, Luck Potion and Server Luck. Their texts and
  timers are unchanged.

### Shatter Now (`ShatterOffer.client`): an offer button

- **Button:**
  - 340x100, the Shatter gradient (#FF8A3D to #E0262A), corner 22, a 6 px Outline, an 8 px lip (#7A1320), the gold
    inner rim kept (4 px).
  - "Shatter Now!" on one line, 40 px design (47 px TextSize), a 6 px outline, a slight tilt (-3 degrees), right of the
    picture.
- **Picture:** the `ShatterBurst` picture, 150 px, poking out past the left edge.
- **Price:**
  - Hangs under the bottom edge, centred under the words, overlapping the edge: "ONLY", the Robux icon (30 px) and the
    price.
  - 30 px design, #7CFF6B, a 5 px outline.
  - The price is still `PriceCache`'s live price, with the config's expected price before it loads.
- **Rare and better:**
  - The rarity sticker ("EPIC inside!" with the silhouette) moves to the top-left corner, tilted -6 degrees.
  - The whole offer grows x1.25 (as now).
- **Motion:** the shine every 8 s, nothing else.
- **Behaviour unchanged:** the purchase call, the tutorial rule, in-plot only and hidden while a window is open.

### PLOT

- **Look:** a menu tile at 136x136 with the Home icon, "Plot", the Ice palette.
- **Behaviour unchanged:** GoHome, the cooldown and the teleport.

### Settings (round corner button)

- **Look:** 76x76, round, a gradient from #24395C to #0E1C33, a 5 px Outline, a 5 px lip (#060C17), the new
  `Settings` gear icon (52 px). Its name stays `SettingsButton` (SettingsWindow finds it).

### Luck readout (round corner button)

- **Look:** the settings button's shape with the `Luck` clover icon (56 px, centred 4 px high), and "x2.5" riding its
  bottom edge (26 px design, 4 px outline, #8CFF9A).
- **Names:** `LuckHolder.LuckButton`; LuckWindow finds it. Its value is the server's `Luck` attribute (unchanged).

## Sounds and motion

- **Sounds:** a tile press plays Click (hover plays Hover on desktop). Opening a window plays Open and closing it
  Close (each window's own). A disabled press plays Locked. Alerts make no sound.
- **Press motion:** hover grows a tile's picture to 1.05 and a press shrinks it to 0.94 (`UITheme.Motion`). Each
  button keeps a steady click area.
- **What moves:** only the alerts (bob), the offer's shine, the counter counting, and the bar's own chipping and
  Comet Power effects.

## Gamepad

- D-pad left (nothing selected, no window open) selects Build.
- From there the D-pad reaches every tile, PLOT, Shatter Now, settings and the luck readout, under the gold
  selection rim. A presses and B lets go.
- The counter, friend boost, chips, alerts and progress text are not selectable.

## Missing icons

None for the HUD. The new `Rebirth` and `Settings` icons were made and uploaded for it (store-assets/ui-icons/).
