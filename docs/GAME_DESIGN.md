# Rescue Pets From the Ice: Game Design Doc

Nov 21, 2026 · @Josh Lee

## Overview

Rescue Pets From the Ice is a Roblox clicker. A giant block of ice in your plot holds a frozen creature: you tap to crack the ice, collect the crystals that fly off, and free the creature, which becomes your pet.

**The goal is breaking ice and rescuing as many creatures as possible.** Crystals are the means, not the goal: they buy the tools and machines that break the ice faster, and every pet you rescue makes you break faster still.

|  |  |
| --- | --- |
| Genre | Simulator / clicker with idle income |
| Audience | Ages 8–14, phone first |
| Session | 10–20 minutes, with offline earnings to bring players back |
| References | Cookie Clicker (producers, prestige), Roblox clicker simulators (pets, rebirths) |
| Title | Rescue Pets From the Ice (all names and art are our own) |

**The hook: you can see what's inside.** The creature's blurry silhouette gets clearer as the ice cracks, and rare creatures glow through the ice from the moment the block arrives. Every block is a small mystery, and a glowing one is worth sticking around for.

Three pillars decide every feature:

- **Every tap feels good.** Ice chips fly, cracks spread, crystals spray out and a crunch plays on every hit.
- **Something is always about to happen.** The next crack stage, the next rescue, the next building is always seconds or minutes away.
- **Show off.** Your ice block and buildings fill your plot and your pets follow you around, where every player can see them.

## What it could look like

The concept renders in this doc show the intended look: chunky voxel shapes, bright snow, see-through ice with a creature silhouette and a rarity glow, and a bold cartoon UI. They're built from simple 3D blocks to show layout, scale and mood, not final art.

**Gameplay view.** A player at level 24 in Ancient Ice taps a block with a Legendary creature inside (amber glow, 68% cracked). Buildings ring the ice, three pets follow the player (a player with rebirths and a slot pass), and the HUD shows crystals per second, the layer, a Comet Power timer and the Shatter Now offer.

[Concept image in the Claude doc: Gameplay view: a player taps a glowing block of Ancient Ice with a Legendary creature inside, surrounded by buildings, pets and the HUD\]

## Core loop

Break the ice, rescue the creature, break the next one faster. Every hit drops crystals, crystals build machines and tools that crack the ice faster, and every block ends in a rescue whose pet makes every hit after it stronger, so the next block breaks sooner (and faster breaking drops more crystals too).

```
Core loop (diagram in the Claude doc):
Tap the ice -> Crystals fly off (1 per damage) -> Build machines (and upgrades) -> Cracks faster (damage grows)
Cracks faster -> HP reaches zero -> Creature freed (a pet + a new block) -> pet bonus multiplies every hit (breaking) -> Tap the ice
Crystals -> at the rebirth cost -> Rebirth (+5% crystals per Frost Core) -> restart stronger -> Tap the ice
```

The short loop (tap, crystals, buildings) runs every few seconds; a rescue lands every 1–3 minutes, slower the deeper the run goes; the first rebirth comes after about 10 minutes (level 19) and restarts the run with a permanent bonus, and every run after it goes deeper and lasts longer (about 19, 27 and 34 minutes, later runs about 20–45).

## Glacier depth: how players progress

Every block a player breaks takes them one level deeper into the glacier, and every 10 levels they reach a new ice layer with older ice, a new look and rarer creatures. Depth is the main goal: the next layer is always within reach, and it's always visibly better.

The player never leaves their plot. When a new layer starts, the ground shakes, the camera dips, a banner reads "Layer 2: Blue Ice", and the next block slides in made of the new ice.

| Layer | Block levels | Ice look | Common | Uncommon | Rare | Epic | Legendary | Mythic |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1. Fresh Snow | 1–10 | Packed white snow, soft edges | 75% | 25% | – | – | – | – |
| 2. Blue Ice | 11–20 | Clear pale blue | 75.2% | 20% | 4.8% | – | – | – |
| 3. Ancient Ice | 21–30 | Deep blue with trapped bubbles | 71.25% | 20% | 8% | 0.75% | – | – |
| 4. Crystal Ice | 31–40 | Faceted, sparkling | 70.73% | 20% | 8% | 1.25% | 0.02% | – |
| 5. Primordial Ice | 41–50 | Dark teal with glowing veins | 69.946% | 20% | 8% | 2% | 0.05% | 0.004% |
| 6. Frozen Core | 51–60 (opened at rebirth 3) | Black ice lit from inside | 69.392% | 20% | 8% | 2.5% | 0.1% | 0.008% |

[Concept image in the Claude doc: The five ice layers: Fresh Snow, Blue Ice, Ancient Ice, Crystal Ice and Primordial Ice\]

