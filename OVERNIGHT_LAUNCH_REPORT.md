# Overnight launch report (2026-11-30 to 12-01)

Branch `overnight-launch`. Updated after every step.

## Look at these first

1. `store-assets/visual-review/FINAL_REVIEW.png` (PC) and `FINAL_REVIEW_PHONES.png` (844x390 and 667x375): every
   window, the HUD, the plaza and a plot by day and at night with the event on and off, the tutorial, the new hats.
   The whole game in a few minutes.
2. **Listen** to the two new music tracks: `store-assets/audio/music/WinterPlaza.ogg` ("Snowy Plaza") and
   `WinterPlot.ogg` ("Warm Igloo").
3. `store-assets/visual-review/christmas/player_hat_r15_plain.jpg`, `player_hat_r6.jpg`, `player_hat_big_hair.jpg`,
   `player_hat_big_hat_hidden.jpg`: the Santa hat on different avatars.
4. `store-assets/visual-review/first-15-minutes/`, these first:
   - `pc_01_join.jpg`: PLOT lit at spawn;
   - `pc_06_after_buy_build_closes.jpg`;
   - `pc_07_first_present_block_equip_step.jpg`: the first Present Block on block 2;
   - `pc_09_tutorial_done.jpg`;
   - `phone_06_first_rescue.jpg` and `phone_07_equip_step.jpg`: the rescue banner, then the step.
5. `store-assets/visual-review/ui/giant_behind_window_667x375.jpg` (and `_844x390`, desktop): no black shape above the
   window.
6. `store-assets/visual-review/christmas/spawn_event_on.jpg` and `spawn_event_off.jpg`: the spawn without the title sign.
7. `store-assets/visual-review/perf/busy_plaza_night_844x390.jpg`: 8 players' worth of giants at night, phone-sized.

## By hand (in order)

1. **Save the place and back it up** (File > Save, then copy the .rbxl somewhere safe). Tonight removed
   `ServerStorage.PlazaTemplates.WelcomeArch` (the title sign) from the place; nothing else in the place changed, and
   no test switch or test object is left in it.
2. Pull `main` (this branch is merged into it) and reconnect the Rojo plugin if needed.
3. Listen to the two music tracks (both already approved by Roblox). If you don't like one, `AudioConfig.Music` takes
   any other id.
4. Optional: archive the unused welcome arch asset 87461533955436 on the Creator Hub.
5. Decide on the phone performance of a server full of maxed players (Part 6, "Still heavy"): far versions of the
   Legendary stations would be the next step.
6. Then `docs/LAUNCH_CHECKLIST.md`, from its "What's left, in order" list: experience settings, publish, a real test
   purchase, the first hour live.

## Parts

| Part | State |
|---|---|
| 1. Black pet shape behind windows | done |
| 2. Remove the title sign | done |
| 3. Santa hats on players | done |
| 4. First 15 minutes | done |
| 5. Security check | done |
| 6. Busy server, phone-sized | done |
| 7. Music after Christmas | done (both approved by Roblox) |
| 8. Final review sheet | done |

## Part 1: the black shape above the Pets window on phones

**The cause: it was not a following pet.** It was the creature frozen in your own ice block.
- **Why it turned black:** the frozen creature is meant to be dark, with a frosty outline (a Highlight). While a
  window is open, Roblox blurs the world behind it, but it draws two things unblurred: a model with a Highlight, and
  an opaque model seen through the ice block's see-through shell. So the creature came out as a sharp, solid black
  shape with a crisp blue edge over the blurred world.
- **Why only on phones:** on PC the window covers your block. On a phone the window sits lower on the screen, so the
  top of the block, with the creature's head, shows above it.
- **How I found it:** in the same Play, hiding the ice block's own meshes left the shape; hiding only the frozen
  creature removed it. Turning the outline off still left a sharp black creature; making the creature 75%
  see-through let it blur with the rest.

**The fix:**
- While any window is open, the frozen creature turns see-through (`PetFade` rule `Frozen`) and its outline is off
  (`IceBlockLook`). It blurs with the rest of the world, and comes back the moment the window closes.
