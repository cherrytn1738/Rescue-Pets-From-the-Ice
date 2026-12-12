# Status

Where Rescue Pets From the Ice stands. Last updated 2026-12-11 (the overnight launch check, then the pre-launch fixes). The design is
`docs/GAME_DESIGN.md`; the rules and every system's notes are in `AGENTS.md`.

## Built

Every milestone of `docs/GAME_DESIGN.md` is built and playable in Studio: the ice blocks and the six layers, tapping
with the 18 tools and their swings, the eight buildings to their dark towers, the 22 creatures with variants and titles,
pets, the Creature Book, rebirths and ranks, luck, the roulette reveal, the Ice Comet, the daily calendar, friend boost
and referrals, offline earnings, the Christmas event, the world dressing, the HUD and every window, sound and music.
Robux: every pass and product exists on Roblox with its real id and price (`docs/ROBUX_PRODUCTS.md`).

Not live yet: the game has never been published. Nothing is saved in the live store.

## The launch check (2026-12-11)

`docs/LAUNCH_READINESS.md` is the overnight check's report: saving, purchases, paid random items, security, live
settings, performance, plus:

- `docs/FIRST_15_MINUTES.md`: a new player's first 15 minutes, played in Fresh Player mode;
- `docs/ECONOMY_FIRST_2_HOURS.md`: the economy's first 2 hours at 4, 6 and 10 taps a second, with and without Auto Pick;
- `docs/ANALYTICS.md`: every analytics event and where to see it on the Creator Hub;
- `docs/STORE_PAGE_DRAFT.md`: store page text to choose from.

## Pre-launch fixes (2026-12-11, later)

From the launch check's findings, each its own commit on `main`:

- The first run's guaranteed Rare says "Guaranteed!" with a gift badge, never a "1 in X" (it was "1 in 30" for a roll
  that was really about 1 in 3). Every other "1 in X" is still the real odds.
- BUILD and UPGRADES wear a red "!" when something new is affordable; opening the window clears it until something
  newer is (`ShopAlertRules`).
- The tutorial's step 5 points at UPGRADES and the Stone Hammer; it ends on that purchase (`GameConfig.Tutorial`; the
  onboarding funnel's First upgrade now comes before Tutorial done).
- No DAILY or ADVENT "!" during the tutorial; Shatter Now shows from 3 minutes after it ends.
- After PLOT the camera frames the block on PC too, so the frozen creature shows above the avatar.
- The Iron Pick unlocks at level 8 (was 10). The first rebirth stays inside 30-40 minutes at 4-6 taps a second
  (`docs/ECONOMY_FIRST_2_HOURS.md`, last section).
- REBIRTH nudges when it's ready and nothing is affordable: a gold pulse, the gain ("+1,680%") and one chime a run.
- Auto Pick's, 2x Crystals' and VIP's descriptions say exactly what they do (Auto Pick: it shares the 10 taps/s cap).
  **The Creator Hub's store text still has the old wording**: run `python tools/create_products.py --dry-run`, then
  without it.
- ICELAUNCH (500 crystals, once per player, live from day one) is checked by the Codes spec.

Checked: 45 specs pass (37,881 checks); the gamepad audit (every screen reachable; Luck failed once in the full run,
with the selection left on a tab, and passed twice on its own and after Settings); the text audit at 844x390 and
667x375 (nothing under 13 px or overflowing); the first-15-minutes play-through again (`docs/FIRST_15_MINUTES.md`, last
section: all five friction points gone; level 18 at 15 minutes against 13).

## Testing as a new player

In Studio, set the Workspace attribute `StudioFreshPlayer` (true) in Edit, then Play: a brand-new save every Play, the
passes your account owns ignored, no debug or admin window. `StudioDaysSinceJoin` (a number) pretends the player
joined that many days ago. Remove both before saving the place.

## Before launch, by hand

`docs/LAUNCH_CHECKLIST.md` (in order), and the Creator Hub list at the end of `docs/LAUNCH_READINESS.md`.
