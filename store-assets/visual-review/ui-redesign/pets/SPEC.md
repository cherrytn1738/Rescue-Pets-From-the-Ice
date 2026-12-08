# Pets: redesign spec

The Pets window (`src/player/PetsWindow.client.luau`), opened from the PETS menu tile. It follows `../UI_STYLE.md` and
the shared panel shell.

Pictures, each at 1920x1080 (the Device Simulator on HD 1080 at Actual Resolution), 844x390 and 667x375: the window as it
opens (`window_pets`), a pet picked at Rebirth 2, so three slots are locked (`window_pets_picked`), "Delete all below"
(`window_pets_cleanup`), and the rarity cards (`window_pets_rarities`, `_row2`, `_row3`: debug "Pets: replace the
target's pets with one of each rarity", `PetsSample`: the Mythic Aurora Kitsune equipped, the Legendary Blizzard Phoenix
locked, the Epic Woolly Mammoth Calf, a Golden Arctic Fox Kit, the Rare Polar Bear Cub, the Uncommon Seal Pup picked in
row 2, five Common Snow Bunnies "Golden ready"; each shot scrolls the list to its pet's row):

- **Before:** `before/ui/` (main's code, all of it, from the same save state as the after; the rarity shots' before
  is the redesigned window with the old slate cards).
- **After:** `shots/ui/`.
- **Side by side:** `BEFORE_AFTER.png`.

Retake with `python tools/visual_review.py --only ui/window_pets --only ui/window_pets_cleanup --only
ui/window_pets_picked --only ui/window_pets_rarities --only ui/window_pets_rarities_row2 --only
ui/window_pets_rarities_row3 --out store-assets/visual-review/ui-redesign/pets/shots`.

## What's wrong now

- The old see-through window, no picture over its corner, the small flat close button.
- The slots are flat dark squares. A locked slot is a lock and words ("Extra Pet Slot R$399"), and it names the wrong
  thing when a pass already opened a slot: at Rebirth 2 with both passes owned, the three locked slots offered the
  passes, though only Rebirths 3, 6 and 10 can open them.
- The summary ("5/7 equipped · +1103% breaking · 55/50 pets · Too many pets!") is one thin line, and the SORT and
  filter buttons cover its end.
- The cards are flat (no lip) on a dark well; every button is in capitals.
- A server's answer is a thin line of text over the grid.
- The "Delete all below" panel ran over the action buttons on the 667x375 phone.

## The design

- **Shell:** the panel (`look = "Panel"`): the Pets picture (`UITheme.Icons.Pets`) over the top-left corner, the red
  close button over the top-right corner, "Pets" inside the top. On touch screens beside the menu.
- **Slots:** colour cards with a hard lip (`ShowcaseKit.CardCell`): an open slot blue (gold for a Golden pet) with the
  pet's 3D picture; a locked slot grey with what opens it: the rank's badge (`UITheme.Icons.Rank<N>`) over the Rebirth
  arrows and the rank ("3"), or the pass's picture (`UITheme.ShopIcons`) over the Robux sign and its price ("399").
  Only what is still missing is offered: ranks not reached, then passes not owned (`Owns_<Key>`).
- **Sort and filter:** two chunky buttons stacked at the slots' right, Title Case ("Sort: Best", "Sort: Title";
  "All", "Variants", "Crystal+", "Titles+"); blue as they start, green while sorting or filtering.
- **Summary:** three pills with a picture each, in a row under the slots: the green tick and "4/7" (slots filled), the
  pick and "+1200% breaking" in gold, the Pets picture and "55/50": blue, amber from 45 pets, red over 50 with "Too many
  pets!".
- **Cards:** the same content (the variant badge, the title sticker, "Golden ready", the lock, the 3D picture, the
  name, the pick and "+400%"), with corner 18, the 5 px Outline and a 6 px hard lip, straight on the panel
  (`ShowcaseKit.OpenList`). The equipped tick is the Tick picture.
- **Card colours (2026-12-08; `UI_STYLE.md`, "A pet's card is in its rarity's colour"):** each card in its pet's
  rarity colour (`UITheme.PetCard.Rarities`), a vertical gradient deepened so a white pet reads (white on the top at
  least 2.3:1, halfway down at least 3.5:1; the slate cards' top was 2.4:1), with the menu tiles' frosty checker. Name
  white, bonus gold, both with a 3 px dark outline. A Golden pet keeps its rarity's colour with a gold outline. A
  picked card: a 7 px white outline and grown 3% over its neighbours (a gold ring vanished on the Legendary card).
- **Actions:** chunky, Title Case: "Equip Best" green, "Equip"/"Unequip" and "Lock"/"Unlock" blue, "Golden (5)" gold,
  "Delete"/"Sure?"/"Delete Below…" red; navy (Done) while they can't be used.
- **Answers:** a pill just above the actions for 3 seconds: green when done, red when refused or unanswered.
- **Delete all below:** a slate card with a lip over the slots, summary and grid (they hide while it shows), the bin
  (`UITheme.Icons.Bin`) beside its title, the rarity buttons ("Uncommon / 3 pets", "Delete 3?") and Cancel.
- **Phones (content under 360 units tall):** rows under the title, so the grid takes the full width: the slots with
  the sort and filter buttons beside them, then the three pills in a row ("+1200%" without "breaking", the count
  without "Too many pets!": its red says it), then the grid, then the actions along the bottom. Four cards across on
  844x390, three on 667x375 (there the window stands beside the menu, and a fourth card would draw its name under
  13 px). A card's name takes one line over its picture's foot, two when it doesn't fit (Woolly Mammoth Calf), so the
  picture keeps its size. Its floor is `MIN_TEXT = 13.5` screen px (a `UITextSizeConstraint` counts screen pixels after
  the UIScale: the old floor of 18 cut "Blizzard Phoenix" and "Woolly Mammoth Calf" to their first word). The rarity buttons of "Delete all below" go in two rows (3 and
  2), so each name reads at 13 px or more.

## Unchanged

Every request (`PetRequest`: Equip, Unequip, EquipBest, CombineGolden, Lock, Delete, DeleteBelow) and its rules, the
two presses to delete, the order (best first, or by title), the four filters, the counts and colours (amber from
`WarnAt`, red past `InventorySize`), "Golden ready", the card's minimum text sizes on phones, the gamepad's reach, the
tutorial's lookup of `EquipBest` (its line now says "Equip Best").

## Missing icons

None: a locked pet's card wears the `Padlock` picture (top right), and "Delete all below" the `Bin`, both drawn for
this redesign (`tools/icons/compose_icons.py`, `flat_Padlock`, `flat_Bin`).
