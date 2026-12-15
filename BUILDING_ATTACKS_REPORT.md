# Building attacks: report

Branch `building-attacks` (from `main` at bde3e41). Not merged: for you to try in Studio first. Nothing was published.

Every building now visibly reaches the ice block and hits it, on its own rhythm, with its own sound. The design is in
`docs/GAME_DESIGN.md` ("How each building attacks" under Buildings in detail, plus Effects and auras and Sound and
effects).

## Progress

| Step | State |
| --- | --- |
| 0. Before: what the buildings did, measured in Play | Done (below) |
| 1. Each building's attack, every tier | Built (`AttackConfig`, `AttackRules`, `BuildingAttacks`) |
| 2. On the block: marks, jolts, never over your own hit | Built |
| 3. Timing: client-side, own rhythms, speed with copies, faded, soft, reveal pause | Built |
| 4. Sound: 8 hits + a thump, style A, uploaded | Built and uploaded (moderation: see Sounds) |
| 5. Performance and settings | See Performance |
| 6. Debug "Building attacks: show all" | Built |
| 7. Checks | Specs pass (48/48); Play checks, text audit and perf: see below |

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
  `tools/make_particle_textures.py`), uploaded as the group.
