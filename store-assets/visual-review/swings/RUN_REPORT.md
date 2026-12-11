# Swings: run report (checkpoint 2 to the stop before step 13)

Branch `swings`. Updated after each step. The plan is `SWING_SPEC.md`; checkpoint 2's decisions are at its top.

## Done

| Step | Commit | What | Checked |
|---|---|---|---|
| Checkpoint 2 follow-ups | 8258433, c163f43 | `.mp4` out of Git (kept on disk), the Rojo plugin's warning in AGENTS.md, SWING_SPEC: the dash, the hips, the sword, the Rhythm Streak (section 14) | - |
| Dash | 2407957 | Straight in on the side you're facing; the camera picks only off a corner (`SwingRules.DashTarget`) | spec |
| Hips | 009185a, 0585bfd | The stances start from Roblox's R15 idle (`design.py` `IDLE`): the hips sink, lowest at contact, never above the idle. The sword's overhead slash: arm 14° further out, hilt clear of the head on every sword (0.02–0.06), arc unchanged (148°). Reach re-measured | `specs.py check`, `reach`, swing specs |
| 6 | 131644d | Hit-stop (swing and stance freeze on the contact pose; the block holds its squash; chips launch after, 15% faster), the nudge along each variant's strike with a roll kick, the smear on every tool, the whoosh's place | swing specs; Play: the track frozen 35–45 ms at contact, the smear from the strike's start to contact + 40 ms, no errors |
| 7 | 5bb5e94 | The cancel window, rate-fitted single swings, the fast chops (designed offline, `specs.py fast`), the accent, deadline timing | swing specs (10,138 checks); Play: 10/s 60/60 contacts counted (the last 80 ms after the last click), 8/s 40/40, 12/s 35 of 36 (one over-cap click dropped by the full buffer), 4/s singles |
| 8 | 544e128 | Weight by tier: w = (tier − 1) / 17 drives playback, hit-stop, nudge, chips, smear and pitch (`SwingConfig.Weight`); the Strong and Heavy steps are gone, each variant's Heavy pose set blends in at weight w (Roblox track weights). The exclusive tools weigh by their look tier (19, 20: w 1.06, 1.12); `SwingTier` removed. The reach check plays the same blend | swing specs, Daily, Pick (9,768 checks); `specs.py built`: every contact −0.15 to +0.05 of the ice; Play: tier 1 the variant alone, tier 10 0.47/0.53 at speed 0.77, tier 18 the Heavy set at 0.65; 10/s at tier 18 40/40 counted; the Twinblade 18/18 at 6/s; no errors |
| 9 | 38eda80 | Sound: 30 new sounds from `make_sfx.py` (per family a whoosh and 3 impacts; a body thump, 3 crackles, a crystal tink, the finisher's whoosh and impact, the streak's sparkle, fizzle and chord), every tonal part on C; `AudioConfig.Swing` (levels, jitter, the fast-rate rules), SoundRules' swing rules (bag, levels, pitch, whoosh gate, 3-voice cap), `SwingSounds.Contact`; `tools/swing_sound_preview.py` renders the WAV pack with the game's numbers. Nothing uploaded: until then a contact plays the old tap | SoundRules spec (1,844 checks); pack analysis: every swing layer at most 2.2% of its energy above 6 kHz, every mix under 1% (the final blow 11%, from the game's existing Shatter); each impact's strongest pitch on C (the spear's raised to C7); Play: 12 contacts, 12 old taps, no errors |
| 9b | 84f0cc3 | The Rhythm Streak (section 14): a step every 6 counted contacts to 8 (C major on the impact and tink), +6.25% ice damage a step to x1.5, crystals unchanged; a 0.75 s gap breaks it (fizzle), a predicted final blow during a streak plays the chord; Auto Pick never counts. Server: `TapBatch(count, seq, claim)`, `SwingRules.ServerStreak` (the claim capped at its count + the taps allowed, its own break after 1.4 s, reset on a rescue), `IceBlockService.Damage`'s ice-only extra, `Streak`/`StreakStep` before `TapSeq`. Client: `SwingStreak` (prediction, correction by the server's difference), the ledger takes the multiplied damage, `StreakMeter` under the block bar. Lab: a Streak group (the server's numbers sent with debug `SwingLabStreak`). `economy_sim.py --streak` | SwingRules (635), SwingConfig (9,028), Economy (1,250), FinalBlow (32), SoundRules (1,844); Play at 10/s: the client's count and the server's agree a batch behind, step 8 (x1.5) at 5.5 s, the meter hides after the break; the HP drop matched 59 server-counted strikes at their multipliers (75.3 taps' worth against 75.5); 844x390 and 667x375: the meter 144x29 px, text 17.8 px, clear of the menu and the settings button |

| Checkpoint 3 measure | b12db56 | No recordings or sheets (your call): `tools/swing_numbers.py` measures every family and tier in Studio. It freezes each swing at the wind-up's top and at contact (`tool_reach_check.luau`, extended: the torso and waist bend, the hips at rest and contact, tiers 19-20 through the Lab's tool) and times real taps (`swing_timing_check.luau`). It writes `SWING_NUMBERS.md`, checked against SWING_SPEC's "Done when". `tool_reach.measure` now gives the tool's striking point, not only how deep it goes | the full run below |
| Checkpoint 3 fix | c389225 | Your call at checkpoint 3: the eight swings that stopped short are fixed with the body. Their stance leans the pelvis towards the ice during the strike, feet planted (`shift` in `specs.py`): 0.12–0.13 studs at contact on the pick's FromRight, the axe's ChopRight and the sword's SlashLeft, 0.10 on the sword's SlashOverhead, 1.5× in the Heavy stance (at most 0.195). The arm's contact is solved without it, so the strike distances, arcs, torso bends and elbows are unchanged | `specs.py check`/`built`; swing specs; the full re-measure below |
| 10 | 47e10ef | The final blow's finisher: a swing predicted to break your block plays its family's finisher (Pick Overhead, Hammer Slam, Axe ChopLeft, Sword SlashRight, Spear Thrust; the wind-up ×1.4, the spear ×1.15; a 25 ms hang; slower by tier), even in fast chop: hit-stop 110 ms + 50 ms × w, nudge ×2.5, a 4° FOV punch over 150 ms. Its contact sends the waiting taps at once, plays the streak's chord and splits the block along its pre-cut pieces (white flash, glowing cracks); the server's rescue flings them, or they close back after 0.5 s + ping with a frost shimmer. Never with a full inventory | SwingConfig (11,033), SwingRules (649); `specs.py built`: every finisher's contact in the window, clear of the body (the spear and the sword's overhead weren't at ×1.4: hence the spear's ×1.15 and the sword's SlashRight); Play, every family: the finisher plays, the burst at contact, the rescue ~47 ms after it, the close-back with its print when not confirmed |
| 11 | 9e12061 | Auto Pick's swings: the server sends each auto tap first (`AutoSwing`), lands it 0.12 s later, then `AutoSeq`. Idle in reach and facing the block, you swing it (3 dB quieter, never the click rate or the streak); tapping by hand, it rides on your next contact (an extra chip burst, a tick, its "+N"); out of reach a pale frost pick strikes the ice. The final blow by Auto Pick is a finisher (the swing's or the frost pick's). Its damage is predicted by id until `AutoSeq` | Economy (1,258: shown first, lands 0.12 s later, then AutoSeq; the cap respected; none for a player who left), SwingRules (657); Play: idle, a real swing every 0.5 s (contact ~0.05 s before AutoSeq); tapping 5/s, every auto tap rode but the one after the last click (the frost pick); out of reach, frost picks (at most one at a time, cleaned up); a held block broken by Auto Pick's `PickFinisher` (rescue 20 ms after contact) and by the frost pick's finisher (30 ms) |
| 12 | 2a1cd63 | Other players see and hear your swings: at your swing's `Contact` marker their screen shows half your chips at your tool's tip (a frame after the marker, when the pose is applied) and plays your impact only, 10 dB quieter, 3D, gone by 60 studs, on your streak's note (0 after a break gap). At most 4 a second from one player, 12 from everyone, every second fast chop, none beyond 70 studs (`SoundRules.OtherSwings`). In Studio, other players' swings are the poses' builds: their ids are content hashes, the same on every client (`SwingAnimations.StudioBuilt`) | SoundRules (1,852), SwingConfig (11,057); 2-player test below |

