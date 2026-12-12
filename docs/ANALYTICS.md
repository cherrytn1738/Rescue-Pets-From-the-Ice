# Analytics

Every event the game sends to Roblox's analytics (AnalyticsService), what it means and where to see it after launch.
The code: `src/server/Analytics.luau` (the only module that sends), the names: `src/replicated/AnalyticsConfig.luau`,
the rules: `src/replicated/AnalyticsRules.luau`. Specs: `tests/Analytics.spec.luau` (every kind of event once, in order,
and nothing sent from Studio), plus the hooks' checks in `Codes`, `Daily`, `Economy` and `FinalBlow`.

## Rules

- **Server only.** Clients never send events; the one client message (the Robux shop window opening, closing, INFO) is
  checked and rate-limited (`ShopVisit`).
- **Nothing personal.** Events carry the player object (Roblox needs it), numbers, and names from the config. Never a
  name, user id, chat text or anything a player typed: a code is sent only after it matched a code in `CodesConfig`.
- **Never from Studio.** In Studio nothing reaches AnalyticsService (Roblox wouldn't record it anyway); each event
  prints an `[Analytics]` line in Output instead, so a playtest shows exactly what would be sent.
- **Never rename or reorder** a funnel, step, currency, source, sink or custom event once the game is live: the Creator
  Hub keys its charts by name and step number, and a rename splits a chart in two. Add new ones at the end.

## Funnels

| Funnel | Kind | Steps | When |
|---|---|---|---|
| Onboarding | one-time per player (`LogOnboardingFunnelStepEvent`) | 1 Joined, 2 First tap, 3 First building, 4 First rescue, 5 First pet equipped, 6 First upgrade, 7 Tutorial done, 8 First rebirth | Joined when the save loads; First tap on the first tap batch the server takes; First building and First upgrade on the first purchase of each (`ShopService`); First rescue; First pet equipped; Tutorial done (the tutorial's last step, after its "buy a better tool" step, so First upgrade comes first); First rebirth (`RebirthService`). A step reached early waits (in the save) until every step before it is logged, since Roblox counts a later step as completing the earlier ones. |
| `RobuxShop` | per visit (a random session id) | 1 Opened shop, 2 Viewed item, 3 Prompt shown, 4 Purchased | The Robux shop window: opened, an INFO or buy button, Roblox's prompt opening from that visit, the prompt closing with a purchase. A new visit at most every 15 s. |
| `LayersReached` | each step once per player, ever | Layer 1 Fresh Snow ... Layer 6 Frozen Core | After a load, a rescue and a rebirth (skipped layers filled in, in order). |
| `RebirthRanks` | each step once per player, ever | Rank 1 Ice Breaker ... Rank 10 Glacier Legend | After a rebirth. |
| `DailyStreak` | each step once per player, ever | Day 1 ... Day 7 (the daily calendar's first week) | After a daily claim. |

The three progression funnels share one funnel session per player (a random id kept in the save, never the user id).

## Economy (currency "Crystals")

Every crystal earned (a source) and spent (a sink), with the player's balance after it. Steady flows are added up per
player and sent every 5 minutes, when the player leaves and at shutdown ("Batched"); one-off flows are sent at once.

| Source | Transaction type | Item (SKU) | Batched |
|---|---|---|---|
| Taps | Gameplay | Taps | yes |
| AutoPick | Gameplay | AutoPick | yes |
| Buildings | Gameplay | Buildings | yes |
| Rescue | Gameplay | Rescue | yes |
| IceComet (Comet Power's extra share) | Gameplay | CometPower | yes |
| ServerFrostRush (the rush's extra share) | IAP | ServerFrostRush | yes |
| DailyReward | TimedReward | Day1 ... Day7 | no |
| Offline | TimedReward | Offline | no |
| Code | Code | the code | no |
| Bundle (crystal packs) | IAP | the product key (CrystalPouch, CrystalSack, CrystalChest, GiantCrystalChest) | no |
| Advent | TimedReward | Advent1 ... Advent25 | no |
| DailyChest | TimedReward | DailyChest | (the old daily chest: no longer paid) |

| Sink | Transaction type | Item (SKU) | Batched |
|---|---|---|---|
| Building | Shop | the building id | yes |
| Upgrade | Shop | the upgrade id (tools, Frost Touch, building and ice upgrades) | no |

Debug-menu crystals are never sent.

## Robux purchases

Roblox records every Robux purchase by product and pass itself: no custom event repeats it. See them under the
Creator Hub's Monetization reports (developer products and passes, with revenue). On top of that, the game's own data
says how purchases fit the game: the `RobuxShop` funnel (from opening the shop to buying), the crystal packs and the
Server Frost Rush as IAP sources above (which item, how many crystals), and the paid luck items' effects in
`VariantRolled` and `TitleRolled`.

## Custom events

Every custom event carries **CustomField02**: how long ago the player joined, as a bucket ("Day 0", "Day 1",
"Days 2-6", "Days 7-13", "Days 14-29", "Days 30+"; `AnalyticsConfig.DaysSinceJoin`, from the saved `JoinedAt`).
CustomField01 is the event's own detail, where it has one.

| Event | Value | CustomField01 | When |
|---|---|---|---|
| `IceCometSpawned` | players in the server | - | an Ice Comet landed (logged for every player in the server) |
| `IceCometTapped` | Comet Power's breaking multiplier | - | a player tapped a comet |
| `VariantRolled` | the variant's tier (3 Aurora ... 7 Absolute Zero) | - | a rescue rolled Aurora or rarer |
| `TitleRolled` | the title's tier (3 Epic, 4 Mythic) | - | a rescue rolled an Epic or Mythic title |
| `ReferralJoined` | 1 | - | a brand-new player joined from a friend's invite (on the new player) |
| `ReferralRewarded` | referrals counted (1-5) | - | an inviter's referral counted (on the inviter) |
| `CodeRedeemed` | 1 | the code | a promo code paid out |
| `DailyClaimed` | the calendar day (1-7) | its rewards' kinds ("Crystals", "MythicBlock+LuckPotion", ...) | a daily reward claimed |
| `Crescendo` | how many since the last send | - | the Rhythm Streak's Crescendo, as the server counts the streak; counted and sent with the 5-minute flush |
| `Finisher` | how many since the last send | "Taps" or "AutoPick" | the player's own hit broke their block (the final blow); counted and sent with the flush |

## Roblox's limits, and this game's use

| Limit | Roblox | This game |
|---|---|---|
| Requests per minute, per server | 120 + 20 x players (more are dropped silently) | about 3-4 a minute per player (a full 8-player server: about 30 of its 280): the 5-minute flush (about 10-17 events: the batched sources, one per building bought, the counted events), upgrades bought, one-off grants, daily, codes; a comet sends one per player present every 5-8 minutes |
| Funnels | 10 (one is onboarding) | 5: Onboarding, RobuxShop, LayersReached, RebirthRanks, DailyStreak |
| Steps per funnel | 100 | at most 10 |
| Currencies | 10 | 1 (Crystals) |
| Custom event names | 100 | 10 |
| Custom fields | 3 (CustomField01-03), 8,000 distinct values across them | 2: CustomField01 (codes, daily reward kinds, Taps/AutoPick: a few dozen values) and CustomField02 (6 buckets) |

The two counted events exist because a Crescendo comes every 32 strikes (several a minute while tapping): one event
each would spend the request budget, so they are added up and sent with the crystal flush, value = the count.

## Where to see them

On the Creator Hub (create.roblox.com): Creations, the game, then **Analytics**:

- **Funnels**: Onboarding (the 8 steps, with drop-off between them) and the recurring funnels (`RobuxShop`,
  `LayersReached`, `RebirthRanks`, `DailyStreak`).
- **Economy**: Crystals in and out by source and sink, by item (SKU), and players' balances.
- **Custom events**: each event's count and value over time, broken down by its custom fields.
- **Monetization** reports: Robux purchases by product and pass.

Each of these pages has a **View Events** list that shows events within about a minute of being sent: use it on launch
day to check events arrive. Charts fill in after about a day. Events Roblox refused (a bad name, a limit) show on the
Analytics **Error report** page.

## Adding an event

1. Add its name to `AnalyticsConfig` (a new funnel step, source, sink or custom event goes at the END of its list).
2. Send it from the server where it happens: `Analytics.Onboarding`, `Analytics.CrystalsEarned`/`CrystalsSpent`
   (through `Economy.Grant`), `Analytics.Custom` (one-off) or `Analytics.Count` (frequent: added up until the flush).
3. Add a spec check that it fires once at the right moment, and a row to this file.
4. Play in Studio and read the `[Analytics]` lines in Output.
