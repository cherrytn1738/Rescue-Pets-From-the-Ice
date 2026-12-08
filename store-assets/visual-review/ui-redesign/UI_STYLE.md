# Rescue Pets From the Ice: UI style guide

The look every redesigned screen follows. Windows and panels come from the Codes window redesign
(`store-assets/visual-review/codes-redesign/figma/SPEC.md`, built in commit 94b1744). Buttons follow a reference
screenshot from another game (`references/hud_buttons_reference.png`, never committed). Only its layout and energy
are used, never its art, icons or text.

Each screen gets its own spec beside this file (`<screen>/SPEC.md`) and its before/after pictures. Tokens live in
`src/replicated/UITheme.luau`, and screens are built with `UIKit` and `ShowcaseKit`, never raw Instances when a
kit piece exists.

## Units and sizing

- **Pixels at 1920x1080.** Every size here is in pixels on a 1080p screen. A screen lays out in these units under
  one `UIScale`, so it shrinks or grows by the same factor everywhere ("Scale only"). There are no offsets mixed
  with screen fractions inside a layout.
- **The factor:** the viewport's height / 1080 (1 on a 1080p PC, 0.71 at 1366x768; times `UITheme.Scale.TenFoot`,
  1.2, on a TV).
  - **Floor:** it never goes under a floor that keeps text readable and buttons tappable on a phone.
  - **Fit:** a window is then made small enough to fit the screen below Roblox's top bar. The Codes window's rule
    is `UITheme.CodesWindow.Scale`; the HUD's is `UITheme.Hud.Scale`.
- **Font size:** Roblox draws Fredoka One about 15% smaller than Figma at the same size. Text sizes in specs are
  design sizes: multiply each by `FontScale` (1.17) for `TextSize`. Outlines stay at the design's pixels.

## Font and text

- **One font:** Fredoka One (`UITheme.Font`) for everything: titles, buttons, numbers and body text.
- **Title Case** on buttons and titles ("Build", "Shatter Now!"). Upper case is only for short shouts, like a price's
  "ONLY" or a sticker's "NEW!".
- **Outlines:** every piece of text has a dark outline (`UIStroke`, colour Outline). Big text carries a heavy one:
  - titles 64 px / 8 px outline
  - button labels 30-40 px / 5-6 px
  - counters' numbers 72 px / 7 px
  - body 26 px / 3-4 px
- **Smallest text: 13 screen px** on every supported screen (`tools/text_size_audit.py --min 13`). On a phone a
  screen's scale floor keeps it there. A footnote may grow on its own so it stays at 13 px (the Codes window's
  `MinPx`). A `UITextSizeConstraint`'s `MinTextSize`/`MaxTextSize` (and `TextScaled`) count **screen pixels after
  the UIScales**, not the window's units: a floor of 18 under a 0.75 scale is 18 px, not 13.5, and cuts words off a
  phone's card. Write such floors in px (the Pets window's `MIN_TEXT = 13.5`).
- **Pictures over words.** A screen shows an icon (`UITheme.Icons`) wherever one says it.
  - If an icon is missing, its spec lists it; nothing draws text in its place.
  - Short words only: a button says one or two words, a line of body text one short sentence.

## Colours

