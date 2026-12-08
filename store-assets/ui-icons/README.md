# UI icons

The in-game button and window icons: 256x256 PNG, transparent background, no text (except the pick tiers' numeral
badge), a thick dark outline (about 7 px) so they read at 48 px on a coloured button. Uploaded as group 921449746
(`upload_manifest.json`; ids in `UITheme.Icons`). Made by `tools/icons/render_icons.py`
(headless Blender, `ui` mode: the game's own creature models, the tier-1 building stations from
`store-assets/buildings/<Id>/<Id>.blend`, the ice pick tiers and simple props) and `tools/icons/compose_icons.py --ui`
(Pillow: outline, soft glow, shadow, sparkles, small 2D extras). Regenerate with
`python tools/icons/compose_icons.py --ui --render` (or name some: `--ui --render Pets Home`; `--ui` alone composes
again from the last renders). `contact_sheet.png` shows each icon on its card colour at 96 px and 48 px, plus a copy
on a checkerboard.

| File | Used for | What it shows |
|---|---|---|
| `Build.png` | Build menu button (orange) | The tier-1 Ice Pick Post station with a chunky hammer |
| `Upgrades.png` | Upgrades menu button (green) | The gold ice pick in front of a big green up-arrow |
| `Pets.png` | Pets menu button (pink) | Snow Bunny, cheering |
| `Book.png` | Creature Book menu button (teal) | A chunky icy-blue book with a gold paw on the cover, Penguin Chick peeking over the top |
| `Rebirth.png` | The rebirth everywhere: the REBIRTH menu button (purple), the Rebirth window's corner badge | Our own drawing (2D, `flat_Rebirth`): a ring of two chunky glossy curved arrows chasing each other clockwise, the red one over the top and the white one underneath, each with a big pointed head, a darker side under its face, a curved gloss along its outer edge and the thick dark outline |
| `Settings.png` | The HUD's round dark settings button (top right) | A chunky pale steel-blue gear, eight rounded teeth, a hole in the middle, the thick dark outline (2D, `flat_Settings`) |
| `Music.png` | The Settings window's music volume row | Two purple eighth notes joined by a thick beam (2D, `flat_Music`) |
| `Sound.png` | The Settings window's sound effects volume row | A sky-blue speaker with two sound waves (2D, `flat_Sound`) |
| `Effects.png` | The Settings window's reduced effects switch | A big gold four-pointed sparkle and a small one (2D, `flat_Effects`) |
| `AutoEquip.png` | The Settings window's auto-equip switch | A pink paw print: a pad and four toes (2D, `flat_AutoEquip`) |
| `DayNight.png` | The Settings window's day-night cycle switch | A sun with short rays behind a crescent moon (2D, `flat_DayNight`) |
| `SantaHat.png` | The Settings window's Santa hats switch | A red Santa hat bending over, a white fur band and a white pompom (2D, `flat_SantaHat`) |
| `Padlock.png` | A locked pet's card in the Pets window (top right) | A chunky gold padlock, a steel shackle and a dark keyhole (2D, `flat_Padlock`) |
| `FrostLock.png` | An Advent calendar door that can't open yet ("frosted shut") | The padlock in ice blue, snow heaped along its body's top and a white snowflake where the keyhole would be (2D, `flat_FrostLock`) |
| `Megaphone.png` | An admin's announcement (the server message panel) | A red megaphone pointing right with a white rim at its mouth, a steel back, a dark handle and two gold sound waves (2D, `flat_Megaphone`) |
| `Bin.png` | The Pets window's "Delete all below" choices | A red bin with a lid and handle and three grooves down its front (2D, `flat_Bin`) |
| `Home.png` | Home menu button (ice blue) | A cosy ice-brick igloo with a snow cap and a warm glowing doorway (reads better at 48 px than the wide plot gate) |
| `Shop.png` | Shop menu button (glacier blue) | An open wooden treasure chest heaped with cyan crystals |
| `Codes.png` | Codes menu button (slate) | A gold ticket with a blue snowflake and a tear line |
| `Building_IcePickPost.png` | Build window | The tier-1 Ice Pick Post station, three-quarter view |
| `Building_ChiselMill.png` | Build window | The tier-1 Chisel Mill station, same camera |
| `Building_IceDrill.png` | Build window | The tier-1 Ice Drill station, same camera |
| `Building_HeatLamp.png` | Build window | The tier-1 Heat Lamp station, same camera |
| `Building_WreckingCrane.png` | Build window | The tier-1 Wrecking Crane station, same camera |
| `Building_FlamethrowerTurret.png` | Build window | The tier-1 Flamethrower Turret station, same camera |
| `Building_LavaPump.png` | Build window | The tier-1 Lava Pump station, same camera |
| `Building_SunMirrorTower.png` | Build window | The tier-1 Sun Mirror Tower station, same camera |
| `Tool1.png` ... `Tool18.png` | Upgrades window and its Tools tab, the 18 tools | Each tool leaning right with its head at the top (its own model from tools/blender/tools_tiers.py), a glow of its spark colour (IceLooks.ToolSparks) behind the head, and a round tier badge (bold white 1-18, dark outline) in that colour bottom right; the magical tiers 11-18 get a sparkle. `Pick1.png` ... `Pick6.png` are the retired ice picks' icons (no longer used) |
| `FrostTouch.png` | Upgrades window, Frost Touch | The iron pick with ice on its head inside a glowing cyan frost swirl, snowflakes |
| `BiggerBurst.png` | Upgrades window, ice upgrade | A fountain of cyan crystals bursting up out of a shattered ice block |
| `CrystalYield.png` | Upgrades window, ice upgrade | A crystal pile with a green 3D plus |
| `FastSled.png` | Upgrades window, ice upgrade | A wooden sled on metal runners carrying an ice block (a pet silhouette inside), speed streaks |
| `UpgradeBadge.png` | Overlay on a building icon (building upgrades) | A green up-arrow |
| `RebirthBadge.png` | Retired (the Rebirth window wears `Rebirth.png` now); was the Rebirth window's big corner picture (~170 px) | Two glossy ice circular arrows (pale cyan to white) chasing round a glowing faceted Frost Core |
| `FrostCore.png` | Frost Cores (Rebirth window, rewards; reads at 40-90 px) | The faceted glowing ice-blue Frost Core with three tiny ice shards floating round it |
| `Rank0.png` | Rebirth rank badge: no rank yet | A chunky slate grey-blue shield with a light rim and a pale snowflake, no stars |
| `Rank1.png` | Rebirth rank badge: rank 1 | The same shield in light blue, one gold star, a small white snowflake by the point |
| `Rank2.png` | Rebirth rank badge: rank 2 | Teal, two gold stars |
| `Rank3.png` | Rebirth rank badge: rank 3 | Purple, three gold stars |
| `Rank6.png` | Rebirth rank badge: rank 6 | Gold, four white stars, a sparkle |
| `Rank10.png` | Rebirth rank badge: rank 10 | A rainbow shield (the hue runs across it), five white stars, sparkles |
| `UnlockPetSlot.png` | Rebirth window: what a rank opens (a pet slot) | Arctic Fox Kit on a round glowing ice pedestal, a green 3D plus at the upper right |
| `UnlockLayer.png` | Rebirth window: what a rank opens (an ice layer) | A stack of three ice layers (pale blue, deep blue, black ice with glowing orange veins: the Frozen Core) and a green down-arrow |
| `IceBlock.png` | Block level | A rounded ice block with a Snow Bunny silhouette and a soft glow inside |
| `CrystalPile.png` | Welcome Back screen, the hero picture (~200 px), and small in a row | A big heap of cyan crystals with a big crystal on top |
| `RobuxItems.png` | Rebirth window: "your Robux purchases are kept" | A purple gift box with a gold ribbon and bow |
| `WelcomeClock.png` | Welcome Back screen, big corner badge (~170 px) | An ice-blue alarm clock (white face, dark hands at 10:10, gold bells, little feet) with a cyan snowflake badge over its lower right |
| `Sunburst.png` | Welcome Back screen, behind the crystal pile (tinted gold and turned slowly) | 512x512, 16 white rays, long and short in turn, fading out to the edges and a little at the centre; no outline (2D) |
| `Tick.png` | Before/After and checklist ticks | A chunky green tick with a lighter top, thick dark outline (2D) |
| `ArrowRight.png` | Between the "Before" and "After" cards | A chunky white to light blue arrow pointing right, thick dark outline (2D) |
| `Breaking.png` | "+25% breaking" on pet cards and in the Pets window (22-40 px) | A chunky steel ice pick swung down at an angle (handle up right), its lower point striking a white-cyan impact star (2D), four ice chips flying |
| `IceComet.png` | Ice Comet announcement (~120 px) and its small chip (~36 px) | A faceted icy-blue rock, white frost on its top facets, glowing cyan cracks with gold cores, a three-lobed cyan tail swooshing to the upper right (2D), sparkles |
| `Layer1.png` | Ice layer badge (~56 px, the level number over its lower part): Fresh Snow | A packed snow block (white top, cool blue sides) with a lumpy drift heaped on top. Layer1-Layer6 share one block, one camera and one framing (centred, a little high) |
| `Layer2.png` | Ice layer badge: Blue Ice | A clear pale blue block with two white shine streaks |
| `Layer3.png` | Ice layer badge: Ancient Ice | A deep blue block with bubbles (white-rimmed, a glint each) trapped near its surface |
| `Layer4.png` | Ice layer badge: Crystal Ice | A clear cyan block with faceted crystal clusters growing out of its top, a sparkle |
| `Layer5.png` | Ice layer badge: Primordial Ice | A dark teal block with glowing green-cyan veins |
| `Layer6.png` | Ice layer badge: Frozen Core | A black ice block lit from inside, glowing orange veins with yellow cores |
| `ShatterBurst.png` | The "SHATTER NOW!" button, sticking out past its left edge (~130-160 px) | An ice block burst into twelve chunks and shards flying outward, a white flash between them and a jagged yellow lightning burst with zig-zag bolts behind (2D) |
| `Crystal.png` | The crystal counter on the HUD (~70-90 px) | One big faceted cyan crystal, standing up and a little tilted, its top facets bright, a soft cyan glow, two sparkles |
| `EmptyBox.png` | Empty states ("nothing yet", ~120 px) | An open, empty wooden crate (planks, corner posts, a diagonal brace) with snow on its rim and two snowflakes floating above it |
| `Creature_<Id>.png` (18) | Creature portraits: the Pets window, the Book, cards; shown in colour and tinted to a dark silhouette (ImageColor3) | Each creature's own model (`store-assets/creatures/<Id>/<Id>.blend`, Idle pose), one turn and one camera for all 18 (a three-quarter front view, facing left), full colour, filling the frame the same way; no glow, no drop shadow and a crisp outline edge, so the tinted silhouette stays clean. Ids: SnowBunny, PenguinChick, FrostMouse, PuffinPal, ArcticFoxKit, SealPup, SnowyOwlet, IceHedgehog, PolarBearCub, GlacierOtter, FrostTurtle, MiniYeti, CrystalStag, IceWolfPup, FrostDragonHatchling, SnowPhoenix, AuroraFox, SpiritWhale |

`Sunburst`, `Tick` and `ArrowRight` are drawn in Pillow (`UI_FLAT` in `compose_icons.py`, no Blender):
`python tools/icons/compose_icons.py --ui Sunburst Tick ArrowRight`.
