# TikTok clips: report (2026-12-14)

Three vertical clips for TikTok, filmed in Studio from the game itself and edited by script. **Nothing was published, uploaded or posted.**

Every export is 1080x1920 (9:16), 30 fps, H.264 + AAC 48 kHz, 15.4-17.5 s, in `store-assets/social/tiktok/` (on disk only: no `.mp4` is in Git):

| Clip | `_music` (game music + sounds) | `_sfx` (game sounds only) | Length |
|---|---|---|---|
| 1. The big pull | `tiktok_1_big_pull_music.mp4` | `tiktok_1_big_pull_sfx.mp4` | 15.43 s |
| 2. The impossible odds | `tiktok_2_impossible_odds_music.mp4` | `tiktok_2_impossible_odds_sfx.mp4` | 17.50 s |
| 3. Before and after | `tiktok_3_before_after_music.mp4` | `tiktok_3_before_after_sfx.mp4` | 15.43 s |

The frame sheet is `TIKTOK_FRAMES.png`: 6 frames per clip. The thin pink box on each frame is TikTok's safe area; it is not in the videos.

**Post them only once the game is public.** Until then "Search: Rescue Pets From the Ice" finds nothing. Code ICELAUNCH is active (500 crystals, no end date).

## Suggested captions and hashtags

**1. The big pull**
> Staged for the clip, but that's the real reveal and its real odds 😱 Could you pull one? Code ICELAUNCH for free crystals 🧊

`#roblox` `#robloxgames` `#rng` `#mythic` `#indiegame`

**2. The impossible odds**
> 1 in 10,000,000,000,000. Nobody has found one yet 🧊 Will you be first? Code ICELAUNCH

`#roblox` `#robloxgames` `#rng` `#odds` `#gamedev`

**3. Before and after**
> Minute 1 vs hour 2 of rescuing pets from the ice ❄️ How far will you get? Code ICELAUNCH

`#roblox` `#robloxgames` `#beforeandafter` `#idlegame` `#progression`

## Honesty: where every number comes from

**Clip 1 is staged, and nothing on screen says it was luck.**
- The block was forced: the shot (`VideoShots` shot 9) puts an Aurora Glacier Titan on the plot, the way debug "force the next block" does. The title was left to the game's roll and came out "Gentle".
- After that, everything is the game's own reveal, unchanged: the roulette, the near miss, the slam, "MYTHIC!", the ladder (Lucky! to Ultra Lucky!) and the name "Gentle Aurora Glacier Titan" with "AURORA x3 · MYTHIC".
- The hook's "1 in 28,000,000" is the text the reveal showed. The editor reads it from the take's log (`VideoTools` logs every text of the reveal) rather than having it typed in.
- That number includes the save's luck, which the game marks with the clover beside it: rank luck x1.1, from the Studio save.
- The hook, "This is what a 1 in 28,000,000 pull looks like", describes what the pull looks like. It doesn't claim this one happened by chance. The suggested caption says outright that it's staged.

**Clip 2's odds are the game's own Luck window, seen as a plain player.**
- The player had a fresh save, with `StudioIgnoreOwnedPasses` on. In that Play the server reported luck 1, no luck sources and no passes.
- The table is the window's VARIANTS tab: the variant names and the first column, the odds with no luck.
- At luck x1 the second column ("your luck") is identical, so it was left out to make the text bigger. The window's buy buttons were left out too, because their prices are this account's own discounted prices.
- Absolute Zero is "1 in 10T" there, `VariantConfig`'s 1 in 10,000,000,000,000. The hook says "1 in 10 TRILLION".
- The Titan after the table is shown as a preview, never as a pull:
  - a "PREVIEW" label and "What an Absolute Zero Glacier Titan looks like" are on screen the whole time;
  - no reveal plays;
  - the model is built on the client with the game's own looks (`PetLooks` and `PetVariants`: what an owned one looks like), standing on the plaza at night.

**"Nobody has found one yet" is true.**
- `docs/STATUS.md` says the game has never been published and nothing is saved in the live store, so nobody outside your account can own an Absolute Zero.
- No live DataStore was read to check it, from Studio or anywhere else.
- Once the game is live, check the `VariantRolled` analytics event (Absolute Zero) before reposting. If anyone has one, the caption becomes "Almost nobody has found one".

**Clip 3's states come from the game's economy sim, and the clip says so on screen.**
- The run was `python tools/economy_sim.py --states=60,3600,7200 --state-taps=4 --state-seed=1`.
- That is the doc's main scenario (`docs/ECONOMY_FIRST_2_HOURS.md`): the game's real config and rules, 4 taps a second, the Rhythm Streak on, no Auto Pick and no passes. The sim's player is in the group, which gives +10% crystals.
- The saves at 1:00 and 2:00:00 of play are loaded into the Studio save for the shots (`src/server/VideoStates.luau`, generated).

| | Minute 1 (sim at 1:00) | Hour 2 (sim at 2:00:00) |
|---|---|---|
| Ice level | 4 | 42 |
| Rebirths | 0 | 4 (the 4th at about 1:58) |
| Buildings | 10 (4 Ice Pick Posts, 6 Heat Lamps) | 563 copies of the eight buildings |
| Pets | 3 | 55 |

