# Building attacks: report

Branch `building-attacks` (from `main` at bde3e41). Not merged: for you to try in Studio first. Nothing was published.

Every building now visibly reaches the ice block and hits it, on its own rhythm, with its own sound. The design is in
`docs/GAME_DESIGN.md` ("How each building attacks" under Buildings in detail, plus Effects and auras and Sound and
effects).

## Redo, after the first look in Play (2026-12-15)

You found the attacks stretchy, unnatural and without oomph. The first part of the redo is the diagnosis below. Then
comes a pilot on two buildings, the Wrecking Crane and the Flamethrower Turret, at all five tiers, under new rules: no
stretching, weight in every hit, and something that travels where a rigid part can't reach. You approved the pilot,
and the rollout brings the other six onto the same rules ("Rollout", below).

### Step 1: diagnosis

#### How each attack moves today (as of 10968b1)

No TweenService anywhere. Every attack is posed by hand each frame (`BuildingAttacks` `stepActor`) and moved with one
`BulkMoveTo`. The curves are:

- `smooth`, the smoothstep s²(3 − 2s): symmetric ease-in-out.
- `easeOut` 1 − (1 − s)² and `easeIn` s².
- Quadratic Béziers for every path.
- A cosine bob for repeated strikes.

Nothing has a hit-stop, nothing overshoots, and every return is a smoothstep that lands dead on the rest pose.

| Kind (building) | What moves, and how |
| --- | --- |
| Peck (Ice Pick Post), Chisel (Chisel Mill) | **A copy of the pick or chisels slides the whole way to the block.** Out is 0.28 or 0.32 s on a Bézier arc (up 30% of the distance) with smoothstep; the rotation is a straight lerp from rest to strike. Each strike is a cosine pull-back and return of 0.25 × reach + 0.4 studs, 0.13 or 0.14 s, as fast out as in. Back is the same arc reversed. **A line Beam** (rope, brass rod or glowing line) runs from the station's Work point to the flying piece. |
| Drill (Ice Drill) | The bit doesn't travel: it is hidden, a snow-ball part slides 30 studs along the ground (a lerp with smoothstep, 0.4 s), then the bit appears under the block. It rises with easeOut over 0.16 s, grinds (a 0.12-stud sine jitter and a spin) and sinks with smoothstep. |
| Swing (Wrecking Crane) | **A copy of the ball moves by translation, not on its cable.** At tiers 1-2 the copy includes the ball's rope or cable (one mesh); at tiers 3-4 it includes its 12- or 19-stud glowing chain. The phases: a 0.32 s easeOut wind-up (2.5 studs back, 1.4 up); a 0.48 s easeIn Bézier straight to the block, 26-30 studs away, sagging 18%; a 0.1 s hold (a 0.4-stud sine bob); then a 0.7 s smoothstep back. It rolls up to 5 radians about its own middle as it goes. **A line Beam from the rest hook to the ball's top grows from 0 to about 28 studs.** |
| Glow (Heat Lamp), Stream (Flamethrower Turret), Beam (Sun Mirror Tower) | **A copy of the lamp head, gun or mirror turns about the middle of its bounding box**, not about its mount: smoothstep over 0.2-0.22 s, at most 24°. Then two Beams. The Stream's head end lerps linearly from the nozzle to the block in 0.12 s, and its width flickers; its three "strikes" are only timestamps during 0.7 s of steady blast. It fades by sliding the tail to the block. Glow widens its beam and grows a Neon spot (0.4 → 1.8 studs). Beam narrows its wide beam and pulses a spot. No recoil anywhere. |
| Arc (Lava Pump) | 7 Neon balls along a parabola at a constant speed, under one curved Beam. Nothing on the pump moves. |

**What scales or stretches:**

- **No rigid station part changes size.**
- These change size every frame: the hit flash (a ball growing from ×1 to ×2 over 0.14 s), the lamp and mirror spots,
  and the beams' widths.
- These change length: **the line Beams of Peck, Chisel and Swing (0 → 25-30 studs and back: a rope growing tenfold)**,
  the Stream's jet (a travelling front: fine for fire) and the light rays (fine for light).

#### How far each pad is from the block

Measured in Play on plot 1. The block is 16 × 20 × 16, its centre at (0, 13.5, 175), its bottom at y 3.5 and its top
at y 23.5. Each pad sits the same distance away at every tier; only the station on it grows.

| Building | Pad centre → block centre (flat) | Pad centre → nearest face (flat) | Working point → block (tier 3) |
| --- | --- | --- | --- |
| Ice Pick Post (front) | 44.9 | 34.0 | 32.2 |
| Heat Lamp (front) | 45.5 | 34.5 | 34.6 |
| Chisel Mill (side) | 43.9 | 33.5 | 29.4 |
| Ice Drill (side) | 41.8 | 32.2 | 31.5 |
| Wrecking Crane (back) | 45.5 | 34.5 | 26.2 |
| Flamethrower Turret (back) | 42.0 | 34.0 | 28.2 |
| Lava Pump (back) | 46.9 | 35.8 | 30.2 |
| Sun Mirror Tower (back) | 41.0 | 32.0 | 27.6 |

The two pilot buildings, at every tier (the cable point is the station's `Pivot` attachment; the ball and nozzle
are its `Work`):

| Tier | Crane: cable point height | Crane: cable length (point → ball) | Crane: cable point → block | Turret: nozzle height | Turret: nozzle → block |
| --- | --- | --- | --- | --- | --- |
| 1 Scrappy | 5.7 | 2.9 | 30.2 | 4.5 | 30.1 |
| 2 Workshop | 10.6 | 7.2 | 28.6 | 4.4 | 27.3 |
| 3 Frost-tech | 16.0 | 12.0 | 26.2 | 7.7 | 28.2 |
| 4 Enchanted | 23.3 | 17.0 | 26.0 | 10.3 | 26.3 |
| 5 Dread Crane / Darkfire Turret | about 69 (the jib tip; merged, no attachment) | about 37 | ball 24.1 from the block | 14.6 | 27.0 |

#### Why it looks stretchy and weightless

1. **The ropes are elastic.** A line Beam between the station and the flying part grows from nothing to 25-30 studs
   and back. A rope that grows tenfold reads as rubber; this is the main "stretchy" look (pick, chisels, crane).
2. **Rigid parts slide instead of pivoting.** The pick, chisels and ball translate 25-30 studs on Bézier rails, and
   their rotation is a straight lerp. Nothing turns about a hinge, a boom joint or a cable point. The crane's ball
   flies sideways with its own cable or chain mesh still attached and pointing up, beside a stretching beam "rope".
3. **The curves are soft at both ends.** Smoothstep starts slowly and arrives slowly, so every piece *decelerates into
   the block*. That is the opposite of a hit.
4. **No anticipation, hit-stop or overshoot.** The crane's 0.32 s pull-back is an easeOut (fast, then slowing into
   the top), and then the swing eases in from zero, which reads as floaty. Strikes are cosine bobs, as fast away as in.
   Nothing freezes at contact, and every return glides dead onto the rest pose.
5. **Fake pivots.** The aiming parts turn about their bounding box's middle, not their mount. The turret's tier-1 aim
   set is the fuel keg (`Barrel`) and the torch head, while the `Torch` that fires stays still.
6. **The impact isn't where the motion is.** The flash, chips and sound fire at timestamps. The turret's three
   "strikes" happen while the stream doesn't change on screen. The crane's contact comes at the end of an ease-in Bézier
   whose arrival isn't its fastest moment in the frame.

#### Can a rigid part reach the block?

**No building can, at any tier.**

- **Crane:** a ball on a rigid cable reaches at most its cable's length from the cable point: 2.9-17 studs at tiers
  1-4, against 26-30 studs to the block. At tier 5 the 37-stud chain hangs from about y 69, so the ball's lowest point
  is about y 29, above the block's top (23.5), and 22 studs out.
- **The others:** the pick, chisels, bit and gun are 2-13 studs long, against 26-35 studs.

So under the new rules, every attack sends something that travels:

- **Crane:** a real pendulum swing on the station's own cable point that hurls the ball (the "launched head").
- **Turret:** a fire stream.
- **Later, for the other six (not in this pilot):** the drill burrowing as a crack, the lava jet, light, and thrown heads.

### Step 2: the pilot (the Wrecking Crane and the Flamethrower Turret, tiers 1-5)

Nothing on these two stretches or slides any more. Rigid parts only turn about a real pivot and stay their real size,
and since nothing rigid can reach the block (above), each building sends something that travels.

**Superseded by pilot 2 (below):** the crane no longer throws its ball (it hits on its cable, from a long boom), and
the turret's fire is new. The rest of this step (the rigs, the aim, the charge and kick, the Lab) still stands.

#### The Wrecking Crane (contact at 0.60 s, the whole attack 2.1 s)

