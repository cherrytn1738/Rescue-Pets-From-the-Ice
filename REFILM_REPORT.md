# Re-film on main: store video v4 and TikTok clips v2 (2026-12-17)

## Summary

(in progress: written as the work goes)

Nothing was published, uploaded or posted. Studio had the Roblox place open (placeId 88645847284794,
`persistedToCloud: true`) and was never saved. Every Play used the Studio store only.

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
