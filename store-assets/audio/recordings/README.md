# Recordings for the swing sounds

Any layer of the swing sounds can be a real recording instead of `tools/make_sfx.py`'s synthesis. Put WAV files in a
folder named after the layer and run `python tools/make_sfx.py` again: the generator loads them (`recorded()` in
make_sfx.py) in place of its own, then the swing files are rebuilt. Delete the folder to go back to the synthesis.

| Folder | Replaces | Kept to | Variants |
|---|---|---|---|
| `crunch/` | the short hard-candy crunch under every family's impact | 90 ms, 300 Hz up to the family's lowpass (2.6-3.4 kHz) | the files in name order, cycling: impact 1-3 of the pick take files 1-3, the hammer's 4-6, ... |
| `thock_pick/`, `thock_hammer/`, `thock_axe/`, `thock_sword/`, `thock_spear/` | that family's thock (impact variants 1-3: files 1-3) | the family's impact length (90-150 ms), 80 Hz - 4 kHz | 3 |
| `note_pick/` ... `note_spear/` | that family's marimba note: **a C** (the game plays it at other pitches for the scale and the chords) | its length (0.45-0.8 s) | 1 |
| `sparkle/` | the tiny-bell sparkle | 300 ms, from 1.5 kHz | 2 |
| `thump/` | the heavy tiers' body thump | 150 ms, 60 Hz - 1.2 kHz | 1 |

Each recording is made mono at 44.1 kHz, its silent start cut, cut to the length above with a short fade,
band-limited and set to the level of the synthesised layer it replaces. Record in a quiet room, the phone 10-30 cm
away, many single takes; keep the best ones, each its own file. The files here are the developer's own (licence: the
game's own).