## Re-measured after the fix and steps 10-12

All 20 tiers and 47 swings, measured again in Studio on 2026-12-09 (`python tools/swing_numbers.py`: `SWING_NUMBERS.md`, `swing_numbers.json`). Every check of SWING_SPEC's "Done when" passes (0 problems).

| Family | Tiers | Where the tool meets the ice at contact | Waist at the wind-up / contact (limit) | Hips lower at contact by | Designed contact | Measured single taps | 10 taps/s counted / clicks |
|---|---|---|---|---|---|---|---|
| Pick | 1, 4, 11, 17 | −0.17 to +0.04 | −8.0 to −11.1 (12) / +5.0 (6) | 0.043–0.062 | 75–114 ms | 83–118 ms | 109 / 110 |
| Hammer | 2, 7, 12, 16 | −0.05 to −0.04 | −12.1 to −14.4 (15) / +7.0 (8) | 0.017–0.069 | 93–134 ms | 99–151 ms | 111 / 111 |
| Axe | 3, 8, 14, 20 | −0.19 to −0.03 | −3.1 to −3.6 (4) / +4.0 (5) | 0.026–0.055 | 74–113 ms | 83–118 ms | 110 / 111 |
| Sword | 5, 10, 13, 18, 19 | −0.19 to +0.03 | −1.7 to −2.5 (3) / +2.2 to +3.2 (4) | 0.038–0.063 | 68–95 ms | 82–102 ms | 138 / 139 |
| Spear | 6, 9, 15 | −0.05 | −5.3 to −6.0 (6) / +6.0 to +7.0 (7) | 0.045–0.071 | 76–94 ms | 82–101 ms | 82 / 82 |

