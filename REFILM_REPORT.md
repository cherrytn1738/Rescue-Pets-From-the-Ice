# Re-film on main: store video v4 and TikTok clips v2 (2026-12-17)

## Summary

- **Store video v4**: `store-assets/launch/video/store_video_christmas_v4.mp4`.
  - 29.95 s, 1920x1080, 60 fps, H.264 High, AAC 187 kbps, 50.0 MB; audio peak -1.76 dBFS.
  - Music: the cozy A bed ("Winter Hearth"), mixed as v3_cozyA, with the game sounds on top and the reveals' duck.
  - Frame sheet: `VIDEO_FRAMES_v4.png`.
  - Shots 1-6 re-filmed:
    - the buildings now visibly attack the ice in 1, 2, 4 and 5;
    - shot 3 is a full roulette with a title under every step;
    - shot 5 is by day and brighter;
    - shot 6 is the Mythic reveal with the new ladder climb (to "Insanely Lucky!") and today's "1 in 3,760,000,000".
  - Shots 7 and 8 are kept from v2: unchanged.
- **TikTok clips v2**, in `store-assets/social/tiktok/`: `tiktok_1_big_pull_v2`, `tiktok_2_impossible_odds_v2` and
  `tiktok_3_before_after_v2`.
  - Each comes in `_music` (the game's own Christmas music) and `_sfx` versions.
  - 1080x1920, 30 fps, 15.50 / 17.50 / 15.43 s. Frame sheet: `TIKTOK_FRAMES_v2.png`.
  - `TIKTOK_REPORT.md` has the captions, hashtags and honesty notes.
- Hooks, with the real numbers:
  - "This is what a 1 in 3,760,000,000 pull looks like 😱": the reveal's own text, which includes the Studio save's
    x2 luck from a gifted Lucky Ice pass (the clover). The name lands at 11.2 s.
  - "Absolute Zero is 1 in 10 TRILLION 🧊", with "Nobody has found one yet": still true, the game has never been
    published.
  - "Minute 1 vs Hour 2", from today's pacing sim: level 71, 5 rebirths and 3 dark towers at 2:00:00.
- Fixes made on the way, each in its step below:
  - the recorder's portrait calibration (the taskbar, Windows' window-size clamp);
  - the sim states' blocks were all Present Blocks;
  - the recorder now restores a maximised Studio window.
- Nothing was published, uploaded or posted. No `.mp4` is in Git.
- Studio had the Roblox place open (placeId 88645847284794, `persistedToCloud: true`), was never saved, and is left in
  Edit with no Workspace attributes. Every Play used the Studio store or a fresh in-memory save.
- The keep-awake helper is stopped.


## Step 1: what changed since v2, shot by shot

The v2 video (2026-12-13) was compared with main today (building attacks, the ladder climb, rarer tiers with the
pity, titles on the roulette's candidates, the 10-minute first rebirth and its head start).

| Shot | v2 | Today | Decision |
|---|---|---|---|
| 1 Hook | a Mythic block cracking at night | the save's own buildings now hit the block (flames, beams, the crane's ball) | re-film |
| 2 Swings | a Rhythm Streak to a Crescendo, HUD on | the buildings hit the block during the swings, and their sounds play | re-film |
| 3 Rescue | a Snow Bunny's quick reveal, "1 in 1,020" | the Snow Bunny is now 1 in 6 at the Frozen Core before its title; the full roulette shows a title under every step's "1 in X" | re-film as a full reveal |
| 4 Build | an Ice Pick Post rises and evolves, not attacking | every tier pecks the ice | re-film, framed to show the pecks |
| 5 Dark tower | the Eclipse Tower rises at pink dusk, very dark | the tower attacks with a sunbeam; v2's camera looked into the sun | re-film by day, a wide view from the tower's sunny side |
| 6 Mythic reveal | "1 in 28,000,000", ladder to "Super Lucky!" | Mythic is now 0.008% at the Frozen Core; the ladder climbs rung by rung | re-film |
| 7 Plaza walk | the four giants at night | other plots' attacks show only within 70 studs, so nothing new from the plaza; no look changes since | keep v2's take |
| 8 End card | a still of a glowing block | a still: unchanged | keep v2's take |

## Step 2: the recorder's privacy guard

`tools/record_video_shots.py` had no guard. It now works like `tools/record_swings.py`:
- it waits for 20 s without keyboard or mouse input before bringing Studio to the front;
- while ffmpeg records, every 20 ms, Studio must be the front window and own every point of a grid over the
  recorded area, or the take is killed and deleted unviewed;
- every recorded frame must carry the frame code `VideoTools` draws in the bottom-left corner (13 squares, 108x12 px),
  or the take is deleted unviewed. The editors cover the code with ffmpeg's `delogo`;
