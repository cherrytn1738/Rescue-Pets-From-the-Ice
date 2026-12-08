# Creature Book: redesign spec

The Creature Book (`src/player/BookWindow.client.luau`), opened from the BOOK menu tile. It follows `../UI_STYLE.md`
and the shared panel shell.

Pictures, each at 1920x1080 (the Device Simulator on HD 1080 at Actual Resolution), 844x390 and 667x375, on each of
its eight tabs (`window_book` Common, `window_book_tab2_uncommon` ... `window_book_tab7_golden`,
`window_book_tab8_holiday`):

- **Before:** `before/ui/` (main's code).
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake with `python tools/visual_review.py --only ui/window_book --out store-assets/visual-review/ui-redesign/book/shots`
(the shot clicks through every tab).

## What's wrong now

- The old see-through window, no picture over its corner, the small flat close button.
- The tabs are grey and in capitals ("COM", "UNC" even on a PC wide enough for the full names).
- The summary ("4/4 found on this page · book 38% complete") and the reward are two thin lines of yellow and green
  text.
- The cards are flat (no lip) on a dark well.
- On both phones the cards are taller than the list, so their names and details are cut off: a phone shows only the
  pictures.

## The design

- **Shell:** the panel (`look = "Panel"`): the Book picture (`UITheme.Icons.Book`) over the top-left corner, the red
  close button over the top-right corner, "Creature Book" inside the top. On touch screens beside the menu.
- **Tabs:** chunky, Title Case ("Common", "Uncommon", ... "Golden", "Holiday"), the selected one blue, the others
  navy. When they get too narrow for the full names (under 96 units), the short ones: "Com", "Unc", "Rare", "Epic",
  "Leg", "Myth", "Gold", "Xmas".
- **Summary:** two pills with a picture each: the green tick and "4/4" (the page's count; green once the page is
  complete, else blue) and the Book picture and "38%" (the book's completion). On the Holiday page the present
  (`UITheme.Icons.Advent`) and "1 in 8 blocks" (the Present Blocks' chance; "1 in 8" on a phone).
- **Reward:** a pill under the summary, as wide as its text: green with the tick once earned ("Reward earned: +3%
  breaking"), blue before ("Complete the page: ...").
- **Cards:** the same palettes (blue found, gold on the Golden page, the locked dark slate with the silhouette and
  "???") and the same content (the 3D picture, the name with its rarest title, "Rescued x2 · from Blue Ice" or where
  to look, the NEW! and title stickers), with corner 18, the 5 px Outline and a 6 px hard lip, straight on the panel
  (`ShowcaseKit.CardCell`, `ShowcaseKit.OpenList`). Up to five to a row; a page with fewer creatures gets wider
  cards (the Holiday page's two are wide enough for their odds line).
- **Phones (content under 360 units tall):** one row under the tabs holds the two pills and the reward (which wraps
  onto two lines when it needs to), and the cards take the full width under it, no taller than the list, so every
  card shows its name and detail: four across on 844x390, three on 667x375 (the window beside the menu). A card's
  text takes only the lines its page needs, measured at the phone's smallest sizes (the name 14 px on one line or
  two, the detail 13 px on one to three), so the picture stays as big as it can.

## Unchanged

Every page, creature, count and reward (`EconomyRules.BookPages`, `BookCompletion`, `CreatureConfig.BookRewardText`),
the Holiday tab's rule (while the event is on, or once a holiday creature is rescued) and its Present Block odds
(`EventRules.PresentChance`), opening on the page with something new, a new entry's silhouette filling in with
colour, "NEW!" until the page is viewed (`PetRequest` "MarkSeen"), the title stickers, the gamepad's reach.

## Missing icons

None: the pills use `Tick`, `Book` and `Advent` (a present, on the Holiday page).