- The Comet Power glow on characters (also a Highlight) is off while a window is open, for the same reason (`CometView`).
- **Following pets:** they already faded evenly behind a window: every mesh, the glow and the Santa hat. Two gaps,
  now fixed (`PetFollow`):
  - A faded pet's light, embers, Mythic aura and sparkles now go out with it (the aura used to hang on for 2.5 s).
  - Another player's Golden giant beyond 80 studs drew its far version, in normal colours, on top of its gold meshes.
    It now keeps the gold meshes at any distance.

**Checked:**
- **Every window, every size, both looks:** 9 windows (Pets, Book, Shop, Upgrades, Build, Rebirth, Advent, Codes,
  Settings) x 3 sizes (PC, 844x390, 667x375) x camera close and far x day and night. That is 108 pictures in
  `store-assets/visual-review/behind-windows/`, retaken with `python tools/visual_review.py behind-windows`; that
  category stays out of a full review run. All four giants and three smaller pets were following.
- **Result:** no black shape anywhere. Pets behind a window fade evenly, Santa hats included; pets beside it stay
  solid.
- **Shots:** the Pets window shots were retaken with seven pets equipped (`ui/window_pets*`), plus a new
  `ui/giant_behind_window` at each size.

## Part 2: the title sign is gone

- **Removed:**
  - the welcome arch's code in `PlazaService`, which built the invisible "Welcome" part with the title on both
    faces and dressed it with the arch (or a plain dark-blue box when the template was missing);
  - `MapConfig.PlazaModels.WelcomeArch`;
  - `tools/blender/plaza_welcome.py`, `store-assets/plaza/WelcomeArch.fbx` and its renders, and its entries in both
    plaza manifests;
  - `ServerStorage.PlazaTemplates.WelcomeArch` in the place (Edit mode). **Save the place** so it stays gone.
- **Why the blue box can't come back:** it was never saved in the place. `PlazaService` made it at every start, and
  that code is removed.
- **The asset itself:** 87461533955436 stays on Roblox, unused. Open Cloud can't delete assets; archive it on the
  Creator Hub if you like.
- **Checked in Play:**
  - Workspace.Plaza has no "Welcome" part.
  - The spawn stands at (0, 0.5, 24) in front of the tree with the event on, and back at the middle when it is
    switched off.
  - No `[Plaza]` warnings.
- **Retaken:** every plaza shot (`world/plaza_*`, `world/overview_plaza`, `day-night/plaza_*`, `ui/hud_plaza`,
  `christmas/plaza_*`).
- **New shots:** `christmas/spawn_event_on` and `christmas/spawn_event_off`.
- **Camera fix:** `world/plaza_leaderboards` now shoots from beside the tree; it used to look out from inside it.
- **Docs:** AGENTS.md, the design doc and VISUAL_PASS_GUIDE updated. Specs: 30/30.

## Part 3: a Santa hat on every player

- **New server service:** `PlayerHats`. While the event is on, every avatar wears the pets' Santa hat: red, a fat
  white fur rim and a white pompom. The boxes are now one shared module, `SantaHatShape`, so pets and players wear
  the same hat.
  - **What it is:** an Accessory the server adds (so everyone sees it), welded at the head's HatAttachment.
  - **Sizing:** fitted to the head from its face attachment (R15 and R6, small and large heads).
  - **On hair:** lifted and widened onto big hair. Any hair at all lifts it a little, so an R6 fringe doesn't poke
    through the rim. The numbers are in `EventConfig.Christmas.PlayerHat`.
- **Own hats:** an avatar's Hat accessories are hidden while the Santa hat shows. Their own values are kept in
  attributes and come back when the event ends. Hair, faces and other accessories stay.
- **When it goes on and off:**
  - It goes on at every spawn once the avatar has loaded.
  - It comes off for everyone when the event is switched off.
  - Nothing is saved.
- **Settings "Santa hats" off** (each viewer, `PlayerHatsView.client`): that viewer sees no Santa hats on players
  (and pets, as before) and everyone's own hats again. Other viewers are unchanged.
