# Swings: the plan

Status: approved on 2026-12-08, with the changes below. Being built on the branch `swings`, in the order under "Build
order", one commit per step; never merged into main by Claude.

**Changes at approval (they override the sections below):**
1. **Three checkpoints**, each a stop for the developer's OK, with `tools/run_specs.py`, `tools/gamepad_audit.py` and
   `tools/text_size_audit.py` run, and the working copy switched back to main (and Studio checked to have main's code):
   - after step 2 (contact first on today's animations), with what to try in Studio;
   - after step 5 (new poses): the "after" set recorded with `tools/record_swings.py` (the same guards), with
     side-by-side before/after contact sheets and 0.25x videos per family in `store-assets/visual-review/swings-after/`;
   - after step 9 (sound): before any sound is uploaded, a preview pack of WAV files in
     `store-assets/visual-review/swings-sound-preview/` (each layer per family, a 10 taps a second mix and a final
     blow).
2. **Sounds: about 30 uploads, not 75.** Fewer variants per layer, leaning on pitch and volume variation and the
   shuffle bag. Roblox's current monthly audio upload limit for the group is checked before uploading and the uploads
   planned within it. Each sound's source and licence is noted in AudioConfig. A layer that can't be made to sound good
   with `make_sfx.py` is listed, so the developer can supply or pick a licensed sound.
3. **Hammers hang 20 ms at the top of the wind-up from tier 1** (tunable in the Lab). The hang sits inside the 55 ms
   wind-up, so the hammer's contact stays at 90 ms.
4. **Reach: a tap the server would drop for distance never shows a full hit on the client** (section 6).

**How step 5 (the new poses) differs from the plan below** (2026-12-09):
- **Designed offline, then written into SwingConfig.** The poses are made by `tools/swing_design/specs.py`: inverse
  kinematics on the avatar's real rig puts each tool's frontmost point on the ice at contact, and checks the arc, the
  torso, the elbow and the tool against the ice and the body. Its `luau` command writes SwingConfig's generated block.
  In Studio they play as registered builds (`SwingConfig.StudioBuildsPoses`), because the uploads are still the old
  poses (step 13 uploads them).
- **One stance per variant** (`<Variant>Stance`, not `<Family>Stance`): the axe and the sword alternate directions, so
  their hips turn the other way on every other swing.
- **Strike distances are shorter than the guesses** and differ a lot by tier, because the tools grow: 3.7 studs (Wooden
  Pick) to 6.5 (Aurora Scythe), measured per tier (`SwingConfig.Reach.Measured`, `specs.py reach`).
- **The sword's grip** tilts the blade 40° up from the forearm (`CFrame.Angles(math.rad(50), 0, 0)`). Held in line with
  the forearm, a slash needed the wrist bent 85°.
- **The tool sits on the hand's `RightGripAttachment`, always.** Roblox's `RightGrip` weld is usually there, but has also
  been seen at (0, −0.2, 0), 0.17 studs off. That shifted every contact by about 0.1 stud between Plays, so
  `PickService` now puts the weld on the attachment, and the design rig uses it. The checkpoint-2 recordings found this:
  in Play, the tools stopped 0.05–0.12 short of the ice.
- **The spear is held 0.25 studs further back along its shaft**, so the long spears' butt ends clear the chest.
- **The recordings stand at each tool's strike distance** (where PLOT and the reach put a player), not against the ring
  like the "before" set. From the ring, every first click would step back first.
- **Light and Heavy are not blended yet** (that's step 8). Tiers 14–18 still play the separate Heavy swing, derived in
  code from the Light poses: 1.45× the time, a 30 ms hang, the wind-up 1.08× further from the same contact pose, and the
  hips 1.5×. That puts the contact at 87–131 ms.
- **The spear doesn't step forward.** The pelvis never moves forward, so walking and standing land the same spot
  (except the small weight shift added at checkpoint 3 on four other variants). Its
  thrust is about 2 studs of tip travel, not 2.4.
- **Walking loses the hips' share of the arc.** The waist doesn't take it on: that would need code driving the joints
  (section 4's walking rule is left for later).
- **Easing:** Roblox's legacy `PoseEasingStyle.Cubic` runs In and Out the wrong way round (measured). The new swings use
  `CubicV2`.
- **The Cancel marker** comes with the rhythm work (step 7). Step 5 adds `StrikeStart` and `Contact`.

**Changes at checkpoint 2** (approved 2026-12-09; they override the sections below):
1. **The dash goes straight in on the side of the block you're facing** (section 6). It takes the face you stand out
   from. Only off a corner, beyond two faces at once, does the camera choose, and then only between that corner's two
   faces.
2. **The hips sink into the swing, never rise.** The checkpoint-2 recordings showed the stances lifting the hips:
   - Roblox's default standing animation (the R15 idle) holds the pelvis about 0.1 studs low with the knees bent.
   - The stances were designed from straight legs, and they replace the idle while they play. So each swing lifted the
     pelvis 0.08–0.14 studs and ended its "drop" still above the idle (`swings-after/HIPS_IN_PLAY.md`).
   - The stances are now designed from the idle's own pose: its pelvis and legs, as Roblox's default idle holds them.
     A swing starts and ends where the idle stands.
   - The pelvis is never above that pose at any keyframe, and it sits lowest at contact.
3. **The sword's overhead slash** holds the arms a little further out at the top, so its handle clears the head's box.
   The arc doesn't change.
4. **The Rhythm Streak** (section 14) is a new mechanic. It's built after the sound step, as step 9b.
5. **The fast chop's accent is volume only** (+2 dB, no semitone drop), so it never clashes with the streak's scale
   (sections 7 and 13).
6. **Videos stay on disk, out of Git.** `.mp4` files under `store-assets/visual-review/` are in `.gitignore`. The
   contact sheets and notes stay committed.
7. **Checkpoint 3 moves to after the streak (step 9b).** It brings:
   - the re-recorded "after" set: sheets, 0.25x videos, and 12 taps a second takes with the rhythm work in;
   - the sound preview pack: each layer per family, a 10 taps a second mix, a final blow, a full streak climb from the
     first note to the cap at 10 taps a second, a streak break, and a final blow during a streak. Nothing is uploaded.
   - copies of the new sheets and the pack in `store-assets/visual-review/swings-preview/` (untracked).

**Changes before checkpoint 3** (the developer, 2026-12-09; they override the sections above and below):
1. **No more recordings or contact sheets**, at checkpoint 3 or later: no "after" set, no 0.25x videos, no sheets.
   The swings are checked by numbers measured in Studio and by the specs. `python tools/swing_numbers.py` writes
   `SWING_NUMBERS.md`. For every family and tier, it gives:
   - the tip's distance from the ice at contact (with the tool's real points, as `tool_reach.py` measures);
   - the torso's bend and the waist joint's bend at rest, at the top of the wind-up and at contact;
   - the hips' height at rest and at contact (it must be lower at contact);
   - the contact timing of real taps: single taps against the design, and 10 taps a second counted.
2. **The sound preview pack still comes first**: nothing is uploaded until the developer has listened to it.

**Changes at checkpoint 3** (approved 2026-12-09):
1. **A weight shift on the swings that fell short.** Checkpoint 3 measured eight swings stopping 0.08–0.15 studs short
   of the ice. They are fixed with the body, not by moving the contact point: their stance leans the pelvis towards the
   ice during the strike, with the feet planted (`shift` in `specs.py`).
   - The shift is 0.12–0.13 studs at contact on the pick's FromRight, the axe's ChopRight and the sword's SlashLeft,
     and 0.10 on the sword's SlashOverhead. The rebound keeps about three quarters of it.
   - The Heavy stance scales it 1.5×, so tier 18 leans at most 0.195.
   - The arm's contact is solved without the shift, so the shift is extra reach on top of the strike distance, and the
     strike distances don't change.
   - Like the hips, the shift plays only while standing.
   - Every one of the 47 swings must land within −0.25/+0.05.
2. **Then steps 10–12, and a stop before step 13**, with the same checks. Nothing is uploaded until the developer has
   approved the sound pack (approved, all of it, on 2026-12-10).
3. **The finisher, as built (step 10).** Measured offline (`specs.py built`, every tier with its own tool), two
   families can't take the ×1.4 wind-up of their first variant without the tool going into the body:
   - the spear's wind-up is a draw-back, so scaling it turns the shaft and its butt end reaches the chest (0.40–0.45
     studs into its box): the spear's finisher is its Thrust at ×1.15 (clear by 0.04–0.05);
   - the sword's overhead slash put the hilt into the head at ×1.2 and more: the sword's finisher is its SlashRight
     sweep at ×1.4 (clear by 0.21–0.24; the Starbreaker touches, as its heavy SlashRight already does).
   - The pick (Overhead), hammer (Slam) and axe (ChopLeft) keep ×1.4. Every finisher's contact lands within the
     window. The arc is per family in `SwingConfig.Finisher.Arc` (Lab sliders).
4. **Auto Pick, as built (step 11).** The server's tick hands its whole taps to `TapService.AutoSwings`, which spaces
   them (`1 / rate`), takes each one's token from the player's bucket when it comes (an empty bucket shows nothing),
   sends `AutoSwing { Id }` and lands it `AutoPickLead` later, then sets the player attribute `AutoSeq` = Id.
   - The client predicts each auto tap's damage by its id (the ledger's `Expect`) until `AutoSeq` passes it
     (`AckAuto`). An `AutoSeq` that arrives before the client's own contact (no lag in Studio, or a slow frame)
     marks that id answered, so a late contact adds nothing.
   - Riding (`SwingConfig.AutoPick.RideWindow` 0.5 s since your last hand click, or a dash on its way): it waits up
     to `RideWait` (0.35 s) for your next contact that reaches the ice, then rides it; if none comes, the frost pick
     shows it.
   - A real swing needs you standing (slower than `StanceWhenSlowerThan`), within `Counts` of the strike distance and
     facing the block (`FaceDot` 0.6), tool in hand. It is a single swing (never a fast chop), and it leaves the
     click rate and the Rhythm Streak alone.
   - The frost pick (`src/player/FrostPick.luau`, `SwingConfig.AutoPick.FrostPick`): a pale pick 1.8 studs long, made
     of three client-only parts, that swings 75 degrees down onto the face towards the camera (a little below its
     middle) in 0.1 s, holds 0.06 s and fades over 0.25 s. As a finisher it is 1.5 times bigger. Its contact has no
     hit-stop and no nudge.
   - Every Auto Pick contact plays the family's sounds 3 dB quieter (`AutoPick.Db`); a ride plays the tick.
5. **Other players, as built (step 12).** Their swings are named by the animation's id: the uploaded ids, or in
   Studio the builds' (`SwingAnimations.StudioBuilt`: a registered build's id is a hash of its content, the same on
   every client). The `Contact` marker replicates; a swing whose marker never comes falls back to its ImpactAt + 0.15 s.
   The tool's tip is read a frame after the marker: the marker fires during the animation step, before the tool's
   parts have moved, and mid-swing that is more than 1.5 studs above the ice. A finisher's chips are twice the others'
   share. The gate (`SoundRules.OtherSwings`) covers the chips and the sound together. Since 2026-12-10 their impact is
   never pitched: the streak lives on the note layer, which only its owner hears.
   - Measured in a 2-player test: the marker replicates (28 of 31 contacts; the rest by the fallback). The hit-stop
     replicates only roughly: the owner's speed change reaches the other screen late (about 120 ms after the swing
     starts) and for one frame, on 3 of 6 swings, because the stop is shorter than Roblox's replication of a track's
     speed. Making it exact would mean the other screens playing the stop themselves at the marker (and ignoring the
     late replicated one); not done then.
