# Rescue Pets From the Ice

## Purpose

Help build Rescue Pets From the Ice, a Roblox game, while teaching the developer Roblox development. The design is in [`docs/GAME_DESIGN.md`](docs/GAME_DESIGN.md), the source of truth for gameplay rules, numbers and features.

Priorities, in order:

1. Fun and reliable gameplay
2. Simple, maintainable architecture
3. Security for important game state
4. Incremental development
5. Scalability when justified

Do not over-engineer early versions of the game.

## Ids

Use exactly these. Never guess another id; if one is needed and not listed here or in a config, ask.

| What | Id |
|---|---|
| Group (owns the game and every asset) | 921449746 |
| Universe | 10778596196 |
| Start place | 88645847284794 |
| Developer's user id (admin allowlist) | 11704150663 |
| GitHub repository | https://github.com/cherrytn1738/Rescue-Pets-From-the-Ice (default branch `main`) |

Game pass and developer product ids go in `src/replicated/MonetizationConfig.luau` once they are created on the Creator Hub (`docs/ROBUX_PRODUCTS.md`).

## Development Environment

- Windows 10
- Roblox Studio, Luau
- Rojo 7.7.1, pinned in `rokit.toml`; repository `.luau` files are the source of truth
- Roblox Studio MCP (`Roblox_Studio`, defined in `.mcp.json`) for inspecting and testing the open place
- Blender MCP (`blender`, defined at user scope) for building models
- Git/GitHub for version control

Edit script source in the repository. Use Studio/MCP to inspect and test the live game and to manage non-script objects (parts, models, terrain, lighting). Never edit Rojo-managed script Source in Studio.

Keep the Rojo mappings in `default.project.json` stable unless a feature needs a change.

## Rules

- **Server-authoritative.** The server owns every important value; the client asks and the server checks and decides (see Architecture Principles).
- **Secrets.** Never commit, print, echo or log a secret. The Open Cloud API key comes only from the `ROBLOX_API_KEY` user environment variable: never put it on a command line, in a file or in code. Check it only as set/missing (`if ($env:ROBLOX_API_KEY) { "set" } else { "missing" }`).
- **Studio never touches live DataStores.** Studio playtests use the Studio stores (`IcePets_PlayerData_Studio`, `IcePets_PlayerData_StudioFresh`). `StudioUseLiveSaves` exists for a deliberate, announced check only. Specs use fakes and never touch any real store.
- **Never force-push** (`git push --force`, `-f`, `--force-with-lease`), and don't rewrite pushed history.
- **Uploads always go to group 921449746.** Every mesh, image, audio file, model and product icon is created by the group: `creationContext.creator.groupId = "921449746"` in Open Cloud's `/assets/v1/assets` request, never a `userId` and never another group. Use `python tools/upload_models.py <files>` (`.fbx` Models, `.png`/`.jpg` Images, `.ogg`/`.mp3` Audio, `.rbxm` Animations: KeyframeSequences from `tools/make_swing_animations.py`). It keeps an `upload_manifest.json` beside the files (asset ids, hashes, creator), skips unchanged files, updates group-owned Models in place, and makes a NEW asset for a changed picture, sound or animation (swap the new id into the game). If Roblox refuses an audio upload (a quota, ID verification), it stops and prints Roblox's message: report it, don't work around it. `--dry-run` sends nothing; `--check` re-reads moderation.
- **The voxel skill (`lihfolk-stud-voxel`) is for pets only**, never for buildings, terrain, props or the map.
- **Nothing from Steal Pets.** This repo started from copies of Steal Pets' reusable systems. Never reuse that game's DataStore names, asset ids, product ids, group or universe, and never edit its folder (`../StealPetsFromOthers`).

## Working Style

The developer is learning Roblox development. Explain important Roblox concepts clearly, but avoid unnecessary theory.

Before a significant change:

1. Inspect the relevant files and Studio objects first.
2. Preserve working behavior unless the change requires replacing it.
3. Explain the intended change briefly.
4. Implement the smallest coherent milestone.
5. Check the result for obvious problems.
6. Playtest through MCP when useful.
7. Report what still needs manual checking in Studio.

For small changes, bug fixes and obvious tasks, skip the explanation and make the change.

Prefer finishing coherent milestones over many tiny steps. Do not make unrelated changes while building or debugging a feature.

## Game Identity

See [`docs/GAME_DESIGN.md`](docs/GAME_DESIGN.md) for what the game is, its core loop and its established decisions. Do not reconsider a decision written there unless explicitly asked. Pet names, models, art, UI and branding are original.

## Current Development Priority

Setup is done: Rojo, MCP, the save, monetization plumbing, the UI kit, the debug and admin windows, codes, offline earnings and analytics helpers. There is no gameplay yet; an empty baseplate with the HUD shell is the expected state.

Next: the first milestone from `docs/GAME_DESIGN.md`. Do not assume planned work is implemented; inspect the repository and Studio first.

Keep placeholder balance values configurable, in config modules under `src/replicated/`. Every number from the design lives in a config, never in gameplay code:

- `LayerConfig`: the six ice layers (levels, look, rarity odds), the floor layer, block HP (`BlockHp(level)`: 1.5x a level, 1.22x past level 40), crack stages, block size, `LayerForLevel`.
- `CreatureConfig`: rarities (bonus, glow, announced), the 22 creatures (rarity, first layer, look, `ModelId`), pet rules, Creature Book rewards, `PoolForLayer`.
- `BuildingConfig`: the eight buildings (base cost, damage/s, pad, station looks, upgrade parts), cost growth (`Cost`, `CostOfNext`), Masterwork.
- `UpgradeConfig`: the 18 tools (tap damage, cost, family, the block level each unlocks at: `UnlockLevel`), Frost Touch, building upgrades, ice upgrades, and `Upgrades` (every upgrade's saved id and cost).
- `LightingConfig`: the day-night cycle. Three looks (`Day`, `PinkDusk`, `Night`), each the Lighting service, Atmosphere, Bloom, ColorCorrection, SunRays, its own skybox (`tools/make_skybox.py`) and whether the lamps and the aurora are on; `Style` (Unified Lighting: `LightingStyle` Realistic, `PrioritizeLightingQuality` off); `Default` (`PinkDusk`) is the fixed look (Edit mode, the cycle off in Settings); `Cycle` (order, minutes, fade, fast cycle); `LookAt`/`LookFor` (the look for a time); `Aurora`; `Lamps`. `LightingService` publishes the cycle's start (Workspace attributes `DayCycleStart`, `DayCycleSpeed`, `DayCycleLook`) and places the lamps; `DayNight.client` applies the look on each client; `tools/studio/lighting.luau` applies the default in Edit mode. The night uses a morning `ClockTime` and draws the moon as its sun on purpose: at a night `ClockTime` Roblox darkens a custom skybox nearly to black.
- `RebirthConfig`: Frost Cores (`FrostCoresFor`), ranks, pet slots and layers they open, what a rebirth resets.

The specs `tests/<Name>Config.spec.luau` read the design doc's own tables (`tests/DesignDoc.luau`; the runner sends `docs/*.md` as sources), so a config and the doc can't drift apart silently: when the doc's numbers change, change the config in the same commit. Ids (creatures, buildings, upgrades, layers) are saved: never rename one.

## Architecture Principles

The server controls or validates:

- currency, rewards and progression
- purchases, prices and ownership
- which pets each player has rescued and owns
- important gameplay results
- everything that is saved

The client handles:

- input
- UI
- camera
- animations
- local visual and audio feedback

Never trust client-sent values for rewards, prices, ownership, progression, multipliers or results. The client asks; the server checks and decides.

Keep RemoteEvents few and declared in `default.project.json`. On the server, check every remote argument (type, range, rate).

Do not add frameworks, service layers, dependencies or abstractions unless they solve a real current problem.

## Roblox Studio MCP Rules

Before changing an existing system:

- inspect the relevant DataModel hierarchy and read the relevant repository files
- check existing properties and configuration instead of guessing
- avoid duplicating Instances that already exist

When making changes:

- edit repository source and let Rojo sync
- use Studio/MCP for runtime tests and non-script objects
- keep object names descriptive and consistent

After implementing, check Studio's Output for errors, playtest through MCP when relevant, and report what still needs manual checking. Judge visual correctness from a playtest, not from properties alone.

Known Studio/MCP behavior:

- Before trusting a test, confirm Studio has the edited code (search the script's Source). If Rojo stopped, Studio silently runs old code.
- Studio's MCP server only finds an open Studio a few seconds after it starts: call `list_roblox_studios` (retry for a few seconds) before other tools.
- `screen_capture` needs Studio in the foreground; in the background it comes back black or grey. Take one capture per call: a timed-out capture can arrive as the next call's result.
- Edit-mode tweens don't step while Studio is in the background, so UI timing checks can fail there.
- If `start_stop_play` hangs on "Start play hasn't finished yet", start Play from Edit with `task.spawn(function() game:GetService("StudioTestService"):ExecutePlayModeAsync({}) end)` and wait in a separate call.
- `require()` from `execute_luau` gets its own copy of a module, so state set up by the game's scripts isn't there. Drive UI by clicking the real buttons with `user_mouse_input`.
- `user_mouse_input` x/y are GUI coordinates (below the top bar, like `Camera:WorldToScreenPoint`), not the captured image's pixels; prefer `instance_path`. A single `mouseButtonClick` sometimes doesn't register on a kit button: send `mouseButtonDown`, a short wait, `mouseButtonUp`.
- MCP can't run Import 3D or click the Rojo plugin. Ask the developer.
- Lighting uses Unified Lighting: `Lighting.Technology` no longer exists in Studio. `Lighting.LightingStyle` is Realistic and `PrioritizeLightingQuality` is off (the developer's choice); both are in `LightingConfig.Style`, which `LightingConfig.Apply` sets (scripts and MCP can read and set them), so nothing about the lighting technology needs checking by hand.
- A plot maxed with the debug menu at a low block level shatters every block the tick it arrives, so the ice block is never seen. Set the block level high (debug `SetBlockLevel`, e.g. 400) before judging the block or taking screenshots. The `SetRebirths` debug action changes the rank colour only after a respawn or a rescue.
- `ProximityPromptService.Enabled` is saved with the place. `UIKit` switches it off while a window is open, so never run `UIKit` (or a window script) in Edit mode. `UIKit` turns prompts back on when it loads on a client.
- 2-player tests: from Edit, `task.spawn(function() game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, {}) end)`; after about 20 s `list_roblox_studios` shows a server and two clients. End it with `StudioTestService:EndTest("done")` on the server instance. Test players have negative user ids (Player1 = -1): never treat only positive ids as real players.
- `execute_luau` puts `CurrentCamera.CameraType` back to what it was when the script started, once the script ends. To change it for good, set it from a `task.delay` (the thread outlives the script). A `RunService:BindToRenderStep` can only be unbound by the script run that bound it.
- Studio's Device Simulator (`StudioDeviceSimulatorService`, plugin context: `execute_luau` in Edit) can switch the device (`hd_1080`, `average_windows` 1366x768, `xbox`, `ps5`) and the scaling. Use Fit to Window: "Scale to Physical Size" draws a 1080p TV bigger than the viewport, with scrollbars, so the game looks zoomed in and windows look cut off (it isn't the game). A console device makes `GuiService:IsTenFootInterface()` true.
- Overnight runs: Windows turns the display off after 10 idle minutes, and then every `screen_capture` times out.
- Studio in the background runs Play at 15 fps: a frame time of exactly 66.7 ms is that, not the game. Bring Studio to the front before timing frames (PowerShell: `(New-Object -ComObject WScript.Shell).AppActivate((Get-Process RobloxStudioBeta | Where-Object MainWindowHandle -ne 0)[0].Id)`).
- A Play that ends abruptly (a crash, a kick) can leave the save's session lease held: the next Play is kicked ("data is still in use by another server") for up to `LEASE_SECONDS` (3 minutes). Wait it out, or use `StudioFreshSave`.
- The avatar uses the new joints (AnimationConstraint + BallSocketConstraint, no Motor6Ds). Animations still play through the Animator; a joint's pose is its `Transform`.

## Rojo Workflow

The repository is authoritative. Rojo maps:

- `src/server` -> ServerScriptService
- `src/replicated` -> ReplicatedStorage (plus the RemoteEvents and RemoteFunctions declared in `default.project.json`)
- `src/player` -> StarterPlayer.StarterPlayerScripts

`Name.server.luau` is a Script, `Name.client.luau` a LocalScript, `Name.luau` a ModuleScript.

Normal workflow: Design -> Edit files -> Rojo sync -> Test in Studio -> Fix -> Commit -> Push

- Never edit Rojo-managed scripts in Studio, and never treat the place as the source of truth for scripts.
- Delete synced files one at a time, never a whole synced folder at once (that has crashed `rojo serve`). After deleting, check `rojo` is still running.
- After a Rojo restart, the developer reconnects the Studio plugin by hand.
- Hand-built objects (models, parts, terrain, lighting) live in the place file, not in Git. Keep them out of Rojo-mapped services (use Workspace or ServerStorage), and remind the developer to save and back up the place after changing them.

## Development Workflow

Design -> Implement -> Test -> Fix -> Commit -> Continue

Before significantly changing a working system, consider a Git checkpoint.

For debugging:

1. Identify the likely cause.
2. Inspect only the relevant code and objects.
3. Make the smallest useful change.
4. Test it.
5. Avoid unrelated refactoring.

If a cosmetic issue doesn't block the milestone, record it for later polish.

For long unattended runs: work on a branch, commit after each phase, and keep a report file updated after each step (done, failed, still to do by hand, what to look at by eye).

Pushing and destructive git commands (reset, clean) are the developer's call. Force-pushing is never allowed.

## Testing

- Specs live in `tests/` (not synced). Each `Name.spec.luau` returns `function(sources)` and returns its number of passed checks. It loads the modules it tests with `loadstring(sources.X)()` and swaps their globals with `setfenv` for fakes (players, `tests/FakeDataStore.luau`, MarketplaceService, a clock).
- Bar chipping proof: `python tools/bar_chip_strips.py` (solo Play, Device Simulator on HD 1080 at Actual Resolution) taps once at 80, 50 and 10% HP and saves 8 frames 0.03 s apart to `store-assets/visual-review/ui/bar_chip_<percent>.jpg`, logging each chip's position next to the fill's edge and the two ends.
- Review sheets: `python tools/visual_review.py final` (the plaza and a plot, day and night, event on and off; opt-in like `behind-windows`), then `python tools/contact_sheet.py OUT.png PICTURES...` puts many pictures on one sheet (`store-assets/visual-review/FINAL_REVIEW.png` and `FINAL_REVIEW_PHONES.png`: every window, the HUD and the world).
- Gamepad reach: `python tools/gamepad_audit.py` (solo Play running) opens every screen the way a controller does (Return stands in for A: Roblox's keyboard UI navigation uses the D-pad's selection engine, and MCP can't send real gamepad buttons), walks the selection round it with the arrow keys and lists any control it can't reach; B must close it. `--size 1366x768` for another screen.
- Run them with the spec runner: `python tools/run_specs.py` (every spec) or `python tools/run_specs.py PlayerData Codes` (some). It needs Studio open with any place in Edit mode and "Enable Studio as MCP server" on. It sends every `.luau` file under `src/` and `tests/` to Studio as `sources` and runs each spec in Edit mode through Studio's MCP server, so nothing is synced into the place, nothing is left behind and Rojo doesn't need to be running. It exits non-zero when a spec fails.
- Specs never touch a real save, a live Instance or a real purchase.
- Every new system gets a spec, and every save change adds checks to `tests/PlayerData.spec.luau`.
- Command-bar helper scripts live in `tools/studio/`.

Studio-only test switches are Workspace attributes, read only when `RunService:IsStudio()` is true, and never saved. Remove each one before saving the place:

- `StudioFreshSave` (true): play as a brand-new player on a throwaway record (`IcePets_PlayerData_StudioFresh`, a new key every Play).
- `StudioUseLiveSaves` (true): Studio uses the LIVE store and warns in Output. Only on purpose, and say so first.
- `StudioTimeAway` (number, seconds): a joining player whose save has a leave time counts as away this long (`OfflineEarnings`).
- `StudioPaidRandomRestricted` (true): everyone counts as living where paid random items are restricted (`PaidRandomPolicy`).
- `StudioIgnoreOwnedPasses` (true): the passes Roblox says an account owns are ignored, so the developer's account (which owns every pass) plays as a normal player; a pass bought in the session, a gifted pass and a debug override still count. Takes effect at once (`GamePasses`; F2 "Ignore owned passes").
- `StudioScreenSize` (Vector2, set on the CLIENT): the UI lays out as if the screen were that size (phone checks; `UIKit`), with the touch layout (unless `StudioGamepad`).
- `StudioGamepad` (true, set on the CLIENT): `UIKit.UsingGamepad()` answers yes, for gamepad tests from MCP. With `StudioScreenSize` too, the UI keeps the PC layout (`UIKit.TouchLayout`), for a controller on a PC monitor.
- `StudioBarFreeze` (true, set on the CLIENT) and `StudioBarStep` (seconds): the block bar's own clock stops, and each step moves it on once (`tools/bar_chip_strips.py`: frame-by-frame pictures of the chipping).
- `StudioCrowd` (number, set on the CLIENT) and `StudioCrowdAt` ("Plaza" or "Plots"): that many stand-in players (copies of your avatar with your equipped pets, through PetFollow's real follow, detail and fades), round the plaza or at the other plots' tapping spots: a busy server on one client (`tools/studio/busy_server_perf.luau` measures it).
- `StudioTenFoot` (true, set on the CLIENT): `UIKit.IsTenFoot()` answers yes: the TV's bigger UI scale (`UITheme.Scale.TenFoot`), as on a console.
- `StudioAdventDay` (number 1-25): the advent calendar thinks today is that day of December (`AdventService`; debug "Advent: pretend today is day N"). The Christmas event itself is switched with the debug action "Christmas event: on or off, this test server" (a session override, never saved).

## Systems

What is already in the repo (copied from Steal Pets and stripped of that game):

- **Debug menu** (`DebugService`, `DebugActions`, `DebugRules`, `DebugConfig`; client `DebugMenu.client`, built with `ActionMenu`): **F2** or the small purple **DEBUG** button on the right edge. A target picker (any player here) and actions for the save (and, for performance tests, "Fill every empty plot with a maxed dummy plot" / "Free the dummy plots again") (save now, add crystals, set crystals (screenshots), set block level, set the tool tier, set the tutorial step, show it, reset to a fresh save that keeps receipts), offline earnings, analytics funnels, codes, Robux (give/remove a pass for this session, simulate a receipt or a gift, replay a duplicate receipt) the Studio switches and the day-night cycle (set the look, or a fast cycle, for the whole server), plus teleport, walk speed and respawn. A **Video** section (Studio only, for recording the game page's video; `VideoService`, client `VideoTools.client`, camera paths `VideoPaths`, spec `tests/Video.spec.luau`): hide or show the whole HUD (F2 still opens the menu), spawn an Ice Comet, a Legendary or Mythic block on your plot, equip all four giants (with session pet-slot passes if needed), start a rescue, pink dusk / day / night for everyone, and smooth camera moves (a slow orbit round your plot, a push-in on the ice block, a fly-over of the plaza; each holds its last frame until Stop). Everything resets when you leave Play: the first Video action that changes the save copies its gameplay, and `PlayerData.BeforeClose` puts the copy back just before the final save (Robux bookkeeping excepted). Access: everyone in Studio; live, only `DebugConfig.AllowedUserIds`, which is empty and must stay empty in shipped builds unless on purpose. The server checks every request (at most one every 0.1 s per player, `DebugConfig.RequestCooldownSeconds`); others are rejected and logged (`[Debug] REJECTED`). To add an action, add one entry to `ACTIONS` in `DebugActions.luau`; the server validates every input against its `Params`. Every new system adds debug actions for itself.
- **Admin window** (`AdminService`, `AdminCommands`, `AdminRules`, `AdminConfig`; client `AdminWindow.client`): **F3** or the small red **ADMIN** button. (While either window is open, both edge buttons slide to its left, so neither sits on top of it; on a screen too narrow for that they hide until it closes.) Live servers: only the developer (`AdminConfig.AllowedUserIds = { 11704150663 }`); everyone in Studio. Commands: ServerInfo, Announce and AnnounceAll (a filtered message to this server or every server, `Announcements`), Launch, Rocket, Jail (effects in `PlayerEffects`), Kick. Each prints `[Admin]` lines; others get `[Admin] REJECTED`. From MCP: `AdminRequest:InvokeServer("Run", { Action, Target, Args, Confirmed = true })`.
- **Robux** (`MonetizationConfig`, `MonetizationRules`, `Receipts` (the only `ProcessReceipt`), `Gifting`, `GamePasses`, `RobuxShop`, `PurchaseRewards`, `PaidRandomPolicy`, `RobuxPerks` (what every item does: the reward kinds Pass, CrystalBundle, ShatterNow, ServerFrostRush, MythicBlock (with a `Count` for the 3-pack), and the pass perks); `WelcomeBack` (the kind WelcomeBackDouble); client `ShopWindow.client`, `PriceCache`, `ShatterOffer.client`): every pass and product of the design doc exists on Roblox, created by `python tools/create_products.py` (Open Cloud, the API key's game-pass and developer-product scopes; safe to re-run, matches by name, and sets the doc's price and store description on any item (and its gift twin) whose Roblox one differs (PATCH, then read back; `--dry-run` first), manifest `store-assets/icons/products_manifest.json`), with its `Id` and `GiftId` in the config and in `docs/ROBUX_PRODUCTS.md`. Passes are gifted through a "Gift: <name>" developer product each, and a gifted pass is saved (`GiftedPasses`). The debug action "Show the target's Robux perks" prints every multiplier. To sell something new: create it on the Creator Hub, add it to `MonetizationConfig` with its real id, and register its reward kind in `PurchaseRewards.Kinds` (`{ CanGive, Give }`, plus optional `OnPrompt`, `OnPromptFinished`, `OnClose` hooks round Roblox's prompt for an offer bound to it; `CanGive`'s context has `Prompting = true` before a prompt); a reward kind that isn't registered is refused before the prompt, and its receipt answers `NotProcessedYet`, so no Robux is ever taken for nothing. An item without a real id runs a SIMULATED purchase in Studio through the real receipt handler; debug "Simulate a purchase from the shop" does the same for any product (prompt hooks, then the receipt), "Simulate a receipt" is a bare receipt. A product with `NoGift = true` has no gift twin and `ShopHidden = true` keeps it out of the shop window (Double Welcome Back). `[Purchase]`, `[Gift]` and `[PriceCheck]` lines in Output; pass ownership shows as `Owns_<Key>` player attributes; purchase notices go to the client on `PurchaseNotice`. The developer account counts as owning every pass: set `StudioIgnoreOwnedPasses` to play as a player without passes, or test a pass purchase as a Studio test player (Test > Clients and Servers). Paid random items must follow `PaidRandomPolicy` and show their odds.
- **Promo codes** (`CodeService`, `CodeRules`, `CodesConfig`; client `CodesWindow.client`): `CodesConfig` is server-only (a code never reaches a client before it is typed) and empty. A code's reward is a `PurchaseRewards` reward, so it needs a registered reward kind. Each player redeems a code once (`Codes` in the save); attempts are rate-limited. `[Codes]` lines in Studio.
- **Offline earnings** (`OfflineEarnings`, `OfflineEarningsRules`; client `OfflineEarningsPopup.client`): measures the time away from `PlayerData.TakeLeftAt` (or `StudioTimeAway`), capped by `OfflineEarningsRules.Settings`. Nothing is paid until gameplay registers an earner with `OfflineEarnings.SetEarner(function(player, data, secondsAway, settings) return amount, label end)`. The Welcome Back screen follows the player's `OfflineEarnings` attribute (JSON `{ Amount, Seconds, Capped, Label, At }`). `[Offline]` lines in Studio. Its x2 is the developer product Double Welcome Back (19, `WelcomeBack`, `WelcomeBackRules`, spec `tests/WelcomeBack.spec.luau`): every payout saves an offer (`data.WelcomeBack = { Amount, At, Prompted? }`, `OfflineEarnings.OnPaid`); the screen shows x2 while the `WelcomeBackOffer` attribute (`{ Amount, Until }`) says it's open (10 minutes); a receipt pays only a prompted offer, its saved amount, once; Claim! closes it (PurchaseRequest "CloseOffer"); a prompted offer survives a rejoin for a day so a late receipt still pays what was bought.
- **Analytics** (`Analytics` on the server, `AnalyticsConfig` and `AnalyticsRules`): Roblox's AnalyticsService, server only. In Studio nothing is sent; each step prints an `[Analytics]` line instead. Only the player object, step numbers and config names are sent, never names or ids. The one-time onboarding funnel (`AnalyticsConfig.Onboarding`, empty until the game adds steps; logged in order, early steps wait in the save's `Funnels.Waiting`) and the Robux shop funnel (1 Opened shop, 2 Viewed item, 3 Prompt shown, 4 Purchased; the window reports on `ShopVisit`). Two progression funnels, each step once per player ever, under one funnel session per player (a random id in the save): `LayersReached` (layers 1-6) and `RebirthRanks` (ranks 1, 3, 6, 10), logged after a load, a rescue and a rebirth (`Analytics.Progress`). Crystal economy events (currency "Crystals", `AnalyticsConfig.Economy`): every grant names its source (`Economy.Grant(player, data, amount, source, sku)`: taps, Auto Pick, buildings, rescues, Comet Power's (`IceComet`) and the Server Frost Rush's share of boosted grants, daily chest, offline, codes, bundles) and every purchase its sink (buildings, upgrades); steady flows are added up per player and sent every 5 minutes, on leaving and at shutdown (debug "Analytics: send the batched crystal events now"). Custom events `IceCometSpawned` (a comet landed; logged for every player in the server, value = players there) and `IceCometTapped` (value = Comet Power's breaking multiplier). **Never rename or reorder a step, funnel, currency, source or event** once live; add new ones at the end.
- **Live ops** (`SoftShutdown`, `Announcements`; client `ServerNotices.client`): when servers restart for an update (Creator Hub > the game > Configurations > Server management > Restart Servers, "only outdated versions"), every save is written and players see "Updating the game, back in a moment" while Roblox moves them to a new server. "Shut Down All Servers" does the same through a temporary reserved server (the holding server, which runs nothing but the way back; ServerMain checks `SoftShutdown.IsHoldingServer()` first). A delayed restart warns everyone ("update coming", again at one minute). The admin window's Announce (this server) and AnnounceAll (every server, MessagingService; never published from Studio) show a filtered message panel. Debug: "Soft shutdown: show everyone the update screen" and "the 'update coming' warning".
- **UI kit**: see UI below.
- **Building and tool models** (uploaded as group 921449746; ids in `ASSET_IDS.md`, written into `BuildingConfig.ModelIds`, `UpgradeConfig.ToolModelIds` and `EffectsConfig.Textures` by `python tools/write_asset_ids.py` after `tools/upload_models.py`). The tools are built by `tools/blender/tools_tiers.py` (one builder per family, every tool's handle along +Y with its striking side toward -X; `store-assets/tools/Tools_manifest.json` feeds `BuildingModels.Tools` through `python tools/make_building_models.py`). Studio templates live in the place file: `ServerStorage.BuildingTemplates.<Id>.T<tier>` (a Model with a `Root` PrimaryPart carrying the named attachments, and `Upgrades.U1..U5`; every MeshPart RenderFidelity Automatic, for phones) and `ServerStorage.ToolTemplates.Tool<tier>` (Tools: a drill's bit on a Weld `BitJoint`, a `SwingTrail`), built in Edit mode by `tools/studio/build_templates.luau` (one set at a time: `ONLY = "IcePickPost"`, ..., `"Tools"`). Rebuild them after re-uploading a model, then save the place. `PlotService` clones the tier's station onto its pad facing the ice (a greybox stand-in if a template is missing), `PickService` keeps the player's tool in their hand as `IceTool` with its family's grip (a tier without a model holds its family's nearest; spec `tests/Pick.spec.luau`; the old `ServerStorage.PickTemplates` are no longer used and can be deleted from the place), a faded Ice Pick Post becomes the fence ring round the ice (`BuildingConfig.Fence`), and `BuildingEffects.client` puts the particles, lights and the Legendary ground ring on the attachments. **Far stations** (busy servers on phones): `tools/blender/buildings/far_versions.py` (headless Blender) turns each Legendary station's uploaded FBX into `<Id>_T5_Far.fbx` (joined into a body and a glow mesh, decimated to about 3.2k + the glow: 3.6-5.4k triangles against 22-28k, 2 meshes against 20-41; side-by-side renders `store-assets/buildings/<Id>/<Id>_T5_Far.png`, sheet `FAR_VERSIONS.png`), uploaded like the stations (ids in `BuildingConfig.ModelIds[...].Far`), and `build_templates.luau` with `ONLY = "Far"` builds `BuildingTemplates.<Id>.T5Far` (run long Edit-mode scripts with `python tools/run_studio_script.py tools/studio/build_templates.luau --only Far`). `PlotService` copies them to `ReplicatedStorage.FarStations`; `BuildingEffects` shows a client-only copy (`Workspace.FarStations`) in place of another plot's station beyond `EffectsConfig.Rules.FarDistance` (110 studs from the camera; 70 with reduced effects; 10 studs of hysteresis), hiding the station's parts. Lower tiers have none yet (run the script with `--tier 4`, upload, write ids, `ONLY = "Far"`).

- **Breaking and crystals** (`EconomyRules`, `Economy`, `IceBlockService.Damage`): the goal is breaking ice and rescuing creatures; crystals are the means. Equipped pets multiply **damage** (`EconomyRules.DamageMultiplier`: taps, Auto Pick and buildings; a Golden pet doubles its bonus) and the server's damage extras (`Economy.AddDamageExtra`: Comet Power) multiply on top; every point of damage dealt drops crystals times the **crystal** multiplier (`EconomyRules.CrystalMultiplier`: the Book, Crystal Yield, Frost Cores; `Economy.AddExtra`: passes, the group, the Server Frost Rush). `IceBlockService.Damage(player, data, amount)` takes the damage before the multiplier. A pet's bonus shows as the pick icon and "+X% breaking" (`ShowcaseKit.BreakingBonus`).
- **Ice Comet** (`IceCometService`, its pure rules `IceCometRules` (the tap, GO!'s spot; spec `tests/IceComet.spec.luau`), `GameConfig.IceComet`; clients `CometView` (the world) and `IceComet.client` (the screen)): every 5-8 minutes a comet lands at `PlazaService.CometSpot` and stands 60 s (`Workspace.IceComet` attributes `State`, `Id`, `Spot`, `LandsAt`, `EndsAt`). A player within `Radius` (12 studs, the server allows `RangeSlack` more) who taps it once (`CometTap`, no arguments: `TapInput` sends it on a tap near a comet you haven't tapped) gets Comet Power, x2 damage for 60 s, once per comet (player attributes `CometTapped`, `CometPowerEndsAt`, `CometPowerMultiplier`). GO! asks `GoHome` with "Comet" (the PLOT button's rules and cooldown; `IceCometService.ArrivalCFrame` picks a spot beside the crater). The model is `MapConfig.PlazaModels.IceComet` (`tools/blender/ice_comet.py`; `build_templates.luau` with `ONLY = "Plaza"` splits it into `PlazaTemplates.IceComet` and `IceCometCrater`, which `IceCometService` copies to ReplicatedStorage). Debug "Ice Comet: spawn a comet now" and "...make the standing comet fade now". `[Comet]` lines in Output.
- **The ring round the ice** (`IceBlocks`, `MapConfig.BlockRing`): four invisible walls 4 studs out from every face of each block, built by each client and sized with the block, so nobody stands inside the ice and every strike lands on its surface. Collision groups (registered by `IceBlockService`): the ring (`IceRing`) doesn't collide with flying pieces (`IceDebris`: `Effects.Debris`, the shatter's chunks), and the hover tick's raycast skips it.
- **Building and reward moments** (client): `BuildMoments.client` (the first copy rises from the snow with a puff and a camera nudge; a new station milestone flashes white with "Your X evolved!"; a building upgrade flashes and puffs), `RareWatch.client` (a beam in the rarity colour over another plot holding a Legendary or Mythic block until it is freed), rescue confetti (RescueMoment), the sled under an arriving block, crystal colours by ice upgrades and spark colours by tool tier (`IceLooks.CrystalColours`, `IceLooks.ToolSparks`). Server: a star per building upgrade on the station badge, a Masterwork name plate, the golden skin on whatever tool is held (Creature Book Golden page, `PickService`) and the aurora trail (Mythic page, `RankService`).
- **A full pet inventory** (`PetRules.Admit`/`MakeRoom`, `PetService.HasRoom`; `CreatureConfig.Pets` `InventorySize` 50, `OverLimit` 5, `WarnAt` 45; spec `tests/MakeRoom.spec.luau`): every new pet (a rescue, a Present or bought Mythic Block, the advent calendar's pet door, debug Give) goes through `Admit`. Full: the weakest pet that isn't locked, equipped or Golden, lowest rarity first and never rarer than the new one, is removed (GameEvent `MadeRoom` -> `RescueMoment`'s toast with both pictures, `Banners.Toast`'s `parts`). Nothing removable: the pet joins over the limit, up to 55 (the Pets window's count red with "Too many pets"; from 45 amber, and a "!" on PETS, `HUD.client`). Past 55 with nothing removable, `IceBlockService` holds the block at 1 HP (crystals still drop; a "Too many pets" notice, Shatter Now refused) and the advent door stays closed. Debug "Pets: fill the inventory with Snow Bunnies up to N pets".
- **Pets** (`PetLooks`, `PetFollow.client`; sizes `CreatureConfig.PetSize`: `Pets.BaseSize` (3 studs) x the rarity's `PetScale`, Golden the same size). Two kinds:
  - **part-built** (the 18 smaller creatures): `tools/pets/build_pet.py` (the lihfolk-stud-voxel box rig) writes `src/replicated/Pets/Models/<Id>Data.luau` + `Clips`; `PetBuild` makes one Part per box at the pet's scale, `PetAnimator` plays the clips.
  - **mesh** (the four Legendary and Mythic giants: Frost Wyrm, Blizzard Phoenix, Aurora Kitsune, Glacier Titan; saved ids `FrostDragonHatchling`, `SnowPhoenix`, `AuroraFox`, `SpiritWhale`): `tools/pets/mythic/<Id>.py` on `mythiclib.py` (the skill's brick style: signed-distance shapes, plates, seams, palette, every brick on a moving part), built by `python tools/pets/build_mythic.py <Id>|all` into `store-assets/creatures/<Id>/` (`fbx/<Id>.fbx` and `fbx/<Id>_Far.fbx`, the manifest, renders, the icon `.blend`). Upload both FBX (`python tools/upload_models.py --manifest store-assets/creatures/upload_manifest.json store-assets/creatures/*/fbx/*.fbx`; the asset id is the creature's `ModelId`), `python tools/pets/write_pet_templates.py`, run `tools/studio/build_pet_templates.luau` in Edit mode and save the place: `ServerStorage.PetTemplates.<Id>` (`PetService` copies it to ReplicatedStorage). Each moving part has a vertex-coloured mesh with the stud overlay (Set `Normal`), a grey twin (`Gold`: tinted gold for Golden, dark for the silhouette), its Neon glow meshes (`Glow`, `GlowKey`) and a far version on bricks 2.2x bigger (`Far`, hidden). A creature script's `cr.fur_glow` (the Kitsune: 0.7) makes its `Normal` and `Far` meshes glow faintly in their own colours (SurfaceAppearance emissive over `assets/textures/WhiteMask.png`), so white fur stays white at dusk and at night instead of taking the light's pink or blue; the preview renders show it too. `PetMotion` animates them from sine waves (Flyer, Kitsune, Titan profiles; same `Play`/`Step` as `PetAnimator`; `PetLooks.Animator` picks). Budgets: about 8-15k triangles each (the normal look; rebuilt 2026-11-29 with bigger faces and glowing eyes: Wyrm 13.8k, Phoenix 8.2k, Kitsune 9.1k, Titan 14.6k), 1.9-3.4k far; 56 on screen measured 847k triangles full, 368k far. Without the templates (place not saved) they fall back to their old part-built models with a warning.
  - **Following** (`PetFollow`): every pet that moved in a frame is moved in one `Workspace:BulkMoveTo` (a pet is an anchored root with its parts welded on; moving models one by one was 4.6 ms a frame with 56 pets), a pet that didn't move isn't moved, and another player's group more than `FAR_DETAIL` from the camera updates every `FAR_EVERY` (3) frames. A group that trails its owner and turns as one (with your camera for your own pets; with the owner, or towards their ice block, for others'): Legendary and Mythic pets off to the sides and slightly ahead, never across the camera's line to you or your ice block, smaller ones on an arc behind; each pet a circle round its pivot (its real footprint at any turn, wings and tails included) so none overlap; kept clear of every ice block's ring; a pet keeps its spot until something takes it (an ice block coming near), then moves to the nearest free spot; flyers hover. `PetFade` (also used by `RescueMoment` and the frozen creature in `IceBlocks`) hides a pet within 4 studs of the camera and fades one across your view of you or your ice block, or behind an open window (`LocalTransparencyModifier`, every frame, tested against each part's box; a faded pet's light and particles go out; a Golden giant keeps its gold meshes at any distance, never its far version on top). The creature frozen in an ice block (`PetFade` rule `Frozen`) turns see-through and loses its Highlight outline while any window is open: Roblox draws a Highlight's model, and an opaque model seen through the ice shell, unblurred, so it was a sharp black shape over the window's blur (the Comet Power glow on characters is off while a window is open for the same reason). Check every window with `python tools/visual_review.py behind-windows` (108 pictures, not in a full run). Check it with `tools/studio/pet_layout_check.luau` (camera orbit, zoom and walks round the block: overlaps, pets left in the way); Legendary: an amber light and embers, Mythic: a rainbow aura and sparkles (none with reduced effects); other players' big pets beyond 80 studs show their far version without effects, animation or glow but the eyes; the Titan's steps puff snow.
  - `Model:ScaleTo` is absolute: a mesh pet is built already scaled (its template is at its own size), so scale it by `model:GetScale() * factor` (the ice silhouette and the rescue moment do).
- **Reduced effects** (Settings, for low-end phones): half the particles, no camera shake, no northern lights, the lamps cast no light (`DayNight.client`), other plots' stations without their upgrade parts (`BuildingEffects.client`, `LocalTransparencyModifier`), only your own pets and those of players within 60 studs (`PetFollow.client`). For everyone, pets further than 100 studs from the camera aren't animated.
- **Day-night cycle** (`LightingConfig`, `LightingService`, client `DayNight.client`; Settings `DayNight`): see `LightingConfig` above. Each client applies its own lighting from the server's start time (no network traffic), with a short dim-and-back fade at a switch; turns the lamps (`Workspace.Lamps`) on for dusk and night; builds the northern lights (Beams with the aurora texture, `Workspace.Aurora`, client-only) at night. Shots: `python tools/visual_review.py day-night`.
- **The PLOT button** (one big button at the bottom middle of the HUD, `LocalPlayer.PlayerGui.HUD.Root.PlotHolder.PlotButton`; `GoHome` remote): the server teleports the player to their plot's tapping spot facing the ice (`TeleportRules`: cooldown `GameConfig.Teleport`, a plot, a live character, not jailed; `PlotService.SendHome` streams the plot in first with `RequestStreamAroundAsync`), and tells clients (GameEvent "Teleported") to poof the snow where they left and arrived (`TeleportPoof.client`, none with reduced effects). Spec `tests/Teleport.spec.luau`. On touch screens `PlotCamera.client` then frames the block (`FRAME`): it searches zoom, pitch and a camera lift (`Humanoid.CameraOffset`, eased away once the player walks 20 studs) for the closest camera that puts the block's whole box (up to its look's top: snow cap, Mythic crystals, the present's bow) between the block bar and PLOT, keeps 75% of the frozen creature above the avatar's hat and the avatar's head above PLOT, and sees past walls; the projection is read from the camera (`ViewportPointToRay`: on a phone the picture is taller than the viewport). Your own plot's arch and its Christmas lights fade while the camera is at or past it (their meshes can't be raycast). PC is untouched. Check it only on a Device Simulator phone (custom "Phone 844x390" / "Phone 667x375", with `StudioScreenSize` set to the viewport's size so the touch layout shows, since Studio still reports a keyboard): the review tool's phone shots crop a PC viewport and don't frame like a phone. Shots: `store-assets/visual-review/phone-camera/`.
- **Tutorial spotlight, tap feedback, hover tick** (client): `TutorialGuide.client` drives `Spotlight` (the screen dark at `UITheme.Spotlight` but for a rounded, glowing cut-out round the step's target: the ice block, followed on screen, a HUD button, then the control inside its window; every other button is made non-interactable while a cut-out shows, the F2/F3 windows excepted; `Spotlight.AllowsTap` keeps taps to the lit block; a gamepad selects the lit button). Off your plot the ice steps light the PLOT button ("Your ice is on your plot: press PLOT!": a new player spawns facing the tree, the plot behind them); a step's window (Build, Pets) closes by itself 0.7 s after its step is done; the spotlight waits while a big banner or the Book's card plays (`Banners.Free`), and "Tutorial done!" waits for windows. The Shatter Now offer stays hidden until the tutorial is done. Debug "Set the tutorial step". `TapFeedback` shows the white burst and the "+N" at the click from pools (`EffectsConfig.ClickBurst`); N is the server's `TapValue` player attribute (`Economy.TapValue`). `HoverClick.client` plays `AudioConfig.Ui.Hover` when the mouse moves onto a button (topmost under the cursor; `NoHover` attribute or `Interactable` off = none) or a world part with a ProximityPrompt / ClickDetector or your own ice block (desktop only, `AudioConfig.Rules.Hover`).
- **Tap chips, the swing, the Book moment** (client): `TapFeedback` bursts the ice chips, crystal bits and tool sparks out of the clicked spot (`TapFeedback.StrikePoint`: the click's ray on the block, else the nearest point of the face towards the camera; a gamepad: that face's middle) from a pool of anchored parts it moves itself (`EffectsConfig.TapChips`, scaled by the tool family's `Impact`: a hammer's chunkier burst). `PickSwing` plays the held tool's family swing on each tap (`SwingConfig.Families`: Pick, Hammer, Axe, Sword, Spear, each with its variants in turn, timing, camera nudge, dip (only while standing), impact and grip; the poses and `AnimationIds`, uploaded as group Animations; an R6 avatar or a missing id falls back to the default tool slash), and `ToolFX` adds the extras on every player's tool: the `SwingTrail` during the slash (swords and the magical tiers 11-18), a drill's bit spinning on the hit (other players' swings are seen through their Animator's `AnimationPlayed`, no remote), the magical tiers' light and themed hit effect (`IceLooks.ToolMagic`, `IceLooks.MagicHits`; none of these with reduced effects), and the "New tool!" banner with the tool turning in it plus a flash in the hand when your tool tier goes up. To change a swing: edit the poses, `python tools/make_swing_animations.py` (Edit mode), upload the changed `.rbxm` (a changed one is a new asset), paste the new ids. `python tools/economy_sim.py` (`--first`, `--runs=N`) plays the economy, the tools included, for a player in the group (+10% crystals): `docs/economy_sim_2026-11-28.txt` (and `_before.txt`, when pets still multiplied crystals); it also reports the rescues per run and the time between rescues per layer. `BookMoment.client` plays the "Added to the Book" card for every new Book entry (found by comparing the save's copies) and owns the BOOK button's %; `Banners` take turns (`Hold`/`Release` while the card is up, `HoldToasts` while it waits: the order is rescue banner, card, page flourish, toasts).
- **Ice block look** (the carved block; `IceLooks` LayerLooks, Rarities, Creature, Auras, New): `tools/blender/ice_block.py` builds one kit, `IceBlockKit` (the body and crack lines, three shape variants, each layer's extra (drifts, dense bubbles, crystal clusters, veins), the Mythic Block's glowing corner crystals, 11 pre-cut shatter pieces, 3 falling chunks), every mesh named `Ice<Role>` on the same UVs; `tools/make_ice_textures.py` makes one atlas per layer plus the glow, shimmer, ring, ray and flame textures (`assets/textures/ice/`). Upload both, `python tools/write_asset_ids.py` (`IceLooks.Textures`, `IceLooks.KitModelId`), then `tools/studio/build_templates.luau` with `ONLY = "Ice"` makes `ServerStorage.IceTemplates.Kit` (save the place). `IceBlockService` copies it to ReplicatedStorage at start; `IceBlockLook` builds each block from it over `IceBlocks`' plain block part (still the hitbox), swaps in the layer's atlas, moves the parts each frame (the tap squash), and draws the creature's outline and blinking eyes, the glow, the rarity aura, the chunks and the shatter. Without the kit the classic look shows. A Mythic Block bought with Robux is `CurrentBlock.Mythic` (saved) and the plot attribute `MythicBlock`. Roblox details it relies on: a MeshPart's texture alpha only counts while its `Transparency` is above 0 (the shell runs at 0.02; flung pieces run at 0, solid); a BillboardGui or SurfaceGui behind see-through ice is hidden by it, so glows and auras are camera-facing Beams; added light (`LightEmission`) vanishes against snow and sky, so auras are mostly plain colour; an atlas not loaded yet draws grey, so `IceBlockLook.Preload` loads them all at start. Shots: `python tools/visual_review.py ice` (every layer and rarity, aura close-ups, tapping spot per layer, plaza, chunks, glint, shatter, Mythic Block). The `ice-options` pictures are the redesign's part 1 record.
- **Plot parts** (`tools/blender/plot_parts.py`, `store-assets/plot/`, ids in `MapConfig.PlotModels`): the frozen ice stage, the ice-block walls (long and short) and the ice gate with its two name boards, in the buildings' style. `tools/studio/build_templates.luau` with `ONLY = "Plot"` builds `ServerStorage.PlotTemplates`; `PlotService` shows them over the plot's own Parts, which turn invisible and keep the collision (with a template missing, the plain Parts show). The owner's name is a SurfaceGui on the boards (`NameBoardLeft`/`NameBoardRight`, both faces). `...Trim` meshes carry the `RankColour` attribute, and `RankService` colours them with the rebirth rank.
- **Plaza boards and props** (`tools/blender/plaza_boards.py` and `plaza_props.py`, `store-assets/plaza/`, ids in `MapConfig.PlazaModels`): the carved ice-and-wood leaderboard board, the daily chest stand and the codes kiosk (no title sign over the spawn: the welcome arch was removed on 2026-11-30). `build_templates.luau` with `ONLY = "Plaza"` builds `ServerStorage.PlazaTemplates`; `PlazaService` places one per leaderboard behind the invisible `Face` part that carries the SurfaceGui, and dresses the `DailyChest` and `CodesBoard` Parts the same way (`dressPart`: the Part turns invisible and keeps its prompt, collision and sign; a plain Part if the template is missing).
- **Streaming** (place setting, saved with the place): `Workspace.StreamingEnabled` on, target radius 240, minimum 96, `StreamOutBehavior` Opportunistic. The plaza is a Persistent model; every station and the plot's own looks are `PersistentPerPlayer` for the owner (atomic for everyone else; `PlotService.streamLook`). Plot Models and their folders (the `Block` attributes) always replicate, so client code reads block state at any distance but must not assume another plot's parts exist; `BuildingEffects.client` rebuilds a station's effects when it streams back in. With streaming on, the camera alone doesn't load an area: move the character (or `RequestStreamAroundAsync`) before judging a far view.
- **World** (`tools/studio/build_world.luau`, Edit mode, then save the place): removes the Baseplate and builds the snow terrain (in every plot the drifts and ice patches from `MapConfig.PlotGround`; the plots' own Base parts are invisible floors), frozen ponds, hills, mountains, the snowy pines (`Workspace.Scenery`, `store-assets/scenery/`) and the winter sky (`tools/make_skybox.py`). Re-run it after changing `MapConfig.PlotGround`. Smooth terrain draws a filled layer's surface 2 studs above its top; the script allows for it and reports the measured surface.

- **Seasonal events** (`EventConfig`, pure rules `EventRules`, server `EventService`; spec `tests/Event.spec.luau`; design doc "Christmas event"): one switch per event and no dates: an event is on (`DefaultOn`) until the developer switches it off, published as the Workspace attribute `<Id>On` (`ChristmasOn`). The admin window's "Christmas event in EVERY server" (On, Off) saves the choice in the `IcePets_LiveOps` store (key `EventOverrides`), so it holds through restarts and new servers until switched again, and sends it over MessagingService (every server re-reads it at start and every 5 minutes); in Studio it changes this server only and touches no store. Only the advent calendar follows the date (real December dates, UTC; a new calendar each July, `Advent.NewSeasonMonth`). Everything an event adds watches the switch and goes away cleanly when it is switched off; what players earned stays. `[Event]` lines in Output.
- **Christmas** (all only while `ChristmasOn`): `DecorService` builds `Workspace.Christmas` from `ServerStorage.ChristmasTemplates` (`tools/blender/christmas_decor.py`, `build_templates.luau` with `ONLY = "Christmas"`, ids in `MapConfig.ChristmasModels`): the plaza (a Persistent model: the giant tree with an invisible collider, its star's and base's PointLights (the event's only real lights), candy canes at every path, present stacks and decorated pines (`EventConfig.Christmas.Decor`), ribbons pivoted onto the boards, the codes kiosk and the daily chest) and one Atomic model per plot (string lights on the walls and gate, wreaths), and moves the spawn out from under the tree (back when it ends); it also copies the Present Block's `PresentBow`/`PresentTag` to `ReplicatedStorage.ChristmasTemplates`. `ChristmasLights.client` dims every bulb by day (by the Lighting attribute `LightingPreset`, the look `DayNight.client` applies; the Jingle Reindeer's fairy lights too). Present Blocks (`IceBlockService`: `EventConfig.Christmas.PresentBlock`, `CurrentBlock.Present`, plot attribute `PresentBlock`, `RescuedPresent`; never a bought Mythic Block or the first run's guarantee; unwrapped to a normal creature, same HP, when the event is switched off; `IceBlockLook` draws the ribbons, bow and tag and the festive burst). Holiday creatures (`CreatureConfig.HolidayCreatures`: `GingerbreadPenguin`, `JingleReindeer`; only in Present Blocks; `CreatureConfig.Get` finds them, `Creatures`/`PoolForLayer`/the Book's pages don't list them) and the Book's Holiday tab (outside the Book's %; both rescued = the candy-cane tool skin, `PickService` Skin "CandyCane", kept forever). Santa hats (`SantaHat`, worn by every following pet and the rescue moment's pet, welded to `B_head`; per-creature fits in `HAT_FIT`; the boxes are `SantaHatShape.Pieces`; the players' rounder hat is `SantaHatShape.PlayerPieces`; Settings "Santa hats" = `Settings.SantaHats`, what you see; check them with `tools/studio/hat_check.luau` in a Play client). Every player's avatar wears one too (`PlayerHats`, server: an Accessory `SantaHat` with the attribute `SantaHat`, welded at the head's HatAttachment, sized from `FaceFrontAttachment` (else the head mesh), lifted and widened onto big hair, `EventConfig.Christmas.PlayerHat`; the avatar's own `AccessoryType.Hat` accessories hidden meanwhile, their values kept in the attributes `SantaHatTransparency` / `SantaHatEnabled`; dressed after `HasAppearanceLoaded` on every spawn, undressed when the event ends; debug "Santa hat: put the target's on again and print how it fits"). `PlayerHatsView.client` applies each viewer's setting locally: off, no Santa hats and everyone's own hats shown. The advent calendar (`AdventService`, `AdventRequest` RemoteFunction, `AdventWindow.client` with its ADVENT menu button and "!"; `EventConfig.Christmas.Advent`; before 1 December "Opens 1 December" and no door opens, then a door a day to the 25th, missed ones open until the event is switched off; saved `Advent = { Year, Opened }`; reward kinds `CometPower` and `Pet`). Event music (`AudioConfig.EventMusic.Christmas`, `MusicPlayer.client`), sleigh bells with every rescue jingle and Present Block (`Sfx.SleighBells`, `Sfx.PresentOpen`), the event-only code MERRYXMAS (a code's `Event` field). Debug group "Christmas": the switch, the next block a Present Block, pretend an advent day, close every door. Festive store art: `store-assets/launch/icon_concept_1_christmas.png` and the `thumb_xmas_*` thumbnails. Checks (a solo Play's client): `tools/studio/christmas_off_check.luau` (the event off: nothing left; on again: all back), `tools/studio/christmas_perf.luau` (triangles, draw calls and render times on vs off); shots: `python tools/visual_review.py christmas`.

## Code Guidelines

- Clear, beginner-readable Luau
- Descriptive names over clever abstractions
- One clear responsibility per script
- Current Roblox APIs and patterns
- No unnecessary dependencies or premature optimization
- Comments only where they explain non-obvious intent
- Tuning values in config modules, not scattered magic numbers
- When several designs work, choose the simplest secure one

## UI

Menus show more pictures than text: big icons and numbers, few short lines.

Style follows the roblox-ui-style skill, recoloured icy blue and white: every token is in `src/replicated/UITheme.luau` (window themes `Ice`, `Polar` and `Showcase`; card palettes; buttons `Go`, `Buy`, `Neutral`, `Gift`, `Frost`), and every screen is built from `src/replicated/UIKit.luau` (labels, the studded button, cards, scroll lists, tabs, progress bars, the responsive `Screen` root and the `Window` shell) and `src/replicated/ShowcaseKit.luau` (the showcase window, cards, buy and info buttons, stickers, HUD buttons). Build new UI from the kit, not raw Instances. A window that must never cover the HUD menu (the Rebirth screen) passes `besideMenu = true` to `UIKit.Window`. Toasts (`Banners.Toast`) never draw over an open window (they wait, and expire after 30 s) and the same line never shows twice at once. `Banners.Big` takes options `Small`, `Image` and `WaitForWindows` (the rescue banner: it waits for an open window to close, or becomes a toast after 4 s). The F2 debug and F3 admin windows (`ActionMenu`) keep their plain tool look on purpose (a gamepad still selects inside them, and B closes them). The gamepad's selection rim is `UIKit.SelectionRim`: one 9-sliced picture (`UITheme.Icons.SelectionRing`, tinted by `UITheme.SelectionRim`), because Roblox draws a selection image but none of its children (a UIStroke inside it never shows). Gamepad: every control a window shows must be reachable with the D-pad (`tools/gamepad_audit.py`); a scroll list with buttons in it is not selectable itself (`UIKit.Scroll`), or it catches the D-pad over its own buttons.

- **HUD** (`HUD.client`): the left-edge menu (every window's button; at the top left on touch screens; a bouncing "!" bubble on REBIRTH when a rebirth is ready), the crystal counter bottom left (`Counter`: never over the menu, above the thumbstick on touch screens), your block's bar at the top centre (`BlockBar`: the level badge with the layer icon, the HP with crack-stage notches, the creature's silhouette; gold during Comet Power, `UITheme.BlockBar`; the fill a slab of ice with cracks per crack stage (`UITheme.BlockBar.Ice`); on each of your taps (`TapFeedback.Tapped`) the fill's end chips: a pooled chunk and flakes break off the moving edge and drop below the bar, which turns jagged and glints. The track runs under both ends, so the fill spans only the part between them, and everything that moves lives in `BlockBar.Bar`, drawn beneath the ends: the badge and the creature icon never react to a tap. During Comet Power the bar (not the ends) also shakes) and the `Chips` row under it (the Ice Comet's, Comet Power away from your plot, the Server Frost Rush; `ShowcaseKit.Chip`). Windows find their button with `UIKit.MenuButton("Shop")`. From MCP, click `LocalPlayer.PlayerGui.HUD.Root.Menu.Grid.ShopButton` (or `CodesButton`); a window's close button is `LocalPlayer.PlayerGui.<Name>Window.Root.Panel.Close`.
- **Pictures:** `UITheme.Icons` holds the game's own UI icons (the menu, each building, the 18 tools (`Tool1`-`Tool18`) and the ice upgrades, plus `UpgradeBadge`), rendered from its models by `python tools/icons/compose_icons.py --ui --render` into `store-assets/ui-icons/` and uploaded as group 921449746 (a changed picture gets a new id: swap it in). `ShopIcons` and `Sheets` are still empty; a missing picture falls back to text. The only image ids in the kit are the two public library images from the skill (`UITheme.Assets`: the checker and the Robux icon).
- **Audio:** play every sound through `Audio` (never a raw Sound) so the player's Music / Sound effects volume (Settings, saved) applies; note each id's source and licence beside it in `src/replicated/AudioConfig.luau`. The sound effects are original, made by `python tools/make_sfx.py` into `store-assets/audio/<Name>.ogg` and uploaded as the group (ids in `AudioConfig.Files`); a changed sound gets a new id. Ogg files get a random serial number when written, so the script only rewrites a sound whose samples changed (`store-assets/audio/sources.json`). When sounds play is in `SoundRules` (settings `AudioConfig.Rules`, spec `tests/SoundRules.spec.luau`): your taps capped at 3 at once, building hits only an occasional quiet chip from your own plot, other plots only Legendary and Mythic rescue jingles within 60 studs. `HoverClick.client` plays the hover tick (`Ui.Hover`). `GameSounds.client` plays the income tick, book pages and the debug menu's "Play a sound" (Sound group). Music: `MusicPlayer.client` crossfades `AudioConfig.Music.Plaza` / `.Plot` ("Snowy Plaza" and "Warm Igloo": original tracks composed and synthesised by `python tools/make_music.py WinterPlaza WinterPlot`, uploaded as the group; a changed track is a new asset), and the event's carols in their place while an event is on; an empty id plays nothing.

Support desktop and mobile/touch; check phone layouts with `StudioScreenSize` (for example `Vector2.new(844, 390)`).

Do not copy another game's proprietary assets, branding or exact layout.

## Persistence

Use the player-data lifecycle in `src/server/PlayerData.luau` (from the roblox-player-data skill): one record per player (`Player_<UserId>` in `IcePets_PlayerData`), a session lease, UpdateAsync only. Its session data is the real state: systems change it through `PlayerData.Edit`, and call `PlayerData.MarkImportant` after anything important (saved on the next 5 s tick, but at most every 15 s per player; Robux grants use `PlayerData.SaveNow`). Gameplay touches a player's data only while `PlayerData.IsReady(player)`. Do not create new DataStores for new systems unless justified.

The store names are this game's own: `IcePets_PlayerData` (live), `IcePets_PlayerData_Studio` (Studio's default) and `IcePets_PlayerData_StudioFresh` (`StudioFreshSave`). Never use Steal Pets' names (`PlayerData`, `PlayerData_Studio`, ...); `tests/PlayerData.spec.luau` checks it.

Keep these protections:

- distinguish failed loads from new players
- a failed-load session never overwrites saved data with defaults
- periodic autosave
- save on PlayerRemoving
- save on BindToClose
- validate and sanitize loaded data
- bounded retries
- Studio playtests use a separate Studio store, never the real save

Current schema: Schema 1.

- 1, the game (docs/GAME_DESIGN.md, "Data and code structure"; this code's names are PascalCase): `Crystals`, `CrystalsThisRun`, `CrystalsAllTime` (amounts: finite, non-negative, may be fractional), `BlockLevel` (from 1), `CurrentBlock` (`{ CreatureId, HpLeft, Mythic, Present }`, `Mythic` true for a Mythic Block bought with Robux, `Present` true for a Christmas Present Block, or none: the server rolls a new block), `Buildings` (`{ [building id] = count }`), `Upgrades` (upgrade ids), `Pets` (`{ Uid, CreatureId, Golden, Locked }`, `Locked` true or absent; at most `InventorySize` + `OverLimit`, 55: a new pet that finds nothing to make room joins over the limit), `Equipped` (owned pet uids, at most `MaxEquipSlots`), `BookSeen` (`{ [creature id] = rescue count }`), `BookGolden` (`{ [creature id] = true }`), `BookNew` (Book entries with a "New!" badge until their page is viewed: creature ids, and `Golden:<id>` for a new Golden version), `FrostCores`, `Rebirths`, `MaxLayerOpened` (starts at `LayerConfig.FloorLayer`), `CreaturesRescued`, `TutorialStep` (1-5, 5 = done), `Settings` (`{ Music, Sounds, ReducedEffects, AutoEquip, DayNight, SantaHats }`, auto-equip, the day-night cycle and the Christmas Santa hats on unless turned off), `MythicBlocks` (Mythic Blocks bought, not rolled yet), `Advent` (the Christmas advent calendar: `{ Year, Opened = door days }`; another year's starts empty; this year's that can't be read fails closed), `WelcomeBack` (the Welcome Back x2 offer `{ Amount, At, Prompted? }` or none; an unreadable one loads as none; a debug reset keeps a prompted one). The doc's `codesRedeemed` is `Codes`, `lastOnline` is `LeftAt` and `purchaseIds` is `Receipts`; bought pass ownership is never saved, but a pass received as a gift is (`GiftedPasses`, `{ [pass key] = true }`). Progress that can't be read fails closed; unknown creature, building and upgrade ids are dropped; a block that can't be read is rolled again. The rebirth reset list is `RebirthConfig.ResetOnRebirth`. Display attributes: `Crystals`, `BlockLevel`, `Rebirths`, `FrostCores`.
- 1, bookkeeping: `Receipts` (granted Robux receipts `{ Id = PurchaseId, Product, At, For }`, the most recent 50), `PendingGifts` (`{ [product key] = { Recipient, RecipientName, Store, Key, State = "prompted" | "purchased", At } }`), `GiftInbox` (store only: gifts other players sent, `{ Id, Product, From, FromName }`; other servers add to it with `PlayerData.UpdateRecord`, and the owner's saves MERGE it, never overwrite it), `ReceivedGifts` (gift ids given, the most recent 100), `Codes` (redeemed promo codes, upper case letters and digits, the most recent 200), `Funnels` (`{ Onboarding = steps logged, Waiting = { steps reached early }, Layers = layer funnel steps logged, Ranks = rank funnel steps logged, ProgressId = the player's progression funnel session (a random GUID, absent until first used) }`), `LeftAt` (store only: the server's `os.time()` at every save, handed out once per session by `PlayerData.TakeLeftAt`), plus `Session` and `LastWriteId` (lease bookkeeping). A debug reset keeps `Receipts`, `PendingGifts` and `ReceivedGifts`.
- The fields from `docs/GAME_DESIGN.md` ("Data and code structure") join schema 1 while nothing is live. Once the game is public, every change to what is saved bumps the schema and adds a validation step.

Robux grants follow the skills' receipt rules (`Receipts.luau`, the game's only `ProcessReceipt` handler; never assign `ProcessReceipt` anywhere else):

- Give the reward and record the PurchaseId in the same data, with no yield in between.
- Save, and only then answer `PurchaseGranted`. Anything that can't apply now answers `NotProcessedYet`, so Roblox retries.

Game pass ownership is never saved: it comes from Roblox (`GamePasses`). The one exception is a pass received as a gift (bought as its gift product by someone else): Roblox has no record of it, so it is saved in `GiftedPasses` and kept through a debug reset, like `MythicBlocks`.

## Multiplayer

Player state stays isolated unless the design says otherwise.

- A gift is written into the recipient's saved record (their `GiftInbox`), so it reaches them once even if they leave or the server shuts down.
- Leaving, death, travel and disconnect clean up active gameplay objects, UI state and animation state.

## Project Documentation

Docs are the source of truth for evolving design details:

- `AGENTS.md`: these rules
- [`docs/GAME_DESIGN.md`](docs/GAME_DESIGN.md): the source of truth for the design: gameplay rules, numbers and features. When a milestone settles a design detail, update it there in the same commit.
- [`docs/ROBUX_PRODUCTS.md`](docs/ROBUX_PRODUCTS.md): the game passes and products to create on the Creator Hub, and their ids once made.

Add a doc only when it's justified. If docs conflict with the code or the developer's latest instruction, point out the conflict instead of guessing.

## Context Efficiency

Use the smallest relevant set of files, scripts and Studio objects. Do not inspect or rewrite the whole project for a focused change. Do not reread every doc for small tasks.

Ask only when ambiguity materially changes the implementation. Otherwise inspect the project and make the simplest reasonable choice.

## Claude Development Behavior

Claude is the primary implementation agent.

For routine work: inspect the relevant files and Studio state, edit repository source, let Rojo sync, verify with MCP, test when practical, then report a short summary and the remaining manual checks.

For architecture, security-sensitive systems, hard debugging and important tradeoffs, reason more carefully before editing.

Do not add complexity just because it is easy to generate.

## Current Scope Boundaries

Build what `docs/GAME_DESIGN.md` describes, milestone by milestone; do not build a later milestone's features early unless asked. Monetization follows the design doc's table (built; ids still to paste).

Keep art, cosmetics, final balance and future content separate from gameplay architecture unless explicitly requested.