- the calibration screens are grabbed only from Studio's own window while the guard passes, and never saved.

## Step 3: the v4 storyboard (`src/replicated/VideoShots.luau`)

- **Shot 3**: the game's own camera and a forced full reveal (`Reveal = "Full"`), so the roulette's steps with their
  titles show. Tested: "Nimble Snow Bunny", full, "1 in 286" (the Snow Bunny is 1 in 6.8 before its title, so it
  doesn't climb the ladder: the "1 in X" includes the title's odds, the ladder uses creature x variant).
- **Shot 4**: a camera behind the Ice Pick Post and to its side, the post in front on the left and the block's face
  beyond it, so every peck's lazy-tongs arm crosses the frame to the ice (`BuildAngles`, in studs; FOV 45 to bring
  the block closer). An attack is fired at each tier (`Attacks`: `BuildingAttacks.FireNow`, Studio only), 0.6 s after
  each evolution.
- **Shot 5**: by day, a wide view of the whole 80-stud Eclipse Tower from its sunny side (the sun turned 50 degrees so
  the block shows beside it, 54 studs out, a slow 4-stud push-in). The rise still darkens the sky for 3.6 s (the
  game's own moment), but the tower, the snow and the block stay readable, and the light comes back for the sunbeam.
- `src/server/VideoStates.luau` regenerated on today's configs (`--states=60,7200 --state-taps=4 --state-seed=1`):
  minute 1 is run 1 at level 4 (a Heat Lamp and Ice Pick Posts); hour 2 is run 6 at level 71 with three dark towers
  (Ice Pick Post 106, Heat Lamp 108, Chisel Mill 106) and 55 pets.

## Step 4: the store takes (shots 1-6)

`python tools/record_video_shots.py 1 3 4 5 6 2 --takes 3 --raw store-assets/launch/video/raw/v4`, solo Play on the
Studio save: 18 takes, every frame with a valid frame code, no guard stop. One take was unusable: shot 6 take 2 has no
sync flash in its first 2.5 s, so the editor skips it.

What the takes show (from their logs):
- Shot 3: the Snow Bunny's full reveal, 8 roulette steps, each with its title ("1 in 6,570", "1 in 23,500", ...),
  landing on "1 in 286" (take 2: "Brave Snow Bunny").
- Shot 4: all four pecks started (0.70, 1.60, 2.70, 3.80 s) and each tongs arm reaches the face.
- Shot 5: the eruption's boom at 1.48 s, the forced sunbeam at 3.2 s, the light back from 3.6 s. Every other
  building on the save attacks the block too (flames, chisels, the crane's ball).
- Shot 6: a forced Aurora Glacier Titan with the game's own random title: "Sleepy Aurora Glacier Titan",
  "1 in 3,760,000,000", the ladder climbing five rungs to "Insanely Lucky!" (slam 8.73 s, climb 9.23-10.90 s,
  reveal 12.14 s). The number includes the Studio save's luck, x2 from Lucky Ice (the save holds the pass as a gift,
  so `StudioIgnoreOwnedPasses` leaves it; no rebirths). The clover beside it says so, as for any player with luck.

Shot 4 was recorded again after the first edit: in its first and third cuts the station's name label was clipped at
the frame's top-left corner and the first post sat half out of frame; those two cuts now aim a little nearer the post.

## Step 5: the TikTok takes (shots 9-13)

Into `store-assets/social/tiktok/raw/v2/` (not in Git), 3 takes of each, every frame with a valid frame code, no
guard stop:
- shot 9 on the Studio save with `StudioIgnoreOwnedPasses`;
- shots 10, 11, 13 and 12 in one Play with `StudioFreshSave` and `StudioIgnoreOwnedPasses` (10 first: luck 1, no
  sources, level 1, checked on the server before recording).

What the takes show:
- Shot 9: a forced Aurora Glacier Titan, its title the game's own roll (Speedy, Curious, Daring), "1 in 3,760,000,000"
  on all three (a Common title is about 1 in 42 each, so they all give the same number), the climb from "Lucky!" to
  "Insanely Lucky!" (slam about 8.7 s into the shot, the name at 12.1 s).
- Shot 10: the Luck window's VARIANTS tab at luck x1: Absolute Zero "1 in 10T" in both columns. The crop the editor
  uses for the table still frames it (NORMAL to ABSOLUTE ZERO, the buy buttons and their prices outside).

Two fixes to the recorder on the way (`tools/record_video_shots.py`):
- the portrait calibration grabbed the whole window, so the Windows taskbar over its bottom failed the privacy
  guard on every grab: it now grabs only the work area above the taskbar;
- Windows began clamping Studio's window to 1940x1100 (the screen's maximum track size; minutes earlier the
  landscape stretch to 2275x1526 had worked), too short for the portrait viewport (1102 px): `move_window` now
  passes `SWP_NOSENDCHANGING`, which skips that clamp.