| Role | Hex | Token |
|---|---|---|
| Outline (every dark outline and text stroke) | #0B1526 | `UITheme.CodesWindow.Colours.Outline` |
| Hard lip under panels and tiles | #060C17 | `...Colours.Lip` |
| Panel gradient, top to bottom | #2C4F80 to #172A4A | `UITheme.Windows.Codes` |
| Subtitle / body text on a panel | #DCEBFF | `...Colours.Subtitle` |
| Footnote | #9FB6D6 | `...Colours.Footnote` |
| Input fill / its outline | #0E1C33 / #3E6BA3 | `...Colours.Input`, `...Field.Empty` |
| Primary (green) button gradient / lip | #4BE08A to #1FA457 / #0E5A2E | `...Colours.Redeem` |
| Close (red) button gradient / lip | #FF5A64 to #D42A3A / #7A1320 | `...Colours.Close` |
| Reward tile gradient / outline | #2E5A8F to #1B355C / #FFD34D | `...Colours.Tile` |
| Reward amount | #FFE27A | `...Colours.Amount` |
| Success pill / card fill, outline, text | #123A2A, #3DD17A, #8CFFB2 | `...SuccessCard`, `...Redeemed` |
| Error pill fill, outline, text | #4A1019, #FF5A6A, #FFD4D8 | `...Pills.Red` |
| Warning pill fill, outline, text | #4A320A, #FFB547, #FFEBC2 | `...Pills.Amber` |
| Price ("ONLY R$19") | #7CFF6B with the outline | `UITheme.Hud.Offer.Price` |

The bright colour cards (menu tiles, offers) use `UITheme.CardPalettes`: one saturated gradient each (top lighter,
bottom deeper), so each button can be told apart by colour alone.

## Windows and panels (from the Codes window)

- **Panel**
  - Shape: corner radius 26, a 6 px Outline inside the edge, and the navy gradient filling it.
  - A hard lip under it, 10 px of #060C17.
  - Padding 26 top and bottom, 40 left and right; items centred, 18 px apart.
- **Room on top:** a window keeps about 44 px of clear space above its panel, so its corner picture and close button
  can hang over the edge.
- **Corner picture:** the screen's icon, about 150 px, turned -12 degrees, hanging over the top-left corner (left edge
  34 px outside the window).
- **Close button:** 84x84, radius 20, 5 px outline, the red gradient, a 6 px lip and a white "X" (50 px, 5 px outline).
  It sits over the top-right corner, with its top-left at (width - 62, 20).
- **Title:** 64 px, white, 8 px outline, centred.
- **Subtitle:** 26 px, #DCEBFF, under the title.
- **Primary button:** the green gradient, radius 20, 5 px outline, a 6 px lip; its label 32 px, white, 5 px outline.
  Secondary actions use the other `UITheme.Buttons` kinds, with the same shape.
- **Input box:** #0E1C33, radius 18, 76 tall, 3 px outline (4 px once it shows a state, coloured by the state), 24 px
  padding. Placeholder 28 px #7F9CC4; typed text 30 px white.