6. **Fixes, 2026-12-10.**
   - The other screens now play a finisher's hit-stop themselves at its `Contact` marker (`ToolFX` `hitStop`: the
     finisher and its stance track at speed 0 for `SwingRules.FinisherTiming`'s `HitStop`, then back). Measured in a
     2-player test (a tier-5 sword): on the watching screen all 4 finishers stood at speed 0 from the marker for
     100-150 ms, then went on at their own speed.
   - The sword's SlashLeft top: the arm less across the chest, the elbow straighter, the wrist less cocked. The
     Starbreaker's pommel went 0.06 into the chest there in the game; now 0.01 clear, its contact 0.05 into the ice.
   - Re-measured (`tools/swing_numbers.py`, 49 swings, a fresh save without owned passes and the block at level 400):
     no problems; every contact within 0.19 into and 0.04 short of the ice.
7. **Uploads and the final checks, as built (steps 13 and 14).**
   - Uploaded as group 921449746 on 2026-12-10: the 73 animations (`SwingTuning.AnimationIds`, manifest
     `store-assets/animations/upload_manifest.json`) and the 32 style-A sounds (`AudioConfig.Files`, manifest
     `store-assets/audio/upload_manifest.json`). Moderation re-checked: every one approved.
   - Nothing is ever blank or silent while an upload can't load (still in moderation, or refused):
     - `PickSwing` preloads every upload and plays an animation's new upload unless the preload says it failed, then
       its old one (`SwingConfig.AnimationIds.Old`: the 24 variants' earlier uploads), else none (a variant with
       neither plays the default tool slash). `ToolFX` names other players' swings by both ids.
     - A sound cue plays only the files that loaded (`Audio.Loaded`: what ContentProvider heard back, and a file
       fetched but not playable counts as failed); a contact with none plays the old `Tap`. Auto Pick's frost pick
       plays the held tool's sounds.
     - Tested in Studio with a made-up id in place of an upload: the old animation played, and the contact played
       the old `Tap`.
   - Re-measured with the uploads (`swing_numbers.py`, 49 swings, tiers 1-20): no problems.
   - `tool_reach.py`, tiers 1-20 (2026-12-11): every tool at most 0.19 studs into the ice, at least 0.01 clear of
     the body (the Starbreaker).
   - 2-player test (2026-12-11, a tier-18 sword): the server saw every swing the tapper played, variants, fast chops
     (29 of 29 at 10 taps a second) and finishers (3 of 3). The watching screen got the fast chops' contacts by
     marker (27 of 29; 2 by the fallback) and every finisher by marker, with its own hit-stop (the track at speed 0
     20 ms after the marker).
   - The cost of tapping on a busy server (the plot view, seven maxed dummy plots, seven stand-ins, night; idle and
     tapping 10 a second, one session): draw calls 253 -> 259-263 (+2.6%), triangles about +1%. With Studio in front
     (2026-12-11, the PC): 16.9 ms a frame idle (the 60 fps cap), 19.5-20.4 ms tapping. The MicroProfiler in a quiet
     scene (both at the cap there) puts the extra in render preparation (PrepareBound +1.8 ms, PreRender +1.4) and the
     client's scripts, about 1.5 ms a frame: TapFeedback 0.41, TapInput 0.33, UI layout 0.44, HUD 0.23, text shaping
     0.17. Not yet optimised; to look at before a phone check.

The aim is a tool swing that feels fluid and satisfying. The tool really hits the ice, and the hit lands at contact, not
on the click. The body swings rather than crunches. There's a rhythm when tapping fast, and every tier feels a little
heavier.

Every number here is a starting value to tune by feel in the Swing Lab (section 12). Each lives in a config, never in
gameplay code: `SwingConfig` (hand-written: families, poses, rules) and `SwingTuning` (written by the Lab).

## 0. The current swings, measured

Recordings: `store-assets/visual-review/swings-before/`. There are ten takes: five tools, each with one tap and 12 taps
a second. Each take has:

- `_60fps.mp4`: real speed;
- `_025x.mp4`: 0.25x speed, marked with the tool head's path in yellow and the spine (hip, waist, neck, head) in cyan
  with its forward bend;
- `_sheet.png`: the marked frames;
- `_log.json`: the game's own per-frame log.

`swings_before_summary.json` has the totals.

How they were recorded:
- The character stood at the ring round the ice, 7.6 studs from the block's face. That's the closest a player can get.
- GoHome sets you down 16 studs from the face, where the tip falls about 11 studs short.
- About 8% of the game's frames weren't caught by the 60 fps screen grab. The sheets mark those cells "frame not
  captured".
