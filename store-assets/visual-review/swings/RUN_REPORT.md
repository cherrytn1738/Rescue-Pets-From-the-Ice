# Swings: run report (checkpoint 2 to checkpoint 3)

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
| 9b | (this commit) | The Rhythm Streak (section 14): a step every 6 counted contacts to 8 (C major on the impact and tink), +6.25% ice damage a step to x1.5, crystals unchanged; a 0.75 s gap breaks it (fizzle), a predicted final blow during a streak plays the chord; Auto Pick never counts. Server: `TapBatch(count, seq, claim)`, `SwingRules.ServerStreak` (the claim capped at its count + the taps allowed, its own break after 1.4 s, reset on a rescue), `IceBlockService.Damage`'s ice-only extra, `Streak`/`StreakStep` before `TapSeq`. Client: `SwingStreak` (prediction, correction by the server's difference), the ledger takes the multiplied damage, `StreakMeter` under the block bar. Lab: a Streak group (the server's numbers sent with debug `SwingLabStreak`). `economy_sim.py --streak` | SwingRules (635), SwingConfig (9,028), Economy (1,250), FinalBlow (32), SoundRules (1,844); Play at 10/s: the client's count and the server's agree a batch behind, step 8 (x1.5) at 5.5 s, the meter hides after the break; the HP drop matched 59 server-counted strikes at their multipliers (75.3 taps' worth against 75.5); 844x390 and 667x375: the meter 144x29 px, text 17.8 px, clear of the menu and the settings button |

## Notes for the developer

- I stopped your Studio Play (it had run 40 minutes with no input while you were in another app) to run the specs in Edit mode.
- The idle's upper body differs slightly from each family's hold (torso turned 3.5°, head 3°): a small pop when a swing starts from the idle; not fixed.
- Roblox's rarer idle (the look-around, about 1 in 10) crouches deeper than the average idle, so a swing that starts during it can still lift the hips slightly.
- The fast chops have no `Cancel` marker: the cancel window is worked out from the timing (`SwingRules.Timing`'s `CancelAt`), not read from the animation. Other players' copies (step 12) will use the same timing.
- Studio prints "Assistant plugin version changed … Please restart Roblox Studio" (Roblox's own plugin). The MCP still works.

## Still to do

- Checkpoint 3: the "after" recordings with 12 taps/s takes, the copies in `swings-preview/`, run_specs and both audits, back to main.
- The Rhythm Streak, left for later steps: other players hearing your impacts at your note (step 12: the server already publishes `StreakStep`; their client should treat a step as 0 once your last contact is older than the break gap, since the server only updates it with your next batch), and the chord with the finisher swing (step 10: today it plays at the predicted final blow's contact, with the old tap).

- Not done from SWING_SPEC section 8: the Twinblade's fast chop alternating its two blades, and the Scythe's arc 20° bigger. Both need their own pose sets (and uploads); left for after checkpoint 3.
- The uploaded `<Variant>Heavy` animations are still the old stretched heavy swings: a live server would blend those with the new light poses until the swings are uploaded again. Studio builds every animation from the poses, so Studio and the recordings show the new ones.

- Upload plan (step 13): the 30 sounds. Roblox allows 100 audio uploads a month for an ID-verified creator, 10 otherwise; how a group's quota counts is unclear (one report says a group got 10 with a verified owner). If Roblox refuses, the uploader stops and I report it.
- Not built in step 9: tuning the sounds in the Lab (they can't play in Studio until uploaded; the preview pack is the place to judge them), and others hearing your impacts (step 12).

## To listen to

- `store-assets/visual-review/swings-sound-preview/` (README.md lists every file): each layer alone, each family's single taps at its first and heaviest tier, 10 taps a second per family, a final blow, and the Rhythm Streak: `streak_climb_10_per_second.wav` (note 1 to the top, the sparkle from 4.8 s), `streak_break.wav` (the fizzle), `streak_final_blow.wav` (the chord). The sparkle is bright on purpose (9.5% of its energy above 6 kHz alone, 2.2% in the climb).

## To look at by eye

- The streak meter under the block bar (its pop on each step, the gold top, the shatter on a break, the gold flash with the chord): F4's Tap 10/s, then Stop.

- The fast chops (`design/fast_keys.png` for now; the recordings come at checkpoint 3).
- The smear's strength at tier 1 (subtle by design: 0.80 transparency, 0.05 s).