- **Debug:** "Santa hat: put the target's on again and print how it fits".
- **2-player test (Studio, 2 clients):**
  - plain R15: fits;
  - R6: fits, after the hair fix;
  - your Pal Hair: fits;
  - a big hat (Roblox's Foam/Giant Cowboy Hat): hidden under the Santa hat;
  - big hair (Down to Earth Hair): the hat sits on top of it;
  - one viewer with the setting off: sees the cowboy hat and no Santa hats, while the other player still sees theirs;
  - the event off: hats gone, own hats back;
  - the event on: back;
  - a respawn: back on.
- **Shots:** `store-assets/visual-review/christmas/player_hat_*.jpg`: `r15_plain`, `r6`, `big_hat_hidden`,
  `big_hair` and `setting_off_viewer`.
- **Specs:** Event 331 checks (+22): the hat on with the event, off without, back after a respawn, R6, a big head,
  big hair, a ponytail, own hats hidden and back, and other accessories untouched.

## Part 4: a new player's first 15 minutes (event on)

**How I played:**
- **The player:** a fresh save (StudioFreshSave), as a player who owns no passes. Your account owns Auto Pick, which
  tapped by itself, so I set the switch that ignores owned passes.
- **Screens:** PC (HD 1080), and an 844x390 phone. The phone is a custom Device Simulator device ("Phone 844x390",
  landscape, touch), so the camera frames it like a real phone.
- **What I did:** spawn, PLOT, the whole tutorial, the first Present Block, advent door 1 (it really is 1 December
  now), the shop, the Book and an Ice Comet (spawned with the debug menu, standing in for the 5-8 minute wait). Then
  the first minutes again with the event off.
- **Pictures:** `store-assets/visual-review/first-15-minutes/`: `pc_01`-`pc_17`, `phone_01`-`phone_09`,
  `eventoff_01`-`03`.

**Found and fixed:**
1. **A new player spawns facing the Christmas tree, with their plot behind them.** The only hint, "Tap the ice to
   crack it!", floated over the tree. Now, away from the plot, the tutorial lights the PLOT button: "Your ice is on
   your plot: press PLOT!" (step 3: "Back to your ice: press PLOT!").
2. **A Robux offer during the tutorial:** the Shatter Now offer (29 R$) showed on the very first 100-HP block. It now
   waits until the tutorial is done.
3. **After buying the Ice Pick Post, the Build window stayed open,** with the next step hidden behind it. A step's
   window (Build, Pets) now closes by itself 0.7 s after the step is done.
4. **"Tutorial done! Free code: THAWED" drew over the open Pets window.** It now waits for windows (and the window
   closes itself, see 3).
5. **On the phone, the rescue banner sat on top of the tutorial's "Equip your new pet: press PETS".** The spotlight
   now waits while a big banner or the Book's card plays, then shows.
6. **The first Present Block could take a long time.** At 1 in 8, about a quarter of new players saw none in their
   first 10 blocks. A player's first Present Block now comes on the block after their first rescue, until they find
   a holiday creature (`EventConfig.Christmas.PresentBlock.FirstAfterRescues = 1`, `EventRules.FirstPresentDue`; in
   the design doc and the Event spec). Seen in play: block 2 was a Present Block with a Gingerbread Penguin.
7. **Ice Comet: GO! lands you 18 studs away, but a tap only counts within 12.** That is by design: the spec says "a
   short walk in". But a kid who taps after GO! got nothing, and my comet faded meanwhile. A tap within 36 studs of a
   comet you haven't tapped now says "Walk up to the comet, then tap it!" (design doc updated).

**Checked and fine:**
- The tutorial's words and spotlight on every step, on PC and phone.
- Santa hats on the player and pets.
- The advent "!" and door 1 (+1.42K crystals for a new player: generous, which is fine for a daily gift).
- The comet announcement, then its chip (tapping the chip is the GO! once the title has shrunk).
- The shop, the Book (XMAS tab).
- The event off: no tree, no hats, no ADVENT button, no Present Blocks; the tutorial is the same.
- Nothing piled up at the start for a new player: no Welcome Back (nothing to pay), the advent only shows its "!".

**Not changed (to look at, phone polish):**
- **The block bar on 844x390:** right after PLOT, the bar covers the top half of the ice block; the block stays
  visible and tappable below it. A farther zoom shows the whole block but the bar still crosses it. A fix would be a
  slimmer phone bar or a phone camera that frames the block lower: a design call, left for you.
- **Test-tool quirk:** on the simulated phone, Studio's MCP clicks landed about 20 px too high (its top bar is a
  different height), which missed EQUIP BEST by a pixel. It is not a game bug: equipping by hand works.