- "Torso bend" is the waist-to-neck line's angle from upright, in the character's forward plane, measured from its rest
  (+1°). Forward is positive.

| Take (tool, tier) | Swing played | Top of wind-up | Closest to the ice | Torso bend (max) | Hips |
|---|---|---|---|---|---|
| Iron Pick (4) | FromLeft | +100 ms, 113° off the hold | 3.97 studs, at the tap (the swing never got closer than the hold) | 11° forward | 0° |
| Iron Pick (4), earlier run | Overhead | +100 ms | 2.91 studs at +154 ms | 13° forward | 0° |
| Gold Hammer (7) | Slam | +251 ms, 84° off the hold | 2.69 studs at +284 ms; arc 131° | 16° back, then 23° forward | 0° |
| Crystal Axe (8) | ChopLeft | +117 ms | 4.31 studs, at the tap (never closer) | 14° forward | 0° |
| Diamond Sword (10) | SlashRight | +68 ms | 4.15 studs at +84 ms; arc 73° | 5° forward | 0° |
| Frost Spear (6) | Thrust | +119 ms | 2.02 studs at +236 ms; arc 30° | 11° forward | 0° |

In every take:
- Chips, sound and "+N" came on the first frame, 18–19 ms after the tap. That's 70–270 ms before the tool got closest
  to the ice.
- The hips never moved: the swing is only arms, shoulders and a waist that folds forward.

At 12 taps a second:
- Each tap restarted the swing from half its wind-up, so the head moved 0–28° per tap.
- The torso stayed folded 13–23° forward.
- No tap's tool got closer to the ice than the hold.

## 1. Decisions already made (from the developer)

- **Reach: auto-step in.**
  - A tap from out of reach makes the character dash into striking range: short, quick, and cancelled by moving.
  - The character faces the block, then swings.
  - GoHome sets you down within reach, facing the block.
  - Every swing turns the character to face the block (about 80 ms).
  - The tool tip reaches the ice's surface at contact, for every family and tier.
  - The server checks tap distance with a fair tolerance.
- **Feel:** snappy at low tiers, getting heavier with every tier.
- **Keep:**
  - R15 Action-priority upper-body animations owned by group 921449746;
  - walking while swinging;
  - the 10 taps a second cap;
  - every damage and economy number;
  - the final blow is the player's tap or Auto Pick.

## 2. Animations or code: keep uploaded Animations, plus a thin code layer

Each swing stays an uploaded Animation, rebuilt from SwingConfig's pose tables. Only what must react to the moment
moves to code.

**Why keep Animations:**
- Roblox replicates them to every player for free: no remote traffic, and no code animating other people's joints.
- They layer over walking by priority (Action over Movement), which is how "walk while swinging" works today.
- KeyframeMarkers ("Contact", "Cancel") fire on every client that plays the track, yours and everyone else's. So
  contact effects line up with the pose exactly, even after speed changes and on other players' screens.
- Code-driven joint poses don't replicate. Other players would need a remote per swing and code moving your joints on
  their screens.
- Tuning doesn't need code poses either. The Swing Lab previews edited poses as temporary Studio-only animations
  (`KeyframeSequenceProvider:RegisterKeyframeSequence`), with no uploads until you're happy (section 12).

**The code layer (local client):**

| Job | How | Replicates? |
|---|---|---|
| Facing the block | Turn the HumanoidRootPart (AutoRotate off for the swing) | Yes, as the character's movement |
| The dash in | A short LinearVelocity on the root | Yes, as movement |
| Weight by tier, faster tapping | The track's playback speed | Yes, track speed replicates |
| Heavier arc by tier | Two tracks per swing, Light and Heavy, blended by weight | Yes |
| Hit-stop | `AdjustSpeed(0)` for N ms at the Contact marker, then back | Yes (to check in a 2-player test) |
| Camera nudge, trail, chips, sounds, block squash, predicted HP | Client effects at the Contact marker | Others: their own copy from the marker (section 11) |

## 3. Problem 1: everything fires at contact, quickly after the tap

**Rule:** a click starts a swing. Nothing else happens on the click. At the Contact marker, these all fire together:

- chips, crystal bits and sparks, at the tool tip's contact point on the ice: the tip's position, snapped to the block's
  surface. They burst along the surface's normal, mixed with the strike's direction.
- the impact sound layers (section 13);
- the hit's damage number (its damage to the ice; it was the "+N" crystals before 2026-12-11);
- the block's squash and a white flash;
- the camera nudge;
- the hit-stop.

The tap is also counted for the server at contact, not on the click (section 7). So one click is one swing, one contact,
one counted tap and one damage number.

**Timing at tier 1**, in ms from the click at playback speed 1. The Light animation is authored at these times; higher
tiers play slower (section 8).

| Family | Wind-up | Strike | **Contact** | Hit-stop | Rebound | Back to the hold | Whole swing |
|---|---|---|---|---|---|---|---|
| Pick | 0–45 | 45–75 | **75** | 35 | 110–170 | 170–350 | 350 |
| Hammer | 0–55 | 55–90 | **90** | 45 | 135–205 | 205–425 | 425 |
| Axe | 0–40 | 40–70 | **70** | 35 | 105–165 | 165–345 | 345 |
| Sword | 0–30 | 30–60 | **60** | 30 | 90–140 | 140–300 | 300 |
| Spear | 0–40 | 40–65 | **65** | 30 | 95–155 | 155–325 | 325 |

- **First frame:** the swing starts the frame after the click (17 ms), blending from the hold in 40 ms. Today's blend is
  60 ms.
- **Strike speed:** two frames of very fast motion is how fighting games do it. It reads because of the smear on those
  frames (section 5) and the hit-stop that holds the contact pose.
- **Wind-up:** short but readable. The hold becomes a "ready" stance: the tool already half raised for picks and
  hammers, cocked at the hip for axes and swords. So 30–55 ms carries the rest of the wind-up.

## 4. Problem 2: body mechanics, a real swing instead of a crunch

### The four phases (every family)

1. **Wind-up:** the body opens and gets taller.
   - The weight goes back, the chest opens (the torso bends a little back) and the head rises.
   - Picks and hammers: the tool goes up behind the head, elbow high and wrist cocked back.
   - Axes and swords: the tool is cocked back from the hips. The chest and the pelvis (while standing) turn away from
     the block, the arms are loaded across the body and the wrist is cocked.
   - No forward curl at any point of the wind-up.
2. **Strike:** the hips and shoulders drive the swing.
   - Order: the pelvis turns first (standing only), then the chest (waist), then the shoulder, then the elbow
     straightens, and the wrist snaps last. That's a 10–15 ms lag between steps, so the tool head leads a wide arc.
   - The spine stays long: the waist-to-neck line moves as one piece; the chest doesn't fold onto the hips.
3. **Contact:**
   - Arms nearly straight: elbow at most 10°.
   - Braced stance: standing, the front knee bends 10–15° and the back leg straightens.
   - The tool head is on the ice's surface (section 6).
   - Only a slight forward lean: the limits are in the table below.
   - The head looks at the contact point. It counter-rotates against the chest, so the shoulders never hunch round it.
4. **Follow-through:**
   - A small rebound of the head off the ice: 6–10°, or a 0.3-stud pull-back for the spear.
   - Then a smooth return to the hold, eased out, ending exactly on the hold pose (section 9).

### Per family (Light set, tier 1, then the Heavy set's growth by tier 18)

Arc is the degrees the tool head travels round the right shoulder, from the top of the wind-up to contact. The shares
say how much of that travel each body part gives.

| Family | Arc, tier 1 → 18 | Arms (elbow) | Shoulders | Torso (waist) | Hips (pelvis, standing) | Wrist snap | Max torso bend: wind-up back / contact forward | Character |
|---|---|---|---|---|---|---|---|---|
| Pick | 160° → 185°, overhead from behind the head | 20% | 40% | 15% | 10% | 15% | 12° back / 6° forward | arcs from the shoulders |
| Hammer | 175° → 210°, from high behind | 15% | 40% | 20% | 15% | 10% | 15° back / 8° forward | arcs from the shoulders, heavier hang at the top |
| Axe | 140° → 165°, diagonal, high right to low left (ChopLeft mirrors) | 15% | 20% | 30% | 30% | 5% | 4° back (and turned 40° away) / 5° forward | rotates from the hips |
| Sword | 130° → 155°, nearly flat across | 10% | 20% | 30% | 35% | 5% | 3° back (turned 45° away) / 4° forward | rotates from the hips |
| Spear | 25° → 30°, plus a 2.4 → 3.0-stud straight thrust | 60% (the thrust) | 15% | 10% | 15% (a 0.3-stud step forward) | 0% | 6° back / 7° forward | thrusts with the arms |

