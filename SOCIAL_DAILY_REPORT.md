# Social and daily: progress report (branch social-daily)

## Part 1: Friend boost and invites — code done, live-tested

Done:
- `SocialConfig` (numbers), `SocialRules` (pure), `SocialService` (server), `InviteButton.client` (INVITE button, referral banners).
- Friend boost: +10% crystals per Roblox friend in the server, up to +50% (`Economy.AddExtra`). Each pair is checked once (`IsFriendsWith`) and cached until one of them leaves. The player attribute `FriendsHere` drives the HUD's `FriendsChip` ("FRIENDS +20%").
- Studio switch `StudioFriends`: every player here counts as everyone's friend.
- Debug "PretendFriends".
- The perks line now lists the friends and referrals multipliers.
- Referrals:
  - Join data `ReferredByPlayerId`, counted only for a brand-new player (`PlayerData.IsNewPlayer`), once ever (`ReferredBy`).
  - The new player gets a welcome 15-minute Luck Potion and a banner.
  - The inviter's reward is written into their record's `Referrals.Pending` (`PlayerData.UpdateRecord`), with the caps and cooldown checked against the stored record.
  - The owner's saves merge `Pending` like the GiftInbox.
  - When it arrives: +5% forever (at most +25%), a 15-minute Luck Potion, and "<friend> joined from your invite!".
- Analytics events `ReferralJoined` and `ReferralRewarded`.
- Debug actions: "SimulateReferral" (invitee or inviter, online or offline) and "ResetReferrals".
- The HUD menu grid now sizes itself to the buttons showing (INVITE is hidden when Roblox doesn't allow invites).
- Specs: `Social` (56 checks); `PlayerData` gained referral checks (load cleaning, failing closed, Pending merge, reset kept, `RecordOf`, `IsNewPlayer`).
- Live test in Studio (solo):
  - Pretend 2 friends: the chip shows FRIENDS +20%.
  - Simulated invitee (offline friend): welcome potion; the reward was queued in the Studio record `Player_-4242`.
  - Simulated inviter (online): delivered at once, count 1, perks line ×1.05.

Still to do:
- Icons `Friends` and `Invite` (they show as words until uploaded).
- A 2-player test with `StudioFriends`.
- Shots.
- Docs.

## Part 2: Daily rewards — in progress
- The weapon models (tiers 19 and 20: Frostfang Twinblade, Aurora Scythe) are being built in Blender.

## Part 3: Offline reminder — not started