## Part 5: security check of the new systems

I read every handler added or changed since the Christmas work and threw an exploiter's requests at each one in the
specs. **The server refused every one, nothing was saved, and nothing crashed, so no server code had to change.**
The cases are now in the specs.

| Remote / system | What I sent | Result |
|---|---|---|
| `AdventRequest` (AdventService) | door 0, 26, "1", 1.5, a table (already in the spec); now also NaN, +/-infinity, -1, 1e308, -0.5, true, nothing; a door from the future; a door twice; a burst of 20 | all refused, nothing given or saved; at most one door per burst (0.4 s limit) |
| `PetRequest` (Pets window, make room, too many pets) | unknown actions (123, false, {}, "Handle", "Publish", "__index", "Rescue", "Give"); equip, lock or delete another player's pet; Delete with 61 uids, a repeat, a dictionary, a 65-character uid, a bare string, one foreign uid in the list; DeleteBelow with junk; CombineGolden and MarkSeen with junk; a burst of 10 | all refused; the save byte-for-byte unchanged; 9 of 10 in the burst refused (0.15 s limit). The make-room and too-many-pets rules are server-only (`PetRules.Admit`), already in `MakeRoom.spec` |
| The event switch (admin window `ChristmasEvent`) | a normal account in a live server, with On, Off, "Maybe", 1, {} | "No access", nothing switched |
| The same, as the developer | "Maybe", 1, {}, "on"; On without confirming | all refused; only a confirmed On switches |
| The debug menu (`DebugRequest`) | every Christmas, advent, Santa hat, pet and Video action from a normal account in a live server, with wild arguments | "No access" before anything runs (the allowlist is empty) |
| The same, someone on the allowlist | the Christmas switch and "pretend an advent day" outside Studio | "Studio only" (the Video actions were already) |
| `SaveSettings` (the Santa hat setting) | not a table, nothing, NaN, a string volume, missing or non-true/false switches (Santa hats "off" or 0), unknown keys (Admin, Crystals), +/-huge volumes, spam | refused and unchanged; volumes clamped to 0-1; unknown keys never saved; one save per 0.5 s. **New spec: `tests/Settings.spec.luau`** (24 checks) |

Specs: Event 346, Debug 257, Admin 100, MakeRoom 52, Settings 24.

## Part 6: a busy server, phone-sized

**The scene:**
- **Screen:** the 844x390 phone device (Device Simulator, landscape).
- **Christmas event:** on, at night, with the aurora.
- **The block and comet:** your block a Present Block; an Ice Comet landed.
- **The plots:** all 8 occupied, the other 7 as maxed dummy plots (every building 100 owned with all its upgrades).
- **The players:** you plus **7 stand-in players**, each with the four giants and three smaller pets: 56 pets.
- **Why stand-ins:** a real 8-client test runs 8 Studio windows on this PC, whose own load swamps the numbers. So I
  added a Studio-only test switch, `StudioCrowd` (on the client): copies of your avatar, Santa hats included, with your
  pets following them through the real pet code.
- **The tool:** `tools/studio/busy_server_perf.luau` measures it.

