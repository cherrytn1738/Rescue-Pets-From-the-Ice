# TikTok clips v2: report (2026-12-17)

The three clips re-filmed on today's main: the ladder climb, titles on the roulette's candidates, the rarer tiers,
building attacks and the dark towers. They were filmed in Studio from the game itself and edited by script.
**Nothing was published, uploaded or posted.** The v1 clips (2026-12-14) are still on disk under their old names, and
their report is in Git history.

Every export is 1080x1920 (9:16), 30 fps, H.264 + AAC 48 kHz, in `store-assets/social/tiktok/` (on disk only: no
`.mp4` is in Git):

| Clip | `_music` (game music + sounds) | `_sfx` (game sounds only) | Length |
|---|---|---|---|
| 1. The big pull | `tiktok_1_big_pull_v2_music.mp4` (16.6 MB) | `tiktok_1_big_pull_v2_sfx.mp4` (16.6 MB) | 15.50 s |
| 2. The impossible odds | `tiktok_2_impossible_odds_v2_music.mp4` (13.3 MB) | `tiktok_2_impossible_odds_v2_sfx.mp4` (12.9 MB) | 17.50 s |
| 3. Before and after | `tiktok_3_before_after_v2_music.mp4` (17.5 MB) | `tiktok_3_before_after_v2_sfx.mp4` (17.5 MB) | 15.43 s |

The frame sheet is `TIKTOK_FRAMES_v2.png`: 6 frames per clip. The thin pink box on each frame is TikTok's safe area;
it is not in the videos.

**Post them only once the game is public.** Until then "Search: Rescue Pets From the Ice" finds nothing. Code
ICELAUNCH is in `CodesConfig` (500 crystals, no end date).

## Suggested captions and hashtags

**1. The big pull**
> Staged for the clip, but that's the game's real reveal and the odds it showed 😱 1 in 3,760,000,000. Could you pull
> one? Code ICELAUNCH for free crystals 🧊

`#roblox` `#robloxgames` `#rng` `#mythic` `#gaming`

**2. The impossible odds**
> 1 in 10,000,000,000,000. Nobody has found one yet 🧊 Will you be first? Code ICELAUNCH

`#roblox` `#robloxgames` `#rng` `#odds` `#gamedev`

**3. Before and after**
> Minute 1 vs hour 2 of rescuing pets from the ice ❄️ Three dark towers by hour 2. How far will you get? Code ICELAUNCH

`#roblox` `#robloxgames` `#beforeandafter` `#idlegame` `#progression`

## Honesty: where every number comes from

**Clip 1 is staged, and nothing on screen says it was luck.**
- The block was forced: the shot (`VideoShots` shot 9) puts an Aurora Glacier Titan on the plot, the way debug
  "force the next block" does. The title was left to the game's roll: "Curious" in the take used (the other takes
  rolled "Speedy" and "Daring").
- After that, everything is the game's own reveal, unchanged:
  - the roulette, each step's "1 in X" with its title under it (5.0 s: "1 in 286", "Clever");
  - the near miss, the slam and "MYTHIC!";
  - the new ladder climb, rung by rung from "Lucky!" to "Insanely Lucky!";
  - the name "Curious Aurora Glacier Titan" with "AURORA x3 · MYTHIC".
- The hook's "1 in 3,760,000,000" is the text the reveal showed. The editor reads it from the take's log (`VideoTools`
  logs every text of the reveal) rather than having it typed in. All three takes showed the same number: a Common
  title is about 1 in 42 whichever it is.
- That number includes the Studio save's luck, x2 from Lucky Ice (no rebirths): the save holds the pass as a gift,
  which `StudioIgnoreOwnedPasses` doesn't remove. The game marks it with the clover beside the number, and it is what
  the game really shows a Lucky Ice owner. Without luck the same Titan, variant and title would be rarer still.
- The hook, "This is what a 1 in 3,760,000,000 pull looks like", describes what such a pull looks like. It doesn't
  claim this one happened by chance. The suggested caption says outright that it's staged.