- **Tiles** (a reward, an item):
  - The square: 132x132 (170 for a lone reward), radius 18, a 4 px gold outline, the tile gradient and a 5 px lip.
  - Inside: the icon (76, or 100 for the big tile) above the amount (26 px #FFE27A, 4 px outline; 36/5 for the big tile).
- **Pills (results)**
  - Shape: fully rounded, a 3 px outline, padding 10 top and bottom, 14 left, 26 right, 12 px gap.
  - Content: a 40x40 dot in the outline colour with a white "!" (28 px), then the message (26 px).
  - Colours: success green, error red, warning amber (table above). A message is never silent: anything the
    server refuses shows a pill.
- **Footnote:** 22 px, #9FB6D6.

### The shared window shell (every window but Codes)

Every other window takes the Codes window's shell from the kit: `ShowcaseKit.Window(name, title, { look = "Panel" })`
sets `UIKit.Window`'s `panel` option, whose sizes and colours are `UITheme.Panel`.

- **Units:** a content window keeps its own units and scale (`UIKit.MenuScale`, about 1.18 px a unit at 1080p), so
  its grids and lists keep their sizes. The shell's sizes below are in those units.
- **Shell:** the Codes window's panel (navy, corner 26, 6 px inside outline, 10 px lip, opaque), the screen's picture
  over the top-left corner (150, -12 degrees), the red 84 px close button over the top-right corner and the title
  inside the panel's top (64 px, 8 px outline, white).
- **Content padding:** 28 left and right, 14 above the title, 22 at the bottom: a content window needs the room the
  Codes window's 40 px sides would take.
- **Beside the menu:** on touch screens the window sits right of the HUD's menu (`besideMenu`), never over it.
- **On the screen:** the close button and the corner picture hang past the panel's sides; the shell narrows the panel
  so both stay on a phone's screen.
- **Phones (a window under 560 units tall, `UITheme.Panel.Short`):** the title sits on the panel's top edge (the old
  windows' place) and the corner picture shrinks to 100, so the content gets about 60 units more height. The close
  button comes down to the title's height (`CloseY`), clear of the content's first row (a tab bar's last button, a
  slider's knob).
- **Short windows (phones):** under about 380 units of content, a screen puts its big picture beside its numbers
  instead of above them, so the numbers and the buttons keep their size.
- **Buttons inside:** every kit button in a panel window is a chunky button (`UIKit.Chunky`, colours
  `UITheme.Chunky.Kinds`: the button kinds' meanings with a lip colour each). A kind change (`UIKit.SetButton`) keeps
  the chunky look.
- **Tabs:** chunky, Title Case (`UIKit.TitleCase` turns an old upper-case name into "Passes"); the selected one blue
  (Neutral), the others dark navy (Done). On a phone they share the row's width, so they never run under a button
  beside them.
- **Cards:** the colour cards keep their palettes, with corner 18, the 5 px Outline and a 6 px hard lip under them
  (`ShowcaseKit.ChunkyCard`: the lip is a sibling that follows the card's place, size and visibility).
- **Cards in a grid or list:** each a cell holding the card and its lip (`ShowcaseKit.CardCell`), so the layout moves
  both; the list sits straight on the panel (`ShowcaseKit.OpenList`): on a darker well the lips don't read.
- **A pet's card is in its rarity's colour** (the Pets window; `UITheme.PetCard.Rarities`, registered as the card
  palettes `Rarity<Name>`), never grey:
  - The rarity's hue (the one the Book's tabs and the rarity labels use) as a bright vertical gradient, lighter top,
    deeper bottom, with the menu tiles' faint frosty checker and the 5 px dark outline and lip.
  - The pet stays the hero: most pets are white or icy, so each gradient is deepened until white reads on it, at
    least 2.3:1 at the top and 3.5:1 halfway down (`tests/UITheme.spec.luau`). The plain rarity colours (Common's
    pale blue-grey, Uncommon's light green, Legendary's gold) give white only about 1.5:1. A new rarity whose colour
    washes white out gets a deeper gradient, not grey.
  - Name white, bonus gold (#FFE27A), both with a 3 px dark outline (on top of the colour, not beside it).
  - Badges stay as they are (padlock, tick, "Golden ready", the variant glow); a Golden pet's outline is gold.
  - **Selected:** a 7 px white outline and the card grown 3% over its neighbours (`UITheme.PetCard.Selected`), so it
    reads on every colour; a gold ring vanished on the Legendary card.
- **Bars:** a progress bar in a panel window is in the input look (`ShowcaseKit.InputBar`: #0E1C33, a 3 px #3E6BA3
  outline, fully rounded), its fill a chunky kind's colours (blue while it climbs, green when done).
- **Narrow cards:** when a card gets too narrow for its lines side by side (a small phone, the window beside the
  menu), it grows taller and puts each line on its own rather than cutting words off.
- **A window's amount:** what the player has (crystals in the Upgrades window) is a blue pill with the amount's picture
  and the number, no words, at the right of the tab row.
- **Stickers on a short card:** a sticker never covers a card's honest label (a luck boost's badge). When the card's
  own button already says it (OWNED), a short card leaves the sticker out.
- **Strips (a word and its pictures):** a short word and a row of pictures in a pill's colours, fully rounded, for a
  list that is better shown than written (the Rebirth window's red "Resets" and green "Kept"). Side by side when they
  fit, else one under the other.
- **Summaries:** a window's status numbers are pills, each with its picture and a number (the Pets window's tick and
  "4/7", the pick and "+1200%", the Pets picture and "55/50"): blue, amber for a warning, red when over a limit. On a
  phone they stack in a column beside the list rather than taking a row from it.
- **Locked slots:** a locked slot shows what opens it as pictures (a rank's badge over the Rebirth arrows and the rank,
  a pass's picture over the Robux sign and its price), never a lock and a sentence.
- **Feedback line:** a window's one-line answers ("Thanks! You got ...", a refusal) are a pill at the bottom centre:
  green for success, red for a refusal or no answer, blue for "..." and hints.
- **Toasts and notices (over the world):** pills too, never bare text: words and pictures in a row inside, 30 px on a
  1080p PC (`UIKit.HudPx`), about 17 px on a phone; blue for a notice or hint, red for a refusal, green for a purchase
  (with the tick), navy outlined and written in a rarity's colour for another player's find. Toasts sit just under
  the HUD's block bar and chips (measured each time), the purchase notice just above PLOT; a long one shrinks to fit.
- **Cards outside a window (a server message):** the windows' panel (`ShowcaseKit.PanelBox`: navy, corner 26, the 6 px
  outline inside, the 10 px lip), the message's picture over its top-left corner as on a window, a gold Title Case
  title and the text under it, as tall as the text; under the HUD's block bar and chips, beside the menu on a touch
  screen, and placed again when the screen changes.
- **A screen that holds play (the update screen):** the world dimmed under the panels' darkest navy (`Lip`, 25%
  see-through), the same panel card in the middle with its picture over the corner, and something gently moving (the
  alarm clock swings) so it never looks frozen. A white title, the reassurance as a green pill with the tick. No
  buttons: nothing to press while the game moves you.
- **Pointing at something (the tutorial):** the instruction is a small panel card (`ShowcaseKit.PanelBox`) with the
  step's picture and white words, on the HUD's px; the ice arrow (`Icons.ArrowRight`) sits between it and what to
  press, turned to point at it and bobbing toward it. The card takes a free spot by the target, never over PLOT or
  the HUD's top centre. Name buttons as their tiles show them ("press Build").

## Buttons (from the reference's layout and energy)

### Menu tiles (the HUD's left grid)

- **Grid:** big squares, 120x120, in a tight 2-wide grid, 8 px apart.
- **Tile:**
  - Each has its own bright saturated card palette (gradient), with a faint frosty checker over it (about 90%
    see-through).
  - Outline 5 px, corner 18, and a hard 6 px lip in a dark shade of its colour under it.
- **Icon:** big and 3D, filling most of the tile (112 px, centred a little high).
- **Label:**
  - Sits on the bottom edge, overlapping the icon's lower part.
  - Title Case ("Build"), white, 30 px with a heavy 5 px outline.
  - A long word is fitted to the tile's width (never under 13 screen px).
- **Alert:** a red rounded square, 40x40, with a white "!" (30 px, 3 px outline), 4 px outline, centred over the
  tile's top-right corner.
  - Motion: it bobs gently while it shows (5 px, a few degrees of tilt).
  - Colour by meaning:
    - Red: something is ready, go (rebirth ready, today's daily or advent door, Golden ready).
    - Amber: a warning (the pet inventory is nearly full).
    - Red again once the inventory is over its limit.
- **Progress:** a value such as "50%" as outlined text (26 px, 4 px outline) along the tile's top edge, just inside it
  (in a tight grid, text hanging over the edge would cover the label of the tile above).

### Counters

- **Layout:** a big icon (92 px) next to a huge, heavily outlined number (72 px, 7 px outline; white fading to ice
  cyan).
- **Rate:** a rate or detail line under the number, 30 px gold with a 4 px outline ("+1.2K/s").
- **No box:** counters have no tile or panel behind them.

### Offer buttons

- **Shape:** wide and colourful, an offer's own hot gradient, 6 px outline, radius 22, an 8 px lip.
- **Label:** big, 40 px, 6 px outline, Title Case.
- **Picture:** the offer's picture may poke out past its left edge.
- **Price:** hangs under the bottom edge, overlapping it: "ONLY", the Robux icon and the price in green (#7CFF6B, 30
  px, 5 px outline).
- **Motion:** a shine sweeps across it now and then; it never wiggles or pulses.
- **Odds:** a paid random item keeps its ODDS button and odds panel exactly as they work now.

### Free rewards

- **Look:** a floating icon with a soft glow behind it and its label under it (30 px, 5 px outline). There's no tile:
  the icon is the button.
- **Motion:** it bobs gently while the reward waits.

### Toggles

- **Look:** pills, radius = half the height, 5 px outline, a 5 px lip.
- **Colour and label:** red (#FF5A64 to #D42A3A) when off, green (the primary gradient) when on, and the state in the
  label: "Music: ON", "Music: OFF".
- **Behaviour:** a press flips it at once; the server's answer, if any, can put it back.

### Small corner buttons

- **Look:** round, dark, with an icon.
  - Size and fill: 76x76, a dark navy gradient (#24395C to #0E1C33), 5 px outline and a 5 px lip.
  - Icon: 52 px, centred.
  - A value may ride on its bottom edge as outlined text (the luck readout's "x2").
- **Phones:** never under 44 screen px.

### Every button

- **Pressable area:** the whole button's box. It never changes size.
- **Motion:** hover grows the picture to 1.05, a press shrinks it to 0.94 (`UITheme.Motion`). A disabled button keeps
  its look and plays Locked on a press.

## Phones

- **Screens:** check every screen at 844x390 and 667x375 (`StudioScreenSize`, the touch layout) as well as 1920x1080
  and 1366x768.
- **Safe area:** everything sits inside the safe area, below Roblox's top bar. On a pretend phone screen that's the
  red rectangle (`StudioScreenEdge`). Nothing hangs off an edge, corner pictures and footnotes included.
- **Keep clear:**
  - The thumbstick: the bottom-left corner, about the bottom 36% of the height.
  - The jump button: the bottom-right corner.
  - The HUD's menu: windows and banners move beside it, never over it.
- **Sizes:** text 13 screen px at least; buttons 44 screen px at least.

## Gamepad

- **Reach:** every control a screen shows is reachable with the D-pad (`tools/gamepad_audit.py`). Labels, counters,
  chips and progress text are not selectable.
- **Selection rim:** `UIKit.SelectionRim`, gold. The selected button lifts like a hovered one.
- **Windows:**
  - A window selects its main control when it opens (the Codes window: the input box).
  - A closes nothing; B closes the window (or the newest panel on top of it first: `UIKit.PushBack`).
- **HUD:** with nothing selected and no window open, D-pad left selects the first menu tile; from there the D-pad
  reaches every HUD button.
- **Lists:** a scroll list holding buttons is not selectable itself.

## Sounds (always through `Audio`)

| Action | Sound |
|---|---|
| Hover over a button (desktop) | `Hover` (HoverClick.client) |
| Press a button | `Click` |
| Press a disabled button | `Locked` |
| Open a window | `Open` (WindowOpen) |
| Close a window | `Close` (WindowClose) |
| Confirm / success | `ReadyChime`, then `Click` as each result tile lands |
| Error / refused | `Invalid` (Nope) and a short shake |
| Reward received | `Reward` (BookNew), or the screen's own fanfare (DailyFanfare, PresentOpen) |
| Toggle | `Click` (the pill's colour and label say the new state) |

## Motion

- **Windows:** they open with a short pop (`UITheme.Motion.OpenTime` 0.22 s) and close quicker (0.12 s).
- **Arrivals:** tiles and rewards pop in from 0.6 to 1 over about 0.12 s, one after another.
- **Errors:** an error shakes the window left and right twice, 8 px.
- **Alerts:** they bob, and offers get a shine every 8 s. Nothing on screen pulses all the time, and nothing in the
  HUD moves unless it has news.
- **Reduced effects** (Settings) keep every message and drop the sparkles and extra particles.
