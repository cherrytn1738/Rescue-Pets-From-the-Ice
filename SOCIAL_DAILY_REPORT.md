# Social and daily: progress report (branch social-daily)

All three parts are done, checked and documented (docs/GAME_DESIGN.md: "Friend boost and invites", "Daily rewards", "Offline reminder", the exclusive tools under Tools, the save table, the remotes; AGENTS.md).

## Part 1: Friend boost and invites — done

Friend boost:
- +10% crystals per Roblox friend in the server, up to +50%.
- Pairs are checked once with `IsFriendsWith` and cached until one of the pair leaves.
- Shows as the FRIENDS chip in the HUD, and in the debug perks line.
- 2-player test with `StudioFriends`: each player counted 1 friend; the chip read FRIENDS +10%; the perks line showed ×1.10.

Invites and referrals:
- INVITE opens Roblox's invite prompt. It is hidden when `CanSendGameInviteAsync` says no.
- A referral counts only for a brand-new player, and only once ever.
- The new player gets a welcome Luck Potion and a banner.
- The inviter's reward is queued in their saved record and merged like the GiftInbox: +5% forever each (at most 5), a Luck Potion, and a banner.
- Safeguards: caps and a 10-minute cooldown.
- Analytics events `ReferralJoined` and `ReferralRewarded`.
- Debug actions for every case.

## Part 2: Daily rewards — done

The calendar:
- 7 days, one claim per UTC day; missed days never reset the streak.
- Week 2 changes days 6 and 7.
- Crystal rewards are based on the player's income.
- The plaza chest and a DAILY button open it.

The window:
- Follows the reference's layout in our icy kit.
- The claim stamps a tick, the rewards fly to the HUD, and days 6 and 7 get a big moment.

Exclusive tools (the Frostfang Twinblade and the Aurora Scythe):
- Models, icons, templates and auras; the Scythe's blade cycles through aurora colours.
- They hit like the best tool owned and are kept through rebirths.
- They sit in the Tools tab's Exclusive section.
- Reach on the cached poses: the Twinblade goes 0.17 into the ice and stays 0.33 clear of the body; the Scythe stays 0 into the ice and 0.86 clear.

Also:
- The `DailyStreak` funnel.
- Stamp and fanfare sounds.

## Part 3: Offline reminder — done

- Rainbow bands over Roblox's menu, only for players who earn offline.
- Sized to the space the menu leaves; phones and consoles get smaller bands.
- A debug preview.
- Checked live: Escape opens Roblox's menu and the bands show; closing it hides them.

## Checks

- Specs: 39/39.
- `text_size_audit.py` at 844x390 and 667x375 (Hud, Daily, Upgrades): nothing under 13 px or overflowing (Daily: smallest 14.2 px).
- `gamepad_audit.py` (Hud, Daily, Upgrades): every control reachable, B closes.
- Shots: PC (1080p) and both phones, in `store-assets/visual-review/social-daily/` with the sheet `SOCIAL_DAILY.png` (38 pictures; `tools/social_daily_shots.py`).
- Moderation: 8 icons, 2 sounds and 2 tool models, all approved.

## Fixed during the checks

- Phones: the HUD menu reached 5 rows and ran off the bottom. DAILY and INVITE now sit in a column on the right on touch screens.
- `InviteButton.client` waited for the menu grid on phones, so INVITE and the referral banners never came up. It now finds the button by name anywhere in the HUD.
- Daily tiles on phones: the picture now sits beside the name, a short title is used where needed, and titles are fitted without breaking a word.
- The reminder's text measured before its font loaded; it is re-fitted after showing.

## By hand

- Save the place in Studio: `ServerStorage.ToolTemplates.Tool19`/`Tool20` are new.
- The Creator Hub "Referral Rewards" banner can be set once the game has been live a day (text in docs/GAME_DESIGN.md).
- Check against Roblox's real menu on a phone and on a console. Captures don't include Roblox's own menu, so the band sizes are estimates.