- **Today's maximums:** 11–23° forward, and the hips never move.
- **The cap:** the spec (`tests/SwingConfig.spec.luau`) fails any pose that bends the torso more than its family's
  limit. It measures from the poses, as the recordings measured the bend.

**Walking while swinging:**
- The upper-body animation never touches the legs or the pelvis (the Root joint), so walking stays free.
- The pelvis turn, the bent front knee and the step belong to each family's lower-body layer. That's today's Dip and
  Lunge, renamed `<Family>Stance`, and it plays only while you're standing (today's `DipWhenSlowerThan`, 0.5 studs/s).
- When you walk, the waist takes on the pelvis's share, up to its own limits, so the arc keeps its size.

**Two pose sets per swing variant:**
- **Light** is tier 1.
- **Heavy** is tier 18: a bigger arc (the table's right-hand numbers), a deeper wind-up, more hip, and a 30 ms hang
  at the top.
- Both have the same keyframe times, so their markers line up. Each tier plays both tracks with weights (1 − w) and w
  (section 8).

**Variants stay** (they take turns):

| Family | Variants |
|---|---|
| Pick | Overhead, FromLeft, FromRight |
| Hammer | Slam, SlamRight |
| Axe | ChopLeft, ChopRight |
| Sword | SlashRight, SlashLeft, SlashOverhead |
| Spear | Thrust, ThrustLow |

The FromLeft, FromRight and ChopLeft variants are rebuilt so their tip ends on the ice. Today they never get closer than
the hold.

## 5. Problem 3: hit-stop, whoosh, a bigger nudge and a smear on every tool

- **Hit-stop** (at the Contact marker; table in section 8):
  - Tier 1: 30–45 ms by family. Tier 18: 51–77 ms. Final blow: 110 ms + 50 ms × w. Fast chop: 15 ms, and 30 ms on
    every third hit (section 7).
  - What stops: your swing track (`AdjustSpeed(0)`), the dip/stance track, and the block's squash (IceBlockLook
    holds its squash pose).
  - What doesn't stop: the impact flash and the sound start at contact; the camera nudge starts at contact too.
  - The chips and crystal bits launch when the stop ends, 15% faster for the pent-up feel.
  - A hit-stop never delays the next tap's count. It only shifts the pose.
- **Whoosh:** a sound at the strike's start (the `StrikeStart` marker, the end of the wind-up). See section 13.
- **Camera nudge:** bigger, and pushed along the strike's direction: down for overhead swings, sideways for slashes,
  forward for a thrust. Also a small roll kick. Off with reduced effects, as now.

  | Family | Strength (studs), tier 1 | Seconds | Roll kick |
  |---|---|---|---|
  | Pick | 0.22 | 0.10 | 0.4° |
  | Hammer | 0.35 | 0.14 | 0.8° |
  | Axe | 0.25 | 0.10 | 0.5° |
  | Sword | 0.16 | 0.08 | 0.3° |
  | Spear | 0.20 | 0.09 | 0.3° |

  Strength × (1 + 1.5 w) by tier 18. Today: pick 0.12, hammer 0.32.
- **Smear:** every tool gets a downswing trail, from `StrikeStart` to contact + 40 ms. Today only swords and tiers 11+
  have one.
  - It runs between the Tip and a point 35% down the handle. ToolFX adds that attachment, so the place's templates don't
    change.
  - Tier 1 is subtle: transparency 0.80 → 1, lifetime 0.05 s.
  - Tier 18 is strong: 0.25 → 1, lifetime 0.13 s.
  - The colour is the tool's spark colour (`IceLooks.ToolSparks`).
  - The magic tiers keep their own ribbon trail on top.

## 6. Problem 2b: the tool really reaches the ice (reach, auto-step, facing)