**Two problems, two fixes that keep the look:**
1. **The pets' script work, the real phone problem.** With nothing even on screen, the 7 stand-ins added 9-10 ms per
   frame. Timing inside `PetFollow` showed 4.6 of its 6.3 ms a frame went on moving the pet models: each pet is an
   anchored root with 40-150 welded parts, moved one model at a time every frame. Now:
   - every pet that moved is moved in one batch (`Workspace:BulkMoveTo`);
   - a pet that didn't move isn't moved at all;
   - another player's group more than 80 studs from the camera updates every 3rd frame.
   Pets still follow and settle as before (`store-assets/visual-review/perf/pets_follow_after_fix_844x390.jpg`).
2. **Maxed plots seen from the plaza.** Each maxed plot carries 8 Legendary stations at about 30k triangles each,
   upgrades included. Other players' stations now hide their upgrade parts beyond 90 studs (before, only with reduced
   effects); your own plot, and any plot you walk into, keeps them (`EffectsConfig.Rules.UpgradesDistance`; in the
   design doc and the Effects spec).

**Numbers, before → after:**
- Triangles and draw calls: SceneAnalysisService, shadows and UI left out.
- Frame ms: Studio, capped at 60 fps by vsync, server and client in one process, so a relative measure only.
- Studio didn't report its render CPU/GPU times (0). Graphics memory stayed at 225-235 MB throughout.

| View | Reduced effects | Triangles | Draw calls | Frame ms |
|---|---|---|---|---|
| Plaza, among the crowd | off | 1,156,745 → 1,037,879 | 838 → 727 | 24.7 → 23.2 |
| Plaza, from its rim | off | 1,397,614 → 1,318,376 | 901 → 835 | 22.8 → 20.2 |
| Your plot, tapping | off | 118,706 → 116,778 | 233 → 235 | 20.5 → 17.5 |
| Across the plots | off | 489,521 → 460,087 | 754 → 694 | 21.2 → 16.8 |
| Plaza, among the crowd | on | 1,020,591 → 918,257 | 669 → 615 | 24.5 → 22.0 |
| Plaza, from its rim | on | 1,252,860 → 1,251,998 | 788 → 788 | 21.8 → 19.7 |
| Your plot, tapping | on | 117,298 → 116,230 | 232 → 229 | 16.7 → 16.6 |
| Across the plots | on | 438,771 → 438,337 | 605 → 607 | 16.7 → 18.0 |

| Pets script (`PetFollow`), per frame | Before | After |
|---|---|---|
| 56 pets, crowd round you at the plaza | 6.28 ms | 1.10 ms |
| 56 pets, the crowd at the other plots | 5.70 ms | 0.65 ms |
| Frame time with the camera on the sky (CPU only), crowd at the plaza | 27.9 ms | 18.7-22.6 ms |

**Still heavy, for you to decide:**
- **The worst case is over budget.** All 8 plots maxed, seen from the plaza, is 0.9-1.3M triangles and 615-835 draw
  calls, above Roblox's rough guide for 60 fps on most devices (about 800k and 600). For comparison, the plaza with
  empty plots is 286-381k triangles and 308-401 draw calls.
- **What would fix it:** the remaining cost is the Legendary station bodies themselves. A far version of each
  Legendary station, like the giants' (a fifth of the triangles beyond about 120 studs), would roughly halve the plaza
  view. It's a Blender and upload job, not an overnight tweak.
- **How likely it is:** eight maxed players at once is rare early after launch.

## Part 7: music for after Christmas

Two **original** instrumental tracks, made the same way as the carols: composed in code in `tools/make_music.py`,
with every sound synthesised (no samples, no existing song, no lyrics).

| Track | For | Feel | Length | Asset |
|---|---|---|---|---|
| "Snowy Plaza" (`WinterPlaza.ogg`) | `AudioConfig.Music.Plaza` | cheerful, light, wintry: 120 bpm, F major | 2:08, 64 bars | 114344352800264 |
| "Warm Igloo" (`WinterPlot.ogg`) | `AudioConfig.Music.Plot` | calm, cosy: 84 bpm, D major | 1:54, 40 bars | 91954529561480 |

- **Snowy Plaza:** a glockenspiel tune and celesta answers. A plucked-harp tune in the middle section, then a
  pad-and-bells breakdown. Synth-pluck arpeggios and plucked bass, with light percussion (a soft round kick, a
  shaker, a woodblock tick).