- **Layer 5 is the floor** until rebirths open deeper layers. Blocks past level 50 stay Primordial Ice, with HP still rising.
- **Each layer adds its own creatures** to the pool (see Creature roster), so a full Creature Book means going deep.
- **Each creature is rarer the higher its tier.** A rarity's percent is split evenly among its creatures in the layer, so the rarer tiers, which have fewer creatures, get much smaller percents: on every layer, for a player without luck, each creature of a tier is at least 3 times rarer than each creature of the tier below. Per creature, from Blue Ice down: an Uncommon 1 in 20, a Rare 1 in 62.5, an Epic 1 in 400 (Ancient and Crystal Ice) to 1 in 200 (Frozen Core), a Legendary 1 in 5,000 (Crystal Ice) to 1 in 2,000, a Mythic 1 in 50,000 (Primordial Ice) to 1 in 25,000; a deeper layer is always at least as good. With 4 Commons, 4 Uncommons and 5 Rares on a layer, the 3x rule allows a Rare at best about 1 in 55. The tables, the options weighed and the simulation: `docs/ODDS_PROPOSAL.md` and `docs/economy_sim_2026-12-16_rarer_tiers.txt` (table A, with the pity and the Epic bonus).
- **The pity: an Epic or better within 50 rescues from Ancient Ice.** Only rescues from Ancient Ice (level 21) down count, the first layer with Epics: blocks above it don't add to the count, so a rebirth back to level 1 leaves it where it was. Every counted rescue without an Epic or better adds one, from any kind of block; any Epic or better resets it, on any layer and from any block, Mythic Blocks' and Present Blocks' included; it is kept through rebirths. Once 49 have been counted, the next block from the ice (it is in Ancient Ice or deeper, or it wouldn't count) rolls as usual, with luck, and a lower result is raised to Epic. The pity's block goes before a waiting Mythic Block (which comes on the next block) and is never wrapped as a Present Block, so the promise is always kept. The Luck window's RARITIES tab shows it under the rarities as "EPIC OR BETTER" over "within N rescues from Ancient Ice" (N counts the block in progress when it counts; "this block!" on the pity's own block), every luck boost's odds panel says how it counts ("Pity: an Epic or better within 50 rescues from Ancient Ice (only blocks from level 21 count; the 50th is raised to Epic if it rolls lower), and your first one within 6."), and a raised block's reveal says "Guaranteed!" with no "1 in X" (its roulette spins through Epic-or-better creatures without odds); a Legendary or Mythic rolled by itself on the pity's block keeps its real "1 in X". In the simulation (10 hours, three players) it raises about 1.3 blocks an hour, and no player goes more than 49 counted rescues without an Epic or better.
- **The guaranteed first Epic:** within 6 rescues of first reaching Ancient Ice (level 21), in whichever run that happens, until the player has an Epic or better: the pity's limit is 6 instead of 50 while the Creature Book has no Epic or better (holiday ones count), so the 6th block from level 21 (level 26 if every block is rescued in turn) is an Epic or better at the latest. The first rebirth (level 19) comes before Ancient Ice, so it usually lands in run 2. It is the pity's block, so it rolls with luck, its reveal says "Guaranteed!" with no "1 in X" (unless it rolled a Legendary or Mythic by itself), its variant and title roll as on any block, and it resets the count; the Luck window shows "within N rescues from Ancient Ice" with N counted from 6. Nothing but a rescue adds an Epic or better to the book (the advent calendar's pet is a Rare), so the limit only changes when a rescue resets the count and a shown N stays true. In the simulation the first Epic comes at about 26 minutes, in run 2 (normal player, 4 taps a second; 17 at 10 taps a second, 22 with Auto Pick). Epic's breaking bonus is +100%, so it is a big jump in run 2.
- **Luck** (see Luck) and the Mythic Block product raise these odds; the server always rolls from the current layer's table.
- **First run's guaranteed Rare:** before the first rebirth, a player who hasn't rescued a Rare or better gets one by their 12th rescue (Rares first appear at level 11, so it lands on rescue 11 or 12). It keeps a bad streak from stretching the first run, which has 18 rescues before its rebirth level (19). Its reveal says "Guaranteed!" instead of a "1 in X" (see "The rescue reveal: the roulette").
- Odds are starting values for the economy simulation; the shop's info button shows the live table.

## Luck

Luck raises the chance of rarer creatures and of variants. It is a multiplier L: x1 with no luck, 1 + the sum of every luck bonus the player has, capped at x10. **Variants get the full L** (see Variants). **Rarities get its square root, √L** (x2 luck = x1.41 rarity, x4 = x2, the x10 cap = x3.16), so luck speeds up the hunt for variants far more than it speeds up a run's progress: with Lucky Ice a player reaches the 70s at most about one run earlier than without (`docs/economy_sim_2026-12-04_variants_luck.txt`). On a normal block the chance of every rarity from Rare up is multiplied by √L, and the extra is taken from Common (then from Uncommon if Common runs out), so the odds always add up to 100%; at very high luck, once Common and Uncommon are gone, the rare rarities share 100% in their own proportions. Each rarity's share is then split evenly among its creatures in the layer, as without luck. Fresh Snow has no Rare, so luck does nothing there.

| Luck source | Luck |
| --- | --- |
| Lucky Ice (pass, 349 Robux) | +100%, forever |
| Luck Potion (49 Robux, and three advent doors) | +100% for 15 minutes of play (another one adds 15 minutes) |
| Server Luck (99 Robux) | +100% for everyone in the server for 15 minutes (another one adds 15 minutes) |
| Each rebirth rank | +5% (rank 10: +50%) |
| Creature Book, Golden page | +10% |

- **What luck doesn't change:** a Mythic Block's and Mythic Block x3's odds (a paid random item with fixed, published odds), a Present Block's roll, and the first run's guaranteed Rare. The pity's block rolls with luck like any block (the pity only raises a lower result to Epic).
- **The server owns luck:** it works out each player's luck and applies it when it rolls a block; the client only shows it.
- **The Luck Potion's time** counts down only while the player is in the game and is saved, so a potion bought before leaving is still there next time. Buying more adds time; it never stacks to x3.
- **Server Luck** works like Server Frost Rush: the buyer's name is announced, another one adds 15 minutes, and it isn't saved (it ends with the server).
- **Showing it:** a clover readout on the HUD ("Luck x2.5") opens the Luck panel: where the luck comes from (pictures and numbers) and this layer's odds without and with the player's luck, live with every source, in three tabs: RARITIES (√L), VARIANTS and TITLES (full L), every row a percentage (or "1 in X" when tiny) under Roblox's note "Probabilities are rounded; total of displayed individual probabilities may not equal 100%." (the rows add up to 100% before rounding); the RARITIES tab ends with the pity's line, "EPIC OR BETTER" over "within N rescues from Ancient Ice" (see "Glacier depth"); then the Luck Potion and Server Luck, each with its honest label, an ODDS button (a dice and "ODDS": the odds panel, below) and its price. The potion's and Server Luck's time left show as chips under the block bar. The shop has a Luck section: Lucky Ice, the Luck Potion and Server Luck.
- **Luck boosts are paid random items.** Roblox's policy lists "probability modifier items: luck boosts", so Lucky Ice, the Luck Potion and Server Luck follow its rules:
  - **Honest labels:** never just "x2 luck", since the rarities get only √L. Each says what it really does: "x2 variant & title luck, x1.41 rarity luck" (the shop's badge: "x2 VARIANTS & TITLES / x1.41 RARITIES").
  - **Before purchase:** every luck boost's card (the shop's Luck section, the Luck panel's buy items) keeps its short honest effect line and has an ODDS button beside its buy button (a small dice and "ODDS"). It opens the odds panel, one tap from buying: this layer's rarity, variant and title odds now and with the item, for this player's luck (a boost they already have adds time, not luck, and says so), with the rounding note; it scrolls (the D-pad walks its rows) and closes with X, a tap beside it, or B. The odds aren't shown until it's pressed. The Mythic Blocks' INFO opens the same panel with their fixed odds, so every odds table looks and works alike.
  - **While active:** the Luck panel's odds are the true odds with every source, updating live.
  - **Where paid random items are restricted** (PolicyService, per player): all three and their gift twins are hidden in the shop and the Luck panel and refused by the server before any prompt, as gifts (to or from such a player) and as receipts, like the Mythic Blocks. A Lucky Ice owner there keeps the pass, but its luck doesn't apply, nor does Server Luck bought by someone else; the panel says so. Free luck stays: ranks, the Golden page, and every Luck Potion they have (advent, daily calendar, invites: one can't be bought there).

## The ice block

Each block has HP, a creature frozen inside, and five crack stages. When its HP reaches zero the ice shatters, the creature is freed, and a new block slides in.

**Size and HP.** The block stands two to three times taller than an avatar in the middle of your plot. Each rescue raises the block level by one, and the next block has more HP:

```latex
\text{BlockHP}(L) = 100 \times 1.5^{\,L-1}
```

up to level 40. **Past level 40, each block has 1.22 times the HP of the one before** (instead of 1.5): late in the game a player's damage grows ever more slowly (Frost Cores multiply crystals, not damage), so with 1.5 all the way down, players who kept rebirthing stopped at about level 50 and never saw the Frozen Core. With it, the simulated player (4 taps a second) reaches the Frozen Core (level 51) in run 4 or 5 and passes level 60 in run 6; the first run is unchanged.

These are starting values. The economy simulation tunes them so a rescue comes every 1–3 minutes at the intended pace.

**Nobody stands inside the ice.** An invisible ring 1.5 studs out from every face of the block (on the mound, so it never blocks the footpath or the pads) stops players walking into it, so every strike of a tool lands on the block's surface. It only stops characters: shatter pieces, crystals and chunks fly straight through it. Where a tap can come from is the reach's (below).

**The look.** A rounded, bevelled block in the buildings' toy style: frosty white edges and glints, colour deepening from the top down, a clearer middle with trapped bubbles and frost streaks, a snow cap with icicles, small crystals and snow round the base, a slow shimmer sweeping across the faces and a little frost mist at its foot. Each layer has its own version (Fresh Snow packed white snow with drifts, Blue Ice clear pale blue, Ancient Ice deep blue full of bubbles, Crystal Ice clear cyan with faceted crystal clusters and sparkles, Primordial Ice dark teal with glowing veins, the Frozen Core black ice lit from inside with orange veins), and three shape variants (snow cap, icicles, base crystals) are picked at random per block. A Mythic Block bought with Robux has glowing crystal clusters bursting out of its corners and a rainbow aura, whatever it holds.

**What's inside is rolled when the block arrives.** The server picks the creature as soon as a new block spawns, so its silhouette and glow can show from the first tap. The creature is a dark silhouette with a frosty outline in its rarity's colour (soft white for Common) and two glowing eyes that blink now and then. Uncommon and better creatures glow through the ice, and Epic and better give the block an aura (a soft ring of light behind it, seen across the plaza, plus effects near you):

| Rarity | Glow through the ice | Aura off the block |
| --- | --- | --- |
| Common | None | None |
| Uncommon | Soft green | None |
| Rare | Soft blue | None |
| Epic | Purple, with drifting motes | Purple wisps rising off the top and edges like cold vapour |
| Legendary | Pulsing amber, and the server is told | Amber ring, flickering flame wisps round the block, rising embers, a slow pulse, soft light rays from the top |
| Mythic | Shifting rainbow, and the server is told | A large rainbow ring cycling colours, sparkles spiralling up, a bright pulse every few seconds |

Auras follow the effect rules (your plot at full rate, others at half within 70 studs; the ring and rays show at any distance; reduced effects keeps the ring and fewer particles), never wash over the block or hide the creature, and fade quickly when the block shatters.

**Crack stages.** The ice shows its damage in five steps, and the creature gets clearer at each one:

| Damage | What changes |
| --- | --- |
| 20% | Hairline cracks appear on the surface; one or two chunks break off and fall (at every stage) |
| 40% | The cracks spread; the frost thins, so the creature's shape is clear |
| 60% | Long cracks; a little of the creature's real colours shows through the frost |
| 80% | It wiggles inside, more of its colours show, the glow gets brighter, a heartbeat sound starts (it stops if the block waits for your final blow) |
| 100% | The ice shatters and the creature breaks free |

[Concept image in the Claude doc: Crack stages: an Epic Mini Yeti gets clearer at 20, 40, 60 and 80 percent, then breaks free at 100 percent\]

**Every hit.** A tap swings the tool, and the hit lands when the swing makes contact, not on the click: one click is one swing, one contact and one counted tap (a click while a swing hasn't reached its cancel window, just after its contact's hit-stop, waits, at most two of them and none older than 0.35 s, and starts there). At the contact the swing freezes for a moment on the contact pose (the hit-stop: 30–45 ms at tier 1, longer for the bigger tools), the block squashes about 3% at once and holds it through the stop before springing back (a new hit restarts it, never stacking), a small white glint flashes where the tool strikes, the camera kicks along the strike (down for an overhead, sideways for a slash, forward for a thrust, with a slight roll; none with reduced effects), the impact plays, and as the stop ends ice chips, crystal bits and the tool's sparks burst out of the point the tool's tip strikes (the tip snapped to the block's surface, out along the face and towards the camera, a little faster for the wait). Every tool draws a faint smear in its spark colour from the strike's start to just after the contact, stronger for the bigger tools. With it, the Rhythm Streak's note (below). At the hit, a small white flash with a few short white streaks bursts out (about 0.25 s), and the hit's **damage number** pops out of the point the tool strikes: that hit's real damage to the ice (the tool, upgrades, pets and boosts, the Rhythm Streak's note bonus and the Crescendo's x3 all in it), in the same short format as the block's HP bar (1.2K, 3.4M, 9.06Dd), in the bold Luckiest Guy font (`SwingConfig.Juice.Font`, drawn at the size the UI font's digits were) with a dark outline, popping in with a quick scale pop and a random tilt (10-15 degrees either way), then given a small upward kick and a random sideways drift and falling under gravity off the bottom of the screen, spinning slightly and fading only near the end (about 1.4 s at most). It is the damage the server applies: your screen shows its prediction at once, and the server's answer for that hit corrects it if they differ. Each new number of yours takes the next colour round the rainbow (red, orange, yellow, green, blue, purple and round again; the step a little longer the faster you tap, so fast tapping flows through the colours), and drifts on through the colours as it falls, always inside its heavy dark outline so it reads on snow, sky and ice; up the streak's 8 notes it grows a little, with a bigger pop when the note steps up; the Crescendo's is big, the whole rainbow shimmering across its digits inside a gold outline, with "x3" beside it, and it hangs a moment longer and falls more slowly; the finisher's is the biggest; Auto Pick's are smaller and dimmer. At most 7 are on screen at once on a PC and 4 on a phone (a new one fades the oldest out quickly), never under 13 px on a phone, and never over the block's bar, the streak meter or the chips under them when they appear; they draw behind every button and HUD element and can't be clicked, so they never block a tap. Crystals aren't shown on the hit any more: the crystal counter gives a small pulse as crystals come in (the crystal tink is unchanged), and crystals per tap are the same as before. The block's HP bar and its crack stages drop at the contact too (the client's prediction of the tap's damage, which the server's count then takes over); the HP shown never drops below the block's last sliver before the server's count. Auto Pick's taps show too: standing in reach and facing your block, you swing them yourself (a little quieter); while you're tapping, each rides on your next hit as an extra burst of chips and a tick; out of reach, a small frost pick strikes the ice for you. Other players see your hits too: half the chips where your tool strikes and your impact, quieter, fading out by 60 studs (at most 4 hits a second from one player and 12 from everyone, every second one of a fast chop, none beyond 70 studs). Reduced effects keeps the number, floating up a little and fading in place (no fall or spin), and drops the streaks. The fall's numbers (tilt, kick, drift, gravity, spin, fall time, the caps, the Crescendo's size, hang and slower fall) are in `SwingConfig.Juice.Fall` and the Swing Lab (group "Juice: falling numbers").

**Reach: the tool always reaches the ice.** Each tool has a strike distance, how far from the ice's face you stand for it to meet the surface at the contact: measured for every tier from the swing poses and the tool's own shape, from 3.7 studs (the Wooden Pick) to 6.5 (the Aurora Scythe): picks 3.7–5.3, hammers 4.1–5.2, axes 4.0–6.5, swords 4.8–6.4, spears 6.0–6.1 (the furthest-reaching variant 0.05 into the ice, the others at most 0.2 short). Every swing turns you to face your block over 80 ms and keeps you facing it until just after the contact, so walking while you swing strafes along the ice. A tap from where you stand within the strike window (0.6 studs closer to 0.15 further) swings in place. From further out, up to 24 studs, you dash in to the strike distance at 40 studs a second (eased in and out), straight in on the side of the block you're facing (off a corner, your camera picks one of its two sides), and the swing is timed so its contact comes as the dash ends; clicks during the dash wait for it, and any move input or a jump cancels the dash and those clicks. Too close, a quick step back (0.15 s) first. Beyond 24 studs nothing swings and "Get closer to your ice!" shows (at most every 3 s). A tap while you're walking swings where you are (a dash would only be cancelled by your own input). A contact counts only if the tool really reached the ice (within a stud past the window): one that didn't shows no hit, no number and no chips, and isn't sent. The PLOT button sets you down at your tool's strike distance in front of the ice, facing it, so the first tap swings in place. Then the camera frames the block (on PC and phones alike): the whole block between the HP bar and PLOT, the creature in the ice above your avatar's head, so you never stand in front of what you're rescuing. Numbers are in `SwingConfig.Reach`.

**The server's range.** The server takes your taps from within 9 studs of your block's face (in your plot), well beyond any strike distance, so a hit you saw is never dropped: it checks where you stood within the last second (you walked off just after the contact, or lag), and holds a batch up to 0.3 s for your position to arrive (the end of a dash). A batch it still can't place is dropped quietly, and the HP bar goes back to the server's figure.

**The final blow is yours.** A block is only rescued by the player's own hit: a tap (through the server's usual checks: in your plot, within 9 studs of the ice, at most 10 a second) or Auto Pick's taps (the pass taps for you). Buildings never rescue: a building hit that would bring the block to zero holds it on its last sliver instead, with crystals still paid for every point of damage, until your next hit breaks it. So buildings can't break blocks faster than the reveals play, and a player who walks away keeps earning crystals but stops going deeper. While a block waits, it glows and pulses at its last crack stage, a big "TAP!" bounces over it ("CLICK!" with a mouse, the A button's picture with a gamepad), the block bar shows "TAP!" over the HP with a bounce, and a soft ready chime plays once (the 80% heartbeat stops). The prompt never covers the block bar, its chips, PLOT or a reveal, and is at least 13 px on phones. Shatter Now still rescues at once; Comet Power and the Server Frost Rush work as before. A full inventory's hold comes first: its own "Too many pets" notice shows and no TAP! prompt until a pet is deleted. The hit that breaks the block is a finisher: a bigger swing with a hang at the top, a long hit-stop, a harder camera kick and a quick zoom-in; at its contact the block flashes white, its cracks glow and it splits along its pieces, which fly when the server confirms the rescue (or close back together if it doesn't come within half a second). Offline earnings are unchanged (crystals only). In the economy simulation the run times barely change (the rebirth level at 37:09 at 2 taps a second against 37:07 before, 30:35 at 4, 26:20 with Auto Pick: a tapping player's block waits at most a few seconds a run), and a player who stops tapping after 10 minutes stays at level 18 for the next 20 minutes while still earning about 380–500K crystals a minute (`docs/economy_sim_2026-12-04_final_blow.txt`).

**The Rhythm Streak.** Keep your hits coming and the ice gives faster, to a tune. Every strike of yours that lands counts (a counted contact, not a click), and the streak runs in a repeating cycle of 32 strikes: every 4 strikes it steps up a note, 8 notes from do to high do (one octave of the major scale, played on the family's marimba note; nothing else is pitched), and the 32nd strike is the **Crescendo**: a resolving do-mi-sol-do chord, x3 damage on that hit, and a burst (the meter's 8 pips light up together and burst into sparkles, a gold ring ripples out from the block, the tool flashes, the hit's damage number pops out big, shimmering through the rainbow inside a gold outline, with "x3" beside it). Then the cycle starts again at do. The chord's voicing changes each cycle, and every 4th Crescendo in a row is bigger: a wider chord, a shimmer and a slightly bigger ring. Each note above do adds 8% to your strikes' damage to the ice (x1 to x1.56 at high do), and the bonus starts again with the cycle. Crystals per tap don't change: the crystals paid are the tap's own; only the ice breaks faster (the hit's damage number shows the bonus). A gap longer than 0.75 s between strikes breaks the streak back to the start with a short falling "fizzle" (the note falling three steps); your rescue ends it too. A final blow during a streak plays the cycle's chord with the finisher, and a final blow on the Crescendo itself plays the Crescendo's chord with it (never two chords). Auto Pick's taps neither build it nor keep it alive, and buildings never touch it. The fast chop's accent is louder only, never a lower note, so it never fights the scale. The server is in charge: it counts the streak from the taps it takes (each batch carries your count, which it never lets climb faster than the taps it allowed, so a Crescendo can't come early; with no batch for 1.4 s its count starts again), applies each strike's multiplier, the Crescendo's included, and publishes your count and note (`Streak`, `StreakStep`). Your screen predicts it, so the note, the chord, the HP bar, the crack stages and the final blow answer at the contact, and corrects itself from the server's count, so the numbers shown are always the true ones. Other players hear only your impact, never your notes. The meter: a small dark pill hanging just under the block bar, shown from the cycle's second note, 8 note pips rising like the scale and lighting in turn (all gold at high do), the multiplier beside them in gold ("x1.24", rounded down: never more than it is); a new note pops its pip, the Crescendo bursts them, a break shatters it into frost, a final blow's chord flashes it gold; hidden behind windows. Every number is in `SwingConfig.Streak` and the Swing Lab.

**The tap's juice.** Around every hit, on-screen effects that grow with the Rhythm Streak: more, bigger and warmer, from icy blue at its first note to gold at high do (at the top note 1 + `Grow` times their size and count), and peaking at the Crescendo. All of them are client-only, pooled and capped, drawn beneath the HUD (never over the block's bar, the damage numbers, the streak meter or a button), and hidden while a window is open.

1. **Tap ripple:** at the click or touch point (a gamepad: the block's middle), the instant you click, a small frosty ring grows and fades with a few sparkles.
2. **Crystals to the counter:** on each counted hit a couple of small crystal shards burst off the ice and fly in an arc into the crystal counter, which bumps as each lands; past a cap the newest merge into one bigger shard, so fast tapping stays clean.
3. **Frost edge glow:** a soft glow along the screen's edges that builds with the streak (a faint blue at its first note, gold near the top), breathes gently, flares to full gold for a moment at the Crescendo, and is gone when the streak breaks or after a Crescendo.
4. **Speed lines:** subtle lines streaking in at the screen's edges while you're in fast-chop speed.
5. **HP bar reaction:** the bar shakes a little on each of your hits (a couple of pixels, more up the streak), and a white chunk hangs where the fill was for a moment, then drains to the new HP.
6. **Streak meter:** each note's pip hops as it lights, with a little trail of sparkles running on to the next pip.
7. **The creature in the ice:** it glances around, wiggles and flinches at your hits, struggling harder as the block nears breaking (barely at first, strongest at the end).
8. **Ice shards and snow puffs** fly off the block towards the camera on heavier hits and higher notes, more with the tool's tier, fading before they reach the camera.
9. **The Crescendo burst:** a gold shockwave ring across the screen from the block, a quick soft bloom pulse, a shower of snowflake confetti, and the edge glow's flare.
10. **Rainbow damage numbers** (see "Every hit"): each new number the next colour round the rainbow, drifting on through the colours as it falls; the Crescendo's shimmering through the whole rainbow inside a gold outline. Auto Pick's keep their pale look.
11. **Star burst:** 5 tiny stars and snowflakes (6 at high do) pop out of the point you clicked or touched, in the same colour as that hit's number.
12. **The ripple's colour:** the tap ripple's ring (and its sparkle) takes that click's rainbow colour.
13. **Sparkle trail:** while you tap fast (5 a second or more, and a moment after), a short rainbow sparkle trail follows the cursor or finger and fades quickly.
14. **Crystal pops:** one or two tiny crystals hop out of the tap point, bounce once and fade.
15. **Hit counter:** "x24", your hits in a row, just left of the streak meter from the 5th hit; it pops on each hit, turns from white to the rainbow as it grows (fully coloured by 32 hits) and resets when the streak breaks. It never covers the bar, the numbers, the meter or a button.

No strong full-screen flashing, and the shakes stay small. Reduced effects turns off the shakes, the bloom pulse, the speed lines, the shards, the sparkles, the star bursts, the trail and the confetti (one crystal a hit and one crystal pop; the ripple's ring, the shockwave ring, the edge glow without its flare, the rainbow numbers and the hit counter stay). Phones draw lighter: a smaller sparkle pool (22 against 30 on PC), half the shards, 4 stars a click, one crystal pop and a sparser trail. The cost while tapping 10 a second on a busy plot (seven maxed dummy plots, night; `tools/studio/juice_perf.luau`, juice off and on in ABBA order, median frames) is about 1 ms a frame in all. With the falling damage numbers (2026-12-12): on PC about 0.35 ms of script and 0.8-1.0 ms of render CPU, on the 844x390 phone 0.31 ms and 0.6 ms, on the 667x375 phone 0.31 ms and 0.65-0.7 ms; the GPU is unchanged. Hiding the juice's whole screen, or only the falling numbers, changed render CPU by nothing measurable: the render share is the juice's 3D side (the creature's struggle, the shards and puffs, the bloom pulse), so smaller 2D caps don't lower it. Every strength and timing is in `SwingConfig.Juice` and the Swing Lab's Juice groups.

*Balance* (`docs/economy_sim_2026-12-10_streak_cycle.txt`, `python tools/economy_sim.py --streak`; the old streak, a step every 6 strikes held at x1.5, in `docs/economy_sim_2026-12-09_streak.txt`). The per-note bonus (8%) and the Crescendo (x3) are tuned so the cycle speeds an active player up about as much as the old streak did. The streak starts again at every rescue, while a shallow block lasts only 6-15 s and buildings deal most of the damage deeper down, so it speeds blocks up only a little: at 10 taps a second the time between rescues in layers 4-6 drops 10%, 11% and 8% (the old: 11%, 11%, 7%). The first rebirth comes about 50 s sooner for the normal player at 4 taps a second (30:35 to 29:46, just under the 30-40 minute target), about 1 minute sooner at 5 (28:19 to 27:15) and about 1.5 minutes sooner at 10 (20:44 to 19:20; the old streak: 29:38, 26:50 and 18:52). Later runs last about as long but go 1-2 levels deeper. Rebirth pacing needs no change: the gain is smaller than the spread between seeds.

**The rescue reveal: the roulette.** When your own block's HP reaches zero, the rescue is revealed with a roulette that shows how lucky it was. There are two versions:

- **The full roulette** plays for a creature or a variant new to you, for a result of 1 in 100 or rarer, and otherwise only when 20 seconds have passed since the last full one (never for the 20 seconds alone during a rebirth's head start, where the ice already beaten flies by: see "Head start" in Rebirth, nor for a Christmas Present Block's holiday creature you already have: the first of each is full, repeats are quick unless rare enough). The server decides full or quick, and while a full reveal plays the next block waits on its sled until the creature has been shown (plus half a second), so a fast head-start block can never break and cut it off:
  1. Black letterbox bars (about 12% of the screen each) slide in, the camera eases in close, the HUD hides and the music ducks about 8 dB.
  2. The build-up: the block trembles harder and harder while glowing cracks spread over it with a quickening crackle (about half a second for a common result, up to about 1.5 s for the rarest).
  3. The break: the ice bursts (the next block comes straight in behind it; any flying piece that comes within a few studs of the camera, looms big in front of the lens or crosses the view of the silhouette fades out at once, so the zoomed-in camera never gets dark slabs of a deep layer's ice across it) and a creature **silhouette** pops up, solid dark with a thin rim in its rarity's colour (a variant's colour for a variant), with "1 in X" above it.
  4. The roulette: 8 to 14 steps (more for rarer results) through real candidates from the roll's own pool, sometimes with a variant, each with a title rolled the way the real roll rolls titles (weighted by the title table, so most are Common), each showing its real odds: creature x variant x title, worked out exactly as the final reveal's "1 in X" (the same luck, rounding, format and clover). Its title shows as a small word under the number ("Sleepy", "Royal"; from Rare up in its tier's sticker colour), between the number and the silhouette, never covering either. Quick at first and slowing down (ease-out), the step before the end often a rarer near miss (a rarer creature; its title rolled like any other step's), landing on the real result with its real title, so the last number in the roulette is the final reveal's. Every step is a soft key press, fuller and lower as it slows; the last is the heavier landing press.
  5. The luck ladder's climb: every result with a rung (table below) starts at "Lucky!" and climbs one rung at a time to its own rung, each rung its own beat. A ladder of all seven rungs slides in at the side of the screen, beside the creature's card and inside the letterbox (never over the creature, the "1 in X" or the name); a glowing marker leaps up it rung by rung, each rung lighting in its own colour with a pop, and the rungs above the result stay dim and get a padlock once it lands, so you see how high it could have gone. Each rung's word slams in big under the creature and is knocked away by the next. Each rung holds about 0.45 s, a little shorter each time (x0.95, never under 0.35 s), and the result's own rung holds longer (0.9 s for "Lucky!" up to 1.45 s for "ABSOLUTE ZERO!") before the reveal. Each jump has its sound: a short whoosh-up riser, a landing hit and the rung's sting a step up C major (do re mi fa sol la, then high do), one layer fuller each rung; the result's rung gets the full sting, and the top two keep their flourish and boom. The rungs' effects build up as the climb reaches them: rays turn behind the creature from Super Lucky, confetti and a white flash from Ultra Lucky, a screen-filling burst on the top two. The rung is decided as before (the creature x variant odds); nothing about the odds changes. Every number is in `RouletteConfig.Climb` (F4's Swing Lab group "Reveal: ladder climb" tunes them in Studio).
  6. The reveal: the silhouette fills in with the real creature in its variant's look (the bloom's pop and the rescue jingle on that instant), its name big ("Crystal Snow Bunny"), the variant's bonus and the rarity under it, and the final "1 in X" with a small clover when luck improved the odds. The bars leave, the camera goes back exactly where you had it (on phones too), the HUD and music come back, and then the rescue banner, the Book card and the messages follow.
  About 3.7 s for a common result, 4.9 s for "Lucky!", up to about 10.9 s for Absolute Zero (the climb adds 0.1-0.7 s from "Very Lucky!" up, and takes 0.06 s off "Lucky!": `python tools/ladder_climb.py --times`). A tap skips straight to the result at any point of the climb.
- **The quick version** is everything else (and always with reduced effects): the silhouette pops up, fills in with the creature (a short bloom and the jingle), "1 in X" with the title word under it (a variant's name over it), one landing press, all in under a second, with no bars, no camera move, no roulette and no climb. The block shatters at once. With reduced effects, a result that would have had the full version also shows its final rung's word with its full sting (no ladder), and stays up 0.6 s longer.
- **The grand reveal** is every Legendary and Mythic creature's own, on top of the ladder: always the full version, whatever the odds (a plain Legendary often only reaches "Very Lucky!", so it would otherwise feel like a lucky Common). About 11 s for a Legendary and 13 s for a Mythic; a tap still skips to the result. The Mythic's is the Legendary's, bigger and more magical: shifting aurora and rainbow colours instead of gold. Numbers, timings and colours are in `RouletteConfig.Grand`.
  1. The build-up, longer (3 s; Mythic 3.6 s): the sky around the plot darkens, the ground shakes in pulses, beams of gold (Mythic: shifting aurora) light shoot up out of the cracks one by one, embers and snow lift off the ground, and the camera slowly circles in.
  2. The tease: the roulette slows right down, passes over a Legendary (Mythic) silhouette, ticks on to a lesser one with a tiny falling "almost" note, then a beat of real stillness and silence (the music fully ducked) before the final press.
  3. The landing: a slam of white-gold light, a shockwave ring racing across the ground, a hard camera punch, slow motion, gold (Mythic: rainbow) particles erupting upward, and "LEGENDARY!" ("MYTHIC!") slammed onto the screen letter by letter, metallic gold with a shine sweeping over it (Mythic: a cycling rainbow), above the "1 in X". The ladder follows only when the result reaches "Super Lucky!" or higher; below that the title and "1 in X" are the peak (a small "Lucky!" after "LEGENDARY!" read as a step down). When it does follow, it climbs from "Lucky!" like a normal reveal's, its last rung holding 0.75 s before the creature rises (reduced effects: only the final rung's word and sting).
  4. The reveal: the creature rises out of a pillar of light in front of the mound with its own flourish (the Frost Wyrm spreads its wings, the Blizzard Phoenix flares its wings and tail, the Aurora Kitsune fans its nine tails, the Glacier Titan slams its fists down with a burst of snow), the camera tilts up to show how huge it is (its 11 or 15 studs, whole between the bars on PC and phones), god rays fan out behind it, an aura ring spreads on the ground, your own avatar steps out of the shot, and its name shows big in gold (Mythic: rainbow). The next ice block still arrives on time on the server (buildings and Auto Pick keep hitting it), but on your screen it stays invisible, with its sled, glow and prompt, until the reveal ends or is skipped, then fades in over 0.3 s, so it never frames the creature in a box. Then the normal banner, Book card and messages, and the creature runs to you from where it stood.
  5. Everyone sees it: while your reveal plays, every other player sees a tall beam of gold (Mythic: shifting aurora) light and bursts of sparks over your plot for about 5 seconds (reduced effects: the beam only), on top of the server announcement.
  6. Reduced effects: no camera moves and no slow motion; the text, the colours and the sound stay.

| Ladder rung | Result | Adds |
| --- | --- | --- |
| Lucky! | 1 in 10 or rarer | its sting |
| Very Lucky! | 1 in 100 or rarer | its sting |
| Super Lucky! | 1 in 1,000 or rarer | rays |
| Ultra Lucky! | 1 in 10,000 or rarer | rays, confetti, a flash |
| Insanely Lucky! | 1 in 1,000,000 or rarer | rays, confetti, a flash |
| Glacier Miracle! | 1 in 1,000,000,000 or rarer | rays, confetti, a flash, the screen-filling burst, the sting's flourish and boom |
| ABSOLUTE ZERO! | 1 in 1,000,000,000,000 or rarer | rays, confetti, a flash, the screen-filling burst, the sting's flourish and boom |

- **"1 in X" is the real odds** of that exact result, as rolled, everywhere a player sees it: the reveal, every roulette candidate (each one's own creature x variant x title, worked out the same way: `RouletteRules.Candidates`), the server's announcements, debug replies. Nothing inflates it (the old show numbers, `RouletteConfig.ShownOdds`, were removed). The server works it out from how the block was really rolled, with the player's luck at that moment, and sends it with the rescue: the creature's chance (the rarity's chance in that layer after luck, divided by the creatures of that rarity in the layer's pool) times its variant's chance with luck times its title's chance with luck (`RevealRules.ResultChance`; see Titles). The rules below use the creature x variant odds without the title, except a Mythic title's own odds. A Mythic Block uses its own published odds, a Present Block its own (its roulette steps through the Present Block's own creatures), both times the title odds, without luck. The first run's guaranteed Rare shows no "1 in X" at all: the guarantee made it certain, so the reveal says "Guaranteed!" beside a small gift picture, its roulette steps through Rare-or-better candidates without odds or titles, its rules follow only its variant's own odds, and no announcement gives it odds (`RevealRules.IsGuaranteed`, `RevealRules.Label`; the block is saved with `Guaranteed`). A guarantee's block that rolled rarer than Rare by itself keeps its real odds, which the guarantee didn't change. It's rounded to a whole number under 1,000 and to 3 significant digits above, written in full with commas up to the trillions ("1 in 5", "1 in 211", "1 in 42,300", "1 in 4,230,000,000,000"), then in words ("1 in 4.23 quadrillion", "1 in 2 sextillion"), with a small clover when luck improved the odds (luck raised the creature's chance, or the roll had luck and the result is a variant or a Rare-or-rarer title: `RevealRules.Lucky`, the same rule for every roulette step), and is never smaller than 13 px on a phone. Everything that decides (the full or quick version, the luck ladder, the bloom's level) uses the creature x variant odds (a Mythic title's own odds when rarer), so a common rescue with a common title stays quick. The Luck panel's table writes the rare ones short ("1 in 10M", "1 in 2.86M", "1 in 10T") to fit a phone; the shop's ODDS and the Mythic Block's INFO write them in full.
- **It never slows the game:** it's your client's show only. The server's rescue, rewards and save don't wait; buildings, Auto Pick and taps keep working (a tap during it still hits the next block), and the next block comes in at the break. A new rescue never queues: the reveal playing ends, and the new one plays.
- **Skipping:** a tap, a click or a gamepad button skips straight to the result (a short look at it, then the bars leave); opening a window ends it at once.
- **Order:** the reveal first, then the rescue banner, confetti, the Book card and messages, so nothing draws over it.

**The rescue moment.** While a full reveal plays, the freed creature stays hidden (standing on the mound, it gave the roulette's result away); it appears when the reveal ends. The block breaks into its own pre-cut pieces, which burst out and fade (a rare block also bursts in its aura's colour), with a crystal fountain worth about 30 seconds of the player's income. The creature shakes off the frost, a banner shows it, and it runs to the player. The banner is a modest one with the creature's picture and leads with what it gives: "Snow Bunny rescued! +5% breaking", with its rarity and the crystals as a smaller second line. It never draws over an open window: it waits for the window to close, or after a few seconds becomes a short message instead. A new, slightly bigger block then slides into the plot on a sled from the glacier.

## Economy

Crystals come from damage: every point of damage on the ice drops one crystal, times the player's crystal multipliers. Taps and buildings both deal damage, so both earn crystals. Pets (and Comet Power) multiply the damage itself, the breaking: the ice cracks faster, and the extra damage drops extra crystals.

```latex
\text{Damage/s} = (\text{tap damage} \times \text{taps/s} + \text{building damage/s}) \times \text{pet bonus} \times \text{Creature Book} \times \text{Comet Power}
```

```latex
\text{Crystals/s} = \text{Damage/s} \times \text{upgrades} \times (1 + 0.05 \times \text{Frost Cores}) \times \text{passes and rushes}
```

**Currencies.** Crystals are spent on buildings and upgrades. Frost Cores come from rebirths and give a permanent bonus. Robux buys passes and products.

**Buildings** are the producers. They stand on fixed pads around the ice and break it on their own, starting with simple tools and ending with heat and fire. Each copy costs 15% more than the last. Animals are kept for pets, so pets stay random and fun.

| Building | How it breaks the ice | Base cost (crystals) | Damage per second |
| --- | --- | --- | --- |
| Ice Pick Post | A spring-loaded ice pick on a post | 15 | 0.1 |
| Heat Lamp | Melts the surface | 120 | 1 |
| Chisel Mill | A water wheel drives a row of chisels | 1,300 | 8 |
| Ice Drill | Drills up from under the block | 14,000 | 50 |
| Wrecking Crane | Swings a wrecking ball | 150,000 | 280 |
| Flamethrower Turret | Blasts it with fire | 1.6M | 1,500 |
| Lava Pump | Sprays lava from underground | 22M | 8,000 |
| Sun Mirror Tower | Focuses sunlight into a beam | 350M | 45,000 |

```latex
\text{cost}(n) = \text{base} \times 1.15^{\,n} \qquad \text{cost of the next } k = \text{base} \times 1.15^{\,n} \times \frac{1.15^{\,k} - 1}{0.15}
```

**Upgrades.**

- **Tap power:** 18 tools, each hitting harder than the last and each swung its own way (see Tools in "Upgrades in detail").
- **Building upgrades:** double one building's damage and give it better parts. They unlock at 1, 10, 25, 50 and 100 owned.
- **Ice upgrades:** a bigger crystal burst on each rescue, and a little more crystals per damage.

All numbers are starting values. The economy simulation should hit these targets: the first rescue within 60 seconds, the first building within 30 seconds, the first rebirth ready about 10 minutes into the game (level 19), a new tool about every 2–3 minutes in the first run, and taps a meaningful share of the damage all the way through. Faster tapping helps without breaking the run: the first rebirth is ready at about 10 minutes at 4 taps a second (10.2–10.4), 7.8 at 7, 8.6 with Auto Pick (4 + 2) and 6.5 at the 10-a-second cap (each the average of three runs, counting the +10% group bonus most players have; `python tools/rebirth_pacing.py`; `python tools/economy_sim.py --pacing` checks the targets). Each run after it goes deeper and lasts longer (see "Rebirth"): run 2 about 15 minutes, with the first Epic at about 20 minutes into the game; run 3 about 26; the Frozen Core (level 51) about an hour into the game, in run 4; later runs about 30–60 minutes, longer past level 86, where the ice's HP outgrows what each run's Frost Cores add. Every run after the first starts with its head start (see "Rebirth"): back on new ground within about 3 minutes at 4 taps a second (0.6 for the simulation's player), and something never had before (a building tier, upgrade, tool or creature) within the first 2 minutes. Before the fast rebirth (2026-12-16) the first rebirth was ready at about 29 minutes (level 31, every rebirth), players rebirthed at about 37, and the Frozen Core came at about 1.8 hours.

## Buildings in detail

Each building has one pad and grows through five looks as the player owns more copies. Its upgrades show as better parts on the same model, so the plot always shows what the player has bought. Detail levels, below, combine both into one score per building.

**Every tier is a transformation, not a bigger copy.** Each count milestone moves a building one step along the same fantasy arc, so a new tier always looks like a new, cooler thing:

| Tier | Owned | Theme | Look |
| --- | --- | --- | --- |
| 1 | 1 | Scrappy | Wood, rope, nails, hand-made |
| 2 | 10 | Workshop | Brass and iron, gears, steam, rivets |
| 3 | 25 | Frost-tech | Blue crystals power it, glowing coils, ice-blue light |
| 4 | 50 | Enchanted | Parts float, rune rings spin, gems glow |
| 5 | 100 | Legendary | A dark-energy fortress tower: black stone and iron, spikes and battlements, glowing purple and red cracks |

Each tier changes the silhouette, the materials and the glow, so players can tell tiers apart from across the plaza. Reaching a tier plays an evolution moment: the building shakes, glows white and bursts into its new form with a banner ("Your Ice Drill evolved!"). Reaching a dark tower (the Legendary) is bigger: the sky over the plot darkens for a few seconds, a dark cloud gathers, lightning strikes the pad, and the tower erupts out of the ground with rubble and its banner ("The Eclipse Tower rises!"); with reduced effects, a short flash and the banner. The Build card shows the building at the tier the player owns and, once they own one, the next tier as a glowing silhouette with the count it arrives at ("at x25"; the light behind a dark tower is purple), so players always know what they're chasing.

**Height grows fast with each tier.** A Legendary should tower over the plot and be visible from the plaza. Heights are measured to the top of the model; the avatar is 5.5 studs and the ice block 14–20 studs. The Legendary tier is a dark-energy tower (since 2026-12-01): a dark lord's fortress feel (black stone and iron, sharp spikes and jagged battlements, massive at the foot and narrowing as it rises, glowing purple and red energy cracks running up the walls), menacing but for kids (no skulls, blood or gore, no giant eye), each keeping its building's job; other players see them from the plaza and want them.

| Tier | Back pads (5–8) | Side pads (3–4) | Front pads (1–2) |
| --- | --- | --- | --- |
| 1: Scrappy | about 7 studs | about 7 studs | about 6 studs |
| 2: Workshop | about 11 | about 10 | about 9 |
| 3: Frost-tech | about 17 | about 15 | about 12 |
| 4: Enchanted | about 25 | about 21 | about 15 |
| 5: Legendary | about 80 | about 60 | about 40 |

- **Taller, not wider:** the base stays the pad's size; only the structure above it grows. Characters may overhang their base a little, but never onto a neighbouring pad or the fence ring.
- **The ice stays the centrepiece:** up to tier 4, front pads stay lower than the ice block; their Legendary is a fortress spire each side of the open front that frames the ice block and never hides it from the plaza.
- **Masterwork** keeps the Legendary height, with a stronger aura; its crown and extras may add a little on top.
- **Mass, not needles:** a dark tower's base fills its pad (a battered keep with stepped buttresses, an iron gate and round corner towers) and the tower narrows as it rises in stages set back from one another, with jutting battlements and ledges, turrets and spires stepping up the sides, to a broad crown of its own (Since 2026-12-02; tools/blender/buildings/dark_towers.py's Fortress.)
- **Each its own colour:** the black stone and the dark purple storm clouds are the same on all eight, but each tower's glowing cracks, crown glow, lanterns, light, ground ring, lightning and sky beam are its own accent, so the eight are told apart from across the map, by day, at pink dusk and at night (the far versions too): the Shadow Spire icy cyan, the Void Lantern violet, the Doom Mill toxic green, the Abyss Drill deep electric blue, the Dread Crane electric yellow, the Darkfire Turret crimson red, the Shadow Forge molten orange, the Eclipse Tower gold and orange fire (its corona keeps its purple edge). The Masterwork's gold stays gold. A dark tower's spiked cogs (its 3rd upgrade) have glowing edges and a bright hub in its accent, so they read on the black stone.

| Building | 1: Scrappy | 10: Workshop | 25: Frost-tech | 50: Enchanted | 100: Legendary |
| --- | --- | --- | --- | --- | --- |
| Ice Pick Post | Wooden post with a pick | Brass clockwork hammer arm | Crystal-tipped piston picks with blue coils | Enchanted picks orbiting a rune pillar | Shadow Spire: a jagged fortress spire stabbing the ice with a dark crystal pick |
| Heat Lamp | Camping lantern | Brass street lamp | Crystal heat-coil tower | A floating sun orb inside spinning rune rings | Void Lantern: a fortress spire crowned by a spiked iron lantern of dark fire |
| Chisel Mill | Wooden water wheel | Brass gear mill | Crystal turbine with glowing water | A waterwheel spinning in mid-air under a waterfall from nowhere | Doom Mill: a fortress mill with jagged iron sails, its black wheel driving obsidian chisels |
| Ice Drill | Hand drill on an A-frame | Steam drill rig with a brass boiler | Crystal drill tower with glowing coils | Floating drill inside rune rings | Abyss Drill: a fortress rising into a giant spiralling drill, a dark drill boring under the ice |
| Wrecking Crane | Small wooden crane | Steampunk crane | Crystal magnet crane on an energy chain | A floating crane arm swinging a storm-cloud ball | Dread Crane: a fortress crane swinging a spiked black wrecking ball |
| Flamethrower Turret | Torch on a stand | Brass flamethrower | Blue-flame crystal cannon | Enchanted brazier with fire spirits | Darkfire Turret: a fortress crowned by a brazier of dark fire, its twin cannons blasting flame |
| Lava Pump | Hand pump and bucket | Steam pump and pipes | Crystal-cooled lava pipes | Volcano altar with floating lava orbs | Shadow Forge: a fortress forge with a crucible of glowing lava and a lava cannon |
| Sun Mirror Tower | Polished shield on a pole | Brass telescope tower | Crystal prism tower splitting light | Mirrors orbiting a column of light | Eclipse Tower: the tallest of all, a fortress crowned by a black eclipsed sun ringed with fire |

Upgrade parts for every building follow one pattern; see "Upgrade parts per building" under Detail levels. At higher tiers the same upgrade takes the tier's look: warning lamps become glowing gems, steam becomes magic sparkles.

- **Placement:** small buildings sit at the front pads, big ones at the back (see Plot and map layout).
- **Model budget:** five station models per building (40 in all), each with swappable upgrade parts. One model is shown per pad, never one per copy.
- **Fading:** once the next building up is owned, the previous station shrinks to 60% and its aura dims to about half: its glowing ring, seams and lines stay in its colour, still, with no shell, particles, light or hit flare, so a plot glows more as the player builds up. The Ice Pick Posts become the fence ring around the ice, with no aura. A dark tower (any building at its Legendary tier) never fades: it stays full size with its glow, clouds and effects whatever else the player owns, so a maxed plot shows all eight.

**How each building attacks.** Every building visibly reaches the ice block and hits it: its own working part flies, swings, burrows, aims or shines at the block, lands where it strikes and leaves a small mark that fades. The attacks are only what players see and hear: the damage is still the server's building tick, and the attacks run while it is dealing damage (the plot's `BuildingsOn`). Each building strikes on its own rhythm, each attack a little early or late so the plot never strikes in step, faster with more copies (a log scale from 1 copy to 100) and its animation up to 1.6 times faster.

| Building | Its attack | Every (seconds) | Hits | Mark | Jolts the block |
| --- | --- | --- | --- | --- | --- |
| Ice Pick Post | The pick swings back on its post, then its spring arm (a lazy-tongs of rigid bars turning on pins) shoots out to the block as the pick swings into line and bites: a chip burst and a small crack. The arm springs back, the pick kicks and settles. The fence's posts peck the same way with short arms | 2.2 → 0.9 | 1 | A small crack | Yes |
| Heat Lamp | The lamp's head swivels to the block and glows hotter, then a pulse of heat travels to it along a shimmering cone of warm light and leaves a glowing melt spot that drips and steams. The head kicks back and turns home | 2.4 → 1.2 | 1 | A melt spot | Yes |
| Chisel Mill | The wheel spins faster and launches a chisel for each hit: it flies end over end, stabs into the block blade first with a crack, quivers, pops out and falls | 2.8 → 1.3 | 3 | A small crack | Yes |
| Ice Drill | The bit spins up and drills down into the ground, a crack races across the snow to the block, then the bit erupts out of the ground under the block's face with a spray of ice and the block jolts upward; it grinds, sinks back and rises out of the ground at its station | 3.2 → 1.6 | 3 | A bore hole | Yes |
| Wrecking Crane | Its long boom reaches out over the block from its pad (at every tier), so the ball hangs near the block on its cable. The boom turns to face the block while the ball is pulled back on its rigid cable; it swings down as a real pendulum from the boom's tip and slams the block still on its cable (it freezes there squashed for a moment, the block jolts, a glint, chips and dust burst, a crater), bounces back on its cable past its rest and swings to and fro, settling, while the boom swings home with an overshoot. Nothing detaches. At tiers 2-5 the chain swings link by link. On your plot the boom fades while it would hide the block, the TAP! prompt or a reveal | 4.8 → 2.6 | 1 | A crater | Yes |
| Flamethrower Turret | The gun turns and pitches to aim at the block (overshooting a little), draws back as it charges, then fires: it kicks back on each shot and settles, and a stream of cartoon fire (particles and beams, never parts) races to the block in about 0.15 s: tight and bright at the nozzle, a little wider at the block, a white-yellow core, bright orange, red only at the edge and the tips (no grey, brown or dark red in the flame), glowing, with fast flame tongues (0.2-0.4 s, flickering and shrinking as they fly) and a few sparks. At the block: a bright flash, flames licking up the face, sparks bouncing off, steam hissing off, a small grey wisp after it stops (never smoke in the stream), and the scorch glowing orange before it cools to dark. The building's light flashes at the nozzle and on the block. Bigger and hotter each tier (1-4); the 5th upgrade's plasma and the Darkfire Turret's dark fire keep a bright core inside their colour | 3.0 → 1.6 | 3 | A scorch | No |
| Lava Pump | The pump heaves back (its lever or walking beam rocking on its pivot, its nozzle aiming) and strokes, and a glowing blob of lava arcs through the air, dripping embers, and splats on the block with glowing drops and hissing steam; glowing drips run down and cool | 3.6 → 2.0 | 1 | A glowing burn | Yes |
| Sun Mirror Tower | The mirror tilts to the sun and charges with a growing glow (a sunbeam pours into it), then snaps to the block: a bright beam snaps on and burns one glowing spot in pulses, with sparks and a heat shimmer. The mirror turns home | 3.0 → 2.0 | 3 | A sear (a small burning spot) | Yes |

- **Each tier keeps the job and grows the attack with the look:** tiers 1-4 move the station's own parts (the Scrappy pick, the Workshop's brass pick, the Frost-tech crystal picks, the Enchanted twin picks taking turns; the lamp's head, the mill's wheel, the drill's bit, the pump's lever, walking beam or nozzle, the mirror) in their colours, and what they send (the pick's arm, the chisels, the heat, the lava, the beam) takes the tier's look; the size grows by tier (x1, 1.15, 1.3, 1.5). The dark tower does it at tower scale (x2.4) in its accent colour: an obsidian spike, a spiked iron ball on a glowing chain, dark fire, a dark-energy beam with a purple rim on the Eclipse Tower. With the building's 5th upgrade, tiers 1-4 take its signature: the Heat Lamp's white-hot sun bulb, the Flamethrower's white-purple plasma, the Sun Mirror Tower's rainbow beam.
- **Weight in every hit (every building):** no part ever stretches or slides to reach the block: rigid parts only turn about a real pivot (the boom's turntable, the gun's trunnion, the pick's hinge and its arm's pins, the lamp's and mirror's yokes, the mill's axle, the pump's lever pivot) at their own size (the one move along an axis is the drill's bit feeding into the ground, as a drill does), and what can't reach from its pad sends something that travels (the turret's stream, the lamp's heat, the chisels, the drill's strike under the snow, the lava, the sunbeam), or reaches it another way (the crane's long boom, whose ball hits on its cable; the pick's spring arm). Each hit has an anticipation (a wind-up, 0.15-0.35 s, easing in), a fast strike (0.05-0.1 s, with a smear or trail), a hit-stop at contact (the striker frozen 40-80 ms; the crane's ball squashed up to 10%, the only squash), the block's jolt (every building but the turret, whose stream has no weight; upward for the drill), a white glint on the crane's, a chip burst and the mark, then a recoil that overshoots and settles over 0.2-0.4 s. Custom easing curves throughout. A whoosh as the strike starts, the impact at contact. Every timing, size and curve is in `AttackConfig.Timings`, the fire's sizes, glow and colours in `AttackConfig.Fire`, and every building's colours by tier in its look (the Swing Lab's "Building attacks: tuning").
- **On the block:** each hit lands on a face the camera sees, never the face you stand and tap at (if another can be reached), with a short flash and a small mark (a small crack, a melt spot, a bore hole, a crater, a scorch, a glowing burn, a sear) that fades in 2.5-3.5 s; the hot ones (the melt spot, the scorch, the burn, the sear) glow first and cool. At most 8 marks on your block at once (4 with reduced effects), the oldest going first. Every hit but the turret's jolts the block a little (the heavy ones most: the drill, crane, lava and beam), never within 0.3 s of your own tap; the fence never does. They never stack with or replace your own hit's squash, glint, chips or damage numbers, and buildings show no damage numbers. Each building's aura still flares on every hit.
- **Faded stations** still attack, 60% the size, 7 dB quieter and 1.4 times slower, and never jolt; a fence post now and then pecks lightly.
- **While the block waits for your final blow** the attacks keep going softly: smaller, quieter, 1.7 times slower, low on the block, with no flash or jolt, so they never hide or compete with the TAP! prompt.
- **During a reveal**, while your next block is hidden, the attacks pause; they start again when it fades in. In-flight attacks hurry home when the block goes.
- **Other players' plots** show simplified attacks (the motion and the flash; no particles, marks or jolts) within 70 studs of the camera, none beyond. **Reduced effects** keeps the motion, the flash and the marks, no particles.

## Detail levels

Every building has a detail level from 0 to 10, and every point adds something visible. Copies owned build up the structure; upgrades add parts, lights and effects, and each one makes the building's aura a step stronger (see Effects and auras). A building the player has invested in looks busier, more mechanical and more alive than one they just bought.

| Track | Points come from | What each point adds |
| --- | --- | --- |
| Structure | Owning 1, 10, 25, 50 and 100 copies | A new themed form each time: Scrappy, Workshop, Frost-tech, Enchanted, then Legendary |
| Parts and effects | Buying each of the 5 building upgrades | A better material on the working part, then lights, moving extras (gears, pistons, steam), hit particles, then a signature flourish; and each a step up for the aura (brighter, wider glow, more particles) |

**Example: the Ice Drill from detail 1 to 10.**

| Detail | Reached by | The Ice Drill gains |
| --- | --- | --- |
| 1 | 1 owned | Scrappy: a hand drill on a wooden A-frame |
| 2 | 1st upgrade | Steel bits |
| 3 | 10 owned | Workshop: a steam drill rig with a brass boiler |
| 4 | 2nd upgrade | Warning lamps (glowing gems from Frost-tech on) |
| 5 | 25 owned | Frost-tech: a crystal drill tower with glowing coils |
| 6 | 3rd upgrade | Spinning gears and steam (magic sparkles from Enchanted on) |
| 7 | 50 owned | Enchanted: the drill floats inside spinning rune rings |
| 8 | 4th upgrade | Ice chips and sparks on every hit |
| 9 | 100 owned | Legendary: the Abyss Drill, a fortress rising into a giant spiralling drill |
| 10 | 5th upgrade | Diamond bits with a crystal trail: a Masterwork |

**Upgrade parts per building.** Every building's five upgrades follow the same pattern: a better working part, then lights, then a moving extra, then a hit effect, then a signature flourish that completes the Masterwork.

| Building | 1st: better part | 2nd: lights | 3rd: moving extra | 4th: hit effect | 5th: signature |
| --- | --- | --- | --- | --- | --- |
| Ice Pick Post | Steel pick heads | Lantern on the post | Spring that bounces with each swing | Ice chips | Diamond picks with a frost trail |
| Heat Lamp | Brighter bulbs | Orange beacon | Turning reflector | Heat shimmer and sparks | White-hot sun bulb with light rays |
| Chisel Mill | Steel chisels | Lamps on the frame | Faster wheel with splashing water | Chips and sparks | Crystal chisels and glowing water |
| Ice Drill | Steel bits | Warning lamps | Gears and steam | Chips and sparks | Diamond bits with a crystal trail |
| Wrecking Crane | Spiked steel ball | Cab lights and beacon | Swinging counterweight and pulleys | Shockwave ring on impact | Molten ball with a lava trail |
| Flamethrower Turret | Steel nozzles | Pilot lights | Rotating turret and fuel gauges | Blue-hot flame | White-purple plasma flame |
| Lava Pump | Reinforced hoses | Warning lamps | Pumping pistons | Lava splashes | Lava fountain with glowing rocks |
| Sun Mirror Tower | Polished mirror | Beacon on top | Mirrors that turn to track the sun | Brighter beam with heat glow | Rainbow beam |

**Pet size.** A following pet's size (its height, or its length for a long one) grows with its rarity, so the rarest pets are enormous: a Common pet is 3 studs (about half an avatar), and Legendary and Mythic pets tower over the player: a Legendary is about 11 studs (two avatars), a Mythic 15 (almost three). Golden versions keep their size. Inside the ice the creature is shown filling about 60% of the block's height, and it pops to its follow size as it runs to the player (a Mythic grows out of its block).

| Rarity | Pet size |
| --- | --- |
| Common | x1 (3 studs) |
| Uncommon | x1.15 |
| Rare | x1.35 |
| Epic | x1.7 |
| Legendary | x3.6 (about 11 studs) |
| Mythic | x5 (15 studs, almost three avatars) |

**Living with giant pets.**

- Legendary and Mythic pets follow off to the sides of the player and slightly ahead, never across the camera's view of the player or of their ice block; your own turn with your camera, so they stay at the sides however you turn it. Smaller pets follow in an arc behind. Each pet is spaced by its real footprint (wings and tails included), so none overlap, and the group moves and turns as one. They never stand on or in an ice block or inside the plaza's props (boards, pines, the Christmas tree, the showcase tower), and nothing about a pet collides, so a pet never pushes or traps anyone.
- Every frame, any pet within a few studs of the camera disappears completely, and a pet between your camera and you or your ice block, or behind an open window, fades to mostly see-through, all of it evenly (its Santa hat too), and its light and sparkles go out until it comes back. The same goes for the creature in your rescue moment (it runs to your side, not onto you) and the creature frozen in your ice block, which also turns see-through, without its frosty outline, while any window is open (the window's blur would otherwise leave it a sharp black shape).
- The flying and floating ones (Frost Wyrm, Blizzard Phoenix, Aurora Kitsune) hover above the snow and gently flap or drift; the Glacier Titan stomps, with a small snow puff on each step (effects on only). Each has its own idle animation.
- Rarity effects on the pet: Legendary pets glow a soft amber with drifting embers; Mythic pets have a slowly shifting rainbow aura and leave sparkles behind them. Reduced effects drops the particles.
- Other players' giant pets lower their detail beyond about 80 studs (no effects or animation, only their eyes glowing), and the reduced-effects rules still apply.

**Masterwork.** At detail 10 a building becomes a Masterwork: a soft sparkle aura, an idle animation between hits, a name plate with the player's name, and a star on its Build card. A Masterwork also deals +10% damage (a starting value for the economy simulation), so maxing a building is worth chasing.

**Showing it.**

- Each new detail point pops onto the building with a puff and a short camera nudge, the same moment as a first purchase.
- Build cards show the detail level as ten small pips, so players can see what's next ("3 more upgrades to Masterwork").
- Order matters only for timing: the two tracks can be filled in any order, and the model always shows whatever has been earned.

**How it's built.** Each building is one structure model per count milestone (5 per building, as before) with named attachment points. Each upgrade is a small part set that snaps onto those points, so the tracks combine automatically without a model for every combination. Lights, moving parts and particles run on the client; other players' plots show structure, lights and the aura's glow but skip particles past 70 studs, and the reduced-effects setting turns all particles off.

## Effects and auras

Each building's aura is its main appeal, and it grows with every tier, up to the dark tower. Every building has one colour from its first station to its dark tower (the Ice Pick Post icy cyan, the Heat Lamp violet, the Chisel Mill toxic green, the Ice Drill deep electric blue, the Wrecking Crane electric yellow, the Flamethrower Turret crimson red, the Lava Pump molten orange, the Sun Mirror Tower gold and orange fire), so a plot reads as eight colours from across the map, by day, at pink dusk and at night. The tier 1-4 models keep their own look; the aura round them is what players notice.

| Tier | The aura (in the building's colour) | On every hit |
| --- | --- | --- |
| 1: Scrappy | A thin glowing ring on the ground round the station, on a dark band in its own deep colour so it reads on snow by day | A spray of sparks and a puff of dust |
| 2: Workshop | A brighter ring, glowing seams across the plinth from the station to the ring, embers drifting up, a small light | Sparks and dust |
| 3: Frost-tech | An energy field: a bright ring and seams, glowing lines rising up the station, sparks rising from the ring, small motes orbiting the station, a pulsing light; the glow breathes | Sparks, ice chips and a ripple of light |
| 4: Enchanted | A strong aura: a glowing shell (a dome of light round the station), more lines and seams, runes orbiting it, a hard light pulse, and the first wisps of dark energy creeping in at its foot, a hint of the tower to come | A rune flash, sparks and a ripple of light |
| 5: Legendary | A dark tower (below): swirling dark purple clouds and crackling lightning round the top, rock shards orbiting it, glowing cracks that pulse, a ground ring, at most one real light, and a faint beam into the sky so it shows from the plaza (the glow keeps it readable at night and in pink dusk), all but the clouds in the tower's own accent colour; with reduced effects no particles or lightning, the glow, ring and beam stay | A big burst and a small shockwave ring in its accent |
| Masterwork | A last burst of intensity: the ring wider and brighter, more of everything, and a golden sparkle aura and floating gold motes on top; a dark tower's storm grows stronger (more clouds and lightning) | Gold sparks mixed into every hit |

- **Every hit:** the aura flares (its ring, seams, lines and shell brighten for a moment) and the light flashes, each time the building attacks the ice (with its attack, "How each building attacks" under Buildings in detail; the hit effects above play at the station as the attack sets off, the attack's own bursts where it lands).
- **Every upgrade:** each of the 5 building upgrades makes the aura a step stronger: a brighter, wider ring and glow, more and bigger particles, a brighter light. A Masterwork is the last step.
- **The dark energy:** the Enchanted tier's dark wisps are the first sign of the dark tower; at the Legendary tier the building becomes one.

**Signature auras for the Legendary forms.**

| Building | Legendary form | Signature aura |
| --- | --- | --- |
| Ice Pick Post | Shadow Spire | Dark clouds swirling below its crystal crown, crackling lightning, orbiting rock shards and a faint beam into the sky, in icy cyan |
| Heat Lamp | Void Lantern | Dark clouds swirling below its lantern, crackling lightning, orbiting rock shards and a faint beam into the sky, in violet |
| Chisel Mill | Doom Mill | Dark clouds swirling below its sails, crackling lightning, orbiting rock shards and a faint beam into the sky, in toxic green |
| Ice Drill | Abyss Drill | Dark clouds swirling below its drill, crackling lightning, orbiting rock shards and a faint beam into the sky, in deep electric blue |
| Wrecking Crane | Dread Crane | Dark clouds swirling below its cab, crackling lightning, orbiting rock shards and a faint beam into the sky, in electric yellow |
| Flamethrower Turret | Darkfire Turret | Dark clouds swirling below its brazier, crackling lightning, orbiting rock shards and a faint beam into the sky, in crimson red |
| Lava Pump | Shadow Forge | Dark clouds swirling below its crucible, crackling lightning, orbiting rock shards and a faint beam into the sky, in molten orange |
| Sun Mirror Tower | Eclipse Tower | Dark clouds swirling below its eclipse, crackling lightning, orbiting rock shards and a faint beam into the sky, in gold and orange fire |

**How it's built.** Effects are Roblox particle emitters, beams, trails and lights placed on each tier's named attachment points, all described in an `EffectsConfig` (per building and tier: emitter textures, colours, rates, sizes and lights). Particle textures (soft glow, sparkle, snowflake, ember, smoke puff, rune glyphs, star) are a small shared set uploaded to the group.

**Performance rules.**

- Effects run on the client only.
- Your own plot shows everything; other plots show particles at half rate within 70 studs, and beyond that only the glowing ring and glow (the aura's seams, lines and shell, and the light).
- Each plot has a particle budget: its particles alive at once (about 1,500); a plot over it turns all its particle rates down together. A maxed plot of Masterwork dark towers is about 1,400.
- At most one real light per building, and hit effects are capped per second so a fast tick doesn't flood the screen. The attacks add no real lights; their bursts on your block are capped at 8 a second (a burst's particles grow with the attack only up to 1.3 times), their marks at 8.
- The attacks: every building's on your plot in full; other plots' simplified (the motion and the flash) within 70 studs, none beyond; reduced effects keeps the motion, the flash and a few marks, no particles. On the busy-plot test (all eight dark towers, tapping 10 a second) they may cost at most 0.5 ms a frame on phones; over it, the particles are trimmed first, never the motion. Measured on 2026-12-15 (seven maxed dummy plots, night): about 0.45 ms of script, 0.15-0.2 ms of render CPU and 0.0-0.4 ms of frame time on both phones.
- Reduced effects keeps only the ring and the glow on every tier: no particles and no hit effects.
- Other players' stations show their upgrade parts only within 70 studs of you (and not with reduced effects): from the plaza, a busy server's maxed plots draw far fewer triangles and draw calls. Your own plot always shows them.
- Other players' Legendary stations further than 80 studs from the camera show their far version: the same station in two meshes and about a third of the triangles, the same look at that distance (55 studs with reduced effects; back to full detail 10 studs nearer, so nothing flickers). Your own plot always shows the full stations.
- A plot with all eight dark towers never fades them, so only its tallest tower (the highest building among the tallest) has the crackling lightning and the sky beam; the others keep their glow, cracks, clouds and light. From the plaza each maxed plot still reads as one tower reaching into the sky.
- An aura's ring, seams and shell are glowing parts, not particles, so like the lights they show at any distance (a far dark tower keeps them too) and every building reads from the plaza. A faded station keeps its ring and glow at about half strength (no shell, particles, light or flare).
- Ambient particles use saturated, slightly dark colours so they read on snow and a pale sky; glow (light emission) is kept for embers, runes and aura rings.
- The ice block's rarity auras follow the same rules: their particles (wisps, flames, embers, spiralling sparkles) by the plot and distance, while the ring of light behind the block and the Legendary rays are beams, so a rare block reads from across the plaza. Reduced effects keeps the ring and halves the particles, with no rays, flames or spirals.

## Upgrades in detail

Upgrades are one-time purchases in the Upgrades panel. There are three kinds: the tools (tapping, with Frost Touch), building upgrades, and ice upgrades. About 65 in all at launch.

**Tools** (tap power; each tier also changes the tool the player holds and how they swing it). 18 tools in five families that take turns, so each new tool feels different. Each tool unlocks at a block level in the current run (and is bought in order), so in the first run a new one comes along about every 2–3 minutes (13 of them by the rebirth) however fast the player taps; the deep tools (14–18) come in later runs: two in Layer 4, the top three in Layer 5 on the way into the Frozen Core. Damage, costs and levels come from the economy simulation (`tools/economy_sim.py`). At 4 taps a second, taps deal about 30% of the damage in Layer 1 and 15–20% after it (Frost Touch adds a few points from Layer 2); tapping faster helps, up to the server's 10 taps a second: the rebirth level comes at about 33.5 minutes at 4 taps a second, 29 with Auto Pick, 27 at 7 and 22.5 at 10 (with the group bonus).

| Tier | Tool | Family | Tap damage | Cost (crystals) | Unlocks | First bought (simulation, 4 taps/s) |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Wooden Pick | Pick | 1 | Start | – | – |
| 2 | Stone Hammer | Hammer | 2 | 50 | – | 0:16 |
| 3 | Copper Axe | Axe | 3 | 500 | Level 6 | 1:55 |
| 4 | Iron Pick | Pick | 10 | 2,500 | Level 8 | 2:50 |
| 5 | Steel Sword | Sword | 30 | 10,000 | Level 14 | 6:31 |
| 6 | Frost Spear | Spear | 60 | 25,000 | Level 18 | 9:52 |
| 7 | Gold Hammer | Hammer | 125 | 60,000 | Level 20 | 12:12 |
| 8 | Crystal Axe | Axe | 250 | 125,000 | Level 21 | 13:24 |
| 9 | Ice Drill | Spear | 400 | 200,000 | Level 23 | 16:19 |
| 10 | Diamond Sword | Sword | 600 | 400,000 | Level 25 | 19:36 |
| 11 | Flame Pick | Pick | 1,000 | 750,000 | Level 26 | 21:21 |
| 12 | Thunder Hammer | Hammer | 1,500 | 1.25M | Level 28 | 25:35 |
| 13 | Aurora Blade | Sword | 2,000 | 2M | Level 29 | 28:04 |
| 14 | Lava Axe | Axe | 50,000 | 100M | Level 33 | Run 2 |
| 15 | Starfall Spear | Spear | 250,000 | 2B | Level 37 | Run 4 |
| 16 | Comet Hammer | Hammer | 1.5M | 20B | Level 41 | Run 4 |
| 17 | Cosmic Pick | Pick | 6M | 200B | Level 45 | Run 5 |
| 18 | Starbreaker | Sword | 25M | 2T | Level 48 | Run 6 |

**Exclusive tools** (won from the daily calendar, see "Daily rewards"; outside the 18 tiers, kept forever: a rebirth never takes them). The **Frostfang Twinblade** (day 6: two curved ice fangs rising from one dark-steel hilt, glowing frost edges, frost mist, snowflakes and glints) swings as a sword, a little heavier than the Starbreaker; the **Aurora Scythe** (day 7: a long deep-violet handle with a crescent blade of aurora light cycling green, cyan, violet and pink, aurora motes and a ribbon) swings as an axe, heavier still. Held, one hits with the damage of the best tool owned this run, so it never makes a player weaker or stronger; buying a new tool keeps it in hand, now hitting with the new tool's damage. Both have auras as strong as tiers 11–18 and hits of their own; the golden and candy-cane skins don't apply to them. They sit first in the Upgrades window's Tools tab, in an Exclusive section (EQUIP, EQUIPPED, or "DAILY DAY 6/7" until won). Measured in the swing poses at their strike distances: the Twinblade meets the ice within 0.05 studs, its crossguard brushing the head's box (0.03) at the top of the overhead slash; the Scythe within 0.12 and 0.10 clear of the body.

How each family swings. Every swing starts from the family's ready hold (the tool half raised; the arm holds it there while the tool is out) and is a wind-up in which the chest opens and leans back a little (never a forward curl), a fast strike to the contact with the arm nearly straight (the elbow at most 10°) and the tool on the ice's surface, a small rebound, then an eased return to exactly the hold. Standing still, the hips and legs join in: the pelvis turns away at the top of the wind-up and back into the hit, the knees drop into the contact and the feet stay planted; walking, the legs keep walking. At tier 1, the contact comes 60–90 ms after the click:

| Family | Contact | Arc | Torso: back at the wind-up / forward at contact | The move |
|---|---|---|---|---|
| Pick | 75 ms | 165–175° | up to 12° / 6° | an overhead strike, then diagonals from the left and from the right in turn, arcing from the shoulders |
| Hammer | 90 ms (a 20 ms hang at the top) | about 180° | up to 15° / 8° | a slam from high behind, then one from over the right shoulder; a stronger camera nudge and a chunkier burst of ice chips |
| Axe | 70 ms | about 145° | up to 4° (turned 22° away) / 5° | diagonal chops turning from the hips, alternating from over the left and the right shoulder |
| Sword | 60 ms | 115–150° | up to 3° (turned 25–45° away) / 4° | a quick 3-hit combo turning from the hips (a sweep in from the right, a backhand from the left, an overhead) with a trail in the tool's colour during the slash |
| Spear (the spears and the Ice Drill) | 65 ms | about 20° | up to 6° / 7° | drawn back with the point kept on the ice, then a straight thrust (chest high, then low); the drill's bit spins on the hit |

The bigger tools swing with more weight, never a different move: from tier 1 to tier 18 each tier's swing is a step heavier than the last (its weight w = (tier − 1) / 17; the exclusive tools a little past tier 18). It plays slower (up to 1.55x at tier 18: the pick's contact from 75 ms after the click to 116, the hammer's from 90 to 140), stops longer at the hit (up to 1.7x), nudges the camera harder (up to 2.5x; none with reduced effects), throws more and bigger chips (up to 1.8x as many, 1.4x as big), leaves a stronger smear and sounds deeper, and the swing itself blends, by w, into a heavier version of itself: a wind-up turning 8% further from the contact (the same contact, so the tool still lands on the ice; the torso kept inside its family's limits) and the hips turning and sinking half as far again. The hammers hang 20 ms at the top of the wind-up from tier 1. Tapping speed never changes, and fast tapping has a rhythm: a tap that comes before the swing's cancel window (its contact, the hit-stop, then 25 ms) waits there and the next swing blends in from the follow-through; from about 3 taps a second a swing plays a little quicker (at most 1.5x) so it reaches that window as the next tap comes; from 5.5 a second (until two taps come slower than 4 a second, or a pause) the family's fast chops take over: a pair of short chops, left and right in turn, 100 ms each with the contact at 55 ms and an 80° arc from the shoulders and chest (the spear: short jabs), each starting where the last one ended, so even at the 10-a-second cap every tap shows a strike and a contact. Every third chop is the accent: a longer stop (30 ms instead of 15) and a louder hit, volume only. The bigger tools chop a little slower when there's time (at most 1.2x longer), never too slow to keep up. The last chop of a run eases back to the hold. The hit's effects and sound come at the contact.

**The tools' look.** The buildings' smooth toy style, held with one grip per family. Every tool has its own shape, so a family's tools tell apart in silhouette alone, and tools get bigger and more dramatic as the tier rises: from about 0.85x the old size at the Wooden Pick to about 1.5x at tiers 16–17, the Starbreaker biggest of all (handles grow about half as fast as heads).
- Picks: the Wooden Pick is one sharpened point roped to a crooked branch; the Iron Pick a long double-ended pickaxe; the Flame Pick a swept blade with a crest of flame spikes and a flame hook behind; the Cosmic Pick a crescent moon with small planets and stars on a glowing orbit.
- Hammers: the Stone Hammer a lumpy boulder roped to a stick; the Gold Hammer a banded, flared mallet with gems and a crown finial; the Thunder Hammer a hexagonal war hammer with two lightning-bolt fins; the Comet Hammer a huge round head with a comet's tail sweeping back.
- Axes: the Copper Axe a small hatchet; the Crystal Axe a fan of crystal shards; the Lava Axe a huge jagged double-bladed battle axe with glowing rims and cracks.
- Swords: the Steel Sword short and straight; the Diamond Sword a broad blade cut like a gem; the Aurora Blade long, curving and wavy, with aurora ribbons winding up it; the Starbreaker a greatsword with a star guard and a star cut through the blade.
- Spears: the Frost Spear an ice leaf blade with icicles; the Ice Drill a hand drill; the Starfall Spear a trident with a star on its middle prong. A spear grows behind the hand, so its reach stays the same.
- The Starbreaker's wide blade narrows steadily from just above the guard to a sharp point; the Wooden Pick has a short stub point out the back of its head.
- Every strike still meets the ice's surface: standing against the ring round the ice, no tool goes more than about half a stud in, heavy swings included, and none passes through the avatar.
- **The held aura:** a player's tool shows their progress while they walk round, like the buildings' auras. Tiers 1–5 have none (plain materials). Tiers 6–10 a subtle one in the tool's theme (frost mist and snowflakes, gold glints, crystal sparkles, a frosty spray off the drill's bit, diamond glints along the blade) and a small hit effect of their own. Tiers 11–18 a strong one that grows with the tier: embers and a heat shimmer, crackling sparks with small arcs between the fins, drifting aurora light and a waving ribbon, dripping lava sparks and smoke, falling stars, a streaming comet tail, motes orbiting with the planets, radiant star rays and a pulsing glow; their glowing parts breathe and a soft light grows brighter from tier 11 to 18. The aura flares on every hit and on the "New tool!" moment. With the golden skin it turns gold; with the candy-cane skin it sparkles red and white. Their glowing edges, cracks and runes glow strongly enough to read on snow by day, and tiers 11–18 leave a ribbon trail behind the tool as it moves; walking doubles the particles, so a player's aura streams behind them. Your own aura shows whenever you can see your tool, close to the camera or not; it stops only while the tool overlaps your ice block (and the creature in it) on screen.

Tiers 1–10 are real materials, from wood to diamond; tiers 11–18 are magical, with a glow, a swing trail and a hit effect in their theme (fire, lightning, aurora light, lava, falling stars, comet fire, cosmic sparkles, and a big starburst for the Starbreaker). Each tier throws its own spark colour. Reduced effects keeps the tools and their glowing parts and drops the extra effects (particles, trails, lights, hits). Buying a tool shows a short "New tool! <name>" banner with the tool spinning in it (it waits its turn with the other banners and never blocks tapping), then the tool appears in the player's hand with a flash. The Upgrades panel's tool tile shows the next tool's icon, name, damage per tap and cost, and a Tools tab shows all 18: the ones owned this run, the next one, and silhouettes of the later ones.

**Choosing the tool you hold.** Every tool owned this run can be held: the Tools tab shows each owned tool's tap damage big ("30/tap") with an Equip button, and the one in hand says Equipped. The held tool is the tool for everything: its tap damage (taps and Auto Pick; Frost Touch still adds on top), its model, swing (and heavy swing), aura, hit effect, spark colour and trail; the golden and candy-cane skins apply to it. Buying a new tool puts it in the hand. The choice is saved; after a rebirth (which resets the tools) the best tool owned is held until the chosen one is owned again. The server checks every request (a whole tier, owned this run, at most one swap every 0.4 seconds).

**Frost Touch** keeps tapping worthwhile late in a run: each tier makes every tap also deal a share of the player's building damage per second.

| Upgrade | Effect | Cost (crystals) | Unlocks when |
| --- | --- | --- | --- |
| Frost Touch I | Taps add 1% of building damage/s | 50,000 | Own a Wrecking Crane |
| Frost Touch II | 2% | 5M | Own a Flamethrower Turret |
| Frost Touch III | 3% | 500M | Own a Sun Mirror Tower |

**Building upgrades:** five per building (40 in all). Each doubles that building's damage and adds its next upgrade part.

| Upgrade | Unlocks at | Cost |
| --- | --- | --- |
| 1st | 1 owned | Building base cost × 10 |
| 2nd | 10 owned | × 50 |
| 3rd | 25 owned | × 500 |
| 4th | 50 owned | × 5,000 |
| 5th | 100 owned | × 50,000 |

**Ice upgrades:**

| Upgrade | Effect | Tiers | Tier costs (crystals) |
| --- | --- | --- | --- |
| Bigger Burst | Rescue fountain worth 30 → 45 → 60 seconds of income | 2 | 5,000 / 250,000 |
| Crystal Yield | +10% crystals per point of damage, per tier | 3 | 20,000 / 1M / 50M |
| Fast Sled | The next block arrives 1 second sooner, per tier | 2 | 2,000 / 100,000 |

Upgrades reset on rebirth. Costs are starting values for the economy simulation.

## Pets

Every rescued creature becomes a pet. Equipped pets follow the player and add to their breaking bonus: every hit, from taps, Auto Pick and buildings, does that much more damage (and more damage drops more crystals). So freeing creatures is both how you collect and how you break faster. Wherever a pet's bonus shows (the Pets window, pet cards, the Book card, the equip message), it reads "+X% breaking" with a pick icon.

| Rarity | Breaking bonus when equipped | Glow through the ice |
| --- | --- | --- |
| Common | +5% | None |
| Uncommon | +12% | Soft green |
| Rare | +20% | Soft blue |
| Epic | +100% | Purple |
| Legendary | +200% | Pulsing amber |
| Mythic | +400% | Shifting rainbow |

The bonuses were set with the economy simulation when pets moved from crystals to breaking: the early rarities (what a first run equips) are small, so the first runs keep their pace, while the deep-layer rarities stay big, so later runs go deeper and rescue more. Epic went from +75% to +100% when the tiers became rarer per creature (`docs/ODDS_PROPOSAL.md`), then to +50% with the first run's guaranteed Epic (every first run equipped one at about 22 minutes, and +100% brought the first rebirth to 29 minutes), and back to +100% on 2026-12-16, the developer's call: the guaranteed Epic should feel like a big jump (since the fast rebirth it comes in run 2, after the first rebirth); Legendary and Mythic stayed, since most of them come from Mythic Blocks.

The chance of each rarity depends on the layer (see Glacier depth).

- **Pool:** 22 creatures at launch in one pool (4 Common, 4 Uncommon, 5 Rare, 5 Epic, 2 Legendary, 2 Mythic). A block first rolls its rarity (the layer's chances above), then one of that rarity's creatures found in the layer, each as likely as the others, so a rarity's new creatures share its chance. New creatures arrive in updates.
- **Equip slots:** 1 at the start, so only one pet follows the player and picking it is a real choice. Rebirth ranks add more (a 2nd slot at rebirth 3, a 3rd at rebirth 6, a 4th at rebirth 10), and two Robux passes add up to 3 more, for a maximum of 7. Equipped bonuses add together.
- **Inventory:** 50 pets, with an Equip Best button, a lock (a locked pet can't be deleted or combined away) and a delete button. With no pet picked, the delete button offers "Delete all below <rarity>": every pet of a lower rarity that isn't locked, equipped or Golden, after a confirmation.
- **A full inventory never loses a pet:** when a new pet arrives (a rescue, a Present Block, a bought Mythic Block, an advent door) and the inventory is full, the weakest pet that isn't locked, equipped or Golden makes room, lowest rarity first, and only if its rarity is the same as the new pet's or lower. A short toast with both pictures says so ("Made room: Snow Bunny → Frost Wyrm"), never over an open window. If nothing can make room, the new pet joins anyway, up to 5 pets over the limit (55); the Pets window then shows the count in red with "Too many pets" and the HUD a red "Too many pets!" pill just under the block bar until the player is back under 50. Only past 55 does the game wait: the block holds on its last sliver (crystals still drop) and the advent door stays closed until a pet is deleted.
- **Full warning:** from 45 pets a "!" shows on the PETS button and the count turns amber in the Pets window.
- **Auto-equip:** after a rescue the best pets are equipped automatically (on by default, off in Settings), once the tutorial is done (its "Equip your new pet" step still teaches equipping by hand) or from the player's 3rd rescue, even with the tutorial unfinished, so nobody plays with no pet. A toast says when the new pet is the one equipped.
- **Golden pets:** combine 5 of the same pet (the same creature AND variant) into a Golden version with double the bonus. While five copies of a pet could combine (not Golden, not locked; equipped ones count), a gold "!" bounces on PETS (the inventory warning comes first) and the first of them in the Pets window wears a "Golden ready" sticker. Locking a copy keeps the five and quiets the nudge.
- **Kept forever:** pets stay through rebirths.
- **Announcements:** a server-wide message when a Legendary or Mythic block arrives, so other players can come and watch the rescue.

## Variants

Every rescue also rolls a variant, so the reveal shows real, huge odds. The server rolls the creature as before, then the variant (one roll).

| Variant | Chance | Bonus multiplier |
| --- | --- | --- |
| Normal | the rest | x1 |
| Frosted | 1 in 25 | x1.5 |
| Crystal | 1 in 500 | x2 |
| Aurora | 1 in 10,000 | x3 |
| Prismatic | 1 in 250,000 | x5 |
| Celestial | 1 in 10,000,000 | x10 |
| Eternal | 1 in 1,000,000,000 | x25 |
| Absolute Zero | 1 in 10,000,000,000,000 | x100 |

- **Luck** multiplies every non-Normal variant's chance by the full luck multiplier (capped at x10), the extra taken from Normal. Variants roll on every block, Mythic Blocks and Present Blocks included (those without luck: their odds are fixed); the Mythic Block's info shows the variant odds too.
- **The bonus:** the variant multiplies that pet's breaking bonus (a Frosted Seal Pup: 12% x 1.5 = 18%); Golden doubles on top. Equip Best and auto-equip use the real bonus.
- **The real odds of a result** are the creature's odds (with luck) times the variant's (with luck), written with commas and words: "1 in 2,500", "1 in 50 million", "1 in 4 quadrillion".
- **Inventory:** from Crystal up a pet is never removed to make room or by "Delete all below" (like a locked pet); Frosted behaves like Normal. A Golden combine needs 5 of the same creature and variant.
- **Looks** (every pet, the four giants included, with the pet effect rules: others' at half rate nearby, none far away, far versions plain; reduced effects keeps the colour and drops the particles): Frosted a frost-white sheen and a few sparkles (the four mesh giants, whose colours are in their meshes, wear a see-through frost-white shell over their whole body instead, with bigger, more sparkles that read on snow by day, so Frosted is clearly frosty on them by day and at night); Crystal translucent ice-blue; Aurora slowly shifting green, teal and purple; Prismatic a cycling rainbow; Celestial deep blue with drifting stars and a halo; Eternal radiant white-gold with light rays; Absolute Zero black ice with blue flame wisps and a frost aura on the ground. A variant badge on pet cards, the Pets window, the reveal and the rescue banner, and its name before the pet's ("Crystal Snow Bunny"). The Pets window can filter and sort by variant.
- **Announcements:** Aurora and rarer to the whole server ("Kim found an AURORA Seal Pup! 1 in 80,000"), Celestial and rarer to every server, in the announcement style, never over an open window.

## Titles

Every rescued pet also rolls a cosmetic **title**, after its creature and its variant, so the reveal's "1 in X" is the real odds of the exact result (creature x variant x title). A title changes nothing else about the pet: no bonus, no look. Names read title, variant, creature: "Sleepy Snow Bunny", "Royal Frosted Seal Pup".

| Title tier | Titles | Each title |
|---|---|---|
| Common | Sleepy, Brave, Fluffy, Frosty, Shy, Bouncy, Chilly, Snug, Curious, Sparkly, Cheerful, Cozy, Jolly, Gentle, Happy, Playful, Silly, Sneaky, Speedy, Tiny, Chubby, Fuzzy, Giggly, Grumpy, Hungry, Merry, Nimble, Plucky, Puffy, Snowy, Sunny, Wiggly, Zippy, Clever, Dreamy, Breezy, Bubbly, Cuddly, Daring, Wobbly, Peppy, Toasty | the rest, shared equally: about 1 in 42 each (99.37% together) |
| Rare | Royal, Noble, Heroic, Majestic, Valiant, Radiant | 1 in 1,000 |
| Epic | Ancient, Fabled, Enchanted | 1 in 10,000 |
| Mythic | Divine, Primordial | 1 in 1,000,000 |

- **The roll:** the server rolls it with the block (`CurrentBlock.Title`), after the creature and the variant, on every kind of block (Mythic Blocks and Present Blocks too). Luck multiplies every Rare, Epic and Mythic title's chance by the full luck multiplier, like the variants, the extra taken from the Common titles; a Mythic Block, a Present Block and the first run's guaranteed Rare roll without luck. The whole table adds up to 100%. No title reuses a rarity or variant name. A title that is already a word of the creature's name is never rolled for it (no "Snowy Snowy Owlet"): the other titles of its tier share its odds, so every tier keeps its listed total, and that creature's "1 in X" uses its own title odds (the roulette's candidates follow the same rule).
- **The number:** "1 in X" everywhere = creature odds x variant odds x title odds, with luck, as rolled (see The ice block, "1 in X"). Every roulette candidate has a title too, rolled like the real roll's, and shows its own creature x variant x title odds; the landing is the real result with its real title.
- **What the excitement follows:** the full or quick reveal, the luck ladder, the grand reveal and the announcements keep using the creature x variant odds only, so common rescues stay quick. Exception: a Mythic title is announced to the server like an Aurora variant, and climbs the ladder by its own odds (1 in 1,000,000: "Insanely Lucky!").
- **Where names show:** the reveal (each roulette step's title as a small word under its "1 in X", the name, and a "ROYAL TITLE" line), the rescue banner, pet cards and the Pets window, and the Creature Book (each entry's rarest Rare-or-better title rescued, saved in `BookTitles`). A Rare-and-up title has a small sticker in its tier's colour.
- **Inventory:** Rare titles and up are protected from make-room and "Delete all below" (like Crystal and up). Golden combines ignore titles (five of the same creature and variant); the Golden pet keeps the rarest title of the five. The Pets window sorts by title (SORT: TITLE) and filters TITLES+ (Rare and up).
- **Showing the odds:** the Luck panel's TITLES tab lists every tier's odds per title, without luck and with it; the Mythic Block's INFO lists every title and its odds (a paid random item: every outcome).
- **Analytics:** custom event `TitleRolled` (value = the tier: 3 Epic, 4 Mythic).
- Old pets saved before titles have none and show their plain name.

## Creature roster

Twenty-two creatures at launch: cute and fantasy snow animals, from today's and from the ice age. Each creature first appears in a set layer and keeps appearing in every layer below the floor.

| Creature | Rarity | First found in | Look |
| --- | --- | --- | --- |
| Snow Bunny | Common | Fresh Snow | Round white bunny with fluffy earmuff ears |
| Penguin Chick | Common | Fresh Snow | Grey fluffball with a tiny orange beak |
| Frost Mouse | Common | Fresh Snow | Pale blue mouse with an icicle tail |
| Puffin Pal | Common | Fresh Snow | Puffin with a frosty striped beak |
| Arctic Fox Kit | Uncommon | Fresh Snow | White fox cub with a blue tail tip |
| Seal Pup | Uncommon | Fresh Snow | Round white pup with big dark eyes |
| Snowy Owlet | Uncommon | Fresh Snow | Big-eyed owl chick with frosted feathers |
| Ice Hedgehog | Uncommon | Fresh Snow | Hedgehog whose spikes are icicles |
| Polar Bear Cub | Rare | Blue Ice | Chubby cub wearing a scarf |
| Glacier Otter | Rare | Blue Ice | Otter floating on its back, holding a snowflake |
| Narwhal Calf | Rare | Blue Ice | Round baby narwhal with a swirly ice horn that floats along |
| Frost Turtle | Rare | Ancient Ice | Turtle with a shell of ice crystals |
| Snow Leopard Cub | Rare | Ancient Ice | Fluffy spotted cub with a big curly tail |
| Mini Yeti | Epic | Ancient Ice | Small shaggy yeti with a big grin |
| Crystal Stag | Epic | Ancient Ice | Fawn with glowing crystal antlers |
| Woolly Mammoth Calf | Epic | Ancient Ice | Shaggy baby mammoth with icy tusks and a snowflake mark on its forehead |
| Ice Wolf Pup | Epic | Crystal Ice | Silver wolf pup with glowing blue eyes |
| Frost Griffin | Epic | Crystal Ice | Half snowy owl, half lion cub, with crystal-tipped wings |
| Frost Wyrm | Legendary | Crystal Ice | Full-grown armoured ice dragon with huge crystal-membrane wings, frost horns and glowing blue eyes |
| Blizzard Phoenix | Legendary | Primordial Ice | Huge bird of icy flame with spread wings of layered feathers and a long blazing tail |
| Aurora Kitsune | Mythic | Primordial Ice | Snow-white nine-tailed spirit fox, its fluffy tails sweeping up and back in northern-lights green, teal and purple to glowing white tips, soft aurora markings, a glowing crest |
| Glacier Titan | Mythic | Primordial Ice | Towering ice golem with crystal shoulders, a glowing core and heavy fists |

- **Models:** 22 stud-voxel pets. The 18 smaller ones are built from parts; the four Legendary and Mythic ones are mystical creatures at the scale and detail of a top simulator's thumbnail (many small shaded blocks, layered parts, highlights and glowing details), each one light mesh model. Golden versions reuse each model in gold, so no extra models.
- **Saved ids that differ from the name** (renamed creatures keep theirs):

| Creature | Saved id |
| --- | --- |
| Frost Wyrm | FrostDragonHatchling |
| Blizzard Phoenix | SnowPhoenix |
| Aurora Kitsune | AuroraFox |
| Glacier Titan | SpiritWhale |
| Woolly Mammoth Calf | MammothCalf |

- **Silhouettes** use the same model, coloured one dark shade, inside the ice.
- **Updates** add creatures per layer, and new layers bring their own.

## The Creature Book

The Creature Book is the long-term goal: every creature in the game, shown as a dark silhouette until the player rescues one. It is kept through rebirths and gives permanent rewards for filling it. Like pets, its page bonuses are breaking bonuses: every hit does that much more damage (and so drops more crystals). The Common and Uncommon pages give +3%, set with the economy simulation so the first rebirth stays at 33–37 minutes.

[Concept image in the Claude doc: Creature Book: a completed Common page and an Uncommon page with two creatures found, one marked New, and two silhouettes\]

- **Pages:** one page per rarity, plus a Golden page. Each entry shows the creature, its first layer, how many have been rescued, and a "New!" badge until its page is opened (a new Golden version gets one on the Golden page). The book opens on the page with something new, and a new entry's silhouette fills in with colour the first time it's shown.
- **"Added to the Book" moment:** the first time a creature is freed (and the first time its Golden version is made, in gold), after the rescue banner a card with its picture and name, framed in its rarity colour, pops into the middle of the screen; a NEW! sticker stamps onto it with the new-creature ding, and after about a second it shrinks and flies along a curve into the BOOK button, which bounces, flashes and counts its % up. A rescue that completes a page follows it with a short "Page complete!" flourish (the page's reward) and the book-page sound. It never blocks play: tapping and walking carry on, a tap on the card skips to the fly-in, several new creatures queue up, and the rescue banner, the card and the server's announcement toast take turns so each is readable. Reduced effects keeps the card and the fly-in and drops the sparkles.
- **Hints:** a silhouette entry tells the player where to look ("Found in Ancient Ice or deeper").

| Page completed | Permanent reward |
| --- | --- |
| Common (4) | +3% breaking |
| Uncommon (4) | +3% breaking |
| Rare (5) | +10% breaking |
| Epic (5) | +12% breaking and a frosty name-tag border |
| Legendary (2) | +15% breaking and a golden name-tag border |
| Mythic (2) | An aurora trail behind the player |
| Golden (all 22) | The title "Ice Keeper", a golden skin for whatever tool the player holds and +10% luck |

Completion shows as a percentage on the book button, and the leaderboards in the plaza include creatures rescued.

## How buildings, upgrades and pets look

Everything a player buys shows up in the world: buildings around the ice, upgrades on the buildings and the player's tool, and pets following the player.

**Buildings.** The plot has eight fixed building pads in a ring around the ice, one per type, so it never gets crowded. Small buildings sit close (the Ice Pick Post right at the base) and big ones sit further out or tower above (the Lava Pump, the Sun Mirror Tower). The first copy of a type rises out of the snow with a puff while the camera nudges toward it. More copies add a "×37" badge instead of more models, and the station grows at milestones:

| Owned | Ice Pick Post station |
| --- | --- |
| 1 | One post |
| 10 | Three posts |
| 25 | Five posts on a stone base |
| 50 | A bigger base with a gear on top |
| 100 | A golden base |

Every hit makes the ice shudder and pops a few crystals. Animations speed up with the number owned, up to a cap, so a richer plot looks busier.

Once a player owns the next building up, the older station shrinks and blends into the scenery (the Ice Pick Posts become a fence around the ice). The building they are working on now stays in the spotlight.

**Upgrades.**

- **Tap power** upgrades the tool the player swings on every tap: 18 tools in five families, from a Wooden Pick to the Starbreaker, each with its own swing and spark colour.
- **Building upgrades** give the building better parts (a stone pick head, then iron, then gold; a hotter flame), change its hit sparks, and add a star to its badge.
- **Ice upgrades** make the rescue burst bigger and turn the crystals from white to blue to gold.
- **Rebirths** give a rank title and colour on the player's name tag ("Rebirth 7"; other players see it, your own is hidden for you so it never covers your ice) and change the colour of the plot's border.

**Pets.** Pets are the only animals in the game, and they follow the player everywhere. They hop when the player taps, cheer when a creature is freed, and each has its own idle animation. They are the random, fun part of the game: you never quite know what the next block holds.

**Progression at a glance.** Four things show how far a player has come, so buildings don't have to carry it all:

| What | How it shows progress |
| --- | --- |
| The ice block | Gets bigger with each level and turns into a new kind of ice at every layer. It is the centre of the plot, so it is seen first. |
| The tool | 18 tools from a Wooden Pick to the Starbreaker, each swung its own way, with matching sparks on every tap. Players carry it everywhere. |
| Pets | Rare, Golden and Mythic pets following the player are the main way to show off. |
| Rebirth rank | A title and colour on the name tag and a plot border colour. |

The ice block shows how far you have come, buildings show what is earning for you now, and the tool and pets are what you show off while walking around.

**Menus.** Picture-first: big pictures and big numbers, few short lines. Each building card in the Build panel leads with the building's picture, its name, the number owned in big numbers ("×12"), the breaking it does each (a pick icon and "8/s each"), a bar for its share of income, its detail pips and the price on the buy button. Locked buildings show only a dark silhouette and the price until the player is close to affording them. Upgrades are a grid of square tiles sorted by price, dimmed until affordable, each a big picture and a big number ("30/tap", "×2", "+10%", "−1 s", "45 s") with the name small under it and the price on its button; later tools show as silhouettes with their price, and the Owned tab shows an empty crate ("Nothing yet") before the first purchase. On a short screen the tiles get compact so a whole row and its buttons show. Buying flashes the card and puffs the station in the world at the same moment.

## Plot and map layout

Each plot is a 100 × 100 stud square of snow with the ice block in the middle, eight building pads in a ring, and an open front facing the plaza. Small buildings sit at the front, big ones at the back, so a maxed plot looks impressive from the plaza.

[Concept image in the Claude doc: Plot layout: the ice block in the centre, eight numbered building pads, the fence of old ice pick posts and the open front toward the plaza\]

**The plot** (positions in studs from the centre of the ice; +Z is the open front toward the plaza):

| Pad | Building | Position (X, Z) | Pad size |
| --- | --- | --- | --- |
| 1 | Ice Pick Post (becomes the fence ring) | (+24, +38) | 8 |
| 2 | Heat Lamp | (−25, +38) | 8 |
| 3 | Chisel Mill | (−40, +18) | 10 |
| 4 | Ice Drill | (−40, −12) | 10 |
| 5 | Wrecking Crane | (−25, −38) | 12 |
| 6 | Flamethrower Turret | (0, −42) | 12 |
| 7 | Lava Pump | (+26, −39) | 14 |
| 8 | Sun Mirror Tower | (+40, −9) | 16 |

- **Ice block:** 14 studs tall at level 1 (about 2.5 avatars), growing to 20 studs by level 50. It sits on a raised frozen stage (cracked ice tiles on a snowy rim, small crystals at the corners) so it's visible over the fence.
- **Tapping spot:** the open area in front of the ice, where the player usually stands with their pets.
- **Border:** a low wall of rounded ice blocks with snow on top, open at the front; its base trim (and the gate's) shows the player's rebirth colour.
- **Entrance gate:** a carved ice gate over the open front: chunky ice pillars with snow caps, a frosted lintel with icicles and a snowflake medallion, its beam 20 studs up so the ice stays in view beneath it from the plaza and the path.
- **Name boards:** the owner's name, always shown, on two wooden boards standing on the front walls beside the gate (low and to the side, so from the plaza they never sit behind the HUD's block bar at the top).
- **Ground:** snow terrain with a few low drifts against the walls, flat ice patches, and a trodden footpath from the open front to the ice, all clear of the pads.
- **Building badges:** small, and shown only near the building or while the player is in (or looking at) their own plot; never over the HUD's block bar at the top centre. A dark tower's badge and its Masterwork name plate stand in front of its walls, over the gold plate at its foot.

**The map.**

- **Plaza** in the centre: the spawn point, the Ice Comet's landing spot (its crater appears when one lands), three leaderboards, the codes board, the daily and group reward chests, and a snow garden of pines, drifts and ice crystals. There is no sign with the game's title over the spawn (the welcome arch was removed on 2026-11-30).
- **The showcase dark tower:** a full-size Eclipse Tower with all its effects and upgrade parts, on a dark stone plinth just beyond the plaza's edge, in the gap between two plots' paths in front of the spawn (behind a leaderboard; clear of every path, the Christmas tree and the comet's crater). A sign in front shows the Build icon and "Build your own!". It belongs to nobody (no name tag or owner). Why: a player's first dark tower takes hours (run 6-7, about 3 hours of play: `docs/economy_sim_2026-12-02_tiers.txt`), so this shows every new player what 100 copies of a building become.
- **Plots:** eight plots in a ring around the plaza, each with its open front facing the centre, so players see other players' ice glowing as they walk around.
- **Getting to your plot:** a glowing arrow and a short path lead from spawn to the player's plot; the PLOT button in the HUD menu teleports them back: the server checks they have a plot and a live character (at most once every 3 seconds), streams their plot in, and puts them in front of their ice block at their tool's strike distance, facing it (see Reach), with a poof of snow where they leave and arrive (none with reduced effects). On a phone the camera then frames the whole block, and the creature in it, between the block bar and the PLOT button, with the avatar's head below the creature (the camera looks a little above the avatar until they walk away); your own plot's entrance arch fades while the camera is past it. PC keeps its usual view.
- **Around the ring:** a snowy winter world with no visible grid: frozen ponds between the plots, snowy hills with clumps of snowy pines beyond them, big hazy mountains on the horizon and a sky that follows the day-night cycle. Nothing stands between the plaza and any plot's open front.
- **Light: a day-night cycle of three looks**, day → pink dusk → night → day, each fixed while it lasts (no gradual blending): day 8 minutes, pink dusk 6, night 6 (a 20-minute cycle). At a switch the screen dims and comes back in about 2 seconds, and the sky changes with it.
  - **Day** (a winter afternoon): bright and clear, a blue sky with a few white clouds, crisp white snow, soft blue shadows, a warm sun higher and less orange than the sunset's.
  - **Pink dusk** (the favourite look): the sun low behind the mountains throws long, soft shadows; sunlit snow is pink and peach with a soft, gentle sun; the shadows are a cool blue-violet. The sky runs from deep orange at the horizon through pink and violet to dusky blue overhead, with a few lit clouds and a big soft sun, and a warm haze makes the distant mountains glow.
  - **Night**: moonlit and blue, never too dark to play. A deep blue sky with stars and a big moon, and slow, soft northern lights (green and teal with a touch of violet) rippling across the sky; the snow is pale blue in the moonlight. The rarity glows, auras and building effects shine more.
  - The lamps at the plot gates, the leaderboards and round the plaza, and on every plot by its gate and its stage, light up for dusk and night and go off by day. Every layer's block keeps its own colours in every look (Fresh Snow an icy blue-white, Blue Ice clearly blue, Ancient Ice deep blue...), with its creature, outline and eyes clear; name boards, the plaza boards, tools, sparks, pets and the UI stay readable.
  - Everyone in a server sees the same look and switches together: the server only says when its cycle started (a new server starts at a random point in the day), and each player's game works out the look itself. The Settings switch "Day/night cycle" (on by default) keeps that player's light fixed on the pink dusk when off. Every value is in one config (`LightingConfig`: the three looks, the lengths, the fade, the aurora, the lamps). The debug menu sets the look or a fast cycle (the whole cycle in about 2 minutes) for the whole server.

## World dressing

The plots and the plaza should feel full and alive, not like props on a flat snowfield. Everything here is decoration: no rewards, no new physics, and nothing anyone has to walk round where they need to go. Nothing stands on a path, in a gate, on the ring round the ice, on the tapping spot or a build pad, or in front of the leaderboards, the codes kiosk, the daily and group chests, the snow garden (where the VIP lounge stood), the spawn, the tree, the comet's crater or the showcase tower; a spec checks every placement. It is all built by code from one config (`WorldDressingConfig`): plain parts in few colours, shapes reused, the far things a few big parts, the moving things drawn by each player's game near its camera only, so phones stay smooth.

- **Your best pets wander in your plot.** Up to 5 of your best pets that aren't following you (the strongest first) walk, rest and play (a little cheer) round your ice, left, right and behind it, never on the tapping spot, the footpath, the ring or a pad. Everyone near your plot sees them. At most 24 wander in a whole server (with more players each plot shows fewer), each player sees at most 20 at once (10 on a phone or with reduced effects), the nearest plots first and their own always, and none from a far plot (170 studs, 95 on a phone).
- **The Hall of Fame:** at the plaza's edge behind the spawn, between the paths to the first two plots, three ice statues of this server's top players, one per leaderboard (most crystals ever, most rebirths, most rescues): their strongest pet carved in frosted ice (up to 9 studs tall and 7 across, so it reads from across the plaza) on an ice pedestal 3.3 studs high, with the board's name and theirs. It changes when the top player changes (checked every 10 seconds); with nobody yet, "Be the first!".
- **A teaser on the horizon:** a huge creature nobody has met yet, frozen inside a glacier beyond the hills: a smooth, rounded glacier wall with a giant horned serpent clearly visible coiled inside its clear ice, its head and glowing eyes turned toward the plaza, a thin mist along its foot. Seen from the plaza and the plots. A low-poly mesh made in Blender and uploaded as the group's model.
- **Build pads:** an empty pad has a frosty outline with a frost crystal at each corner, and on your own plot the next building's pad (the cheapest not built yet) shows a faint, slowly breathing ghost of that building. A built pad gets snow drifts behind it and a little lantern each side.
- **Wildlife:** penguins belly-sliding down a path now and then and waddling off, snow bunnies that hop away when you come close and come back when you've gone, a seal on an ice floe on one of the frozen ponds, and a few birds circling high over the plaza. Near the camera only.
- **Ambient motion:** gentle snowfall round you (lighter on a phone, none on a phone with reduced effects), gusts of wind blowing powder off the drifts, smoke from the igloo village's chimney, steam from the cocoa pot, twinkling fairy lights, lanterns that glow at dusk and night; the aurora at night is the day-night cycle's.
- **Ground:** every path is packed snow from the plaza to its plot's gate, a little darker and smoother than the snow round it, with a trodden middle, soft edges, low snow banks along both sides and footprints along some of them; trails of footprints and sled tracks across the snow, patches of blue ice, drifts against the plots' walls and snow-capped rocks in the gaps. Flat things lie on the snow; nothing to trip on.
- **Little scenes** in the gaps between the paths beyond the plaza, instead of single props: a pickaxe stuck in a rock, a woodcutter's camp, supply crates with a sled leaning on one, a grove of pines, a snowman and his sled, rocks with ice crystals.
- **A frozen pond in the plaza**, near its middle, between the tree and the third leaderboard: a big sheet of blue ice with a snowy rim, reeds, an ice-fishing hole and a pair of skates. You walk over it on the snow; nothing slides. Beside it, on its outer rim, a little scene: a hot cocoa stand with a steaming pot and twinkling lights, two benches looking over the ice and a snowman, clear of the boards and of the ways from the spawn and the tree to the paths.
- **The skyline:** an igloo village on the hills with a hut whose chimney smokes, a ridge of rounded, layered ice cliffs with snow on every ledge, a frozen waterfall down a rounded rock cliff (bulging ice columns, icicles along the lip, a frozen pool) and an observatory on a mountain top, so the horizon isn't bare dunes. The cliffs and the waterfall are low-poly meshes made in Blender and uploaded as the group's models.
- **The seasonal set:** the props that belong to one event (Christmas: the tree and its ornaments, the candy canes, presents and decorated pines, the ribbons, the plots' string lights and wreaths, and the cocoa stand's festive lights and wreath) show only while the set is on AND its event is on. One switch in the config (`WorldDressingConfig.Seasonal.On`) takes them all down for the January update, whatever the event's switch says; the debug menu switches it for one test server.

## Rebirth

A rebirth resets the run in exchange for Frost Cores, which add 5% crystals each, forever. Every rebirth gives 6 of them, plus a cube root of the crystals earned in the run:

```latex
\text{Frost Cores earned} = 6 + \left\lfloor \sqrt[3]{\text{crystals earned this run} \div 1{,}000{,}000} \right\rfloor
```

A 10-minute first run earns well under a million crystals (no core from the cube root), so the 6 keep it a felt boost: the first rebirth gives 6 Frost Cores, +30% crystals, as much as the 36-minute first run's cube root gave before the fast rebirth. Later runs earn far more: about 10 cores from run 2, 28 from run 3, 80 from run 4, 250 from run 5 (the simulation, 4 taps a second).

| Lost on rebirth | Kept |
| --- | --- |
| Crystals, buildings, upgrades, block level | Pets, Frost Cores, rebirth rank, Robux items |

A Mythic Block bought with Robux counts as a Robux item: one already on the mound stays there through a rebirth (with level 1's HP in the head start), and any still waiting keep waiting. An ordinary block is rolled again.

**Goal on the HUD:** the block bar's level badge shows how deep you are; once a rebirth is ready (the first at level 19, each later one deeper: see When), a red "!" alert, gently bobbing, sits over the corner of the Rebirth menu tile. The Rebirth window shows the rest (the level bar to this rebirth's level, the Frost Cores it gives).

**When:** the first rebirth is ready once the player reaches level 19 (Blue Ice), about 10 minutes into the game, and each rebirth after it needs a deeper level, so every run goes further than the one before (`RebirthConfig.RequiredLevelFor`; the times are the economy simulation's, 4 taps a second, `python tools/rebirth_pacing.py`):

| Rebirth | Level needed | Where | The run before it |
| --- | --- | --- | --- |
| 1st | 19 | Blue Ice | about 10 minutes (6.5 at 10 taps a second, 8.6 with Auto Pick) |
| 2nd | 32 | Crystal Ice | about 15 minutes; the first Epic comes in it, about 20 minutes into the game (the 6th block from level 21 at the latest) |
| 3rd | 44 | Primordial Ice | about 26 minutes |
| 4th | 59 | Frozen Core | about 28 minutes; the Frozen Core (level 51) opens at rank 3 and is reached in it, about an hour into the game |
| 5th | 70 | Frozen Core | about 37 minutes (it starts with rank 4's free Mythic Block) |
| 6th | 73 | Frozen Core | about 29 minutes (rank 5's free Mythic Block) |
| 7th | 76 | Frozen Core | about 37 minutes |
| Each after | 2 more than the one before (78, 80, ...) | Frozen Core | about 35–60 minutes (runs 8–12), then longer: about 77 minutes to level 88, 96 to level 90 |

The steps shrink to 3, then 2 levels after the fifth rebirth because past about level 75 a block's HP (1.22x a level) grows faster than each run's Frost Cores add: bigger steps made runs of an hour and more. The levels are deeper than before the head start (19, 30, 42, 54, 66, then 2 more each): with the levels already beaten flying by, the same levels made every run after the first a few minutes shorter.

**Head start:** after a rebirth, every level below the one the last rebirth needed is ice you've already beaten, and it flies by. Those blocks have only a share of their HP, smaller each rank (`RebirthConfig.HeadStart`: a twentieth in runs 2 to 5, 2% in runs 6 and 7, 1% in runs 8 and 9, then half a percent), but each still pays a full block's crystals (the damage it takes, up to its HP, divided by the share), and the next block slides in within a second. So a player at 4 taps a second is back on new ground (the level they last rebirthed at) within about 3 minutes of run 2 (under a minute for the simulation's player, who re-buys at once; about 3 for a cautious one who buys one copy at a time and stops tapping to shop), having re-bought their buildings and tools on the way: with the Frost Cores multiplying every crystal, they reach new ground richer than they left it, so the run's first building tier, upgrade or tool they never had comes within about 2 minutes, and its creatures come quickly (the run's first new creature, if one is missing, within the first minute or two). Only HP changes: the odds, the guarantees, the pity and the Book are the same as on any block. On screen: a gold "HEAD START!" banner as the run starts ("Ice you've beaten flies by, up to level N"), a HEAD START chip under the block bar for as long as it lasts, the quick reveal for everything but a new creature or variant, a 1 in 100 or rarer result and the grand reveal, and a "NEW GROUND!" banner on reaching the level. (The first run has none: it has no level beaten before.) Rebirthing sends players back to level 1, but Frost Cores multiply every crystal, so buildings come sooner and they pass their old depth quickly. (Pets multiply damage, Frost Cores multiply crystals: see the formulas in Economy.)

**Rebirth ranks open deeper layers, and every rank from 3 to 10 gives something:**

| Rank | Title | Name-tag and border colour | Opens |
| --- | --- | --- | --- |
| 1 | Ice Breaker | Light blue | – |
| 2 | Frost Finder | Teal | – |
| 3 | Glacier Diver | Purple | 2nd pet slot, and Layer 6: Frozen Core |
| 4 | Crystal Carver | Mint | A free Mythic Block |
| 5 | Aurora Seeker | Rose | A free Mythic Block |
| 6 | Core Keeper | Gold | 3rd pet slot |
| 7 | Blizzard Warden | Cobalt | A free Mythic Block |
| 8 | Avalanche Hero | Crimson | A free Mythic Block |
| 9 | Polar Champion | Platinum | A free Mythic Block |
| 10 | Glacier Legend | Rainbow | 4th pet slot, and Layer 7 (update) |

So rebirth isn't just starting over: it's how players reach places they couldn't before. A rank's free Mythic Block works like a bought one: it waits in the save and is the very next block (the one rolled straight after the rebirth), from the Mythic Block's own odds (Rare 50%, Epic 30%, Legendary 15%, Mythic 5%). The Rebirth window shows it as the next rank's reward (its picture and "+ Mythic Block"), and the rebirth moment follows the rank's banner with a "Free Mythic Block!" one.

## Social and events

Players share one world. Everyone can see each other's ice and what's glowing inside it, and now and then an Ice Comet brings everyone to the plaza.

- **Plots:** 8 plots per server around a central plaza. Your ice block, your buildings breaking it and the pets following you are visible to everyone who walks by.
- **Rare rescues are events:** when a Legendary or Mythic block arrives, the rest of the server is told (never its owner: nobody is told to follow the beam to their own block), and other players can come and watch it break: a tall beam in the rarity's colour stands over that plot until the creature is freed, and they're told again when it is. Messages like these never draw over an open window (they wait until it closes, and are dropped if they've waited 30 seconds), and the same message never shows twice at once.
- **Ice Comet:** every 5–8 minutes an Ice Comet lands in the plaza. No streak across the sky: it lands in a crater with a bright flash, a shockwave ring racing through the snow, a burst of snow and ice shards and a low boom. It is a glowing chunk of icy blue rock with a bright cyan-and-gold core, steaming and sparkling, in a scorched snow crater with crystal shards round the rim (a model in the buildings' toy style), with a soft light that shows at day, dusk and night. It stays for 60 seconds, then cracks apart and fades with sparkles. Any player who walks up to it (within about 12 studs) and taps it once gets **Comet Power: ×2 breaking (damage) for 60 seconds**, at most once per player per comet (a tap from further away says "Walk up to the comet, then tap it!"). GO! lands you within that range, so your first tap there reaches it; a moment after the tap gives you Comet Power you're sent back to your block, within tap range (the spot you left if you were tapping there, else your plot's tapping spot); anyone who took GO! and is still beside the comet when it fades goes back too. There is no health to break, no top tapper, and nothing to win or lose. Tapping it plays a flash, a chime and sparks, and the player glows faintly cyan while Comet Power lasts. The server decides everything: who is in range, the once-per-comet rule, the boost and its timer (`GameConfig.IceComet`).
- **Leaderboards:** carved ice-and-wood boards in the plaza (log posts with snow caps, an ice frame with icicles, a wooden header with a crown medallion; the plot parts' toy style) for all-time crystals, rebirths and creatures rescued.
- **Daily rewards and group reward:** the daily chest (a carved wood-and-ice treasure chest of glowing crystals on a snowy plinth, next to the codes kiosk: a little log-and-roof stand in the same toy style) opens the 7-day calendar (see "Daily rewards" below); members of the group earn +10% crystals.
- **Codes:** a launch code, a tutorial-completion code, and milestone codes for likes (1K, 5K, 10K, 25K, 50K and 100K likes, each paying 5 to 60 minutes of the player's own income; switched on when the game reaches the milestone).
- **Later update:** tapping a friend's ice gives them crystals and you a small share.

### Friend boost and invites

Playing with friends pays (`SocialConfig`, `SocialRules`, `SocialService`):

- **Friend boost:** +10% crystals for each of your Roblox friends in the same server, counting at most 5 (+50%). Whether two players are friends is checked once per pair when the second one joins and remembered until one leaves. The HUD always shows it as a line like the crystal counter: the friends picture, a big "+20%" over a small "Friend Boost" and a green "+" that opens Roblox's invite prompt (bottom left on PC, beside the crystal counter on touch screens), "+0%" with no friend here so players learn that friends boost crystals, pink once a friend is here. The debug perks line lists it with the other multipliers.
- **Invites:** an INVITE button (an envelope with a heart; in the HUD menu on PC and consoles, in the column on the right under the luck readout on phones) opens Roblox's own invite prompt. It shows only while Roblox lets the player send invites. Sending invites is never rewarded, only real joins.
- **Referrals:** a brand-new player (no save before this join) whose join data names the friend who invited them (`ReferredByPlayerId`) is a referral, once ever (saved on them as `ReferredBy`). They get a 15-minute Luck Potion and "Welcome! Your friend invited you". The friend who invited them gets +5% crystals forever per referral, counting at most 5 (+25%), and a 15-minute Luck Potion per referral, with "<friend> joined from your invite!". That reward is written into the inviter's saved record (`Referrals.Pending`, which their own saves merge and never overwrite, like gifts), so it reaches them in another server or the next time they play. Safeguards, checked against that record: one referral per invitee ever, at most 5 counted per inviter, at most 1 per inviter every 10 minutes. Analytics custom events `ReferralJoined` (the newcomer) and `ReferralRewarded` (the inviter, value = referrals counted).
- **The Creator Hub's "Referral Rewards" banner** (Engagement > Referral Rewards) can only be set up once the game has been live for a day. It must match these rewards: "Invite a friend who's new to the game: when they join, you get +5% crystals forever (up to 5 friends) and a 15-minute Luck Potion, and they get a 15-minute Luck Potion."

### Daily rewards

A 7-day calendar (`DailyConfig`, `DailyRules`, `DailyService`, the Daily window), opened by the plaza's daily chest and by a DAILY button (a calendar with a gold star; a bouncing "!" while today's reward is ready). One claim per UTC day; missing days never resets the streak: the next claim is simply the next day. After day 7 a new week starts at day 1.

| Day | Reward (week 1) | From week 2 |
| --- | --- | --- |
| 1 | 5 minutes of income | the same |
| 2 | 15-minute Luck Potion | the same |
| 3 | 15 minutes of income | the same |
| 4 | Comet Power for 10 minutes | the same |
| 5 | 30 minutes of income + 15-minute Luck Potion | the same |
| 6 | Frostfang Twinblade (exclusive tool) | Mythic Block + 30-minute Luck Potion |
| 7 | Aurora Scythe (exclusive tool) + a free Mythic Block | Mythic Block x3 |

Crystal rewards are minutes of the player's own income (without rushes, like the crystal bundles), at least 4 crystals a second, so a brand-new player's day 1 still pays. A day whose exclusive tool is already owned gives its week-2 reward. The exclusive tools go straight into the hand when won.

**The window:** "Daily Rewards" across the top, our icy calendar over the top-left corner with today's UTC date on its page, the red close button on the top-right corner. Days 1–6 are two rows of three tiles on the left; day 7 is one tall tile on the right spanning both rows. Every tile has a "DAY N" tab on its top edge, the reward's name in short bold words and a big picture on a soft turning sunburst, on a bright icy tile. Claimed days dim, with a big green tick; today's tile glows, pulses gently and sparkles; future days are bright and still. Day 6 is icy cyan-white with a frosty shine sweeping across; day 7 shifts through the aurora's colours, with "Limited!" in rainbow outlined letters, the scythe on a big sunburst (the Mythic Block beside it) and "AURORA SCYTHE" big at the bottom. Under them: CLAIM YOUR REWARD while today's is ready, else "COME BACK IN 5H 12M" counting down to the next UTC day. On a phone the whole panel scales and the tall day-7 tile stays beside the grid; on its short, wide tiles the picture sits left of the name (a shorter name where needed: "TWINBLADE"). Gamepad: the D-pad moves over the tiles and the button, A claims, B closes.

**Claiming:** the tile pops and the tick stamps on with a soft thud and chime (the roulette's sound family), and the rewards fly to their place on the HUD (crystals to the counter, potions to the luck readout, Comet Power to the chips, Mythic Blocks to PLOT). Days 6 and 7 then close the window for a big moment: "EXCLUSIVE TOOL!" with the new tool turning in the banner (and flashing in the hand) and a short fanfare in the grand reveal's style, or "MYTHIC BLOCK x3!". Analytics: the funnel `DailyStreak` (days 1–7 of the first week, each once per player ever) and crystals as the `DailyReward` source.

### Offline reminder

While Roblox's own menu is open (Escape, the Roblox button, a gamepad's menu button; its "Are you sure you want to leave?" step too), two full-width bands across the very top and the very bottom of the screen say "YOU CAN EARN CRYSTALS WHILE YOU'RE OFFLINE" in huge, heavy rounded letters with a thick dark outline, coloured by an aurora-leaning rainbow (red, orange, gold, green, cyan, blue, purple) that slowly slides through the letters, so leaving feels like a pause, not a loss. They fade and slide in from their edge, with no sound. They show only to players who really earn offline (their buildings earn: the promise is always true). Roblox draws its menu over game UI, so the bands sit in the space it leaves above and below its panel: smaller on phones and consoles (the menu covers more there), at least 13 px, wrapping onto two lines if one would be smaller; with no room for both only the top one shows, with no room at all neither does.

## Christmas event

A launch event with no dates: it is on until the developer switches it off. One switch decides it (`EventConfig.Christmas`): the admin window turns it on or off for every server, and the choice is saved, so it stays that way through restarts and new servers until it is switched again; the debug menu switches it for one test server. Everything below appears only while it is on and goes away cleanly when it is switched off, with nothing left in the world. What players earn is kept: holiday pets stay owned forever, advent progress is saved, the candy-cane skin stays. Nothing Christmas is sold for Robux, and there are no paid random items.

| Christmas event | Value |
| --- | --- |
| Switch | On until switched off |
| Present Block chance | 12.5% of new blocks (1 in 8) |
| Gingerbread Penguin share | 75% |
| Jingle Reindeer share | 25% |

- **Decorations** (in the buildings' toy style; the world's seasonal set, see "World dressing"): a giant decorated tree in the middle of the plaza (ornaments, a glowing star, presents piled round it; clear of the paths and the Ice Comet's crater; the spawn moves to just in front of it); string lights along every plot gate and wall, glowing softly at dusk and night and dimmer by day, and a wreath on each gate post; candy canes and stacks of presents in a few clusters, never alone (a pile under the tree, round each small decorated pine at the plaza's rim, and by the pond's cocoa stand); red-and-gold ribbons on the leaderboard boards, the codes kiosk and the daily chest. For phones: Neon bulbs and only two real lights (the star and the tree's base), streamed with distance; reduced effects turns the real lights off.
- **Holiday pets:** two new creatures, only ever found in a Present Block. They are real pets (equipped, combined into Golden ones, kept forever after the event) and show everywhere creatures show.

| Holiday creature | Rarity | First found in | Look |
| --- | --- | --- | --- |
| Gingerbread Penguin | Rare | Fresh Snow | Penguin made of gingerbread with white icing details, gumdrop buttons and a candy-cane striped scarf |
| Jingle Reindeer | Epic | Ancient Ice | Reindeer fawn with a golden jingle-bell collar and tiny fairy lights wound round its antlers |

- **The Book's Holiday tab** lists only these two. It doesn't count toward the main Book's % or its page rewards. Rescuing both gives a **candy-cane skin** for whatever tool you hold (red and white, kept forever; with the Golden page's golden skin too, the golden one shows). The tab shows while the event is on, and afterwards for anyone who rescued one; it shows the Present Block chances.
- **Present Blocks:** while the event is on, 1 in 8 new blocks arrives as a Present Block: the normal block (normal HP) wrapped in a big red ribbon and bow with a gift tag, a holiday creature inside (the Penguin from Fresh Snow, the Reindeer from Ancient Ice: 75% / 25% where both can appear). Breaking it plays a festive burst (ribbon pieces, gold sparkles, sleigh bells). A player's first Present Block comes early: once they have freed 1 creature (the tutorial's), their next block is a Present Block until they find their first holiday creature, so every new player meets one in their first minutes. A Mythic Block bought with Robux is never a Present Block, and nor is the first run's guaranteed Rare. A Present Block still on the mound when the event is switched off is unwrapped: a normal creature of its layer, the same HP left.
- **Santa hats:** every pet wears a small Santa hat during the event, sized to its head (giants included) and moving with it, and so does every player's avatar: a rounder Santa hat about the head's size (a puffy white rim just wider than the head, a red body tapering to a tip that flops to one side, a white pompom), sized to the head (R15 and R6, small and large heads) and sitting on big hair rather than inside it. The Santa hat is only ever added: nothing an avatar wears is removed, hidden or replaced (hair, classic or layered, hats, faces, every other accessory). An avatar that already wears a hat (anything on top of its head that isn't hair), or whose hair is too tall or too wide for the hat to sit on, gets no Santa hat. Nothing about an avatar is saved; a respawn puts the hat back on. Settings has a "Santa hats" switch (saved, on by default; it is what you see): off, you see no Santa hats on pets or players. The silhouette in the ice has no hat.
- **Advent calendar** (a window from the HUD menu, a "!" on its button while a door is ready): 25 doors on the real December dates (UTC): before 1 December the window says "Opens 1 December" and no door opens (the server checks); then one new door a day from 1 to 25 December. Today's door unwraps with a shake, flying ribbons and the reward popping out. A missed door still opens, after the 25th too, until the event is switched off; a future one never opens early (the server checks). Crystal doors pay minutes of the player's own income (like the codes' bundles, at least 100 crystals), growing towards Christmas; three doors give 10 minutes of Comet Power and three a 15-minute Luck Potion (see Luck); the 25th a Golden Gingerbread Penguin. When the event is switched off the button and window go away. A new calendar (all doors shut) starts each July.

| Advent door | Reward |
| --- | --- |
| 1 | 5 minutes of income |
| 2 | 5 minutes of income |
| 3 | 6 minutes of income |
| 4 | 6 minutes of income |
| 5 | 7 minutes of income |
| 6 | 10 minutes of Comet Power |
| 7 | 8 minutes of income |
| 8 | 8 minutes of income |
| 9 | A 15-minute Luck Potion |
| 10 | 10 minutes of income |
| 11 | 10 minutes of income |
| 12 | 10 minutes of Comet Power |
| 13 | 12 minutes of income |
| 14 | 12 minutes of income |
| 15 | A 15-minute Luck Potion |
| 16 | 14 minutes of income |
| 17 | 15 minutes of income |
| 18 | 10 minutes of Comet Power |
| 19 | 16 minutes of income |
| 20 | 18 minutes of income |
| 21 | A 15-minute Luck Potion |
| 22 | 22 minutes of income |
| 23 | 25 minutes of income |
| 24 | 30 minutes of income |
| 25 | A Golden Gingerbread Penguin |

- **Music and sound:** two original instrumental arrangements of carols in the public domain replace the plaza and plot music during the event: "Jingle Bells" (James Lord Pierpont, 1857), cheerful, for the plaza, and "O Christmas Tree" (traditional German melody, Ernst Anschütz's version of 1824), calm, for the plots. Sleigh bells join every rescue jingle and Present Block.
- **Code:** MERRYXMAS, 10 minutes of the player's own income, works while the event is on.
- **Store page:** a festive game icon and festive thumbnails from real gameplay during the event; the normal ones come back after it.

## Monetization

Launch with 6 passes and 7 kinds of products. Prices were checked against 12 popular simulators on 2026-11-26 and set from that research (`OVERNIGHT_FINAL_REPORT.md`, Phase 4).

| Item | Type | Price (Robux) | What it does |
| --- | --- | --- | --- |
| 2x Crystals | Pass | 349 | x2 crystals from breaking ice (taps, buildings, offline earnings, and so the crystal packs and daily crystals), forever; fixed rewards (codes) stay as they are |
| Auto Pick | Pass | 199 | The server taps 2 times a second for you while you're in your plot, idle or not; its taps count as yours, so they deal the final blow. They share the 10-taps-a-second cap, so a player already tapping 10 a second gets nothing more while tapping (the store text says so) |
| VIP | Pass | 299 | +20% crystals from breaking ice, forever, and a gold name tag |
| Extra Pet Slot | Pass | 399 | One more pet follows you |
| Pet Squad | Pass | 699 | Two more pets follow you (with Extra Pet Slot, +3 in all) |
| Lucky Ice | Pass | 349 | +100% luck, forever: x2 variant & title luck, x1.41 rarity luck (a paid random item: see Luck) |
| Crystal bundles | Product | 29 / 99 / 499 / 999 | 10 minutes, 1 hour, 6 hours or 24 hours of your income (Crystal Pouch, Sack, Chest, Giant Crystal Chest) |
| Shatter Now | Product | 29 | Breaks the current block instantly |
| Server Frost Rush | Product | 99 | ×2 crystals for everyone in the server for 15 minutes, with your name announced |
| Luck Potion | Product | 49 | +100% luck for 15 minutes of play (another one adds 15 minutes): x2 variant & title luck, x1.41 rarity luck (a paid random item) |
| Server Luck | Product | 99 | +100% luck for everyone in the server for 15 minutes, with your name announced: x2 variant & title luck, x1.41 rarity luck (a paid random item) |
| Mythic Block | Product | 199 | Your next block rolls from a pool with better odds |
| Mythic Block x3 | Product | 499 | Your next three blocks each roll like a Mythic Block |
| Double Welcome Back | Product | 19 | On the Welcome Back screen only: the crystals earned while away, paid once more (x2) |

- **Gifts:** every pass and product can be bought as a gift for another player, at the same price, except Double Welcome Back (the offer is the buyer's own).
- **Paid random items:** the Mythic Block (and its 3-pack), with every outcome's odds behind INFO (creature rarities, variants and titles), and the three luck boosts (Lucky Ice, Luck Potion, Server Luck; see Luck), with their numeric effect behind their ODDS button (the odds panel). The server checks PolicyService for each player and refuses them, and their gifts, where they're restricted.
- **Shatter Now sells best on a glowing block:** its button is a picture of an ice block cracking apart with a lightning burst, sticking out past the button's left edge; "Shatter Now!" on one line in big chunky white letters with a thick dark outline and a slight tilt, on a hot orange-red button with a gold rim and a hard dark lip; the price hanging under its bottom edge as "ONLY" with the Robux icon and the price, in green with a dark outline. A shine sweeps across it once every 8 seconds; it never wiggles, bounces or pulses. When a Rare or better creature is inside it's bigger, with a tag in the rarity's colour over its top-left corner ("EPIC inside!") and the creature's silhouette. It doesn't show during the tutorial, nor for the first 3 minutes after it ends (a new player's first blocks break in a minute; `GameConfig.Tutorial.ShatterOfferAfter`).
- **Crystal bundles scale with income,** so they stay worth buying at every stage.

**Details settled when the items were built** (numbers in `MonetizationConfig`; placeholders to check before launch):

- **Stacking:** every breaking bonus multiplies the damage: pets × Creature Book × Comet Power. Every crystal bonus multiplies the crystals each point of damage drops: Crystal Yield × Frost Cores × 2x Crystals × VIP × group × Server Frost Rush. Faster breaking earns more crystals too.
- **Crystal bundles** pay 10 minutes, 1 hour, 6 hours or 24 hours of "your income": the crystals per second the HUD shows, with the permanent bonuses (pets, Creature Book, Crystal Yield, Frost Cores, passes, group) but without rushes (Comet Power, Server Frost Rush). Taps count at your recent rate, but at least 4 a second, so opening the shop (which stops your tapping) or having no buildings still pays something. Bought crystals count toward the next rebirth's Frost Cores like any others.
- **Daily rewards:** crystal days pay minutes of the same income (at least 4 crystals a second), so claiming during a rush pays no more.
- **Server Frost Rush:** buying another while one runs adds 15 minutes (it doesn't stack to ×4). It isn't saved, so it ends with the server.
- **Mythic Block** odds: 50% Rare, 30% Epic, 15% Legendary, 5% Mythic, from the whole roster (so they hold on every layer). It waits in the save until the next block arrives (after the pity's block, when one is due: see "Glacier depth"). The 3-pack adds three waiting blocks, each rolled the same way. With the rarer tiers (`docs/ODDS_PROPOSAL.md`) these fixed odds are far better than the ice's (a Legendary 150 times, a Mythic 625 times per creature, against the Frozen Core): unchanged, published before purchase, and never touched by luck.
- **Gifts** of a pass are saved in the recipient's data (Roblox only records passes bought by the player themselves); a pass the recipient already owns can't be gifted.
- **No VIP lounge:** the plaza had one until 2026-11-29; it was removed (its spot is a snow garden), and VIP keeps +20% crystals and the gold name tag.

**Pet slots are the priciest passes on purpose.** Every equipped pet adds its full bonus, so a second pet early on is the biggest boost in the game. Without passes, players earn slots through rebirths (3, 6 and 10); the passes let paying players skip ahead. The Pets panel shows locked slots with "Rebirth 3" or the pass price on them, and both passes can be gifted.

## UI and controls

Inside your plot, a tap anywhere on the screen swings your tool at the block, so phone players never have to aim. The swing is animated (other players see it) and depends on the tool's family (see Tools in "Upgrades in detail"): a quick wind-up, a fast strike, a small rebound and an eased return to the hold, with a camera nudge at the contact (not with reduced effects); the hips and knees join in only while standing. The family's variants take turns. The click only starts the swing: the tap is counted, and its effects and sound fire, at the contact; tapping faster than a full swing plays the next one faster from part way into its wind-up, at most two clicks waiting. Outside your plot, a tap only counts on an Ice Comet you've walked up to (once per comet).

| Device | Hit the ice |
| --- | --- |
| Phone and tablet | Tap anywhere that isn't a button |
| PC | Click anywhere (Space jumps) |
| Gamepad | R2 or A |

Where you can tap (your plot, or next to an Ice Comet you haven't tapped yet), gamepad A taps instead of jumping; anywhere else it jumps as usual. On PC a click taps, so Space always jumps.

**Gamepad.** A controller on a PC monitor gets exactly the desktop's UI and camera: the same UI scale, the same default camera distance (Roblox's 12.5 studs) and the same zoom limits. Only a TV across the room (a console) draws the menus and the HUD 1.2x bigger, and even then every window fits the screen. The D-pad reaches every button, and a thick gold rounded rim marks the selected one: D-pad left picks the menu, down from it reaches PLOT, and every window opens with its first control selected (tabs first), keeps the selection inside it, scrolls its list to the selected button, and closes with B (the selection goes back to the button that opened it). Clicking the right stick steps the camera between 12.5, 20 and 30 studs; it never jumps into first person (Roblox's own right-stick zoom does, and it's easy to press by accident).

**HUD.**

- **Crystal counter, top left on PC** (the menu under it): a big crystal icon with the amount in huge outlined numbers and "+N/s" in gold under it, counting up smoothly. On touch screens it sits beside the menu, just above the thumbstick area. It hides while a window is open (the Build and Upgrades windows show your crystals on their bottom line instead).
- **Your ice block's bar, top centre** (while you're in your own plot), just under Roblox's top bar: a rounded square badge on its left end with the layer's icon and the block level; the HP left in short form inside the bar, with notches at the four crack stages; a small picture of the creature inside on its right end, a dark silhouette framed in its rarity colour once the rarity shows (40% cracked). The fill is a slab of ice: a frosty gradient, a pale band along its top and a few light diagonal streaks fixed along the bar, with the HP numbers on top. Crack lines spread across the fill as the block loses HP, more and longer at each crack stage (20/40/60/80% damage, the block's own stages), and a new block's bar starts clean. On each of your taps the fill's end chips wherever it is along the bar: a small chunk breaks off the moving edge and drops below the bar with a few tiny flakes, the edge looks jagged for a moment and glints, then settles. The fill spans only the part between the two ends (the full bar ends at the creature icon, the empty bar at the badge), and the badge and the creature icon never move, flash or give off anything on a tap: the chipping stays on the bar, beneath them. On each of your hits the bar shakes a little (a couple of pixels, a little more up the Rhythm Streak; never with reduced effects), and a white chunk hangs where the fill was, then drains to the new HP (see the tap's juice). While a Rhythm Streak runs, its meter hangs just under the bar. Reduced effects keeps the cracks, the jagged edge and the glint, without the chunk or flakes. Nothing floats above the block, so the ice stays in clear view.
- **During Comet Power** the bar grows and turns gold, with a shine sweeping across it; it shakes a little on every tap and jolts harder at each crack stage, sparks and embers fly off its edges, its glowing gold outline pulses and the fill flashes brighter on each tap. A "×2" badge with flames and the seconds left sits on its end. When the boost runs out, a burst of light and the bar shrinks back to normal. The numbers stay readable through the shaking; reduced effects tones the shaking down and drops the sparks.
- **Chips** under the bar (at the top when it's hidden): the Ice Comet's time left, Comet Power while you're away from your plot, and a Server Frost Rush running.
- **Ice Comet announcement**, when a comet lands: a full-screen moment that doesn't block play. The screen's edges flash cyan and a big "ICE COMET!" slams in with a small shake and sparkles, with the comet's picture and "Tap it once for ×2 breaking!". A big green **GO!** teleports you beside the comet, within tapping range (the PLOT button's server rules: the server checks and picks the spot, with the same short cooldown); it's hidden if you're already in the plaza. After a few seconds the title shrinks into a chip at the top showing the comet's time left (tap it to GO!), until you tap the comet or it fades. Your tap brings a quick "COMET POWER ×2!" burst, then the golden bar. It takes its turn with the rescue banner and the Book card (never on top of them). Reduced effects keeps the words and drops the flash and the sparkles.
- **Left side:** a 2-wide grid of big square menu tiles, each its own bright colour with a big picture and its name on the bottom edge: Build, Upgrades, Pets, Book (its % along the top), Rebirth, Shop, Codes, Advent (during Christmas), Daily and Invite (on touch screens Daily and Invite sit in a column on the right). A red "!" over a tile's corner says something is ready; amber warns (the pet inventory nearly full). BUILD and UPGRADES get the red "!" when something new is affordable that the player hasn't bought yet: a building not owned yet or the copies to reach an owned building's next station tier on BUILD, any unlocked upgrade the crystals pay for on UPGRADES. Opening the window clears it, and it comes back only when something newer becomes affordable (`ShopAlertRules`). No menu "!" shows during the tutorial (BUILD, UPGRADES, DAILY and ADVENT wait until it's done), so only the spotlight asks for attention. When the rebirth is ready and neither BUILD nor UPGRADES shows its "!" (nothing new waiting; more copies of a building don't hold it back), REBIRTH nudges in place of its "!": its outline pulses gold, the crystal bonus a rebirth now would add shows in gold on its top edge ("+1,670%"), and a soft chime plays once a run. Opening Rebirth ends the nudge for that run; a new "!" on BUILD or UPGRADES pauses it until that window is opened (`ShopAlertRules.StepNudge`). Before the 10-minute first run it waited until nothing at all was affordable, which a short run almost never reaches.
- **Top right:** a round settings button (a gear) and the luck readout under it (a clover with "x2.5").
- **Bottom middle:** one big PLOT button with the igloo (it takes you home to your plot), clear of the counter, the thumbstick and the jump button. Roblox's backpack bar is hidden (the tool is given by the game).
- **Build panel:** buy ×1, ×10, ×100 or Max. The next affordable building glows.
- **Phones:** nothing near the jump button or the bottom edge.

**Tutorial,** with a spotlight on each step: the whole screen, HUD included, goes dark (black at about 60%) except a cut-out with rounded corners and a soft pulsing glow round what to click, with the step's short instruction beside it. Only the lit thing can be clicked; walking and turning the camera still work. It fades between steps (about 0.2 s), follows the ice block on screen as the camera moves, and with a gamepad the lit button is selected. Off your plot only the words show. The steps:

1. Tap the ice (the block is lit).
2. At 15 crystals, build an Ice Pick Post (BUILD, then the Ice Pick Post's buy button).
3. Free the first creature (the block).
4. Equip your new pet (PETS, then EQUIP BEST).
5. Buy a better tool: "Better tools hit harder" (UPGRADES, then the Stone Hammer's buy button). Until its 50 crystals are in hand the block is lit with "Keep tapping: 50 crystals buys a Stone Hammer!". A player who already owns it (or has rebirthed) skips the step.
6. Done: show the tutorial code.

The style follows the roblox-ui-style showcase kit from Steal Safari Pets, recoloured with icy blues and white.

## Screens

Every screen at launch, so the UI can be built from one list. All use the showcase window style from the UI kit.

| Screen | Opens from | What's on it |
| --- | --- | --- |
| HUD | Always | Crystal counter (top left on PC: a big crystal, the amount, +N/s), the menu tiles (Build, Upgrades, Pets, Book, Rebirth with a "!" when a rebirth is ready, Shop, Codes, Advent, Daily, Invite), settings and the luck readout at the top right, the friend boost, a big PLOT button at the bottom middle, chips for the Ice Comet, Comet Power and the Server Frost Rush |
| Ice block bar | Top centre of the HUD while in your own plot | A rounded square level badge with the layer's icon, the HP left inside the bar with notches at the four crack stages, the creature's silhouette framed in its rarity colour once 40% cracked; gold, bigger and sparking during Comet Power with a "×2" badge and the seconds left |
| Ice Comet announcement | A comet lands | Cyan edge flash, "ICE COMET!", the comet's picture, "Tap it once for ×2 breaking!", a big green GO!; then a chip with the time left |
| Build panel | Build button | Eight building cards, picture first (the building's picture, its name, "×12" owned, a pick and "8/s each", income share bar, detail pips, the price on the buy button), buy ×1/×10/×100/Max, locked buildings as a dark silhouette and the price |
| Upgrades panel | Upgrades button | Grid of upgrade tiles sorted by price, dimmed until affordable: a big picture, a big number, the name small, the price on the button; a Tools tab (each owned tool's damage per tap and an Equip button, the held one marked Equipped; later tools as silhouettes with their price); an Owned tab ("Nothing yet" crate when empty) |
| Pets panel | Pets button | Inventory grid, equipped slots on top, Equip Best, lock, delete, Delete all below <rarity>, combine 5 into Golden; on a landscape phone smaller slots with the summary beside them, smaller cards and buttons, so at least one full row of pets shows |
| Creature Book | Book button | Pages by rarity, silhouettes, rescue counts, page rewards, completion % |
| Rescue reveal | Block shatters | A smaller banner: the creature's picture, "Name rescued! +X% breaking", then the rarity, "New!" and the crystal burst total; waits for an open window (or becomes a short message) |
| New layer banner | Every 10th level | Layer name and number, new ice preview, "Rarer creatures ahead" |
| Rebirth | Rebirth button | Beside the menu (it never covers the menu buttons). Pictures more than words: a rebirth badge over the corner; Before → After cards for the crystal bonus from Frost Cores (+0% → +1,670%) and the Frost Cores this rebirth gives (+334), and a smaller one for the rank (badge and name → the next, with its next unlock as an icon and "at Rebirth 6"); one red line "Resets crystals, buildings, upgrades and level!" with an icon for each; a "Kept" row of icons with green ticks (pets, Book, Frost Cores, rank, Robux items); a level bar (Level 31 / 31) that fills up to the rebirth level; a big green REBIRTH button, greyed until the bar is full |
| Robux shop | Shop button | Passes, crystal bundles, Shatter Now, Server Frost Rush, Mythic Block; each card leads with the item's own icon and a big badge ("×2", "+1 slot", "×2 everyone", "24 h"), its sentence (and a paid random item's odds) behind INFO, a big clear price; gifting |
| Welcome back | Joining after time away | A clock with a snowflake over the corner, a huge "Welcome Back!", one line ("Your buildings broke ice while you were away:"), a big crystal pile with slowly turning rays behind it, the amount in big gold numbers counting up (+1.2M CRYSTALS) and the time away under it; a rainbow x2 button with the doubled amount and a small Robux price badge (Double Welcome Back, 19), and a big green Claim! |
| Codes | Codes board in the plaza | Code entry and result |
| Settings | Gear button | Music, sound effects, reduced effects for low-end phones, auto-equip best pets, day/night cycle (on; off keeps the pink dusk) |

[Concept image in the Claude doc: Build panel: eight building cards with owned counts, damage per second, income bars and prices, the next building highlighted and two locked\]

Phones: side buttons on the left edge, nothing near the jump button or the bottom edge; every panel closes with a big X and by tapping outside.

## Sound and effects

Sound and effects carry most of the "every tap feels good" pillar. Every sound comes from Roblox's catalog or is made for the game; nothing is copied from other games. The sound effects are the game's own, made in code (`tools/make_sfx.py`): bright, cartoony and icy, except the tap, which players hear most: soft and close.

| Moment | Sound | Visual effect |
| --- | --- | --- |
| Tap (a swing's contact) | Satisfying rather than realistic (style A), each tool family its own timbre: a soft, airy whoosh as the strike starts, and at contact a crisp rounded thock with a short hard-candy crunch (the pick bright; the hammer deeper and woodier; the axe a solid woody chop; the sword glassier, with a hint of ring; the spear a short, tight tick-thock), the family's marimba note (the Rhythm Streak's note: do on a lone tap), a soft low-mid thump under the heavier tools (phone speakers still give it) and a quiet tiny-bell sparkle just after. Each tier sounds a little lower and fuller. Short, even and never harsh (nothing rasping at 3-6 kHz). Three impact variants a family, never the last one again, each play a little louder or softer and higher or lower; at most 3 impacts at once. From 6 taps a second the impacts are cut short, the whoosh comes on every other swing, quieter, the sparkle drops, and every third chop is a little louder: a rhythm, not a buzz. (32 files, uploaded. A sound that can't load, still in moderation or refused, never leaves a swing silent: the tap plays the old sound in its place, a soft, close icy tap, four variants, at most 3 at once.) | Ice chips, small crystal spray, tool swing; at the hit a white burst and the hit's damage number |
| Rhythm Streak | Its notes are the family's marimba note, one octave of C major, a note every 4 strikes. The Crescendo (every 32nd strike): a strummed do-mi-sol-do chord in a new voicing each cycle with a soft bloom under it; every 4th in a row wider, with a shimmer. A break: three notes falling from the current one. A final blow during a streak: the cycle's chord with the finisher. (The chords and the fizzle reuse the notes.) | The meter under the block bar: a pip pops at each note, the Crescendo bursts them gold with a gold ring round the block, a tool flash and "x3"; it shatters into frost on a break and flashes gold with a final blow's chord |
| Hover | A very short, very quiet tick when the mouse moves onto anything clickable (buttons, cards, tabs, the ice block, the chests and kiosk); on entering only, at most one every 0.08 s, desktop only | – |
| Building attack | Each building its own whoosh as the move that carries its strike starts and its own short, rounded impact at contact (style A, never harsh: nothing rasping at 3-6 kHz), each impact a 3D sound where it lands on the block, heard at full level anywhere on your plot, its loudest about 6-8 dB under your tap's for the heavy hits (drill, crane, lava, mirror) and 8-10 dB for the light ones (pick, lamp, mill, flamethrower); each whoosh a 3D sound at its building, about 10-16 dB under your tap, still reaching your block. Whooshes: the pick's arm clacking open with a short swish, the lamp's warm C-G hum swelling as it heats and a soft "vwoom" of air, the mill's wooden whirr and a soft "fft" per chisel thrown, the drill's "thoomp" into the snow and a low gritty rumble racing to the block, the crane's heavy whoosh as the ball drops, the flamethrower's soft whoomph, the pump's pneumatic chuff and a bubbly gloop, the mirror's glassy C-E-G-C climb over a warm hum as it charges. Impacts: the pick a small woody tock and a tiny crunch, the lamp a warm C-G swell with a few crackles and a drip, the mill a C-major tink and a woody tock per chisel, the drill a deep thunk from below and a burst of crunch, then a soft grainy "brrr", the crane a big round thunk and a muffled crunch, the flamethrower's fire a soft "fwump" and a short hiss of steam, the lava a deep bloop, a splatter and a soft hiss, the mirror a soft glassy C-major "shing" with tiny bells. Unpitched, or tuned to the Rhythm Streak's C major (played only at a C or a fourth down), so they never clash with its notes. The heavy hits (drill, crane, lava, beam) are lower and fuller than the light ones (the mirror an octave down) and add a soft low thump, and over it a crisp top a phone speaker can play (mostly 1-4 kHz: the crane's metallic clank, the drill's gritty crunch, the lava's hot hiss-splat, the mirror's bright sizzle-zap), so through a phone (nothing under 300 Hz) every heavy hit stays within about 10 dB of your tap. A higher tier sounds a little deeper (the tuned light ones stay on their C) and fuller. At most 3 at once from your plot (a whoosh never takes the last place, kept for an impact, unless its building has had no whoosh for 3 s), none from the same building within 0.12 s, 2 dB quieter just after your own tap and 9 dB quieter for 0.9 s after a Crescendo's chord, so the plot is a lively machine rhythm that never covers a tap, the Streak's notes, the Crescendo or a reveal (all eight at tier 5 under 9 taps a second: about 5 impacts a second, each Crescendo 12-19 dB over them: `tools/attack_mix_render.py`). Other plots: no whoosh, the impact 9 dB quieter, one at a time, gone by 60 studs | The attack itself (see "How each building attacks"): the hit's burst and a small mark that fades; the block jolts on every hit but the flamethrower's |
| Crack stage | A crack, deeper at each stage (20/40/60/80%) | New crack layer, chunks falling, camera nudge |
| 80% damage | A slow heartbeat | Creature struggles hardest (it struggles more as the block cracks), glow brightens |
| Shatter | Glass-burst crash | Ice shards fly out, crystal fountain, frost puff |
| Rescue reveal | A jingle per rarity, grander from Common to Mythic. Your own plays at the reveal's fill, on the bloom's pop (with the Christmas sleigh bells), never at the shatter while a reveal plays; other players' at their shatter | Rarity banner, confetti in the rarity colour |
| Reveal bloom | Under the jingle, the instant the silhouette fills in: a soft icy whoosh rising into a bright, warm sparkle-pop, starting just before the fill so the pop lands on it. Seven levels: light and quick for a Common, fuller for an Epic, a deep warm swell under it for a Legendary and Mythic, a variant lifted to its luck ladder rung, the biggest for a Glacier Miracle or Absolute Zero. The quick reveal has a short version | The creature fills in |
| Roulette reveal: steps | A soft, creamy keyboard "thock" per step: a rounded 150–400 Hz body, a soft 1–2 kHz presence, a soft bottom-out, a 40–70 ms decay, no click, ping or ring; eight variants shuffled (every variant once per round, never the same twice running), each a little fuller and lower as the wheel slows | The silhouette steps through the candidates with a small pop |
| Roulette reveal: landing | A heavier, deeper press, like a spacebar | A bigger pop on the result |
| Luck ladder's climb | Every jump up a rung: a short whoosh-up riser, a soft landing hit and the rung's sting a step up C major (tuned like the Rhythm Streak's notes), one layer fuller per rung; the result's rung the full sting over its chord, the top two with a flourish and a boom; the loudest sounds of the reveal, never clipping or harsh (under 1% of the energy above 6 kHz) | The rung lighting on the side ladder and its word slamming in; rays from Super Lucky, confetti and a flash from Ultra Lucky, the screen-filling burst on the top two |
| Roulette break and burst | A warm icy burst in the tap's family | The silhouette pops up |
| Music under the roulette | Ducks about 8 dB while the letterbox bars are in, back up as they leave, but only once the bloom has finished, never under it | – |
| Grand reveal: build-up | A deep rising riser: a swelling low drone, an orchestral-style string swell and a choir-like "ahh", soft heartbeat thumps on each ground pulse and a shimmer of icy bells growing on top | The sky darkens, ground pulses, beams out of the cracks, embers and snow lifting, the camera circling in |
| Grand reveal: the tease | The key presses slowing with the wheel; the near miss's tiny falling "almost" note; then real silence (the music fully ducked, no other sound) | A giant silhouette, then a lesser one, then stillness |
| Grand reveal: the landing | A huge cinematic hit: a reversed-cymbal swell into a deep boom and sub drop, a timpani-like thump, a bright brass fanfare chord and a long sparkling tail | White-gold slam, shockwave ring, camera punch, slow motion, the eruption, "LEGENDARY!" / "MYTHIC!" |
| Grand reveal: the fanfare | 4-6 s, triumphant, icy and golden: bright brass, bells and choir, ending on a big major chord; the Mythic's grander: a harp glissando into choir and shimmering chimes, then the tune a whole step up. The rescue jingle and sleigh bells layered under its end; the music fully ducked until it ends, then back | The creature rises out of the light, god rays, the aura ring |
| Grand reveal: the giant's voice | Synthesised: the Frost Wyrm a deep icy roar, the Blizzard Phoenix a bright ringing cry, the Aurora Kitsune an ethereal chime-howl, the Glacier Titan a rumbling grind and a boom with its fist slam | Its flourish |
| New creature in the book | A bright "ding-ding" as the NEW! sticker stamps on | The "Added to the Book" card flying into the BOOK button |
| Book page complete | A chord flourish | "Page complete!" with the page's reward |
| Golden pet | An extra golden sparkle | – |
| Income | A very soft crystal tick, at most every few seconds, not while tapping | – |
| New layer | Deep rumble | Ground shake, camera dip, layer banner |
| Buy building / upgrade | A knock and a "ka-ching" / a rising sparkle; a soft "nope" when you can't | Station rises from the snow with a puff |
| Buttons and windows | A soft pop; a swish up to open, down to close | – |
| Rebirth | A big whoosh, then a chime | Screen frosts over and clears |
| Ice Comet | A low boom as it lands (everyone); a bright chime when you tap it | A flash, a shockwave ring, snow and ice shards; on your tap a flash and sparks |
| Tool aura (tiers 6–18) | – | Held particles in the tool's theme, from subtle (6–10) to strong (11–18), its glow breathing and a soft light (11–18); on every hit and on "New tool!" it flares; the heavier tools land a stronger nudge and burst, the strongest at tier 18. Other players' tool auras at half rate within 70 studs, none beyond; one light per tool; reduced effects keeps only the glowing parts |
| Music | A light wintry loop in the plaza and a calm one in your plot, crossfading as you walk in or out (licensed tracks, still to pick); a faster track during Comet Power (later) | – |

Other players' plots are quiet: you hear only their Legendary and Mythic rescue jingles, quieter, within 60 studs. The roulette's mix: the key presses sit just above the ducked music, the landing press over them, the climb's jumps the loudest; every sound plays through the game's own volume settings. The key-press candidates (A deep and muted, B clackier, C creamy and rounded) are all uploaded; C is in use (`AudioConfig.Roulette`, one line to swap), and listening demos of each are in `store-assets/audio/candidates/roulette/`. The climb's jumps have two uploaded sets, A (icy bells, a snowy whoosh and a soft snow thump) and B (warm mallets and plucks, a reversed-bell swell and a tuned tom); A is in use (`AudioConfig.Roulette.Climb`, one line to swap), chosen by `tools/ladder_climb.py`'s listening analysis (its hits land on time and stand well over the riser; both are in key with nothing above 6 kHz), with a recording of a whole reveal climbing to ABSOLUTE ZERO! for each (`store-assets/audio/review/ladder_climb_A.ogg`, `_B.ogg`). The old one-sting-per-rung ladder (A icy bells, B a bright glassy synth) stays uploaded for the debug demo only. The bloom has two uploaded candidates too, A (celesta and glass) and B (a rounder bubble-pop with a glass-harp shimmer); B is in use, chosen by `tools/roulette_demos.py`'s listening analysis (as clear of the jingle, far less harsh above 6 kHz), with demos of whole full and quick reveals at the game's mix, music on. The grand reveal is the loudest, biggest moment in the game, but never clipping or harsh (under 1% of its energy above 6 kHz). Its landing hit and fanfare have two uploaded candidates, A (orchestral brass and timpani) and B (synth-heavy epic with choir); A is in use (`AudioConfig.Grand.Style`, one line to swap), chosen by `tools/roulette_demos.py --grand`'s listening analysis (as soft on top, a little more punch, and its end leaves the jingle clearer), with demos of a whole Legendary and Mythic reveal for each at the game's mix (`grand_legendary_A/B.ogg`, `grand_mythic_A/B.ogg`). The Settings screen has separate Music and Sound effects volumes, saved with your progress.

A "reduced effects" setting for low-end phones halves particles (the buildings keep only their aura's ring and glow, no particles) and turns off camera shake; it also leaves out the northern lights, keeps the lamps from casting light (their bulbs still glow), shows other plots' stations without their upgrade parts, and shows only your own pets and those of players within 60 studs of you. For everyone, pets further than 100 studs from the camera follow their owner without animating.

## Technical design

The server owns every number. The client sends tap counts and requests, and only animates what the server decides.

- **Taps:** the client counts taps and sends the total every 0.25 seconds. The server allows up to 10 taps per second and quietly ignores anything over that (a click past the cap still swings and chips the ice, but earns nothing and shows no damage number).
- **Server tick:** 4 times a second the server adds building damage, lowers the block's HP, adds crystals, and frees the creature when the HP reaches zero.
- **The creature roll:** the server rolls the creature when a block spawns and stores it on the block, so the silhouette and glow can show from the start. The roll is final; nothing on the client can change it.
- **The ice look:** a see-through ice shell around a copy of the pet model coloured one dark shade, as the silhouette. Each crack stage lowers the frost on the ice and swaps in a crack layer. The glow is a light inside the block in the rarity colour. Test glass and lights on a low-end phone early.
- **Replication:** crystals, crystals per second, block HP and the block's rarity are attributes updated about 4 times a second. The client counts smoothly between updates.
- **Saving:** PlayerData from Steal Safari Pets (session lock, schema version, separate Studio stores). It saves crystals, crystals earned this run and all time, buildings owned, upgrades, block level, the current block's creature, pets and equipped slots, Frost Cores, rebirths, creatures rescued and passes.
- **Big numbers:** Luau numbers reach about 1e308, which is enough. Display uses suffixes (K, M, B, T, Qa, Qi, Sx, Sp, Oc, No, Dc, then Ud, Dd, Td, Qad, Qid, Sxd, Spd, Ocd, Nod, Vg, Uvg, Dvg, Tvg, Qavg, Qivg, Sxvg, Spvg, Ocvg, Novg, Tg); past Tg (1e93) a short exponent such as "1.82e96". Ice block HP passes Dc around level 200. Leaderboards store `math.floor(math.log10(total) * 1000)`, because OrderedDataStore only holds whole numbers up to about 9e18.
- **Offline earnings:** building income only, at 50%, capped at 2 hours away, shown on the Welcome Back screen. The crystals are paid when the player joins; the screen's x2 (Double Welcome Back, 19 Robux) pays the same amount once more while its offer is open (10 minutes), and Claim! closes it.
- **Anti-cheat:** every RemoteEvent is rate-limited. The server computes all prices and checks every buy and equip. Auto Pick runs on the server, so autoclickers can never beat the 10-taps-a-second cap.
- **Phones:** building animations, ice chips and crystal particles run on the client only. Each plot shows one model per building type with a count badge. Reduced effects saves the most on a full server at night (see Sound and effects): across the ring with eight maxed plots, about 9% fewer triangles and 16% fewer draw calls. Every building, tool and plot mesh uses RenderFidelity Automatic (Roblox's level of detail), not Precise.
- **Streaming:** Workspace.StreamingEnabled is on, so distant plots stream out (target radius 240 studs, minimum 96, opportunistic stream-out). The plaza is a Persistent model (always loaded with its boards and chests); each station and the plot's own models are PersistentPerPlayer, always loaded for the plot's owner and streamed whole for everyone else. Plot models and their Block folders (the block's state) always reach every client, so ice blocks, beams, name tags and the Ice Comet (drawn by the client) work at any distance.
- **Analytics funnels:** Joined, First tap, First building, First rescue, First pet equipped, First upgrade, Tutorial done, First rebirth, plus a shop funnel. Three progression funnels (each step once per player): layers reached (1-6), rebirth ranks (every rank, 1-10) and the daily calendar's first week. Custom events count Crescendos, finishers, codes redeemed and daily rewards claimed; every event is listed in `docs/ANALYTICS.md`.
- **Analytics events:** the crystal economy (every source: taps, Auto Pick, buildings, rescues, Comet Power's and the Server Frost Rush's share, the daily calendar, offline earnings, codes, bundles; every sink: buildings, upgrades), sent in 5-minute batches per player; Ice Comet landings and taps as custom events (IceCometSpawned, IceCometTapped); referrals (ReferralJoined, ReferralRewarded); the DailyStreak funnel.
- **Updates:** restarting servers for an update saves everyone and shows "Updating the game, back in a moment" while players move to a new server (a reserved holding server when servers are shut down instead). The developer can announce a message to one server or all of them from the admin window.

## Data and code structure

A plan for Claude Code: what is saved, where the numbers live, and how the client talks to the server.

**Saved player data (schema 1).**

| Field | Type | Reset on rebirth |
| --- | --- | --- |
| crystals | number | Yes |
| crystalsThisRun, crystalsAllTime | number | This run only |
| blockLevel | number | Yes (back to 1) |
| currentBlock | { creatureId, hpLeft, variant and title (rolled with the block), oneIn (the creature x variant "1 in X" the reveal's rules use), exactOneIn (the exact result's "1 in X", creature x variant x title: what players see), oneInLucky, guaranteed (the first run's Rare or the pity's Epic: "Guaranteed!"), pity (rolled by the pity) } | Yes |
| buildings | map of buildingId → count | Yes |
| upgrades | list of upgradeIds | Yes |
| equippedTool | tool tier held, or none (the best owned) | Kept, but ignored until that tool is owned again (the best owned is held) |
| pets | list of { uid, creatureId, golden, variant (absent = Normal), title (absent = no title), locked } | No |
| equipped | list of pet uids | No |
| bookSeen | map of creatureId → rescue count | No |
| variantsSeen | map of variant → true: the variants the player has rescued (a new one plays the full roulette) | No |
| bookTitles | map of creature → its rarest title rescued (the Book's entry shows it) | No |
| frostCores, rebirths | number | No (they grow) |
| maxLayerOpened | number | No |
| creaturesRescued | number | No |
| pity | number (rescues from Ancient Ice since the last Epic or better: the pity, see "Glacier depth"; absent = 0) | No |
| tutorialStep, codesRedeemed, lastOnline | various | No |
| purchaseIds | list (receipt de-duplication) | No |
| luckPotion | seconds of Luck Potion left (counts down only in the game) | No |
| daily | the 7-day calendar: { day (next to claim, 1-7), lastClaim (UTC day number), weeks (completed) } | No |
| exclusiveTools, equippedExclusive | the daily calendar's exclusive tools won, and the one held | No |
| referrals, referredBy | { count, ids, lastAt } plus pending (written by other servers, merged); who invited this player | No |

**Config modules** (all numbers live here, never in gameplay code):

- `LayerConfig`: layers, level ranges, ice look ids, rarity odds.
- `CreatureConfig`: the 22 creatures, rarity, first layer, model ids.
- `LuckConfig`: luck's cap, what it multiplies, every source's bonus and the potion's time; `RouletteConfig`: the roulette reveal (the ladder, the full/quick rule, every timing and colour); `VariantConfig`: the variants (odds, bonus, looks, announcements).
- `BuildingConfig`: base cost, damage/s, pad, the five station models, upgrade parts.
- `UpgradeConfig`: every upgrade, cost, effect, unlock rule.
- `RebirthConfig`: Frost Core formula, rank titles and colours, which layer each rank opens.
- `MonetizationConfig`, `CodesConfig` (server only), `AnalyticsConfig`.

**Remote events** (the client only asks; the server decides):

| Remote | Client sends | Server does |
| --- | --- | --- |
| TapBatch | Tap count for the last 0.25 s | Clamps to 10/s, applies damage |
| BuyBuilding | buildingId, amount | Checks price, adds buildings |
| BuyUpgrade | upgradeId | Checks unlock rule and price |
| EquipPet, CombineGolden, DeletePet | Pet uids | Checks ownership and slots |
| Rebirth | Nothing | Checks requirement, resets, grants Frost Cores |
| RedeemCode | Code text | Server-only code table; answers the result (Success, NotFound, Expired, AlreadyUsed) and the rewards given |
| CometTap | Nothing | Only next to a standing Ice Comet, once per player per comet: gives Comet Power |
| DailyRequest | "Claim" | One claim per UTC day: the day's rewards |
| EquipTool | A tool tier, or an exclusive tool's id | Checks it's owned (this run, or won), puts it in the hand |

State flows back as player attributes (crystals, rate, block HP, rarity glow) and a few events (rescue reveal, new layer, Ice Comet).

## Reuse, build plan and out of scope

About half of this game already exists in Steal Safari Pets, which is what makes one week realistic.

| Reused from Steal Safari Pets | Used here for |
| --- | --- |
| PlayerData | Saving, schema versions, Studio-safe stores |
| Monetization config, receipts, gifts | All passes and products |
| UIKit and UITheme | HUD, panels, shop |
| Debug menu (F2) and admin window (F3) | Add crystals, force a rescue, set block level, pick the creature inside, spawn an Ice Comet |
| Egg hatch animation and voxel pipeline | The rescue moment, the creatures and buildings |
| Offline earnings, codes, analytics funnels | Same systems, new values |
| Group upload tool and launch skills | Assets and launch |

**Build plan:**

1. **Day 0:** finish this doc, copy the template repo, create the group game and the products.
2. **Day 1:** greybox ice block with HP, tap batching, crystals, saving.
3. **Day 2:** buildings, upgrades, the server tick, economy simulation.
4. **Day 3:** the ice look (silhouette, glow, crack stages), the rescue moment, pets, equip slots, voxel models (overnight run).
5. **Day 4:** glacier layers, the Creature Book, rebirth, the Ice Comet, monetization, tutorial, funnels.
6. **Day 5:** polish, phone, gamepad and 2-player tests, bug bash.
7. **Day 6:** icon, thumbnails, video, private test with friends.
8. **Day 7:** launch, watch live servers, hotfix.

**Out of scope for v1:** trading, tapping friends' ice, zones, seasonal events, a second prestige layer.

**Open questions:**

- Names and looks for the 22 launch creatures.
- Whether the silhouette shows the exact creature or only a rough shape until 40%.
- Whether phones can handle see-through ice, lights and buildings animating in 8 plots at once.