**Clip 2's odds are the game's own Luck window, seen as a plain player.**
- The player had a fresh save (`StudioFreshSave`), with `StudioIgnoreOwnedPasses` on. Before recording, the server
  reported luck 1, no luck sources and block level 1.
- The table is the window's VARIANTS tab: the variant names and the first column, the odds with no luck.
- At luck x1 the second column ("your luck") is identical, so it was left out to make the text bigger. The window's
  buy buttons were left out too, because their prices are this account's own discounted prices.
- Absolute Zero is "1 in 10T" there, `VariantConfig`'s 1 in 10,000,000,000,000. The hook says "1 in 10 TRILLION".
- The Titan after the table is shown as a preview, never as a pull:
  - a "PREVIEW" label and "What an Absolute Zero Glacier Titan looks like" are on screen the whole time;
  - no reveal plays;
  - the model is built on the client with the game's own looks (`PetLooks` and `PetVariants`: what an owned one looks
    like), standing on the plaza at night.

**"Nobody has found one yet" is still true.**
- `docs/STATUS.md` says the game has never been published and nothing is saved in the live store, so nobody outside
  your account can own an Absolute Zero.
- No live DataStore was read to check it, from Studio or anywhere else.
- Once the game is live, check the `VariantRolled` analytics event (Absolute Zero) before posting. If anyone has
  one, the line becomes "Almost nobody has found one", in the clip (`tools/make_tiktok.py`) and in the caption.

**Clip 3's states come from the game's economy sim on today's configs, and the clip says so on screen.**
- The run was `python tools/economy_sim.py --states=60,7200 --state-taps=4 --state-seed=1`: the game's real config
  and rules (the 10-minute first rebirth and its head start included), 4 taps a second, the Rhythm Streak on, no Auto
  Pick and no passes. The sim's player is in the group, which gives +10% crystals.
- The saves at 1:00 and 2:00:00 of play are loaded into a fresh Studio save for the shots
  (`src/server/VideoStates.luau`, generated).

| | Minute 1 (sim at 1:00) | Hour 2 (sim at 2:00:00) |
|---|---|---|
| Ice level | 4 | 71 |
| Rebirths | 0 | 5 (the 5th at about 1:50) |
| Buildings | 10 (4 Ice Pick Posts, 6 Heat Lamps) | 747 copies of the eight buildings |
| Dark towers (100 copies) | none | 3: Ice Pick Post 106, Heat Lamp 108, Chisel Mill 106 |
| Pets | 3 | 55 |

- "Hour 2" is the sim's own 2-hour mark: `Minute 1 vs Hour {N}` takes N from the state's seconds (7200 / 3600).
- Each block is a normal roll of its state's layer. The sim plays no Christmas event, so its saves have no holiday
  creature in the Book. Without this, the game wrapped every block as the player's "first Present Block", hiding the
  ice (`VideoService`, see `REFILM_REPORT.md`).
- The small line "the game's economy sim: 4 taps a second, no passes" is on screen through the clip.

## Choices made (no questions asked)

**Framing** (unchanged from v1)
- Clips 1 and 3 and the showcase were filmed with a true portrait camera.
  - Studio's viewport was set to 584x1102. The recorded part is the 584x1038 below Roblox's top bar, which can't be
    hidden, and above the Windows taskbar. The editor scales it up to 1080x1920.
- Clip 2's odds were filmed landscape (1920x1080). They are cropped and enlarged over the same frame, blurred.
- The reveal lays its texts out inside TikTok's safe area (`StudioRevealArea`, set by the recorder for portrait
  shots), so the "1 in X", the ladder and the name stay clear of TikTok's buttons.

**HUD**
- Hidden in every shot, except:
  - the reveal's own overlay in clip 1;
  - the Luck window in clip 2.