**All 47 swings land within −0.25/+0.05.** The eight that stopped short at checkpoint 3, now (was):

| Swing | Ice at contact | Body clearance | Waist wind-up / contact |
|---|---|---|---|
| Steel Sword SlashLeft | −0.02 (+0.08) | +0.14 | −1.7 / +2.2 |
| Diamond Sword SlashLeft | −0.02 (+0.10) | +0.20 | −1.7 / +2.2 |
| Starbreaker SlashLeft | −0.05 (+0.09) | −0.06 (known since step 5) | −1.9 / +2.4 |
| Frostfang Twinblade SlashLeft | +0.03 (+0.09) | +0.21 | −2.2 / +2.4 |
| Aurora Blade SlashOverhead | −0.02 (+0.08) | +0.38 | −2.4 / +3.1 |
| Lava Axe ChopRight | −0.03 (+0.15) | +0.60 | −3.4 / +4.0 |
| Aurora Scythe ChopRight | −0.07 (+0.12) | +0.60 | −3.6 / +4.0 |
| Cosmic Pick FromRight | −0.03 (+0.14) | +0.45 | −10.1 / +5.0 |

The torso and elbow limits are unchanged: every waist is within its family's limit, as before.

How this run differs from checkpoint 3's:
- **Studio ran in the background at 15 fps** (66.7 ms frames; checkpoint 3 had it in front, 16.7 ms). I didn't bring it forward over your apps. A contact is noticed on the next frame, so a single tap can read up to 67 ms late; the medians were still within a frame of the design. At 15 fps the 10-a-second clicks sometimes merge into one frame, which is why a few tiers show 26/27 or 27/28 (counted / clicks): every click that started a swing was counted.
- **A fresh save** (`StudioFreshSave`), so blocks are rescued. Your save's full inventory held every block at 1 HP at checkpoint 3. A first full run caught final blows: the finishers, as designed, read 150–200 ms, and one Tip reading per tier came from the next block. Tier 19's hips also read no lower, because its rest second caught Roblox's deeper look-around idle. That run was replaced by this one.

## The checks at this stop

- `python tools/run_specs.py`: 42 of 42 specs pass, 36,784 checks.
- `python tools/gamepad_audit.py`: all 15 screens reached with the D-pad and closed with B, no problems. It ran in two parts: at 15 fps the first part hit my 25-minute limit after Rebirth.
- `python tools/text_size_audit.py` at 844x390 and at 667x375: nothing under 13 px (the smallest 13.0) and nothing spilling out, on either phone.
- `python tools/swing_numbers.py`: 0 problems (above).
- Output: no errors from the new code in solo Play or in the 2-player test (the Banners warning in the notes is older).

## Steps 10-12 in Play

