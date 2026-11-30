# Christmas event report

Branch `christmas`. Updated after every step.

## Look at these first

(filled in as the shots are taken)

## Status

| Part | State |
|---|---|
| 0. The event switch (EventConfig, admin command, debug action) | done (spec `tests/Event.spec.luau`) |
| 1. Decorations | in progress (models being built) |
| 2. Holiday pets | done: both pets built (voxel skill), portraits uploaded (pending moderation), Holiday tab, candy-cane skin |
| 3. Present Blocks | code done (server, wrap, burst); waiting for the bow/tag models and the pets |
| 4. Santa hats | done: checked on all 24 pets (`tools/studio/hat_check.luau`); the Kitsune's raised and widened |
| 5. Advent calendar | done (window, server, spec); tested in Play |
| 6. Music and sound | done: two carol arrangements and two sounds, uploaded as the group (**pending moderation**), wired in |
| 7. Store page and launch extras | to do |
| 8. Off check and audit | to do |

## Calls I made while you were away

- **Event dates:** on from 00:00 UTC on 1 December through the end of 6 January (`EventConfig.Christmas`: Start "2026-12-01", End "2027-01-06", like a code's Expires date).
- **The admin switch** is saved in a small live-ops DataStore (`IcePets_LiveOps`, key `EventOverrides`) and sent over MessagingService, so servers started later follow it too (every server re-reads it every 5 minutes as a backup). States: On, Off, Calendar (back to the dates). In Studio it never touches the store (this server only), like AnnounceAll.
- **Present Block at the event's end:** a Present Block still on the mound is unwrapped: same HP left, a normal creature of its layer.
- **First-run guarantee:** a Present Block never replaces the first run's guaranteed Rare, and a Gingerbread Penguin (Rare) doesn't count as that Rare.
- **Odds screen:** the only odds screen in the game is the shop's INFO (Robux items). Present Blocks aren't sold, so their chances are on the Book's new Holiday tab (1 in 8; each creature's share) and in the design doc.
- **Holiday tab after the event:** stays visible for anyone who rescued a holiday creature (it's their collection); hidden for everyone else.
- **Candy-cane vs golden skin:** with both earned, the golden one shows (it's the harder one).
- **Santa hats switch:** what *you* see, on every pet (like reduced effects), not what your pets wear for others.
- **Advent minimum:** a crystal door pays at least 100 crystals (a brand-new player's income is tiny), like the daily chest's minimum.
- **Advent Comet Power** lasts while you stay in the server (like a comet's), stacking onto any running.

## What you must do by hand

- Save the place in Studio, then back it up (File > Save to File As...): the Christmas templates live only in the place file.

## Log

- Part 0 (switch) and the code for Parts 3-5: EventConfig/EventRules, EventService (clock + admin/debug override), DecorService (places the decorations once the templates exist), Present Blocks in IceBlockService (+ IceBlockLook wrap and burst), AdventService + AdventWindow, SantaHat (+ PetFollow, RescueMoment), the Book's Holiday tab, the candy-cane tool skin (PickService), MERRYXMAS (event-only codes), event music switching (MusicPlayer), the Santa hats setting, ChristmasLights.client (bulbs dimmer by day). Save: `CurrentBlock.Present`, `Advent { Year, Opened }`, `Settings.SantaHats` (checks in `tests/PlayerData.spec.luau`). Specs: 28/29 pass; SoundRules waits for the sleigh-bell and present sounds to be uploaded.
- Part 2: GingerbreadPenguin (Rare, 87 boxes) and JingleReindeer (Epic, 109 boxes; fairy-light bulbs glow, dimmer by day) built with `tools/pets/build_pet.py` (sheets: `store-assets/creatures/GingerbreadPenguin/sheet.png`, `store-assets/creatures/JingleReindeer/sheet.png`). Portraits `Creature_GingerbreadPenguin` (123272342576730) and `Creature_JingleReindeer` (140109717034813) uploaded as the group: **pending moderation** at upload.
- Part 4: hats checked on every pet in Play (`tools/studio/hat_check.luau`, run in the client): they sit on the heads and follow them; the giants use per-creature fits (`SantaHat` HAT_FIT).
- Part 6: `tools/make_music.py` synthesises two original instrumental arrangements (no samples, no vocals): **"Jingle Bells"** (James Lord Pierpont, **1857**) for the plaza (95 s loop, 126 bpm, bells, piano, pizzicato, sleigh-bell shaker) and **"O Christmas Tree"** (O Tannenbaum, traditional German melody, Ernst Anschütz's version of **1824**) for the plots (86 s loop, 3/4, music box and felt piano). Loops checked sample-exact at the seam. Uploaded as group audio: ChristmasPlaza 83249994207617, ChristmasPlot 139543942528193; sounds SleighBells 87117245417727 and PresentOpen 78347573352981 (all **pending review** at upload; Roblox didn't refuse any). In `AudioConfig.EventMusic.Christmas` and `AudioConfig.Sfx`, the carol and year beside each id. The normal `AudioConfig.Music` ids stay empty.