- Your name is hidden everywhere in the world: name boards, rank tag, leaderboards, the Hall of Fame.
- The debug and admin windows and edge buttons are hidden, and there are no "Dummy" plots in these takes.
- The recorder's frame code in the bottom-left corner (its privacy guard's proof that every frame is Studio's
  viewport) is covered in the edit.

**Clip 1's cut**
- The block with the Titan inside, the tap and the trembling (2.8 s), then one cut to just before the break.
- From there it is unbroken to the reveal's last beat. The name lands at 11.2 s, inside the brief's "about 12 s",
  with no further trim (the editor would cut early roulette steps only if the name came after 11.8 s).
- The ladder climb is never trimmed.
- The hook stays on until the game's own "MYTHIC!" slams in (7.4 s).

**Clip 2's timing** (as v1)
- The table holds 6 s, with a slow push in and a ring round the ABSOLUTE ZERO row.
- The showcase runs 9.5 s.

**Clip 3's camera** (as v1)
- The same high camera from the plaza side for both states, with a 0.36 s white-edged wipe and a flash between them.
- The hour-2 plot's dark towers stand at the frame's right edge, attacking the block with the other buildings.

**Takes** (the editor picks the one where the game ran smoothest)
- Clip 1: shot 9 take 2.
- Clip 2: shot 10 take 2 and shot 11 take 1.
- Clip 3: shot 12 take 2 and shot 13 take 2.

**Sound**
- Both mixes are rebuilt from each take's sound log, from the game's own ogg files.
- The `_music` mix uses the game's own Christmas music, never the store video's Creator Store track:
  - "O Christmas Tree" (ChristmasPlot) on the plot and "Jingle Bells" (ChristmasPlaza) at the plaza;
  - both are the game's own arrangements of public-domain melodies, uploaded by the group;
  - the music plays at the volume the game set each frame. That includes the grand reveal's real duck: clip 1's
    music goes quiet under the reveal, as in the game.
- The Book's "New!" card and page sounds are left out: that UI is hidden in the takes.
- Added as edit punctuation (as v1): the ready chime on every end card; in clip 2, the chime as the Absolute Zero row
  is ringed and the finisher's whoosh at the cut.
- Both mixes have the same gain (the music mix's peak at -1.5 dBFS). Measured:

| Clip | `_music` mean / peak | `_sfx` mean / peak |
|---|---|---|
| 1 | -21.5 / -1.4 dB | -21.7 / -1.6 dB |
| 2 | -20.6 / -1.5 dB | -28.6 / -2.6 dB |
| 3 | -23.0 / -1.5 dB | -25.6 / -1.9 dB |

**End card**
- 2 s over the clip's last frame, blurred and darkened.
- The game icon, "Search: Rescue Pets From the Ice", "Code: ICELAUNCH" and "free rewards".

## How to remake them

1. Solo Play in Studio, with Studio in front. Record:
   - `python tools/record_video_shots.py --tiktok 9 --takes 3 --raw store-assets/social/tiktok/raw/v2` on your
     Studio save, with `StudioIgnoreOwnedPasses` on;
   - then, in a Play with `StudioFreshSave` and `StudioIgnoreOwnedPasses` set in Edit,
     `--tiktok 10 11 13 12 --takes 3` (10 first, while luck is 1).
2. `python tools/make_tiktok.py` (or `1`, `2`, `3`, `--sheet`; `--take SHOT=N` to pick a take). It stops if a
   caption leaves the safe area, and it checks each export's size, codecs, frame rate and length.

## Still to check by eye and ear

- Watch and listen to all six on a phone. I checked frames and audio levels, not playback.
  - Clip 1's `_music`: the music fades under the build-up and is silent through the reveal (the game's own duck).
  - Clip 2's `_sfx`: almost silent apart from the two chimes and the whoosh. It is meant to sit under a TikTok sound.
- Clip 1, 11.3 s: the climb's "Insanely Lucky!" word passes over the Titan's chest for a moment, as it does in the
  game.
- After posting, check that TikTok's own caption and buttons don't cover anything at your account's layout.