Shots 12 and 13 were recorded twice. In the first set both blocks were Christmas Present Blocks: the sim's save has
no holiday creature in its Book, so the game wraps every new block as the player's "first Present Block", which hid
the layer's ice (the point of the before and after). `VideoService` now rolls a state shot's block as a normal roll
of its own layer (`BlockRules.RollCreature`, forced like the other shots' creatures; spec check added in
`tests/Video.spec.luau`, 7455 checks pass), and the second set shows minute 1's pale surface ice and hour 2's dark
deep ice, the dark towers and the other buildings attacking it.

## Step 6: the edits

**Store video v4** (`python tools/make_store_video.py`):

| Shot | Take | Beats (126 bpm) | In the video |
|---|---|---|---|
| 1 Hook | v4 take 1 | 5 | 0.00-2.38 s |
| 2 Swings | v4 take 1 | 8 | 2.38-6.19 s |
| 3 Rescue | v4 take 2 ("Brave Snow Bunny", "1 in 286") | 8 | 6.19-10.00 s |
| 4 Build | v4 take 2 (the re-recorded set; pecks at 0.70, 1.62, 2.72, 3.82 s) | 8 | 10.00-13.81 s |
| 5 Dark tower | v4 take 2 | 7 | 13.81-17.14 s |
| 6 Mythic reveal | v4 take 3 | 20 | 17.14-26.67 s |
| 7 Plaza walk | v2 take 2 | 3 | 26.67-28.10 s |
| 8 End card | v2 take 3 | to the end | 28.10-29.95 s |

- 29.95 s overall. Only build-ups were trimmed:
  - shot 3 starts just before the tap;
  - shot 4 ends 0.55 s after its last peck;
  - shot 6 has two jump cuts in its build-up (the tremble, the first roulette steps).
- Shot 6 is unbroken from the near miss through the slam, the whole ladder climb and the landing to the name
  (the take's 6.86-14.71 s).
- Shot 3's "Rescue the creatures inside" overlay fades out 0.35 s before the reveal, so it never covers the name.
- Shot 5 has its own grade (gamma 1.25, a little more saturation): the rise's darkening still shows, but the tower,
  the snow and the block read clearly.
- Sound:
  - the cozy A bed ("Winter Hearth (Cozy Piano & Strings)", asset 100446674729390, the same file and mix as
    `store_video_christmas_v3_cozyA.mp4`), -1.6 dB against v2's music;
  - in over the first second and out over the end card, more duck under the Rhythm Streak, and the game's own
    duck under the full reveals (shots 3 and 6);
  - every game sound rebuilt from the takes' sound logs.
- The frame code in each v4 take's corner is covered with `delogo`. The editor's self-check found no sync flash and
  no debug buttons in 180 frames (every 10th).
- A first edit had clipped shot 4's label and left the first post half out of frame. Shot 4 was re-recorded
  (step 4), and the sheet now shows the whole T1 post with its tongs arm reaching for the ice, and the label in full.

**TikTok clips v2** (`python tools/make_tiktok.py`): see `store-assets/social/tiktok/TIKTOK_REPORT.md`.
- Takes:
  - clip 1: shot 9 take 2 ("Curious Aurora Glacier Titan");
  - clip 2: shot 10 take 2 and shot 11 take 1;
  - clip 3: shot 12 take 2 and shot 13 take 2 (the second set).
- Clip 1 needed no trim to land by about 12 s: the name comes at 11.15 s, and the hook stays until "MYTHIC!" (7.4 s).
- Clip 3's caption is "Minute 1 vs Hour 2". The stats come from the sim's saves:
  - minute 1: "Ice level 4", "10 buildings";
  - hour 2: "Ice level 71 - 5 rebirths", "3 dark towers, 747 buildings".
- Loudness (mean / peak), `_music` against `_sfx`:
  - clip 1: -21.5 / -1.4 dB against -21.7 / -1.6 dB;
  - clip 2: -20.6 / -1.5 against -28.6 / -2.6;
  - clip 3: -23.0 / -1.5 against -25.6 / -1.9.

## Still to check by eye and ear

- Watch and listen to the store video and all six clips on a phone: I checked frames, lengths and levels, not
  playback.
- Shot 5: whether the eclipse sunbeam reads well enough. It is a glow on the block's face rather than a long beam,
  since the wide view keeps the whole 80-stud tower in frame.
- Shot 2's HUD shows your real crystal count (739M-828M) and the rate, as v2 did.
- Studio's place was never saved. Nothing in it changed, so there is nothing to save.