- **Strike distance.** Each family and tier has the horizontal distance from the character's root to the block's face
  at which the tip lands on the surface at contact. "On the surface" means between 0.25 studs inside and 0.05 studs
  short.
  - `tools/tool_reach.py` measures it from the new poses and the tools' real points
    (`store-assets/tools/Tools_points.json`) and writes it into `SwingTuning.StrikeDistance[family][tier]`.
  - Starting guesses (from today's tool reach plus straight arms): Sword 5.2, Axe 5.4, Pick 5.6, Hammer 5.8, Spear 6.2
    studs, plus about 0.03 a tier as heads grow.
- **Reach window.** A swing starts in place if the root is within the strike distance −0.6 / +0.15 studs. A tip a little
  inside the ice reads as embedded; short never does.
- **Auto-step**, when outside the window and within 24 studs of the face:
  - The character dashes straight in to the strike distance at 40 studs/s (an 0.06 s ease in and out), facing the
    block. It lands on the face it stands out from, the side of the block it's facing (changed at checkpoint 2). Only
    off a corner, beyond two faces at once, does the camera choose, between that corner's two faces.
  - The swing's wind-up starts so that contact comes just as the dash ends: the dash is the run-up.
  - Any move input (keys, thumbstick, jump) cancels the dash and drops the buffered taps.
  - Too close (inside the window) gives a 0.15 s step back, the same way.
  - Beyond 24 studs: no dash, no tap, and a small "Get closer" toast (at most once every 3 s).
- **Facing.** Every swing turns the root to face the nearest point of the block over 80 ms (ease out). AutoRotate is off
  from the click until contact + 120 ms. While walking, the turn applies too, so you strafe while swinging.
- **Block height.** Contact is aimed at chest height on the nearest face.
  - On a block lower than the chest (small layers), the overhead variants hit the top face instead. The strike distance
    for a top hit is measured by `tool_reach.py` the same way.
  - The Contact point is the tip's position snapped to the nearest surface.
- **The ring round the ice.** `MapConfig.BlockRing.Gap` drops from 4 to 1.5 studs. Today, a Gap of 4 keeps the root 7.6
  studs from the face; 1.5 should leave about 5.1, inside every strike distance. The real value comes from a
  measurement in the build.
- **GoHome.** It sets you down at your held tool's strike distance from the front face, facing the block. `PlotService`
  `ArrivalCFrame` computes it from the block's size; `MapConfig.TapSpot` goes.
- **Server check** (`TapService`). A batch's taps count only if:
  - the player is in their own plot (as now), and
  - the root is within `GameConfig.Taps.MaxDistance` = 9 studs of the block's box horizontally.

  9 studs is the longest strike distance (about 6.7) plus 2.3 for lag and the dash's end. Taps from further away are
  dropped quietly, like taps over the cap.

## 7. Problem 4: rhythm instead of twitching

- **One click, one swing, one contact, one tap.**
  - The client queues clicks and counts each tap for the server at its contact.
  - The client's token bucket (10 a second) is checked at contact, so a counted tap always has a visible hit, and its
    damage number matches it.
- **Input buffer:**
  - It holds at most `BufferSize` = 2 clicks.
  - A click older than `BufferMaxAge` = 0.35 s is dropped, so no stale swings.
  - A click with a full buffer is dropped: no swing and no tap. It's a click over the cap anyway.
- **Cancel window.** A swing can be followed only from its `Cancel` marker: contact + hit-stop + `CancelAfter` (25 ms).
  - The next swing starts there, blending in 50 ms from wherever the follow-through is, with the next variant.
  - A click before the window waits in the buffer.
  - Nothing ever cuts a swing before its contact.
- **Smoothed tap rate.** An exponential average of the gaps between clicks (`RateSmoothing` = 0.35 per click).
  - Below 3 a second: full swings at speed 1.
  - From 3 to 5.5 a second: speed = clamp((contact + hit-stop + CancelAfter) / gap, 1, 1.5). Each swing reaches its
    cancel window just as the next click arrives.
- **Fast chop** (from 5.5 a second; back to single swings below 4 a second for two clicks):
  - A chained pair of short chops per family, `FastLeft` and `FastRight`, 100 ms each at speed 1.
  - Wind-up 30 ms, strike 25 ms, contact at 55 ms, hit-stop 15 ms, rebound into the other side's start pose by
    100 ms.
  - Chop arc 70–90°, from the shoulders and chest. The torso bend limits are the family's.
  - At the 10 a second cap, each chop starts at the last one's end pose, so no cut-ins, and every chop shows a strike and
    a contact.
  - Every third hit is the accent: a 30 ms stop and +2 dB (section 13). It's volume only: no semitone drop, so it
    never clashes with the Rhythm Streak's scale (section 14).
  - Tier slows chops only a little (speed ÷ (1 + 0.2 w)), so a chop always fits in 100 ms.
  - Leaving fast chop: the last chop finishes and a 220 ms return to the hold plays.

## 8. Problem 6: weight by tier

- **w** = (tier − 1) / 17: 0 at tier 1, 1 at tier 18.
  - The exclusive tools sit past 18: the Twinblade at w = 1.06 and the Scythe at 1.12, each in its own family (Sword,
    Axe). The Twinblade's fast chop alternates its two blades; the Scythe's arc is +20°.
- **Unchanged:** damage, the tap rate and every economy number.
- **Replaced:** today's steps at tiers 11 (Strong) and 14 (Heavy) give way to this curve. The magic tiers' auras and
  ribbon trails stay.

| What | Formula | Tier 1 | Tier 5 | Tier 10 | Tier 14 | Tier 18 |
|---|---|---|---|---|---|---|
| Playback (slower = heavier) | time × (1 + 0.55 w) | ×1.00 | ×1.13 | ×1.29 | ×1.42 | ×1.55 |
| Pick contact | 75 ms × that | 75 | 85 | 97 | 107 | 116 |
| Hammer contact | 90 ms × that | 90 | 102 | 116 | 128 | 140 |
| Heavy pose blend | w | 0 | 0.24 | 0.53 | 0.76 | 1 |
| Hit-stop (pick) | 35 × (1 + 0.7 w) ms | 35 | 41 | 48 | 54 | 60 |
| Camera nudge | × (1 + 1.5 w) | ×1 | ×1.35 | ×1.79 | ×2.15 | ×2.5 |
| Chip count / size | × (1 + 0.8 w) / × (1 + 0.4 w) | ×1 / ×1 | ×1.19 / ×1.09 | ×1.42 / ×1.21 | ×1.61 / ×1.31 | ×1.8 / ×1.4 |
| Impact pitch | × (1 − 0.22 w) | 1.00 | 0.95 | 0.88 | 0.83 | 0.78 |
| Whoosh pitch / length | × (1 − 0.18 w) / × (1 + 0.3 w) | 1.00 / 1.00 | 0.96 / 1.07 | 0.90 / 1.16 | 0.86 / 1.23 | 0.82 / 1.30 |
| Body thump layer | from w = 0.3, rising to −6 dB | off | off | −14 dB | −10 dB | −6 dB |
| Smear: start transparency, lifetime | 0.80 − 0.55 w, 0.05 + 0.08 w s | 0.80, 0.05 | 0.67, 0.07 | 0.51, 0.09 | 0.38, 0.11 | 0.25, 0.13 |

## 9. Problem 5: a clean end

- The hold is redefined as the ready stance (section 3). Every swing's last keyframe is exactly the hold: the spec
  compares the poses and fails on any difference.
- PickService holds the tool with the same pose.
  - Today the tool hold is Roblox's default "toolnone" animation, which differs from SwingConfig's HOLD. That gap is the
    0.1-stud pop and the 300 ms drift the recordings show.
  - The fix: a looping `<Family>Hold` Animation (Idle priority, upper body only) that PickService plays while the tool
    is held. Its pose is SwingConfig's hold, so swing and hold meet exactly.
- The return to the hold is eased out (decelerating into the pose). There's no linear drift.

## 10. Problem 7: the final blow

- **Prediction.** The next contact is predicted to break the block when the plot's `AwaitTap` is true, or when the
  predicted HP (below) minus one tap's damage reaches 0.
  - The server publishes one tap's damage, after every multiplier, as a new player attribute `TapDamage`, next to
    `TapValue` (one tap's crystals).
  - Never predicted while the inventory is full (the `PetsFull` notice).
- **The finisher swing.** That swing plays the family's `Finisher` animation in place of the next variant, even in fast
  chop.
  - It has a bigger wind-up (×1.4 arc), a 25 ms hang, and contact at the family's contact + 35 ms (pick 110 ms at tier
    1).
  - Hit-stop 110 ms + 50 ms × w.
  - The nudge is ×2.5, with a quick FOV punch (−4° over 150 ms; off with reduced effects).
  - The finisher sound layers (section 13).
- **Sent at once.** At its contact the client sends its pending taps on `TapBatch` immediately instead of waiting for
  the 0.25 s batch.
  - `TapBatch` gains a second argument, the batch's sequence number.
  - No new remote.
- **At contact, the client plays the break's first part, the "crack burst":**
  - the block flashes white;
  - every crack line glows;
  - the shell splits 0.15 studs along its pre-cut pieces;
  - the pieces hold there.
- **Server confirms** (the plot's `RescueCount` changes, then the Rescue event arrives): the pieces fly as today's
  shatter, or a full reveal's build-up continues from the burst.
  - Typical wait: ping + 0–20 ms, since the tap was sent at once.
- **Mismatch (rare):** the tap dropped for range or the cap, or another hit already rescued it.
  - If nothing is confirmed within `FinalConfirmSeconds` = 0.5 s plus the measured ping, the pieces close back over
    120 ms with a frost shimmer.
  - The bar shows the server's HP. Nothing is announced; a `[Swing] final blow not confirmed` line prints in Studio.
- **Predicted HP and crack stages** (every hit, not only the final one):
  - Shown HP = the server's HP − the predicted damage of the contacts the server hasn't counted yet.
  - The server writes the last batch it applied as the player attribute `TapSeq`.
  - The shown HP never drops below the held-block HP unless the final blow is predicted.
  - The crack stage comes from the shown HP (`LayerConfig.CrackStages`). A stage reached by prediction plays its
    crack sound, flash and shake at contact; the server's matching stage doesn't play it again.
  - When the server's value arrives and differs by more than 0.5% of the block's HP, the bar eases to it over
    120 ms. Stages never go back, except on a new block.

## 11. Problems 9 and 10: Auto Pick and other players

- **Auto Pick.** The server stays in charge of when and how many: 2 a second, inside the same cap, through
  `TapService.AutoTaps`. It shows its swing first and lands the damage just behind it.
  - Each tick, the server sends `GameEvent "AutoSwing"` to the owner, then lands that tap's damage
    `AutoPickLead` = 0.12 s later. That's about the swing's contact time, so the HP drop lines up with the contact.
  - **Owner idle and within reach:** the client plays a real swing with all its contact feedback (sound −3 dB) and
    the predicted HP.
  - **Owner swinging by hand:** the auto tap rides on the next contact: an extra chip burst and a tick, no extra
    swing.
  - **Owner out of reach:** Auto Pick never moves the character. A small frost pick strikes the block's face itself,
    with the chips and sound.
  - **Final blow by Auto Pick:** the same rules. A finisher swing if you're in reach, the frost pick's finisher if not,
    then the break.
- **Other players** see your impact as well as your swing.
  - Their client listens for the `Contact` marker on your replicated swing track (ToolFX already watches
    `AnimationPlayed`).
  - At it: half the chips at your tool's tip, and the impact layer only (no whoosh, note or sparkle), −10 dB, as a 3D sound
    fading out by 60 studs. No nudge.
  - Throttled per other player: at most 4 impacts a second with effects, and 12 a second from everyone together. In
    fast chop, every second or third contact. None beyond 70 studs (`EffectsConfig.Rules.OtherPlotDistance`).
  - Because fast chops chain without cut-ins (section 7), the swing itself looks like a rhythm on their screens too.
  - `SoundRules` gets one new rule, others' impacts. Today taps from other plots are never heard.

## 12. The Swing Lab (Studio only)

A tuning panel for feel, in Play.
- Opens with F4, or with the debug action "Swing Lab".
- Never in a live server: both the client and the server check `RunService:IsStudio()`.
- Built with the plain ActionMenu look, like F2 and F3.

**Pickers:** family, tier (1–20), variant (or "take turns").

**Buttons:**
- Tap; Tap 3/s, 6/s, 10/s (through TapInput's `VideoTap`, the real path);
- Final blow (debug: hold the block for the next tap);
- Slow-mo 0.25x (scales swings, hit-stop, nudge and trail);
- A/B (switch to the last saved tuning);
- Reset;
- Save to SwingConfig.

**Live sliders**, for the picked family, at the picked tier or as the Light and Heavy ends:

| Group | Sliders (range) |
|---|---|
| Timing | wind-up ms (15–150), strike ms (15–80), contact (shown, = wind-up + strike), hang ms (0–60), rebound ms (20–120), return ms (100–400), blend ms (20–100) |
| Body | arc size (×0.6–1.4 of the strike's rotation from the top of the wind-up), torso bend at wind-up (0–20° back), torso bend at contact (0–15° forward), hip share (0–50%), wrist snap (0–40°), elbow at contact (0–25°), head look-at (0–1) |
| Hit | hit-stop ms (0–150), nudge strength (0–1 stud), nudge seconds (0.03–0.3), roll kick (0–2°), chip count (×0.5–3), chip size (×0.5–2) |
| Trail | start transparency (0–1), lifetime (0.02–0.3 s), width (×0.5–2) |
| Weight | the tier curve's factors (section 8) |
| Rhythm | buffer size (0–3), buffer age (0.1–0.6 s), cancel after (0–80 ms), fast chop from / until (2–8 a second), rate smoothing (0.1–0.8) |
| Sound | per layer (whoosh, impact, note, body, sparkle, finisher): volume (−30 to +6 dB), pitch (×0.5–1.5), pitch jitter (0–15%), offset ms (0–60) |

**How live poses work:**
- The Lab rebuilds the picked swing's KeyframeSequence from the edited pose tables, 0.2 s after a slider stops.
- It registers the sequence with `KeyframeSequenceProvider:RegisterKeyframeSequence`, which gives a temporary
  Studio-only id, and PickSwing plays that in place of the uploaded one. Timing, sound and effect sliders need no rebuild.
- To check in the build: that registering works from a Play client. If it doesn't, the Lab drives the joints' `Transform`
  itself for the preview (Studio only, your own character).

**Save:**
- Studio can't write repository files, and Rojo-managed scripts are never edited in Studio. So Save sends the tuning
  (JSON) to the server on `DebugRequest` (a Studio-only action, its values range-checked).
- The server keeps it in the Workspace attribute `SwingLabTuning`. It's a Studio switch: never saved, and removed before
  saving the place.
- `python tools/swing_lab_save.py` reads it over Studio's MCP and writes `src/replicated/SwingTuning.luau`, a generated
  module SwingConfig reads.
- The script then runs the Swing specs and lists the animations whose poses changed. Those get rebuilt
  (`make_swing_animations.py`) and uploaded as group 921449746 (`upload_models.py`). A changed animation is a new
  asset; its new id goes into `SwingTuning.AnimationIds`.

## 13. Problem 10: sound (the most important)

The sounds are in palette style A (chosen by the developer on 2026-12-10 from
`store-assets/visual-review/swings-preview/sound-palette/`): satisfying rather than realistic. All are original sounds
made by `tools/make_sfx.py` (`swing_thock`, `swing_crunch`, `swing_impact`, `swing_note`, `swing_body`,
`swing_sparkle`, `finisher_impact`, `crescendo_bloom`, `crescendo_shimmer`; the whooshes `whoosh`, `finisher_whoosh`)
and uploaded as the group. Their ids go into `AudioConfig.Files`, each with its source and licence noted. If Roblox
refuses an audio upload, the uploader stops and the message gets reported.

| Layer | When | Files | Base volume | Pitch jitter | What it is |
|---|---|---|---|---|---|
| Whoosh | the strike's start | 1 per family | −14 dB | ±6% | soft and airy (unchanged) |
| Impact | contact | 3 per family | −4 dB | ±3% | the family's crisp rounded thock + a short hard-candy crunch. Never pitched by the streak |
| Note | contact | 1 per family | −9 dB | none | the family's marimba note on C: the only layer the streak's scale pitches (do on a lone tap) |
| Body | contact, from w = 0.3 | 1 | see section 8 | ±4% | a soft low-mid thump at 120 Hz, with harmonics at 240 and 360 Hz so phone speakers still give it |
| Sparkle | contact + 8–25 ms | 2 | −27 dB | none | a quiet tiny-bell sparkle tuned to C (in place of the old crackle) |
| Finisher | the final blow: whoosh, then impact | 2 | −2 dB | ±4% | a longer whoosh; a big thock, crunch, thump and a cascade of tiny bells, before the shatter and the jingle |
| Chord | the Crescendo (section 14), or a final blow mid-streak | the family's note | −8 dB | none | the note strummed at the voicing's semitones (`Streak.Strum` apart), with `CrescendoBloom` under it (−11 dB) and, on the big one, `CrescendoShimmer` (−9 dB) |
| Fizzle | a streak breaks | the family's note | −12 dB | none | three notes falling from where it was (0, −5, −8 semitones), 70 ms apart, each 3 dB quieter |

- **Each family its own timbre inside style A:**
  - Pick: bright (as in the palette), note C5.
  - Hammer: a deeper, woodier thock, a lower marimba (C4), a longer, lower crunch.
  - Axe: a solid woody chop thock, a warmer C5.
  - Sword: a glassier thock with a hint of ring (C7), a C6 note that rings a little longer.
  - Spear: a short, tight tick-thock, a short C5.
- **Tier:** the impact pitch drops to ×0.78 and the whoosh to ×0.82 by tier 18 (a lower, fuller hit), and the body
  layer rises (section 8). The note keeps the scale's pitch.
- **Short and even:** impacts are 0.09–0.15 s, with almost nothing at 3–6 kHz (no rasp: under 1.1% of a tap's energy
  there in the preview pack), all at the same loudness.
- **No machine-gun at 10 a second:**
  - The impacts draw from a shuffle bag: never the last variant again (with 4 or more, never the last two).
  - Each play gets a random volume of ±1 dB.
  - At most 3 impacts (and 3 notes) at once; a fourth takes the oldest's voice with a 25 ms fade.
  - At 6 a second and over:
    - impacts end at 120 ms;
    - the whoosh plays on every other swing at −6 dB, never within 70 ms of the last;
    - the sparkle drops 3 dB;
    - an accent pattern (strong, weak, weak: +2 dB on the strong one, volume only) makes a rhythm instead of a buzz.
- **32 files to upload:** 5 whooshes, 15 impacts, 5 notes, the body, 2 sparkles, the finisher's whoosh and impact, the
  Crescendo's bloom and shimmer. The chords and the fizzle reuse the notes. All 32 uploaded on 2026-12-10; a cue plays
  only the files that loaded (`Audio.Loaded`), and a contact with none plays the old `Tap`.
- **Recordings later:** a WAV in `store-assets/audio/recordings/<layer>/` (`crunch`, `thock_<family>`, `note_<family>`,
  `sparkle`, `thump`; that folder's README) replaces that synthesised layer the next time `make_sfx.py` runs: trimmed to
  the layer's length, band-limited to its range, set to its level.
- **Others' impacts:** as in section 11 (the impact only: never your notes or chords).
- **Reduced effects** doesn't change sounds. The Sound effects volume (Settings) applies to every layer, through
  `Audio`.
- **The preview pack:** `python tools/swing_sound_preview.py` mixes the files with the game's numbers into
  `store-assets/visual-review/swings-preview/sound-final/` (WAVs, each with a `_phone` version; not in Git).

## 14. The Rhythm Streak (added at checkpoint 2; a cycle since 2026-12-10)

Keep landing strikes in rhythm and the strikes climb a musical scale, do to high do, and the 32nd lands the Crescendo:
a chord and a triple-damage hit. Then the climb starts again. Stop for a moment and it fizzles out.

**What counts.** The streak counts your strikes that land: contacts the server counts (within reach, under the 10 a
second cap), not clicks. Auto Pick's taps neither add to it nor keep it alive, and they never get its bonus.

**The cycle.** `HitsPerStep` × `Steps` strikes (4 × 8 = 32).
- A strike's place in the cycle: `position = (strikes − 1) % 32 + 1`; its note: `step = ceil(position / 4)`. Strikes
  1–4 are do, 5–8 re, …, 29–32 high do.
- The cycle's last strike (32, 64, 96, …) is the **Crescendo**. The next strike is do again.
- Every `BigEvery`-th (4th) Crescendo in a row is the **big** one.
- A gap longer than `BreakGap` (0.75 s) between two strikes breaks the streak: the count goes back to 0, and the next
  strike is the first of a new one. A rescue ends it too.
- At 10 taps a second a cycle takes 3.2 s; at 5 a second, 6.4 s.

**Notes.** Steps 1–8 are one octave of the major scale above `BaseNote`: +0, 2, 4, 5, 7, 9, 11, 12 semitones. The
note layer (section 13) plays it; nothing else is pitched by the streak. The fast chop's accent is volume only.

**The Crescendo.** On the 32nd strike:
- the chord: do-mi-sol-do in the cycle's voicing (`Voicings`, one per Crescendo in turn: {0, 4, 7, 12},
  {4, 7, 12, 16}, {−5, 0, 4, 7, 12}, {0, 7, 12, 16}), strummed; the big one is `BigVoicing` {−12, 0, 4, 7, 12, 16} with
  the shimmer;
- `Crescendo` (×3) damage on that hit;
- the animation (`Crescendo`, `StreakMeter`): the 8 pips light up together and burst into sparkles, a gold ring
  ripples out from the block's base (a little wider on the big one, with a second ring), the tool flashes (its aura's
  flare and a gold highlight; not with reduced effects), and a gold "x3" pops out over the hit.

**Damage.** A strike's damage to the ice is `TapDamage × multiplier`:
- its note's: `1 + BonusPerStep × (step − 1)` (×1 at do, +8% a note, ×1.56 at high do), or `Crescendo` (×3) on the
  Crescendo. It resets with the cycle.
- Crystals per tap don't change: the server pays crystals from the damage without the streak (`IceBlockService.Damage`'s
  ice-only extra). The hit's damage number shows the note's bonus and the Crescendo's x3 (2026-12-11: `TapHits`, the
  server's damage per hit, corrects the client's prediction; the crystal counter pulses as crystals come in).
- The server caps a batch's multiplier at `SwingRules.StreakCap` (the larger of the Crescendo and the top note).

**A final blow.**
- With no streak showing (5 strikes or fewer): the finisher alone.
- During a streak: the finisher plays the cycle's chord (its voicing, not the big one), and the streak ends with no
  fizzle.
- On a Crescendo: the Crescendo's chord with the finisher. Never two chords.

**The server is in charge** (`TapService`, the rules pure in `SwingRules`: `ServerStreak`, `StreakStrikeMultiplier`).
- `TapBatch(count, seq, streak)`: `streak` is the client's strike count after the batch's last tap.
- The server keeps its own count per player and when it last counted taps. For each batch it counts:
  - Its own break: if no batch came for `BreakGap + BatchSeconds + ServerLag` (0.75 + 0.25 + 0.4 s), its count starts
    from 0.
  - Its bound: its count plus the taps it allowed. Taps dropped for the cap or the range add nothing.
  - The batch's strike count is the lower of the client's claim and that bound. A lower claim can only lose the
    player damage, so it's safe to trust; this is how the client reports a break it saw inside the 0.25 s batches.
  - Each tap gets its strike number (a break inside the batch splits it: the old streak's tail, then a new one) and
    that strike's multiplier, the Crescendo's included.
- It publishes the player attributes `Streak` (its count) and `StreakStep` (that count's note). It writes them before
  `TapSeq`, so the client reads them with the batch's answer.
- A rescue ends the streak on the server: its count goes to 0.
- A player who claims no break when there was one gains at most the `ServerLag` slack. They can't climb faster than
  the cap allows, so a Crescendo can't come early.

**The client predicts it** (`SwingRules.Streak`, the same rules; `SwingStreak`).
- At each counted contact: the strike count, its position, step, note, multiplier and whether it's a Crescendo (and the
  big one). The predicted damage (`TapDamage × multiplier`) goes into the ledger for the HP bar and the crack stages
  (section 10).
- The final-blow prediction (`SwingRules.FinalBlow`) uses the next strike's multiplier, the Crescendo's included.
- `BreakGap` after the last strike, the client breaks the streak itself: the fizzle and the meter's shatter (only once
  the streak shows).
- When `TapSeq` answers a batch, the client compares the server's `Streak` with its own count when it sent that batch.
  If they differ, it moves its count by the difference, so the meter and the multiplier shown are always the server's.

**The meter** (`StreakMeter`, `UITheme.Hud.Streak`; UI_STYLE.md):
- A dark pill hanging just under the block bar's centre. What sits under the bar (the "Too many pets!" pill, the
  chips) makes room for it smoothly, so nothing jumps when a streak starts or breaks.