- **Finisher (step 10):** every family's finisher played on a predicted final blow, the crack burst at contact, the rescue about 47 ms after it; not confirmed, the pieces closed back with `[Swing] final blow not confirmed`.
- **Auto Pick (step 11):** idle in reach, a real swing every 0.5 s, its contact about 0.05 s before the server's `AutoSeq`. Tapping 5 a second, 15 hand contacts, and every auto tap rode on one but the one after the last click (the frost pick). Out of reach, frost picks, at most one at a time. Its final blow in reach was `PickFinisher` (the rescue 20 ms after contact), out of reach the frost pick's finisher (30 ms).
- **Other players (step 12), 2-player test** (Player2 11 studs behind Player1; 6 single taps 0.6 s apart, then 10 a second for 3 s):
  - Every swing was named.
  - **The `Contact` marker replicates:** 28 of 31 contacts came by it, about 25 ms after Player1's contact; 3 came by the ImpactAt fallback.
  - All 6 single taps showed chips and played the impact, about 45 ms after Player1's contact (3D, −10 dB, gone by 60 studs; the old Tap until the impacts are uploaded).
  - The fast chops were capped: at most 4 a second.
  - **The hit-stop replicates only roughly.** Player1's speed change reached Player2 on 3 of 6 swings, about 120 ms into the swing, for one frame: the 30–45 ms stop is shorter than Roblox's replication of a track's speed.
  - The first try found two bugs, now fixed: the Studio builds' ids weren't recognised, and the tip was read before the frame's pose (2 of 6 taps showed).
  - No errors on the server or either client.

## Checkpoint 3: the swings in numbers

All 20 tiers, 47 swings, measured in Studio on 2026-12-09 (`SWING_NUMBERS.md`, `swing_numbers.json`).

| Family | Tiers | Where the tool meets the ice at contact | Waist at the wind-up / contact (limit) | Hips lower at contact by | Designed contact | Measured single taps | 10 taps/s counted |
|---|---|---|---|---|---|---|---|
| Pick | 1, 4, 11, 17 | −0.05 to +0.14 | −8.0 to −11.1 (12) / +5.0 (6) | 0.039–0.059 | 75–114 ms | 83–119 ms | 111 of 111 |
| Hammer | 2, 7, 12, 16 | −0.05 to −0.04 | −12.1 to −14.4 (15) / +7.0 (8) | 0.008–0.074 | 93–134 ms | 100–152 ms | 112 of 112 |
| Axe | 3, 8, 14, 20 | −0.06 to +0.15 | −3.1 to −3.6 (4) / +4.0 (5) | 0.004–0.063 | 74–113 ms | 83–118 ms | 112 of 112 |
| Sword | 5, 10, 13, 18, 19 | −0.19 to +0.10 | −1.6 to −2.4 (3) / +2.3 to +3.2 (4) | 0.032–0.046 | 68–95 ms | 82–102 ms | 139 of 139 |
| Spear | 6, 9, 15 | −0.05 | −5.3 to −6.0 (6) / +6.0 to +7.0 (7) | 0.050–0.063 | 76–94 ms | 83–101 ms | 84 of 84 |

The ice distance is in studs: negative is into the ice, positive is short of it. The target is −0.25 to +0.05.