| Phase | Time (s) | What happens |
| --- | --- | --- |
| Anticipation | 0 → 0.34, a 0.07 hang at the top | The boom turns on its turntable (or tower, or shoulder) to face the strike, at most 30°, easing in and out. Meanwhile the ball is pulled back on its rigid cable from the station's own cable point, easing in and out, as far as the room behind it allows: 22° at tier 1, 25° at 2, 18° at 3, 22° at 4. The cable keeps its length. |
| The strike | 0.41 → 0.50 | The ball drops through the bottom of its swing, accelerating, and a whoosh plays as it starts down (the hammer's whoosh, lower). 22° past the bottom the cable lets go. |
| Flight | 0.50 → 0.60 | The ball flies to the face on a slight arc. Its rope or chain swings round to trail behind it, with a smear behind the ball. |
| Contact | 0.60 → 0.67 | The ball freezes for 70 ms, squashed 10% against the face (the only squash). The block jolts, with a white glint and a flash. Big chips, dust and a snow puff burst out. A crater appears, and the crane's thunk plays with its low thump. |
| Recoil | 0.67 → 1.05 | The ball bounces off, tumbling, and lands in the snow exactly 0.38 s later. The boom swings home past its rest and back (1.5 overshoots over 0.4 s). |
| Reload | 1.05 → 2.1 | The ball sinks into the snow (0.3 s). A new ball fades in on the hook, swinging 14° and settling. |

At tier 5 (the Dread Crane) the tower doesn't turn: it is one merged mesh. Its own spiked ball on a glowing chain fades in
under the jib and does the same pendulum, release, hit and bounce, at tower scale.

#### The Flamethrower Turret (first contact at 0.55 s, the whole attack 1.4 s)

| Phase | Time (s) | What happens |
| --- | --- | --- |
| Aim | 0 → 0.24 | The gun turns and pitches about its real mount, overshooting a little and settling: at tier 1 the torch pitches on its fork pin; at 2 the mount turns and the brass gun pitches in its yoke; at 3 the turret turns on its pedestal and the crystal cannon pitches; at 4 the golden horn turns about its middle. At most 28° of turn and 35° of pitch. |
| Charge | 0.24 → 0.40 | The muzzle dips 3°, slowly then fast, with a glow growing in the nozzle. |
| Fire | 0.40 → 0.55 | The gun kicks back 7° in 45 ms. The whoosh plays. The stream's front races from the nozzle to the block in 0.15 s, bending a little out of the barrel. It is Beams and particles, never parts: the fire core, the halo and the flame at its head. |
| Contact | 0.55 → 0.60 | The stream and the gun hold 50 ms. A splash, fire and steam burst out with a white glint, a scorch appears, and the hiss and crackle play. |
| Blast | 0.60 → 1.05 | Two more pulses of fire hit the block, each a smaller kick of 3°. Each kick overshoots and settles over 0.32 s. |
| Stop | 1.05 → 1.41 | The stream's tail runs to the block (0.12 s), and the gun turns back to rest with an overshoot. |

At tier 5 (the Darkfire Turret) the tower stays still and its dark fire streams from its nozzle the same way.

#### Why the crane throws its ball, and the alternatives

From the measurements above, the crane's cable is 2.9-17 studs at tiers 1-4 and its cable point is 26-30 studs from the
block. A pendulum can't reach. The pilot keeps the real pendulum for the wind-up and the drop, then lets go at the
bottom, so the hit itself is a thrown ball (a "launched head" in your brief). Two other ways would let the ball slam
the block on its cable:

- **A longer-cable crane.** Rebuild the crane models (Blender, every tier, then upload and rebuild the templates) with a
  boom long enough to hang the ball beside the block. That means a cable of 26 studs or more, so a crane about 35 studs
  tall, which towers over its pad at tiers 1-2 and changes the look you approved.
- **Move the pads in.** Put the crane's pad within reach of the block (3-17 studs, depending on the tier). It would sit
  against the ring round the ice, where you stand and tap, and the plot layout (and every building on it) would change.

Both are bigger changes than the pilot, so I didn't make either. Say if you'd rather have one of them.

#### Tuning it live: the Swing Lab (F4)

Under the swing's sliders there is a new group, **"BUILDING ATTACKS: TUNING"**. It has a slider for every timing and
curve of both buildings (`AttackConfig.Tunables`), with sub-groups "Wrecking Crane" and "Flamethrower Turret". A change
applies to the next attack.

The panel also has three buttons:

- **Crane now** and **Turret now:** start your plot's next attack at once.
- **Attacks 0.25x:** slow-motion for every building attack.

**Save** prints the numbers you changed in Output, as `[SwingLab] Building attacks tuned (AttackConfig.Timings): Swing.WindUp = 0.3, ...`, ready to go into `AttackConfig.Timings`. A/B and Reset cover them too. Each slider stays inside your brief's ranges:

- wind-up and charge: 0.15-0.35 s;
- hit-stops: 40-80 ms;
- recoil and settle: 0.2-0.4 s;
- squash: at most 10%.

#### Checks done

- **Specs:** all 48 pass, 41,914 checks. `tests/BuildingAttacks.spec.luau` now also checks:
  - the curves, the ballistic and bounce maths, and both timelines against your brief's ranges;
  - every tier's rig and aim parts;
  - the tunables, and that `TuningSet` keeps each in range;
  - the whoosh cues.
- **Play on a fresh save, the pilot at tiers 1 to 5, upgrades 0 and 5:**
  - no errors or warnings in Output;
  - both buildings attack at every tier;
  - stills taken with every attack pinned at a time (`StudioAttackAt`): the crane at rest, at the top of its wind-up,
    in flight, at contact and bouncing off; the turret mid-blast from the side and from behind.
- **A fix from those stills:** the turret's stream was nearly invisible against the snow by day, because its beams added
  light. It now draws mostly in its own colour (`Stream.CoreGlow`, `WideGlow`, `CoreSee`, `WideSee`, also sliders).
- **The new impact sound** (`AttackFlamethrowerTurretHit`, 86130143068608) is approved.
- **Not checked yet:**
  - the sounds by ear (I can't listen);
  - another player's view of these attacks (a 2-player test);
  - the frame cost;
  - the text-size audit (you asked me to wait). The stills tool came with pilot 2 (below).

### What to look at (the pilot)

Play is running in Studio on a fresh save, with your plot set by the debug action **"Building attacks: the pilot"**:
the crane and the turret at **tier 3, 4 upgrades** (fire, not the 5th upgrade's purple plasma), nothing else built,
block level 400.

To try another tier, use F2 > Building attacks > "Building attacks: the pilot" (Tier 1-5, Upgrades 0-5). Stand at
your plot (PLOT) facing the block. F4 opens the Lab: **Crane now**, **Turret now**, **Attacks 0.25x**.

Things to judge, at each tier:

1. **Nothing stretches.**
   - The boom and the gun turn about their own mounts and keep their size.
   - The cable never changes length.
   - No beam "rope" grows.
2. **The crane has weight.**
   - Its wind-up is visible: the ball pulled back as the boom turns, a breath at the top.
   - The drop is the fastest moment.
   - The ball holds, squashed, on the face for a beat.
   - The block jolts, with chips, dust and the crater.
   - The ball bounces off into the snow, and the boom overshoots and settles.
3. **The turret has a kick.**
   - It aims with a small overshoot, then dips as it charges.
   - It kicks on the shot and again, smaller, on the two pulses.
   - The fire races to the block and splashes, with steam and a scorch.
4. **The sound lines up.** The whoosh comes as the strike starts (the ball's drop, the shot), and the impact on contact.

Points I'm unsure of, each with its slider:

- **Tier 1-2's pull-back is small.** The Scrappy crane's cable is 2.9 studs, so 22° is under a stud of travel. The room
  behind the ball limits it: any further back and it would go through the boom. The slider "Wind-up: share of the room
  behind" is already at its top (1). A bigger pull-back needs a larger `Back` in that tier's `Rig` (`AttackConfig`),
  and the ball would then pass through the station.
- **The thrown ball is fast.** It covers 24-30 studs in 0.1 s. Slider: "Flight to the block", 0.05-0.2 s.
- **The chain flies with the ball.** At tiers 3-4 the ball's chain is one mesh with it, so the chain flies too, trailing
  straight behind like a rod. The upgrades' balls (U1, U5) fly with it.
- **The reload.** The thrown ball sinks into the snow and a new one fades in on the hook. The other choice would be the
  ball flying back to the hook, which would be a slide again.

When you're happy (or say what to change), I'll tune these two, then redo the other six the same way.

### Pilot 2 (2026-12-15): the crane on its cable, the turret's cartoon fire

Your two fixes to the pilot. The other six buildings are untouched. Nothing was merged or published.

#### The Wrecking Crane: no more thrown ball

**A long boom at every tier.** Each tier was remodelled in Blender, in its own style
(`tools/blender/buildings/WreckingCrane.py`, step 1, 9e4ff06). Every boom is about 45 studs, reaching from pad 5 over
the plot to the block's face, so the ball hangs near the block and hits it on its cable:

| Tier | The boom |
| --- | --- |
| Scrappy | Lashed wooden poles with a king-post truss |
| Workshop | An iron lattice with brass collars and pendants |
| Frost-tech | A white lattice jib with a tower head and glowing ties |
| Enchanted | Floating moonstone segments with rune rings |
| Dread Crane | The spiked iron arm on a collar, with a counter-arm and a stay from the spire |

- The pad, the aura and the tier's look are kept. At rest, the slewing superstructure turns 10° out to face its boom.
- **It never hides the block, the TAP! prompt or a reveal.** On your plot the boom, its superstructure, the rope and the
  chain fade (to 0.8, over 0.15 s) while they would stand between your camera and any of those three, then come back.
- **Faded buildings:** a faded crane keeps its full size (`BuildingConfig.FadedScaleOf`), or its boom would stop short
  of the block.
- **A stand-in crane doesn't attack.** If a tier's template is missing, the greybox stand-in has no boom, so it has no
  attack.
- The models were re-uploaded in place as group 921449746 (all approved), the templates rebuilt and the place saved.
- **The crane's UI icons are outdated.** The Build card's pictures (`Building_WreckingCrane`, `_T2`-`_T5`) still show
  the old short cranes. A changed picture is a new asset, and new uploads were limited to this work's flame textures
  and models, so I didn't re-render or re-upload them. To refresh them:
  `python tools/icons/compose_icons.py --ui --render Building_WreckingCrane Building_WreckingCrane_T2 ...`, upload,
  and swap the new ids into `UITheme.Icons`.
- **Triangle budgets** (`store-assets/buildings/TRIANGLE_COUNTS.md`, regenerated):

  | Tier | Triangles | Budget | Over by |
  | --- | --- | --- | --- |
  | Scrappy | 8,676 | ~6,000 | 45% (the pole boom alone is 3,876) |
  | Workshop | 11,336 | ~10,000 | 13% |
  | Enchanted | 21,046 | ~20,000 | 5% |

  Frost-tech and the Dread Crane are under. Every mesh is still under 10,000. Say if you want the Scrappy and Workshop
  booms lightened.

**The attack** (step 2, b669035; `AttackMotion.CraneTimes`, `PendulumAngle`, `SlewAngle`, `ChainSway`):

| Phase | Time (s) | What happens |
| --- | --- | --- |
| Turn and wind-up | 0 → 0.30, a 0.06 hang | The boom turns to the block (InOut, at most 30°). Meanwhile the ball is pulled back on its rigid cable from the boom's tip, the fixed point: 34° at tier 1, 32° at 2, 30° at 3, 28° at 4, 24° at the Dread Crane. |
| The drop | 0.36 → 0.47 | A pendulum's quarter swing: still at the top, fastest at the face. The whoosh plays as it starts, with a smear behind the ball. |
| Contact | 0.47 → 0.54 | The same contact as before: 70 ms frozen, squashed 10%, the block's jolt, the glint, the chips and dust, the crater, the thunk and its thump. |
| Rebound | 0.54 → 0.86 | Back off the face on its cable, to half the wind-up's angle past rest, fastest as it leaves. |
| Settle | 0.86 → 1.81 | It swings to and fro, two half-swings dying away. The boom swings home past rest and back. |

- **Nothing detaches, slides or fades** (except the occlusion fade above).
- **The chain swings link by link.** At tiers 2-5 the chain is drawn as copies of its first link, and the copies bend
  with a damped sway pushed by every change of the ball's speed. A rope (tier 1) stays straight, as a rigid cable.
- **Checked in Play:**
  - At tier 3 the ball's box reaches 0.14 studs into the face at contact, and rebounds 2.7 studs past rest.
  - Tiers 1, 2, 4 and 5 swing the same way. The Dread Crane has 18 links and its spiked ball squashes.
- **Every number is a slider** in the Lab's "Wrecking Crane" subgroup.

#### The Flamethrower Turret: cartoon fire, not smoke

The aim, charge and kick are as before. The fire is new (`AttackConfig.Fire`).

- **Colour.** The stream is three beams of one new flame-licked band texture (`FlameBand`), nested in one another:
  - a red-orange rim, solid, which is the cartoon edge that shows on white snow;
  - a bright orange body;
  - a white-yellow core that glows.

  A soft additive halo goes round them. There is no grey, brown or dark red in the flame.
- **Flame tongues.** A new flipbook texture per palette (`FlameTongueFire`, `FlameTonguePlasma`, `FlameTongueDark`:
  4 x 4 frames of a cartoon flame with a dark-red rim, orange, yellow and a white-hot core).
  - Each lives 0.2-0.36 s, growing, flickering and shrinking as it flies.
  - They fly as fireballs: round head first, tip trailing.
  - They follow the beam's curve to the block, on a parabola leaving along the barrel.
  - The stream is tight at the nozzle and a little wider at the block (0.6 → 1.8 studs before the tier's size).
- **Glow.**
  - The core beam, the halo and the soft glows round the stream emit light, and the flames are drawn bright.
  - The building's one light (BuildingEffects' own, borrowed while it fires: `station.lightBorrowed`) warms in the
    nozzle as it charges, flashes there as it fires and on the block at each strike, flickers through the blast, and
    fades after.
  - Only on your own plot, with full effects.
- **Embers.** A few bright sparks fly off the stream, and some bounce back off the block at each strike.
- **At the block**, each strike:
  - a bright flash;
  - fire splashing across the face, and flames licking up it;
  - embers bouncing back, and steam hissing off;
  - a small grey wisp once the stream stops (the only smoke; never in the stream);
  - the scorch glowing orange in the fire's colour before it cools to dark.
- **Tiers.** Real fire at tiers 1-4, bigger and hotter each tier (`Fire.Size` 0.9 → 1.25, `Fire.Heat` 0.15 → 0.85: a
  wider white core, more glow and light). The 5th upgrade keeps its violet plasma and the Darkfire Turret its crimson
  dark fire, each with a white-hot core and its own glow.
- **New textures**, made by `tools/make_particle_textures.py` (`flame_band`, `flame_tongues`) and uploaded as group
  921449746 (all four approved):

  | Texture | Asset id |
  | --- | --- |
  | FlameBand | 125512202252866 |
  | FlameTongueFire | 104115747049155 |
  | FlameTonguePlasma | 70481477512083 |
  | FlameTongueDark | 108040169475541 |

- **Gone:** the old fire's grey-brown flame puffs, its splash and flow particles, and `Stream.CoreGlow`/`WideGlow`/
  `CoreSee`/`WideSee`.

#### Tuning it live (F4)

The Lab's group "Building attacks: tuning" now has six subgroups (`AttackConfig.LabSubs`):

- the Wrecking Crane;
- the turret's aim, charge and kick;
- the turret's fire: every size, lifetime, rate, glow and light, the stream's widths, and each tier's heat and size;
- the colours of the fire, the plasma and the dark fire: each colour's R, G and B, 0-255.

Save prints the changed numbers for `AttackConfig.Timings` and `AttackConfig.Fire`.

#### Stills

`python tools/pilot_stills.py` (new) catches each attack at its moment and freezes its particles:

- the crane just after contact, looking along the struck face;
- the turret mid-blast as its second strike lands.

The pictures are in `store-assets/visual-review/building-attacks/pilot/`, with two sheets beside that folder
(`store-assets/visual-review/building-attacks/`):

- **STILLS_PILOT.png**: a row per tier, the crane by day and at night, then the turret by day and at night.
- **STILLS_PILOT_FIRE.png**: the turret at pink dusk at tiers 1-5, and the plasma (tier 3 with 5 upgrades) by day, at
  pink dusk and at night.

What they show:

- **The crane, every tier.** The ball is on the face at contact, hanging from the boom's tip, with the chips and the
  crater flying. From tier 2 the chain hangs link by link.
  - At tiers 1-4 the camera looks along the struck face from the side away from the crane, so the ball isn't hidden
    behind the ice. The boom therefore shows from its side and small; judge its reach and the swing in Play.
  - At tier 5 the Dread Crane's spiked ball is on the face, under its spiked arm.
- **The fire reads as fire** at every tier, by day, at pink dusk and at night:
  - the red-orange rim shows against the white snow, with the orange body and the white-hot core inside it;
  - the tongues fly along the stream as fireballs;
  - the flash and the licks show at the face;
  - it grows from tier 1's thin torch stream to tier 4's thick horn stream;
  - nothing grey is in the stream. The white puff at the face (tiers 3-4) is the steam.
- **The plasma** (tier 3, 5th upgrade) reads violet with a white core, by day too. **The dark fire** (Darkfire Turret)
  reads crimson, with a white-hot core near the nozzle and licks at the face, in all three looks.
- **Not from the attacks:** the green and violet haze behind the block in two tier-2 day shots is the block's own glow
  (the creature's rarity colour behind the ice).
- **The tier-5 turret's shots** are from the side away from the Dread Crane. From the other side its boom stands
  between the camera and the stream: that is the stills' camera, not your own, which the boom's fade keeps clear on
  your plot.

#### Checks

- **Specs:** all 48 pass, 42,290 checks (`python tools/run_specs.py`). `tests/BuildingAttacks.spec.luau` (1,193)
  now also checks:
  - the crane's pendulum, slew and chain sway, and its timeline;
  - the fire's palettes (fire at tiers 1-4, the plasma signature, the dark fire at tier 5);
  - heat and size growing over tiers 1-4;
  - every palette's colours; in the real fire, a white-yellow core, an orange body, red only at the rim, and no grey
    or brown (every colour bright, hues red to yellow);
  - a white-hot core;
  - the uploaded flame textures;
  - the tongues' lifetimes within 0.2-0.4 s, shrinking as they fly;
  - the glow, the embers, a small wisp, the hot scorch;
  - the stream wider at the block than at the nozzle;
  - every tunable in one of the Lab's subgroups, and a tier's and a colour channel's path through
    `TuningGet`/`TuningSet`.
- **Play**, at tiers 1-5 with 0 and 5 upgrades, by day, at pink dusk and at night (the stills run):
  - both buildings attack at every tier;
  - no errors or warnings from the game in Output;
  - Roblox printed "Asset content representation is being generated" for the plasma's flame texture the first time it
    was used after the upload, and never again (the plasma stills show its tongues).
- **Tongues:** with `VelocityParallel` a flame texture drawn tip-up flies sideways. Turned 90 degrees it flies round
  head first with its tip trailing, the same from either side of the stream (checked from both sides).
- **Not checked:**
  - the sounds by ear (unchanged);
  - another player's view (the fire and the boom are client-side, like the rest of the attacks);
  - the frame cost of the new fire (more particles than the old stream, within the plot's particle budget). Say if you
    want `attacks_perf.luau` run again before the other six.

#### What to look at

Play is running with the pilot at **tier 3** (no upgrades: real fire), block level 400. To try another tier: F2 >
Building attacks > "Building attacks: the pilot" (Tier 1-5, Upgrades 0-5; 5 upgrades at tiers 1-4 for the plasma). F4:
**Crane now**, **Turret now**, **Attacks 0.25x**.

1. **The crane.**
   - The boom over the block never hides it, the TAP! prompt or a reveal: walk round the block.
   - The ball's pull-back, the drop, the freeze on the face, and the bounce back on its cable.
   - The chain bending link by link at tiers 2-5.
2. **The fire.**
   - Does it read as fire on the snow by day, at pink dusk (debug Day-night) and at night?
   - The tongues' speed and size, the flash and the licks on the face, the light on the snow, the wisp, the scorch
     cooling.
3. **Plasma and dark fire.** Tier 1-4 with 5 upgrades, and tier 5.
4. **The sounds** are unchanged.

### Rollout (2026-12-15): the other six buildings

You approved the pilot. The same rules now go to the Ice Pick Post, Heat Lamp, Chisel Mill, Ice Drill, Lava Pump and
Sun Mirror Tower:

- rigid parts only turn about real pivots;
- something travels where a part can't reach;
- every hit has a wind-up, a fast strike, a hit-stop, a jolt and chips, a recoil and a settle;
- cartoon effects that read by day, at pink dusk and at night;
- each tier grows, up to the dark tower.

**Your Swing Lab values.** None were saved. `SwingTuning.luau` and `AttackConfig`'s numbers are what pilot 2
committed, and the Lab's attack Save (it prints the changed numbers in Output) wasn't used after that. So the pilot's
numbers are the ones in the repo, unchanged.

#### Step 0: before anything new

**The pilot's frame cost** (`tools/studio/attacks_perf.luau`, ABBA):

- The setup: your Studio save with "show all" at tier 5 (all eight buildings as dark towers), seven maxed dummy plots,
  night, tapping 10 a second.
- Attacks on against off: **+0.33-0.34 ms script a frame** at hd_1080, 844x390 and 667x375.
- Render CPU within noise: +0.05 ms (PC), +0.2 (844x390), -0.15 (667x375). GPU unchanged.
- +13 to +23 draw calls.

That is the starting point for step 3's budget: the rollout may add at most 0.5 ms a frame on the phones.

**The Scrappy and Workshop cranes, back within their triangle budgets:**

| Tier | Before | After | Budget |
| --- | --- | --- | --- |
| Scrappy | 8,676 | 5,878 | 6,000 |
| Workshop | 11,336 | 9,858 | 10,000 |

- The long boom's wooden timbers, the mast and the king posts use a cheaper grained beam (`lean_beam`: chamfered, two
  grain grooves). The decks use a cheaper plank (`lean_plank`).
- The stay and the pendants are sagging ropes (`sag_rope`) instead of the kit's 17-point cables.
- Rings, the barrel, the boiler and the portholes have fewer segments. The lattice's braces are 3-sided.
- The look from the game's camera is the same (`WreckingCrane_lineup.png`).
- Built, exported (run.py's new `export:1,2` step: only those tiers), uploaded in place (the same asset ids,
  approved), and the templates rebuilt. The place is saved. `TRIANGLE_COUNTS.md` has no tier over budget.
- `room_check.py` names only the boom, its cable and the ball, which reach over the plot to the block on purpose.

**The crane's Build card icons, with the long boom.** The shared building camera looks at the boom end on, so the
base shrank to a speck. The crane gets its own camera (`render_icons.py` `CRANE_VIEW`):

- side on from near the ball, a 30 mm lens: the boom runs across the card and the ball hangs big at its end;
- the dark tower's card frames the whole tower with its boom, not only its crown.

All five were re-rendered and uploaded as the group, and their new ids are in `UITheme.Icons`. They were **pending
review** at upload: until Roblox approves them, the Build card shows nothing for the crane.

#### Step 1: the six machines

The six buildings are now `src/player/AttackMachines.luau`: one module that launches and poses each machine, called by
`BuildingAttacks` like the crane and the turret. The old flying and aiming code (the stretching spring, the sliding
copies) is gone. Every number is in `AttackConfig.Timings.<Kind>` and every colour in the tier's look. The timelines are
in pure `AttackMotion` (and `AttackRules.StrikeTimes`), so the spec checks their order, the hit-stop and the strikes.

| Building | How it attacks | First contact | Whole attack | Jolt |
| --- | --- | --- | --- | --- |
| Ice Pick Post | The pick winds back 55 degrees about its pivot. Its arm, a lazy-tongs of rigid bars turning on pins, shoots out and the pick bites into the face. It springs back as the pick kicks up, then settles. Chips and a crack mark. | 0.34 s | 0.94 s | 0.08 |
| Heat Lamp | The head turns to the block, overshoots and settles, and glows hotter, trembling. A pulse of heat travels to the block along a shimmering cone (an orange body, a hot core, a soft halo). The melt spot glows, drips and steams, and the light flashes on the block. The head kicks back. | 0.64 s | 1.34 s | 0.05 |
| Chisel Mill | The wheel spins up (a whole number of turns, fastest as the chisels leave) and launches three chisels. Each flies end over end on an arc and stabs in blade first with a crack. It quivers, pops out and falls. | 0.56 s | 1.48 s | 0.06 |
| Ice Drill | The bit spins up and feeds down into the ground along its own axis. A crack races over the snow to the block. The bit erupts up under the block at 35 degrees with a spray of ice, and the block jolts upward. It grinds through two more strikes, sinks back and rises out at the station past rest. | 0.73 s | 1.67 s | 0.22 (up) |
| Lava Pump | The pump heaves back on its lever, then its stroke launches a lava blob (a glowing core in a darker rim, stretched along its flight). The blob arcs, dripping embers, and splats on the face. Steam rises and glowing drips run down and cool. A turning nozzle (tiers 3-4) aims and kicks. | 0.79 s | 1.20 s | 0.18 |
| Sun Mirror Tower | The mirror tilts to the sun and charges while a sunbeam comes down from the sky into it. It snaps to the block and the beam snaps on (a saturated rim, a glowing core, a soft halo). It burns in three pulses with sparks and a heat shimmer, is cut, and the mirror turns back. | 0.59 s | 1.49 s | 0.12 |

Every hit has a wind-up (0.15-0.35 s), a fast strike, a hit-stop at contact (40-80 ms, 50-60 by default), a jolt and
chips, then a recoil and a settle. The sound plays at contact. Each tier grows (`TierScale`: 1, 1.15, 1.3, 1.5, and 2.4
for the dark tower), and from Frost-tech (tier 3) the mechanical kinds add sparks in the attack's colour. The dark
towers build their pieces at tower scale in their accent: an iron pick on a glowing arm, a dark chisel with a glowing
blade, a dark drill.

**Choices made, without asking:**

1. **The Ice Pick Post's arm is a lazy-tongs.** The pick stands about 34 studs from the block, so it can't swing into
   it. A spring would stretch, so the arm is a scissor arm of rigid bars on pins: every bar keeps its length and only
   turns about its pins (the spec checks it). The fence's old posts use the same machine with a short arm. They never
   jolt the block.
2. **The pick strikes once per attack (it was twice) and leaves a crack.** One clean snap reads better than two small
   pecks. The mill's chisels leave cracks too.
3. **The drill feeds along its own axis.** That is the one move along a line instead of a turn: a drill bit going
   straight into the ground is how a drill works.
4. **The turret keeps no jolt.** Fire doesn't push. Every other kind jolts, and the low thump under the impact plays
   exactly when the jolt is 0.12 studs or more (the drill, crane, pump and mirror).
5. **Beams get a saturated rim.** On white snow by day a pale beam vanished in the middle. The lamp's cone and the
   mirror's beam now have three layers, like the turret's fire: a solid coloured body (no added light), a glowing
   core and an additive halo. Each tier's `Rim` colour is a slider.
6. **The drill's eruption has its own spray** (`Particles.Erupt`: ice chips thrown up and out), so it reads as
   bursting up from under the snow.
7. **The chisels are bigger** (4.2 by 0.8 studs, from 3 by 0.62). At the size of a level-400 block they were too small
   to read.
8. **The mirror's sunbeam from the sky stays on while it burns,** so you can see where the light comes from.
9. **The hit-stop sliders are limited to 40-80 ms,** the brief's range.
10. **A new Studio switch, `StudioAttackOnly`** (a building id, "Fence" or "None", set on the client): only that
    building's attacks start. It lets the stills catch one building without the others' flashes in the picture.
11. **No Build card icons changed:** none of the six models changed.

**The tuning group.** Every timing, colour and size of the six is a slider in the Swing Lab's "Building attacks:
tuning" group, one subgroup a building. The Lab's buttons now include "Pick now", "Lamp now", "Mill now", "Drill now",
"Pump now" and "Mirror now", beside the crane's and the turret's.

**Stills.** `python tools/attack_stills.py` (solo Play, Studio in front) takes every building at tiers 1-5, by day, at
pink dusk and at night. For each picture it:

1. sets up "show all" at the tier;
2. lets only that building attack (`StudioAttackOnly`);
3. pins the attack just after its first contact (`StudioAttackAt`) and freezes the particles;
4. picks a camera from the side whose view of the attack nothing solid crosses.

Most station meshes can't be raycast (`CanQuery` off), so it also tests their boxes. At tier 5 it tries closer and
higher spots and avoids standing right beside a tower. Eight dark towers crowd the plot, so a few tier-5 pictures
still have a tower down one side.

**Checks so far:**

- `run_specs.py BuildingAttacks`: 2,728 checks pass.
- No `[Attacks]` errors in Output.
- The fence pecks: with only the fence allowed, the posts struck 4 times in 12 s.
- The stills by day (tiers 1-5) and at pink dusk and night (tiers 1 and 3) read for every building.

#### Step 2: the sound

Each building now has two sounds: a **whoosh** as the move that carries its strike starts, and its **impact** at
contact. All are style A (rounded, nothing rasping at 3-6 kHz), made by `tools/make_sfx.py` and uploaded as the group.

| Building | Whoosh (new) | When it starts | Impact |
| --- | --- | --- | --- |
| Ice Pick Post | the tongs clacking open on their pins, a short swish | the snap, 0.1 s before contact | the woody tock and tiny crunch (unchanged) |
| Heat Lamp | a warm C-G hum swelling as the head heats, a soft "vwoom" of air | as the head has turned (Aimed) | the warm C-G swell (unchanged) |
| Chisel Mill | the wheel's wooden whirr, a soft "fft" per chisel thrown | the first chisel's launch | the C-major tink and tock per chisel (unchanged) |
| Ice Drill | a "thoomp" into the snow, a low gritty rumble racing to the block | the plunge, 0.58 s before the eruption | **new**: a deep thunk from below, a burst of crunch, then the old grind |
| Wrecking Crane | the heavy whoosh (pilot) | the drop | the big thunk (pilot) |
| Flamethrower Turret | the whoomph (pilot) | the fire | the fwump and hiss (pilot) |
| Lava Pump | a pneumatic chuff, a bubbly gloop and a rush of air | the launch | the bloop and splatter (unchanged) |
| Sun Mirror Tower | a glassy C-E-G-C climb over a warm C-G hum | as the mirror has tilted to the sun | the glassy "shing" (unchanged) |

**The mix.**

- Levels: the impacts sit 13-18 dB under your tap, and the whooshes 17-23 dB under it.
- The lamp, mill and mirror stay tuned to C major (only C and G-C-E-G notes), so they never clash with the streak.
- Everything is under 2.5 kHz: the mill's whoosh has 0.57% of its energy above it, the rest less.
- The cap is unchanged: at most 3 at once from your plot, 1 from each other plot. Whooshes play on your own plot only.

**One change to the cap.** A whoosh never takes the last of the 3 places: that one is kept for an impact
(`AttackRules` Gate's `lead`). Without it, eight buildings' whooshes filled the cap and the contacts went silent. The
spec checks that whooshes take at most 2 places and that the last place goes to an impact.

**Listening pack.** `python tools/attack_sound_preview.py` mixes the game's own `.ogg` files at their game levels.
It runs the attacks' real timelines, the cap, the duck after your taps and the copies' rhythm. It writes WAVs with a
`_phone` version each, and a README, into `store-assets/visual-review/building-attacks/sound/` (the WAVs stay out of
Git).

| Scene | Loudest 400 ms | Energy at 3-6 kHz | Sounds let through / asked | Under your taps |
| --- | --- | --- | --- | --- |
| All eight at tier 3, alone | -35.2 LUFS | 0.07% | 110 / 198 | - |
| All eight as dark towers, alone | -33.0 LUFS | 0.03% | 122 / 250 | - |
| Your taps alone (Axe tier 9, 10 a second, the streak) | -18.4 LUFS | 0.16% | - | - |
| Your taps over all eight at tier 3 | -18.3 LUFS | 0.16% | 110 / 198 | 22.8 dB |
| Your taps over all eight as dark towers | -18.4 LUFS | 0.15% | 122 / 250 | 20.6 dB |

So with all eight running, the plot is a soft machine hum about 21-23 dB under your taps. It never has more than 3
sounds at once and doesn't change how loud your taps are.

**Uploads.** Seven new sounds went up as the group: the drill's eruption and six whooshes (ids in
`AudioConfig.Files`). They were pending review at upload, and **Roblox approved all seven** the same day
(`upload_models.py --check`). A cue whose file hasn't loaded is skipped (`Audio.Loaded`), so nothing errors. The drill's old `AttackIceDrill` cue is left in `AudioConfig`
but nothing plays it.

**Choices made, without asking:**

1. **The lamp's whoosh starts as the head has turned,** not at the pulse, so the hum rises with the glow.
2. **The drill's whoosh starts at the plunge.** Its rumble runs under the crack racing over the snow, and the thunk
   lands on the eruption.
3. **The mirror's whoosh is the charge** (a rising C major arpeggio). It ends on the beam's snap.

**Checks:**

- `run_specs.py BuildingAttacks SoundRules`: every check passes. Every building has a whoosh whose lead into the first
  strike is 0.05-0.65 s.
- In Play at tier 3 every new whoosh and the eruption played, with no sound errors in Output.

#### Step 3: the frame budget

**The test.** `tools/studio/attacks_perf.luau` with:

- your Studio save, "show all" at tier 5 with Masterwork (all eight dark towers);
- seven maxed dummy plots, night, at your plot;
- the attacks off and on in ABBA order, idle and tapping 10 a second.

The busy scene keeps the CPU saturated (about 21 ms a frame, mostly the eight plots' tower effects), so frame and
render times swing by a few tenths of a ms from run to run. The tool now repeats the ABBA (`ROUNDS_OVERRIDE`) and gives
the median of each round's on-minus-off difference. The final numbers are 3 rounds on each phone and 2 on PC.

| Screen | Frame time | Script | Render CPU | Draw calls |
| --- | --- | --- | --- | --- |
| 844x390 phone | +0.18 idle, -0.04 tapping | +0.44, +0.48 | +0.15, +0.2 | +35, +39 |
| 667x375 phone | +0.37 idle, +0.18 tapping | +0.44, +0.48 | +0.15, +0.2 | +44, +49 |
| PC (hd_1080) | +0.28 idle, +0.29 tapping | +0.48, +0.49 | +0.15, +0.13 | +33, +36 |

All in ms a frame. **Within the 0.5 ms budget on both phones.** The GPU is unchanged.

**What the time is.**

- The script time is the machines' own motion. The biggest part is moving 35-40 parts a frame in one `BulkMoveTo`,
  about 0.16 ms: a part costs about 5.7 µs to move in this Studio, whatever the part.
- After that come each kind's poses: 0.025-0.05 ms each (the crane's chain the most).
- The particles' share was measured on its own. A new Studio switch, `StudioAttackReduced`, runs the attacks as with
  reduced effects: the motion without particles. Their share is +0.07 ms of script and 0.0-0.15 ms of render CPU.
- Before the trims, single runs showed render CPU up to +0.65 ms and frame time up to +1.1 ms on the 844x390 phone,
  so I trimmed.

**Trimmed (particles only, never the motion):**

1. **Impact bursts on your block: at most 8 a second, from 14.** With all eight as dark towers the cap was hit all the
   time. One building alone never reaches it, so a single building's hit looks the same.
2. **A burst's particle count grows with the attack's size only up to 1.3 times, from 1.6** (`Rules.BurstGrowth`).
   This affects the tier-4 and tier-5 bursts, the turret's splash and the drill's eruption. The particles still grow
   to full size.
3. **The bursts whose colour is the same for every building share one emitter** (ice chips, snow, steam and water,
   per size). The particles stay where they were emitted, so nothing looks different. Roblox seems to batch emitters
   with the same texture already, so this didn't lower the draw calls; it does mean fewer objects.
4. **The Heat Lamp's impact lost its water drips.** The melt spot already drips while the heat holds.
5. **A move whose part is already there is skipped** (12-14 of about 50 a frame). It didn't measurably lower the time:
   BulkMoveTo seems to skip them itself.

**A second player's view** (a 2-player test: Player1's plot with all eight at tier 3, Player2 walking up to it):

- Within 70 studs of Player1's block, Player1's attacks showed (about 50 strikes in 6 s), with the motion and the flash
  only: no particle emitter fired.
- At 110 studs, nothing ran: 0 strikes and 0.02 ms a frame.
- Player2's simplified view of Player1's tier-3 plot cost 0.42 ms a frame at 58 fps: the same motion without
  particles, marks or jolts.
- Plots are about 137 studs apart, so from your own plot or the plaza you never run another plot's attacks; only when
  you walk onto someone else's plot.

**Choices made, without asking:**

1. **The budget is judged by the frame time,** the true per-frame cost, with the script time (also under 0.5) beside
   it. Render CPU runs on its own thread, so it doesn't add to the frame one for one.
2. **The turret's fire (the approved pilot) is untouched** except where it shares the burst rules (the cap and the
   growth). Its continuous flames weren't trimmed: the numbers were within budget without that.
3. **Other plots keep their full motion** within 70 studs, as the design says. Stepping them at a lower rate would save
   about half their 0.4 ms, but only while you stand on someone else's plot.

**New tools:**

- `attacks_perf.luau`'s `ROUNDS_OVERRIDE` (repeat rounds) and `Deltas` (the median differences).
- `StudioAttackReduced` (client), for the particles' own share.
- `StudioAttacksParts`' `Moved` and `Skipped` (parts moved and moves skipped a frame).

**Checks:** `run_specs.py BuildingAttacks SoundRules` pass (2,766 and 2,091 checks; the spec now also checks
`BurstGrowth`).

#### Step 4: stills, checks and docs

**Specs.** `python tools/run_specs.py`: all 48 specs pass (43,926 checks), with `BuildingAttacks` (2,766) and
`SoundRules` (2,091).

**Text-size audit** (`python tools/text_size_audit.py --min 13`, both phones): every screen reads at 13 px or more
except one caption that isn't from this branch:

- In the Upgrades window's Upgrades tab, a locked Flamethrower Turret upgrade's button says "Own 50 Flamethrower
  Turret" or "Own 100 Flamethrower Turret". It draws at 12 px on the 844x390 phone and 11 px on the 667x375 phone
  (the longest building name in the longest caption).
- It shows because the test save owns 25 of each building ("show all" at tier 3), so the turret's 4th and 5th upgrades
  are still locked. The 2026-12-09 audit ran on a save without those locked cards.
- **Not fixed here** (AGENTS.md: no unrelated changes in a feature). Two simple fixes for later: drop the building's
  name from that caption ("Own 50": the card already shows the building), or give the caption a phone-only
  `MinTextSize` and let it wrap.

**Docs.**

- `docs/GAME_DESIGN.md`: "How each building attacks" describes all eight (steps 1-3), with the sounds, the bursts' cap
  and the measured cost.
- `AGENTS.md`: the Building attacks entry is rewritten for the rollout: the rules, the eight kinds, `AttackMachines`,
  the sounds and the gate, the listening pack, the stills tool, the Lab, the debug actions, the cost and how to measure
  it. The Studio switches line names `StudioAttackReduced`, `StudioAttackOnly` and the `Moved`/`Skipped` counts.

**Stills** (`python tools/attack_stills.py`; `store-assets/visual-review/building-attacks/STILLS_ALL.png`, one sheet a
building in `all/STILLS_<building>.png`):

- **All 120 are taken:** 8 buildings, tiers 1-5, each by day, at pink dusk and at night. Each attack is caught alone,
  just after its first contact.
- **Every attack reads in all three looks:**
  - the pick's tongs arm, glowing on the Shadow Spire at night;
  - the lamp's cone;
  - the chisels;
  - the drill's crack racing over the snow and its bit erupting;
  - the crane's ball on its chain;
  - the turret's fire;
  - the lava blob;
  - the mirror's sunbeam and burn.
- **At tier 5** the eight dark towers crowd the plot, so most pictures have a tower down one side.
- **A few pictures show a Christmas Present Block:** one was rolled during the take. It shows the attacks still land
  on it.
- **How they were taken:**
  - The stills tool brings Studio to the front, and you were in another game for part of the night. So a background
    check waited until the PC had had no input for 90 s before each chunk.
  - Play stopped twice while the chunks waited, with nothing in Output saying why. I started it again each time.
  - Four shots came back empty the first time and were taken again: the mirror at tier 5, pink dusk, and the first
    shots after a look change at tier 5.
- **Committed:** the 120 pictures, `STILLS_ALL.png` and the eight per-building sheets, about 83 MB together.

**Studio switches:** none left set in Edit (checked after the specs).

#### What to look at (the rollout)

Play is running with **"Building attacks: show all" at tier 3**: all eight buildings, no upgrades, block level 400,
none faded. Press PLOT to stand where you tap.

- To try another tier: F2 > Building attacks > "show all" (Tier 1-5; Upgrades 0-5, where 5 shows each building's
  signature; at tier 5 the Masterwork dark towers).
- F4 (the Swing Lab): **Pick now**, **Lamp now**, **Mill now**, **Drill now**, **Crane now**, **Turret now**, **Pump
  now**, **Mirror now** fire one attack at once. **Attacks 0.25x** slows them all down.
- The "Building attacks: tuning" group has a slider for every timing, colour and size (one subgroup a building). It
  applies to the next attack, and Save prints the changed numbers in Output for me to put in `AttackConfig`.

What to judge, building by building:

1. **Ice Pick Post** (a front pad, between you and the block):
   - Does the lazy-tongs arm read as a spring arm shooting out, or as too mechanical?
   - The pick's bite, the chips and the crack.
   - The arm must never cut across your view of the block or the TAP! prompt.
2. **Heat Lamp** (the other front pad):
   - The head's swivel, its overshoot and settle, and how it glows hotter.
   - The cone of heat by day (its coloured rim should keep it visible on the snow), and at night (it shouldn't bloom
     into a white blob).
   - The melt spot dripping and steaming.
3. **Chisel Mill:**
   - Are three chisels flying end over end readable at a level-400 block's size?
   - The stab, the quiver, the pop out and the fall.
4. **Ice Drill:**
   - The plunge, the crack racing over the snow, and the eruption under the block's face.
   - The block's jolt upward is the biggest of all (0.22 studs): is it too much?
5. **Lava Pump:**
   - The heave on its lever (or the walking beam and nozzle at tiers 3-4).
   - The blob's arc and splat, and the drips cooling.
6. **Sun Mirror Tower:**
   - The mirror tilting to the sun under its sunbeam, the snap to the block, and the three pulses of the burn.
   - At night, the "sun" is the moon (the night look draws it as its sun), so the beam comes down from the moon. See
     whether that reads well.
7. **All eight together:**
   - They should never strike in step.
   - Tap at 10 a second through a Rhythm Streak to its Crescendo: the buildings should be a cozy hum under the taps,
     the notes and the chord (about 21-23 dB under them in the listening pack).
8. **Tier 5:**
   - The dark towers' pieces at tower scale in their accent colours.
   - The flash size where they land.
9. **As before:**
   - The soft attacks while the block waits for your final blow.
   - The pause during a reveal.
   - Reduced effects (the motion, flashes and marks; no particles).

Where I'm least sure:

- **The pick's lazy-tongs.** I chose it because nothing rigid reaches the block from the front pad without
  stretching. If it reads wrong, the other honest choice is throwing the pick on an arc, like the mill's chisels.
- **The drill's eruption** comes up under the block's face at 35 degrees. From some camera angles the block hides the
  bit: walk round it.
- **Tier 5's crowding.** With eight dark towers on the plot, a few tier-5 stills have a tower down one side of the
  picture. That is the stills' camera, not the attack.
- **The Upgrades caption** from the text-size audit (above), for a later polish pass.

### The sound you couldn't hear (2026-12-16)

You heard nothing from the attacks in Play. Measured with `tools/studio/attack_sound_probe.luau` (solo Play on the
maxed plot, all eight buildings at tier 1 and at tier 5, 8 s quiet, then 8 s tapping 9 a second; every play logged):

**Why it was silent.** The sounds were there, but far too quiet.
- Every attack sound was created and `:Play()`ed. Every one was loaded (`IsLoaded`, its real length) and Approved
  (`store-assets/audio/upload_manifest.json`). All were in the SFX group at volume 1 with the Sound effects setting at
  1, and reduced effects were off.
- They were 2D sounds (`Audio.Play`), so distance didn't matter: nothing was lost to roll-off.
- The levels were the problem. The config put the impacts 13-18 dB under the tap. On top of that:
  - the duck took 6 dB off for 0.15 s after each of your taps, which at 7+ taps a second is always;
  - the "soft" rule took 9 dB more while the block waits for your final blow (often, on a maxed plot at a normal level);
  - the cap (3 at once) and the repeat rules dropped up to two thirds of the strikes: at tier 5 the mill showed 39
    strikes and played 18 impacts, the drill 33 and 9, the mirror 26 and 6.
- Under your taps the impacts landed 18-33 dB below the tap and the whooshes 23-35 dB below: inaudible behind the
  pick, the notes and the music.

Before, each impact's level (Volume x group x PlaybackLoudness) against the tap's, quiet / while tapping:

| Building | Tier 1 | Tier 5 |
| --- | --- | --- |
| Ice Pick Post | -19.1 / -25.1 | -16.2 / -22.2 |
| Heat Lamp | -21.2 / -27.2 | -19.2 / -25.2 |
| Chisel Mill | -19.5 / -27.0 | -16.8 / -24.3 |
| Ice Drill | -18.9 / -24.9 | -16.4 / -22.3 |
| Wrecking Crane | -15.6 / -21.6 | -13.0 / -19.0 |
| Flamethrower Turret | -26.7 / -32.7 | -25.2 / -31.1 |
| Lava Pump | -15.3 / -21.3 | -12.6 / -18.6 |
| Sun Mirror Tower | -20.9 / -26.9 | -18.5 / -24.5 |

The tap's own note: -9.8.

**The fix** (`AttackConfig.Rules.Sound`, `AttackRules`, `BuildingAttacks`, `Audio.PlayAt`'s `RollOffMode`):
- **3D sound.** Each impact is a 3D sound at the strike point on the block. Its roll-off (Inverse, full level to 45
  studs, gone at 220; since the phone layer, full to 80 and gone at 260) keeps it at full level anywhere on your plot.
  Each whoosh is a 3D sound at its station (Inverse, full to 60 studs, gone at 260; now full to 90, gone at 300), so it
  still reaches your block from the back pads at 80 studs.
- **New levels.**
  - The impacts are raised 7-12 dB, each set by measurement.
  - The duck after your tap is 2 dB (was 6).
  - The soft rule is -5 (was -9) and the fence -19 (was -29).
  - A new Crescendo duck takes 9 dB off for 0.9 s after a Crescendo's chord (`SwingSounds.LastChordAt`), so the
    Crescendo is always on top.
- **Heavy against light.**
  - The heavy hits (drill, crane, lava, mirror) play lower (`HeavySpeed` 0.9) with the thump under them.
  - The mirror, which is tuned, plays an octave down (`HeavyTunedSpeed` 0.5: still a C).
  - The light tuned ones (lamp, mill) stay on their C at tier 5. Their fourth down had put the lamp's hum, at 230 Hz,
    under the mirror's.
- **The cap stays 3 at once.** A whoosh still never takes the last place, unless its building has had no whoosh for
  3 s (`LeadStarve`). Before that rule, the mirror's whoosh lost 7 times out of 7 at tier 5.
- **Other plots are unchanged:** 9 dB quieter, one at a time, now a 3D sound with a Linear roll-off that is gone by 60
  studs (`AttackRules.Audible`).
- **Studio only:** `StudioAttackSounds` (per cue: Played, Gate, Far).

**Proof by numbers.** These come from `python tools/attack_mix_render.py`. The probe logged every sound for 12 s on
the maxed plot (all eight at tier 5, 5 upgrades, block level 400, tapping 9 a second with the Ice Pick, three
Crescendos). The script then mixed those plays from the game's own oggs at their logged Volume, speed and 3D roll-off
from the camera. It is a render, not a speaker recording: a loopback would take in everything else the PC plays and
needs Studio in front. Listen: `store-assets/audio/review/building_attacks_mix.ogg`.

Each impact's loudest 50 ms against the tap impact's median, at the listener, while you tap (so with the 2 dB duck):

| Building | Kind | Tier 5 | Tier 1 | Centroid (tier 5) |
| --- | --- | --- | --- | --- |
| Ice Pick Post | light | -7.9 | -9.7 | 446 Hz |
| Heat Lamp | light | -8.8 | -9.7 | 307 Hz |
| Chisel Mill | light | -8.7 (later chisels -10.7) | -9.5 | 523 Hz |
| Flamethrower Turret | light | -8.1 (later hits -10.6) | -9.4 | 893 Hz |
| Ice Drill | heavy | -7.0 | -8.4 | 152 Hz, 94% under 250 Hz with the thump |
| Wrecking Crane | heavy | -7.2 | -8.6 | 157 Hz, 91% |
| Lava Pump | heavy | -7.0 | -8.8 | 246 Hz, 80% |
| Sun Mirror Tower | heavy | -6.8 | -7.6 | 211 Hz, 70% |

- The tier 1 crane didn't strike in the final 12 s take. Its -8.6 is from the take before, at the same level.
- **All eight together:** about 5 impacts a second, each building played (2-18 impacts) and each whoosh played (2-5)
  in the 12 s. The whooshes sit 10-16 dB under the tap (one, inside a Crescendo's duck, at -20).
- **The Crescendos:** each bloom, chord and tap stood 12.1, 13.2 and 18.8 dB over the attacks in the same 0.9 s.
- **The tap depends on the tool.** The pick's and hammer's impacts are the loudest (about -11.3 dBFS), the sword's and
  spear's about 1.5 dB quieter. With those, every building sits about 1.5 dB closer to the tap, still 5.5-8.5 dB
  under.
- **Measured by Roblox.** The probe's PlaybackLoudness comparison agrees within 2-3 dB.

**Still to listen to by ear:**
- `building_attacks_mix.ogg`.
- In Play, the maxed plot at normal level, where the soft rule (-5 dB) applies while the block waits for your tap.
- On a phone speaker: the heavy ones' low end sits mostly under 250 Hz, where a phone speaker is weakest, so they may sound thinner there than the light ones (done next: the phone layer).

### The phone layer (2026-12-16)

The four heavy buildings' impacts were mostly under 250 Hz, which a phone speaker barely plays. Each now has a crisp
top layer that plays with every impact it plays, at the same 3D spot and roll-off, speed 1 (the mirror's stays on C):

| Building | Layer | Asset (group, Approved) | 1-4 kHz | 3-6 kHz | over 6 kHz | Level (`PhoneDb`, from the impact) |
| --- | --- | --- | --- | --- | --- | --- |
| Wrecking Crane | `AttackPhoneCrane`: a metallic clank (inharmonic iron partials, a softer chain clank 45 ms later, a little ice crunch) | 140556785691656 | 99.9% | 0.7% | 0.0% | -0.5 |
| Ice Drill | `AttackPhoneDrill`: a gritty crunch (a dense burst of brittle ice grains and one hard tick) | 128724700018300 | 99.1% | 3.0% | 0.0% | +3.5 |
| Lava Pump | `AttackPhoneLava`: a hot hiss-splat (a wet splat of grains, a soft steam hiss 1.4-3 kHz) | 103144050653194 | 95.0% | 2.3% | 0.0% | +5 |
| Sun Mirror Tower | `AttackPhoneMirror`: a bright sizzle-zap (a zap falling C7 to C6 with G6 and E7, then a sparse sizzle) | 111727894626341 | 100.0% | 0.1% | 0.0% | -2 |

The layers are made by `tools/make_sfx.py` (`attack_phone_*`) in style A: struck resonances and tonal grains, low-passed
at 4.2 kHz, with nothing rasping at 3-6 kHz. The 3-6 kHz column overlaps 1-4 kHz.

To make room for the layer, the whole hit had to stay 6-10 dB under your tap:
- **The thump** is 2.5 dB quieter (`ThumpDb` -15, was -12.5). It is still under every heavy hit, for headphones and PCs.
- **The impacts** are 1-3.5 dB lower: drill -13 (was -10), crane -13 (was -10), lava -14.5 (was -11), mirror -9.5 (was
  -8.5).
- **The impacts' full-level radius** is now 80 studs (was 45), and the whooshes' 90 (was 60). In one take the camera was
  48-58 studs from its block and 75-95 from the back pads, which cost the heavy hits 1-2 dB.

**The numbers.** These come from `tools/attack_mix_render.py`, rendered from a Play's logged sounds: the maxed plot, all
eight attacking, 12 s of tapping 9 a second with the Ice Pick, three Crescendos. "Phone" cuts everything under 300 Hz
(an 8th-order high-pass) from both the building and the tap. Each value is the loudest 50 ms of the whole hit (impact,
thump and phone layer) against the tap impact's median, over the strikes outside a Crescendo's duck:

| Building | Tier 5, full | Tier 5, phone | Tier 1, full | Tier 1, phone | Tier 5, phone, before the layer |
| --- | --- | --- | --- | --- | --- |
| Ice Drill | -6.4 | -8.9 | -7.8 | -9.7 | -18.8 |
| Wrecking Crane | -6.8 | -9.9 | -7.9 | -10.4 | -15.5 |
| Lava Pump | -6.5 | -9.5 | -7.9 | -9.1 | -18.1 |
| Sun Mirror Tower | -7.1 | -8.4 | -8.2 | -9.2 | -15.5 |
| *(light)* Ice Pick Post | -7.8 | -7.2 | -9.8 | -8.9 | (no layer) |
| *(light)* Chisel Mill | -8.6 (first chisel) | -7.9 | -9.6 | -8.7 | (no layer) |
| *(light)* Flamethrower Turret | -8.0 (first hit) | -8.1 | -9.5 | -8.8 | (no layer) |
| *(light)* Heat Lamp | -8.8 | -12.7 | -9.8 | -13.5 | (no layer) |

- **Every heavy building is within about 10 dB of the tap on a phone:** 8.4-9.9 dB under at tier 5 and 9.1-10.4 at
  tier 1, where they had been 15.5-18.8 under.
- **At full range** the whole hit stays 6.4-8.2 dB under the tap.
- **All eight together:** about 5 impacts a second, and each Crescendo stood 13.5-15.5 dB over the attacks.
- **The tap depends on the tool.** Against the pick, the loudest phone tap, these are the worst case: a hammer's or
  axe's tap is mostly low end, so on a phone the buildings sit a few dB closer to it. Against a sword's or spear's tap
  the full-range hit sits about 1-1.5 dB closer, about 5 dB under.
- **Not asked, but noticed:** the Heat Lamp's warm hum (light, a C4-G4 swell) reads 12.7-13.5 dB under the tap on a
  phone, the quietest of the eight there.

**Listen:**
- `store-assets/audio/review/building_attacks_mix.ogg` is as heard.
- `store-assets/audio/review/building_attacks_mix_phone.ogg` is the same take through the phone filter, at the same gain.

## Progress

| Step | State |
| --- | --- |
| 0. Before: what the buildings did, measured in Play | Done (below) |
| 1. Each building's attack, every tier | Built (`AttackConfig`, `AttackRules`, `BuildingAttacks`), checked in Play at tiers 1, 3 and 5 |
| 2. On the block: marks, jolts, never over your own hit | Built, checked in Play |
| 3. Timing: client-side, own rhythms, speed with copies, faded, soft, reveal pause | Built, checked in Play |
| 4. Sound: 8 hits + a thump, style A, uploaded | Uploaded as the group, all 9 Approved |
| 5. Performance and settings | Within budget: about +0.3 ms script a frame, render and frame times within noise (Performance) |
| 6. Debug "Building attacks: show all" | Built |
| 7. Checks | Specs pass; Play checks and the 2-player check pass; perf done; text-size audit and still pictures: see Checks |
| Redo 1. Diagnosis | Done (233e75b, above) |
| Redo 2. Pilot: the crane and the turret, tiers 1-5, the Lab's tuning group | Built; superseded in part by pilot 2 |
| Redo 2b. Pilot 2: the crane's long boom and pendulum, the turret's cartoon fire, the stills | Approved (2026-12-15) |
| Redo 3, step 0. The pilot's frame cost; the Scrappy and Workshop cranes within budget; the crane's icons | Done ("Rollout", step 0) |
| Redo 3, step 1. The other six buildings' attacks | Done (99bf98f) |
| Redo 3, step 2. Sound: each building's whoosh and impact, the hum | Done (0539b51); the 7 new sounds approved |
| Redo 3, step 3. Budget (0.5 ms on phones), a second player's view | Done (bfba55c): within budget after trimming particles |
| Redo 3, step 4. Stills of all eight (STILLS_ALL.png), specs, text-size audit, docs | Done (33f8255 and the stills' commit): all 120 stills, every spec passes, one pre-existing audit caption noted |
| Sound fix: the attacks were inaudible in Play | Done: 3D sounds at the block, new levels, heavy lower, the Crescendo duck ("The sound you couldn't hear") |

Commits on the branch (all pushed): d22b2d7 step 1 (every building reaches the block and hits it), bc0118b step 2
(soft beams, a lava jet, still pictures), 3dac23d step 3 (a cheaper frame, the real textures, the perf tool), 8ad6115
step 4 (within the frame budget on phones), then the docs and this report. The redo: 233e75b (the diagnosis),
5d101ef (the pilot), 9e4ff06 and b669035 (pilot 2: the crane's long boom, its pendulum), then pilot 2's fire, the
stills and this report. The rollout: 598a3af (step 0), 99bf98f (step 1, the six machines), 0539b51 (step 2, the
sound), bfba55c (step 3, the budget), 33f8255 (step 4: the specs, the text-size audit, the docs), then step 4's
stills.

## 0. Before

Measured in Play on the developer's Studio save (all eight buildings at 100 copies, block level 400, 6 s):

- **Nothing reached the block.** Each station only flared its aura and burst its own hit particles at its own `Hit`
  attachment, on a client timer unrelated to the server's damage tick (1.6 s between hits with one copy, down to 0.6 s
  with many).
- **The hit bursts were starved by a global cap** of 8 a second across the plot: in 6 s the Ice Pick Post burst 10
  times, the Sun Mirror Tower 10, the Lava Pump 9, the Wrecking Crane 8, the Heat Lamp 5, the Ice Drill 5, and the
  Chisel Mill and Flamethrower Turret **0** (always last in the loop).
- Each station had 20 particle emitters (ambient + hit).
- **The block** only shuddered 0.08 studs when its HP dropped, with an occasional quiet `BuildingChip` sound from your
  own plot. At block level 400 a building's damage is below the HP's float precision, so the HP never changed and the
  block never shuddered at all.
- No sound per building, nothing from other plots.

Kept as it was: the auras (they still flare on every attack, now when the attack sets off), the tier looks and
upgrade parts, the evolution and dark-tower moments, fading (a faded station keeps its half-strength glow), the dark
towers' storm, lightning, shards and corona, the Masterwork plates and gold, the far versions, the fence ring.

## Choices made (no questions asked)

- **The attacks follow the server through one attribute.** The server's building tick already decides the damage; it
  now also publishes the plot's Block attribute `BuildingsOn` (true while the buildings are dealing damage). The
  client plays each building's attacks on its own rhythm while it is on. No new remote, nothing per hit on the
  network, nothing the client can change.
- **The station's own part flies** at tiers 1-4 (the pick, the chisels, the drill bit, the ball): the real mesh is
  copied and the original hidden while it's away (`LocalTransparencyModifier`, put back after), so the station looks
  right at rest and its part reaches the block. The lamp, turret gun and mirror turn towards the block (at most 24
  degrees) instead of flying. Dark towers (merged meshes) and stand-ins get built pieces in the accent colour: an
  obsidian spike, spiked chisels, a spiked iron ball on a glowing chain, a dark bit.
- **Which face:** the one the camera sees best among those the building can reach, never the face you stand and tap
  at if another can be reached, so attacks never land under your own hit's squash and chips.
- **Old behaviour kept as a switch:** the Studio-only Workspace attribute `StudioNoBuildingAttacks` (debug "Building
  attacks: off (the old hit bursts at the station only, to compare)") turns every attack off and brings back the old hit timer and shudder, for A/B
  checks.
- **Sounds tuned or unpitched:** the lamp, the mill and the mirror are tuned in C major and only ever play at C or a
  fourth down (G, still in C major); the others are unpitched and play slightly lower at higher tiers.
- **Ice chip and flame textures:** two new particle textures (`ice_chip.png`, `flame.png`, made by
  `tools/make_particle_textures.py`), uploaded as the group, and a soft beam texture (`beam_glow.png`) for the lamp's
  glow, the flame jet and the sunbeam (a hard-edged Beam looked like a plank).
- **No preload fallback for the new textures.** `ContentProvider:PreloadAsync` answered Failure for the three new
  pictures in Studio long after they drew fine on screen (checked with ImageLabels; Open Cloud shows all three Active
  and Approved), so the attacks use their ids directly; only a texture without an id falls back to an older one.
- **Particles not trimmed.** Pricing the attacks' particles on their own (full against none, the busy scene): +0.05 ms
  render CPU, +0.03 ms script, +17 draw calls. The cost is the motion (every frame's moves), which the brief says never
  to trim; the particles were left as designed.
- **A quiet plot costs nothing.** Records are kept by plot; a plot whose block isn't dealing building damage (or is
  hidden by a reveal, or beyond 70 studs for another player's) is skipped in one check, and another player's quiet
  plot is looked at again only every 0.2 s.

## 1. Each building's attack, per tier

Tiers 1-4 throw or turn the station's own working part (a copy: the original is hidden while it's away), sized x1,
x1.15, x1.3, x1.5. Tier 5, the dark tower (its parts merged into a few meshes), builds its pieces at tower scale (x2.4)
in its accent colour. With the 5th upgrade, three buildings take their signature at tiers 1-4.

| Building | Tier 1 Scrappy | Tier 2 Workshop | Tier 3 Frost-tech | Tier 4 Enchanted | Tier 5 dark tower |
| --- | --- | --- | --- | --- | --- |
| Ice Pick Post (Peck, every 2.2 → 0.9 s, 2 pecks, a chip) | Its pick flies out on a rope and pecks twice, ice chips | Its brass arm and pick on a brass rod | Two crystal picks taking turns, on a glowing cyan line; sparks with the chips | Two twin picks taking turns, brighter, glowing | An obsidian spike (iron shaft, glowing icy-cyan collar) on a glowing cyan line |
| Heat Lamp (Glow, 2.4 → 1.2 s, a melt spot) | The lantern turns to the block and pulses; a warm orange glow spot grows, steam wisps and drips | The lamp head, warmer | The frost-tech head, a cold blue glow | The lens, amber-gold | A violet glow from the Void Lantern. Signature (5th upgrade): a white-hot sun |
| Chisel Mill (Chisel, 2.8 → 1.3 s, 3 chisels in sequence, chips) | Its chisels fly out on a rope and hammer the side, stepping along it | On a brass rod | Glowing blue line, sparks | With their runes, brighter | Three spiked chisels on a toxic-green line |
| Ice Drill (Drill, 3.2 → 1.6 s, 3 grinds, a bore hole) | The bit burrows under the snow (a mound running to the block), rises into the underside and grinds, ice dust out the side | Steel bit with its glow | Two bits taking turns, blue sparks | The bit with its collar and ring | A dark bit (iron shaft, deep-blue ring, stone tip) |
| Wrecking Crane (Swing, 4.8 → 2.6 s, 1 slam, a crater, jolts) | The ball winds back, swings out on its rope and slams in; big chips and a snow puff | On a grey chain | On a glowing cyan chain | A pale-gold glow, on a silver chain | A spiked iron ball with an electric-yellow band, on a glowing yellow chain |
| Flamethrower Turret (Stream, 3.0 → 1.6 s, 3 bursts, a scorch) | The barrel turns to the block and blasts a short orange stream: fire, steam | The gun | The cannon, blue flame | The horn, violet flame. Signature: white-purple plasma | Crimson dark fire |
| Lava Pump (Arc, 3.6 → 2.0 s, 7 blobs, a glowing burn, jolts) | A jet of glowing lava arcs out of the ground onto the block, splashing drops and hissing steam | Hotter orange | Hotter | Brightest | Molten orange at tower scale |
| Sun Mirror Tower (Beam, 3.0 → 2.0 s, 3 burns, a sear, jolts) | The shield-mirror tilts; a warm beam focuses on one burning spot, sparks and a heat shimmer | The mirror on its fork | A cold blue-white beam | Golden, with its ring. Signature: the rainbow beam | A gold-and-orange beam with a purple dark-energy rim |

The intervals are with 1 copy → with 100 copies (a log scale between); the animation runs up to 1.6 times faster as
the interval shortens. Every attack is a little early or late (15% of its interval), so the plot never strikes in step.

## 2-3. On the block, and when

- Each hit lands on a face the camera sees, never the face you tap at if another can be reached, with a short flash, a
  burst (at most 14 a second on your block) and a small mark that fades in 2.5-3.5 s (at most 8 at once; 4 with
  reduced effects; the oldest goes first). No damage numbers.
- The crane, the lava and the beam jolt the block (0.3, 0.18, 0.12 studs over 0.22 s), never within 0.3 s of your own
  tap, never on a soft, faded or other player's attack. Your own squash, glint, chips and numbers are untouched.
- Faded stations: 60% the size, 7 dB quieter, 1.4 times slower, no jolt. The fence ring: a post now and then pecks
  lightly (2.6 → 1.6 s, -29 dB).
- While the block waits for your final blow: soft (70% size, 9 dB quieter, 1.7 times slower), low on the block (under
  45% of its height), no flash or jolt, so the TAP! prompt above it is never covered.
- During a reveal, while your next block is hidden, the attacks pause; in-flight ones hurry home (3 times faster). They
  start again 0.4-1 s after the block fades in, each building at its own moment.

## 4. Sounds

The levels below are the first version's. For today's levels (raised, 3D, heavy lower), see "The sound you couldn't hear".

All original, made by `tools/make_sfx.py` (`attack_*`), style A, uploaded as group 921449746, all **Approved**:

| Sound | Asset id | What it is | Level (a tap is -4) |
| --- | --- | --- | --- |
| AttackIcePickPost | 138995191406403 | A small woody tock and a tiny crunch | -22 (2nd peck -25) |
| AttackHeatLamp | 112776948172991 | A warm C-G swell, a few crackles, a drip (tuned) | -21 |
| AttackChiselMill | 74599451924978 | A C-major tink and a woody tock per chisel (tuned) | -22 (later chisels -25) |
| AttackIceDrill | 131089554274331 | A soft grainy "brrr" over a low rumble | -21 |
| AttackWreckingCrane | 70635603943027 | A big round thunk and a muffled crunch | -17, with the thump |
| AttackFlamethrowerTurret | 137566356320036 | A soft whoomph and warm crackles | -21 |
| AttackLavaPump | 73213247851441 | A deep bloop, a splatter and a soft hiss | -19, with the thump |
| AttackSunMirrorTower | 108068396229387 | A soft glassy C-major "shing" with tiny bells (tuned) | -20, with the thump |
| AttackThump | 107376522762687 | The soft low thump under the heavy hits | -18 |

- Tuned sounds play only at C or a fourth down (G), so they stay in the Rhythm Streak's C major; the others are
  unpitched and play a little deeper at higher tiers.
- At most 3 at once from your plot, none from the same building within 0.12 s, 6 dB quieter just after your own tap.
- Other plots: 9 dB quieter, one at a time, fading from 20 studs to nothing at 60.

Particle textures (uploaded as the group): IceChip 113684821129842, Flame 109130097942348, BeamGlow 128906878858731.

## 5. Performance

**Method.** `tools/studio/attacks_perf.luau` (new) is `juice_perf.luau`'s method with the attacks as the switched
piece. One session, ABBA, 6 s phases: the attacks off (`StudioNoBuildingAttacks`: the old station-only bursts) and on,
idle and tapping 10 a second (TapInput's `VideoTap`: the juice and the Rhythm Streak as in play). It reports the median
frame's render CPU and GPU, the frame time, draw calls and triangles (SceneAnalysisService), and the attacks' own
script time a frame (`StudioAttacksMs`) by part.

**Scene.** The busy-plot test: your plot with all eight buildings as Masterwork dark towers (debug "show all", tier 5,
5 upgrades), seven maxed dummy plots, night, block level 400, every window closed, the Device Simulator at "Phone
844x390" and "Phone 667x375" (Fit to Window, `StudioScreenSize` set for the touch layout). Two camera views: the Play
camera, and busy_server_perf's plot_tapping view ("Behind"). Runs where Studio fell behind another window (15 fps:
frames over 30 ms) are left out.

**Result: within the 0.5 ms budget.** Tapping 10 a second, attacks on minus off (each line one ABBA run):

| Phone | View | Script (attacks) | Render CPU | Render GPU | Frame time | Draw calls | Triangles |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 844x390 | Play | +0.28 | +0.10 | 0 | +0.09 | +20 | +1.3% |
| 844x390 | Behind | +0.28 | -0.05 | 0 | -0.11 | +27 | +2.1% |
| 844x390 | Play | +0.28 | -0.10 | -0.05 | -0.25 | +26 | +1.2% |
| 667x375 | Play | +0.29 | -0.20 | 0 | +0.02 | +31 | +1.2% |
| 667x375 | Behind | +0.28 | -0.25 | 0 | -0.69 | +33 | +2.0% |

- The attacks' script time is 0.30-0.32 ms a frame on, 0.02-0.03 off (the bookkeeping that runs either way). By part
  (ms a frame): moving the parts 0.08-0.10, flashes 0.02, marks 0.015, each attack kind 0.007-0.025, launches 0.01.
- Render CPU, GPU and frame time differ by less than the noise (±0.3 ms between identical phases).
- Before this step's trims the same test gave 0.43 ms of script a frame (step 3: 0.17 ms of it was idle bookkeeping,
  now 0.02-0.03).
- `busy_server_perf.luau` (idle, no tapping; 667x375, four ABBA runs): plot_tapping +9.5 draw calls (+2.1%),
  +1.6% triangles, render CPU within noise once its first, warm-up run is left out (off 16.6 against on 16.5 ms);
  plots_across +0.7% triangles, render CPU +0.6 ms over three runs (one more was disturbed), but its own "off" runs
  differ by 87 draw calls, and **the dummy plots don't run attacks** (they never set `BuildingsOn`), so nothing of
  the attacks was on screen there: that difference is noise.

## 6. Debug

Group "Building attacks" in F2 (Studio only):
- **"Building attacks: show all (all eight buildings at a tier, none faded)"**: Tier 1-5 (1, 10, 25, 50, 100 owned;
  5 = the dark towers), Upgrades 0-5 (5 = the signatures; with tier 5, Masterwork), block level (400 by default, so the
  block lasts), Unfaded On/Off.
- **"Building attacks: off"**: the old behaviour, for comparing.

Studio switches (Workspace attributes; none saved): `StudioNoBuildingAttacks`, `StudioAttacksCost` (publishes
`StudioAttacksMs` and `StudioAttacksParts`), `StudioAttackHold` ("All" or a building id, on the client: each attack
freezes at its first strike, for still pictures), and `StudioAttackStrikes` (published in Studio: strikes shown per
building).

## 7. Checks

- **Specs:** `python tools/run_specs.py`: every spec passes, `tests/BuildingAttacks.spec.luau` included (every
  building and tier has an attack, a look, a sound that exists in AudioConfig, its caps; the rules: intervals, speed
  cap, faces, soft, faded, fence, other plots' modes, sound levels and caps, tuned speeds stay in C major).
- **Play (solo), at tiers 1, 3 and 5:** all eight strike; every piece reaches the block's surface; the marks fade and
  stay within the cap; soft attacks while the block waits for the final blow; the pause during a reveal and the restart
  when the next block fades in; faded stations smaller and slower; no errors in Output. After the step 4
  restructure, `StudioAttackStrikes` counted strikes for all eight again.
- **Reduced effects:** the motion, flashes and marks stay; no particles. An A/B with the attacks on in both (reduced
  against full) showed 17 fewer draw calls and the same script time: the bursts gone, the motion kept.
- **Another player's plot (a 2-player test, 2026-12-15):** Player2 with all eight buildings at tier 3, Player1 with
  none. With Player1's camera 21 studs from Player2's block, all eight attacked in 10 s (3 crane swings to 18 chisel
  strikes) with no marks and no particle emitters at all (the motion and flashes only). At 115 studs: none. No errors
  on the server or either client.
- **Text-size audit and still pictures:** see "Still to do". Studio couldn't be brought to the front for part of this
  run (another game's window was in front), and both need it.

## What to look at in Studio

1. **Every attack at each tier.** Play, F2, "Building attacks: show all" with Tier 1, then 2, 3, 4 and 5 (Upgrades 5
   shows the signatures: the Heat Lamp's white-hot sun, the Flamethrower's white-purple plasma, the Sun Mirror's
   rainbow beam; at tier 5 the Masterwork towers). Press PLOT and watch from where you tap, then walk round the block.
   To study one attack frame by frame, set the client's Workspace attribute `StudioAttackHold` to "All" or a building
   id (each attack freezes at its first strike); remove it after.
2. **The sound mix (the most important).** Tap at your usual pace and at 10 a second through a Rhythm Streak to its
   Crescendo, and rescue a creature: the buildings should be a cozy hum under the taps, the notes and the chord,
   never on top. The levels are in `AttackConfig.Buildings[...].Db` (the tap is -4); the caps in `AttackConfig.Rules.Sound`.
3. **The beams by day and by night** (F2 "pink dusk / day / night"): the lamp's glow, the flame jet and the sunbeam
   use the new soft BeamGlow texture; check they read on snow by day and don't bloom to white blobs at night.
4. **The dark towers' flash size.** At tier 5 the flash where an attack lands is 2.4 times the tier-1 one; if it
   reads too big, `AttackConfig.Rules.Flash.Size` (or scale it by half the tier growth in `BuildingAttacks`' `strike`).
5. **The front pads' ropes and chains.** The Ice Pick Post and Heat Lamp stand on the front pads, between the camera
   and the block: check their rope or chain never cuts across your view of the block or the TAP! prompt.
6. **The final blow.** Let the buildings bring a block to its last sliver (a low block level, or wait): the attacks
   go soft and low, and must never hide the TAP! prompt.
7. **A reveal.** Rescue something rare (F2 "Force the next block's creature"): the attacks stop while the next block
   is hidden and start again, one by one, when it fades in.
8. **Reduced effects** (Settings): the motion, flash and marks stay; no chips, steam, fire or sparks.
9. **Before and after:** F2 "Building attacks: off" brings back the old station-only bursts; switch it off again.

## Still to do

_From the first version, kept for the record: the rollout has since done all of it (the stills, the text-size audit,
another player's view and the frame cost: "Rollout", steps 3 and 4)._

- **Still pictures** (`python tools/attack_shots.py`, new: tiers 1, 3 and 5, every attack frozen at its strike by day
  and by night, close-ups at tiers 1 and 5, a sheet `store-assets/visual-review/building-attacks/BUILDING_ATTACKS.png`)
  need Studio in front on the Device Simulator's hd_1080; see below whether they were taken.
- **Text-size audit** (`python tools/text_size_audit.py`): the attacks add no UI; see below whether it ran.