- The doc gives about 3.7 rebirths in 2 hours at 4 taps a second (mean of 3 runs), so this seed's 4 is typical, not cherry-picked.
- The small line "the game's economy sim: 4 taps a second, no passes" is on screen through the clip.

## Choices made (no questions asked)

**Framing**
- Clips 1 and 3 and the showcase were filmed with a true portrait camera.
  - Studio's viewport was set to 584x1102. The recorded part is the 584x1038 below Roblox's top bar, which can't be hidden, and above the Windows taskbar. The editor scales it up to 1080x1920.
  - 584 px native is softer than a 1080 px capture. A 1080-wide portrait viewport doesn't fit a 1080-tall screen.
- Clip 2's odds were filmed landscape (1920x1080). They are cropped and enlarged over the same frame blurred.

**The reveal's text in portrait** (new Studio switch `StudioRevealArea`)
- At normal sizes, the reveal's "1 in X", ladder and name would spill into TikTok's button column.
- With the switch, the reveal lays its texts out inside a rectangle. The recorder sets that rectangle to TikTok's safe area for the portrait shots.
- In normal play nothing changes.

**HUD**
- Hidden in every shot, except:
  - the reveal's own overlay in clip 1;
  - the Luck window in clip 2.
- Your name is hidden everywhere in the world, as in the store video's takes: name boards, rank tag, leaderboards, the Hall of Fame.
- The debug and admin windows and edge buttons are hidden. There are no "Dummy" plots in these takes.

**Clip 1's cut**
- The block with the Titan inside, the tap and the trembling (2.9 s), then one cut to just before the break.
- From there it is unbroken to the reveal's last beat ("1 in X" back with a burst). The name lands 11.0 s in.
- The hook stays on until the game's own "1 in X" arrives.
- The end is before the reveal's bars leave, because the game camera's snap back looked messy.

**Clip 2's timing**
- The table holds 6 s: its last frame is held 1.6 s while the push-in and the ring go on.
- The showcase runs 9.5 s. Its orbit shot was lengthened to 10 s for this.

**Clip 3's camera**
- The same high camera from the plaza side for both states, with a 0.36 s white-edged wipe and a flash between them.
- In portrait the whole plot can't fit: the front pads (where minute 1's two buildings stand) are at the edges, partly cut.
- I tried a lower, closer camera; it made the ice block dominate and cut the side stations, so I kept the high one.

**Takes**
- Clip 1: shot 9 take 2 (both takes showed the same "1 in 28,000,000").
- Clip 2: shot 10 take 1 and shot 11 take 1.
- Clip 3: shot 12 take 3 and shot 13 take 2. These are the second takes after each state change. Shot 13's first take broke its block, because the loaded state's block was already held for the final blow.

**Sound**
- Both mixes are rebuilt from each take's sound log, from the game's own ogg files.
- The `_music` mix uses the music track that was playing (ChristmasPlot on the plot, ChristmasPlaza at the plaza) at the volume the game set each frame. That includes the grand reveal's real duck: clip 1's music goes quiet under the reveal, as in the game. The music comes back up over the end card.
- Left out: the Book's "New!" card and page sounds, whose UI is hidden in the takes.
- Added as edit punctuation:
  - every clip: the ready chime on the end card;
  - clip 2: the ready chime as the Absolute Zero row is ringed, and the finisher's whoosh at the cut. The Luck window and the showcase are near silent, so the `_sfx` version would otherwise be almost empty.
- Both mixes have the same gain (the music mix's peak at -1.5 dBFS), so every game sound is equally loud in each.

**End card**
- 2 s over the clip's last frame, blurred and darkened.
- The game icon (`icon_snow_bunny_ai.png`), "Search: Rescue Pets From the Ice", "Code: ICELAUNCH" and "free rewards".

## How to remake them

1. Solo Play in Studio, with Studio in front. Record:
   - `python tools/record_video_shots.py --tiktok 9` on your Studio save, with `StudioIgnoreOwnedPasses` on;
   - then, in a Play with `StudioFreshSave` and `StudioIgnoreOwnedPasses` set in Edit, shots 10 (first, while luck is 1), 11, 13 and 12, with `--takes 2` for the state shots.
2. Pick the takes at the top of each clip function in `tools/make_tiktok.py`.
3. Run `python tools/make_tiktok.py` (or `1`, `2`, `3`, `--sheet`). It stops if a caption leaves the safe area, and it checks each export's size, codecs, frame rate and length.

## Still to check by eye and ear

- Watch and listen to all six on a phone. I checked frames and audio levels, not playback.
  - Clip 1's `_music`: the music fades under the build-up and is silent through the reveal (the game's own duck).
  - Clip 2's `_sfx`: almost silent apart from the two chimes and the whoosh. It is meant to sit under a TikTok sound.
- Clip 3: decide whether the minute-1 and hour-2 difference reads strongly enough at phone size. The hour-2 stations are tier 3-4, not dark towers yet.
- After posting, check that TikTok's own caption and buttons don't cover anything at your account's layout.