What passes:
- **The hips are lower at contact than at rest** on every swing.
- **Every waist bend is within its family's limit.** The torso's whole bend (the stance's hips and legs included) is within 1° of the waist joint's.
- **Every designed contact is in range:** 75 ms at tier 1 (the target is 60–90 ms), and 134 ms at most (the Comet Hammer; the target is 145 ms or less).
- **Every timed tap counted:** 558 taps at 10 a second, and every single tap.

What's off:
- **Eight swings stop 0.08–0.15 studs short of the ice:**
  - the SlashLeft of four swords (Steel 0.08, Diamond 0.10, Starbreaker 0.09, Twinblade 0.09; the Aurora Blade's
    is just inside the target at 0.05);
  - the Aurora Blade's SlashOverhead (0.08);
  - the Lava Axe's ChopRight (0.15) and the Aurora Scythe's ChopRight (0.12);
  - the Cosmic Pick's FromRight (0.14).

  The design puts them there: the arm's IK can't quite reach its target (`specs.py check Sword`: IK error 0.17–0.26). So it's a pose fix in `specs.py`, not a Play problem. I haven't changed the poses: that's yours to approve after the checkpoint.
- **Measured taps land a frame after the design.** A contact is noticed on the next frame, so a tap lands up to 17 ms after its designed time. At 60 fps that puts the Comet Hammer at 150–152 ms against its designed 134.
- **Tiers 12 and 20 show a small hip drop (0.008 and 0.004).** Their second at rest caught Roblox's rarer look-around idle, which crouches about 0.06 deeper. Against the usual idle (about −0.75) their contacts are 0.07 lower.
- **The Starbreaker's SlashLeft passes 0.06 into the body's box, and its SlashRight touches it.** Both were known from step 5.
- **The tools' `Tip` attachment isn't the striking end on many tools.** A sword's sits about a stud down the blade, and the Cosmic Pick's is on its lower spike. The report lists it for reference only. The chips still burst from the Tip snapped onto the ice, so they show on the face.

## Notes for the developer

- I stopped your Studio Play (it had run 40 minutes with no input while you were in another app) to run the specs in Edit mode.
- The idle's upper body differs slightly from each family's hold (torso turned 3.5°, head 3°): a small pop when a swing starts from the idle; not fixed.
- Roblox's rarer idle (the look-around, about 1 in 10) crouches deeper than the average idle, so a swing that starts during it can still lift the hips slightly.
- The fast chops have no `Cancel` marker: the cancel window is worked out from the timing (`SwingRules.Timing`'s `CancelAt`), not read from the animation. Other players' copies (step 12) will use the same timing.
- Studio prints "Assistant plugin version changed … Please restart Roblox Studio" (Roblox's own plugin). The MCP still works.
- Not from this branch: after a rescue banner, Output sometimes shows "Maximum event re-entrancy depth exceeded for Object.AbsoluteSizeChanged when calling shrink on line 295 in …Banners". `Banners.luau` isn't changed on `swings`; it's for later polish.
- To test Auto Pick or a finisher on your account, use `StudioIgnoreOwnedPasses` and `StudioFreshSave`. Auto Pick's hit counts as yours, so it can break a held block before your test tap, and your save's full inventory stops every finisher (correctly: the block can't be rescued).

## Still to do

- Step 13 (the uploads), waiting for your OK on the sound pack. Nothing has been uploaded.
- Other players see your hit-stop only roughly (2-player test below). Making it exact would mean their screens playing the stop themselves at your marker and ignoring the late replicated one. Not done; your call.
- Not seen by other players: Auto Pick's frost pick (a client-only effect on your screen) and the finisher's crack burst (they see the finisher swing, twice the chips, then the normal shatter).

- Not done from SWING_SPEC section 8: the Twinblade's fast chop alternating its two blades, and the Scythe's arc 20° bigger. Both need their own pose sets (and uploads); left for after checkpoint 3.
- The uploaded `<Variant>Heavy` animations are still the old stretched heavy swings: a live server would blend those with the new light poses until the swings are uploaded again. Studio builds every animation from the poses, so Studio and the recordings show the new ones.

- Upload plan (step 13): the 30 sounds. Roblox allows 100 audio uploads a month for an ID-verified creator, 10 otherwise; how a group's quota counts is unclear (one report says a group got 10 with a verified owner). If Roblox refuses, the uploader stops and I report it.
- Not built in step 9: tuning the sounds in the Lab (they can't play in Studio until uploaded; the preview pack is the place to judge them). Until the impacts are uploaded, other players hear your old Tap, 10 dB quieter, in 3D.

## To listen to

- `store-assets/visual-review/swings-sound-preview/` (README.md lists every file): each layer alone, each family's single taps at its first and heaviest tier, 10 taps a second per family, a final blow, and the Rhythm Streak: `streak_climb_10_per_second.wav` (note 1 to the top, the sparkle from 4.8 s), `streak_break.wav` (the fizzle), `streak_final_blow.wav` (the chord). The sparkle is bright on purpose (9.5% of its energy above 6 kHz alone, 2.2% in the climb).

## To look at by eye

- The streak meter under the block bar (its pop on each step, the gold top, the shatter on a break, the gold flash with the chord): F4's Tap 10/s, then Stop.

- The fast chops (`design/fast_keys.png`; there are no recordings now).
- The smear's strength at tier 1 (subtle by design: 0.80 transparency, 0.05 s).
