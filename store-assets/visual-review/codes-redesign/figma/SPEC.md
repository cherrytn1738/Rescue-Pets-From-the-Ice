# Codes window redesign: build spec

Source: Figma file "Rescue Pets UI - Codes window test" (https://www.figma.com/design/AHugFE5aBoKvohluQgkdaB), exported here so it can be built without Figma access. Every value below is exactly what the Figma file uses. The pictures in this folder show the result:

- `codes_window_states.png`: the four states side by side (Empty, Success, Error-NotFound, Error-AlreadyUsed), native size (each window 760 px wide)
- `codes_window_pc.png`: the Empty state on a 1920x1080 screen
- `codes_window_phone.png`: the Success state (the tallest) on an 844x390 phone, scaled to about 65%
- `build_notes.png`: the notes card from the file (its text is also below)

All sizes are pixels at 1920x1080. Build with Scale only, so the window shrinks by the same factor on every screen. Use the game's UIKit and UITheme for fonts, outlines and buttons; the Figma file used Fredoka One (titles, buttons, amounts) and Fredoka (body), so map those to whatever UITheme already uses for the same roles.

Dashed boxes in the pictures are icon slots. Use the named icons from UITheme.Icons: `Codes`, `Tick`, `Crystal`, `LuckPotionCut` (store-assets/ui-icons/<Name>.png).

## Colours

| Role | Hex |
|---|---|
| Outline (all dark outlines and text strokes) | #0B1526 |
| Panel fill, vertical gradient top to bottom | #2C4F80 to #172A4A |
| Panel bottom lip (hard shadow, 10 px down) | #060C17 |
| Subtitle text | #DCEBFF |
| Input fill | #0E1C33 |
| Input outline: Empty / Success / NotFound and Expired / AlreadyUsed | #3E6BA3 / #3DD17A / #FF5A6A / #FFB547 |
| Placeholder text | #7F9CC4 |
| Typed code text | #FFFFFF |
| Footnote text | #9FB6D6 |
| REDEEM button gradient / lip | #4BE08A to #1FA457 / #0E5A2E |
| Close button gradient / lip | #FF5A64 to #D42A3A / #7A1320 |
| Success card fill / outline | #123A2A / #3DD17A |
| "Redeemed!" text | #8CFFB2 |
| Reward tile gradient / outline / lip | #2E5A8F to #1B355C / #FFD34D / #060C17 |
| Reward amount text | #FFE27A |
| NotFound pill fill / outline and "!" dot / text | #4A1019 / #FF5A6A / #FFD4D8 |
| AlreadyUsed pill fill / outline and "!" dot / text | #4A320A / #FFB547 / #FFEBC2 |

## Layout (top to bottom)

Window: 760 wide. It has 44 px of transparent space on top so the ticket icon and close button can hang over the panel's top edge.

- **Panel:** fills the width, corner radius 26, 6 px outline inside, gradient fill, 10 px bottom lip. Padding 26 top and bottom, 40 left and right. Items centred, 18 px apart.
- **Ticket icon** (`Codes`): 150x150, turned 12 degrees clockwise, hanging over the top-left corner (left edge 34 px outside the window, top 6 px above the window's top).
- **Close button:** 84x84, radius 20, 5 px outline, red gradient, 6 px lip. A white "X" (50 px, 5 px outline). Its top-left corner is at x = 698, y = 20 from the window's top-left, so it hangs over the top-right corner of the panel.
- **Title** "Codes": 64 px, white, 8 px outline.
- **Subtitle** "Enter a code for free rewards!": 26 px semibold, #DCEBFF.
- **Input row:** full width, 14 px gap.
  - **Input box:** fills the rest of the row, 76 tall, radius 18. Fill #0E1C33. Outline 3 px when Empty, 4 px in every other state, coloured by state. 24 px padding left and right, text centred vertically. Empty shows the placeholder "Type a code here" (28 px semibold, #7F9CC4); otherwise the typed code (30 px, white).
  - **REDEEM button:** 210x76, radius 20, 5 px outline, green gradient, 6 px lip. "REDEEM" 32 px, white, 5 px outline.
- **Result** (only one of these, or nothing when Empty):
  - **Success card:** full width, radius 20, 3 px green outline, fill #123A2A. Padding 16 top and bottom, 20 left and right. Horizontal, centred, 24 px gap.
    - Left: a column with the `Tick` icon (64x64) above "Redeemed!" (34 px, #8CFFB2, 5 px outline), 6 px apart.
    - Right: the reward tiles in a row, 14 px apart. One tile per real reward the code gave.
      - Tile: 132x132, radius 18, 4 px gold outline, gradient, 5 px lip.
      - Inside the tile: the reward's icon (76x76) above its amount (26 px, #FFE27A, 4 px outline).
  - **Error pill:** sized to its content, fully rounded, 3 px outline. Padding 10 top and bottom, 14 left, 26 right, 12 px gap.
    - A 40x40 circle in the outline colour (3 px dark outline) with a white "!" (28 px).
    - The message, 26 px bold:
      - NotFound: "That code doesn't exist"
      - Expired: "This code has expired" (same red style)
      - AlreadyUsed: "You already used this code" (amber)
- **Footnote** "Not case-sensitive · Each code works once": 22 px medium, #9FB6D6.

Measured heights at native size: Empty 373, Success 561, errors 457 (each including the 44 px top space).

## Behaviour, sound and motion

- Opening plays WindowOpen; closing plays WindowClose.
- **Success:** ReadyChime. Then the reward tiles pop in one after another, each scaling from 0.6 to 1 over about 0.12 s, with a Click as each lands. The input outline turns green.
- **Error:** Nope. The window shakes left and right twice (short and small). The input outline and the pill take the error colour.
- Typing again after a result goes back to the Empty look (blue outline, result removed).
- **Gamepad:** the input box is selected when the window opens; A redeems; B closes.

## Server

The redeem call must return the result type (Success, NotFound, Expired, AlreadyUsed) and, on success, the list of rewards (what each is and how much), so the tiles can show the real rewards. The +5K and 15 MIN in the pictures are only examples.