- **Warm Igloo:** the tune passes from music box to plucked harp to felt piano, over a rocking felt-piano
  accompaniment and a soft synth pad. Hand bells at the phrase ends; a brushed shaker and the softest kick in the
  middle.
- **New instruments in the generator:** a soft synth pad, a harp, a synth pluck, a shaker, a soft kick and a
  woodblock.
- **Loops and loudness:** both loops are exact (two loops back to back differ from the file by 1e-13), matched to
  the carols' loudness (-16.5), peaks at -1 dB.
- **Checking them without listening:** spectrograms and note lists are beside the files in
  `store-assets/audio/music/`.
- **Uploaded** as group 921449746 (`tools/upload_models.py`): no refusal, no quota message. Pending review at
  upload, **both approved** an hour later (`--check`).
- **In `AudioConfig.Music`** with their source and licence (the game's own work).
- **Crossfades checked in Play,** each over 2.5 s:
  - the event switched off: the Christmas plaza carol fades into Snowy Plaza;
  - walking to your plot and back: Snowy Plaza and Warm Igloo cross both ways;
  - the event on again: the carol comes back.
- **Spec:** SoundRules now requires both Music slots to hold uploaded tracks, each different from its carol.
- **To do:** listen to both (`store-assets/audio/music/WinterPlaza.ogg` and `WinterPlot.ogg`).

## Part 8: final review

- **Specs:** 31/31 pass, 10,901 checks (Settings is new tonight).
- **`tools/gamepad_audit.py`:** 0 problems on all 11 screens (HUD, Build, Upgrades, Pets, Book, Rebirth, Shop,
  Codes, Advent, Settings, Welcome Back). Every control is reachable with the D-pad, and B closes each window.
- **Solo Play:** a long session (the audit, 77 review pictures, event switches, comets) with no game errors or
  warnings in Output. The only lines are Roblox's own: an Assistant plugin version note, and a ContentId
  203785492 "type does not match". That id is in no game instance or config, so it comes from Roblox's built-in
  scripts.
- **2-player test:** both players went home and tapped. Server and both clients had no errors or warnings.
- **Every window at 844x390 and 667x375, and on PC, retaken:** Build, Upgrades, Pets, Book, Rebirth, Shop, Codes,
  Advent, Settings and the HUD. A window shot now opens on its first tab: it used to open on whichever tab the
  previous size's pictures ended on.
- **`python tools/check_asset_ids.py`:** 327 ids in the configs, 326 group-owned and approved plus 1 public library
  image, 0 problems.
- **The sheets:**
  - `store-assets/visual-review/FINAL_REVIEW.png`: PC, 24 pictures. Every window and the HUD; the plaza and a plot
    by day and at night, event on and off (new opt-in shots: `python tools/visual_review.py final`); the spawn with
    the event on and off; the first join and "Tutorial done"; a giant behind a window; a Santa hat on a player.
  - `FINAL_REVIEW_PHONES.png`: 844x390 and 667x375, 28 pictures. Every window, the HUD and the plaza at both sizes,
    the tutorial's first steps, the Made room toast.
  - The tool is `tools/contact_sheet.py`.
- **`docs/LAUNCH_CHECKLIST.md`:** a new "What's left, in order" list at the top, plus the merge, the spec count, the
  music, the Shatter Now and Santa hat checks, and the phone performance numbers.
- **End state:**
  - Studio's Device Simulator is on PS5, Fit to Window. The custom "Phone 844x390" device I made for testing is
    removed.
  - Workspace has no attributes; it holds only Camera, Scenery, SpawnLocation and Terrain.
  - ProximityPromptService is on.

## Log

- Branch `overnight-launch` made from `main` (6b74858).
- Part 1 done (see above). New tool: `tools/contact_sheet.py` (many pictures on one sheet).
- Note: the clock passed midnight UTC during the night, so it is now 1 December for the game: the advent calendar's
  real first door is open.
- Parts 2-8 done and pushed after each one; at the end every spec passed, so `overnight-launch` is merged into `main`
  and pushed (no force-push).