- Shown from the cycle's second note (more than `HitsPerStep` strikes) until a break, a rescue or a window; it stays up
  through the Crescendo into the next cycle.
- 8 note pips rising like the scale, lit in turn (icy white-blue; all gold at high do), and the multiplier beside them
  in gold (rounded down to two decimals, so it never shows more than the strike really does: x1, x1.08, x1.16, x1.24,
  x1.32, x1.4, x1.48, x1.56).
- A new note pops its pip and pulses the pill. The Crescendo lights every pip gold, bursts sparkles out of them
  (more on the big one), pulses the pill and shows "x3"; then the pips start again. A break shatters it: the pips tumble
  and fade with a burst of frost shards (no shards with reduced effects). A final blow's chord flashes it white, then
  gold, as it swells and fades.
- At 844x390 and 667x375 it is 144x29 px with an 18 px multiplier.

**Settings** (`SwingConfig.Streak`; in the Swing Lab's Streak group and saved to `SwingTuning`; those marked server
are sent to the server too, through a Studio-only debug action, so the damage it applies matches the prediction while
you tune):

| Setting | Value | Lab range |
|---|---|---|
| `HitsPerStep` (server) | 4 strikes a note | 2–8 |
| `BreakGap` (server) | 0.75 s | 0.3–1.5 s |
| `BonusPerStep` (server) | 0.08 | 0–0.1 |
| `Crescendo` (server) | ×3 | 1–6 |
| `BigEvery` | every 4th Crescendo in a row | 2–8 |
| `BaseNote` | 0 semitones (do = the family's note) | −12 to +12 |
| `Strum` | 0.018 s between the chord's notes | 0–0.06 s |
| `Volume` | 0 dB (the chord and the fizzle) | −20 to +6 |
| `Steps` | 8 (an octave), fixed | — |
| `ServerLag` | 0.4 s, fixed | — |
| `Scale`, `Voicings`, `BigVoicing` | as above, fixed | — |

**Balance** (`python tools/economy_sim.py --streak`, `docs/economy_sim_2026-12-10_streak_cycle.txt`; the old streak,
+6.25% a step held at ×1.5, in `docs/economy_sim_2026-12-09_streak.txt`). Without → with, the first run's rebirth
level (31):

| Taps a second | Old streak | The cycle (0.08 a note, ×3) |
|---|---|---|
| 4 | 30:35 → 29:38 (−3.1%) | 30:35 → 29:46 (−2.7%) |
| 5 | 28:19 → 26:50 (−5.3%) | 28:19 → 27:15 (−3.8%) |
| 10 | 20:44 → 18:52 (−9.0%) | 20:44 → 19:20 (−6.8%) |

At 10 a second the time between rescues in layers 4–6 drops 10%, 11% and 8% (the old: 11%, 11%, 7%). Six runs at 10 a
second: 196 → 184 min (the old 187).

**Specs:**
- the cycle: steps, positions, the Crescendo every 32nd, the big every 4th in a row, the voicings (all C major), the
  multipliers, the cap, when it shows;
- a client streak at 5 and 10 taps a second, sent in batches and run through the server's rule, gives the same
  multipliers;
- a dropped batch and a lag break are corrected by `Streak`;
- the final-blow prediction uses the multiplied damage, the server caps a batch at `StreakCap`;
- crystals per tap are the same with and without the streak.

## 15. Files

**Change:**

| File | Change |
|---|---|
| `src/replicated/SwingConfig.luau` | Families: Light/Heavy poses with the stance layer, ready-stance hold, FastLeft/FastRight, Finisher, markers. Rhythm and weight settings; the torso and elbow limits. The Strong/Heavy steps go. |
| `src/player/PickSwing.luau` | Rewritten: the buffer, cancel windows, fast chop and finisher; the blended Light/Heavy tracks with tier speed; markers; hit-stop. |
| `src/player/TapInput.client.luau` | Clicks go to PickSwing. Taps are counted at contact (the bucket checked there), with a sequence number. Final blow sent at once; dash cancel on move input. |
| `src/player/TapFeedback.luau` | `Tap` becomes `Contact(point, normal, weight, …)`: chips at the tip's contact point, launched after the hit-stop; the hit's damage number at contact. |
| `src/player/ToolFX.luau` | The smear on every tool; others' impacts on their `Contact` marker, throttled; the drill bit and aura flare moved to the marker. |
| `src/player/Effects.luau` | The directional nudge, roll kick and FOV punch. |
| `src/player/IceBlocks.luau`, `src/player/IceBlockLook.luau` | Squash and flash at contact, held through the hit-stop; predicted HP and stages; the final blow's crack burst, confirm or close back. |
| `src/player/BlockBar.luau` (the HUD's bar) | Shows the predicted HP. |
| `src/replicated/AudioConfig.luau`, `src/replicated/SoundRules.luau` | The new layers, shuffle bags, fast-rate rules, others' impacts. |
| `tools/make_sfx.py` | The new sound generators. |
| `src/server/TapService.luau` | The distance check; `TapSeq`; the batch's sequence argument. |
| `src/server/Economy.luau` | The `TapDamage` attribute. |
| `src/server/RobuxPerks.luau` | Auto Pick: `AutoSwing`, then the damage `AutoPickLead` later. |
| `src/server/PlotService.luau`, `src/replicated/MapConfig.luau` | Arrival at strike distance, facing the block; `TapSpot` goes; `BlockRing.Gap` 1.5. |
| `src/server/PickService.luau` | Plays the family's `Hold` animation. |
| `src/replicated/GameConfig.luau` | `Taps.MaxDistance`. |
| `tools/studio/build_swing_animations.luau`, `tools/make_swing_animations.py` | Markers (`StrikeStart`, `Contact`, `Cancel`), the Light/Heavy pairs, chops, finishers, stances and holds. |
| `tools/tool_reach.py` | Measures and writes `StrikeDistance`; checks the tip lands within −0.25/+0.05 studs of the surface for every family and tier. |
| `src/server/DebugActions.luau` | Swing Lab actions, and "Swing: print the target's strike distance, rate and mode". |
| `docs/GAME_DESIGN.md` ("Tools", "The final blow"), `AGENTS.md` (the swing paragraphs) | Updated in the same commits. |

**New:**

| File | What |
|---|---|
| `src/replicated/SwingRules.luau` | Pure: the tier curve, timing and speed, the buffer and modes, fast-chop chaining, final-blow prediction, predicted HP and stage, the sound bag. |
| `src/replicated/SwingTuning.luau` | Generated by the Lab. |
| `src/player/SwingReach.luau` | The facing turn and the dash. |
| `src/player/SwingLab.client.luau` | The Lab (Studio only). |
| `tools/swing_lab_save.py` | Pulls the Lab's tuning into `SwingTuning.luau`. |
| `tools/record_swings.py` | Today's guarded recorder and annotator, moved from the scratchpad, for the "after" set. |

**Specs:**
- `tests/SwingRules.spec.luau` (new): timings and contact targets per tier, the buffer, cancel windows, fast-chop fitting
  in 100 ms at 10 a second, the prediction, the sound bag never repeating.
- `tests/SwingConfig.spec.luau`: every pose within its family's torso and elbow limits; every swing ends on the hold;
  markers present.
- `tests/FinalBlow.spec.luau`: the server is unchanged by prediction.
- A `TapService` check: distance and sequence.
- `tests/SoundRules.spec.luau`: others' impacts.

**Remotes:** none new. `TapBatch` gains the sequence argument; `GameEvent` carries `AutoSwing`.

**The save:** unchanged.

**Uploads** (group 921449746):

| Animations | Count |
|---|---|
| Swing variants, Light and Heavy | 24 |
| Fast chops | 10 |
| Finishers | 5 |
| Stances | 5 |
| Holds | 5 |
| **Total** | **49** |

The 32 current ones retire. Sounds: about 30 (changes at approval, 2): the variant counts in section 13 are the most;
the build uses fewer and leans on pitch, volume and the shuffle bag.

## 16. Build order

Each step is a commit on a branch (`swings`) and is playable on its own.

1. **The recorder in the repo** (`tools/record_swings.py`) and `SwingRules` with its spec: the tier curve, timing and
   buffer, pure.
2. **Contact first, on today's animations** (problem 1, the quickest win): feedback and the tap count move to the
   contact time (`ImpactAt`, then markers); predicted HP and stages. This is playable straight away.
3. **Reach:** strike distance (guessed first), facing, the dash and its cancel, GoHome's spot, the smaller ring, the
   server's distance check.
4. **The Swing Lab:** sliders, temporary animations, Save and `swing_lab_save.py`.
5. **New poses in the Lab:** the ready-stance hold, then each family's Light set, then its Heavy set and stance. Then
   `tool_reach.py` measures the strike distances, and the torso-limit and end-on-hold specs.
6. **Hit-stop, whoosh, nudge, smear.**
7. **Rhythm:** the buffer, cancel windows, rate smoothing, fast chop.
8. **Weight by tier,** across everything above.
9. **Sound:** generate the layers, the rules, the anti-repeat; tune in the Lab.
9b. **The Rhythm Streak** (section 14): the rules, the server's count, the client's prediction, the notes and its
    sounds, the meter, the Lab's numbers. Checkpoint 3 comes after it.
10. **The final blow:** the finisher, sending at once, the crack burst, confirming and closing back.
11. **Auto Pick:** `AutoSwing`, the lead, and the frost pick out of reach.
12. **Other players:** impacts on the marker, throttled. A 2-player test checks that the markers and the hit-stop
    replicate.
13. **Upload** every animation and sound as group 921449746 and write the ids.
14. **Check it all:**
    - `swing_numbers.py` for all 20 tiers (no recordings: changes before checkpoint 3);
    - a phone layout and the Device Simulator;
    - the frame cost with a busy server (`busy_server_perf.luau`);
    - the docs.

## 17. Done when

- A single tap's contact comes 60–90 ms after the click at tier 1, and at most 145 ms at tier 18. Nothing of the
  hit shows before contact.
- At every family and tier, the tip is within −0.25/+0.05 studs of the ice's surface at contact. Checked by
  `swing_numbers.py` (with `tool_reach.py`'s measure) in Studio.
- The torso bend stays within each family's limit; the hips turn (standing) for axes and swords; contact has the arms
  nearly straight.
- At 10 taps a second, every tap shows a strike and a contact, there are no cut-ins, and the clicks counted equal the
  contacts shown.
- There's no pop or drift back to the hold.
- The final blow breaks at contact, and the rare unconfirmed one closes back cleanly.
- Auto Pick's taps are seen and heard.
- Other players see your impacts.
- Ten taps a second sounds like a rhythm, not a buzz.
- A streak climbs the scale to the top at 10 taps a second, breaks with a fizzle, and resolves with a chord on a
  final blow. The multiplier shown is always the one the server applies, and crystals per tap don't change.
