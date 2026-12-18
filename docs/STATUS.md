# Status

Where Rescue Pets From the Ice stands. Last updated 2026-12-17 (the pre-launch prep: `PRELAUNCH_REPORT.md`). The design is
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
  The Creator Hub's store text now matches (a read-only dry run on 2026-12-17).
- ICELAUNCH (500 crystals, once per player, live from day one) is checked by the Codes spec.

Checked: 45 specs pass (37,881 checks); the gamepad audit (every screen reachable; Luck failed once in the full run,
with the selection left on a tab, and passed twice on its own and after Settings); the text audit at 844x390 and
667x375 (nothing under 13 px or overflowing); the first-15-minutes play-through again (`docs/FIRST_15_MINUTES.md`, last
section: all five friction points gone; level 18 at 15 minutes against 13).

## Since then (2026-12-12 to 2026-12-16)

All merged into `main`:
- the building attacks;
- the rarer tiers with the pity (an Epic or better within 50 rescues from Ancient Ice);
- the ladder climb;
- the fast rebirth (the first at about 10 minutes) with its head start;
- the store video v4 and the TikTok clips v2 (`REFILM_REPORT.md`; not uploaded).

## Pre-launch prep (2026-12-17): ready to publish

`PRELAUNCH_REPORT.md` has every result: every pre-publish check passed and nothing in the game needed fixing.
- The place in Studio is 88645847284794 from Roblox. Its 255 synced scripts match `main`
  (`tools/check_synced_sources.py`), and every template the scripts use is there
  (`tools/studio/place_content_check.luau`).
- There are no test switches. The allowlists are right (debug empty, admin only the developer).
- Seasonal and the codes are on, and every product id matches Roblox.
- A fresh Play is clean. The specs pass (49/49, 120,541 checks), and so do the pacing sim (`PACING OK`), the text audit
  at 13 px and the gamepad audit.
- The fresh-player play-through (`docs/FIRST_15_MINUTES.md`, last section) at 4 taps a second:
  - the tutorial is done at 1:05 and the ice's guaranteed Rare comes at 7:32;
  - the rebirth is ready at 15:39, and the head start reaches new ground in 2:44;
  - the first Epic comes at 37:21;
  - no errors.
- Its three friction points are fixed (`docs/FIRST_15_MINUTES.md`, "Fixes replay"):
  - a full reveal always shows its creature before the next block can break, even in the head start;
  - the comet's GO! lands within tap range, and after the tap you go back to your block;
  - a Present Block's repeat gets the quick reveal.
- Store art: `thumb_tiers.png` is now the AI v2, upscaled (its odds checked). **`thumb_odds_titan_ai.png`'s "1 in
  2,000,000,000,000" doesn't match today's odds.** Remake it or leave it out.
- **Launch day: `docs/LAUNCH_DAY.md`**, the by-hand checklist in order: the backup, publish, account verification,
  the Creator Hub, public in beta mode, the video, live tests, beta off with ads and TikTok, and day one.

Still open:
- The place hasn't been saved since the pre-launch checks. They changed nothing in it, so Ctrl+S is safe.
- There's no recent backup in `../PlaceBackups/`: launch-day step a makes one.

## Testing as a new player

In Studio, set the Workspace attribute `StudioFreshPlayer` (true) in Edit, then Play: a brand-new save every Play, the
passes your account owns ignored, no debug or admin window. `StudioDaysSinceJoin` (a number) pretends the player
joined that many days ago. Remove both before saving the place.

## Before launch, by hand

`docs/LAUNCH_DAY.md` (in order). `docs/LAUNCH_CHECKLIST.md` and the end of `docs/LAUNCH_READINESS.md` are the
older, longer lists behind it.
