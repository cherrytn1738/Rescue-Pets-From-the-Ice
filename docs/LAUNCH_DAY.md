# Launch day

Everything you do by hand on launch day, in order, with the exact values. Tick each box as you go. The game is universe
10778596196, start place 88645847284794, owned by group 921449746. Written on 2026-12-17 after the pre-launch check
(`PRELAUNCH_REPORT.md`): every check passed, the place in Studio matched `main` and nothing was missing.

Roblox's rules quoted here were read from its Creator docs on 2026-12-17 (the links are at the end). Roblox changes
them often: if a screen on the Creator Hub says something different, the screen wins.

## a. Back up the place, then go straight back to the real one

The templates, terrain and world live only in the place, not in Git.

- [ ] Studio is open on the place **from Roblox**: the window title is "Rescue Pets From the Ice", and the place id is
      88645847284794. It must not be a local `.rbxl`.
- [ ] Ctrl+S (saves to Roblox, doesn't publish).
- [ ] File > **Save to File As...** into `C:\Users\USER\Documents\RobloxProjects\PlaceBackups\`, named
      `RescuePets_<YYYY-MM-DD>_launch.rbxl` (for example `RescuePets_2026-12-18_launch.rbxl`).
- [ ] Straight away: File > **Open from Roblox** > Rescue Pets From the Ice > the start place. Save to File As
      switches Studio over to the local file; from that file nothing can be published and there are no DataStores
      (`[PlayerData] STUDIO: ...` in Output).
- [ ] Check you're back: Studio's title shows the game's name, not `RescuePets_..._launch.rbxl`. Optionally ask
      Claude to run `list_roblox_studios`: it must show `placeId: 88645847284794, persistedToCloud: true`.
- [ ] (Still open from before: `RescuePets_2026-12-17_restored.rbxl` isn't in `PlaceBackups` yet. Today's backup
      replaces it.)

## b. Publish

- [ ] In the repository: on `main`, `git pull`, then `git log -1` shows the latest commit.
- [ ] `rojo serve` is running (Rojo 7.7.1, port 34872) and Studio's Rojo plugin says **Connected**.
- [ ] Studio's scripts are `main`'s: `python tools/check_synced_sources.py` prints `MATCH` (255 scripts on 2026-12-17).
- [ ] The place-only content is all there: `python tools/run_studio_script.py tools/studio/place_content_check.luau`
      prints `PASS`.
- [ ] The Workspace has **no attributes** (Properties > Attributes empty: no `StudioFreshPlayer`, `StudioFreshSave`,
      `StudioIgnoreOwnedPasses` or any other test switch). The check above fails on any.
- [ ] File > **Publish to Roblox**.
- [ ] Creator Hub > the game > **Places** > the start place > **Version History**: a new version at the time you
      published.
- [ ] Close the place and **File > Open from Roblox** again. The published version opens. Start a Play: Output shows
      `[PriceCheck] 33 items checked, 0 problems, 0 hidden` (wait about 30 s) and no red errors. The only harmless line
      is the Rojo plugin's `ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type`.

## c. Your account

The account that owns group 921449746 needs these before the game can reach every age. Roblox's docs say: "group
owners of group-owned games must meet the following requirements."

- [ ] **ID verification:** roblox.com > Settings > Account Info > **Verify My Age**. With a government ID if you're 18
      or older, facial age estimation if you're under 18.
- [ ] **2-Step Verification:** Settings > Security > **2-Step Verification** on (the authenticator app is the
      strongest).
- [ ] The account is in good standing and at least 2 days old.
- [ ] **Kids and Select fee:** either a "One-time refundable per-game fee" of 1,000 Robux, or "An active, 2+ month old
      Roblox Plus or Premium subscription". Your account has Roblox Plus (the price check saw its 10% discount). If it
      has been active for 2 consecutive months, there's no fee. Otherwise the 1,000 Robux comes back "90 days after
      your game becomes eligible for Kids or Select accounts". Don't pay the 50,000 Robux expedited review.
- [ ] **Maturity & Compliance questionnaire** (the game > Audience, or Questionnaire). Kids needs a Minimal or Mild
      rating. Answer **paid random items: yes**: the Mythic Block, the Mythic Block x3 and the three luck boosts (Lucky
      Ice, the Luck Potion, Server Luck). There's no violence, blood or gambling with real money, and chat is unchanged.

## d. The Creator Hub

**Server size.**
- [ ] Places > the start place > **Access** > Server Size: **8** (one player per plot: `MapConfig.PlotCount` = 8).

**Name.**
- [ ] Basic Info > Name: `Rescue Pets From the Ice` (24 characters).

**Description.** Rechecked against today's game on 2026-12-17: 6 layers, 22 creatures (plus 2 holiday ones), 8
buildings with 5 looks each, 18 tools (plus 2 from the daily calendar), 10 ranks, the Crescendo every 32nd hit at x3,
Frosted 1 in 25 and Absolute Zero 1 in 10 trillion (`VariantConfig`), group +10%. None of these numbers changed with the
rarer tiers. One line is new: the pity (`LayerConfig.Pity`: an Epic or better within 50 counted rescues from Ancient
Ice). `docs/STORE_PAGE_DRAFT.md` has the other versions.
- [ ] Basic Info > Description, the Christmas version (581 characters; the limit is 1,000):

```
🎄 CHRISTMAS EVENT 🎄
🎁 Break Present Blocks to rescue the Gingerbread Penguin and the Jingle Reindeer
📅 Open a door of the advent calendar every day until Christmas
🎅 Every pet wears a Santa hat

❄️ Tap the ice, rescue the frozen pets inside, and build machines that break it for you. Dig through 6 layers for rarer creatures, fill your Creature Book and rebirth for Frost Cores.

✨ Rare variants, from Frosted (1 in 25) to Absolute Zero (1 in 10 trillion)
💜 An Epic or better within 50 rescues from Ancient Ice

🎟️ Codes: ICELAUNCH and MERRYXMAS
⭐ Join the group for +10% crystals
```

**Genre, devices and art.**
- [ ] **Genre:** Simulation. **Subgenre:** Incremental Simulator (if the Hub offers it; otherwise Simulation alone).
- [ ] **Devices:** Computer, Phone, Tablet and **Console**. A gamepad reaches every screen: the D-pad audit passed on
      2026-12-17.
- [ ] **Icon:** `store-assets/launch/icon_snow_bunny_ai.png` (512x512, 0.41 MB). It wears a Santa hat: swap it after
      Christmas (section i).
- [ ] **Home-page thumbnails** (each 1920x1080, under 3 MB), in this order:
  1. `store-assets/launch/thumb_free_me_ai.png` (2.0 MB)
  2. `store-assets/launch/thumb_scrappy_to_tower_ai.png` (2.39 MB)
  3. `store-assets/launch/thumb_tiers.png` (2.38 MB; the AI v2, upscaled on 2026-12-17). Its numbers are today's:
     1 in 235 / 2.76K / 625M, +5 / +20 / +600%.
  4. `store-assets/launch/thumb_odds_titan_ai.png` (2.35 MB). **Its number is out of date.** The picture reads
     **1 in 2,000,000,000,000**. Since the rarer tiers, the game gives an Absolute Zero Glacier Titan on the Frozen
     Core as **1 in 250,000,000,000,000,000**, and with the Divine title it shows (as the thumbnail's player has it)
     **1 in 250,000,000,000,000,000,000,000**. Neither matches. Before uploading it, decide whether to remake it with
     the real number; the "1 in X" thumbnails promise real odds. Until then, leave it out or put it last.
- [ ] Roblox allows up to 10 images or videos on the detail page. The Home page's personalization uses 2-5 active
      thumbnails.

## e. Go public, in beta mode

- [ ] Creator Hub > the game > **Settings** > Privacy: **Public**, and **Enable beta mode** on > Save Changes.
- [ ] Beta mode keeps the game out of **Recommended For You** while anyone with the link (or search) can play. Share
      the link with your testers. An experience can enter beta mode at most once every 10 minutes.

## f. The video

- [ ] Creator Hub > the game > Configure > **Places** > the start place > **Videos** > upload
      `store-assets/launch/video/store_video_christmas_v4.mp4` (29.95 s, 1920x1080, 60 fps, 50.0 MB; not in Git).
- [ ] **The limit:** "Free, with monthly quota of 3 uploads", and a rejected video still counts against the 3. Upload
      it once and wait for review (about a day) before trying anything else.
- [ ] Once approved, it shows first on the detail page. Xbox, PlayStation and VR don't show videos.

## g. Live tests, in beta

Your own account counts as owning every pass, so a pass purchase must come from a second account.

- [ ] **A pass:** on the second account, buy **Auto Pick** (199 Robux) from the shop. It taps for you at once, no
      rejoin needed. F9 > Server log: `[Purchase] <name> bought the Auto Pick pass`.
- [ ] **A product:** buy the **Crystal Pouch** (29 Robux; 10 minutes of income) or **Shatter Now** (29) with a block on
      the mound. Server log: `PurchaseGranted`. Rejoin: the crystals (or the rescue) are still there.
- [ ] **A gift:** with both accounts in one server, the second account gifts **Gift: Crystal Pouch** (29) to your main
      account. The main account gets it with a notice (`[Gift]` lines). Rejoin: it isn't given twice.
- [ ] **ICELAUNCH:** Codes window > `ICELAUNCH` > REDEEM: the green card and +500 crystals. Again: "Already used".
      MERRYXMAS gives 10 minutes of income while Christmas is on.
- [ ] **Your phone in a server:** join from the Roblox app. Check the HUD, a window, tapping, a rescue reveal and
      buying a building. The text audit passed at 844x390 and 667x375, so it's the feel that needs checking.
- [ ] **F9** (Developer Console) on PC:
  - Server log: no red errors. There should be one `[PriceCheck] 33 items checked, 0 problems, 0 hidden`.
  - Every `[Purchase]` ends `PurchaseGranted`; a repeating `NotProcessedYet` means a reward can't apply, so read its
    note.
  - **Memory** > Server: note the total with two of you in.
  - **Server Stats**: the heartbeat stays near 60.
- [ ] If a hotfix is needed: fix it in the repo, run the specs, publish, then Configurations > Server management >
      **Restart Servers** with "Restart only servers with outdated versions" ticked.

## h. The real launch: beta mode off

- [ ] Creator Hub > Settings > **Enable beta mode** off > Save. Privacy stays Public. The game can now show in
      Recommended For You.
- [ ] **Ads Manager** (ads.roblox.com; you need a verified email; your first card use is charged $5 and refunded if
      unused):
  - [ ] One campaign, objective **Qualify for: Roblox Kids and Select** ("Grow the number of Highly Engaged Players in
        your game. The campaign stops once your game meets the threshold"). It costs more per play than "All plays",
        and Roblox says most campaigns need several days. "Only longer plays" doesn't count toward the threshold.
  - [ ] Daily budget about **$16**, on its own budget (Roblox advises a separate one).
  - [ ] **3-4 thumbnails** as the ad creatives: `thumb_free_me_ai.png`, `thumb_scrappy_to_tower_ai.png`,
        `thumb_tiers.png`, and `thumb_odds_titan_ai.png` only once its number is right (see d).
  - [ ] Check it after 2-3 days: the cost per play and the Kids and Select progress (below). It stops by itself at the
        threshold.
- [ ] **TikTok** (`store-assets/social/tiktok/TIKTOK_REPORT.md` has the captions and hashtags; post the `_music`
      versions, which use the game's own music, or `_sfx` with a sound picked in TikTok):
  - [ ] Now: clip 1 "The big pull" (`tiktok_1_big_pull_v2_music.mp4`) and clip 2 "The impossible odds"
        (`tiktok_2_impossible_odds_v2_music.mp4`).
  - [ ] Later: clip 3 "Before and after", after its re-shoot.

## i. Day one, and after

**What to watch on day one** (Creator Hub > the game > Analytics; `docs/ANALYTICS.md` lists every event):
- [ ] **Concurrent players** and **average session length** (the target is 10-20 minutes).
- [ ] The **Onboarding funnel**: Joined > First tap > First building > First rescue > First pet equipped > First upgrade >
      Tutorial done > First rebirth. In Studio the tutorial ends at about 1:10 and the first rebirth is ready at about
      10-17 minutes. A big drop at one step is where players get lost.
- [ ] **LayersReached** and **RebirthRanks** funnels, and **DailyStreak** from day 2.
- [ ] **Economy** (currency Crystals): where they come from and what they're spent on.
- [ ] The **RobuxShop funnel** (Opened > Viewed > Prompt > Purchased) and Monetization > Revenue.
- [ ] **Errors:** the Creator Hub's error report, and F9 in a live server.
- [ ] **Day-1 retention** the next day.

**Kids and Select progress:**
- [ ] Creator Hub > the game > **Audience** (the Kids and Select eligibility card). The bar is "100 unique plays from
      highly engaged players in the last 60 days". A highly engaged player has an established account, plays a while
      and spends somewhere on Roblox; your game needn't sell them anything. The evaluation starts with a trial for
      age-checked users 16+, then the engagement checks, then a safety review. The Ads Manager campaign above feeds it.

**When Christmas ends** (the game takes its own decorations down; you change the store page and switch it off):
- [ ] F3 (the admin window) > Events > **Christmas event in EVERY server** > **Off**. The choice is saved, so it holds
      in every server and through restarts.
- [ ] Description: remove the four Christmas lines at the top and **MERRYXMAS** from the codes line. Option B of
      `docs/STORE_PAGE_DRAFT.md` is the plain version.
- [ ] Icon: the Santa-hat bunny out. `store-assets/launch/icon_concept_1.png` is the plain one.
- [ ] Thumbnails: none of the four above is festive, so they can stay.
- [ ] The January update: `WorldDressingConfig.Seasonal.On = false` (the seasonal props), and MERRYXMAS's `Active =
      false` in `src/server/CodesConfig.luau` (the code already stops when the event is off), then publish and Restart
      Servers.

## Sources

- Kids and Select: https://create.roblox.com/docs/production/publishing/kids-and-select
- Publishing and releasing: https://create.roblox.com/docs/production/publishing/publish-experiences-and-places
- Thumbnails and videos: https://create.roblox.com/docs/production/publishing/thumbnails
- Ads Manager: https://create.roblox.com/docs/production/promotion/ads-manager
- Beta mode: https://devforum.roblox.com/t/a-new-way-to-test-before-launch-experience-betas/4144485 and
  https://create.roblox.com/docs/education/developer/beta-testing-experiences
